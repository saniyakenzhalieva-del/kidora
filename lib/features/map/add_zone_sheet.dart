import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:latlong2/latlong.dart';

import '../../core/network/api_client.dart';
import '../../core/widgets/form_widgets.dart';
import '../tracker/cubit/tracker_cubit.dart';
import '../tracker/data/models/tracker_models.dart';
import '../tracker/tracker_ui.dart';

Future<void> showAddZoneSheet(BuildContext context, LatLng center) {
  final cubit = context.read<TrackerCubit>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => BlocProvider.value(
      value: cubit,
      child: _AddZoneSheet(center: center),
    ),
  );
}

class _AddZoneSheet extends StatefulWidget {
  const _AddZoneSheet({required this.center});

  final LatLng center;

  @override
  State<_AddZoneSheet> createState() => _AddZoneSheetState();
}

class _AddZoneSheetState extends State<_AddZoneSheet> {
  final _name = TextEditingController();
  ZoneKind _kind = ZoneKind.home;
  double _radius = 100;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim().isEmpty ? _kind.label : _name.text.trim();
    setState(() {
      _saving = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<TrackerCubit>().addZone(
        name: name,
        kind: _kind,
        center: widget.center,
        radius: _radius,
      );
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text('Зона «$name» добавлена')));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
          Text('Новая безопасная зона', style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Придёт уведомление, когда ребёнок войдёт в зону или выйдет из неё.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final k in ZoneKind.values)
                ChoiceChip(
                  avatar: Icon(
                    k.icon,
                    size: 18,
                    color: _kind == k ? Colors.white : k.color,
                  ),
                  label: Text(k.label),
                  selected: _kind == k,
                  showCheckmark: false,
                  selectedColor: k.color,
                  labelStyle: TextStyle(
                    color: _kind == k ? Colors.white : null,
                    fontWeight: FontWeight.w500,
                  ),
                  onSelected: (_) => setState(() => _kind = k),
                ),
            ],
          ),
          const SizedBox(height: 16),
          LabeledField(
            label: 'Название',
            controller: _name,
            hint: _kind.label,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
          ),
          const SizedBox(height: 16),
          Text(
            'Радиус: ${_radius.round()} м',
            style: theme.textTheme.labelMedium?.copyWith(fontSize: 13),
          ),
          Slider(
            value: _radius,
            min: 30,
            max: 1000,
            divisions: 97,
            label: '${_radius.round()} м',
            onChanged: (v) => setState(() => _radius = v),
          ),
          if (_error != null) ...[
            FormErrorBanner(_error!),
            const SizedBox(height: 12),
          ],
          PrimaryButton(
            label: 'Сохранить зону',
            loading: _saving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
