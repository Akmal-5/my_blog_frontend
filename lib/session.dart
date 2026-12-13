import 'package:flutter/material.dart';

import 'api/api_client.dart';
import 'api/models.dart';

/// Кто сейчас вошёл в приложение.
class Session extends ChangeNotifier {
  Session(this.api) {
    api.onSessionExpired = () {
      _profile = null;
      notifyListeners();
    };
  }

  final ApiClient api;
  UserProfile? _profile;

  bool get isSignedIn => api.isSignedIn;
  int? get userId => api.userId;
  UserProfile? get profile => _profile;

  Future<void> login(String nickname, String password) async {
    await api.login(nickname, password);
    _profile = null;
    notifyListeners();
    try {
      await loadProfile();
    } catch (_) {
      // Вход выполнен; профиль загрузится позже.
    }
  }

  Future<UserProfile> loadProfile() async {
    final cached = _profile;
    if (cached != null) return cached;
    final profile = await api.getUser(userId!);
    // Пока ждали ответ, пользователь мог выйти или сменить аккаунт.
    if (userId == profile.id) {
      _profile = profile;
      notifyListeners();
    }
    return profile;
  }

  Future<void> updateProfile({String? nickname, String? email}) async {
    _profile = await api.updateMe(nickname: nickname, email: email);
    notifyListeners();
  }

  Future<void> logout() async {
    await api.logout();
    _profile = null;
    notifyListeners();
  }

  Future<void> deleteAccount() async {
    await api.deleteMe();
    _profile = null;
    notifyListeners();
  }
}

class AppScope extends InheritedNotifier<Session> {
  const AppScope({super.key, required Session session, required super.child})
    : super(notifier: session);

  /// Для build: виджет перерисуется при входе и выходе.
  static Session of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Для initState и обработчиков нажатий.
  static Session read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
