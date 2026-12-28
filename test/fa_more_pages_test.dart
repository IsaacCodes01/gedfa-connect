import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/constants/approval_status.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/core/widgets/slide_up_sheet.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/league/presentation/league_settings_screen.dart';
import 'package:gedfa_connect/features/notifications/data/notifications_repository.dart';
import 'package:gedfa_connect/features/notifications/domain/announcement.dart';
import 'package:gedfa_connect/features/notifications/presentation/fa_announcements_screen.dart';
import 'package:gedfa_connect/features/payments/data/payment_repository.dart';
import 'package:gedfa_connect/features/payments/presentation/fa_fees_screen.dart';
import 'package:gedfa_connect/features/people/data/people_repository.dart';
import 'package:gedfa_connect/features/people/domain/invite.dart';
import 'package:gedfa_connect/features/people/domain/member.dart';
import 'package:gedfa_connect/features/people/presentation/people_screen.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';
import 'package:gedfa_connect/features/players/domain/position.dart';
import 'package:gedfa_connect/features/screening/data/screening_repository.dart';
import 'package:gedfa_connect/features/screening/domain/screening_day.dart';
import 'package:gedfa_connect/features/screening/presentation/fa_screening_days_screen.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// MS-c (mockup S7): the FA's More pages in the new style, on a small
/// phone, light and dark.

Team _team(String id, String name, Set<Competition> c) => Team(
  id: id,
  name: name,
  shortName: id.toUpperCase(),
  town: 'Apam',
  categories: c,
  adminUids: const ['u'],
  requestUid: 'req-$id',
);

final _teams = [
  _team('ruf', 'Royal Unique FC', {Competition.division}),
  _team('ast', 'Asebu Stars', {Competition.division, Competition.juvenile}),
  _team('ojr', 'Ojobi Rangers', {Competition.juvenile}),
];

Player _child(String id, AgeGroup group, String team) => Player(
  id: id,
  teamId: team,
  teamName: team,
  category: Competition.juvenile,
  ageGroup: group,
  fullName: 'Child $id',
  dob: DateTime(2012),
  position: Position.cm,
  jerseyNo: 10,
  status: ApprovalStatus.pending,
);

// To look at the switches: FA_MORE_OUT=folder flutter test this file
final _out = Platform.environment['FA_MORE_OUT'];

