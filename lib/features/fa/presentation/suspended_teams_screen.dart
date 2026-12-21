import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/utils/initials.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/team_logo.dart';

/// FA › Teams › "suspended" (Isaac, 21 Dec 2026): the teams the chairman
/// suspended (2.11c) that are still suspended, with the reason and the
/// dates. A tap opens the team's page, where the chairman lifts it.
class SuspendedTeamsScreen extends ConsumerWidget {
  const SuspendedTeamsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teamsAsync = ref.watch(allTeamsProvider);
    final suspended =
        (teamsAsync.value ?? const <Team>[])
            .where((t) => t.isSuspended)
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));

    final Widget body;
    if (teamsAsync.hasError) {
      body = ErrorView(
        message: appErrorMessage(teamsAsync.error!),
        onRetry: () => ref.invalidate(allTeamsProvider),
      );
    } else if (!teamsAsync.hasValue) {
      body = const SkeletonList(message: 'Getting the teams…');
    } else if (suspended.isEmpty) {
      body = const EmptyView(
        icon: Icons.verified_user_outlined,
        title: 'No team is suspended',
        message:
            'The chairman suspends a team from its page (Teams › Approved › '
            'the team).',
        tick: true,
      );
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: [
          ResponsiveCenter(
            maxWidth: 640,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final team in suspended) ...[
                  _SuspendedTeamCard(
                    team: team,
                    onTap: team.requestUid == null
                        ? null
                        : () => context.open(
                            Routes.adminRequest(team.requestUid!),
                          ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: GedfaAppBar(
        title: 'Suspended teams',
        subtitle: '${suspended.length} now',
        leading: AppBackButton(fallback: Routes.admin),
      ),
      body: body,
    );
  }
}

class _SuspendedTeamCard extends StatelessWidget {
  const _SuspendedTeamCard({required this.team, required this.onTap});

  final Team team;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = team.suspension!;
    final since = s.since;
    final last = s.lastDay;
    final dates = [
      if (since != null) 'Since ${formatShortDate(since)}',
      last == null
          ? 'until the chairman lifts it'
          : 'until ${formatShortDate(last)}',
    ].join(' · ');
    return EdgeCard(
      edge: CardEdge.bad,
      onTap: onTap,
      child: Row(
        children: [
          TeamLogo(
            label: initialsFor(team.name),
            color: team.logoColor,
            url: team.logoUrl,
            size: 44,
            square: true,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  team.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  s.reason,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: scheme.onSurface),
                ),
                const SizedBox(height: 2),
                Text(
                  [dates, if (s.byName != null) 'by ${s.byName}'].join(' · '),
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          const TonePill('SUSPENDED', PillTone.red),
        ],
      ),
    );
  }
}
