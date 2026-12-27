import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';
import 'package:gedfa_connect/core/widgets/floating_search.dart';
import 'package:gedfa_connect/features/dashboard/domain/home_screens.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_request_repository.dart';
import 'package:gedfa_connect/features/teams/domain/official.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:gedfa_connect/features/teams/domain/team_request.dart';

const homeSearchHint = 'Find a team, player, match or screen';

/// What the FA's Home finds for [query] (HT6; the screens first since
/// Season Stats 2, B): screens and tiles by name; players by name, ID or
/// #number; teams by name, town or one of their officials; matches by
/// team ("AFR v POT") or by an official of the match, the nearest date
/// first. [open] gets the route of the one that is tapped.
List<SearchSuggestion> homeSuggestions(
  String query, {
  required List<Player> players,
  required List<Team> teams,
  required List<TeamRequest> requests,
  required List<Fixture> fixtures,
  required Map<String, MatchOfficials> officials,
  required DateTime now,
  required void Function(String route) open,
}) {
  if (query.trim().isEmpty) return const [];
  const badge = AccentIcon(icon: Icons.badge_rounded, tone: AccentTone.blue);
  const crest = AccentIcon(icon: AppIcons.teamCrest, tone: AccentTone.blue);
  const calendar = AccentIcon(icon: AppIcons.fixtures, tone: AccentTone.blue);
  final byUid = {for (final r in requests) r.uid: r};

  final foundTeams = <SearchSuggestion>[];
  for (final t in teams) {
    final byName = matchesSearch(query, [t.name, t.shortName, t.town]);
    final Official? person = byName
        ? null
        : (byUid[t.requestUid]?.officials ?? const <Official>[])
              .where((o) => matchesSearch(query, [o.name]))
              .firstOrNull;
    if (!byName && person == null) continue;
    foundTeams.add(
      SearchSuggestion(
        group: 'Teams',
        title: t.name,
        subtitle: person == null
            ? [t.shortName, t.town].join(' · ')
            : '${person.role == OfficialRole.teamManager ? 'Manager' : person.roleText}: '
                  '${person.name}',
        leading: crest,
        onTap: () => open(
          t.requestUid == null
              ? Routes.adminTeamPlayers(t.id)
              : Routes.adminRequest(t.requestUid!),
        ),
      ),
    );
  }

  Duration away(Fixture f) => f.kickoffAt == null
      ? const Duration(days: 9999)
      : f.kickoffAt!.difference(now).abs();
  final foundMatches = <(Fixture, String)>[];
  for (final f in fixtures) {
    if (f.isCancelled) continue;
    final names = '${f.home.shortName} v ${f.away.shortName}';
    if (matchesSearch(query, [names, f.home.name, f.away.name])) {
      foundMatches.add((f, f.venue));
      continue;
    }
    for (final e in (officials[f.id]?.places ?? const {}).entries) {
      if (!matchesSearch(query, [e.value.name])) continue;
      foundMatches.add((f, '${e.key.label}: ${e.value.name}'));
      break;
    }
  }
  foundMatches.sort((a, b) => away(a.$1).compareTo(away(b.$1)));

  return [
    for (final s in searchScreens(query))
      SearchSuggestion(
        group: 'Screens',
        title: s.title,
        subtitle: s.place,
        leading: AccentIcon(icon: s.icon, tone: AccentTone.gold),
        onTap: () => open(s.route(DateTime.now().millisecondsSinceEpoch)),
      ),
    for (final p in players.where((p) => p.matches(query)).take(5))
      SearchSuggestion(
        group: 'Players',
        title: p.fullName,
        subtitle: [
          p.teamName,
          if (p.isJuvenile) ?p.ageGroup?.label else 'No. ${p.jerseyNo}',
          ?p.playerCode,
        ].join(' · '),
        leading: badge,
        onTap: () => open(
          p.isJuvenile
              ? Routes.adminJuvenileChild(p.id)
              : Routes.adminPlayer(p.id),
        ),
      ),
    ...foundTeams.take(4),
    for (final (f, line) in foundMatches.take(4))
      SearchSuggestion(
        group: 'Matches',
        title: [
          '${f.home.shortName} v ${f.away.shortName}',
          if (f.kickoffAt case final at?) formatShortDate(at),
        ].join(', '),
        subtitle: line,
        leading: calendar,
        onTap: () => open(Routes.adminMatch(f.id)),
      ),
  ];
}

/// The search on the FA's Home: the box and, as words are typed, what it
/// finds. It reads its lists only while it is open.
class HomeSearch extends ConsumerStatefulWidget {
  const HomeSearch({
    super.key,
    required this.now,
    required this.open,
    required this.onClose,
    this.onOutside,
  });

  final DateTime now;
  final void Function(String route) open;
  final VoidCallback onClose;
  final VoidCallback? onOutside;

  @override
  ConsumerState<HomeSearch> createState() => _HomeSearchState();
}

class _HomeSearchState extends ConsumerState<HomeSearch> {
  String _query = '';

  @override
  Widget build(BuildContext context) => FloatingSearchBox(
    hint: homeSearchHint,
    pinned: true,
    onChanged: (v) => setState(() => _query = v),
    onClose: widget.onClose,
    onOutside: widget.onOutside,
    maxPanelHeight: 560,
    noMatchHint: 'Try a team, a player, an official, a match or a screen.',
    suggestions: homeSuggestions(
      _query,
      players: ref.watch(allPlayersProvider).value ?? const [],
      teams: ref.watch(allTeamsProvider).value ?? const [],
      requests: ref.watch(allTeamRequestsProvider).value ?? const [],
      fixtures: ref.watch(seasonFixturesProvider).value ?? const [],
      officials: ref.watch(seasonOfficialsProvider).value ?? const {},
      now: widget.now,
      open: widget.open,
    ),
  );
}

/// The search box in a laptop's header: a tap, or Ctrl K, makes it ready
/// to type.
class HeaderSearchBox extends StatelessWidget {
  const HeaderSearchBox({super.key, required this.onTap});

  static const width = 400.0;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: '$homeSearchHint, Ctrl K',
      excludeSemantics: true,
      child: Material(
        color: scheme.surface,
        shape: StadiumBorder(side: BorderSide(color: dashboardBorder(context))),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Container(
            width: width,
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Icon(Icons.search_rounded, color: scheme.onSurface),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    homeSearchHint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: dashboardBorder(context)),
                  ),
                  child: Text(
                    'Ctrl K',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ctrl K (⌘ K on a Mac) opens the search, Esc closes it.
bool isSearchKey(KeyEvent event) =>
    event is KeyDownEvent &&
    event.logicalKey == LogicalKeyboardKey.keyK &&
    (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed);
