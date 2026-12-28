import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart'
    show FieldValue, Timestamp;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/connectivity/connectivity_provider.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/dashboard/data/fa_home_providers.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_draft.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_repository.dart';
import 'package:gedfa_connect/features/group_photos/domain/group_photo.dart';
import 'package:gedfa_connect/features/group_photos/presentation/group_photo_screen.dart';
import 'package:gedfa_connect/features/group_photos/presentation/widgets/group_photo_cards.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/player_checks/domain/player_check.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_group_photos.dart';

// 4d7 The group photo when a face doesn't match (mockup FM3)
// To look at the screens: GROUP_PHOTO_OUT=folder flutter test this file

final _kick = DateTime(2027, 1, 9, 15);
DateTime _after(int hours, [int minutes = 0]) =>
    _kick.add(Duration(hours: hours, minutes: minutes));

const _kit = KitChoice(
  slot: KitSlot.home,
  kit: Kit(primary: Colors.red, shorts: Colors.white, socks: Colors.red),
  raw: {},
);
final _match = Fixture(
  id: 'm1',
  season: '2026-27',
  competitionId: '2026-27_division-league',
  category: Competition.division,
  round: 7,
  home: const FixtureSide(
    id: 'ruf',
    name: 'Royal Unique FC',
    shortName: 'RUF',
    colour: Colors.red,
  ),
  away: const FixtureSide(
    id: 'ojo',
    name: 'Ojobi Rangers',
    shortName: 'OJO',
    colour: Colors.white,
  ),
  kits: const MatchKits(home: _kit, away: _kit, homeGk: _kit, awayGk: _kit),
  kickoffAt: _kick,
  venue: 'Ojobi Park',
  status: FixtureStatus.scheduled,
);

final _otoo = AskedPlayer(
  id: 'p6',
  name: 'B. Otoo',
  number: 6,
  code: 'GE26-0131',
  at: DateTime(2027, 1, 9, 14, 20),
);
const _mensah = AskedPlayer(id: 'p9', name: 'K. Mensah', number: 9);

GroupPhotoAsk _ask({
  List<AskedPlayer>? players,
  Set<String> sent = const {},
  String commissioner = 'c1',
}) => GroupPhotoAsk(
  fixtureId: 'm1',
  teamId: 'ojo',
  commissionerId: commissioner,
  commissionerName: 'Efua Quansah',
  players: players ?? [_otoo],
  sent: sent,
  sentAt: sent.isEmpty ? null : DateTime(2027, 1, 9, 17, 41),
);

GroupPhoto _photo(String id, {required bool commissioner}) => GroupPhoto(
  id: id,
  url: 'https://x/$id.jpg',
  playerIds: const ['p6'],
  byName: commissioner ? 'Efua Quansah' : 'Kofi Baah',
  byCommissioner: commissioner,
  takenAt: DateTime(2027, 1, 9, 17, commissioner ? 5 : 7),
  fromGallery: !commissioner,
  sentAt: DateTime(2027, 1, 9, commissioner ? 17 : 18, 20),
);

const _commissioner = AppUser(
  uid: 'c1',
  role: UserRole.referee,
  displayName: 'Efua Quansah',
);
const _club = AppUser(uid: 'a1', role: UserRole.teamAdmin, teamId: 'ojo');
const _other = AppUser(uid: 'a2', role: UserRole.teamAdmin, teamId: 'ruf');
const _fa = AppUser(uid: 'fa1', role: UserRole.faAdmin, displayName: 'Ama');

/// Three people in the picture.
final _jpg = () {
  final p = img.Image(width: 640, height: 480);
  img.fill(p, color: img.ColorRgb8(90, 140, 75));
  for (final (i, c) in [
    img.ColorRgb8(252, 209, 22),
    img.ColorRgb8(206, 17, 38),
    img.ColorRgb8(255, 255, 255),
  ].indexed) {
    img.fillRect(
      p,
      x1: 90 + i * 170,
      y1: 220,
      x2: 210 + i * 170,
      y2: 400,
      color: c,
    );
    img.fillCircle(
      p,
      x: 150 + i * 170,
      y: 170,
      radius: 42,
      color: img.ColorRgb8(121, 85, 61),
    );
  }
  return img.encodeJpg(p);
}();

