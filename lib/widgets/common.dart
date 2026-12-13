import 'package:flutter/material.dart';

import '../api/api_exception.dart';
import '../theme.dart';

String errorText(Object error) =>
    error is ApiException ? error.message : 'Что-то пошло не так.';

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: Colors.white,
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Отмена'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(action, style: const TextStyle(color: AppColors.red)),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Маленький индикатор загрузки.
class Loader extends StatelessWidget {
  const Loader({super.key, this.size = 22, this.color, this.inline = false});

  final double size;
  final Color? color;

  /// true — не занимать всё место (внутри кнопки).
  final bool inline;

  @override
  Widget build(BuildContext context) {
    return Center(
      widthFactor: inline ? 1 : null,
      heightFactor: inline ? 1 : null,
      child: SizedBox(
        width: size,
        height: size,
        child: CircularProgressIndicator(strokeWidth: 2, color: color),
      ),
    );
  }
}

/// Сообщение об ошибке с кнопкой повтора.
class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            errorText(error),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('Повторить')),
        ],
      ),
    );
  }
}

/// Круглый аватар с первой буквой ника (на бэкенде фото профиля нет).
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.radius = 12});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final letter = name.isEmpty
        ? '?'
        : String.fromCharCode(name.runes.first).toUpperCase();
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.ink,
      child: Text(
        letter,
        style: TextStyle(
          color: Colors.white,
          fontFamily: serif,
          fontSize: radius,
          height: 1,
        ),
      ),
    );
  }
}
