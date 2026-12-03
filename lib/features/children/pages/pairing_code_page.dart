import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/di.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_card.dart';
import '../../tracker/pages/tracking_page.dart';
import '../data/children_repository.dart';

/// Код привязки + ожидание, пока ребёнок введёт его на своём телефоне.
class PairingCodePage extends StatefulWidget {
  const PairingCodePage({super.key, required this.child});

  final ChildSummary child;

  @override
  State<PairingCodePage> createState() => _PairingCodePageState();
}

class _PairingCodePageState extends State<PairingCodePage> {
  final _repo = sl<ChildrenRepository>();
  PairingCode? _code;
  Timer? _poll;
  Timer? _tick;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _code = widget.child.pairingCode;
    if (_code == null || _expired) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _renew());
    }
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => _checkPaired());
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _poll?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  bool get _expired =>
      _code == null || DateTime.now().isAfter(_code!.expiresAt);

  Future<void> _renew() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final code = await _repo.newCode(widget.child.id);
      if (mounted) setState(() => _code = code);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _checkPaired() async {
    try {
      final c = await _repo.get(widget.child.id);
      // Ждём именно новое подключение: у ранее подключённого ребёнка
      // paired уже true, поэтому сравниваем время подключения.
      if (!c.paired || c.pairedAt == widget.child.pairedAt || !mounted) {
        return;
      }
      _poll?.cancel();
      HapticFeedback.mediumImpact();
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ChildTrackingPage(childId: c.id, childName: c.name),
        ),
      );
    } on ApiException {
      // Временная ошибка — попробуем на следующем тике.
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final code = _code;
    final left = code == null
        ? Duration.zero
        : code.expiresAt.difference(DateTime.now());
    final expired = _expired;

    return Scaffold(
      appBar: AppBar(title: Text(widget.child.name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text(
            'Подключите телефон ребёнка',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            'Введите этот код в Kidora на телефоне ребёнка.',
            style: theme.textTheme.bodyMedium,
          ),
          if (widget.child.paired) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.warningSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Сейчас подключено: ${widget.child.deviceName ?? 'другое устройство'}. '
                'После ввода кода оно отключится.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.warning,
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            child: Column(
              children: [
                if (_loading && code == null)
                  const SizedBox(
                    height: 56,
                    child: Center(child: CircularProgressIndicator()),
                  )
                else
                  Semantics(
                    label:
                        'Код привязки: ${code?.code.split('').join(' ') ?? 'нет'}',
                    child: ExcludeSemantics(
                      child: SelectableText(
                        code?.pretty ?? '— — —',
                        style: TextStyle(
                          fontSize: 44,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 6,
                          color: expired
                              ? AppColors.textTertiary
                              : AppColors.foreground,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                Text(
                  expired
                      ? 'Код истёк'
                      : 'Действует ещё ${left.inMinutes}:${two(left.inSeconds % 60)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: expired ? AppColors.danger : AppColors.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (code != null && !expired)
                      TextButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: code.code));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Код скопирован')),
                          );
                        },
                        icon: const Icon(Icons.copy_rounded),
                        label: const Text('Скопировать'),
                      ),
                    TextButton.icon(
                      onPressed: _loading ? null : _renew,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Новый код'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.danger,
              ),
            ),
          ],
          const SizedBox(height: 24),
          const _Step(n: 1, text: 'Установите Kidora на телефон ребёнка'),
          const _Step(n: 2, text: 'На экране входа выберите «Ребёнок»'),
          const _Step(
            n: 3,
            text: 'Введите 6 цифр и разрешите доступ к геолокации',
          ),
          const SizedBox(height: 24),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 10),
              Text(
                'Ждём подключения…',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.n, required this.text});

  final int n;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: AppColors.primarySoft,
            child: Text(
              '$n',
              style: const TextStyle(
                color: AppColors.primaryDark,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
