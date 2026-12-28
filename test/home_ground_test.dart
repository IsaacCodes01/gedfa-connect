import 'dart:io';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart' show WriteBatch;
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/connectivity/connectivity_provider.dart';
import 'package:gedfa_connect/core/constants/approval_status.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/core/utils/phone.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/payments/data/payment_repository.dart';
import 'package:gedfa_connect/features/payments/domain/payment.dart';
import 'package:gedfa_connect/features/teams/data/home_ground_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_change_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_profile_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_request_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/home_ground.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/official.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:gedfa_connect/features/teams/domain/team_request.dart';
import 'package:gedfa_connect/features/teams/presentation/home_ground_screen.dart';
import 'package:gedfa_connect/features/teams/presentation/register_team_screen.dart';
import 'package:gedfa_connect/features/teams/presentation/team_profile_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 4d2 Home ground (mockup 4d-commissioner-form.html, FM4)
// To look at the screens: HOME_GROUND_OUT=folder flutter test this file

const _full = HomeGround(
  pitch: PitchType.grass,
  dressingRooms: DressingRooms.each,
  officialsRoom: true,
  toilets: true,
  medicalRoom: MedicalRoom.couch,
  vehicle: UsualVehicle.standby,
  medicName: 'Akosua Badu',
  medicRole: 'Nurse',
  medicPhone: '+233245550143',
  securityName: 'Yaw Tetteh',
  securityPhone: '+233205550188',
);

const _kit = Kit(
  primary: AppColors.ghanaRed,
  shorts: Colors.white,
  socks: AppColors.ghanaRed,
);

TeamRequest _club({
  ApprovalStatus status = ApprovalStatus.pending,
  HomeGround? ground,
}) => TeamRequest(
  uid: 'u',
  teamName: 'Royal Unique FC',
  shortName: 'RUF',
  town: 'Ojobi',
  homeGround: 'Ojobi Park',
  homeGroundDirections: 'Behind the Methodist school',
  homeGroundDetails: ground,
  logoUrl: 'https://example.com/logo.png',
  homeKit: _kit,
  awayKit: _kit,
  goalkeeperKit: _kit,
  officials: const [
    Official(
      role: OfficialRole.teamManager,
      name: 'Yaw Darko',
      phone: '+233244000001',
    ),
    Official(
      role: OfficialRole.headCoach,
      name: 'Kojo Arthur',
      phone: '+233244000002',
    ),
  ],
  status: status,
  categories: const {Competition.division},
);

class _User extends Fake implements User {
  @override
  String get uid => 'u';
  @override
  String? get displayName => 'Yaw Darko';
}

class _Requests extends Fake implements TeamRequestRepository {
  TeamRequest? sent;

  @override
  Future<bool> isNameAvailable(String name, {required String uid}) async =>
      true;

  @override
  Future<void> update(
    TeamRequest request, {
    required String previousNameKey,
    String? previousJuvenileNameKey,
    void Function(WriteBatch batch)? alsoInBatch,
  }) async => sent = request;
}

class _Grounds extends Fake implements HomeGroundRepository {
  HomeGround? saved;
  Map<String, dynamic>? teamChanges;
  String? groundName;
  bool byFa = false;

  @override
  Future<void> saveByTeam({
    required String teamId,
    required String teamName,
    required HomeGround ground,
    required String groundName,
    required Map<String, dynamic> teamChanges,
    required String by,
  }) async {
    saved = ground;
    this.groundName = groundName;
    this.teamChanges = teamChanges;
  }

  @override
  Future<void> saveByFa({
    required String teamId,
    required HomeGround ground,
    required String groundName,
    required String by,
  }) async {
    saved = ground;
    this.groundName = groundName;
    byFa = true;
  }
}

class _Payments extends Fake implements PaymentRepository {}

final _out = Platform.environment['HOME_GROUND_OUT'];

