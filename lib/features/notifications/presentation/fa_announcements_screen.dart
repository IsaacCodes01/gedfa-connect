import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/features/notifications/data/notifications_repository.dart';
import 'package:gedfa_connect/features/notifications/domain/announcement.dart';
import 'package:gedfa_connect/features/people/data/people_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:gedfa_connect/features/settings/domain/more_facts.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/more_widgets.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:go_router/go_router.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';

/// The teams an announcement is for (empty for referees-only).
List<Team> teamsFor(Audience to, List<Team> teams) => switch (to) {
  Audience.everyone || Audience.teams => teams,
  Audience.division =>
    teams.where((t) => t.categories.contains(Competition.division)).toList(),
  Audience.juvenile =>
    teams.where((t) => t.categories.contains(Competition.juvenile)).toList(),
  Audience.referees => const [],
};

/// How many can see it: teams, or referees for a referees-only one.
int audienceSize(Audience to, List<Team> teams, int referees) =>
    to == Audience.referees ? referees : teamsFor(to, teams).length;

/// The solid square for who an announcement went to (MS-c).
(IconData, Color) audienceLook(Audience to) => switch (to) {
  Audience.everyone => (Icons.campaign_rounded, AppColors.deepBlue),
  Audience.teams => (Icons.groups_rounded, AppColors.greenInk),
  Audience.division => (AppIcons.teamCrest, AppColors.tileTeal),
  Audience.juvenile => (Icons.child_care_rounded, AppColors.tileViolet),
  Audience.referees => (Icons.sports_rounded, AppColors.tileOrange),
};

/// FA, More › Announcements: everything sent, with who has seen it
/// (MS-c, mockup S7).
class FaAnnouncementsScreen extends ConsumerWidget {
  const FaAnnouncementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myAnnouncementsProvider);

    return Scaffold(
      appBar: const GedfaAppBar(
        title: 'Announcements',
        subtitle: 'Gomoa East District FA',
      ),
      floatingActionButton: PageFab(
        icon: Icons.add_rounded,
        label: 'New announcement',
        onPressed: () => context.push(Routes.adminNewAnnouncement),
      ),
      body: async.when(
        loading: () => const SkeletonList(
          message: 'Getting announcements…',
          circle: false,
        ),
        error: (error, _) => ErrorView(message: appErrorMessage(error)),
        data: (announcements) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
          children: [
            ResponsiveCenter(
              maxWidth: 640,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EnterUp(
                    index: 0,
                    child: _Summary(announcements: announcements),
                  ),
                  const HintLine(
                    icon: Icons.notifications_rounded,
                    text:
                        'Announcements go to the bell of everyone you '
                        'choose. Pinned ones also show on top of their Home.',
                  ),
                  const SizedBox(height: 14),
                  if (announcements.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 24),
                      child: EmptyView(
                        icon: Icons.campaign_outlined,
                        title: 'No announcements yet',
                        message: 'Tap "New announcement" to send one.',
                      ),
                    )
                  else
                    for (var i = 0; i < announcements.length; i++) ...[
                      EnterUp(
                        index: (i + 1).clamp(1, 6),
                        child: _AnnouncementCard(
                          announcement: announcements[i],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// How many seen it, and how many could (for the summary and each card).
(int, int) _seenOf(WidgetRef ref, Announcement a) {
  final seen = ref.watch(announcementSeenProvider(a.id)).value ?? const {};
  final teams = ref.watch(allTeamsProvider).value ?? const <Team>[];
  final referees = (ref.watch(membersProvider).value ?? const [])
      .where((m) => m.role == UserRole.referee)
      .length;
  return (seen.length, audienceSize(a.to, teams, referees));
}

/// "So far / 3 sent · last 2 days ago" with pinned, important and seen.
class _Summary extends ConsumerWidget {
  const _Summary({required this.announcements});

  final List<Announcement> announcements;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var seen = 0;
    var could = 0;
    for (final a in announcements) {
      final (s, t) = _seenOf(ref, a);
      seen += s;
      could += t;
    }
    final last = announcements
        .map((a) => a.createdAt)
        .whereType<DateTime>()
        .fold<DateTime?>(null, (m, d) => m == null || d.isAfter(m) ? d : m);

    return SummaryCard(
      label: 'So far',
      big: '${announcements.length} sent',
      small: last == null
          ? null
          : '· last ${MoreFacts.whenSent(last, DateTime.now(), formatShortDate)}',
      facts: [
        ('${announcements.where((a) => a.pinned).length}', 'pinned'),
        ('${announcements.where((a) => a.important).length}', 'important'),
        (could == 0 ? '–' : '${(seen * 100 / could).round()}%', 'seen'),
      ],
    );
  }
}

class _AnnouncementCard extends ConsumerWidget {
  const _AnnouncementCard({required this.announcement});

  final Announcement announcement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final a = announcement;
    final (seen, total) = _seenOf(ref, a);
    final (icon, colour) = audienceLook(a.to);
    final muted = TextStyle(fontSize: 11, color: scheme.onSurfaceVariant);
    final when = a.createdAt == null
        ? null
        : MoreFacts.whenSent(a.createdAt!, DateTime.now(), formatShortDate);
    final edge = a.important
        ? (dark ? AppColors.darkDangerLine : AppColors.dangerLine)
        : (dark ? AppColors.darkCardBorder : AppColors.cardBorder);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: dark
            ? null
            : const [
                BoxShadow(
                  color: AppColors.softShadow,
                  blurRadius: 18,
                  offset: Offset(0, 6),
                  spreadRadius: -10,
                ),
              ],
      ),
      child: Material(
        color: scheme.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: edge),
        ),
        child: InkWell(
          onTap: () => context.open(Routes.adminAnnouncement(a.id)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ColourSquare(
                      icon: icon,
                      color: colour,
                      size: 34,
                      glow: false,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ['To ${a.to.label}', ?when].join(' · '),
                            style: muted,
                          ),
                          if (a.important || a.pinned) ...[
                            const SizedBox(height: 3),
                            Wrap(
                              spacing: 4,
                              children: [
                                if (a.important)
                                  const TonePill('Important', PillTone.red),
                                if (a.pinned)
                                  const TonePill('Pinned', PillTone.blue),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  a.title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  a.body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.45,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text.rich(
                      TextSpan(
                        text: 'Seen by ',
                        children: [
                          TextSpan(
                            text: '$seen of $total',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                      style: muted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ThinBar(
                        progress: total == 0 ? 0 : seen / total,
                        color: AppColors.greenInk,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
