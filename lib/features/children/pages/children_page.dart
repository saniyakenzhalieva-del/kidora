import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/di.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/phone.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../auth/cubit/session_cubit.dart';
import '../../auth/data/auth_repository.dart';
import '../../tracker/pages/tracking_page.dart';
import '../cubit/children_cubit.dart';
import '../data/children_repository.dart';
import 'pairing_code_page.dart';

class ChildrenPage extends StatelessWidget {
  const ChildrenPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ChildrenCubit(sl<ChildrenRepository>())..load(),
      child: const _ChildrenView(),
    );
  }
}

class _ChildrenView extends StatelessWidget {
  const _ChildrenView();

  /// Новый код для ребёнка: телефон вышел из аккаунта или его сменили.
  Future<void> _repair(BuildContext context, ChildSummary c) async {
    final cubit = context.read<ChildrenCubit>();
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => PairingCodePage(child: c)));
    await cubit.load(silent: true);
  }

  Future<void> _remove(BuildContext context, ChildSummary c) async {
    final cubit = context.read<ChildrenCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Удалить ${c.name}?'),
        content: const Text(
          'Маршруты, места и события ребёнка удалятся, а его телефон отключится. '
          'Это нельзя отменить.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await cubit.remove(c.id);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _open(BuildContext context, ChildSummary c) async {
    final cubit = context.read<ChildrenCubit>();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => c.paired
            ? ChildTrackingPage(childId: c.id, childName: c.name)
            : PairingCodePage(child: c),
      ),
    );
    await cubit.load(silent: true);
  }

  Future<void> _add(BuildContext context) async {
    final cubit = context.read<ChildrenCubit>();
    final child = await showModalBottomSheet<ChildSummary>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          BlocProvider.value(value: cubit, child: const _AddChildSheet()),
    );
    if (child != null && context.mounted) await _open(context, child);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionCubit>().state;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Мои дети'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Профиль',
            icon: const Icon(Icons.account_circle_rounded),
            onSelected: (v) async {
              if (v == 'phone') {
                await showDialog<void>(
                  context: context,
                  builder: (_) => BlocProvider.value(
                    value: context.read<SessionCubit>(),
                    child: _PhoneDialog(initial: session.parent?.phone),
                  ),
                );
                return;
              }
              if (v != 'logout') return;
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Выйти из аккаунта?'),
                  content: const Text(
                    'Уведомления о детях перестанут приходить на это устройство.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Отмена'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.danger,
                      ),
                      child: const Text('Выйти'),
                    ),
                  ],
                ),
              );
              if (ok == true && context.mounted) {
                await context.read<SessionCubit>().logout();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                enabled: false,
                child: Text(
                  '${session.parent?.name ?? ''}\n${session.parent?.login ?? ''}',
                  style: theme.textTheme.bodySmall,
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'phone',
                child: Row(
                  children: [
                    const Icon(Icons.phone_outlined, size: 20),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        session.parent?.phone == null
                            ? 'Добавить мой телефон'
                            : 'Мой телефон: ${formatPhone(session.parent!.phone!)}',
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'logout',
                child: Text('Выйти', style: TextStyle(color: AppColors.danger)),
              ),
            ],
          ),
        ],
      ),
      body: BlocBuilder<ChildrenCubit, ChildrenState>(
        builder: (context, state) {
          if (state.loading && state.children.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.error != null && state.children.isEmpty) {
            return _Message(
              icon: Icons.cloud_off_rounded,
              title: 'Нет связи с сервером',
              text: state.error!,
              action: FilledButton(
                onPressed: () => context.read<ChildrenCubit>().load(),
                child: const Text('Повторить'),
              ),
            );
          }
          if (state.children.isEmpty) {
            return _Message(
              icon: Icons.child_care_rounded,
              title: 'Добавьте ребёнка',
              text: 'Вы получите код. Введите его в Kidora на телефоне ребёнка — и увидите его на карте.',
              action: FilledButton.icon(
                onPressed: () => _add(context),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Добавить ребёнка'),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () => context.read<ChildrenCubit>().load(silent: true),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              children: [
                if (session.parent != null && session.parent!.phone == null)
                  const _PhoneHint(),
                for (final c in state.children) ...[
                  _ChildCard(
                    child: c,
                    onTap: () => _open(context, c),
                    onRepair: () => _repair(context, c),
                    onRemove: () => _remove(context, c),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          );
        },
      ),
      floatingActionButton: BlocBuilder<ChildrenCubit, ChildrenState>(
        builder: (context, state) => state.children.isEmpty
            ? const SizedBox.shrink()
            : FloatingActionButton.extended(
                onPressed: () => _add(context),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Добавить'),
              ),
      ),
    );
  }
}

class _ChildCard extends StatelessWidget {
  const _ChildCard({
    required this.child,
    required this.onTap,
    required this.onRepair,
    required this.onRemove,
  });

  final ChildSummary child;
  final VoidCallback onTap;
  final VoidCallback onRepair;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = child;
    final (String status, Color color, IconData icon) = switch (c) {
      _ when c.sosActive => (
        'SOS! Требуется внимание',
        AppColors.danger,
        Icons.sos_rounded,
      ),
      _ when !c.paired => (
        'Ожидает подключения устройства',
        AppColors.warning,
        Icons.link_rounded,
      ),
      _ when c.lastSeenAt == null => (
        'Ждём первую точку',
        AppColors.textSecondary,
        Icons.schedule_rounded,
      ),
      _ when c.zoneName != null => (
        c.zoneName!,
        AppColors.accent,
        Icons.verified_user_rounded,
      ),
      _ => ('Вне безопасных зон', AppColors.warning, Icons.place_rounded),
    };
    final meta = [
      if (c.age != null) '${c.age} лет',
      if (c.lastSeenAt != null) formatAgo(c.lastSeenAt!),
      if (c.battery != null) '${c.battery}%',
    ].join(' · ');

    return AppCard(
      onTap: onTap,
      color: c.sosActive ? AppColors.dangerSoft : AppColors.surface,
      child: Row(
        children: [
          ChildAvatar(initial: c.name.isEmpty ? '?' : c.name[0], size: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(c.name, style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(icon, size: 16, color: color),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        status,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: color,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                if (meta.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(meta, style: theme.textTheme.bodySmall),
                ],
              ],
            ),
          ),
          if (c.phone != null)
            IconButton(
              tooltip: 'Позвонить: ${c.name}',
              onPressed: () => callPhone(context, c.phone!),
              icon: const Icon(Icons.call_rounded),
              style: IconButton.styleFrom(
                foregroundColor: AppColors.accent,
                backgroundColor: AppColors.accentSoft,
                minimumSize: const Size(44, 44),
              ),
            ),
          if (c.phone != null) const SizedBox(width: 6),
          if (c.unreadAlerts > 0)
            Badge(
              label: Text('${c.unreadAlerts}'),
              backgroundColor: AppColors.danger,
            ),
          PopupMenuButton<String>(
            tooltip: 'Действия: ${c.name}',
            icon: const Icon(
              Icons.more_vert_rounded,
              color: AppColors.textTertiary,
            ),
            onSelected: (v) => v == 'repair' ? onRepair() : onRemove(),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'repair',
                child: Row(
                  children: [
                    const Icon(Icons.qr_code_2_rounded, size: 20),
                    const SizedBox(width: 12),
                    Text(
                      c.paired
                          ? 'Подключить телефон заново'
                          : 'Код подключения',
                    ),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'remove',
                child: Row(
                  children: [
                    Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: AppColors.danger,
                    ),
                    SizedBox(width: 12),
                    Text(
                      'Удалить ребёнка',
                      style: TextStyle(color: AppColors.danger),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.text,
    required this.action,
  });

  final IconData icon;
  final String title;
  final String text;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: AppColors.primary),
            const SizedBox(height: 16),
            Text(
              title,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              text,
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            action,
          ],
        ),
      ),
    );
  }
}

class _AddChildSheet extends StatefulWidget {
  const _AddChildSheet();

  @override
  State<_AddChildSheet> createState() => _AddChildSheetState();
}

class _AddChildSheetState extends State<_AddChildSheet> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  DateTime? _birth;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _birth ?? DateTime(now.year - 5, now.month, now.day),
      firstDate: DateTime(now.year - 17),
      lastDate: now,
      helpText: 'Дата рождения',
    );
    if (d != null) setState(() => _birth = d);
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Введите имя ребёнка');
      return;
    }
    if (_phone.text.trim().isNotEmpty && !looksLikePhone(_phone.text)) {
      setState(() => _error = 'Номер в формате +7 7XX XXX XX XX');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    try {
      final child = await context.read<ChildrenCubit>().add(
        name: _name.text.trim(),
        birthDate: _birth,
        phone: _phone.text.trim(),
      );
      navigator.pop(child);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = _birth;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Новый ребёнок', style: theme.textTheme.titleLarge),
          const SizedBox(height: 16),
          LabeledField(
            label: 'Имя',
            controller: _name,
            hint: 'Например, Айлин',
            textCapitalization: TextCapitalization.words,
          ),
          const SizedBox(height: 16),
          LabeledField(
            label: 'Телефон ребёнка (необязательно)',
            controller: _phone,
            hint: '+7 7XX XXX XX XX',
            prefixIcon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
            inputFormatters: phoneInputFormatters,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 16),
          Text(
            'Дата рождения (необязательно)',
            style: theme.textTheme.labelMedium?.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.cake_rounded),
            label: Text(
              b == null
                  ? 'Выбрать дату'
                  : '${two(b.day)}.${two(b.month)}.${b.year}',
            ),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            FormErrorBanner(_error!),
          ],
          const SizedBox(height: 20),
          PrimaryButton(
            label: 'Добавить и получить код',
            loading: _saving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}

/// Напоминание добавить свой номер — без него ребёнок не сможет позвонить.
class _PhoneHint extends StatelessWidget {
  const _PhoneHint();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        color: AppColors.primarySoft,
        onTap: () => showDialog<void>(
          context: context,
          builder: (_) => BlocProvider.value(
            value: context.read<SessionCubit>(),
            child: const _PhoneDialog(),
          ),
        ),
        child: Row(
          children: [
            const IconBadge(
              icon: Icons.phone_in_talk_rounded,
              color: AppColors.primaryDark,
              background: Colors.white,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Добавьте свой номер',
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(
                    'Тогда ребёнок сможет позвонить вам одной кнопкой',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.primaryDark,
            ),
          ],
        ),
      ),
    );
  }
}

