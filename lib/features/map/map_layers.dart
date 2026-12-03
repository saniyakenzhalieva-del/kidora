import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../tracker/data/models/tracker_models.dart';
import '../tracker/tracker_ui.dart';

TileLayer osmTiles() => TileLayer(
  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  userAgentPackageName: 'kz.kidora.app',
);

CircleLayer zonesLayer(List<SafeZone> zones) => CircleLayer(
  circles: [
    for (final z in zones)
      CircleMarker(
        point: z.center,
        radius: z.radius,
        useRadiusInMeter: true,
        color: z.kind.color.withValues(alpha: 0.12),
        borderColor: z.kind.color.withValues(alpha: 0.7),
        borderStrokeWidth: 1.5,
      ),
  ],
);

MarkerLayer zonePinsLayer(List<SafeZone> zones) => MarkerLayer(
  markers: [
    for (final z in zones)
      Marker(
        point: z.center,
        width: 32,
        height: 32,
        child: Semantics(
          label: 'Зона: ${z.name}',
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: z.kind.color, width: 2),
            ),
            child: Icon(z.kind.icon, size: 16, color: z.kind.color),
          ),
        ),
      ),
  ],
);

PolylineLayer routeLayer(List<TrackPoint> route) => PolylineLayer(
  polylines: [
    Polyline(
      points: [for (final p in route) p.position],
      strokeWidth: 4,
      color: AppColors.primary.withValues(alpha: 0.85),
      borderStrokeWidth: 2,
      borderColor: Colors.white,
    ),
  ],
);

MarkerLayer childLayer(LatLng position, String initial, {bool alarm = false}) =>
    MarkerLayer(
      markers: [
        Marker(
          point: position,
          width: 88,
          height: 88,
          child: ChildMarker(initial: initial, alarm: alarm),
        ),
      ],
    );

/// Аватар ребёнка с мягкой пульсацией, показывающей «живую» точку.
class ChildMarker extends StatefulWidget {
  const ChildMarker({super.key, required this.initial, this.alarm = false});

  final String initial;
  final bool alarm;

  @override
  State<ChildMarker> createState() => _ChildMarkerState();
}

class _ChildMarkerState extends State<ChildMarker>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.alarm ? AppColors.danger : AppColors.primary;
    return Semantics(
      label: 'Текущее местоположение ребёнка',
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _c,
            builder: (_, _) => Transform.scale(
              scale: 0.45 + _c.value * 0.55,
              child: Opacity(
                opacity: (1 - _c.value) * 0.5,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                  ),
                ),
              ),
            ),
          ),
          ChildAvatar(initial: widget.initial, size: 42, ring: true),
        ],
      ),
    );
  }
}