final _frame = GlobalKey();
Future<void> _picture(WidgetTester tester, String name) async {
  final out = Platform.environment['GROUP_PHOTO_OUT'];
  if (out == null) return;
  await tester.runAsync(() async {
    final box =
        _frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await box.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$out/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  late SharedPreferences prefs;
  late StreamController<bool> online;

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    required AppUser user,
    required FakeGroupPhotos desk,
    DateTime? now,
    double width = 375,
    double height = 720,
    Brightness look = Brightness.light,
    Map<String, Object> saved = const {},
    bool keep = false,
  }) async {
    tester.view
      ..physicalSize = Size(width, height)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    if (!keep) {
      SharedPreferences.setMockInitialValues(saved);
      prefs = await SharedPreferences.getInstance();
    }
    online = StreamController<bool>.broadcast();
    addTearDown(online.close);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          isOnlineProvider.overrideWith((ref) => online.stream),
          minuteProvider.overrideWithValue(now ?? _after(3)),
          appUserProvider.overrideWith((ref) => Stream.value(user)),
          groupPhotoRepositoryProvider.overrideWithValue(desk),
          fixtureProvider.overrideWith((ref, id) => Stream.value(_match)),
          seasonFixturesProvider.overrideWith((ref) => Stream.value([_match])),
          personPhoneProvider.overrideWith(
            (ref, uid) => Stream.value('+233241234567'),
          ),
          clubContactProvider.overrideWith((ref, id) => null),
        ],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: look == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
          builder: (_, child) => RepaintBoundary(key: _frame, child: child),
          routerConfig: GoRouter(
            initialLocation: '/s',
            routes: [
              GoRoute(path: '/s', builder: (_, _) => child),
              GoRoute(
                path: '/:a/:b/:c/:d/:e/:f',
                builder: (_, s) => Text('page ${s.uri}'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Widget alert(PhotoArea area, DateTime now) => Scaffold(
    body: SingleChildScrollView(
      child: GroupPhotoAlert(fixture: _match, now: now, area: area),
    ),
  );
  Widget screen(PhotoArea area, {Uint8List? photo}) => GroupPhotoScreen(
    fixtureId: 'm1',
    teamId: 'ojo',
    area: area,
    now: _after(2, 5),
    pick: (_) async => photo ?? _jpg,
  );

  /// Taps, and lets the photo be made small on another "thread".
  Future<void> take(WidgetTester tester, String button) async {
    await tester.runAsync(() async {
      await tester.tap(find.text(button));
      for (var i = 0; i < 100; i++) {
        await tester.pump(const Duration(milliseconds: 60));
        if (find.text('Who is in the photo?').evaluate().isNotEmpty) break;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(find.text('Who is in the photo?'), findsOneWidget);
  }

  /// Sends it, in the same real time as [take].
  Future<void> sendIt(WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.tap(find.text('Send to the FA'));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 60));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
  }

  Iterable<String> kept() =>
      prefs.getKeys().where((k) => k.startsWith('group'));

  // ---------- The rules of it ----------

  test('one photo is enough for each player; a corrected check asks none', () {
    final two = _ask(players: [_otoo, _mensah], sent: {'p6'});
    expect(two.missing.single.id, 'p9');
    expect((two.isAsked, two.isDone), (true, false));
    expect(_ask(sent: {'p6'}).isDone, isTrue);
    final none = _ask(players: []);
    expect((none.isAsked, none.isDone), (false, false));
    expect(
      PhotoDuty.of(
        [
          none,
          _ask(sent: {'p6'}),
        ],
        [_match],
      ),
      isEmpty,
    );
    expect(two.namesOf(['p9', 'p6']), '6 B. Otoo, 9 K. Mensah');
  });

  test('a day after the final whistle; the bell: needed, 3 hours, late', () {
    final d = PhotoDuty.of([_ask()], [_match]).single;
    expect(d.dueAt, _after(26));
    expect((d.isSoon(_after(22)), d.isSoon(_after(23))), (false, true));
    expect(d.left(_after(28)), '2 h late');
    List<String> bell(DateTime now) => [
      for (final n in d.reminders(now)) n.kind.name,
    ];
    expect(bell(_kick), ['groupPhotoNeeded']);
    expect(bell(_after(23)), hasLength(2));
    expect(bell(_after(26)), hasLength(3));
    expect(
      d.reminders(_kick).single.body,
      "RUF v OJO: 6 B. Otoo (OJO). The face doesn't match the registered "
      'player. Send the photo by Sun 10 Jan, 5:00 pm.',
    );
    expect(d.lateNote(_after(25)), isNull);
    expect(
      d.lateNote(_after(26))!.body,
      'RUF v OJO: 6 B. Otoo (OJO). It was due Sun 10 Jan, 5:00 pm.',
    );
  });

  test("the check asks for it, and takes it back; never the commissioner's "
      'words', () {
    const line = CheckLine(
      playerId: 'p6',
      teamId: 'ojo',
      name: 'B. Otoo',
      position: 'CB',
      isBench: false,
      number: 6,
      code: 'GE26-0131',
    );
    Map<String, dynamic> write(CheckResult r) => GroupPhotoRepository.askWrite(
      fixture: _match,
      line: line,
      result: r,
      by: 'c1',
      byName: 'Efua Quansah',
    );
    final asked = (write(CheckResult.mismatch)['players'] as Map)['p6'] as Map;
    expect(asked.keys, ['name', 'number', 'code', 'at']);
    for (final r in [CheckResult.match, CheckResult.absent]) {
      expect((write(r)['players'] as Map)['p6'], isA<FieldValue>());
    }
    final back = GroupPhotoRepository.askFrom({
      'fixtureId': 'm1',
      'teamId': 'ojo',
      'commissionerId': 'c1',
      'players': {
        'p9': {'name': 'K. Mensah', 'number': 9},
        'p6': {'name': 'B. Otoo', 'number': 6, 'at': Timestamp.fromDate(_kick)},
      },
      'sent': ['p9'],
    });
    expect([for (final p in back.players) p.id], ['p6', 'p9']);
    expect(back.askedAt, _kick);
  });

  // ---------- Match details ----------

  testWidgets('the alert: new, 3 hours left, late, sent', (tester) async {
    final desk = FakeGroupPhotos([_ask()]);
    Future<void> at(DateTime now, {AppUser user = _commissioner}) => pump(
      tester,
      alert(PhotoArea.referee, now),
      user: user,
      desk: desk,
      now: now,
    );
    await at(_after(3));
    expect(
      find.textContaining('Due within 1 day: Sun 10 Jan', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('6 B. Otoo'), findsOneWidget);
    expect(find.text('OJO · GE26-0131'), findsOneWidget);
    expect(find.textContaining('licence'), findsNothing);
    await _picture(tester, 'alert-new');
    await at(_after(23));
    expect(
      find.textContaining(
        '3 h left: send it by 5:00 pm today',
        findRichText: true,
      ),
      findsOneWidget,
    );
    await _picture(tester, 'alert-3h');
    await at(_after(28));
    expect(
      find.textContaining('You can still send it.', findRichText: true),
      findsOneWidget,
    );
    await tester.tap(find.text('Take the photo'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('page /referee/matches/match/m1/group-photo/ojo'),
      findsOneWidget,
    );
    desk
      ..asks = [
        _ask(sent: {'p6'}),
      ]
      ..photos = [_photo('1', commissioner: true)];
    await at(_after(28));
    expect(
      find.textContaining(
        'Sat 9 Jan, 5:41 pm. The FA decides.',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(find.text('See the photo'), findsOneWidget);
    await _picture(tester, 'alert-sent');
    // The club hears it is there, but can't open the commissioner's
    await at(_after(28), user: _club);
    expect(
      find.textContaining('Group photo sent', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('See the photo'), findsNothing);
  });

  testWidgets('the other club sees nothing; a list that fails is said', (
    tester,
  ) async {
    final desk = FakeGroupPhotos([_ask()]);
    await pump(
      tester,
      alert(PhotoArea.team, _after(3)),
      user: _other,
      desk: desk,
    );
    expect(find.byType(FilledButton), findsNothing);
    expect(find.textContaining('Otoo'), findsNothing);
    desk.listFails = true;
    await pump(
      tester,
      alert(PhotoArea.team, _after(3)),
      user: _club,
      desk: desk,
    );
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('the FA: every photo with its sender, or late with Call', (
    tester,
  ) async {
    Widget card(DateTime now) => Scaffold(
      body: SingleChildScrollView(
        child: FaGroupPhotoCard(fixture: _match, now: now),
      ),
    );
    final desk = FakeGroupPhotos([_ask()]);
    await pump(tester, card(_after(3)), user: _fa, desk: desk);
    expect(
      find.textContaining('have until Sun 10 Jan, 5:00 pm.'),
      findsOneWidget,
    );
    await pump(tester, card(_after(28)), user: _fa, desk: desk);
    expect(
      find.textContaining('Late, 2 h. No photo sent', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Call the commissioner'), findsOneWidget);
    expect(find.text('Call Ojobi Rangers'), findsOneWidget);
    await _picture(tester, 'fa-late');
    desk.asks = [_ask(commissioner: 'fa1')]; // nobody calls themselves
    await pump(tester, card(_after(28)), user: _fa, desk: desk);
    expect(find.text('Call the commissioner'), findsNothing);
    desk
      ..asks = [
        _ask(sent: {'p6'}),
      ]
      ..photos = [
        _photo('1', commissioner: true),
        _photo('2', commissioner: false),
      ];
    await pump(tester, card(_after(28)), user: _fa, desk: desk);
    expect(
      find.text(
        'Efua Quansah, commissioner\nTaken 5:05 pm, sent Sat 9 Jan, 5:20 pm',
      ),
      findsOneWidget,
    );
    // From the gallery: the app never says "taken"
    expect(
      find.text(
        'Ojobi Rangers, team admin\nFrom the gallery 5:07 pm, sent Sat 9 '
        'Jan, 6:20 pm',
      ),
      findsOneWidget,
    );
    await _picture(tester, 'fa-photos');
  });

  // ---------- Taking it ----------

  testWidgets('take it, tick who it shows, and it goes', (tester) async {
    final desk = FakeGroupPhotos([
      _ask(players: [_otoo, _mensah]),
    ]);
    await pump(
      tester,
      screen(PhotoArea.referee),
      user: _commissioner,
      desk: desk,
      now: _after(3),
    );
    expect(
      find.textContaining('23 h left. Due Sun 10 Jan', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('No photos yet'), findsOneWidget);
    await _picture(tester, 'screen-none');
    await take(tester, 'Take a photo');
    await _picture(tester, 'screen-who');
    // Nobody ticked: nothing to send
    await tester.tap(find.byType(CheckboxListTile).first);
    await tester.tap(find.byType(CheckboxListTile).last);
    await tester.pumpAndSettle();
    final send = find.widgetWithText(FilledButton, 'Send to the FA');
    expect(tester.widget<FilledButton>(send).onPressed, isNull);
    await tester.tap(find.byType(CheckboxListTile).first);
    await tester.pumpAndSettle();
    await sendIt(tester);
    expect(desk.uploads.single, startsWith('m1_ojo/c1-'));
    expect(desk.photos.single.playerIds, ['p6']);
    expect(find.text('Sent to the FA'), findsOneWidget);
    expect(find.text('Add another photo'), findsOneWidget);
    expect(find.textContaining('the FA has a photo'), findsOneWidget);
    expect(kept(), isEmpty); // nothing left on the phone
    await _picture(tester, 'screen-sent');
  });

  testWidgets(
    'no signal: it waits, also after the app closes, then goes once',
    (tester) async {
      final desk = FakeGroupPhotos([_ask()])..error = 'unavailable';
      await pump(tester, screen(PhotoArea.team), user: _club, desk: desk);
      await take(tester, 'Choose from the gallery');
      await sendIt(tester);
      expect(find.text('Waiting to send'), findsOneWidget);
      expect(
        find.text('You, Ojobi Rangers\nFrom the gallery 5:05 pm'),
        findsOneWidget,
      );
      expect(kept(), hasLength(1));
      await _picture(tester, 'screen-waiting');
      // Opened again: the photo is still there, and Match details says so
      await pump(
        tester,
        alert(PhotoArea.team, _after(3)),
        user: _club,
        desk: desk,
        keep: true,
      );
      expect(
        find.textContaining('waits on this phone', findRichText: true),
        findsOneWidget,
      );
      await pump(
        tester,
        Consumer(
          builder: (_, ref, _) {
            ref.watch(groupPhotoResumeProvider);
            return const SizedBox();
          },
        ),
        user: _club,
        desk: desk..error = null,
        keep: true,
      );
      expect(desk.photos, hasLength(1));
      expect(kept(), isEmpty);
      online.add(true);
      await tester.pumpAndSettle();
      expect(desk.photos, hasLength(1));
    },
  );

  testWidgets('refused: said, try again or remove', (tester) async {
    final desk = FakeGroupPhotos([_ask()])..error = 'permission-denied';
    await pump(tester, screen(PhotoArea.team), user: _club, desk: desk);
    await take(tester, 'Take a photo');
    await sendIt(tester);
    expect(find.text("GEDFA didn't take it"), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.text('No photos yet'), findsOneWidget);
    expect(kept(), isEmpty);
  });

  testWidgets('the check was corrected while it waited: nothing is sent', (
    tester,
  ) async {
    final draft = GroupPhotoDraft(
      id: '1',
      photo: _jpg,
      playerIds: const ['p6'],
      takenAt: _after(2),
    );
    final desk = FakeGroupPhotos([_ask(players: [])]);
    await pump(
      tester,
      Consumer(
        builder: (_, ref, _) {
          ref.watch(groupPhotoResumeProvider);
          return const SizedBox();
        },
      ),
      user: _club,
      desk: desk,
      saved: {'groupPhoto_a1_m1_ojo_1': draft.toText()},
    );
    expect(desk.uploads, isEmpty);
    expect(kept(), isEmpty);
    await pump(tester, screen(PhotoArea.team), user: _club, desk: desk);
    expect(find.text('No photo needed'), findsOneWidget);
  });

  testWidgets('no signal and no list yet: the photo is never thrown away', (
    tester,
  ) async {
    final draft = GroupPhotoDraft(
      id: '1',
      photo: _jpg,
      playerIds: const ['p6'],
      takenAt: _after(2),
    );
    await pump(
      tester,
      Consumer(
        builder: (_, ref, _) {
          ref.watch(groupPhotoResumeProvider);
          return const SizedBox();
        },
      ),
      user: _club,
      desk: FakeGroupPhotos([_ask()])..listFails = true,
      saved: {'groupPhoto_a1_m1_ojo_1': draft.toText()},
    );
    expect(kept(), hasLength(1));
  });

  for (final (w, h, look) in [
    (320.0, 568.0, Brightness.dark),
    (1280.0, 760.0, Brightness.light),
  ]) {
    testWidgets('it fits, $w x $h', (tester) async {
      final desk = FakeGroupPhotos(
        [
          _ask(players: [_otoo, _mensah], sent: {'p6'}),
        ],
        [_photo('1', commissioner: true)],
      );
      for (final (name, page) in [
        ('screen', screen(PhotoArea.referee)),
        ('alert', alert(PhotoArea.referee, _after(28))),
      ]) {
        await pump(
          tester,
          page,
          user: _commissioner,
          desk: desk,
          now: _after(28),
          width: w,
          height: h,
          look: look,
        );
        await _picture(tester, '$name-${w.toInt()}');
      }
    });
  }
}
