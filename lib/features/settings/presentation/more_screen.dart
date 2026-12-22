import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/core/widgets/slide_up_sheet.dart';
import 'package:gedfa_connect/app/more_paths.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/utils/initials.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/dashboard/data/dashboard_providers.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/notifications/data/notifications_repository.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/payments/data/payment_repository.dart';
import 'package:gedfa_connect/features/people/data/people_repository.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/settings/data/app_version_provider.dart';
import 'package:gedfa_connect/features/settings/data/data_saver_provider.dart';
import 'package:gedfa_connect/features/settings/domain/more_facts.dart';
import 'package:gedfa_connect/features/settings/presentation/about_screen.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/more_widgets.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/settings_widgets.dart';
import 'package:gedfa_connect/features/teams/data/team_profile_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:gedfa_connect/features/teams/domain/team_colours.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/team_logo.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';

/// The "More" tab (SO-c, mockup S4b with profile P1, Isaac 20 Dec 2026):
/// the profile on a blue banner with three facts, then four big tiles that
/// each show something useful, then compact rows (team and FA), a soft
/// Log out, and the logo, version and season. Used by team admins, FA
/// admins and referees; each sees their own facts, tiles and rows. The
/// referee's four (Settings, Help, League rules, About) are tiles too, like
/// everyone else's (Isaac, 21 Dec 2026).
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paths = MorePaths.of(context);
    final appUser = ref.watch(appUserProvider).value;
    final user = ref.watch(currentUserProvider).value;
    final role = appUser?.role;
    final name = (user?.displayName ?? appUser?.displayName ?? '').trim();
    final version = ref.watch(appVersionProvider).value;

    final (facts, tiles, rows, rowsTitle) = switch (role) {
      UserRole.teamAdmin => (
        const _TeamFacts(),
        const _TeamTiles(),
        const [_Row.rules, _Row.about],
        'More',
      ),
      UserRole.faAdmin => (
        const _FaFacts(),
        const _FaTiles(),
        const [
          _Row.screening,
          _Row.settings,
          _Row.help,
          _Row.rules,
          _Row.about,
        ],
        'More',
      ),
      _ => (
        const _RefereeFacts(),
        const _RefereeTiles(),
        const <_Row>[],
        'More',
      ),
    };

    final team = role == UserRole.teamAdmin
        ? ref.watch(myTeamProvider).value
        : null;

    var step = 0;
    Widget enter(Widget child) => EnterUp(index: step++, child: child);

    return Scaffold(
      appBar: const GedfaAppBar(title: 'More'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          enter(
            ProfileBanner(
              name: name.isEmpty ? 'Your account' : name,
              email: user?.email ?? appUser?.email ?? '',
              roleLabel: (role?.label ?? 'Account').toUpperCase(),
              club: team != null
                  ? ClubChip(
                      label: team.name,
                      leading: TeamLogo(
                        label: team.shortName,
                        color: team.logoColor,
                        url: team.logoUrl,
                        size: 20,
                      ),
                    )
                  : const ClubChip(
                      label: 'Gomoa East DFA',
                      leading: Icon(Icons.verified_rounded, size: 14),
                    ),
              onTap: () => context.open(paths.profile),
            ),
          ),
          ResponsiveCenter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  enter(facts),
                  const SizedBox(height: 20),
                  enter(
                    SectionTitle(switch (role) {
                      UserRole.teamAdmin => 'Your team',
                      UserRole.faAdmin => 'District FA',
                      _ => 'Your app',
                    }),
                  ),
                  enter(tiles),
                  const SizedBox(height: 22),
                  if (rows.isNotEmpty) ...[
                    enter(SectionTitle(rowsTitle)),
                    enter(
                      TileGroup(
                        children: [for (final r in rows) _RowView(row: r)],
                      ),
                    ),
                    const SizedBox(height: 22),
                  ],
                  enter(const _LogOutButton()),
                  const SizedBox(height: 18),
                  enter(
                    MoreFooter(
                      line: [
                        'Gedfa Connect',
                        if (version != null) 'Version $version',
                        'Season ${Season.label(Season.current)}',
                      ].join(' · '),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Profile facts ────────────────────────────────────────────────────────

/// Team: players · competition · next match.
class _TeamFacts extends ConsumerWidget {
  const _TeamFacts();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(myTeamProvider).value;
    final players = ref.watch(teamPlayersProvider).value;
    final fixtures = ref.watch(myFixturesProvider).value ?? const [];
    final next = MoreFacts.nextMatch(fixtures, DateTime.now());
    return ProfileFacts(
      facts: [
        (
          players == null
              ? '–'
              : '${players.where((p) => p.isApproved).length}',
          'players',
        ),
        (
          team == null ? '–' : MoreFacts.competitionLabel(team.categories),
          'competition',
        ),
        (next == null ? '–' : formatShortDate(next.kickoffAt!), 'next match'),
      ],
    );
  }
}

/// FA: teams · players · season.
class _FaFacts extends ConsumerWidget {
  const _FaFacts();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(dashboardStatsProvider).value;
    return ProfileFacts(
      facts: [
        (stats == null ? '–' : '${stats.teams}', 'teams'),
        (stats == null ? '–' : '${stats.approved}', 'players'),
        (Season.label(Season.current), 'season'),
      ],
    );
  }
}

/// Referee: appointments coming up · done · season.
class _RefereeFacts extends ConsumerWidget {
  const _RefereeFacts();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(appUserProvider).value?.uid ?? '';
    final mine = ref.watch(myAppointmentsProvider).value ?? const {};
    final fixtures = ref.watch(seasonFixturesProvider).value ?? const [];
    final list = appointmentsOf(uid, mine, fixtures, DateTime.now());
    return ProfileFacts(
      facts: [
        ('${list.upcoming.length}', 'coming up'),
        ('${list.played.length}', 'done'),
        (Season.label(Season.current), 'season'),
      ],
    );
  }
}

// ── Team tiles ───────────────────────────────────────────────────────────

class _TeamTiles extends ConsumerWidget {
  const _TeamTiles();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paths = MorePaths.of(context);
    final team = ref.watch(myTeamProvider).value;
    final officials = ref.watch(myTeamDetailsProvider).value?.officials.length;
    final uid = team?.requestUid ?? ref.watch(authStateProvider).value?.uid;
    final fee = uid == null ? null : ref.watch(feeSummaryProvider(uid)).value;
    final mode = ref.watch(themeModeProvider);
    final saver = ref.watch(dataSaverProvider);

    return Column(
      children: [
        TilePair(
          left: ShortcutTile(
            icon: AppIcons.teamCrest,
            color: AppColors.deepBlue,
            title: 'Team profile',
            onTap: () => context.open(Routes.teamClub),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (team != null) _CrestAndKits(team: team),
                const SizedBox(height: 5),
                Text(
                  [
                    'Home · Away kits',
                    if (officials != null)
                      officials == 1 ? '1 official' : '$officials officials',
                  ].join(' · '),
                ),
              ],
            ),
          ),
          right: ShortcutTile(
            icon: Icons.payments_rounded,
            color: AppColors.greenInk,
            title: 'Season fee',
            corner: fee == null ? null : FeeRing(progress: fee.progress),
            onTap: () => context.open(Routes.teamFee),
            child: fee == null
                ? Text(cedis(Season.fee))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fee.isPaid ? 'Fully paid' : '${cedis(fee.left)} left',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        '${cedis(fee.confirmed).substring(4)} of '
                        '${cedis(fee.fee).substring(4)} paid',
                      ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 12),
        TilePair(
          left: ShortcutTile(
            icon: Icons.settings_rounded,
            color: AppColors.tileSlate,
            title: 'Settings',
            onTap: () => context.open(paths.settings),
            child: _SettingsPills(mode: mode, saver: saver),
          ),
          right: ShortcutTile(
            icon: Icons.help_rounded,
            color: AppColors.tileOrange,
            title: 'Help & contact',
            onTap: () => _openHelp(context),
            child: const Text("Guides, the FA's phone and email"),
          ),
        ),
      ],
    );
  }
}

