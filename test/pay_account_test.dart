import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/league/domain/ghana_banks.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/league/domain/pay_account.dart';
import 'package:gedfa_connect/features/league/presentation/widgets/bank_widgets.dart';
import 'package:gedfa_connect/features/league/presentation/widgets/pay_account_sheet.dart';
import 'package:gedfa_connect/features/notifications/domain/app_notification.dart';

/// BK: GEDFA's bank account (Isaac, 22 Dec 2026).

const _gcb = PayAccount(
  bankId: 'gcb',
  accountName: 'Gomoa East District Football Association',
  accountNumber: '1441000123456',
  branch: 'Kasoa',
);

const _eco = PayAccount(
  bankId: 'ecobank',
  accountName: 'GEDFA',
  accountNumber: '0011223344556',
  branch: 'Apam',
);

void main() {
  group('the bank list', () {
    test('12 banks, no Bank of Ghana, ids unique', () {
      expect(ghanaBanks, hasLength(12));
      expect(ghanaBanks.map((b) => b.id).toSet(), hasLength(12));
      expect(bankById('bog'), isNull);
      expect(bankById('gcb')?.name, 'GCB Bank');
    });

    test('every bank has its logo file', () {
      for (final bank in ghanaBanks) {
        expect(File(bank.logoAsset).existsSync(), isTrue, reason: bank.id);
      }
    });

    test('the same ids as firestore.rules (knownBankIds)', () {
      final rules = File('firestore.rules').readAsStringSync();
      final block = RegExp(
        r'function knownBankIds\(\) \{\s*return \[([^\]]*)\]',
      ).firstMatch(rules)!.group(1)!;
      final ids = RegExp(r"'([a-z]+)'").allMatches(block).map((m) => m[1]);
      expect(ids.toSet(), ghanaBanks.map((b) => b.id).toSet());
    });

    test('search: by name or initials, any case', () {
      expect(searchBanks('').length, 12);
      expect(searchBanks('gtb').single.id, 'gtbank');
      expect(searchBanks('ADB').single.id, 'adb');
      expect(searchBanks('stanbic').single.id, 'stanbic');
      expect(searchBanks('zenith'), isEmpty);
    });
  });

  group('the account', () {
    test('number in groups of 4, digits only', () {
      expect(inGroupsOf4('1441000123456'), '1441 0001 2345 6');
      expect(inGroupsOf4('1441 0001-2345 6'), '1441 0001 2345 6');
      expect(digitsOnly('1441 0001 2345 6'), '1441000123456');
      expect(_gcb.shortText, 'GCB Bank · 1441 0001 2345 6');
    });

    test('the checks match the rules (8–20 digits, name 3–100, branch 2–60)', () {
      expect(PayAccount.checkNumber('1234 567'), isNotNull);
      expect(PayAccount.checkNumber('1234 5678'), isNull);
      expect(PayAccount.checkNumber('1' * 21), isNotNull);
      expect(PayAccount.checkName('GE'), isNotNull);
      expect(PayAccount.checkName('GEDFA'), isNull);
      expect(PayAccount.checkBranch('K'), isNotNull);
      expect(PayAccount.checkBranch('Kasoa'), isNull);
    });

    test('typed twice: empty, keep typing, match, different', () {
      expect(numbersMatch('1441 0001', ''), NumberMatch.empty);
      expect(numbersMatch('1441 0001', '1441'), NumberMatch.typing);
      expect(numbersMatch('1441 0001', '14410001'), NumberMatch.match);
      expect(numbersMatch('1441 0001', '1442'), NumberMatch.different);
    });

    test('read from settings/league; missing = not set', () {
      expect(LeagueSettings.fromMap(null).payAccount, isNull);
      expect(
        LeagueSettings.fromMap({'payAccount': _gcb.toMap()}).payAccount,
        _gcb,
      );
      expect(
        LeagueSettings.fromMap({
          'payAccount': {'bankId': 'gcb'},
        }).payAccount,
        isNull,
      );
    });

    test('never written by the page Save bar (saved on its own)', () {
      final before = LeagueSettings.fromMap({'payAccount': _eco.toMap()});
      final after = LeagueSettings.fromMap({'payAccount': _gcb.toMap()});
      expect(after.changesFrom(before), isEmpty);
      expect(settingText('payAccount', _gcb.toMap()), _gcb.shortText);
      expect(settingText('payAccount', ''), 'not set');
    });
  });

  group('the FA note (BK5)', () {
    test('a change is one line that reads back the same', () {
      const change = PayAccountChange(
        byName: 'Isaac Otabil',
        before: _eco,
        after: _gcb,
      );
      final back = PayAccountChange.decode(change.encode())!;
      expect(back.byName, 'Isaac Otabil');
      expect(back.before, _eco);
      expect(back.after, _gcb);

      const first = PayAccountChange(
        byName: 'Isaac',
        before: null,
        after: _gcb,
      );
      expect(PayAccountChange.decode(first.encode())!.before, isNull);
      expect(PayAccountChange.decode('Kojo Arthur'), isNull);
    });

    test('title, text and the latest change', () {
      final note = AppNotification(
        id: 'n',
        audience: 'fa',
        kind: NotificationKind.payAccountChanged,
        teamId: 'league',
        teamName: 'GEDFA',
        names: [
          const PayAccountChange(
            byName: 'Isaac Otabil',
            before: null,
            after: _eco,
          ).encode(),
          const PayAccountChange(
            byName: 'Isaac Otabil',
            before: _eco,
            after: _gcb,
          ).encode(),
        ],
        count: 2,
      );
      expect(note.title, 'Payment account changed');
      expect(note.sender, 'GEDFA');
      expect(note.listsNames, isFalse);
      expect(note.payAccountChange!.after, _gcb);
      expect(
        note.detailText,
        'Isaac Otabil (chairman) changed where clubs pay the season fee.',
      );
      expect(note.body, contains('Now: GCB Bank · 1441 0001 2345 6.'));
      expect(note.body, contains('Call the chairman before any club pays.'));
    });
  });

  group('screens', () {
    Future<void> pumpIn(WidgetTester tester, Widget child) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(body: child),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('a missing logo turns into the initials badge', (tester) async {
      await pumpIn(
        tester,
        const Center(
          child: BankLogo(
            bank: GhanaBank(
              id: 'nologo',
              name: 'No Logo Bank',
              initials: 'NLB',
              colour: AppColors.navy,
            ),
          ),
        ),
      );
      expect(find.text('NLB'), findsOneWidget);
    });

    testWidgets('the form: groups of 4, the two numbers, then the check', (
      tester,
    ) async {
      await pumpIn(tester, const PayAccountSheet(current: _eco));
      final fields = find.byType(TextField);
      // Letters can't be typed; digits show in groups of 4
      await tester.enterText(fields.at(1), '1441ab000123456');
      await tester.pump();
      expect(find.text('1441 0001 2345 6'), findsWidgets);
      await tester.enterText(fields.at(2), '1441');
      await tester.pump();
      expect(find.text('Keep typing…'), findsOneWidget);
      await tester.enterText(fields.at(2), '1442');
      await tester.pump();
      expect(find.text('The two numbers are different'), findsOneWidget);
      await tester.enterText(fields.at(2), '1441000123456');
      await tester.pump();
      expect(find.text('The two numbers match'), findsOneWidget);

      await tester.tap(find.text('Review and save'));
      await tester.pumpAndSettle();
      expect(find.text('Check before saving'), findsOneWidget);
      expect(find.text('You are changing'), findsOneWidget);
      expect(
        find.text('Was: Ecobank Ghana · 0011 2233 4455 6'),
        findsOneWidget,
      );
      expect(find.text('Copy'), findsNothing); // the chairman's preview

      await tester.tap(find.text('Go back and fix'));
      await tester.pumpAndSettle();
      expect(find.text('Review and save'), findsOneWidget);
    });

    testWidgets('Review waits until the numbers match', (tester) async {
      await pumpIn(tester, const PayAccountSheet(current: null));
      final review = find.widgetWithText(FilledButton, 'Review and save');
      expect(tester.widget<FilledButton>(review).onPressed, isNull);
      expect(find.text('Choose the bank'), findsOneWidget);
    });
  });
}
