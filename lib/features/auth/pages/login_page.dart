import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/di.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/phone.dart';
import '../../../core/widgets/form_widgets.dart';
import '../cubit/session_cubit.dart';
import '../data/auth_repository.dart';

enum LoginRole { parent, child }

/// Единый экран входа: родитель входит по логину и паролю,
/// телефон ребёнка подключается 6-значным кодом из приложения родителя.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.sessionExpired = false});

  final bool sessionExpired;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  LoginRole _role = LoginRole.parent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          const Positioned.fill(child: _Backdrop()),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(height: 24),
                          const _Hero(),
                          if (widget.sessionExpired) ...[
                            const SizedBox(height: 20),
                            const _Notice(
                              icon: Icons.lock_clock_rounded,
                              text: 'Сессия истекла. Войдите снова.',
                            ),
                          ],
                          const SizedBox(height: 28),
                          _FormCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _RoleSwitch(
                                  value: _role,
                                  onChanged: (r) {
                                    FocusScope.of(context).unfocus();
                                    setState(() => _role = r);
                                  },
                                ),
                                const SizedBox(height: 24),
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutCubic,
                                  alignment: Alignment.topCenter,
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 180),
                                    child: _role == LoginRole.parent
                                        ? const _ParentForm(
                                            key: ValueKey('parent'),
                                          )
                                        : const _ChildForm(
                                            key: ValueKey('child'),
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          TextButton.icon(
                            onPressed: () =>
                                context.read<SessionCubit>().startDemo(),
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.textSecondary,
                              minimumSize: const Size(44, 44),
                            ),
                            icon: const Icon(
                              Icons.play_circle_outline_rounded,
                              size: 20,
                            ),
                            label: const Text('Демо без регистрации'),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.shield_outlined,
                                size: 14,
                                color: AppColors.textTertiary,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Данные видят только родители ребёнка',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: AppColors.textTertiary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Оформление

/// Мягкий градиент сверху и два размытых пятна в цветах бренда.
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) {
    Widget blob(Color c, double size) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [c, c.withValues(alpha: 0)]),
      ),
    );
    return IgnorePointer(
      child: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.center,
                colors: [AppColors.primarySoft, AppColors.background],
              ),
            ),
          ),
          Positioned(
            top: -120,
            left: -100,
            child: blob(AppColors.primary.withValues(alpha: 0.18), 320),
          ),
          Positioned(
            top: -60,
            right: -120,
            child: blob(const Color(0xFFF2A7B8).withValues(alpha: 0.35), 300),
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: AppColors.primaryDark.withValues(alpha: 0.16),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(21),
            child: Image.asset(
              'assets/branding/kidora-logo.png',
              width: 72,
              height: 72,
              excludeFromSemantics: true,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Kidora',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Где ребёнок и как он себя чувствует',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _FormCard extends StatelessWidget {
  const _FormCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140F3442),
            blurRadius: 32,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.warning),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: AppColors.warning),
            ),
          ),
        ],
      ),
    );
  }
}

/// Переключатель ролей с «плавающим» ползунком.
class _RoleSwitch extends StatelessWidget {
  const _RoleSwitch({required this.value, required this.onChanged});

  final LoginRole value;
  final ValueChanged<LoginRole> onChanged;