/// The club's crest and its home and away colours.
class _CrestAndKits extends StatelessWidget {
  const _CrestAndKits({required this.team});

  final Team team;

  @override
  Widget build(BuildContext context) {
    final colours =
        team.colours ?? TeamColours.suggested(homeKit: team.homeKit);
    Widget swatch(Color c) => Container(
      width: 14,
      height: 14,
      margin: const EdgeInsets.only(right: 3),
      decoration: BoxDecoration(
        color: c,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppColors.cardBorder),
      ),
    );
    return Row(
      children: [
        TeamLogo(
          label: team.shortName,
          color: team.logoColor,
          url: team.logoUrl,
          size: 24,
        ),
        const SizedBox(width: 8),
        Semantics(
          label: 'Home kit',
          child: Row(
            children: [swatch(colours.home.main), swatch(colours.home.second)],
          ),
        ),
        const SizedBox(width: 5),
        Semantics(
          label: 'Away kit',
          child: Row(
            children: [swatch(colours.away.main), swatch(colours.away.second)],
          ),
        ),
      ],
    );
  }
}

/// "Light" / "Dark" / "Auto" and "Data saver on / off".
class _SettingsPills extends StatelessWidget {
  const _SettingsPills({required this.mode, required this.saver});

  final ThemeMode mode;
  final bool saver;

