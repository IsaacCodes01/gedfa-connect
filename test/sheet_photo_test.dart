import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/core/utils/sheet_photo.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:image/image.dart' as img;

// 4b3: the signed team sheet

void main() {
  test('a big photo is made small enough to keep on the phone', () {
    final big = img.Image(width: 2400, height: 1800);
    for (final p in big) {
      p.setRgb((p.x * 7) % 256, (p.y * 5) % 256, (p.x * p.y) % 256); // busy
    }
    final out = makeSheetPhoto(img.encodeJpg(big, quality: 95))!;
    final small = img.decodeJpg(out)!;
    expect((small.width, small.height), (1600, 1200));
    expect(out.length, lessThan(1024 * 1024)); // the storage rule
  });

  test('a small one keeps its size; not a picture gives nothing', () {
    final jpg = img.encodeJpg(img.Image(width: 300, height: 400));
    expect(img.decodeJpg(makeSheetPhoto(jpg)!)!.height, 400);
    expect(makeSheetPhoto(Uint8List.fromList([1, 2, 3])), isNull);
  });

  test('the link is in the notes for the FA, never where clubs read', () {
    const report = MatchReport(
      fixtureId: 'm1',
      homeId: 'h',
      awayId: 'a',
      end: ReportEnd(sheetPhotoUrl: 'https://x/sheet.jpg'),
    );
    expect('${reportBody(report)}', isNot(contains('sheet.jpg')));
    expect(reportNotes(report)['sheetPhotoUrl'], 'https://x/sheet.jpg');
    const open = MatchReport(fixtureId: 'm1', homeId: 'h', awayId: 'a');
    expect(
      withNotes(open, reportNotes(report)).end.sheetPhotoUrl,
      'https://x/sheet.jpg',
    );
  });

  test("the chairman's switch: off by default, in the history as on / off", () {
    const before = LeagueSettings();
    expect(before.sheetPhotoOn, isEmpty);
    expect(LeagueSettings.fromMap(const {}).sheetPhotoOn, isEmpty);
    expect(LeagueSettings.chairmanOnly, contains('sheetPhotoDivision'));
    final on = before.copyWith(sheetPhotoOn: {Competition.division});
    expect(on.changesFrom(before).keys, ['sheetPhotoDivision']);
    expect(settingText('sheetPhotoDivision', true), 'on');
    expect(settingText('requireSheetPhoto', true), 'on'); // old history
    expect(settingText('teamRegistrationOpen', true), 'open');
  });

  test('4d1: the old switch counts for both until each is set', () {
    Set<Competition> on(Map<String, dynamic> saved) =>
        LeagueSettings.fromMap(saved).sheetPhotoOn;
    expect(on({'requireSheetPhoto': true}), Competition.values.toSet());
    expect(on({'requireSheetPhoto': true, 'sheetPhotoDivision': false}), {
      Competition.juvenile,
    });
    expect(on({'requireSheetPhoto': false}), isEmpty);
    expect(on({'sheetPhotoDivision': true}), {Competition.division});
  });

  test("4d1: the commissioner's report is owed if it was on at kick-off", () {
    final on = DateTime(2026, 12, 28, 10);
    final off = DateTime(2027, 1, 10, 10);
    LeagueSettings saved(Map<String, dynamic> division) =>
        LeagueSettings.fromMap({
          'commissionerReportSince': {'division': division},
        });
    bool owed(LeagueSettings s, DateTime t, [Competition? c]) =>
        s.asksCommissionerReport(c ?? Competition.division, t);

    final running = saved({'from': Timestamp.fromDate(on)});
    expect(running.commissionerOn, {Competition.division});
    expect(owed(running, on.subtract(const Duration(minutes: 1))), isFalse);
    expect(owed(running, on), isTrue);
    expect(owed(running, on, Competition.juvenile), isFalse);

    // Switched off later: a match played before that still owes its report
    final stopped = saved({
      'from': Timestamp.fromDate(on),
      'until': Timestamp.fromDate(off),
    });
    expect(stopped.commissionerOn, isEmpty);
    expect(owed(stopped, off.subtract(const Duration(minutes: 1))), isTrue);
    expect(owed(stopped, off), isFalse);

    // Just tapped off: the server's time isn't back yet
    expect(
      saved({'from': Timestamp.fromDate(on), 'until': null}).commissionerOn,
      isEmpty,
    );
    // Flipping the switch on the page alone changes no match
    final draft = const LeagueSettings().copyWith(
      commissionerOn: {Competition.division},
    );
    expect(owed(draft, off), isFalse);
    expect(draft.changesFrom(const LeagueSettings()).keys, [
      'commissionerReportDivision',
    ]);
  });
}
