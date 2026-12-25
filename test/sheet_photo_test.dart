import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/core/utils/sheet_photo.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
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
    expect(before.requireSheetPhoto, isFalse);
    expect(LeagueSettings.fromMap(const {}).requireSheetPhoto, isFalse);
    expect(LeagueSettings.chairmanOnly, contains('requireSheetPhoto'));
    final on = before.copyWith(requireSheetPhoto: true);
    expect(on.changesFrom(before).keys, ['requireSheetPhoto']);
    expect(settingText('requireSheetPhoto', true), 'on');
    expect(settingText('teamRegistrationOpen', true), 'open');
  });
}
