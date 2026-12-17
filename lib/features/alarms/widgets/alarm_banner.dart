import 'package:clock/clock.dart';
import 'package:flutter/material.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ticker_builder.dart';
import '../../../domain/entities/alarm.dart';
import 'acknowledge_dialog.dart';
import 'alarm_texts.dart';

/// Prominent banner for one active alarm, with its kind spelled out, the
/// elapsed time, and the acknowledge action.
class AlarmBanner extends StatelessWidget {
  const AlarmBanner({super.key, required this.alarm, this.compact = false});

  final Alarm alarm;

  /// Compact form for list cards (no button).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final a = alarm;
    final fg = a.isCritical ? Colors.white : AlarmTexts.color(a);
    final bg = a.isCritical ? AlarmTexts.color(a) : AlarmTexts.surface(a);
    return Semantics(
      container: true,
      liveRegion: true,
      label: '${AlarmTexts.kind(a)} : ${AlarmTexts.title(a)}',
      child: Container(
        color: bg,
        padding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: compact ? 6 : 10,
        ),
        child: Row(
          children: [
            Icon(AlarmTexts.icon(a), color: fg, size: compact ? 18 : 22),
            const SizedBox(width: 8),
            Expanded(
              child: TickerBuilder(
                builder: (_) {
                  final since = Fmt.elapsed(clock.now().difference(a.raisedAt));
                  final status = [
                    if (a.origin == AlarmOrigin.recovered)
                      'en cours avant la connexion'
                    else
                      'depuis $since',
                    if (a.isAcknowledged) 'acquittée',
                  ].join(' · ');
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${compact ? '' : '${AlarmTexts.kind(a)} · '}${AlarmTexts.title(a)}',
                        style: TextStyle(
                          color: fg,
                          fontWeight: FontWeight.w700,
                          fontSize: compact ? 13 : 15,
                        ),
                      ),
                      Text(status, style: TextStyle(color: fg, fontSize: 12)),
                    ],
                  );
                },
              ),
            ),
            if (!compact && !a.isAcknowledged)
              OutlinedButton(
                onPressed: () => showAcknowledgeDialog(context, a),
                style: OutlinedButton.styleFrom(
                  foregroundColor: a.isCritical ? Colors.white : fg,
                  side: BorderSide(color: fg),
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('Acquitter'),
              ),
          ],
        ),
      ),
    );
  }
}
