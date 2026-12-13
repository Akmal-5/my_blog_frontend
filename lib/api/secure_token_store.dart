import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'token_store.dart';

/// Токены лежат в защищённом хранилище телефона.
///
/// Если хранилище недоступно или повреждено, приложение не падает:
/// пользователь просто войдёт заново.
class SecureTokenStore implements TokenStore {
  static const _storage = FlutterSecureStorage();
  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';

  @override
  Future<Tokens?> read() async {
    try {
      final access = await _storage.read(key: _accessKey);
      final refresh = await _storage.read(key: _refreshKey);
      if (access == null || refresh == null) return null;
      return Tokens(access: access, refresh: refresh);
    } catch (_) {
      await clear();
      return null;
    }
  }

  @override
  Future<void> write(Tokens tokens) async {
    try {
      await _storage.write(key: _accessKey, value: tokens.access);
      await _storage.write(key: _refreshKey, value: tokens.refresh);
    } catch (_) {
      // Вход всё равно действует до закрытия приложения.
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _storage.delete(key: _accessKey);
      await _storage.delete(key: _refreshKey);
    } catch (_) {
      // Нечего делать: хранилище недоступно.
    }
  }
}
