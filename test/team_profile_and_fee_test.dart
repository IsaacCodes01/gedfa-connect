import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/constants/approval_status.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/league/domain/pay_account.dart';
import 'package:gedfa_connect/features/league/presentation/widgets/where_to_pay.dart';
import 'package:gedfa_connect/features/payments/data/payment_repository.dart';
import 'package:gedfa_connect/features/payments/domain/payment.dart';
import 'package:gedfa_connect/features/payments/presentation/season_fee_screen.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/teams/data/home_ground_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_change_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_profile_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/official.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:gedfa_connect/features/teams/domain/team_request.dart';
import 'package:gedfa_connect/features/teams/presentation/team_profile_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// MS-b (mockup S6): Team profile and Season fee in the More style, on a
/// small phone and a laptop, light and dark.

const _kit = Kit(
  primary: AppColors.ghanaRed,
  shorts: Colors.white,
  socks: AppColors.ghanaRed,
);

TeamRequest _details({Set<Competition>? categories}) => TeamRequest(
  uid: 'req',
  teamName: 'Royal Unique FC',
  shortName: 'RUF',
  town: 'Apam',
  homeGround: 'Apam Park',
  homeGroundDirections: 'Behind the market',
  homeKit: _kit,
  awayKit: _kit,
  goalkeeperKit: _kit,
  officials: const [
    Official(role: OfficialRole.chairman, name: 'Kofi Mensah', phone: '0'),
    Official(role: OfficialRole.teamManager, name: 'Yaw Darko', phone: '0'),
  ],
  status: ApprovalStatus.approved,
  categories: categories ?? const {Competition.division},
);

const _team = Team(
  id: 'ruf',
  name: 'Royal Unique FC',
  shortName: 'RUF',
  town: 'Apam',
  categories: {Competition.division},
  adminUids: ['u'],
  requestUid: 'req',
);

Payment _pay(String id, PaymentStatus status, int amount) => Payment(
  id: id,
  requestUid: 'req',
  teamName: 'Royal Unique FC',
  season: Season.current,
  method: PaymentMethod.momo,
  status: status,
  amount: amount,
  receiptNo: status == PaymentStatus.confirmed ? 'GEDFA-2026-0014' : null,
  reason: status == PaymentStatus.notFound ? 'Not in the statement' : null,
  createdAt: DateTime(2026, 10, 12),
);

