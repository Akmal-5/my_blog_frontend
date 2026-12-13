import 'package:flutter/material.dart';

import '../api/api_exception.dart';
import '../api/models.dart';
import '../api/paged_list.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets/comments_section.dart';
import '../widgets/common.dart';
import '../widgets/post_image.dart';
import 'editor_screen.dart';

/// Страница одной истории.
class PostScreen extends StatefulWidget {
  const PostScreen({
    super.key,
    required this.post,
    required this.onChanged,
    required this.onDeleted,
  });

  final PostPreview post;
  final void Function(PostPreview post) onChanged;
  final void Function(int id) onDeleted;

  @override
  State<PostScreen> createState() => _PostScreenState();
}

class _PostScreenState extends State<PostScreen> {
  late PostPreview _post = widget.post;
  late final PagedList<Comment> _comments;
  String? _content;
  Object? _error;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    final api = AppScope.read(context).api;
    _comments = PagedList<Comment>(
      fetch: (page, size) => api.getComments(_post.id, page: page, size: size),
      idOf: (comment) => comment.id,
      onChanged: () {
        if (mounted) setState(() {});
      },
    );
    _load();
    _comments.refresh();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final detail = await AppScope.read(context).api.getPost(_post.id);
      if (!mounted) return;
      setState(() {
        _post = detail;
        _content = detail.content;
      });
      widget.onChanged(detail);
    } catch (error) {
      if (!mounted) return;
      if (error is ApiException && error.isNotFound) {
        widget.onDeleted(_post.id);
      }
      setState(() => _error = error);
    }
  }

  Future<void> _edit() async {
    final content = _content;
    if (content == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => EditorScreen(
          existing: PostDetail(
            id: _post.id,
            title: _post.title,
            imagePath: _post.imagePath,
            author: _post.author,
            content: content,
          ),
          onSaved: _applySaved,
        ),
      ),
    );
  }

  /// Берём ответ сервера, повторный GET не нужен.
  void _applySaved(SavedPost saved) {
    if (!mounted) return;
    setState(() {
      _post = PostPreview(
        id: saved.id,
        title: saved.title,
        imagePath: saved.imagePath,
        author: _post.author,
      );
      _content = saved.content;
    });
    widget.onChanged(_post);
  }

  Future<void> _delete() async {
    final yes = await confirm(
      context,
      title: 'Удалить историю?',
      message: 'Пост, картинка и все комментарии будут удалены.',
      action: 'Удалить',
    );
    if (!yes || !mounted) return;
    setState(() => _deleting = true);
    final navigator = Navigator.of(context);
    try {
      await AppScope.read(context).api.deletePost(_post.id);
      widget.onDeleted(_post.id);
      if (mounted) navigator.pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _deleting = false);
      showMessage(context, errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final isMine = session.userId == _post.author.id;
    return Scaffold(
      appBar: AppBar(
        actions: [
          if (_deleting)
            const Padding(padding: EdgeInsets.all(16), child: Loader(size: 18))
          else if (isMine && _content != null)
            PopupMenuButton<String>(
              color: Colors.white,
              onSelected: (value) => value == 'edit' ? _edit() : _delete(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Редактировать')),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    'Удалить',
                    style: TextStyle(color: AppColors.red),
                  ),
                ),
              ],
            ),
        ],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    final api = AppScope.read(context).api;
    final image = _post.imagePath;
    final content = _content;
    final error = _error;
    final width = MediaQuery.sizeOf(context).width;

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
          child: Text(
            _post.title,
            style: const TextStyle(
              fontFamily: serif,
              fontSize: 31,
              height: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Avatar(name: _post.author.nickname, radius: 18),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _post.author.nickname,
                  style: const TextStyle(fontSize: 15),
                ),
              ),
            ],
          ),
        ),
        const Divider(indent: 20, endIndent: 20),
        const SizedBox(height: 24),
        if (image != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: PostImage(
              url: api.imageUrl(image),
              width: width,
              height: width * 0.66,
            ),
          ),
        if (content != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SelectableText(
              content,
              style: const TextStyle(
                fontFamily: serif,
                fontSize: 19,
                height: 1.6,
              ),
            ),
          )
        else if (error != null)
          ErrorRetry(error: error, onRetry: _load)
        else
          const Padding(padding: EdgeInsets.all(32), child: Loader()),
        const SizedBox(height: 40),
        const Divider(),
        CommentsSection(postId: _post.id, comments: _comments),
      ],
    );
  }
}
