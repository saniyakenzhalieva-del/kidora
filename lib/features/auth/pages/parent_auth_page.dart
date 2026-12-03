import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/di.dart';
import '../../../core/network/api_client.dart';
import '../../../core/widgets/form_widgets.dart';
import '../cubit/session_cubit.dart';
import '../data/auth_repository.dart';

/// Вход и регистрация родителя на одном экране.
class ParentAuthPage extends StatefulWidget {
  const ParentAuthPage({super.key});

  @override
  State<ParentAuthPage> createState() => _ParentAuthPageState();
}

class _ParentAuthPageState extends State<ParentAuthPage> {
  final _phone = TextEditingController(text: '+7 ');
  final _password = TextEditingController();
  final _name = TextEditingController();
  bool _register = false;
  bool _loading = false;
  bool _showPassword = false;
  String? _error;
  Map<String, String> _fieldErrors = {};

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  bool _validate() {
    final errors = <String, String>{};
    final digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 11) errors['phone'] = 'Введите номер полностью';
    if (_password.text.length < 8) errors['password'] = 'Минимум 8 символов';
    if (_register && _name.text.trim().isEmpty) {
      errors['name'] = 'Как к вам обращаться';
    }
    setState(() => _fieldErrors = errors);
    return errors.isEmpty;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    if (!_validate()) return;
    setState(() => _loading = true);
    final auth = sl<AuthRepository>();
    final session = context.read<SessionCubit>();
    final navigator = Navigator.of(context);
    try {
      final user = _register
          ? await auth.register(
              phone: _phone.text,
              password: _password.text,
              name: _name.text.trim(),
            )
          : await auth.login(phone: _phone.text, password: _password.text);
      session.signedInAsParent(user);
      navigator.popUntil((r) => r.isFirst);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.field != null &&
            const {'phone', 'password', 'name'}.contains(e.field)) {
          _fieldErrors = {e.field!: e.message};
        } else {
          _error = e.message;
        }
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: AutofillGroup(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                children: [
                  Text(
                    _register ? 'Регистрация' : 'Вход для родителя',
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 16),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Вход')),
                      ButtonSegment(value: true, label: Text('Регистрация')),
                    ],
                    selected: {_register},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) => setState(() {
                      _register = v.first;
                      _error = null;
                      _fieldErrors = {};
                    }),
                  ),
                  const SizedBox(height: 24),
                  if (_register) ...[
                    LabeledField(
                      label: 'Ваше имя',
                      controller: _name,
                      hint: 'Например, Айгерим',
                      error: _fieldErrors['name'],
                      autofillHints: const [AutofillHints.name],
                      textCapitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 16),
                  ],
                  LabeledField(
                    label: 'Номер телефона',
                    controller: _phone,
                    hint: '+7 7XX XXX XX XX',
                    error: _fieldErrors['phone'],
                    keyboardType: TextInputType.phone,
                    autofillHints: const [AutofillHints.telephoneNumber],
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ()-]')),
                    ],
                  ),
                  const SizedBox(height: 16),
                  LabeledField(
                    label: 'Пароль',
                    controller: _password,
                    hint: _register ? 'Не меньше 8 символов' : null,
                    error: _fieldErrors['password'],
                    obscure: !_showPassword,
                    autofillHints: [
                      _register
                          ? AutofillHints.newPassword
                          : AutofillHints.password,
                    ],
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    suffix: IconButton(
                      tooltip: _showPassword
                          ? 'Скрыть пароль'
                          : 'Показать пароль',
                      icon: Icon(
                        _showPassword
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                      ),
                      onPressed: () =>
                          setState(() => _showPassword = !_showPassword),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    FormErrorBanner(_error!),
                  ],
                  const SizedBox(height: 24),
                  PrimaryButton(
                    label: _register ? 'Создать аккаунт' : 'Войти',
                    loading: _loading,
                    onPressed: _submit,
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
