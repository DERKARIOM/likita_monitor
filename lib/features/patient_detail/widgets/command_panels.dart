import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/monitor_snapshot.dart';
import '../../../domain/entities/monitor_command.dart';
import '../../../domain/entities/threshold_rule.dart';
import '../../../domain/entities/vital_parameter.dart';
import '../cubit/commands_cubit.dart';
import '../logic/threshold_input.dart';

/// Section card used on the detail screen.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

/// Editable threshold definition of the three simulator thresholds.
class _RuleSpec {
  const _RuleSpec(
    this.parameter,
    this.operator,
    this.label,
    this.min,
    this.max,
    this.step,
    this.fallback,
  );
  final VitalParameter parameter;
  final ThresholdOperator operator;
  final String label;
  final double min;
  final double max;
  final double step;

  /// Proposed value when re-enabling a removed threshold (the simulator's
  /// own default for that rule).
  final double fallback;

  int get decimals => step < 1 ? 1 : 0;
}

const _rules = [
  _RuleSpec(
    VitalParameter.spo2,
    ThresholdOperator.lt,
    'SpO2 · alarme si <',
    50,
    100,
    1,
    90,
  ),
  _RuleSpec(
    VitalParameter.temperature,
    ThresholdOperator.lt,
    'Température · alarme si <',
    25,
    45,
    0.1,
    35,
  ),
  _RuleSpec(
    VitalParameter.temperature,
    ThresholdOperator.gt,
    'Température · alarme si >',
    25,
    45,
    0.1,
    38.5,
  ),
];

/// "Seuils d'alarme": edit locally, then "Appliquer" sends one
/// `set-threshold` / `remove-threshold` command per changed rule.
class ThresholdsEditor extends StatefulWidget {
  const ThresholdsEditor({super.key, required this.snapshot});

  /// Confirmed simulator state; null when the status endpoint is unknown.
  final MonitorSnapshot? snapshot;

  @override
  State<ThresholdsEditor> createState() => _ThresholdsEditorState();
}

class _ThresholdsEditorState extends State<ThresholdsEditor> {
  /// Draft values by rule key; null value = threshold removed.
  final Map<String, double?> _draft = {};

  double? _confirmed(_RuleSpec r) =>
      widget.snapshot?.threshold(r.parameter, r.operator)?.value;

  String _key(_RuleSpec r) => ThresholdRule.keyOf(r.parameter, r.operator);

  double? _current(_RuleSpec r) =>
      _draft.containsKey(_key(r)) ? _draft[_key(r)] : _confirmed(r);

  bool get _dirty => _rules.any((r) => _current(r) != _confirmed(r));