class _PhoneDialog extends StatefulWidget {
  const _PhoneDialog({this.initial});

  final String? initial;

  @override
  State<_PhoneDialog> createState() => _PhoneDialogState();
}

class _PhoneDialogState extends State<_PhoneDialog> {
  late final _phone = TextEditingController(
    text: widget.initial == null ? '+7 ' : formatPhone(widget.initial!),
  );
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save({bool remove = false}) async {
    final value = remove ? '' : _phone.text.trim();
    if (!remove && !looksLikePhone(value)) {
      setState(() => _error = 'Номер в формате +7 7XX XXX XX XX');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final session = context.read<SessionCubit>();
    final navigator = Navigator.of(context);
    try {
      final user = await sl<AuthRepository>().updatePhone(value);
      session.signedInAsParent(user);
      navigator.pop();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Мой телефон'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('По этому номеру ребёнок позвонит вам из приложения.'),
          const SizedBox(height: 16),
          LabeledField(
            label: 'Номер',
            controller: _phone,
            hint: '+7 7XX XXX XX XX',
            prefixIcon: Icons.phone_outlined,
            error: _error,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            inputFormatters: phoneInputFormatters,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
          ),
        ],
      ),
      actions: [
        if (widget.initial != null)
          TextButton(
            onPressed: _saving ? null : () => _save(remove: true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Удалить'),
          ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Сохранить'),
        ),
      ],
    );
  }
}
