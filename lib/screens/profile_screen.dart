import 'package:flutter/material.dart';

import '../session.dart';
import '../theme.dart';
import '../validators.dart';
import '../widgets/common.dart';

/// Свой профиль. Закрывается с true, если ленту нужно обновить.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _nickname = TextEditingController();
  final _email = TextEditingController();

  bool _loaded = false;
  bool _busy = false;
  bool _feedOutdated = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nickname.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final profile = await AppScope.read(context).loadProfile();
      if (!mounted) return;
      _nickname.text = profile.nickname;
      _email.text = profile.email;
      setState(() => _loaded = true);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final session = AppScope.read(context);
    final profile = session.profile;
    if (profile == null) return;
    final nickname = _nickname.text.trim();
    final email = _email.text.trim();
    // Отправляем только то, что изменилось.
    final newNickname = nickname == profile.nickname ? null : nickname;
    final newEmail = email == profile.email ? null : email;
    if (newNickname == null && newEmail == null) {
      showMessage(context, 'Изменений нет.');
      return;
    }
    await _run(() async {
      await session.updateProfile(nickname: newNickname, email: newEmail);
      if (newNickname != null) _feedOutdated = true;
      if (!mounted) return;
      _email.text = session.profile?.email ?? email;
      showMessage(context, 'Профиль сохранён.');
    });
  }

  Future<void> _logout() async {
    final navigator = Navigator.of(context);
    await AppScope.read(context).logout();
    if (mounted) navigator.pop(_feedOutdated);
  }

  Future<void> _delete() async {
    final session = AppScope.read(context);
    final navigator = Navigator.of(context);
    final yes = await confirm(
      context,
      title: 'Удалить аккаунт?',
      message: 'Все ваши посты и комментарии будут удалены навсегда.',
      action: 'Удалить',
    );
    if (!yes || !mounted) return;
    await _run(() async {
      await session.deleteAccount();
      if (mounted) navigator.pop(true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !_busy) Navigator.pop(context, _feedOutdated);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Профиль')),
        body: _body(session),
      ),
    );
  }

  Widget _body(Session session) {
    if (!session.isSignedIn) {
      return const Center(child: Text('Вы вышли из аккаунта.'));
    }
    final error = _error;
    if (error != null) {
      return ListView(
        children: [
          ErrorRetry(error: error, onRetry: _load),
          TextButton(onPressed: _logout, child: const Text('Выйти')),
        ],
      );
    }
    if (!_loaded) return const Loader();

    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(
            child: Avatar(name: session.profile?.nickname ?? '', radius: 40),
          ),
          const SizedBox(height: 24),
          TextFormField(
            controller: _nickname,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Ник'),
            validator: validateNickname,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _email,
            autocorrect: false,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email'),
            // PATCH /users/me принимает email не длиннее 90 символов.
            validator: (value) => validateEmail(value, maxLength: 90),
          ),
          const SizedBox(height: 28),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: _busy
                ? const Loader(size: 18, color: AppColors.muted, inline: true)
                : const Text('Сохранить'),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _busy ? null : _logout,
            child: const Text('Выйти'),
          ),
          const SizedBox(height: 40),
          TextButton(
            onPressed: _busy ? null : _delete,
            child: const Text(
              'Удалить аккаунт',
              style: TextStyle(color: AppColors.red),
            ),
          ),
        ],
      ),
    );
  }
}
