import 'package:flutter/material.dart';

import '../api/models.dart';
import '../theme.dart';
import 'common.dart';
import 'post_image.dart';

/// Одна запись в ленте.
class PostTile extends StatelessWidget {
  const PostTile({
    super.key,
    required this.post,
    required this.imageUrl,
    required this.onTap,
  });

  final PostPreview post;
  final String? imageUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Avatar(name: post.author.nickname, radius: 10),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    post.author.nickname,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    post.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: serif,
                      fontSize: 21,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (url != null) ...[
                  const SizedBox(width: 20),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: PostImage(url: url, width: 104, height: 70),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
