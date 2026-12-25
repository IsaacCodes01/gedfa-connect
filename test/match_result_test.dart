import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';

// Isaac, 25 Dec 2026: score now, details after the FA's approval

MatchResult _r(Map<String, dynamic> extra, {String status = 'submitted'}) =>
    MatchResult.fromMap({
      'home': 2,
      'away': 1,
      'status': status,
      'ending': 'fullTime',
      ...extra,
    })!;

void main() {
  test('nothing while the match is being played', () {
    expect(MatchResult.fromMap(null), isNull);
    expect(MatchResult.fromMap({'status': 'submitted'}), isNull);
  });

  test('sent: the table counts it now, stats and suspensions wait', () {
    final r = _r({});
    expect(r.counted, (home: 2, away: 1));
    expect(r.detailsCount, isFalse);
    expect(r.labels, ['Report with the FA']);
  });

  test('approved: no label, and the details count', () {
    final r = _r({}, status: 'approved');
    expect(r.labels, isEmpty);
    expect(r.detailsCount, isTrue);
  });

  test('the FA corrected the score: the line stays after the approval', () {
    final sent = {'home': 1, 'away': 1};
    expect(_r({'sent': sent}).labels, [
      'Score corrected by the FA',
      'Report with the FA',
    ]);
    expect(_r({'sent': sent}, status: 'approved').labels, [
      'Score corrected by the FA',
    ]);
    // Corrected and put back as it was: nothing to say
    expect(
      _r({
        'sent': {'home': 2, 'away': 1},
      }, status: 'approved').labels,
      isEmpty,
    );
  });

  test('awarded: that score counts, the one on the pitch is under it', () {
    final r = _r({
      'awarded': {'home': 0, 'away': 3, 'reason': 'Art. 33'},
    }, status: 'approved');
    expect(r.counted, (home: 0, away: 3));
    expect(r.labels, [
      '0–3, awarded by the FA (Art. 33)',
      'Score on the pitch: 2–1',
    ]);
  });

  test("a match that didn't finish counts only when the FA decides", () {
    final stopped = _r({'ending': 'abandoned', 'minute': 64});
    expect(stopped.counted, isNull);
    expect(
      stopped.labels.first,
      "Abandoned at 64', 2–1. The FA decides the result",
    );
    final noShow = _r({
      'home': 0,
      'away': 0,
      'ending': 'noShow',
      'awarded': {'home': 3, 'away': 0, 'reason': 'Art. 33'},
    }, status: 'approved');
    expect(noShow.counted, (home: 3, away: 0));
    expect(noShow.labels, ['3–0, awarded by the FA (Art. 33)']);
  });

  group('what the clubs may read holds nothing private', () {
    final report = MatchReport(
      fixtureId: 'm1',
      homeId: 'h',
      awayId: 'a',
      events: const [
        MatchEvent(
          id: 7,
          type: MatchEventType.sub,
          teamId: 'h',
          playerId: 'p1',
          onId: 'p2',
          minute: 50,
          reason: 'Injury',
          serious: true,
        ),
        MatchEvent(
          id: 8,
          type: MatchEventType.goal,
          teamId: 'a',
          playerId: 'p3',
          minute: 60,
          goal: GoalKind.own,
        ),
      ],
      end: const ReportEnd(
        incidents: ['Crowd trouble'],
        ownIncident: 'A dog on the pitch',
        notes: 'Private words',
      ),
    );

    test('incidents, notes and serious injuries are only in the notes', () {
      final body = reportBody(report);
      for (final secret in [
        'Crowd trouble',
        'A dog',
        'Private words',
        'serious',
      ]) {
        expect('$body', isNot(contains(secret)));
      }
      expect(body['score'], {'home': 1, 'away': 0});
      expect(reportNotes(report), {
        'incidents': ['Crowd trouble'],
        'ownIncident': 'A dog on the pitch',
        'notes': 'Private words',
        'serious': [7],
      });
    });

    test('put back together for the FA and the referee', () {
      final open = MatchReport.fromMap({
        'fixtureId': 'm1',
        'homeId': 'h',
        'awayId': 'a',
        ...reportBody(report),
      })!;
      final whole = withNotes(open, reportNotes(report));
      expect(whole.end.notes, 'Private words');
      expect(whole.end.incidents, ['Crowd trouble']);
      expect(whole.events.first.serious, isTrue);
    });
  });
}
