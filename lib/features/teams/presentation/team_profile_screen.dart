import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/settings_widgets.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/locked_views.dart'
    show LoadProblemLine;
import 'package:gedfa_connect/features/teams/data/home_ground_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_change_repository.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/home_ground_form.dart';
import 'package:gedfa_connect/features/teams/data/team_profile_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/juvenile_groups.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';
import 'package:gedfa_connect/features/teams/domain/official.dart';
import 'package:gedfa_connect/features/teams/domain/team_change.dart';
import 'package:gedfa_connect/features/teams/domain/team_colours.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/age_groups_sheet.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/change_status_note.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/competition_picker.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/team_logo.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/more_widgets.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:go_router/go_router.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';

/// Team: More › Team profile (2.10a, board P1; restyled in MS-b, mockup
/// S6: the crest on the blue banner, cards with solid coloured icons and
/// one blue pill for Ask and Edit).
///
/// Two cards:
/// - **Name and logo** (gold "FA approves"): name, short name, logo and
///   competitions. "Ask to change" sends a request to the FA (2.10b); a
///   gold note shows it is pending, red if the FA said no, green for a
///   week after it was approved.
/// - **Club details** (green "Saves straight away"): town, home ground,
///   colours, kits and officials. Each Edit opens its own screen; saving
///   tells the FA in the bell.
class TeamProfileScreen extends ConsumerWidget {
  const TeamProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailsAsync = ref.watch(myTeamDetailsProvider);
    final changes = ref.watch(myTeamChangesProvider).value ?? const [];
    // Suspended (2.11c): no edits or change requests
    final suspended = ref.watch(myTeamProvider).value?.isSuspended ?? false;

