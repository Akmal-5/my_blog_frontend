import 'package:flutter/material.dart';

import '../session.dart';
import '../theme.dart';
import '../validators.dart';
import '../widgets/common.dart';

/// Открывает экран входа, если нужно. true — пользователь вошёл.
Future<bool> ensureSignedIn(BuildContext context) async {
  if (AppScope.read(context).isSignedIn) return true;
  final result = await Navigator.push<bool>(
    context,
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => const AuthScreen(),
    ),
  );
  return result ?? false;
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _nickname = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _register = false;
  bool _busy = false;
  bool _hidePassword = true;
  String? _error;

  @override
  void dispose() {
    _nickname.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    final session = AppScope.read(context);
    final navigator = Navigator.of(context);
    final nickname = _nickname.text.trim();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_register) {
        await session.api.register(
          nickname: nickname,
          email: _email.text.trim(),
          password: _password.text,
        );
        // Аккаунт уже создан: если вход не удастся, повторять надо вход.
        _register = false;
      }
      await session.login(nickname, _password.text);
      if (mounted) navigator.pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = errorText(error);
      });
    }
  }

  InputDecoration _decoration(String label, {Widget? suffix}) =>
      InputDecoration(
        labelText: label,
        suffixIcon: suffix,
        errorMaxLines: 2,
        border: const UnderlineInputBorder(),
      );

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return Scaffold(
      appBar: AppBar(shape: const Border()),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _register ? 'Присоединяйтесь.' : 'С возвращением.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: serif,
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 32),
                  TextFormField(
                    controller: _nickname,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    decoration: _decoration('Ник'),
                    validator: (value) => _register
                        ? validateNickname(value)
                        : (value ?? '').trim().isEmpty
                        ? 'Введите ник'
                        : null,
                  ),
                  if (_register) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _email,
                      autocorrect: false,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      decoration: _decoration('Email'),
                      validator: validateEmail,
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _password,
                    obscureText: _hidePassword,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
                    decoration: _decoration(
                      'Пароль',
                      suffix: IconButton(
                        onPressed: () =>
                            setState(() => _hidePassword = !_hidePassword),
                        icon: Icon(
                          _hidePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    validator: (value) => _register
                        ? validatePassword(value)
                        : (value ?? '').isEmpty
                        ? 'Введите пароль'
                        : null,
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 16),
                    Text(error, style: const TextStyle(color: AppColors.red)),
                  ],
                  const SizedBox(height: 28),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const Loader(
                            size: 18,
                            color: AppColors.muted,
                            inline: true,
                          )
                        : Text(_register ? 'Создать аккаунт' : 'Войти'),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            _register = !_register;
                            _error = null;
                          }),
                    child: Text(
                      _register
                          ? 'Уже есть аккаунт? Войти'
                          : 'Нет аккаунта? Регистрация',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