Future<void> _shot(WidgetTester tester, String name) async {
  if (_out == null) return;
  final box = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('picture')),
  );
  await tester.runAsync(() async {
    final image = await box.toImage(pixelRatio: 1.5);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  Size size = const Size(375, 667),
  Brightness look = Brightness.light,
  TeamRequest? club,
  HomeGround? ground,
  _Requests? requests,
  _Grounds? grounds,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final details = club ?? _club(status: ApprovalStatus.approved);
  final router = GoRouter(
    initialLocation: '/start/page',
    routes: [
      GoRoute(
        path: '/start',
        builder: (_, _) => const Text('back here'),
        routes: [GoRoute(path: 'page', builder: (_, _) => page)],
      ),
      for (final path in const ['/:a', '/:a/:b', '/:a/:b/:c', '/:a/:b/:c/:d'])
        GoRoute(path: path, builder: (_, s) => Text('page ${s.uri}')),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        isOnlineProvider.overrideWith((ref) => Stream.value(true)),
        appUserProvider.overrideWith(
          (ref) => Stream.value(
            const AppUser(uid: 'u', role: UserRole.teamAdmin, teamId: 'ruf'),
          ),
        ),
        authStateProvider.overrideWith((ref) => Stream.value(_User())),
        leagueSettingsProvider.overrideWith(
          (ref) => Stream.value(const LeagueSettings()),
        ),
        myTeamProvider.overrideWith(
          (ref) => Stream.value(
            const Team(
              id: 'ruf',
              name: 'Royal Unique FC',
              shortName: 'RUF',
              town: 'Ojobi',
              categories: {Competition.division},
              adminUids: ['u'],
              requestUid: 'u',
            ),
          ),
        ),
        myTeamDetailsProvider.overrideWith((ref) => Stream.value(details)),
        teamDetailsProvider.overrideWith((ref, id) => Stream.value(details)),
        myTeamChangesProvider.overrideWith((ref) => Stream.value(const [])),
        myTeamRequestProvider.overrideWith((ref) => Stream.value(details)),
        myHomeGroundProvider.overrideWith((ref) => Stream.value(ground)),
        homeGroundProvider.overrideWith((ref, id) => Stream.value(ground)),
        clubPaymentsProvider.overrideWith(
          (ref, uid) => Stream.value([
            Payment(
              id: 'p',
              requestUid: 'u',
              teamName: 'Royal Unique FC',
              season: '2026-27',
              method: PaymentMethod.momo,
              status: PaymentStatus.waiting,
              amount: 200,
            ),
          ]),
        ),
        paymentRepositoryProvider.overrideWithValue(_Payments()),
        teamRequestRepositoryProvider.overrideWithValue(
          requests ?? _Requests(),
        ),
        homeGroundRepositoryProvider.overrideWithValue(grounds ?? _Grounds()),
      ],
      // The registration reads the request once: load it first
      child: Consumer(
        builder: (context, ref, _) =>
            ref.watch(myTeamRequestProvider).value == null ||
                ref.watch(authStateProvider).value == null
            ? const SizedBox()
            : MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: look == Brightness.dark
                    ? AppTheme.dark()
                    : AppTheme.light(),
                routerConfig: router,
                builder: (_, child) => RepaintBoundary(
                  key: const ValueKey('picture'),
                  child: child,
                ),
              ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Future<void> _tap(WidgetTester tester, Finder what) async {
  await tester.ensureVisible(what);
  await tester.pumpAndSettle();
  await tester.tap(what);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

/// The text box under [label]; [at] when two have the same name.
Finder _box(String label, {int at = 0}) => find
    .descendant(
      of: find.ancestor(
        of: find.text(label).at(at),
        matching: find.byType(Column),
      ).first,
      matching: find.byType(TextFormField),
    )
    .first;

void main() {
  setUpAll(() async {
    if (_out == null) return;
    final loader = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await loader.load();
  });

  group('the facts (pure)', () {
    test('saved and read back; only what was said is saved', () {
      final back = HomeGround.fromMap(_full.toMap());
      expect(back!.toMap(), _full.toMap());
      expect(_full.toMap(), hasLength(11));
      expect(const HomeGround(toilets: false).toMap(), {'toilets': false});
      expect(const HomeGround(medicName: '  ').isEmpty, isTrue);
      expect(HomeGround.fromMap(null), isNull);
      expect(HomeGround.fromMap(const {'pitch': 'sand'})!.isEmpty, isTrue);
    });

    test('numbers are saved one way and read as people write them', () {
      const typed = HomeGround(medicPhone: '024 555 0143');
      expect(typed.toMap()['medicPhone'], '+233245550143');
      expect(displayGhanaPhone('+233245550143'), '024 555 0143');
      expect(displayGhanaPhone(''), '');
    });

    test('the rows, as in the mockup', () {
      expect(_full.lines, [
        ('Pitch', 'Natural grass'),
        ('Dressing rooms', 'One each, and one for the officials'),
        ('Toilets', 'Yes'),
        ('Medical room', 'With a couch'),
        ('Usual vehicle', 'Standby vehicle'),
        ('Medical person', 'Akosua Badu, nurse\n024 555 0143'),
        ('Security', 'Yaw Tetteh\n020 555 0188'),
      ]);
      expect(const HomeGround().lines.every((l) => l.$2 == null), isTrue);
    });

    test('the reminder: until something is said, back 7 days after Not now', () {
      final now = DateTime(2026, 12, 28, 9);
      bool shows(HomeGround? g, [DateTime? hidden]) =>
          showsHomeGroundReminder(ground: g, hiddenAt: hidden, now: now);
      expect(shows(null), isTrue);
      expect(shows(const HomeGround()), isTrue);
      expect(shows(const HomeGround(toilets: false)), isFalse);
      expect(shows(null, now.subtract(const Duration(days: 6))), isFalse);
      expect(shows(null, now.subtract(const Duration(days: 7))), isTrue);
    });

    test('on the registration: nothing said is sent as nothing', () {
      expect(_club().toEditableMap()['homeGroundDetails'], isNull);
      expect(
        _club(ground: const HomeGround()).toEditableMap()['homeGroundDetails'],
        isNull,
      );
      expect(
        _club(ground: _full).toEditableMap()['homeGroundDetails'],
        _full.toMap(),
      );
    });
  });

  group('registration, step 2 of 7', () {
    Future<void> toGround(WidgetTester tester) async {
      await _tap(tester, find.text('Next: home ground'));
      expect(find.text('Step 2 of 7 · Home ground'), findsOneWidget);
    }

    Future<void> toReview(WidgetTester tester) async {
      for (final next in [
        'Next: officials',
        'Next: kits',
        'Next: colours',
        'Next: payment',
        'Review and submit',
      ]) {
        await _tap(tester, find.text(next));
      }
    }

    Future<void> send(WidgetTester tester) async {
      await _tap(tester, find.byType(CheckboxListTile));
      await _tap(tester, find.text('Send changes'));
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    }

    for (final (size, look) in const [
      (Size(320, 568), Brightness.dark),
      (Size(375, 667), Brightness.light),
      (Size(1280, 900), Brightness.light),
    ]) {
      testWidgets('answered and sent, ${size.width}', (tester) async {
        final requests = _Requests();
        await _pump(
          tester,
          const RegisterTeamScreen(),
          size: size,
          look: look,
          club: _club(),
          requests: requests,
        );
        await toGround(tester);
        // Typed once, in step 1
        expect(find.text('Ojobi Park'), findsOneWidget);
        expect(find.text('Behind the Methodist school'), findsOneWidget);
        await _tap(tester, find.text('Natural grass'));
        await _shot(tester, 'step_${size.width.toInt()}');
        await _tap(tester, find.text('Shared'));
        await _tap(tester, find.text('Standby vehicle'));
        await tester.enterText(_box('Phone'), '123');
        await _tap(tester, find.text('Next: club status'));
        expect(find.text('Step 2 of 7 · Home ground'), findsOneWidget);
        await tester.enterText(_box('Phone'), '024 555 0143');
        await _tap(tester, find.text('Next: club status'));
        expect(find.text('Step 3 of 7 · Club status'), findsOneWidget);
        await toReview(tester);
        expect(find.text('Shared'), findsOneWidget);
        await send(tester);
        expect(requests.sent!.homeGroundDetails!.toMap(), {
          'pitch': 'grass',
          'dressingRooms': 'shared',
          'vehicle': 'standby',
          'medicPhone': '+233245550143',
        });
      });
    }

    testWidgets('skipped: it never holds up the registration', (tester) async {
      final requests = _Requests();
      await _pump(
        tester,
        const RegisterTeamScreen(),
        club: _club(),
        requests: requests,
      );
      expect(find.text('Skip for now'), findsNothing);
      await toGround(tester);
      expect(find.text('Add later in Team profile'), findsOneWidget);
      // Half an answer, then skip: nothing from here is sent
      await tester.enterText(_box('Phone'), '123');
      await _tap(tester, find.text('Skip for now'));
      expect(find.text('Step 3 of 7 · Club status'), findsOneWidget);
      expect(find.text('Skip for now'), findsNothing);
      await toReview(tester);
      expect(find.text('Later, in Team profile'), findsOneWidget);
      await send(tester);
      expect(requests.sent!.toEditableMap()['homeGroundDetails'], isNull);
      expect(requests.sent!.homeGround, 'Ojobi Park');
    });

    testWidgets('Edit on the review opens the right step', (tester) async {
      await _pump(tester, const RegisterTeamScreen(), club: _club());
      await toGround(tester);
      await _tap(tester, find.text('Skip for now'));
      await toReview(tester);
      for (final (i, title) in const [
        'Club details',
        'Home ground',
        'Club status',
        'Officials',
        'Kits',
        'Colours',
        'Payment',
      ].indexed) {
        await _tap(tester, find.text('Edit').at(i));
        expect(find.text('Step ${i + 1} of 7 · $title'), findsOneWidget);
        expect(find.text('Skip for now'), findsNothing);
        await _tap(tester, find.text('Save & review'));
      }
    });
  });

  group('Team profile', () {
    testWidgets('not filled in: Fill it in', (tester) async {
      await _pump(tester, const TeamProfileScreen());
      await tester.ensureVisible(find.text('Fill it in'));
      await tester.pumpAndSettle();
      expect(find.text('Change'), findsNothing);
      await _shot(tester, 'profile_empty');
      await _tap(tester, find.text('Fill it in'));
      expect(find.text('page ${Routes.teamHomeGround}'), findsOneWidget);
    });

    for (final look in Brightness.values) {
      testWidgets('filled in, ${look.name}', (tester) async {
        await _pump(
          tester,
          const TeamProfileScreen(),
          ground: _full,
          look: look,
          size: const Size(320, 568),
        );
        await tester.ensureVisible(find.text('Change'));
        await tester.pumpAndSettle();
        expect(find.text('Ojobi Park, Ojobi'), findsOneWidget);
        expect(find.text('One each, and one for the officials'), findsOneWidget);
        await _shot(tester, 'profile_${look.name}');
        await _tap(tester, find.text('Change'));
        expect(find.text('page ${Routes.teamHomeGround}'), findsOneWidget);
      });
    }
  });

  group('changing it', () {
    testWidgets('the club: the facts, and the name only when it changed', (
      tester,
    ) async {
      final grounds = _Grounds();
      await _pump(
        tester,
        const HomeGroundScreen(),
        ground: _full,
        grounds: grounds,
      );
      expect(find.text('024 555 0143'), findsOneWidget);
      await tester.enterText(_box('Name'), 'New Ojobi Park');
      await _tap(tester, find.text('Bare'));
      // A tap on the chosen answer takes it back
      await _tap(tester, find.text('With a couch'));
      await _tap(tester, find.text('Save'));
      expect(grounds.byFa, isFalse);
      expect(grounds.teamChanges, {'homeGround': 'New Ojobi Park'});
      expect(grounds.groundName, 'New Ojobi Park');
      expect(grounds.saved!.pitch, PitchType.bare);
      expect(grounds.saved!.medicalRoom, isNull);
      expect(grounds.saved!.medicName, 'Akosua Badu');
      expect(find.text('back here'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('a wrong number stays on the page', (tester) async {
      final grounds = _Grounds();
      await _pump(tester, const HomeGroundScreen(), grounds: grounds);
      await tester.enterText(_box('Phone'), '12');
      await _tap(tester, find.text('Save'));
      expect(grounds.saved, isNull);
      expect(find.text('Home ground'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('the FA: the facts only; the name is a correction', (
      tester,
    ) async {
      final grounds = _Grounds();
      await _pump(
        tester,
        const HomeGroundScreen(teamId: 'ruf'),
        ground: _full,
        grounds: grounds,
      );
      expect(find.text('The ground'), findsNothing);
      await _tap(tester, find.text('Artificial'));
      await _tap(tester, find.text('Save'));
      expect(grounds.byFa, isTrue);
      expect(grounds.saved!.pitch, PitchType.artificial);
      await tester.pump(const Duration(seconds: 5));
    });
  });
}