    return Scaffold(
      appBar: GedfaAppBar(
        title: 'Team profile',
        subtitle: detailsAsync.value?.teamName,
        leading: const AppBackButton(fallback: Routes.teamMore),
      ),
      body: detailsAsync.when(
        loading: () => const LoadingView(message: 'Loading your team…'),
        error: (error, _) => ErrorView(
          message: appErrorMessage(error),
          onRetry: () => ref.invalidate(myTeamDetailsProvider),
        ),
        data: (team) => team == null
            ? const EmptyView(
                icon: AppIcons.teamCrest,
                title: 'No team yet',
                message: 'Your team appears here once the FA approves it.',
              )
            : _Body(team: team, changes: changes, suspended: suspended),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({
    required this.team,
    required this.changes,
    required this.suspended,
  });

  final TeamDetails team;
  final bool suspended;

  /// The team's requests to the FA (one of each kind at most)
  final List<TeamChange> changes;

  void _edit(BuildContext context, TeamSection section) {
    if (suspended) {
      AppToast.warning(context, suspendedMessage);
    } else {
      context.push(Routes.teamClubEdit(section.name));
    }
  }

  void _ask(BuildContext context, TeamChangeKind kind) {
    if (suspended) {
      AppToast.warning(context, suspendedMessage);
    } else {
      context.push(Routes.teamClubAsk(kind.name));
    }
  }

  /// The Competitions row's Ask (HT3): the juvenile age groups, in a sheet
  /// that slides up. One request at a time.
  Future<void> _askAgeGroups(
    BuildContext context,
    WidgetRef ref, {
    required Team? club,
    required User? user,
  }) async {
    if (suspended) {
      AppToast.warning(context, suspendedMessage);
      return;
    }
    if (changes.any((c) => c.kind == TeamChangeKind.ageGroups && c.isPending)) {
      AppToast.warning(
        context,
        'The FA has not answered your last age groups request yet.',
      );
      return;
    }
    if (club == null || user == null) return;
    final repository = ref.read(teamChangeRepositoryProvider);
    final sent = await showAgeGroupsSheet(
      context,
      team: club,
      isFa: false,
      onSave: (groups) => repository.ask(
        teamId: club.id,
        team: team,
        kind: TeamChangeKind.ageGroups,
        to: '',
        ageGroups: groups,
        reason: '',
        askedBy: user.uid,
        askedByName: user.displayName,
      ),
    );
    if (sent && context.mounted) {
      AppToast.success(context, "Sent to the FA. You'll see the answer here.");
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final both = team.categories.length > 1;
    final juvenile = team.categories.contains(Competition.juvenile);
    // Watched, so they are there when Ask is tapped
    final club = ref.watch(myTeamProvider).value;
    final user = ref.watch(authStateProvider).value;
    final ground = ref.watch(myHomeGroundProvider);

    // Pending first, then the FA's latest answers
    final notes = changes.where(showsChangeNote).toList()
      ..sort((a, b) {
        if (a.isPending != b.isPending) return a.isPending ? -1 : 1;
        final aTime = a.reviewedAt ?? a.createdAt ?? DateTime(0);
        final bTime = b.reviewedAt ?? b.createdAt ?? DateTime(0);
        return bTime.compareTo(aTime);
      });

    final chairman =
        team.officialFor(OfficialRole.chairman) ??
        team.officialFor(OfficialRole.teamManager);

    final ageGroups = JuvenileGroups.toList(team.ageGroups).join(', ');

    // One colour for every button here: Ask (FA approves) and Edit (saves
    // straight away) look the same (Isaac, 21 Dec 2026).
    Widget ask(TeamChangeKind kind, [String label = 'Ask']) =>
        PillButton(label: label, onPressed: () => _ask(context, kind));
    Widget edit(TeamSection section) =>
        PillButton(label: 'Edit', onPressed: () => _edit(context, section));

    var step = 0;
    Widget enter(Widget child) => EnterUp(index: step++, child: child);

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        enter(
          ProfileBanner.compact(
            name: team.teamName,
            roleLabel: both
                ? 'DIVISION · JUVENILE'
                : team.categories.first.label.toUpperCase(),
            avatar: TeamLogo(
              label: team.shortName,
              color: team.logoColor,
              url: team.logoUrl,
              size: ProfileBanner.compactAvatarSize,
            ),
            club: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (team.town.isNotEmpty)
                  ClubChip(
                    label: team.town,
                    leading: const Icon(Icons.location_on_outlined, size: 14),
                  ),
                if (team.homeGround.isNotEmpty)
                  ClubChip(
                    label: team.homeGround,
                    leading: const Icon(Icons.stadium_outlined, size: 14),
                  ),
              ],
            ),
          ),
        ),
        ResponsiveCenter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final change in notes) ...[
                  enter(ChangeStatusNote(change: change)),
                  const SizedBox(height: 14),
                ],
                enter(
                  SoftCard(
                    header: const _CardHead(
                      title: 'Name and logo',
                      tag: 'FA approves',
                      good: false,
                    ),
                    children: [
                      ValueRow(
                        icon: AppIcons.teamCrest,
                        color: AppColors.deepBlue,
                        label: 'Club name',
                        value: team.teamName,
                        trailing: ask(TeamChangeKind.name),
                      ),
                      ValueRow(
                        icon: Icons.short_text_rounded,
                        color: AppColors.tileTeal,
                        label: 'Short name',
                        value: team.shortName,
                        trailing: ask(TeamChangeKind.shortName),
                      ),
                      // Clubs in both: how the juvenile sides are called
                      if (both)
                        ValueRow(
                          icon: Icons.child_care_rounded,
                          color: AppColors.tileViolet,
                          label: 'Juvenile side name',
                          value: team.juvenileSide.name,
                          below: _Small(
                            team.hasOwnJuvenileName
                                ? '${team.juvenileSide.shortName} · $ageGroups'
                                : '"B" · $ageGroups',
                          ),
                          trailing: ask(TeamChangeKind.juvenileName),
                        ),
                      ValueRow(
                        icon: Icons.image_rounded,
                        color: AppColors.tileViolet,
                        label: 'Logo',
                        below: TeamLogo(
                          label: team.shortName,
                          color: team.logoColor,
                          url: team.logoUrl,
                          size: 30,
                        ),
                        trailing: ask(TeamChangeKind.logo),
                      ),
                      ValueRow(
                        icon: Icons.emoji_events_rounded,
                        color: AppColors.goldInk,
                        label: 'Competitions',
                        below: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CompetitionPills(
                              competitions: team.categories,
                              ageGroups: team.ageGroups,
                            ),
                            // A Juvenile-only club can still add Division
                            if (juvenile && !both) ...[
                              const SizedBox(height: 8),
                              ask(TeamChangeKind.competition, 'Add Division'),
                            ],
                          ],
                        ),
                        // The age groups (HT3); a Division club adds Juvenile
                        trailing: juvenile
                            ? PillButton(
                                label: 'Ask',
                                onPressed: () => _askAgeGroups(
                                  context,
                                  ref,
                                  club: club,
                                  user: user,
                                ),
                              )
                            : ask(TeamChangeKind.competition, 'Add Juvenile'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                enter(
                  SoftCard(
                    header: const _CardHead(
                      title: 'Club details',
                      tag: 'Saves straight away',
                      good: true,
                    ),
                    children: [
                      ValueRow(
                        icon: Icons.location_city_rounded,
                        color: AppColors.tileSlate,
                        label: 'Town',
                        value: team.town,
                        trailing: edit(TeamSection.details),
                      ),
                      ValueRow(
                        icon: Icons.stadium_rounded,
                        color: AppColors.greenInk,
                        label: 'Home ground',
                        value: team.homeGround,
                        below: switch (team.homeGroundDirections?.trim()) {
                          final d? when d.isNotEmpty => _Small(d),
                          _ => null,
                        },
                        trailing: edit(TeamSection.details),
                      ),
                      ValueRow(
                        icon: Icons.palette_rounded,
                        color: AppColors.tileOrange,
                        label: 'Colours',
                        below: _ColourDots(colours: team.colours),
                        trailing: edit(TeamSection.colours),
                      ),
                      ValueRow(
                        icon: Icons.checkroom_rounded,
                        color: AppColors.deepBlue,
                        label: 'Kits',
                        below: _KitPills(team: team),
                        trailing: edit(TeamSection.kits),
                      ),
                      ValueRow(
                        icon: Icons.groups_rounded,
                        color: AppColors.tileTeal,
                        label: 'Officials',
                        below: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (team.officials.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Faces(
                                  names: [
                                    for (final o in team.officials.take(3))
                                      o.name,
                                  ],
                                  more: team.officials.length > 3
                                      ? team.officials.length - 3
                                      : 0,
                                ),
                              ),
                            _Small(
                              [
                                team.officials.length == 1
                                    ? '1 official'
                                    : '${team.officials.length} officials',
                                if (chairman != null)
                                  '${chairman.name}, '
                                      '${chairman.roleText.toLowerCase()}',
                              ].join(' · '),
                            ),
                          ],
                        ),
                        trailing: edit(TeamSection.officials),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                enter(
                  const HintLine(
                    icon: Icons.notifications_rounded,
                    text:
                        'Changes to town, ground, colours, kits and officials '
                        'save straight away. The FA sees a note under the '
                        'bell, so nobody is surprised on match day.',
                  ),
                ),
                // 4d2: what the ground has. Nothing shows while it loads.
                if (ground.hasValue) ...[
                  const SizedBox(height: 14),
                  const SectionTitle('Home ground'),
                  enter(
                    HomeGroundCard(
                      ground: ground.value,
                      place: [
                        for (final part in [team.homeGround, team.town])
                          if (part.trim().isNotEmpty) part.trim(),
                      ].join(', '),
                      onChange: () => suspended
                          ? AppToast.warning(context, suspendedMessage)
                          : context.push(Routes.teamHomeGround),
                    ),
                  ),
                ] else if (ground.hasError)
                  LoadProblemLine(
                    title: 'Your home ground',
                    onRetry: () => ref.invalidate(myHomeGroundProvider),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A card's title and its tag: gold "FA approves" or green "Saves
/// straight away".
class _CardHead extends StatelessWidget {
  const _CardHead({required this.title, required this.tag, required this.good});

  final String title;
  final String tag;
  final bool good;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ),
          if (good)
            StatusPill.ok(tag, tick: false)
          else
            StatusPill.waiting(tag),
        ],
      ),
    );
  }
}

/// A small grey line under a value.
class _Small extends StatelessWidget {
  const _Small(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 11.5,
        height: 1.35,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// The kits as small pills: "Home", "Away", "GK"; for a club in both
/// competitions, one line each.
class _KitPills extends StatelessWidget {
  const _KitPills({required this.team});

  final TeamDetails team;

  @override
  Widget build(BuildContext context) {
    Widget pills(Iterable<KitSlot> slots) => Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final s in KitSlot.values)
          if (slots.contains(s)) MiniPill(_short(s)),
      ],
    );
    if (team.categories.length < 2) return pills(team.divisionKits.keys);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Small('Division'),
        pills(team.divisionKits.keys),
        const SizedBox(height: 4),
        const _Small('Juvenile'),
        if (team.juvenileKits.isEmpty)
          const _Small('To add')
        else
          pills(team.juvenileKits.keys),
      ],
    );
  }
}

/// "Home", "Away", "GK"… for the Kits pills
String _short(KitSlot slot) => switch (slot) {
  KitSlot.home => 'Home',
  KitSlot.away => 'Away',
  KitSlot.goalkeeper => 'GK',
  KitSlot.third => 'Third',
  KitSlot.goalkeeper2 => 'GK 2',
};

/// The club's colours as two small squares each, "Home" and "Away".
class _ColourDots extends StatelessWidget {
  const _ColourDots({required this.colours});

  final TeamColours? colours;

  @override
  Widget build(BuildContext context) {
    final colours = this.colours;
    final ink = Theme.of(context).colorScheme.onSurface;
    if (colours == null) {
      return Text(
        'Not set yet',
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ink),
      );
    }
    final line = Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkCardBorder
        : AppColors.cardBorder;

    Widget square(Color color) => Container(
      width: 14,
      height: 14,
      margin: const EdgeInsets.only(right: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: line),
      ),
    );
    final label = TextStyle(fontSize: 11.5, color: ink);

    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          square(colours.home.main),
          square(colours.home.second),
          Text(' Home    ', style: label),
          square(colours.away.main),
          square(colours.away.second),
          Text(' Away', style: label),
        ],
      ),
    );
  }
}
