import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../domain/entities/connection_status.dart';
import '../cubit/connection_cubit.dart';

/// Broker connection state, shown in every app bar.
class ConnectionPill extends StatelessWidget {
  const ConnectionPill({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ConnectionCubit, ConnectionStatus>(
      builder: (context, status) {
        final (label, color, bg, icon) = switch (status) {
          ConnectionStatus.connected => (
            'Connecté',
            AppColors.stable,
            AppColors.stableSurface,
            Icons.wifi,
          ),
          ConnectionStatus.connecting => (
            'Connexion…',
            AppColors.neutral,
            AppColors.neutralSurface,
            Icons.sync,
          ),
          ConnectionStatus.reconnecting => (
            'Reconnexion…',
            AppColors.technical,
            AppColors.technicalSurface,
            Icons.sync_problem,
          ),
          ConnectionStatus.error || ConnectionStatus.disconnected => (
            'Déconnecté',
            AppColors.critical,
            AppColors.criticalSurface,
            Icons.wifi_off,
          ),
        };
        return Semantics(
          liveRegion: true,
          label: 'État de la connexion : $label',
          child: StatusBadge(
            label: label,
            color: color,
            background: bg,
            icon: icon,
          ),
        );
      },
    );
  }
}

/// Full-width banner shown while the link is down, with the generic error
/// message required by the brief and a manual retry.
class ConnectionBanner extends StatelessWidget {
  const ConnectionBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ConnectionCubit, ConnectionStatus>(
      builder: (context, status) {
        if (status == ConnectionStatus.connected ||
            status == ConnectionStatus.connecting) {
          return const SizedBox.shrink();
        }
        final reconnecting = status == ConnectionStatus.reconnecting;
        return Material(
          color: reconnecting
              ? AppColors.technicalSurface
              : AppColors.criticalSurface,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
            child: Row(
              children: [
                Icon(
                  reconnecting ? Icons.sync_problem : Icons.error_outline,
                  color: reconnecting
                      ? AppColors.technical
                      : AppColors.critical,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    reconnecting
                        ? 'Connexion perdue. Reconnexion automatique en cours… '
                              'Les valeurs affichées peuvent être anciennes.'
                        : AppStrings.genericError,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                if (!reconnecting)
                  TextButton(
                    onPressed: context.read<ConnectionCubit>().retry,
                    child: const Text('Réessayer'),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
