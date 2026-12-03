import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/theme/app_colors.dart';
import '../features/assistant/assistant_page.dart';
import '../features/health/health_page.dart';
import '../features/home/home_page.dart';
import '../features/map/map_page.dart';
import '../features/tracker/cubit/tracker_cubit.dart';
import '../features/tracker/data/models/tracker_models.dart';

class ShellPage extends StatefulWidget {
  const ShellPage({super.key, this.leading});

  /// Кнопка слева в шапке главной (назад / выход из демо).
  final Widget? leading;

  @override
  State<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends State<ShellPage> {
  int _index = 0;

  void _open(int i) => setState(() => _index = i);

  void _onNewAlert(BuildContext context, AlertEvent alert) {
    if (alert.type == AlertType.sos) {
      HapticFeedback.heavyImpact();
      _open(0);
      return;
    }
    // Сообщения ребёнка показываем всегда, прочие info — только в ленте.
    if (alert.severity == AlertSeverity.info &&
        alert.type != AlertType.checkin) {
      return;
    }
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: alert.severity == AlertSeverity.critical
              ? AppColors.danger
              : AppColors.foreground,
          content: Text('${alert.title}. ${alert.message}'),
          action: SnackBarAction(
            label: 'Карта',
            textColor: Colors.white,
            onPressed: () => _open(1),
          ),
          duration: const Duration(seconds: 5),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<TrackerCubit, TrackerSnapshot>(
      listenWhen: (a, b) =>
          b.alerts.isNotEmpty &&
          (a.alerts.isEmpty || a.alerts.first.id != b.alerts.first.id),
      listener: (context, s) => _onNewAlert(context, s.alerts.first),
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: [
            HomePage(onOpenTab: _open, leading: widget.leading),
            const MapPage(),
            const HealthPage(),
            const AssistantPage(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _open,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Главная',
            ),
            NavigationDestination(
              icon: Icon(Icons.map_outlined),
              selectedIcon: Icon(Icons.map_rounded),
              label: 'Карта',
            ),
            NavigationDestination(
              icon: Icon(Icons.monitor_heart_outlined),
              selectedIcon: Icon(Icons.monitor_heart_rounded),
              label: 'Здоровье',
            ),
            NavigationDestination(
              icon: Icon(Icons.auto_awesome_outlined),
              selectedIcon: Icon(Icons.auto_awesome),
              label: 'AI',
            ),
          ],
        ),
      ),
    );
  }
}