  @override
  Widget build(BuildContext context) {
    final (look, icon) = switch (mode) {
      ThemeMode.light => ('Light', Icons.light_mode_rounded),
      ThemeMode.dark => ('Dark', Icons.dark_mode_rounded),
      ThemeMode.system => ('Auto', Icons.brightness_auto_rounded),
    };
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        MiniPill(look, icon: icon),
        MiniPill(saver ? 'Data saver on' : 'Data saver off'),
      ],
    );
  }
}

// ── Referee tiles ────────────────────────────────────────────────────────

/// Settings, Help, League rules and About, as tiles like the other users'
/// (Isaac, 21 Dec 2026; mockup S4b, referee).
class _RefereeTiles extends ConsumerWidget {
  const _RefereeTiles();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paths = MorePaths.of(context);
    final mode = ref.watch(themeModeProvider);
    final saver = ref.watch(dataSaverProvider);
    final version = ref.watch(appVersionProvider).value;
    final ink = Theme.of(context).colorScheme.onSurface;

    return Column(
      children: [
        TilePair(
          left: ShortcutTile(
            icon: Icons.settings_rounded,
            color: AppColors.tileSlate,
            title: 'Settings',
            onTap: () => context.open(paths.settings),
            child: _SettingsPills(mode: mode, saver: saver),
          ),
          right: ShortcutTile(
            icon: Icons.help_rounded,
            color: AppColors.tileOrange,
            title: 'Help & contact',
            onTap: () => _openHelp(context),
            child: const Text("Guides, the FA's phone and email"),
          ),
        ),
        const SizedBox(height: 12),
        TilePair(
          left: ShortcutTile(
            icon: Icons.menu_book_rounded,
            color: AppColors.goldInk,
            title: 'League rules',
            onTap: () => _openRules(context),
            child: const _SoonLine('Squad size, registration, discipline'),
          ),
          right: ShortcutTile(
            icon: Icons.info_rounded,
            color: AppColors.tileGrey,
            title: 'About',
            onTap: () => context.open(paths.about),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (version != null)
                  Text(
                    'Version $version',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                const Text(poweredBy),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A line of what will be there, then a gold "Coming soon" pill.
class _SoonLine extends StatelessWidget {
  const _SoonLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text),
        const SizedBox(height: 5),
        MiniPill(
          'Coming soon',
          background: dark ? AppColors.darkPendingBg : AppColors.goldBg,
          foreground: dark ? AppColors.ghanaGold : AppColors.pendingText,
        ),
      ],
    );
  }
}

// ── FA tiles ─────────────────────────────────────────────────────────────

class _FaTiles extends ConsumerWidget {
  const _FaTiles();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final announcements = ref.watch(myAnnouncementsProvider).value;
    DateTime? lastSent;
    for (final a in announcements ?? const []) {
      final at = a.createdAt;
      if (at != null && (lastSent == null || at.isAfter(lastSent))) {
        lastSent = at;
      }
    }

    final teams = ref.watch(allTeamsProvider).value;
    final totals = ref.watch(seasonTotalsProvider).value;
    final settings =
        ref.watch(leagueSettingsProvider).value ?? const LeagueSettings();
    final paid = teams == null || totals == null
        ? null
        : MoreFacts.teamsFullyPaid(teams, totals, settings.fee);

    final members = ref.watch(membersProvider).value;
    final officials = members?.where((m) => m.role == UserRole.faAdmin).length;
    final referees = members?.where((m) => m.role == UserRole.referee).length;

    final dark = Theme.of(context).brightness == Brightness.dark;
    final green = dark ? AppColors.darkGreen : AppColors.greenInk;
    final ink = Theme.of(context).colorScheme.onSurface;

    return Column(
      children: [
        TilePair(
          left: ShortcutTile(
            icon: Icons.campaign_rounded,
            color: AppColors.tileOrange,
            title: 'Announcements',
            onTap: () => context.open(Routes.adminAnnouncements),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (announcements != null)
                  Text.rich(
                    lastSent == null
                        ? const TextSpan(text: 'None sent yet')
                        : TextSpan(
                            children: [
                              const TextSpan(text: 'Last sent '),
                              TextSpan(
                                text: MoreFacts.whenSent(
                                  lastSent,
                                  now,
                                  formatDayMonth,
                                ),
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: ink,
                                ),
                              ),
                            ],
                          ),
                  ),
                const SizedBox(height: 5),
                MiniPill(
                  'New',
                  icon: Icons.add_rounded,
                  background: AppColors.tileOrange.withValues(alpha: 0.14),
                  foreground: dark ? Colors.white : AppColors.tileOrange,
                ),
              ],
            ),
          ),
          right: ShortcutTile(
            icon: Icons.payments_rounded,
            color: AppColors.greenInk,
            title: 'Season fees',
            onTap: () => context.open(Routes.adminFees),
            child: paid == null
                ? const SizedBox.shrink()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '$paid of ${teams!.length} teams',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: ink,
                              ),
                            ),
                            const TextSpan(text: ' fully paid'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),
                      ThinBar(
                        progress: teams.isEmpty ? 0 : paid / teams.length,
                        color: green,
                      ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 12),
        TilePair(
          left: ShortcutTile(
            icon: Icons.manage_accounts_rounded,
            color: AppColors.tileTeal,
            title: 'People & roles',
            onTap: () => context.open(Routes.adminPeople),
            child: members == null
                ? const SizedBox.shrink()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Faces(
                        names: [for (final m in members.take(3)) m.name],
                        more: members.length > 3 ? members.length - 3 : 0,
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${officials == 1 ? '1 official' : '$officials officials'}'
                        ' · '
                        '${referees == 1 ? '1 referee' : '$referees referees'}',
                      ),
                    ],
                  ),
          ),
          right: ShortcutTile(
            icon: Icons.tune_rounded,
            color: AppColors.deepBlue,
            title: 'League settings',
            onTap: () => context.open(Routes.adminLeagueSettings),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MiniPill(
                  settings.teamRegistrationOpen
                      ? 'Registration open'
                      : 'Registration closed',
                  icon: Icons.circle,
                  background: settings.teamRegistrationOpen
                      ? (dark ? AppColors.darkApprovedBg : AppColors.approvedBg)
                      : null,
                  foreground: settings.teamRegistrationOpen
                      ? (dark
                            ? AppColors.darkApprovedText
                            : AppColors.approvedText)
                      : null,
                ),
                const SizedBox(height: 4),
                Text('Season ${Season.label(Season.current)}'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ── Rows ─────────────────────────────────────────────────────────────────

enum _Row { screening, settings, help, rules, about }

class _RowView extends ConsumerWidget {
  const _RowView({required this.row});

  final _Row row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paths = MorePaths.of(context);
    return switch (row) {
      _Row.screening => MoreRow(
        icon: Icons.child_care_rounded,
        color: AppColors.tileViolet,
        title: 'Juvenile screening',
        subtitle: 'Screening days, announced to Juvenile teams',
        onTap: () => context.open(Routes.adminScreening),
      ),
      _Row.settings => MoreRow(
        icon: Icons.settings_rounded,
        color: AppColors.tileSlate,
        title: 'Settings',
        subtitle: 'Appearance, data saver, notifications',
        onTap: () => context.open(paths.settings),
      ),
      _Row.help => MoreRow(
        icon: Icons.help_rounded,
        color: AppColors.tileOrange,
        title: 'Help & contact the FA',
        subtitle: 'How to add players, phone and email',
        onTap: () => _openHelp(context),
      ),
      _Row.rules => MoreRow(
        icon: Icons.menu_book_rounded,
        color: AppColors.goldInk,
        title: 'League rules',
        subtitle: 'Squad size, registration, discipline',
        onTap: () => _openRules(context),
      ),
      _Row.about => MoreRow(
        icon: Icons.info_rounded,
        color: AppColors.tileGrey,
        title: 'About Gedfa Connect',
        subtitle: switch (ref.watch(appVersionProvider).value) {
          final v? => 'Version $v · Gomoa East District FA',
          null => 'Gomoa East District FA',
        },
        onTap: () => context.open(paths.about),
      ),
    };
  }
}

/// MS-d: the Help & contact page (it was "Coming soon").
void _openHelp(BuildContext context) =>
    context.open(MorePaths.of(context).help);

void _openRules(BuildContext context) => openComingSoon(
  context,
  title: 'League rules',
  icon: Icons.menu_book_rounded,
  color: AppColors.goldInk,
  message:
      'The GEDFA league rules will be published '
      'here once the FA confirms them.',
);

// ── Person avatar, log out ───────────────────────────────────────────────

/// A round avatar with a person's initials.
class PersonAvatar extends StatelessWidget {
  const PersonAvatar({super.key, required this.name, this.size = 54});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.14),
        shape: BoxShape.circle,
      ),
      child: Text(
        initialsFor(name),
        style: TextStyle(
          color: scheme.primary,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.34,
        ),
      ),
    );
  }
}

