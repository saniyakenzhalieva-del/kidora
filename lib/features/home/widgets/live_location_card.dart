import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_card.dart';
import '../../map/map_layers.dart';
import '../../tracker/cubit/tracker_cubit.dart';
import '../../tracker/data/models/tracker_models.dart';
import '../../tracker/tracker_ui.dart';

/// Мини-карта с текущей точкой ребёнка и статусом зоны.
class LiveLocationCard extends StatefulWidget {
  const LiveLocationCard({
    super.key,
    required this.snapshot,
    required this.onOpenMap,
  });

  final TrackerSnapshot snapshot;
  final VoidCallback onOpenMap;

  @override
  State<LiveLocationCard> createState() => _LiveLocationCardState();
}

class _LiveLocationCardState extends State<LiveLocationCard> {
  final _map = MapController();
  bool _ready = false;
  bool _refreshing = false;

  @override
  void didUpdateWidget(LiveLocationCard old) {
    super.didUpdateWidget(old);
    if (_ready && old.snapshot.position != widget.snapshot.position) {
      _map.move(widget.snapshot.position, _map.camera.zoom);
    }
  }

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    await context.read<TrackerCubit>().requestLocation();
    if (!mounted) return;
    setState(() => _refreshing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Местоположение обновлено'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.snapshot;
    final theme = Theme.of(context);
    final zone = s.currentZone;
    final visit = s.visits.last;
    final inZone = zone != null;

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 180,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _map,
                  options: MapOptions(
                    initialCenter: s.position,
                    initialZoom: 15.5,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.none,
                    ),
                    onMapReady: () => _ready = true,
                    onTap: (_, _) => widget.onOpenMap(),
                  ),
                  children: [
                    osmTiles(),
                    zonesLayer(s.zones),
                    childLayer(
                      s.position,
                      s.child.initial,
                      alarm: s.sosActive || !inZone,
                    ),
                  ],
                ),
                Positioned(
                  left: 12,
                  top: 12,
                  child: StatusPill(
                    label: inZone ? 'В безопасной зоне' : 'Вне зоны',
                    icon: inZone
                        ? Icons.verified_user_rounded
                        : Icons.warning_rounded,
                    color: inZone ? AppColors.accent : AppColors.danger,
                    background: inZone
                        ? AppColors.accentSoft
                        : AppColors.dangerSoft,
                  ),
                ),
                Positioned(
                  right: 12,
                  top: 12,
                  child: Semantics(
                    button: true,
                    label: 'Открыть карту',
                    child: Material(
                      color: Colors.white,
                      shape: const CircleBorder(),
                      child: IconButton(
                        onPressed: widget.onOpenMap,
                        icon: const Icon(Icons.open_in_full_rounded, size: 20),
                        tooltip: 'Открыть карту',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: Row(
              children: [
                IconBadge(
                  icon: zone?.kind.icon ?? Icons.place_rounded,
                  color: zone?.kind.color ?? AppColors.danger,
                  background: (zone?.kind.color ?? AppColors.danger).withValues(
                    alpha: 0.12,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.placeLabel, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        'С ${formatTime(visit.start)} · ±${s.accuracy.round()} м · ${formatAgo(s.device.lastSync)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                _refreshing
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.4),
                        ),
                      )
                    : IconButton(
                        tooltip: 'Обновить местоположение',
                        onPressed: _refresh,
                        icon: const Icon(
                          Icons.my_location_rounded,
                          color: AppColors.primary,
                        ),
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
