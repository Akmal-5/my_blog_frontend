import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'api_exception.dart';
import 'models.dart';
import 'token_store.dart';

/// Все роуты бэкенда в одном месте.
class ApiClient {
  ApiClient({
    required String baseUrl,
    required TokenStore tokenStore,
    http.Client? httpClient,
  }) : baseUrl = baseUrl.replaceFirst(RegExp(r'/+$'), ''),
       _store = tokenStore,
       _http = httpClient ?? http.Client();

  static const _timeout = Duration(seconds: 20);
  static const _uploadTimeout = Duration(minutes: 2);

  final String baseUrl;
  final TokenStore _store;
  final http.Client _http;

  Tokens? _tokens;
  Future<void>? _refreshing;

  /// Вызывается, когда refresh-токен больше не действует.
  void Function()? onSessionExpired;

  bool get isSignedIn => _tokens != null;

  /// id текущего пользователя берётся из поля "sub" access-токена.
  int? get userId {
    final token = _tokens?.access;
    if (token == null) return null;
    try {
      final payload = token.split('.')[1];
      final decoded = utf8.decode(
        base64Url.decode(base64Url.normalize(payload)),
      );
      return int.parse((jsonDecode(decoded) as Json)['sub'] as String);
    } catch (_) {
      return null;
    }
  }

  String imageUrl(String imagePath) =>
      '$baseUrl/uploads/${Uri.encodeComponent(imagePath)}';

  Future<void> restoreSession() async {
    _tokens = await _store.read();
    if (_tokens != null && userId == null) await logout();
  }

  Future<void> logout() async {
    _tokens = null;
    await _store.clear();
  }

  // ---------------------------------------------------------------- Auth

  /// POST /auth/login
  Future<void> login(String nickname, String password) async {
    final json =
        await _send(
              () => _jsonRequest('POST', '/auth/login', {
                'nickname': nickname,
                'password': password,
              }),
            )
            as Json;
    final tokens = Tokens(
      access: json['access_token'] as String,
      refresh: json['refresh_token'] as String,
    );
    _tokens = tokens;
    await _store.write(tokens);
  }