const _account = PayAccount(
  bankId: 'gcb',
  accountName: 'Gomoa East District Football Association',
  accountNumber: '1441000123456',
  branch: 'Kasoa',
);

Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  Size size = const Size(360, 740),
  Brightness brightness = Brightness.light,
  int confirmed = 600,
  List<Payment>? payments,
  Set<Competition>? categories,
  PayAccount? account = _account,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();

  final router = GoRouter(
    initialLocation: Routes.teamMore,
    routes: [GoRoute(path: Routes.teamMore, builder: (_, _) => page)],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appUserProvider.overrideWith(
          (ref) => Stream.value(
            const AppUser(uid: 'u', role: UserRole.teamAdmin, teamId: 'ruf'),
          ),
        ),
        authStateProvider.overrideWith((ref) => Stream.value(null)),
        myTeamProvider.overrideWith((ref) => Stream.value(_team)),
        myTeamDetailsProvider.overrideWith(
          (ref) => Stream.value(_details(categories: categories)),
        ),
        myTeamChangesProvider.overrideWith((ref) => Stream.value(const [])),
        myHomeGroundProvider.overrideWith((ref) => Stream.value(null)),
        payAccountProvider.overrideWithValue(AsyncData(account)),
        feeSummaryProvider.overrideWith(
          (ref, uid) =>
              Stream.value(FeeSummary(confirmed: confirmed, fee: 1000)),
        ),
        clubPaymentsProvider.overrideWith(
          (ref, uid) => Stream.value(
            payments ??
                [
                  _pay('a', PaymentStatus.waiting, 200),
                  _pay('b', PaymentStatus.confirmed, 600),
                  _pay('c', PaymentStatus.notFound, 150),
                ],
          ),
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
  await tester.pump();
}

void main() {
  group('MS-b pages fit', () {
    final pages = <String, Widget>{
      'Team profile': const TeamProfileScreen(),
      'Season fee': const SeasonFeeScreen(),
    };
    for (final MapEntry(key: name, value: page) in pages.entries) {
      for (final b in Brightness.values) {
        testWidgets('$name, small phone, ${b.name}', (tester) async {
          await _pump(tester, page, brightness: b);
          expect(tester.takeException(), isNull);
        });
      }
      testWidgets('$name, laptop', (tester) async {
        await _pump(tester, page, size: const Size(1280, 900));
        expect(tester.takeException(), isNull);
      });
    }
    testWidgets('Team profile, a club in both competitions', (tester) async {
      await _pump(
        tester,
        const TeamProfileScreen(),
        categories: const {Competition.division, Competition.juvenile},
      );
      expect(tester.takeException(), isNull);
      expect(find.text('DIVISION · JUVENILE'), findsOneWidget);
      expect(find.text('Juvenile side name'), findsOneWidget);
    });
  });

  group('Team profile', () {
    testWidgets('banner chips, two cards, one pill colour', (tester) async {
      await _pump(tester, const TeamProfileScreen());
      expect(find.text('DIVISION'), findsOneWidget);
      expect(find.text('Apam'), findsWidgets);
      expect(find.text('FA approves'), findsOneWidget);
      expect(find.text('Ask'), findsNWidgets(3)); // name, short name, logo
      expect(find.text('Add Juvenile'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Officials'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Saves straight away'), findsOneWidget);
      expect(find.text('Edit'), findsNWidgets(5));
      expect(find.textContaining('2 officials · Kofi Mensah, '), findsOneWidget);
      // Ask and Edit are the same pill (Isaac: one colour)
      expect(find.byType(PillButton), findsNWidgets(9));
    });
  });

  group('Season fee', () {
    testWidgets('part paid: ring, left pill, the bank card with Copy (BK4)', (
      tester,
    ) async {
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await _pump(tester, const SeasonFeeScreen());
      expect(find.text('60%'), findsOneWidget);
      expect(find.text('GH₵ 400 left'), findsOneWidget);
      expect(find.text('GCB Bank'), findsOneWidget);
      expect(find.text('Kasoa branch'), findsOneWidget);
      expect(find.text('1441 0001 2345 6'), findsOneWidget);
      expect(
        find.textContaining('Royal Unique FC so GEDFA', findRichText: true),
        findsOneWidget,
      );
      // The number is copied without spaces (bank apps want digits only)
      await tester.tap(find.text('Copy').last);
      await tester.pump();
      expect(copied, ['1441000123456']);
      expect(find.text('Copied'), findsOneWidget);
      expect(find.text("I've paid · add the slip"), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Waiting'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Waiting'), findsOneWidget);
      expect(find.text('Not found'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5)); // the toast leaves
    });

    testWidgets('fully paid: green, no bank card, no pay button', (
      tester,
    ) async {
      await _pump(
        tester,
        const SeasonFeeScreen(),
        confirmed: 1000,
        payments: [_pay('b', PaymentStatus.confirmed, 1000)],
      );
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('Fully paid'), findsOneWidget);
      expect(find.text('Copy'), findsNothing);
      expect(find.text('GCB Bank'), findsNothing);
      expect(find.text("I've paid · add the slip"), findsNothing);
      expect(
        find.textContaining('Thank you!', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('no bank account set yet: BK4b, no pay button', (
      tester,
    ) async {
      await _pump(tester, const SeasonFeeScreen(), account: null);
      expect(
        find.text("GEDFA hasn't set its bank account yet"),
        findsOneWidget,
      );
      expect(find.text('Copy'), findsNothing);
      expect(find.text("I've paid · add the slip"), findsNothing);
    });

    testWidgets('nothing yet: the empty card', (tester) async {
      await _pump(
        tester,
        const SeasonFeeScreen(),
        confirmed: 0,
        payments: const [],
      );
      expect(find.text('0%'), findsOneWidget);
      expect(find.text('No payments yet'), findsOneWidget);
    });
  });
}
