import 'package:flutter/material.dart';

import '../theme.dart';
import 'common.dart';

/// Картинка с сервера. Декодируется в размере экрана, чтобы не тратить память.
class PostImage extends StatelessWidget {
  const PostImage({
    super.key,
    required this.url,
    required this.width,
    required this.height,
  });

  final String url;

  /// Размер на экране в логических пикселях.
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return Image.network(
      url,
      width: width,
      height: height,
      fit: BoxFit.cover,
      // Только ширина: пропорции картинки при декодировании сохраняются.
      cacheWidth: (width * ratio * 1.5).round(),
      gaplessPlayback: true,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return Container(
          width: width,
          height: height,
          color: AppColors.fill,
          child: const Loader(size: 18, color: AppColors.muted),
        );
      },
      errorBuilder: (context, error, stackTrace) => Container(
        width: width,
        height: height,
        color: AppColors.fill,
        child: const Icon(
          Icons.image_not_supported_outlined,
          color: AppColors.muted,
        ),
      ),
    );
  }
}
