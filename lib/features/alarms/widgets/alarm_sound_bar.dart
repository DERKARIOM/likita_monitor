import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../domain/logic/alarm_sound_policy.dart';
import '../cubit/alarm_sound_cubit.dart';
import '../services/alarm_sound_player.dart';

/// Always-visible sound status (active / muted with time left) and the
/// "Couper le son 2 min" button. Placed under every screen.
class AlarmSoundBar extends StatelessWidget {
  const AlarmSoundBar({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AlarmSoundCubit, AlarmSoundState>(
      builder: (context, s) {
        final cubit = context.read<AlarmSoundCubit>();
        final (Color bg, Color fg, IconData icon, String text) = s.isMuted
            ? (
                AppColors.navy,
                Colors.white,
                Icons.volume_off,
                'Son coupé · reprise dans ${Fmt.countdown(s.remaining)}',
              )
            : switch (s.required) {
                AlarmSound.critical => (
                  AppColors.critical,
                  Colors.white,
                  _icon(s),
                  '${_prefix(s)} · alarme critique',
                ),
                AlarmSound.technical => (
                  AppColors.technical,
                  Colors.white,
                  _icon(s),
                  '${_prefix(s)} · alerte technique',
                ),
                AlarmSound.none => (
                  AppColors.surface,
                  AppColors.textSecondary,
                  Icons.volume_up_outlined,
                  'Son actif · aucune alarme sonore',
                ),
              };
        final missing = s.missing
            .map(AlarmSoundAssets.of)
            .whereType<String>()
            .map((p) => p.split('/').last)
            .join(', ');
        return Material(
          color: bg,
          elevation: 8,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (missing.isNotEmpty)
                  Container(
                    width: double.infinity,
                    color: AppColors.technicalSurface,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: Text(
                      'Fichier son manquant : $missing — alarme visuelle uniquement',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.technical,
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
                  child: Row(
                    children: [
                      Icon(icon, color: fg, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            text,
                            style: TextStyle(
                              color: fg,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      if (s.isMuted)
                        TextButton(
                          onPressed: cubit.unmute,
                          style: TextButton.styleFrom(foregroundColor: fg),
                          child: const Text('Réactiver'),
                        )
                      else if (s.required != AlarmSound.none)
                        FilledButton.icon(
                          onPressed: cubit.mute,
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: bg,
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.volume_off, size: 18),
                          label: const Text(AppStrings.muteTwoMinutes),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Never claim the sound is playing when its file is missing.
String _prefix(AlarmSoundState s) =>
    s.missing.contains(s.required) ? 'Son indisponible' : 'Son actif';

IconData _icon(AlarmSoundState s) => s.missing.contains(s.required)
    ? Icons.volume_off_outlined
    : Icons.volume_up;