  /// POST /auth/refresh (в заголовке refresh-токен).
  /// Если запросов несколько одновременно, обновляем токен один раз.
  Future<void> _refreshAccess() {
    return _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);
  }

  Future<void> _doRefresh() async {
    final current = _tokens;
    if (current == null) throw await _expireSession();
    try {
      final json =
          await _send(() {
                final request = _request('POST', '/auth/refresh');
                request.headers['Authorization'] = 'Bearer ${current.refresh}';
                return request;
              })
              as Json;
      // Пока ждали ответ, пользователь мог выйти или войти заново.
      if (!identical(_tokens, current)) return;
      final updated = Tokens(
        access: json['access_token'] as String,
        refresh: current.refresh,
      );
      _tokens = updated;
      await _store.write(updated);
    } on ApiException catch (error) {
      if (error.isUnauthorized) throw await _expireSession();
      rethrow;
    }
  }

  Future<ApiException> _expireSession() async {
    await logout();
    onSessionExpired?.call();
    return const ApiException(
      'Сессия закончилась. Войдите снова.',
      statusCode: 401,
    );
  }

  // --------------------------------------------------------------- Users

  /// POST /users
  Future<UserProfile> register({
    required String nickname,
    required String email,
    required String password,
  }) async {
    final json = await _send(
      () => _jsonRequest('POST', '/users', {
        'nickname': nickname,
        'email': email,
        'password': password,
      }),
    );
    return UserProfile.fromJson(json as Json);
  }

  /// GET /users/{user_id}
  Future<UserProfile> getUser(int id) async {
    final json = await _send(() => _request('GET', '/users/$id'));
    return UserProfile.fromJson(json as Json);
  }

  /// PATCH /users/me
  Future<UserProfile> updateMe({String? nickname, String? email}) async {
    final json = await _send(
      () => _jsonRequest('PATCH', '/users/me', {
        'nickname': ?nickname,
        'email': ?email,
      }),
      auth: true,
    );
    return UserProfile.fromJson(json as Json);
  }

  /// DELETE /users/me
  Future<void> deleteMe() async {
    await _send(() => _request('DELETE', '/users/me'), auth: true);
    await logout();
  }

  // --------------------------------------------------------------- Posts

  /// GET /posts?page=&size=
  Future<PageData<PostPreview>> getPosts({int page = 1, int size = 10}) async {
    final json = await _send(
      () => _request('GET', '/posts?page=$page&size=$size'),
    );
    return PageData.fromJson(json as Json, PostPreview.fromJson);
  }

  /// GET /posts/{post_id}
  Future<PostDetail> getPost(int id) async {
    final json = await _send(() => _request('GET', '/posts/$id'));
    return PostDetail.fromJson(json as Json);
  }

  /// POST /posts
  Future<SavedPost> createPost(String title, String content) async {
    final json = await _send(
      () =>
          _jsonRequest('POST', '/posts', {'title': title, 'content': content}),
      auth: true,
    );
    return SavedPost.fromJson(json as Json);
  }

  /// PATCH /posts/{post_id}
  Future<SavedPost> updatePost(int id, {String? title, String? content}) async {
    final json = await _send(
      () => _jsonRequest('PATCH', '/posts/$id', {
        'title': ?title,
        'content': ?content,
      }),
      auth: true,
    );
    return SavedPost.fromJson(json as Json);
  }

  /// DELETE /posts/{post_id}
  Future<void> deletePost(int id) async {
    await _send(() => _request('DELETE', '/posts/$id'), auth: true);
  }

  /// POST /posts/{post_id}/image (multipart, поле "file").
  /// [onProgress] получает долю отправленных данных от 0 до 1.
  Future<SavedPost> uploadPostImage(
    int id,
    Uint8List bytes,
    String filename, {
    void Function(double progress)? onProgress,
  }) async {
    final json = await _send(
      () {
        final request = _ProgressMultipartRequest(
          'POST',
          Uri.parse('$baseUrl/posts/$id/image'),
          onProgress,
        );
        request.files.add(
          http.MultipartFile(
            'file',
            _chunks(bytes),
            bytes.length,
            filename: filename,
          ),
        );
        return request;
      },
      auth: true,
      timeout: _uploadTimeout,
    );
    return SavedPost.fromJson(json as Json);
  }

  // ------------------------------------------------------------ Comments

  /// GET /posts/{post_id}/comments?page=&size=
  Future<PageData<Comment>> getComments(
    int postId, {
    int page = 1,
    int size = 10,
  }) async {
    final json = await _send(
      () => _request('GET', '/posts/$postId/comments?page=$page&size=$size'),
    );
    return PageData.fromJson(json as Json, Comment.fromJson);
  }

  /// POST /posts/{post_id}/comments
  Future<SavedComment> createComment(int postId, String text) async {
    final json = await _send(
      () => _jsonRequest('POST', '/posts/$postId/comments', {'text': text}),
      auth: true,
    );
    return SavedComment.fromJson(json as Json);
  }

  /// PATCH /posts/{post_id}/comments/{comment_id}
  Future<SavedComment> updateComment(
    int postId,
    int commentId,
    String text,
  ) async {
    final json = await _send(
      () => _jsonRequest('PATCH', '/posts/$postId/comments/$commentId', {
        'text': text,
      }),
      auth: true,
    );
    return SavedComment.fromJson(json as Json);
  }

  /// DELETE /posts/{post_id}/comments/{comment_id}
  Future<void> deleteComment(int postId, int commentId) async {
    await _send(
      () => _request('DELETE', '/posts/$postId/comments/$commentId'),
      auth: true,
    );
  }

  // ------------------------------------------------------------ Служебное

  http.Request _request(String method, String path) =>
      http.Request(method, Uri.parse('$baseUrl$path'));

  http.Request _jsonRequest(String method, String path, Json body) {
    return _request(method, path)
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode(body);
  }

  /// [build] создаёт запрос заново: после обновления токена его надо повторить.
  Future<dynamic> _send(
    http.BaseRequest Function() build, {
    bool auth = false,
    Duration timeout = _timeout,
    bool isRetry = false,
  }) async {
    final request = build();
    String? sentToken;
    if (auth) {
      sentToken = _tokens?.access;
      if (sentToken == null) throw await _expireSession();
      request.headers['Authorization'] = 'Bearer $sentToken';
    }

    final http.Response response;
    try {
      response = await _http
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
    } on TimeoutException {
      throw const ApiException('Сервер слишком долго не отвечает.');
    } on http.ClientException {
      throw const ApiException('Нет связи с сервером. Проверьте интернет.');
    } on IOException {
      throw const ApiException('Нет связи с сервером. Проверьте интернет.');
    }

    final status = response.statusCode;
    if (status == 401 && auth && !isRetry) {
      // Access-токен истёк (живёт 30 минут): обновляем и повторяем.
      if (_tokens?.access == sentToken) await _refreshAccess();
      return _send(build, auth: auth, timeout: timeout, isRetry: true);
    }

    if (status >= 200 && status < 300) {
      if (response.bodyBytes.isEmpty) return null;
      try {
        return jsonDecode(utf8.decode(response.bodyBytes));
      } on FormatException {
        throw ApiException(
          'Сервер прислал непонятный ответ.',
          statusCode: status,
        );
      }
    }
    throw ApiException(_errorMessage(response), statusCode: status);
  }

  /// Бэкенд присылает {"detail": "текст"} или, при 422, список ошибок.
  static String _errorMessage(http.Response response) {
    try {
      final body = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
      final detail = body['detail'];
      if (detail is String) return detail;
      if (detail is List && detail.isNotEmpty) {
        return detail
            .map((item) => _validationMessage(item as Json))
            .join('\n');
      }
    } catch (_) {
      // Ответ не в формате JSON (например, 500 Internal Server Error).
    }
    return 'Ошибка сервера (${response.statusCode}).';
  }

  static String _validationMessage(Json error) {
    const fields = {
      'nickname': 'Ник',
      'email': 'Почта',
      'password': 'Пароль',
      'title': 'Заголовок',
      'content': 'Текст',
      'text': 'Комментарий',
    };
    final location = error['loc'];
    final key = location is List && location.isNotEmpty
        ? location.last.toString()
        : '';
    return '${fields[key] ?? key}: ${error['msg']}';
  }

  /// Отдаёт файл частями, чтобы был виден прогресс загрузки.
  static Stream<List<int>> _chunks(Uint8List bytes) async* {
    const chunkSize = 16 * 1024;
    for (var start = 0; start < bytes.length; start += chunkSize) {
      yield Uint8List.sublistView(
        bytes,
        start,
        min(start + chunkSize, bytes.length),
      );
    }
  }
}

class _ProgressMultipartRequest extends http.MultipartRequest {
  _ProgressMultipartRequest(super.method, super.url, this.onProgress);

  final void Function(double progress)? onProgress;

  @override
  http.ByteStream finalize() {
    final total = contentLength;
    var sent = 0;
    return http.ByteStream(
      super.finalize().map((chunk) {
        sent += chunk.length;
        if (total > 0) onProgress?.call(min(sent / total, 1));
        return chunk;
      }),
    );
  }
}