  void _apply() {
    final cubit = context.read<CommandsCubit>();
    for (final r in _rules) {
      final v = _current(r);
      if (v == _confirmed(r)) continue;
      cubit.send(
        v == null
            ? RemoveThresholdCommand(r.parameter, r.operator)
            : SetThresholdCommand(
                ThresholdRule(
                  parameter: r.parameter,
                  operator: r.operator,
                  value: v,
                ),
              ),
      );
    }
    setState(_draft.clear);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.snapshot == null) {
      return const Text(
        'Seuils actuels inconnus : état du simulateur indisponible.',
        style: TextStyle(color: AppColors.textSecondary),
      );
    }
    return Column(
      children: [
        for (final r in _rules) _row(r),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: _dirty ? () => setState(_draft.clear) : null,
              child: const Text('Annuler'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _dirty ? _apply : null,
              child: const Text('Appliquer'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _row(_RuleSpec r) {
    final v = _current(r);
    final enabled = v != null;
    final changed = v != _confirmed(r);
    void set(double? value) => setState(() => _draft[_key(r)] = value);
    // Round to the step's precision so 38.5 + 0.1 is sent as 38.6, not
    // 38.600000000000001.
    double clampRound(double x) => double.parse(
      ((x.clamp(r.min, r.max) / r.step).round() * r.step).toStringAsFixed(
        r.decimals,
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Switch(
            value: enabled,
            onChanged: (on) => set(on ? (_confirmed(r) ?? r.fallback) : null),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.label, style: const TextStyle(fontSize: 13)),
                Text(
                  _confirmed(r) == null
                      ? 'actuel : désactivé'
                      : 'actuel : ${formatThresholdValue(r.parameter, _confirmed(r)!)}',
                  style: TextStyle(
                    fontSize: 11,
                    color: changed
                        ? AppColors.primary
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Diminuer',
            onPressed: enabled ? () => set(clampRound(v - r.step)) : null,
            icon: const Icon(Icons.remove_circle_outline),
          ),
          // Tapping the value opens a numeric field, so a far-away value
          // (e.g. 30 °C from 35 °C) does not take 50 taps on the stepper.
          InkWell(
            onTap: enabled ? () => _typeValue(r, v, set) : null,
            borderRadius: BorderRadius.circular(6),
            child: Container(
              width: 64,
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: enabled
                  ? const BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: AppColors.textSecondary),
                      ),
                    )
                  : null,
              child: Text(
                enabled ? formatThresholdValue(r.parameter, v) : '—',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: changed ? AppColors.primary : AppColors.textPrimary,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Augmenter',
            onPressed: enabled ? () => set(clampRound(v + r.step)) : null,
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
    );
  }

  Future<void> _typeValue(
    _RuleSpec r,
    double current,
    void Function(double?) set,
  ) async {
    final value = await showDialog<double>(
      context: context,
      builder: (_) => _ThresholdInputDialog(spec: r, initial: current),
    );
    if (value != null && mounted) set(value);
  }
}

/// Numeric entry for one threshold; returns the validated value.
class _ThresholdInputDialog extends StatefulWidget {
  const _ThresholdInputDialog({required this.spec, required this.initial});
  final _RuleSpec spec;
  final double initial;

  @override
  State<_ThresholdInputDialog> createState() => _ThresholdInputDialogState();
}

class _ThresholdInputDialogState extends State<_ThresholdInputDialog> {
  late final _controller = TextEditingController(text: _plain(widget.initial));
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _unit => widget.spec.parameter == VitalParameter.spo2 ? '%' : '°C';

  /// Number without unit, French decimal comma ("35,0").
  String _plain(double v) =>
      v.toStringAsFixed(widget.spec.decimals).replaceAll('.', ',');

  void _submit() {
    final r = widget.spec;
    final value = parseThresholdInput(
      _controller.text,
      min: r.min,
      max: r.max,
      decimals: r.decimals,
    );
    if (value == null) {
      setState(
        () => _error =
            'Entrez une valeur entre ${_plain(r.min)} et ${_plain(r.max)} $_unit',
      );
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.spec.label, style: const TextStyle(fontSize: 18)),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.numberWithOptions(
          decimal: widget.spec.decimals > 0,
        ),
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          suffixText: _unit,
          errorText: _error,
          helperText:
              'Entre ${_plain(widget.spec.min)} et ${_plain(widget.spec.max)} $_unit',
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Valider')),
      ],
    );
  }
}

/// Start/stop and parameter toggles. Displayed state is the *confirmed*
/// simulator state; pending commands are shown separately in the journal.
class MonitorControls extends StatelessWidget {
  const MonitorControls({super.key, required this.snapshot});

  final MonitorSnapshot? snapshot;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CommandsCubit>();
    final s = snapshot;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                s == null
                    ? 'État du moniteur inconnu'
                    : s.running
                    ? 'Envoi des mesures : en cours'
                    : 'Envoi des mesures : arrêté',
              ),
            ),
            if (s == null || s.running)
              OutlinedButton.icon(
                onPressed: () => cubit.send(const StopCommand()),
                icon: const Icon(Icons.stop_circle_outlined),
                label: const Text("Arrêter l'envoi"),
              ),
            if (s == null || !s.running) ...[
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: () => cubit.send(const StartCommand()),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Démarrer'),
              ),
            ],
          ],
        ),
        const Divider(height: 20),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Mesure SpO2'),
          subtitle: Text(
            s == null
                ? 'état inconnu'
                : (s.spo2Enabled ? 'activée' : 'désactivée'),
          ),
          value: s?.spo2Enabled ?? true,
          onChanged: s == null
              ? null
              : (v) => cubit.send(SetParametersCommand(spo2: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Mesure température'),
          subtitle: Text(
            s == null
                ? 'état inconnu'
                : (s.temperatureEnabled ? 'activée' : 'désactivée'),
          ),
          value: s?.temperatureEnabled ?? true,
          onChanged: s == null
              ? null
              : (v) => cubit.send(SetParametersCommand(temperature: v)),
        ),
        const Divider(height: 20),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Scénario du simulateur (démonstration)',
                style: TextStyle(fontSize: 13),
              ),
            ),
            DropdownButton<Scenario>(
              value: s == null ? null : _scenarioOrNull(s.scenario),
              hint: const Text('—'),
              onChanged: (v) {
                if (v != null) cubit.send(SetScenarioCommand(v));
              },
              items: [
                for (final sc in Scenario.values)
                  DropdownMenuItem(value: sc, child: Text(sc.wire)),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static Scenario? _scenarioOrNull(String wire) {
    try {
      return Scenario.fromWire(wire);
    } on FormatException {
      return null;
    }
  }
}

/// Journal of commands with an honest status for each.
class CommandJournal extends StatelessWidget {
  const CommandJournal({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CommandsCubit, CommandsState>(
      builder: (context, state) {
        if (state.records.isEmpty) {
          return const Text(
            'Aucune commande envoyée depuis cet écran.',
            style: TextStyle(color: AppColors.textSecondary),
          );
        }
        return Column(
          children: [
            for (final r in state.records.take(8))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 64,
                      child: Text(
                        Fmt.clockTime(r.sentAt),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        r.command.label,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    _CommandStatusBadge(status: r.status),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CommandStatusBadge extends StatelessWidget {
  const _CommandStatusBadge({required this.status});
  final CommandStatus status;

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      CommandStatus.sent => const StatusBadge(
        label: 'Envoyée · vérification…',
        color: AppColors.primary,
        background: Color(0xFFE7EEFC),
        icon: Icons.schedule_send,
      ),
      CommandStatus.confirmed => const StatusBadge(
        label: 'Confirmée par le simulateur',
        color: AppColors.stable,
        background: AppColors.stableSurface,
        icon: Icons.check_circle_outline,
      ),
      CommandStatus.notConfirmed => const StatusBadge(
        label: 'Envoyée, non confirmée',
        color: AppColors.technical,
        background: AppColors.technicalSurface,
        icon: Icons.help_outline,
      ),
      CommandStatus.unverifiable => const StatusBadge(
        label: 'Envoyée, état non vérifiable',
        color: AppColors.neutral,
        background: AppColors.neutralSurface,
        icon: Icons.help_outline,
      ),
      CommandStatus.failed => const StatusBadge(
        label: 'Échec : non connecté',
        color: AppColors.critical,
        background: AppColors.criticalSurface,
        icon: Icons.error_outline,
      ),
    };
  }
}
