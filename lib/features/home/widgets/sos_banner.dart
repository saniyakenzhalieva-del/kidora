import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../tracker/cubit/tracker_cubit.dart';
import '../../tracker/data/models/tracker_models.dart';

class SosBanner extends StatelessWidget {
  const SosBanner({super.key, required this.snapshot, required this.onOpenMap});

  final TrackerSnapshot snapshot;
  final VoidCallback onOpenMap;

  @override
  Widget build(BuildContext context) {
    final sos = snapshot.alerts
        .where((a) => a.type == AlertType.sos)
        .firstOrNull;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.danger,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(
              color: Color(0x40DC2626),
              blurRadius: 18,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.sos_rounded, color: Colors.white, size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${snapshot.child.name} нажала SOS',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (sos != null)
                  Text(
                    formatTime(sos.time),
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${snapshot.placeLabel} · обновлено ${formatAgo(snapshot.device.lastSync)}',
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.danger,
                    ),
                    onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Звонки на устройство появятся позже'),
                      ),
                    ),
                    icon: const Icon(Icons.call_rounded),
                    label: const Text('Позвонить'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white70),
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: onOpenMap,
                    icon: const Icon(Icons.map_rounded),
                    label: const Text('На карте'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Center(
              child: TextButton(
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: () => context.read<TrackerCubit>().resolveSos(),
                child: const Text('Ребёнок в безопасности — снять тревогу'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