// ── Log out ──────────────────────────────────────────────────────────────

class _LogOutButton extends ConsumerWidget {
  const _LogOutButton();

  Future<void> _confirmAndLogOut(BuildContext context, WidgetRef ref) async {
    // Read the repository now: after the dialog the screen may be gone.
    final auth = ref.read(authRepositoryProvider);

    // BK2 (Isaac, 22 Dec 2026): slides up from the bottom, like the MTN app
    final confirmed = await showSlideUpSheet<bool>(
      context,
      builder: (_) => const LogOutSheet(),
    );
    if (confirmed != true) return;

    try {
      await auth.signOut();
      // No toast on success: the router moves straight to the login screen.
    } catch (error) {
      if (context.mounted) AppToast.error(context, appErrorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SoftLogOutButton(onPressed: () => _confirmAndLogOut(context, ref));
  }
}

/// BK2-1: "Log out?" in a sheet that slides up: a big white logout icon on
/// a red circle that pops in, the same words as before, Cancel and Log out
/// side by side. Pops true for Log out.
class LogOutSheet extends StatelessWidget {
  const LogOutSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final red = isDark ? AppColors.darkDangerFill : AppColors.ghanaRed;

    return Column(
      children: [
        // The red circle grows in with a small bounce once the sheet is up
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.4, end: 1),
          duration: const Duration(milliseconds: 550),
          curve: Curves.elasticOut,
          builder: (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: Container(
            width: 96,
            height: 96,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AccentTone.red.background(isDark),
              shape: BoxShape.circle,
            ),
            child: Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                color: red,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: red.withValues(alpha: 0.35),
                    blurRadius: 22,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: const Icon(
                Icons.logout_rounded,
                color: Colors.white,
                size: 38,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Log out?',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            "You'll need to log in again to use Gedfa Connect. "
            "Everything you've saved stays saved.",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.55,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const OneLine(Text('Cancel')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: red,
                  foregroundColor: Colors.white,
                ),
                child: const OneLine(Text('Log out')),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
