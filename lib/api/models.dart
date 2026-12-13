// Модели повторяют Pydantic-схемы бэкенда (app/schemas).

typedef Json = Map<String, dynamic>;

/// UserPublic: {id, nickname}
class Author {
  const Author({required this.id, required this.nickname});

  factory Author.fromJson(Json json) =>
      Author(id: json['id'] as int, nickname: json['nickname'] as String);

  final int id;
  final String nickname;
}

/// UserRead: {id, nickname, email}
class UserProfile {
  const UserProfile({
    required this.id,
    required this.nickname,
    required this.email,
  });

  factory UserProfile.fromJson(Json json) => UserProfile(
    id: json['id'] as int,
    nickname: json['nickname'] as String,
    email: json['email'] as String,
  );

  final int id;
  final String nickname;
  final String email;
}

/// PostRead (элемент ленты): {id, title, image_path, user}
class PostPreview {
  const PostPreview({
    required this.id,
    required this.title,
    required this.imagePath,
    required this.author,
  });

  factory PostPreview.fromJson(Json json) => PostPreview(
    id: json['id'] as int,
    title: json['title'] as String,
    imagePath: json['image_path'] as String?,
    author: Author.fromJson(json['user'] as Json),
  );

  final int id;
  final String title;
  final String? imagePath;
  final Author author;
}

/// PostReadOnly (один пост): PostRead + content
class PostDetail extends PostPreview {
  const PostDetail({
    required super.id,
    required super.title,
    required super.imagePath,
    required super.author,
    required this.content,
  });

  factory PostDetail.fromJson(Json json) => PostDetail(
    id: json['id'] as int,
    title: json['title'] as String,
    imagePath: json['image_path'] as String?,
    author: Author.fromJson(json['user'] as Json),
    content: json['content'] as String,
  );

  final String content;
}

/// PostShort (ответ на создание, изменение и загрузку картинки):
/// {id, title, content, user_id, image_path}
class SavedPost {
  const SavedPost({
    required this.id,
    required this.title,
    required this.content,
    required this.userId,
    required this.imagePath,
  });

  factory SavedPost.fromJson(Json json) => SavedPost(
    id: json['id'] as int,
    title: json['title'] as String,
    content: json['content'] as String,
    userId: json['user_id'] as int,
    imagePath: json['image_path'] as String?,
  );

  final int id;
  final String title;
  final String content;
  final int userId;
  final String? imagePath;
}

/// CommentRead: {id, text, user}
class Comment {
  const Comment({required this.id, required this.text, required this.author});

  factory Comment.fromJson(Json json) => Comment(
    id: json['id'] as int,
    text: json['text'] as String,
    author: Author.fromJson(json['user'] as Json),
  );

  final int id;
  final String text;
  final Author author;
}

/// ResponseComment (ответ на создание и изменение): {id, text, user_id}
class SavedComment {
  const SavedComment({
    required this.id,
    required this.text,
    required this.userId,
  });

  factory SavedComment.fromJson(Json json) => SavedComment(
    id: json['id'] as int,
    text: json['text'] as String,
    userId: json['user_id'] as int,
  );

  final int id;
  final String text;
  final int userId;
}

/// PostPage / CommentScrol: {items, total, page, size, pages}
class PageData<T> {
  const PageData({
    required this.items,
    required this.total,
    required this.page,
    required this.size,
    required this.pages,
  });

  factory PageData.fromJson(Json json, T Function(Json) itemFromJson) =>
      PageData<T>(
        items: (json['items'] as List<dynamic>)
            .map((item) => itemFromJson(item as Json))
            .toList(),
        total: json['total'] as int,
        page: json['page'] as int,
        size: json['size'] as int,
        pages: json['pages'] as int,
      );

  final List<T> items;
  final int total;
  final int page;
  final int size;
  final int pages;
}
