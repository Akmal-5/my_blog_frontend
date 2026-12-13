import 'package:flutter/material.dart';

import '../api/models.dart';
import '../api/paged_list.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/post_tile.dart';
import 'auth_screen.dart';
import 'editor_screen.dart';
import 'post_screen.dart';
import 'profile_screen.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  late final PagedList<PostPreview> _posts;

  @override
  void initState() {
    super.initState();
    final api = AppScope.read(context).api;
    _posts = PagedList<PostPreview>(
      fetch: (page, size) => api.getPosts(page: page, size: size),
      idOf: (post) => post.id,
      onChanged: () {
        if (mounted) setState(() {});
      },
    );
    _posts.refresh();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final session = AppScope.read(context);
    if (!session.isSignedIn) return;
    try {
      await session.loadProfile();
    } catch (_) {
      // Нет связи: профиль загрузится при открытии экрана профиля.
    }
  }

  Future<void> _refresh() async {
    await _posts.refresh();
    final error = _posts.error;
    if (mounted && error != null && _posts.items.isNotEmpty) {
      showMessage(context, errorText(error));
    }
  }

  void _openPost(PostPreview post) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PostScreen(
          post: post,
          onChanged: _posts.replace,
          onDeleted: _posts.remove,
        ),
      ),
    );
  }

  Future<void> _write() async {
    if (!await ensureSignedIn(context) || !mounted) return;
    var published = false;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => EditorScreen(onSaved: (_) => published = true),
      ),
    );
    if (published && mounted) await _refresh();
  }

  Future<void> _openProfile() async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
    // Ник изменён или аккаунт удалён: лента устарела.
    if ((changed ?? false) && mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: const Text(
          'my_blog',
          style: TextStyle(
            fontFamily: serif,
            fontSize: 28,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Написать',
            onPressed: _write,
            icon: const Icon(Icons.edit_square),
          ),
          if (session.isSignedIn)
            IconButton(
              tooltip: 'Профиль',
              onPressed: _openProfile,
              icon: Avatar(name: session.profile?.nickname ?? '?', radius: 14),
            )
          else
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: FilledButton(
                onPressed: () => ensureSignedIn(context),
                child: const Text('Войти'),
              ),
            ),
          const SizedBox(width: 12),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.ink,
        backgroundColor: Colors.white,
        onRefresh: _refresh,
        child: _body(),
      ),
    );
  }

  Widget _body() {
    if (!_posts.loadedOnce) {
      final error = _posts.error;
      if (error != null) {
        return Center(
          child: ErrorRetry(error: error, onRetry: _refresh),
        );
      }
      return const Loader();
    }
    if (_posts.items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 160),
          Text(
            'Пока нет историй.\nНапишите первую!',
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: serif, fontSize: 20),
          ),
        ],
      );
    }
    final api = AppScope.read(context).api;
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: _posts.items.length + 1,
      separatorBuilder: (_, _) => const Divider(indent: 20, endIndent: 20),
      itemBuilder: (context, index) {
        if (index == _posts.items.length) return _footer();
        final post = _posts.items[index];
        final image = post.imagePath;
        return PostTile(
          key: ValueKey(post.id),
          post: post,
          imageUrl: image == null ? null : api.imageUrl(image),
          onTap: () => _openPost(post),
        );
      },
    );
  }

  /// Как только низ списка появился на экране, грузим следующую страницу.
  Widget _footer() {
    final error = _posts.error;
    if (error != null) {
      return ErrorRetry(
        error: error,
        onRetry: _posts.hasMore ? _posts.loadMore : _refresh,
      );
    }
    if (!_posts.hasMore) return const SizedBox(height: 40);
    if (!_posts.loading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _posts.error == null) _posts.loadMore();
      });
    }
    return const Padding(padding: EdgeInsets.all(20), child: Loader());
  }
}
