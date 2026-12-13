import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../theme.dart';

enum PublishStage { text, image }

/// Экран загрузки во время публикации: кольцо прогресса вокруг фото
/// и два шага, соответствующие двум запросам.
class PublishOverlay extends StatelessWidget {
  const PublishOverlay({
    super.key,
    required this.stage,
    required this.progress,
    required this.image,
  });

  final PublishStage stage;
  final ValueNotifier<double> progress;
  final Uint8List? image;

  @override
  Widget build(BuildContext context) {
    final picture = image;
    final uploading = stage == PublishStage.image;
    return Positioned.fill(
      child: Material(
        color: const Color(0xF7FFFFFF),
        child: ValueListenableBuilder<double>(
          valueListenable: progress,
          builder: (context, value, _) {
            // Всё отправлено, ждём ответ сервера.
            final processing = uploading && value >= 1;
            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 168,
                  height: 168,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        strokeWidth: 4,
                        color: AppColors.green,
                        backgroundColor: AppColors.line,
                        value: uploading && !processing ? value : null,
                      ),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: ClipOval(
                          child: picture != null
                              ? Image.memory(
                                  picture,
                                  fit: BoxFit.cover,
                                  cacheWidth: 500,
                                  color: const Color(0x55000000),
                                  colorBlendMode: BlendMode.darken,
                                )
                              : const ColoredBox(color: AppColors.ink),
                        ),
                      ),
                      Center(
                        child: uploading && !processing
                            ? Text(
                                '${(value * 100).round()}%',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 30,
                                  fontFamily: serif,
                                  fontWeight: FontWeight.w700,
                                ),
                              )
                            : const Icon(
                                Icons.edit_outlined,
                                color: Colors.white,
                                size: 40,
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
                _step('Сохраняем текст', done: uploading, active: !uploading),
                if (picture != null)
                  _step(
                    processing ? 'Обрабатываем фото' : 'Загружаем фото',
                    done: false,
                    active: uploading,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _step(String text, {required bool done, required bool active}) {
    final color = done
        ? AppColors.green
        : active
        ? AppColors.ink
        : AppColors.muted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            done
                ? Icons.check_circle
                : active
                ? Icons.radio_button_checked
                : Icons.radio_button_unchecked,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 10),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}
