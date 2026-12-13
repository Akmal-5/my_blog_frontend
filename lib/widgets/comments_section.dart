import 'package:flutter/material.dart';

import '../api/models.dart';
import '../api/paged_list.dart';
import '../screens/auth_screen.dart';
import '../session.dart';
import '../theme.dart';
import 'common.dart';

/// Комментарии под историей.
class CommentsSection extends StatefulWidget {
  const CommentsSection({
    super.key,
    required this.postId,
    required this.comments,
  });

  final int postId;
  final PagedList<Comment> comments;

  @override
  State<CommentsSection> createState() => _CommentsSectionState();
}

class _CommentsSectionState extends State<CommentsSection>
    with AutomaticKeepAliveClientMixin {
  final _input = TextEditingController();
  bool _sending = false;

  /// Не теряем набранный текст, когда блок уходит за край экрана.
  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    if (!await ensureSignedIn(context) || !mounted) return;
    final session = AppScope.read(context);
    setState(() => _sending = true);
    try {
      // Ник нужен для отображения: POST возвращает только user_id.
      final me = await session.loadProfile();
      final saved = await session.api.createComment(widget.postId, text);
      widget.comments.append(
        Comment(
          id: saved.id,
          text: saved.text,
          author: Author(id: saved.userId, nickname: me.nickname),
        ),
      );
      if (!mounted) return;
      _input.clear();
      FocusScope.of(context).unfocus();
      if (widget.comments.hasMore) {
        showMessage(context, 'Комментарий добавлен в конец списка.');
      }
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _edit(Comment comment) async {
    final api = AppScope.read(context).api;
    final text = await showDialog<String>(
      context: context,
      builder: (_) => _EditCommentDialog(initial: comment.text),
    );
    if (text == null || text == comment.text) return;
    try {
      final saved = await api.updateComment(widget.postId, comment.id, text);
      widget.comments.replace(
        Comment(id: saved.id, text: saved.text, author: comment.author),
      );
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  Future<void> _delete(Comment comment) async {
    final api = AppScope.read(context).api;
    final yes = await confirm(
      context,
      title: 'Удалить комментарий?',
      message: 'Это действие нельзя отменить.',
      action: 'Удалить',
    );
    if (!yes) return;
    try {
      await api.deleteComment(widget.postId, comment.id);
      widget.comments.remove(comment.id);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final myId = AppScope.of(context).userId;
    final comments = widget.comments;
    final error = comments.error;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            comments.loadedOnce ? 'Ответы (${comments.total})' : 'Ответы',
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 4, 8, 8),
            decoration: BoxDecoration(
              color: AppColors.fill,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 6,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Что вы думаете?',
                    border: InputBorder.none,
                  ),
                ),
                FilledButton(
                  onPressed: _sending ? null : _send,
                  child: _sending
                      ? const Loader(
                          size: 16,
                          color: AppColors.muted,
                          inline: true,
                        )
                      : const Text('Ответить'),
                ),
              ],
            ),
          ),
          for (final comment in comments.items)
            _tile(comment, isMine: comment.author.id == myId),
          if (error != null)
            ErrorRetry(
              error: error,
              onRetry: comments.loadedOnce && comments.hasMore
                  ? comments.loadMore
                  : comments.refresh,
            )
          else if (comments.loading)
            const Padding(padding: EdgeInsets.all(20), child: Loader())
          else if (comments.hasMore)
            TextButton(
              onPressed: comments.loadMore,
              child: const Text('Показать ещё'),
            ),
        ],
      ),
    );
  }

  Widget _tile(Comment comment, {required bool isMine}) {
    return Container(
      key: ValueKey(comment.id),
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(name: comment.author.nickname),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  comment.author.nickname,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              if (isMine)
                PopupMenuButton<String>(
                  color: Colors.white,
                  icon: const Icon(Icons.more_horiz, color: AppColors.muted),
                  onSelected: (value) =>
                      value == 'edit' ? _edit(comment) : _delete(comment),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Изменить')),
                    PopupMenuItem(value: 'delete', child: Text('Удалить')),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(comment.text, style: const TextStyle(height: 1.45)),
        ],
      ),
    );
  }
}

class _EditCommentDialog extends StatefulWidget {
  const _EditCommentDialog({required this.initial});

  final String initial;

  @override
  State<_EditCommentDialog> createState() => _EditCommentDialogState();
}

class _EditCommentDialogState extends State<_EditCommentDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      title: const Text('Изменить комментарий'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        minLines: 1,
        maxLines: 6,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        TextButton(
          onPressed: () {
            final text = _controller.text.trim();
            if (text.isNotEmpty) Navigator.pop(context, text);
          },
          child: const Text('Сохранить'),
        ),
      ],
    );
  }
}
