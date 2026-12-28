import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_icons.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:google_fonts/google_fonts.dart';

/// The whole report on one page, like GEDFA's form (4b, option B, Isaac):
/// the referee reads it, taps the line, and their name is written. White
/// like paper, in dark mode too. The words follow GEDFA's own form when it
/// comes.
class ReportPaper extends StatelessWidget {
  const ReportPaper({
    super.key,
    required this.fixture,
    required this.report,
    required this.name,
    this.signedAt,
    this.onSign,
  });

  final Fixture fixture;
  final MatchReport report;

  /// The referee.
  final String name;
  final DateTime? signedAt;

  /// Tapping the line; null = only to look at.
  final VoidCallback? onSign;

  static const _soft = PaperSheet.soft;

  @override
  Widget build(BuildContext context) {
    final f = fixture, r = report, end = report.end;
    final clock = MatchClock.of(f, extraTime: r.playedExtraTime);
    final (h, a) = r.score(upTo: clock.half);
    String short(String id) =>
        f.isHome(id) ? f.home.shortName : f.away.shortName;
    String who(String team, String? id) =>
        r.personText(team, id, name: shortName);
    String time(ReportTime t) =>
        end.times[t] == null ? '–' : formatTime(end.times[t]!);

    Widget entry(MatchEvent e) {
      final second = r.isSecondYellow(e);
      final glyph = MatchGlyph.of(e, secondYellow: second);
      final small = switch (e.type) {
        MatchEventType.goal => [
          ?e.kindText,
          if (e.canHaveAssist && e.assistId != null)
            'Assist ${who(e.teamId, e.assistId)}',
        ].join(' · '),
        MatchEventType.miss => '', // under its own heading
        MatchEventType.card => second ? 'Second yellow card' : e.reason ?? '',
        MatchEventType.sub => [
          ?e.reason,
          if (e.serious) 'serious injury (for the FA only)',
        ].join(', '),
      };
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 48, child: Text(e.minuteText)),
            MatchIcon(glyph, size: 17, color: AppColors.ink),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${e.isSub ? '${who(e.teamId, e.onId)} for ' : ''}'
                    '${who(e.teamId, e.playerId)} (${short(e.teamId)})',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (small.isNotEmpty) Text(small, style: _soft),
                ],
              ),
            ),
          ],
        ),
      );
    }

    const heading = PaperHeading.new;
    List<Widget> part(String title, String none, MatchEventType type) {
      final events = [
        for (final e in r.timeline)
          if (e.type == type) e,
      ];
      return [
        heading(title),
        if (events.isEmpty) Text(none, style: _soft),
        for (final e in events) entry(e),
      ];
    }

    final awardTo = switch (end.teamId) {
      null => '',
      ReportEnd.bothTeams => 'Both teams. ',
      final id => '${f.isHome(id) ? f.home.name : f.away.name}. ',
    };
    final private = [
      ...end.incidents,
      if ((end.ownIncident ?? '').trim().isNotEmpty) end.ownIncident!.trim(),
      if (end.notes.trim().isNotEmpty) end.notes.trim(),
    ];

    return PaperSheet(
      title: "Referee's match report",
      about:
          'Gomoa East District FA · ${f.competitionLabel} · Matchday '
          '${f.round}\n${formatShortDate(f.kickoffAt!)} '
          '${f.kickoffAt!.toLocal().year} · ${f.venue}',
      name: name,
      role: 'referee',
      signedAt: signedAt,
      onSign: onSign,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                f.home.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                scoreText(playedScore(r)),
                style: const TextStyle(
                  fontSize: 26,
                  height: 1,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Expanded(
              child: Text(
                f.away.name,
                textAlign: TextAlign.end,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (end.ending != MatchEnding.noShow)
          Text(
            'Half-time $h–$a · Kick-off ${time(ReportTime.kickOff)}'
            '${end.times[ReportTime.halfTime] == null ? '' : ' · First half ended ${time(ReportTime.halfTime)}'}'
            ' · Final whistle ${time(ReportTime.finalWhistle)}'
            '${r.addedTime.isEmpty ? '' : ' · Added ${[for (final p in r.addedTime.keys.toList()..sort()) '+${r.addedTime[p]}'].join(', ')}'}',
            textAlign: TextAlign.center,
            style: _soft,
          ),
        if (penaltyScore(r) case final p?)
          Text(
            '${scoreText(p)} on penalties',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        if (!end.finished) ...[
          heading('How it ended'),
          Text(
            '${end.ending.label}'
            "${end.minute == null ? '' : " at ${end.minute}'"}. $awardTo"
            '${end.reason ?? ''}. The FA decides the result.',
          ),
        ],
        if (end.ending != MatchEnding.noShow) ...[
          ...part('Goals', 'No goals', MatchEventType.goal),
          // Only when there was one
          if (r.events.any((e) => e.isMiss))
            ...part('Penalties missed', '', MatchEventType.miss),
          ...part('Cards', 'No cards', MatchEventType.card),
          ...part('Substitutions', 'None', MatchEventType.sub),
        ],
        heading('Incidents and notes, for the FA only'),
        if (private.isEmpty) const Text('None', style: _soft),
        for (final line in private) Text(line),
      ],
    );
  }
}

/// A white page with its title, a navy line and, at the bottom, the line to
/// sign: for the referee's report and the commissioner's (4d4).
class PaperSheet extends StatelessWidget {
  const PaperSheet({
    super.key,
    required this.title,
    required this.about,
    required this.children,
    required this.name,
    required this.role,
    this.signedAt,
    this.onSign,
  });

  final String title;

  /// The league and the match, under the title.
  final String about;
  final List<Widget> children;

  /// Who signs, and as what.
  final String name;
  final String role;
  final DateTime? signedAt;

  /// Tapping the line; null = only to look at.
  final VoidCallback? onSign;

  static const soft = TextStyle(
    fontSize: 11.5,
    height: 1.45,
    color: AppColors.muted,
  );

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: AppColors.cardBorder),
      boxShadow: const [
        BoxShadow(
          color: AppColors.trayShadow,
          blurRadius: 6,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: DefaultTextStyle.merge(
      style: const TextStyle(
        fontSize: 12.5,
        height: 1.45,
        color: AppColors.ink,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          Text(about, textAlign: TextAlign.center, style: soft),
          const SizedBox(height: 12),
          const Divider(height: 2, thickness: 2, color: AppColors.navy),
          const SizedBox(height: 14),
          ...children,
          const SizedBox(height: 22),
          _SignatureLine(name: name, signed: signedAt != null, onSign: onSign),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text('$name, $role', style: soft)),
              if (signedAt case final at?)
                Text('${formatShortDate(at)}, ${formatTime(at)}', style: soft),
            ],
          ),
        ],
      ),
    ),
  );
}

