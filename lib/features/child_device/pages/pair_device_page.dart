import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/di.dart';
import '../../../core/network/api_client.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../auth/cubit/session_cubit.dart';
import '../../auth/data/auth_repository.dart';

/// Телефон ребёнка вводит код, который родитель получил в своём приложении.
class PairDevicePage extends StatefulWidget {
  const PairDevicePage({super.key});

  @override
  State<PairDevicePage> createState() => _PairDevicePageState();
}

class _PairDevicePageState extends State<PairDevicePage> {
  final _code = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  String get _platform =>
      kIsWeb ? 'web' : defaultTargetPlatform.name.toLowerCase();

  Future<void> _submit() async {
    final code = _code.text.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    if (code.length != 6) {
      setState(() => _error = 'Код состоит из 6 символов');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    final session = context.read<SessionCubit>();
    final navigator = Navigator.of(context);
    try {
      final child = await sl<AuthRepository>().pairDevice(
        code: code,
        deviceName: 'Телефон ребёнка',
        platform: _platform,
      );
      session.pairedAsChild(child);
      navigator.popUntil((r) => r.isFirst);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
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
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              children: [
                Text(
                  'Подключение телефона ребёнка',
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  'Попросите родителя открыть Kidora → «Добавить ребёнка» и введите код с его экрана.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                LabeledField(
                  label: 'Код из приложения родителя',
                  controller: _code,
                  hint: 'K7M 4QP',
                  error: _error,
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9 -]')),
                    LengthLimitingTextInputFormatter(8),
                    TextInputFormatter.withFunction(
                      (_, v) => v.copyWith(text: v.text.toUpperCase()),
                    ),
                  ],
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 6,
                  ),
                ),
                const SizedBox(height: 24),
                PrimaryButton(
                  label: 'Подключить',
                  loading: _loading,
                  onPressed: _submit,
                ),
                const SizedBox(height: 16),
                Text(
                  'После подключения телефон будет отправлять родителям своё местоположение, '
                  'пока приложение открыто.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