Future<void> _shot(WidgetTester tester, String name) async {
  if (_out == null) return;
  final box = tester.renderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).first,
  );
  await tester.runAsync(() async {
    final image = await box.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  Brightness brightness = Brightness.light,
  bool chairman = true,
  bool emptyLists = false,
}) async {
  tester.view.physicalSize = const Size(360, 740);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();

  final router = GoRouter(
    initialLocation: Routes.adminMore,
    routes: [GoRoute(path: Routes.adminMore, builder: (_, _) => page)],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appUserProvider.overrideWith(
          (ref) => Stream.value(
            AppUser(uid: 'me', role: UserRole.faAdmin, isChairman: chairman),
          ),
        ),
        authStateProvider.overrideWith((ref) => Stream.value(null)),
        allTeamsProvider.overrideWith((ref) => Stream.value(_teams)),
        myAnnouncementsProvider.overrideWith(
          (ref) => Stream.value(
            emptyLists
                ? const <Announcement>[]
                : [
                    Announcement(
                      id: 'a1',
                      title: 'Fixtures for round 3 are out',
                      body: 'Check your Fixtures tab for dates and grounds.',
                      to: Audience.everyone,
                      important: true,
                      pinned: true,
                      createdBy: 'me',
                      createdByName: 'Ama Owusu',
                      createdAt: DateTime.now(),
                    ),
                    const Announcement(
                      id: 'a2',
                      title: 'Referees meeting on Friday',
                      body: 'All referees meet at the FA office, 4 pm.',
                      to: Audience.referees,
                      important: false,
                      pinned: false,
                      createdBy: 'me',
                      createdByName: 'Ama Owusu',
                    ),
                  ],
          ),
        ),
        announcementSeenProvider.overrideWith(
          (ref, id) => Stream.value({'ruf': DateTime(2026, 12, 1)}),
        ),
        membersProvider.overrideWith(
          (ref) => Stream.value(const [
            Member(
              uid: 'me',
              role: UserRole.faAdmin,
              name: 'Ama Owusu',
              email: 'ama@example.com',
              isChairman: true,
            ),
            Member(
              uid: 'k',
              role: UserRole.faAdmin,
              name: 'Kwesi Annan',
              email: 'kwesi@example.com',
            ),
            Member(
              uid: 'r',
              role: UserRole.referee,
              name: 'Kofi Boateng',
              email: 'kofi@example.com',
            ),
          ]),
        ),
        pendingInvitesProvider.overrideWith(
          (ref) => Stream.value([
            Invite(
              email: 'kojo@example.com',
              name: 'Kojo Asare',
              role: UserRole.referee,
              status: 'pending',
              invitedBy: 'me',
              invitedByName: 'Ama Owusu',
              expiresAt: DateTime.now().add(const Duration(days: 5)),
            ),
          ]),
        ),
        seasonTotalsProvider.overrideWith(
          (ref) => Stream.value({'req-ruf': 1000, 'req-ast': 400}),
        ),
        waitingPaymentsProvider.overrideWith((ref) => Stream.value(const [])),
        leagueSettingsProvider.overrideWith(
          (ref) => Stream.value(const LeagueSettings()),
        ),
        settingsHistoryProvider.overrideWith(
          (ref) => Stream.value([
            SettingsChange(
              byName: 'Ama Owusu',
              changes: const ['Matchday squad: 16 → 18'],
              at: DateTime(2026, 11, 28),
            ),
          ]),
        ),
        upcomingScreeningsProvider.overrideWith(
          (ref) => Stream.value(
            emptyLists
                ? const <ScreeningDay>[]
                : [
                    ScreeningDay(
                      id: 's1',
                      startsAt: DateTime.now().add(const Duration(days: 9)),
                      venue: 'Apam Park',
                      groups: const [AgeGroup.u13, AgeGroup.u15],
                      note: 'Bring birth certificates',
                      announcementId: 'x',
                    ),
                  ],
          ),
        ),
        allPlayersProvider.overrideWith(
          (ref) => Stream.value([
            _child('c1', AgeGroup.u13, 'ast'),
            _child('c2', AgeGroup.u13, 'ojr'),
            _child('c3', AgeGroup.u15, 'ast'),
          ]),
        ),
      ],
      child: MaterialApp.router(
        theme: brightness == Brightness.light
            ? AppTheme.light()
            : AppTheme.dark(),
        routerConfig: router,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  for (final brightness in Brightness.values) {
    group('small phone, ${brightness.name}', () {
      testWidgets('Announcements: summary, pills and seen bars', (
        tester,
      ) async {
        await _pump(
          tester,
          const FaAnnouncementsScreen(),
          brightness: brightness,
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(SummaryCard), findsOneWidget);
        expect(
          find.text('2 sent · last today', findRichText: true),
          findsOneWidget,
        );
        expect(find.text('Important'), findsOneWidget);
        expect(find.text('Pinned'), findsOneWidget);
        expect(find.text('New announcement'), findsOneWidget);
      });

      testWidgets('Season fees: ring, filters, Paid pill', (tester) async {
        await _pump(tester, const FaFeesScreen(), brightness: brightness);
        expect(tester.takeException(), isNull);
        expect(find.byType(SummaryRing), findsOneWidget);
        expect(find.text('Paid'), findsWidgets);
        await tester.tap(find.text('Owing'));
        await tester.pump();
        expect(find.text('Royal Unique FC'), findsNothing);
        expect(find.text('Asebu Stars'), findsOneWidget);
      });

      testWidgets('People and roles: "officials", role pills', (tester) async {
        await _pump(tester, const PeopleScreen(), brightness: brightness);
        expect(tester.takeException(), isNull);
        // Isaac, 21 Dec 2026: officials, not "people on the app"
        expect(find.text('3 officials', findRichText: true), findsOneWidget);
        expect(find.text('Chairman'), findsOneWidget);
        await tester.tap(find.text('Invited'));
        await tester.pump();
        expect(find.text('Waiting'), findsOneWidget);
      });

      testWidgets('League settings: steppers, chairman band, timeline', (
        tester,
      ) async {
        await _pump(
          tester,
          const LeagueSettingsScreen(),
          brightness: brightness,
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Open'), findsNWidgets(2));
        expect(find.text('No changes'), findsOneWidget);
        await tester.tap(find.byTooltip('More').first);
        await tester.pump();
        expect(find.text('31'), findsOneWidget);
        expect(find.text('Save changes'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('Edit').first, 200);
        // Season and fee, and Help & contact (MS-d)
        expect(find.text('Only the chairman can change these'), findsWidgets);
        await tester.scrollUntilVisible(
          find.text('Matchday squad: 16 → 18'),
          200,
        );
      });

      testWidgets('Juvenile screening: violet summary and the day', (
        tester,
      ) async {
        await _pump(
          tester,
          const FaScreeningDaysScreen(),
          brightness: brightness,
        );
        expect(tester.takeException(), isNull);
        expect(
          find.text('3 players from 2 teams', findRichText: true),
          findsOneWidget,
        );
        expect(find.text('Apam Park'), findsOneWidget);
        expect(find.textContaining('Opens '), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Save and announce'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
      });
    });
  }

  testWidgets('not the chairman: a lock instead of Edit', (tester) async {
    await _pump(tester, const LeagueSettingsScreen(), chairman: false);
    await tester.scrollUntilVisible(find.text('Payment account'), 200);
    expect(find.text('MoMo number'), findsNothing);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Add'), findsNothing);
    expect(find.byIcon(Icons.lock_outline_rounded), findsWidgets);
  });

  testWidgets('4d1: match report switches, the chairman only, off at first', (
    tester,
  ) async {
    for (final chairman in [true, false]) {
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, const LeagueSettingsScreen(), chairman: chairman);
      final note = find.textContaining('the referee sends it.');
      await tester.scrollUntilVisible(note, 200);
      await tester.ensureVisible(find.text("Commissioner's report"));
      await tester.pumpAndSettle();
      expect(find.text('Off for both'), findsNWidgets(2));
      final rows = find.byType(SwitchListTile);
      expect(rows, findsNWidgets(4));
      Future<void> flip(int row) async {
        await tester.ensureVisible(rows.at(row));
        await tester.pumpAndSettle();
        await tester.tap(rows.at(row));
        await tester.pumpAndSettle();
      }

      await flip(0);
      if (!chairman) {
        expect(find.text('Off for both'), findsNWidgets(2));
        expect(find.text('No changes'), findsOneWidget);
        continue;
      }
      expect(find.text('On for the Division only'), findsOneWidget);
      await flip(1);
      expect(find.text('On for both'), findsOneWidget);
      await flip(3);
      expect(find.text('On for the Juvenile only'), findsOneWidget);
      await tester.ensureVisible(find.text("Commissioner's report"));
      await tester.pumpAndSettle();
      await _shot(tester, 'switches');
      expect(find.text('Save changes'), findsOneWidget);
      await flip(0);
      await flip(1);
      await flip(3);
      expect(find.text('Off for both'), findsNWidgets(2));
      expect(find.text('No changes'), findsOneWidget);
    }
  });

  testWidgets('BK: the chairman adds the payment account in a pull-up form', (
    tester,
  ) async {
    await _pump(tester, const LeagueSettingsScreen());
    final add = find.widgetWithText(PillButton, 'Add');
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    expect(find.text('Payment account'), findsOneWidget);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.text('Where clubs pay'), findsOneWidget);
    expect(find.text('Type the account number again'), findsOneWidget);
    await tester.tap(find.text('Choose the bank'));
    await tester.pumpAndSettle();
    expect(find.text('Search banks'), findsOneWidget);
    await tester.tap(find.text('Absa Bank Ghana'));
    await tester.pumpAndSettle();
    expect(find.text('Change'), findsOneWidget);
  });

  testWidgets('nothing yet: empty Announcements and Screening', (tester) async {
    await _pump(tester, const FaAnnouncementsScreen(), emptyLists: true);
    expect(find.text('No announcements yet'), findsOneWidget);
    await _pump(tester, const FaScreeningDaysScreen(), emptyLists: true);
    expect(find.text('No screening days yet'), findsOneWidget);
  });

  testWidgets('BK2: Email slides up from the bottom; WhatsApp has its logo', (
    tester,
  ) async {
    await _pump(tester, const LeagueSettingsScreen());
    // The real WhatsApp logo, not a chat bubble
    await tester.scrollUntilVisible(find.text('WhatsApp'), 200);
    expect(find.byIcon(FontAwesomeIcons.whatsapp.data), findsOneWidget);
    expect(find.byIcon(Icons.chat_rounded), findsNothing);

    final row = find.ancestor(
      of: find.text('Email'),
      matching: find.byType(ValueRow),
    );
    final edit = find.descendant(of: row, matching: find.byType(PillButton));
    await tester.ensureVisible(edit);
    await tester.pumpAndSettle();
    await tester.tap(edit);
    await tester.pumpAndSettle();
    // A sheet from the bottom, not a pop-up in the middle
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(SlideUpSheetHeader), findsOneWidget);

    final box = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(TextField),
    );
    await tester.enterText(box, 'not an email');
    await tester.pump();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget); // still open: bad email

    await tester.enterText(box, 'office@gedfa.org');
    await tester.pump();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('office@gedfa.org'), findsOneWidget);
  });
}
