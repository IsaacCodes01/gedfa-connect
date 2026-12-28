import 'package:flutter/material.dart' show IconData, Icons;
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';
import 'package:gedfa_connect/core/widgets/floating_search.dart'
    show matchesSearch;

/// A screen the search on the FA's Home can open (Season Stats 2, B).
///
/// A new FA screen gets a line in [faScreens]. `home_screens_test.dart`
/// checks that each line opens a real page of the app.
class HomeScreen {
  const HomeScreen(this.title, this.place, this.icon, this.route, this.words);

  /// The name in the screen's own app bar, or on its tile.
  final String title;

  /// Where people find it by hand: "In Fixtures".
  final String place;
  final IconData icon;

  /// [n] is new for every tap, for a tile that opens an exact place.
  final String Function(int n) route;

  /// Other words people may type for it.
  final String words;
}

const _tab = 'Opens the tab';

final faScreens = <HomeScreen>[
  HomeScreen(
    'Season stats',
    'On Home',
    Icons.leaderboard_rounded,
    (_) => Routes.adminStats,
    'goals top scorers assists yellow red cards clean sheets ranking',
  ),
  HomeScreen(
    'Teams',
    _tab,
    AppIcons.teamCrest,
    (_) => Routes.admin,
    'clubs new requests registration approve',
  ),
  HomeScreen(
    'Team changes',
    'In Teams',
    Icons.swap_horiz_rounded,
    (_) => Routes.adminChanges,
    'change requests name logo competitions age groups',
  ),
  HomeScreen(
    'Suspended teams',
    'In Teams',
    Icons.gpp_bad_rounded,
    (_) => Routes.adminSuspendedTeams,
    'ban clubs lift',
  ),
  HomeScreen(
    'Players',
    _tab,
    AppIcons.players,
    (_) => Routes.adminPlayers,
    'approve registration squad',
  ),
  HomeScreen(
    'Juvenile players',
    'In Players',
    Icons.child_care_rounded,
    (_) => Routes.adminPlayersJuvenile,
    'children U13 U15 U17',
  ),
  HomeScreen(
    'Squads ready',
    'On Home',
    Icons.fact_check_rounded,
    Routes.adminSquadsNotReady,
    'not ready matchday 18 players',
  ),
  HomeScreen(
    'Suspended players',
    'In Players',
    Icons.gavel_rounded,
    (_) => Routes.adminSuspended,
    'ban red card lift',
  ),
  HomeScreen(
    'Fixtures',
    _tab,
    AppIcons.fixtures,
    (_) => Routes.adminFixtures,
    'matches results scores postponed cancelled matchday calendar',
  ),
  HomeScreen(
    'Add a match',
    'In Fixtures',
    Icons.add_circle_rounded,
    (_) => Routes.adminNewFixture,
    'new fixture',
  ),
  HomeScreen(
    'Competitions',
    'In Fixtures',
    Icons.emoji_events_rounded,
    (_) => Routes.adminCompetitions,
    'league cup gala draw postpone',
  ),
  HomeScreen(
    'Make the season',
    'In Fixtures',
    Icons.edit_calendar_rounded,
    (_) => Routes.adminSeason,
    'fixtures matches draw publish',
  ),
  HomeScreen(
    'Match reports',
    'In Fixtures',
    Icons.history_edu_rounded,
    (_) => Routes.adminReports,
    'review late referee approve commissioner read',
  ),
  HomeScreen(
    'Announcements',
    'In More',
    Icons.campaign_rounded,
    (_) => Routes.adminAnnouncements,
    'news pinned',
  ),
  HomeScreen(
    'New announcement',
    'In Announcements',
    Icons.post_add_rounded,
    (_) => Routes.adminNewAnnouncement,
    'write news send message',
  ),
  HomeScreen(
    'Season fees',
    'In More',
    Icons.payments_rounded,
    (_) => Routes.adminFees,
    'payments money paid momo receipt',
  ),
  HomeScreen(
    'Fees collected',
    'On Home',
    Icons.account_balance_wallet_rounded,
    Routes.adminFeesOwing,
    'owing owe payments',
  ),
  HomeScreen(
    'People & roles',
    'In More',
    Icons.manage_accounts_rounded,
    (_) => Routes.adminPeople,
    'and officials referees chairman access',
  ),
  HomeScreen(
    'Invite someone',
    'In People & roles',
    Icons.person_add_rounded,
    (_) => Routes.adminInvite,
    'add official referee new',
  ),
  HomeScreen(
    'Juvenile screening',
    'In More',
    Icons.child_care_rounded,
    (_) => Routes.adminScreening,
    'age check days',
  ),
  HomeScreen(
    'League settings',
    'In More',
    Icons.tune_rounded,
    (_) => Routes.adminLeagueSettings,
    'season fee bank account squad size contact',
  ),
  HomeScreen(
    'Notifications',
    'The bell on Home',
    Icons.notifications_rounded,
    (_) => Routes.adminNotifications,
    'notes bell unread',
  ),
  HomeScreen(
    'My profile',
    'In More',
    Icons.person_rounded,
    (_) => '${Routes.adminMore}/profile',
    'account name phone email password',
  ),
  HomeScreen(
    'Settings',
    'In More',
    Icons.settings_rounded,
    (_) => '${Routes.adminMore}/settings',
    'dark mode appearance data saver',
  ),
  HomeScreen(
    'Help & contact',
    'In More',
    Icons.help_rounded,
    (_) => '${Routes.adminMore}/help',
    'and phone whatsapp email office',
  ),
  HomeScreen(
    'About Gedfa Connect',
    'In More',
    Icons.info_rounded,
    (_) => '${Routes.adminMore}/about',
    'version iqolabs',
  ),
  HomeScreen(
    'More',
    _tab,
    Icons.more_horiz_rounded,
    (_) => Routes.adminMore,
    'log out sign out menu league rules',
  ),
];

/// The screens for [query], part of a word and any capitals: first the
/// ones whose name starts with it, then a word of the name, then anywhere
/// in the name, then the other words (from 3 letters, or "a" would find
/// everything).
List<HomeScreen> searchScreens(String query, {int most = 4}) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return const [];
  int? rank(HomeScreen s) {
    final title = s.title.toLowerCase();
    if (title.startsWith(q)) return 0;
    if (title.contains(' $q')) return 1;
    if (title.contains(q)) return 2;
    return q.length > 2 && matchesSearch(q, [s.words]) ? 3 : null;
  }

  return [
    for (var r = 0; r < 4; r++)
      for (final s in faScreens)
        if (rank(s) == r) s,
  ].take(most).toList();
}
