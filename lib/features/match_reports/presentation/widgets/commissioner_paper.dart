import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_facts.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/report_paper.dart';

/// The commissioner's report on one page, to read and sign (mockup 4d, CR2):
/// every question with its answer, and what happened under it.
class CommissionerPaper extends StatelessWidget {
  const CommissionerPaper({
    super.key,
    required this.form,
    required this.facts,
    required this.name,
    this.role = 'commissioner',
    this.signedAt,
    this.onSign,
  });

  final CommissionerForm form;

  /// For what Check players found.
  final CommissionerFacts facts;
  final String name;

  /// 'referee' when the match had no commissioner (4d8).
  final String role;
  final DateTime? signedAt;

  /// Tapping the line; null = only to look at.
  final VoidCallback? onSign;

  @override
  Widget build(BuildContext context) {
    final f = form.fixture;
    const bold = TextStyle(fontWeight: FontWeight.w600);
    final score = f.result?.score;
    return PaperSheet(
      title: "Commissioner's report",
      about:
          'Gomoa East District FA · ${f.competitionLabel} · Matchday '
          '${f.round}\n${formatShortDate(f.kickoffAt!)} '
          '${f.kickoffAt!.toLocal().year} · ${f.venue}',
      name: name,
      role: role,
      signedAt: signedAt,
      onSign: onSign,
      children: [
        Row(
          children: [
            Expanded(child: Text(f.home.name, style: bold)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              // Not known before the referee has sent the match report
              child: Text(
                score == null ? 'v' : scoreText(score),
                style: TextStyle(
                  fontSize: score == null ? 15 : 26,
                  height: 1,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Expanded(
              child: Text(f.away.name, textAlign: TextAlign.end, style: bold),
            ),
          ],
        ),
        for (final section in ReportSection.values) ...[
          PaperHeading(section.title),
          if (section == ReportSection.players)
            ..._players()
          else
            for (final line in form.lines(section)) _Line(line),
        ],
      ],
    );
  }

  List<Widget> _players() => [
    _Line((
      title: 'Faces checked',
      value: facts.failed || !facts.isLocked ? '–' : facts.checkedText,
      note: null,
      bad: false,
    )),
    for (final side in [form.fixture.home, form.fixture.away])
      for (final (line, note) in facts.checkOf(side).mismatches)
        _Line((
          title: '${side.shortName} ${line.number ?? ''} ${line.name}',
          value: "Doesn't match",
          note: note,
          bad: true,
        )),
  ];
}

class _Line extends StatelessWidget {
  const _Line(this.line);

  final PaperLine line;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (line.title.isNotEmpty || line.value.isNotEmpty)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (line.title.isNotEmpty) ...[
                Expanded(flex: 3, child: Text(line.title)),
                const SizedBox(width: 12),
              ],
              Expanded(
                flex: 2,
                child: Text(
                  line.value,
                  textAlign: line.title.isEmpty
                      ? TextAlign.start
                      : TextAlign.end,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: line.bad ? AppColors.cardRed : null,
                  ),
                ),
              ),
            ],
          ),
        if ((line.note ?? '').isNotEmpty)
          Text(line.note!, style: const TextStyle(color: AppColors.muted)),
      ],
    ),
  );
}
