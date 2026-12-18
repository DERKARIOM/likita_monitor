import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../domain/entities/alarm.dart';
import '../../../domain/entities/vital_parameter.dart';
import '../../monitoring/cubit/monitors_cubit.dart';
import '../cubit/alarms_cubit.dart';
import 'alarm_texts.dart';

/// Reasons proposed by the mockup's acknowledgement modal.
const acknowledgeReasons = [
  'Patiente examinée, situation prise en charge',
  'Capteur repositionné ou remplacé',
  'Fausse alarme (mouvement, capteur mal posé)',
  'Autre',
];

/// Opens the acknowledgement modal for [alarm].
Future<void> showAcknowledgeDialog(BuildContext context, Alarm alarm) {
  final cubit = context.read<AlarmsCubit>();
  final monitors = context.read<MonitorsCubit>();
  return showDialog<void>(
    context: context,
    builder: (_) => BlocProvider.value(
      value: monitors,
      child: _AcknowledgeDialog(alarm: alarm, cubit: cubit),
    ),
  );
}

class _AcknowledgeDialog extends StatefulWidget {
  const _AcknowledgeDialog({required this.alarm, required this.cubit});
  final Alarm alarm;
  final AlarmsCubit cubit;

  @override
  State<_AcknowledgeDialog> createState() => _AcknowledgeDialogState();
}

class _AcknowledgeDialogState extends State<_AcknowledgeDialog> {
  String _reason = acknowledgeReasons.first;
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.alarm;
    return AlertDialog(
      icon: Icon(AlarmTexts.icon(a), color: AlarmTexts.color(a)),
      title: Text(
        "Acquitter l'alarme ${AlarmTexts.parameter(a.parameter)} · ${a.patientId}",
        style: const TextStyle(fontSize: 18),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AlarmTexts.surface(a),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  // A recovered alarm was raised before we connected: the
                  // simulator gives neither its value nor its start time,
                  // so show the live value and say so instead of guessing.
                  if (a.origin == AlarmOrigin.recovered)
                    _LiveValueFact(a)
                  else
                    _Fact('Valeur', AlarmTexts.value(a.parameter, a.value)),
                  _Fact('Seuil', AlarmTexts.condition(a)),
                  _Fact('Déclenchée', AlarmTexts.started(a)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Motif (obligatoire)',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            RadioGroup<String>(
              groupValue: _reason,
              onChanged: (v) => setState(() => _reason = v ?? _reason),
              child: Column(
                children: [
                  for (final r in acknowledgeReasons)
                    RadioListTile<String>(
                      value: r,
                      title: Text(r, style: const TextStyle(fontSize: 14)),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                ],
              ),
            ),
            TextField(
              controller: _comment,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: 'Commentaire (facultatif)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              "L'acquittement coupe le son, pas l'alarme : elle reste affichée "
              "tant que le simulateur ne signale pas sa fin. L'heure est "
              'enregistrée.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.critical),
          onPressed: () {
            widget.cubit.acknowledge(
              a.alertId,
              reason: _reason,
              comment: _comment.text,
            );
            Navigator.of(context).pop();
          },
          child: const Text("Acquitter l'alarme"),
        ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
      ),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
    ],
  );
}

/// Current reading of the alarm's parameter, updated live.
class _LiveValueFact extends StatelessWidget {
  const _LiveValueFact(this.alarm);
  final Alarm alarm;

  @override
  Widget build(BuildContext context) =>
      BlocSelector<MonitorsCubit, MonitorsState, double?>(
        selector: (state) {
          final m = state.monitors[alarm.deviceId];
          return alarm.parameter == VitalParameter.spo2
              ? m?.spo2
              : m?.temperature;
        },
        builder: (_, v) =>
            _Fact('Valeur actuelle', AlarmTexts.value(alarm.parameter, v)),
      );
}
