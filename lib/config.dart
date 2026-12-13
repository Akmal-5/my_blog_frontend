/// Адрес вашего FastAPI-бэкенда (без "/" в конце).
///
/// * Android-эмулятор: http://10.0.2.2:8000 (стоит по умолчанию)
/// * iOS-симулятор:    http://127.0.0.1:8000
/// * Настоящий телефон: http://IP_ВАШЕГО_КОМПЬЮТЕРА:8000
///
/// Можно не менять файл, а передать адрес при запуске:
/// flutter run --dart-define=API_URL=http://192.168.1.10:8000
const String apiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'https://my-blog-6n09.onrender.com',
);
