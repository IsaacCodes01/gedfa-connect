import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/phone.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/slide_up_sheet.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/league/domain/pay_account.dart';
import 'package:gedfa_connect/features/league/presentation/widgets/bank_widgets.dart';
import 'package:gedfa_connect/features/league/presentation/widgets/pay_account_sheet.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/settings/domain/help_contact.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/more_widgets.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/settings_widgets.dart';
import 'package:gedfa_connect/features/teams/data/age_groups_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';

/// Board L1: FA › More › League settings. Registration switches (any FA
/// official), squad numbers, and the season, fee and GEDFA's payment
/// account (the chairman only; BK replaced the MoMo number). Every change is kept in the history with who made it.
class LeagueSettingsScreen extends ConsumerStatefulWidget {
  const LeagueSettingsScreen({super.key});

  @override
  ConsumerState<LeagueSettingsScreen> createState() =>
      _LeagueSettingsScreenState();
}

class _LeagueSettingsScreenState extends ConsumerState<LeagueSettingsScreen> {
  /// What the FA is changing; null until they change something.
  LeagueSettings? _draft;
  bool _busy = false;

  Future<void> _save(LeagueSettings saved) async {
    final draft = _draft;
    final me = ref.read(appUserProvider).value;
    if (draft == null || me == null) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(leagueSettingsRepositoryProvider)
          .save(draft, before: saved, by: me);
      if (!mounted) return;
      AppToast.success(context, 'League settings saved.');
      setState(() => _draft = null);
    } catch (error) {
      if (mounted) AppToast.error(context, appErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The pencil on season and fee (chairman only).
  Future<void> _editText({
    required String title,
    required String initial,
    required String? Function(String) validate,
    required void Function(String) apply,
    TextInputType keyboard = TextInputType.text,
    String? hint,
  }) async {
    final value = await showDialog<String>(
      context: context,
      builder: (_) => _TextDialog(
        title: title,
        initial: initial,
        validate: validate,
        keyboard: keyboard,
        hint: hint,
      ),
    );
    if (value != null && mounted) setState(() => apply(value));
  }

  /// MS-d: a phone or WhatsApp number may be empty (not added yet) or a
  /// Ghana number. Must match the rules.
  static String? _checkPhone(String v) {
    final s = v.trim();
    if (s.isEmpty) return null;
    return RegExp(r'^\+?[0-9 ]{9,16}$').hasMatch(s) &&
            normalizeGhanaPhone(s) != null
        ? null
        : 'Write a Ghana number, like 024 123 4567';
  }

  static String? _checkEmail(String v) {
    final s = v.trim();
    if (s.isEmpty) return null;
    return s.length <= 100 && RegExp(r'^[^@ ]+@[^@ ]+\.[^@ ]+$').hasMatch(s)
        ? null
        : 'Write an email like office@gedfa.org';
  }

  /// The office days and hours (chairman only).
  Future<void> _editHours(LeagueSettings s) async {
    final picked = await showDialog<(List<int>, int, int)>(
      context: context,
      builder: (_) => _HoursDialog(
        days: s.officeDays,
        opens: s.officeOpens,
        closes: s.officeCloses,
      ),
    );
    if (picked == null || !mounted) return;
    setState(
      () => _draft = s.copyWith(
        officeDays: picked.$1,
        officeOpens: picked.$2,
        officeCloses: picked.$3,
      ),
    );
  }

  /// "Help & contact": what everyone sees on the Help page (MS-d).
  Widget _contactCard(LeagueSettings s, bool isChairman) {
    _ValueRow text({
      required IconData icon,
      required Color color,
      required String label,
      required String value,
      required String? Function(String) validate,
      required LeagueSettings Function(String) apply,
      TextInputType keyboard = TextInputType.text,
      String? hint,
      // BK2 (Isaac, 22 Dec 2026): long ones (email, office, directions)
      // slide up from the bottom; short ones stay a pop-up
      int? slideUpMax,
      String? why,
    }) => _ValueRow(
      icon: icon,
      color: color,
      label: label,
      value: value,
      canEdit: isChairman,
      onEdit: slideUpMax == null
          ? () => _editText(
              title: label,
              initial: value,
              validate: validate,
              keyboard: keyboard,
              hint: hint,
              apply: (v) => _draft = apply(v.trim()),
            )
          : () async {
              final v = await showTextSheet(
                context,
                icon: icon,
                title: label,
                subtitle: why,
                label: label,
                initial: value,
                hint: hint,
                helper: 'Leave it empty if there is none yet.',
                maxLength: slideUpMax,
                validate: validate,
                keyboard: keyboard,
                capitalization: keyboard == TextInputType.emailAddress
                    ? TextCapitalization.none
                    : TextCapitalization.sentences,
                action: 'Done',
              );
              if (v != null && mounted) setState(() => _draft = apply(v));
            },
    );

    return SoftCard(
      header: const _ChairmanBand(),
      children: [
        text(
          icon: Icons.call_rounded,
          color: AppColors.greenInk,
          label: 'Office phone',
          value: s.contactPhone,
          keyboard: TextInputType.phone,
          hint: 'e.g. 024 123 4567 (empty: not added)',
          validate: _checkPhone,
          apply: (v) => s.copyWith(contactPhone: v),
        ),
        text(
          // The real WhatsApp logo, in WhatsApp's green (Isaac)
          icon: FontAwesomeIcons.whatsapp.data,
          color: AppColors.whatsAppGreen,
          label: 'WhatsApp',
          value: s.contactWhatsApp,
          keyboard: TextInputType.phone,
          hint: 'e.g. 024 123 4567 (empty: not added)',
          validate: _checkPhone,
          apply: (v) => s.copyWith(contactWhatsApp: v),
        ),
        text(
          icon: Icons.mail_rounded,
          color: AppColors.deepBlue,
          label: 'Email',
          value: s.contactEmail,
          keyboard: TextInputType.emailAddress,
          hint: 'e.g. office@gedfa.org',
          slideUpMax: 100,
          why: 'Help & contact: Email and Report a problem go here',
          validate: _checkEmail,
          apply: (v) => s.copyWith(contactEmail: v),
        ),
        text(
          icon: Icons.location_on_rounded,
          color: AppColors.tileOrange,
          label: 'Office',
          value: s.officePlace,
          hint: 'e.g. FA office, Apam',
          slideUpMax: 80,
          why: 'Where the FA office is; Help opens it on the map',
          validate: (v) => v.trim().length > 80 ? 'At most 80 letters' : null,
          apply: (v) => s.copyWith(officePlace: v),
        ),
        text(
          icon: Icons.directions_rounded,
          color: AppColors.tileSlate,
          label: 'Directions',
          value: s.officeDirections,
          hint: 'e.g. Near the district assembly',
          slideUpMax: 120,
          why: 'How to find the office',
          validate: (v) => v.trim().length > 120 ? 'At most 120 letters' : null,
          apply: (v) => s.copyWith(officeDirections: v),
        ),
        _ValueRow(
          icon: Icons.schedule_rounded,
          color: AppColors.goldInk,
          label: 'Office hours',
          value: hoursText(s.officeDays, s.officeOpens, s.officeCloses) ?? '',
          canEdit: isChairman,
          onEdit: () => _editHours(s),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(leagueSettingsProvider);
    final isChairman = ref.watch(appUserProvider).value?.isChairman ?? false;

    return Scaffold(
      appBar: GedfaAppBar(
        title: 'League settings',
        subtitle: 'District FA · More',
        leading: const AppBackButton(fallback: Routes.adminMore),
      ),
      body: settingsAsync.when(
        loading: () => const LoadingView(message: 'Loading league settings…'),
        error: (error, _) => ErrorView(message: appErrorMessage(error)),
        data: (saved) {
          final s = _draft ?? saved;
          void change(LeagueSettings next) => setState(() => _draft = next);

          return Stack(
            children: [
              ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                children: [
                  ResponsiveCenter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SectionTitle('Registration'),
                        SoftCard(
                          children: [
                            _Switch(
                              icon: Icons.how_to_reg_rounded,
                              color: AppColors.greenInk,
                              title: 'New teams can register',
                              on: s.teamRegistrationOpen,
                              onText: 'Clubs can send a registration',
                              offText: '"Register your team" is hidden',
                              onChanged: (v) =>
                                  change(s.copyWith(teamRegistrationOpen: v)),
                            ),
                            _Switch(
                              icon: Icons.person_add_rounded,
                              color: AppColors.deepBlue,
                              title: 'Teams can add players',
                              on: s.playerRegistrationOpen,
                              onText: 'Teams can add new players',
                              offText: '"Add player" is hidden',
                              onChanged: (v) =>
                                  change(s.copyWith(playerRegistrationOpen: v)),
                            ),
                          ],
                        ),
                        const HintLine(
                          icon: Icons.notifications_rounded,
                          text:
                              'When closed, the buttons are hidden and the '
                              'security rules refuse new registrations. '
                              'Players already sent can still be reviewed. '
                              'Every official sees a note in the bell.',
                        ),
                        const SizedBox(height: 18),
                        const SectionTitle('Squad numbers'),
                        SoftCard(
                          children: [
                            _Stepper(
                              icon: Icons.groups_rounded,
                              color: AppColors.tileTeal,
                              title: 'Squad size',
                              subtitle: 'Most players per competition',
                              value: s.maxSquadSize,
                              min: 11,
                              max: 40,
                              onChanged: (v) =>
                                  change(s.copyWith(maxSquadSize: v)),
                            ),
                            _Stepper(
                              icon: Icons.sports_soccer_rounded,
                              color: AppColors.deepBlue,
                              title: 'Matchday squad',
                              subtitle: 'Starting 11 + substitutes',
                              value: s.matchdaySquad,
                              min: 11,
                              max: 23,
                              onChanged: (v) =>
                                  change(s.copyWith(matchdaySquad: v)),
                            ),
                            _Stepper(
                              icon: Icons.swap_horiz_rounded,
                              color: AppColors.tileOrange,
                              title: 'Substitutes allowed',
                              subtitle: 'Changes during a match',
                              value: s.matchdaySubs,
                              min: 0,
                              max: 12,
                              onChanged: (v) =>
                                  change(s.copyWith(matchdaySubs: v)),
                            ),
                            _Stepper(
                              icon: Icons.rule_rounded,
                              color: AppColors.tileSlate,
                              title: 'Fewest players to start',
                              subtitle: 'The sheet stays red until then',
                              value: s.minPlayers,
                              min: 7,
                              max: 11,
                              onChanged: (v) =>
                                  change(s.copyWith(minPlayers: v)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        // 4d1 (mockup 4d, "League settings, chairman only")
                        const SectionTitle('Match reports'),
                        SoftCard(
                          children: [
                            _SwitchPair(
                              title: "Commissioner's report",
                              on: s.commissionerOn,
                              onChanged: isChairman
                                  ? (v) => change(s.copyWith(commissionerOn: v))
                                  : null,
                            ),
                            _SwitchPair(
                              title: 'Signed sheet photo',
                              note:
                                  'The referee adds a photo of the signed '
                                  'paper.',
                              on: s.sheetPhotoOn,
                              onChanged: isChairman
                                  ? (v) => change(s.copyWith(sheetPhotoOn: v))
                                  : null,
                            ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                          child: Text(
                            'Only the chairman can change these. Switching '
                            "the commissioner's report on counts for matches "
                            'that kick off after that. When a match has no '
                            'commissioner, the referee sends it.',
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.45,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        const SectionTitle('Season and fee'),
                        SoftCard(
                          header: const _ChairmanBand(),
                          children: [
                            _ValueRow(
                              icon: Icons.calendar_month_rounded,
                              color: AppColors.goldInk,
                              label: 'Season',
                              value: Season.label(s.season),
                              canEdit: isChairman,
                              onEdit: () => _editText(
                                title: 'Season',
                                initial: Season.label(s.season),
                                hint: 'e.g. 2027/28',
                                validate: (v) =>
                                    RegExp(
                                      r'^20\d{2}/\d{2}$',
                                    ).hasMatch(v.trim())
                                    ? null
                                    : 'Write it like 2027/28',
                                apply: (v) => _draft = s.copyWith(
                                  season: v.trim().replaceAll('/', '-'),
                                ),
                              ),
                            ),
                            _ValueRow(
                              icon: Icons.payments_rounded,
                              color: AppColors.greenInk,
                              label: 'Affiliation fee',
                              value: cedis(s.fee),
                              canEdit: isChairman,
                              onEdit: () => _editText(
                                title: 'Affiliation fee (GH₵)',
                                initial: '${s.fee}',
                                keyboard: TextInputType.number,
                                validate: (v) {
                                  final n = int.tryParse(v.trim());
                                  return n == null || n < 1 || n > 100000
                                      ? 'Enter an amount in cedis'
                                      : null;
                                },
                                apply: (v) => _draft = s.copyWith(
                                  fee: int.parse(v.trim()),
                                ),
                              ),
                            ),
                            // BK: where clubs pay (GEDFA no longer takes
                            // MoMo). Saved on its own from the sheet.
                            _PayAccountRow(
                              account: saved.payAccount,
                              canEdit: isChairman,
                              onEdit: () async {
                                final done = await showPayAccountSheet(
                                  context,
                                  current: saved.payAccount,
                                );
                                if (done == true && context.mounted) {
                                  AppToast.success(
                                    context,
                                    'Payment account saved. Every FA '
                                    'official was told.',
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                        if (isChairman)
                          const HintLine(
                            icon: Icons.info_outline_rounded,
                            text:
                                'A new season starts a new fee for every '
                                'team. Change it only when the new season '
                                'begins.',
                          ),
                        const SizedBox(height: 18),
                        const SectionTitle('Help & contact'),
                        _contactCard(s, isChairman),
                        const HintLine(
                          icon: Icons.help_rounded,
                          text:
                              "Shown on everyone's Help & contact page. "
                              'Empty ones say "Not added yet".',
                        ),
                        const SizedBox(height: 18),
                        const SectionTitle('League table'),
                        const SoftCard(
                          children: [
                            ValueRow(
                              icon: Icons.leaderboard_rounded,
                              color: AppColors.tileViolet,
                              title: 'Tie-breakers: as the Premier League',
                              subtitle:
                                  'Points, then goal difference, goals '
                                  'scored, head-to-head',
                            ),
                          ],
                        ),
                        // Squad lists repair: only in debug builds (Isaac,
                        // 10 Nov 2026). Dev needed it once; prod starts with
                        // the lists, so the release app doesn't show it.
                        if (kDebugMode) ...[
                          const SizedBox(height: 18),
                          const SectionTitle('Team sheets (debug only)'),
                          const SoftCard(children: [_SquadListsTile()]),
                          const HintLine(
                            icon: Icons.bug_report_outlined,
                            text:
                                'Each team has a list of its approved '
                                'players for every competition and age group. '
                                'Repair adds players approved before the lists '
                                'existed. Safe to run again. Hidden in the '
                                'release app.',
                          ),
                        ],
                        // HT3: needed once on dev, like the squad lists
                        if (kDebugMode) ...[
                          const SizedBox(height: 18),
                          const SectionTitle(
                            'Juvenile age groups (debug only)',
                          ),
                          const SoftCard(children: [_AgeGroupsTile()]),
                          const HintLine(
                            icon: Icons.bug_report_outlined,
                            text:
                                'Writes U13, U15 and U17 on every juvenile '
                                'club from before clubs chose their age '
                                'groups. The FA or the club then takes out '
                                "what it doesn't have. Safe to run again. "
                                'Hidden in the release app.',
                          ),
                        ],
                        const SizedBox(height: 18),
                        const SectionTitle('Recent changes'),
                        const _History(),
                      ],
                    ),
                  ),
                ],
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _SaveBar(
                  dirty:
                      _draft != null && _draft!.changesFrom(saved).isNotEmpty,
                  busy: _busy,
                  onSave: () => _save(saved),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Squad lists (3.1a1): Repair puts every approved player on their list.
class _SquadListsTile extends ConsumerStatefulWidget {
  const _SquadListsTile();

  @override
  ConsumerState<_SquadListsTile> createState() => _SquadListsTileState();
}

class _SquadListsTileState extends ConsumerState<_SquadListsTile> {
  bool _busy = false;

  Future<void> _repair() async {
    setState(() => _busy = true);
    try {
      // Squad lists (3.1a1) and the players' photos for the face check
      // (3.6a)
      final players = ref.read(playerRepositoryProvider);
      final fixed =
          await players.repairSquadLists() + await players.repairPlayerPhotos();
      // Season stats: reports approved before the short copies (SS-D)
      final copied = await ref
          .read(matchReportRepositoryProvider)
          .repairStats();
      if (!mounted) return;
      AppToast.success(
        context,
        fixed == 0 && copied == 0
            ? 'Squad lists, photos and Season stats are up to date.'
            : 'Repaired: $fixed ${fixed == 1 ? 'player' : 'players'}, '
                  '$copied ${copied == 1 ? 'match' : 'matches'} for '
                  'Season stats.',
      );
    } catch (error) {
      if (mounted) AppToast.error(context, appErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueRow(
      icon: Icons.build_rounded,
      color: AppColors.tileSlate,
      title: 'Squad lists and stats',
      subtitle:
          'Approved players for team sheets and the face check; approved '
          'reports for Season stats',
      trailing: PillButton(label: 'Repair', busy: _busy, onPressed: _repair),
    );
  }
}

/// Juvenile age groups (HT3): Repair writes all three on the old clubs.
class _AgeGroupsTile extends ConsumerStatefulWidget {
  const _AgeGroupsTile();

  @override
  ConsumerState<_AgeGroupsTile> createState() => _AgeGroupsTileState();
}

class _AgeGroupsTileState extends ConsumerState<_AgeGroupsTile> {
  bool _busy = false;

  Future<void> _repair() async {
    setState(() => _busy = true);
    try {
      final fixed = await ref.read(ageGroupsRepositoryProvider).repair();
      if (!mounted) return;
      AppToast.success(
        context,
        fixed == 0
            ? 'The age groups are up to date.'
            : 'Age groups repaired: $fixed fixed.',
      );
    } catch (error) {
      if (mounted) AppToast.error(context, appErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ValueRow(
    icon: Icons.child_care_rounded,
    color: AppColors.tileViolet,
    title: 'Clubs from before',
    subtitle: 'Juvenile clubs with no age groups saved yet',
    trailing: PillButton(label: 'Repair', busy: _busy, onPressed: _repair),
  );
}

/// "New teams can register  ● Open  [switch]"
class _Switch extends StatelessWidget {
  const _Switch({
    required this.icon,
    required this.color,
    required this.title,
    required this.on,
    required this.onText,
    required this.offText,
    required this.onChanged,
  });

  final IconData icon;
  final Color color;
  final String title;
  final bool on;
  final String onText;
  final String offText;

  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: ValueRow(
        icon: icon,
        color: color,
        title: title,
        below: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            on
                ? const TonePill('Open', PillTone.green, dot: true)
                : const TonePill('Closed', PillTone.grey),
            const SizedBox(height: 2),
            Text(
              on ? onText : offText,
              style: TextStyle(
                fontSize: 11.5,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        trailing: Switch(value: on, onChanged: onChanged),
        onTap: () => onChanged(!on),
      ),
    );
  }
}

/// 4d1: one thing with a switch for the Division and one for the Juvenile,
/// and a line that says who it is on for.
class _SwitchPair extends StatelessWidget {
  const _SwitchPair({
    required this.title,
    required this.on,
    required this.onChanged,
    this.note,
  });

  final String title;
  final String? note;
  final Set<Competition> on;

  /// Null: only to look at (not the chairman).
  final ValueChanged<Set<Competition>>? onChanged;

  String get _says => switch (on.length) {
    0 => 'Off for both',
    1 => 'On for the ${on.single.label} only',
    _ => 'On for both',
  };

  @override
  Widget build(BuildContext context) {
    final small = TextStyle(
      fontSize: 12,
      height: 1.4,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (note != null) Text(note!, style: small),
                Text(_says, style: small),
              ],
            ),
          ),
          for (final c in Competition.values)
            // "Commissioner's report, Division" for a screen reader
            Semantics(
              label: title,
              child: SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                visualDensity: VisualDensity.compact,
                title: Text(
                  c.label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                value: on.contains(c),
                onChanged: onChanged == null
                    ? null
                    : (v) => onChanged!(v ? {...on, c} : on.difference({c})),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Squad size   (−) 30 (+)"
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;

    Widget button(IconData icon, String tip, int? next) => IconButton(
      tooltip: tip,
      onPressed: next == null ? null : () => onChanged(next),
      icon: Icon(icon, size: 18),
      style: IconButton.styleFrom(
        fixedSize: const Size(30, 30),
        minimumSize: const Size(30, 30),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.padded,
        backgroundColor: dark ? AppColors.darkNavPill : AppColors.navPill,
        foregroundColor: dark ? AppColors.darkLink : AppColors.deepBlue,
      ),
    );

    return ValueRow(
      icon: icon,
      color: color,
      title: title,
      subtitle: subtitle,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(Icons.remove_rounded, 'Fewer', value > min ? value - 1 : null),
          SizedBox(
            width: 30,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ),
          button(Icons.add_rounded, 'More', value < max ? value + 1 : null),
        ],
      ),
    );
  }
}

/// "Only the chairman can change these" across the top of Season and fee.
class _ChairmanBand extends StatelessWidget {
  const _ChairmanBand();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? AppColors.darkPendingText : AppColors.pendingText;
    return ColoredBox(
      color: dark ? AppColors.darkPendingBg : AppColors.goldBg,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            Icon(Icons.lock_rounded, size: 16, color: ink),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Only the chairman can change these',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Affiliation fee / GH₵ 1,000   [Edit]" (a lock when not the chairman).
class _ValueRow extends StatelessWidget {
  const _ValueRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.canEdit,
    required this.onEdit,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final bool canEdit;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final empty = value.isEmpty;
    return ValueRow(
      icon: icon,
      color: color,
      label: label,
      value: empty ? 'Not added yet' : value,
      valueStyle: empty
          ? TextStyle(
              fontWeight: FontWeight.w500,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            )
          : null,
      trailing: canEdit
          ? PillButton(label: 'Edit', onPressed: onEdit)
          : Icon(
              Icons.lock_outline_rounded,
              size: 18,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
    );
  }
}

/// BK: "Payment account · GCB Bank · 1441 0001 2345 6" with the bank's
/// logo; Edit pulls up the form (chairman), a lock for everyone else.
class _PayAccountRow extends StatelessWidget {
  const _PayAccountRow({
    required this.account,
    required this.canEdit,
    required this.onEdit,
  });

  final PayAccount? account;
  final bool canEdit;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final account = this.account;
    final muted = scheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          if (account == null)
            const ColourSquare(
              icon: Icons.account_balance_rounded,
              color: AppColors.tileOrange,
              size: 34,
              glow: false,
            )
          else
            BankLogo(bank: account.bank, width: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Payment account',
                  style: TextStyle(fontSize: 11.5, color: muted, height: 1.35),
                ),
                Text(
                  account?.shortText ?? 'Not added yet',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: account == null
                        ? FontWeight.w500
                        : FontWeight.w600,
                    color: account == null ? muted : scheme.onSurface,
                  ),
                ),
                if (account != null)
                  Text(
                    '${account.accountName} · ${account.branch}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: muted),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (canEdit)
            PillButton(
              label: account == null ? 'Add' : 'Edit',
              onPressed: onEdit,
            )
          else
            Icon(Icons.lock_outline_rounded, size: 18, color: muted),
        ],
      ),
    );
  }
}

/// The last changes as a small timeline: what, then who and when. So
/// nobody can quietly open registration for a friend.
class _History extends ConsumerWidget {
  const _History();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final history = ref.watch(settingsHistoryProvider).value ?? const [];

    if (history.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(
          'No changes yet.',
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
        ),
      );
    }
    return SoftCard(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
          child: Column(
            children: [
              for (final entry in history)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.only(top: 5),
                        decoration: const BoxDecoration(
                          color: AppColors.deepBlue,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final line in entry.changes)
                              Text(
                                line,
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            Text(
                              [
                                entry.byName,
                                if (entry.at case final at?) formatDateTime(at),
                              ].join(' · '),
                              style: TextStyle(
                                fontSize: 10.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SaveBar extends StatelessWidget {
  const _SaveBar({
    required this.dirty,
    required this.busy,
    required this.onSave,
  });

  final bool dirty;
  final bool busy;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: FilledButton(
                onPressed: dirty && !busy ? onSave : null,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  shape: const StadiumBorder(),
                ),
                child: busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : Text(dirty ? 'Save changes' : 'No changes'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TextDialog extends StatefulWidget {
  const _TextDialog({
    required this.title,
    required this.initial,
    required this.validate,
    required this.keyboard,
    this.hint,
  });

  final String title;
  final String initial;
  final String? Function(String) validate;
  final TextInputType keyboard;
  final String? hint;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          keyboardType: widget.keyboard,
          inputFormatters: widget.keyboard == TextInputType.number
              ? [FilteringTextInputFormatter.digitsOnly]
              : null,
          decoration: InputDecoration(hintText: widget.hint),
          validator: (v) => widget.validate(v ?? ''),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.of(context).pop(_controller.text);
          },
          style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
          child: const Text('OK'),
        ),
      ],
    );
  }
}

/// Office days (Mon … Sun pills) and opening and closing times. Pops
/// (days, opens, closes), or null for Cancel.
class _HoursDialog extends StatefulWidget {
  const _HoursDialog({
    required this.days,
    required this.opens,
    required this.closes,
  });

  final List<int> days;
  final int opens;
  final int closes;

  @override
  State<_HoursDialog> createState() => _HoursDialogState();
}

class _HoursDialogState extends State<_HoursDialog> {
  late final _days = {...widget.days};
  late int _opens = widget.opens;
  late int _closes = widget.closes;

  static const _letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static const _names = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  Future<void> _pick(bool opening) async {
    final now = opening ? _opens : _closes;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: now ~/ 60, minute: now % 60),
      helpText: opening ? 'Opens at' : 'Closes at',
    );
    if (picked == null || !mounted) return;
    setState(() {
      final minutes = picked.hour * 60 + picked.minute;
      if (opening) {
        _opens = minutes;
      } else {
        _closes = minutes;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final wrongTimes = _days.isNotEmpty && _closes <= _opens;

    Widget time(String label, int minutes, bool opening) => Expanded(
      child: OutlinedButton(
        onPressed: () => _pick(opening),
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: const TextStyle(fontSize: 11)),
            Text(
              clockText(minutes),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );

    return AlertDialog(
      title: const Text('Office hours'),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Open on',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var d = 1; d <= 7; d++)
                  Expanded(
                    child: Center(
                      child: Semantics(
                        label: _names[d - 1],
                        selected: _days.contains(d),
                        button: true,
                        excludeSemantics: true,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => setState(
                            () => _days.contains(d)
                                ? _days.remove(d)
                                : _days.add(d),
                          ),
                          child: Container(
                            width: 32,
                            height: 32,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _days.contains(d)
                                  ? (dark
                                        ? AppColors.ghanaGold
                                        : AppColors.navy)
                                  : null,
                              border: Border.all(
                                color: _days.contains(d)
                                    ? Colors.transparent
                                    : scheme.outline,
                              ),
                            ),
                            child: Text(
                              _letters[d - 1],
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: _days.contains(d)
                                    ? (dark ? AppColors.navy : Colors.white)
                                    : scheme.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                time('Opens', _opens, true),
                const SizedBox(width: 10),
                time('Closes', _closes, false),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              wrongTimes
                  ? 'Closing must be after opening.'
                  : _days.isEmpty
                  ? 'No days: the Help page says the hours are not added yet.'
                  : hoursText(_days.toList(), _opens, _closes)!,
              style: TextStyle(
                fontSize: 12,
                color: wrongTimes ? scheme.error : scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: wrongTimes
              ? null
              : () => Navigator.of(
                  context,
                ).pop((_days.toList()..sort(), _opens, _closes)),
          style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
          child: const Text('OK'),
        ),
      ],
    );
  }
}
