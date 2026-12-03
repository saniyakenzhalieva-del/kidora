import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/di.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../auth/cubit/session_cubit.dart';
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
                  '${session.parent?.name ?? ''}\n${session.parent?.phone ?? ''}',
                  style: theme.textTheme.bodySmall,
                ),
              ),
              const PopupMenuDivider(),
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
                for (final c in state.children) ...[
                  _ChildCard(child: c, onTap: () => _open(context, c)),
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
  const _ChildCard({required this.child, required this.onTap});

  final ChildSummary child;
  final VoidCallback onTap;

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
          if (c.unreadAlerts > 0)
            Badge(
              label: Text('${c.unreadAlerts}'),
              backgroundColor: AppColors.danger,
            )
          else
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textTertiary,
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
  DateTime? _birth;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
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
    setState(() {
      _saving = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    try {
      final child = await context.read<ChildrenCubit>().add(
        name: _name.text.trim(),
        birthDate: _birth,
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
