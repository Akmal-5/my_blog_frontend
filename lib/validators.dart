// Те же ограничения, что и в Pydantic-схемах бэкенда.
// runes.length считает символы так же, как Python.

import 'dart:typed_data';

const int maxImageBytes = 5 * 1024 * 1024;

String? validateNickname(String? value) {
  final length = (value ?? '').trim().runes.length;
  if (length < 3) return 'Минимум 3 символа';
  if (length > 90) return 'Максимум 90 символов';
  return null;
}

String? validateEmail(String? value, {int maxLength = 255}) {
  final email = (value ?? '').trim();
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
    return 'Введите правильный email';
  }
  if (email.runes.length > maxLength) return 'Максимум $maxLength символов';
  return null;
}

String? validatePassword(String? value) {
  final length = (value ?? '').runes.length;
  if (length < 8) return 'Минимум 8 символов';
  if (length > 255) return 'Максимум 255 символов';
  return null;
}

String? validateTitle(String? value) {
  final length = (value ?? '').trim().runes.length;
  if (length < 7) return 'Заголовок: минимум 7 символов';
  if (length > 70) return 'Заголовок: максимум 70 символов';
  return null;
}

String? validateContent(String? value) {
  if ((value ?? '').trim().isEmpty) return 'Напишите текст поста';
  return null;
}

/// Возвращает расширение файла, если это JPEG, PNG или WEBP, иначе null.
String? imageExtension(Uint8List bytes) {
  bool startsWith(List<int> signature, [int offset = 0]) {
    if (bytes.length < offset + signature.length) return false;
    for (var i = 0; i < signature.length; i++) {
      if (bytes[offset + i] != signature[i]) return false;
    }
    return true;
  }

  if (startsWith([0xFF, 0xD8, 0xFF])) return 'jpg';
  if (startsWith([0x89, 0x50, 0x4E, 0x47])) return 'png';
  if (startsWith('RIFF'.codeUnits) && startsWith('WEBP'.codeUnits, 8)) {
    return 'webp';
  }
  return null;
}
