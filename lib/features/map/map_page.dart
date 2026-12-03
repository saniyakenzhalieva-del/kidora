import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../tracker/cubit/tracker_cubit.dart';
import '../tracker/data/models/tracker_models.dart';
import 'add_zone_sheet.dart';
import 'map_layers.dart';
import 'visit_tile.dart';

class MapPage extends StatefulWidget {
  const MapPage({super.key});

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  final _map = MapController();
  bool _follow = true;
  bool _showRoute = true;
  bool _ready = false;

  void _recenter(TrackerSnapshot s) {
    setState(() => _follow = true);
    if (_ready) _map.move(s.position, 16);
  }

  void _fitRoute(TrackerSnapshot s) {
    setState(() => _follow = false);
    _map.fitCamera(
      CameraFit.coordinates(
        coordinates: [for (final p in s.route) p.position],
        padding: EdgeInsets.fromLTRB(
          40,
          140,
          40,
          MediaQuery.sizeOf(context).height * _TimelineSheet.initialSize + 40,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<TrackerCubit, TrackerSnapshot>(
      listenWhen: (a, b) => a.position != b.position,
      listener: (_, s) {
        if (_follow && _ready) _map.move(s.position, _map.camera.zoom);
      },
      builder: (context, s) {
        final alarm = s.sosActive || s.currentZone == null;
        return LayoutBuilder(
          builder: (context, box) {
            // Контролы висят над шторкой в её начальном положении.
            final overSheet = box.maxHeight * _TimelineSheet.initialSize + 16;
            return Stack(
              children: [
                Positioned.fill(
                  child: FlutterMap(
                    mapController: _map,
                    options: MapOptions(
                      initialCenter: s.position,
                      initialZoom: 15.5,
                      onMapReady: () => _ready = true,
                      onLongPress: (_, point) =>
                          showAddZoneSheet(context, point),
                      onPositionChanged: (_, hasGesture) {
                        if (hasGesture && _follow) {
                          setState(() => _follow = false);
                        }
                      },
                    ),
                    children: [
                      osmTiles(),
                      zonesLayer(s.zones),
                      if (_showRoute) routeLayer(s.route),
                      zonePinsLayer(s.zones),
                      childLayer(s.position, s.child.initial, alarm: alarm),
                    ],
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Row(
                        children: [
                          Expanded(child: _PlaceChip(snapshot: s)),
                          const SizedBox(width: 10),
                          _RoundButton(
                            icon: _showRoute
                                ? Icons.route_rounded
                                : Icons.route_outlined,
                            tooltip: _showRoute
                                ? 'Скрыть маршрут'
                                : 'Показать маршрут',
                            active: _showRoute,
                            onTap: () =>
                                setState(() => _showRoute = !_showRoute),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 16,
                  bottom: overSheet,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _RoundButton(
                        icon: Icons.zoom_out_map_rounded,
                        tooltip: 'Весь маршрут',
                        onTap: () => _fitRoute(s),
                      ),
                      const SizedBox(height: 10),
                      _RoundButton(
                        icon: _follow
                            ? Icons.my_location_rounded
                            : Icons.location_searching_rounded,
                        tooltip: 'К ребёнку',
                        active: _follow,
                        onTap: () => _recenter(s),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: 16,
                  bottom: overSheet,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      '© OpenStreetMap',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
                _TimelineSheet(snapshot: s),
              ],
            );
          },
        );
      },
    );
  }
}

class _PlaceChip extends StatelessWidget {
  const _PlaceChip({required this.snapshot});

  final TrackerSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final inZone = snapshot.currentZone != null;
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Icon(
            inZone ? Icons.verified_user_rounded : Icons.warning_rounded,
            color: inZone ? AppColors.accent : AppColors.danger,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  snapshot.placeLabel,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '±${snapshot.accuracy.round()} м · ${formatAgo(snapshot.device.lastSync)}',
                  style: theme.textTheme.labelMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? AppColors.primary : Colors.white,
      shape: const CircleBorder(),
      elevation: 3,
      shadowColor: const Color(0x330F3442),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        icon: Icon(icon, color: active ? Colors.white : AppColors.foreground),
      ),
    );
  }
}

class _TimelineSheet extends StatelessWidget {
  const _TimelineSheet({required this.snapshot});

  final TrackerSnapshot snapshot;

  static const initialSize = 0.3;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = snapshot;
    final visits = s.visits.reversed.toList();
    final places = s.visits
        .where((v) => !v.isMoving)
        .map((v) => v.title)
        .toSet()
        .length;

    return DraggableScrollableSheet(
      initialChildSize: initialSize,
      minChildSize: 0.14,
      maxChildSize: 0.85,
      snap: true,
      snapSizes: const [initialSize],
      builder: (context, controller) => DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Color(0x220F3442),
              blurRadius: 20,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          children: [
            Center(
              child: Container(
                width: 36,
                height: 5,
                decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text('Маршрут за сегодня', style: theme.textTheme.titleLarge),
            const SizedBox(height: 2),
            Text(
              'Удерживайте палец на карте, чтобы добавить безопасную зону',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _Stat(
                  label: 'Пройдено',
                  value: formatDistance(s.distanceToday),
                ),
                const SizedBox(width: 10),
                _Stat(label: 'Мест', value: '$places'),
                const SizedBox(width: 10),
                _Stat(label: 'Шагов', value: formatSteps(s.vitals.steps)),
              ],
            ),
            const SizedBox(height: 16),
            AppCard(
              padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
              child: Column(
                children: [
                  for (var i = 0; i < visits.length; i++)
                    VisitTile(
                      visit: visits[i],
                      now: s.updatedAt,
                      isFirst: i == 0,
                      isLast: i == visits.length - 1,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: theme.textTheme.titleMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text(label, style: theme.textTheme.labelMedium),
          ],
        ),
      ),
    );
  }
}