  @override
  Widget build(BuildContext context) {
    final isParent = value == LoginRole.parent;
    return Container(
      height: 52,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: isParent ? Alignment.centerLeft : Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1A0F3442),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Растягиваем на всю высоту, иначе подписи прилипают к верху.
          Positioned.fill(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _segment(
                  context,
                  LoginRole.parent,
                  Icons.family_restroom_rounded,
                  'Родитель',
                ),
                _segment(
                  context,
                  LoginRole.child,
                  Icons.child_care_rounded,
                  'Ребёнок',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _segment(
    BuildContext context,
    LoginRole role,
    IconData icon,
    String label,
  ) {
    final selected = role == value;
    final color = selected ? AppColors.primaryDark : AppColors.textSecondary;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: selected ? null : () => onChanged(role),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(width: 8),
              Flexible(
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 180),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: color,
                  ),
                  child: Text(label, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FormTitle extends StatelessWidget {
  const _FormTitle(this.title, this.subtitle);

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Родитель: логин + пароль (вход или регистрация)

final _loginRe = RegExp(r'^[a-z0-9][a-z0-9._-]{2,31}$');

class _ParentForm extends StatefulWidget {
  const _ParentForm({super.key});

  @override
  State<_ParentForm> createState() => _ParentFormState();
}

class _ParentFormState extends State<_ParentForm> {
  final _login = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _register = false;
  bool _loading = false;
  bool _showPassword = false;
  String? _error;
  Map<String, String> _fieldErrors = {};

  @override
  void dispose() {
    _login.dispose();
    _password.dispose();
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  String get _normalizedLogin => _login.text.trim().toLowerCase();

  bool _validate() {
    final errors = <String, String>{};
    if (!_loginRe.hasMatch(_normalizedLogin)) {
      errors['login'] = _register
          ? '3–32 символа: латиница, цифры, точка, _ или -'
          : 'Введите логин';
    }
    if (_password.text.length < 8) errors['password'] = 'Минимум 8 символов';
    if (_register &&
        _phone.text.trim().isNotEmpty &&
        !looksLikePhone(_phone.text)) {
      errors['phone'] = 'Номер в формате +7 7XX XXX XX XX';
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
    try {
      final user = _register
          ? await auth.register(
              login: _normalizedLogin,
              password: _password.text,
              name: _name.text.trim(),
              phone: _phone.text.trim(),
            )
          : await auth.login(login: _normalizedLogin, password: _password.text);
      session.signedInAsParent(user);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.field != null &&
            const {'login', 'password', 'name', 'phone'}.contains(e.field)) {
          _fieldErrors = {e.field!: e.message};
        } else {
          _error = e.message;
        }
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toggleMode() => setState(() {
    _register = !_register;
    _error = null;
    _fieldErrors = {};
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _register
              ? const _FormTitle(
                  'Новый аккаунт',
                  'Придумайте логин и пароль для входа',
                )
              : const _FormTitle(
                  'С возвращением',
                  'Войдите, чтобы видеть своих детей',
                ),
          const SizedBox(height: 20),
          LabeledField(
            label: 'Логин',
            controller: _login,
            hint: 'например, aigerim',
            prefixIcon: Icons.person_outline_rounded,
            error: _fieldErrors['login'],
            keyboardType: TextInputType.visiblePassword, // без автозамены
            autofillHints: const [AutofillHints.username],
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9._-]')),
              LengthLimitingTextInputFormatter(32),
            ],
          ),
          const SizedBox(height: 14),
          LabeledField(
            label: 'Пароль',
            controller: _password,
            hint: _register ? 'Не меньше 8 символов' : '••••••••',
            prefixIcon: Icons.lock_outline_rounded,
            error: _fieldErrors['password'],
            obscure: !_showPassword,
            autofillHints: [
              _register ? AutofillHints.newPassword : AutofillHints.password,
            ],
            textInputAction: _register
                ? TextInputAction.next
                : TextInputAction.done,
            onSubmitted: _register ? null : (_) => _submit(),
            suffix: IconButton(
              tooltip: _showPassword ? 'Скрыть пароль' : 'Показать пароль',
              icon: Icon(
                _showPassword
                    ? Icons.visibility_off_rounded
                    : Icons.visibility_rounded,
                size: 20,
                color: AppColors.textTertiary,
              ),
              onPressed: () => setState(() => _showPassword = !_showPassword),
            ),
          ),
          if (_register) ...[
            const SizedBox(height: 14),
            LabeledField(
              label: 'Ваше имя (необязательно)',
              controller: _name,
              hint: 'Например, Айгерим',
              prefixIcon: Icons.badge_outlined,
              error: _fieldErrors['name'],
              autofillHints: const [AutofillHints.name],
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 14),
            LabeledField(
              label: 'Ваш телефон (необязательно)',
              controller: _phone,
              hint: '+7 7XX XXX XX XX',
              prefixIcon: Icons.phone_outlined,
              error: _fieldErrors['phone'],
              keyboardType: TextInputType.phone,
              autofillHints: const [AutofillHints.telephoneNumber],
              inputFormatters: phoneInputFormatters,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 6),
              child: Text(
                'По этому номеру ребёнок сможет позвонить вам из приложения',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 16),
            FormErrorBanner(_error!),
          ],
          const SizedBox(height: 22),
          PrimaryButton(
            label: _register ? 'Создать аккаунт' : 'Войти',
            loading: _loading,
            onPressed: _submit,
          ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _register ? 'Уже есть аккаунт?' : 'Нет аккаунта?',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              TextButton(
                onPressed: _loading ? null : _toggleMode,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(44, 44),
                ),
                child: Text(_register ? 'Войти' : 'Зарегистрироваться'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Ребёнок: 6-значный код из приложения родителя

class _ChildForm extends StatefulWidget {
  const _ChildForm({super.key});

  @override
  State<_ChildForm> createState() => _ChildFormState();
}

class _ChildFormState extends State<_ChildForm> {
  static const _codeLen = 6;

  final _code = TextEditingController();
  final _focus = FocusNode();
  bool _loading = false;
  String? _error;
  String _last = '';

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
    _code.addListener(() {
      final t = _code.text;
      if (t != _last) setState(() => _error = null);
      // Ввели 6-ю цифру — подключаем сразу.
      if (t.length == _codeLen && _last.length != _codeLen) _submit();
      _last = t;
    });
  }

  @override
  void dispose() {
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  String get _platform =>
      kIsWeb ? 'web' : defaultTargetPlatform.name.toLowerCase();

  Future<void> _submit() async {
    if (_loading) return;
    final code = _code.text.replaceAll(RegExp(r'\D'), '');
    if (code.length != _codeLen) {
      setState(() => _error = 'Код состоит из 6 цифр');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    final session = context.read<SessionCubit>();
    try {
      final child = await sl<AuthRepository>().pairDevice(
        code: code,
        deviceName: 'Телефон ребёнка',
        platform: _platform,
      );
      session.pairedAsChild(child);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const _FormTitle(
          'Телефон ребёнка',
          'Введите код из приложения родителя: «Добавить ребёнка» → 6 цифр',
        ),
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'Код подключения',
            style: theme.textTheme.labelMedium?.copyWith(fontSize: 13),
          ),
        ),
        _CodeBoxes(
          controller: _code,
          focusNode: _focus,
          length: _codeLen,
          hasError: _error != null,
          onSubmitted: _submit,
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                _error!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.danger,
                ),
              ),
            ),
          ),
        const SizedBox(height: 22),
        PrimaryButton(
          label: 'Подключить',
          icon: Icons.link_rounded,
          loading: _loading,
          onPressed: _submit,
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 18,
                color: AppColors.primaryDark,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Телефон будет отправлять родителям местоположение, '
                  'пока приложение открыто.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Шесть ячеек под цифры поверх невидимого поля ввода:
/// клавиатура, вставка и автозаполнение кода работают как у обычного поля.
class _CodeBoxes extends StatelessWidget {
  const _CodeBoxes({
    required this.controller,
    required this.focusNode,
    required this.length,
    required this.hasError,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final int length;
  final bool hasError;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 60,
      child: Stack(
        children: [
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, v, _) {
              final text = v.text;
              return Row(
                children: [
                  for (var i = 0; i < length; i++) ...[
                    if (i > 0) SizedBox(width: i == length ~/ 2 ? 14 : 8),
                    Expanded(
                      child: _box(
                        i < text.length ? text[i] : '',
                        active:
                            focusNode.hasFocus &&
                            (i == text.length ||
                                (i == length - 1 && text.length == length)),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
          Positioned.fill(
            child: Semantics(
              label: 'Код подключения, 6 цифр',
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => onSubmitted(),
                showCursor: false,
                enableInteractiveSelection: false,
                maxLength: length,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(length),
                ],
                style: const TextStyle(color: Colors.transparent, fontSize: 1),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  counterText: '',
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _box(String digit, {required bool active}) {
    final borderColor = hasError
        ? AppColors.danger
        : active
        ? AppColors.primary
        : digit.isEmpty
        ? AppColors.divider
        : AppColors.primary.withValues(alpha: 0.4);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: digit.isEmpty ? AppColors.background : AppColors.primarySoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: active ? 2 : 1.2),
      ),
      child: ExcludeSemantics(
        child: Text(
          digit,
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: AppColors.foreground,
          ),
        ),
      ),
    );
  }
}