class PaperHeading extends StatelessWidget {
  const PaperHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 4),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.deepBlue,
      ),
    ),
  );
}

/// Under the page: what a signature means.
class SigningNote extends StatelessWidget {
  const SigningNote({super.key, this.more = ''});

  final String more;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Text(
      "By signing you say this is your true report. After you send it, you "
      "can't change it unless the FA sends it back.$more",
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 12.5,
        height: 1.45,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

/// "Tap here to sign" on yellow; then the name writes itself, left to
/// right (at once with less motion).
class _SignatureLine extends StatelessWidget {
  const _SignatureLine({
    required this.name,
    required this.signed,
    required this.onSign,
  });

  final String name;
  final bool signed;
  final VoidCallback? onSign;

  @override
  Widget build(BuildContext context) {
    final canSign = !signed && onSign != null;
    final writing = signed && onSign != null;
    final written = Align(
      alignment: Alignment.bottomLeft,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            name,
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: GoogleFonts.caveat(
              fontSize: 38,
              height: 1.1,
              fontWeight: FontWeight.w600,
              color: AppColors.navy,
            ),
          ),
        ),
      ),
    );
    return Semantics(
      button: canSign,
      label: signed ? 'Signed by $name' : 'Tap here to sign',
      excludeSemantics: true,
      onTap: canSign ? onSign : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: canSign ? onSign : null,
        child: Container(
          height: 60,
          decoration: BoxDecoration(
            color: canSign ? AppColors.goldBg : null,
            border: const Border(
              bottom: BorderSide(color: AppColors.ink, width: 1.5),
            ),
          ),
          child: !signed
              ? canSign
                    ? const Center(
                        child: Text(
                          'Tap here to sign',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.deepBlue,
                          ),
                        ),
                      )
                    : null
              : !writing || MediaQuery.disableAnimationsOf(context)
              ? written
              : TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 1300),
                  builder: (_, t, child) =>
                      ClipRect(clipper: _WrittenSoFar(t), child: child),
                  child: written,
                ),
        ),
      ),
    );
  }
}

class _WrittenSoFar extends CustomClipper<Rect> {
  const _WrittenSoFar(this.part);

  final double part;

  // Taller than the line: a "y" goes below it
  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, -10, size.width * part, size.height + 10);

  @override
  bool shouldReclip(_WrittenSoFar old) => old.part != part;
}
