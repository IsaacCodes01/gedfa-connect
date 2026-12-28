import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/dashboard/domain/fa_home.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/fa_match_day.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_duty.dart';

/// The match reports that need the FA (HT6), from the tile and the "Needs
/// you" rows on Home: late ones first, then those to review and the
/// commissioners' to read (4d5), the oldest on top.
class FaReportsScreen extends ConsumerWidget {
  const FaReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fixtures = ref.watch(seasonFixturesProvider);
    final review = ref.watch(reportsToReviewProvider);
    final unread = ref.watch(reportsToReadProvider);
    final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
    // The two reports of a match stay together, the referee's first
    final late_ = [
      ...ref.watch(lateReportsProvider),
      ...ref.watch(lateCommissionerReportsProvider),
    ];
    int first(ReportDuty a, ReportDuty b) => a.dueAt.compareTo(b.dueAt) != 0
        ? a.dueAt.compareTo(b.dueAt)
        : a.fixture.id != b.fixture.id
        ? a.fixture.id.compareTo(b.fixture.id)
        : a.place.index.compareTo(b.place.index);
    late_.sort(first);
    final now = ref.watch(minuteProvider);
    final error = fixtures.error ?? review.error ?? unread.error;
    final Widget body;
    if (error != null) {
      body = ErrorView(
        message: appErrorMessage(error),
        onRetry: () => ref
          ..invalidate(seasonFixturesProvider)
          ..invalidate(reportsToReviewProvider)
          ..invalidate(seasonCommissionerReportsProvider),
      );
    } else if (!fixtures.hasValue || !review.hasValue || !unread.hasValue) {
      body = const SkeletonList(message: 'Getting the reports…');
    } else {
      final byId = {for (final f in fixtures.value!) f.id: f};
      final toReview = [
        for (final r in review.value!)
          if (byId[r.fixtureId] case final f?) (f, r.sentAt),
      ];
      final toRead = [
        for (final r in unread.value!)
          if (byId[r.fixtureId] case final f?) (f, r.sent.form(f).poor),
      ];
      final photos = ref.watch(latePhotosProvider);
      // The oldest first, whatever it is
      final lateRows = [
        for (final d in late_)
          (
            d.dueAt,
            _ReportRow(
              fixture: d.fixture,
              line:
                  '${d.person.uid == uid ? 'You' : d.person.name}, '
                  '${d.place.label.toLowerCase()}, '
                  '${d.left(now)}',
              tone: AccentTone.red,
              end: d.person.uid == uid
                  ? null
                  : CallPersonButton(person: d.person, small: true),
              route: d.isCommissioner
                  ? Routes.adminReportReview(d.fixture.id, commissioner: true)
                  : Routes.adminMatch(d.fixture.id),
            ),
          ),
        for (final p in photos)
          (
            p.dueAt,
            _ReportRow(
              fixture: p.fixture,
              line: 'Group photo of ${p.who}, ${p.left(now)}',
              tone: AccentTone.red,
              end: p.commissioner.uid == uid
                  ? null
                  : CallPersonButton(person: p.commissioner, small: true),
              route: Routes.adminMatch(p.fixture.id),
            ),
          ),
      ];
      if (photos.isNotEmpty) lateRows.sort((a, b) => a.$1.compareTo(b.$1));
      body = lateRows.isEmpty && toReview.isEmpty && toRead.isEmpty
          ? const EmptyView(
              icon: Icons.fact_check_rounded,
              title: 'All caught up',
              message:
                  'No report is late, and none waits for you. Each '
                  "match's reports are on its own page in Fixtures.",
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
              children: [
                ResponsiveCenter(
                  maxWidth: 720,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (lateRows.isNotEmpty) ...[
                        DashboardSectionTitle(
                          title: 'Late',
                          trailing: '${lateRows.length}',
                          top: 2,
                        ),
                        _Rows([for (final (_, row) in lateRows) row]),
                      ],
                      if (toReview.isNotEmpty) ...[
                        DashboardSectionTitle(
                          title: 'To review',
                          trailing: '${toReview.length}',
                          top: lateRows.isEmpty ? 2 : 20,
                        ),
                        _Rows([
                          for (final (f, sentAt) in toReview)
                            _ReportRow(
                              fixture: f,
                              line: [
                                "Referee's report",
                                if (f.result case final r?) scoreText(r.score),
                                sentWhen(sentAt, now),
                              ].join(' · '),
                              route: Routes.adminReportReview(f.id),
                            ),
                        ]),
                      ],
                      if (toRead.isNotEmpty) ...[
                        DashboardSectionTitle(
                          title: 'To read',
                          trailing: '${toRead.length}',
                          top: lateRows.isEmpty && toReview.isEmpty ? 2 : 20,
                        ),
                        _Rows([
                          for (final (f, poor) in toRead)
                            _ReportRow(
                              fixture: f,
                              line:
                                  "Commissioner's report · "
                                  '${switch (poor.length) {
                                    0 => 'nothing poor',
                                    1 => poor.first,
                                    final n => '${poor.first}, and ${n - 1} more',
                                  }}',
                              tone: poor.isEmpty ? null : AccentTone.gold,
                              route: Routes.adminReportReview(
                                f.id,
                                commissioner: true,
                              ),
                            ),
                        ]),
                      ],
                    ],
                  ),
                ),
              ],
            );
    }
    return Scaffold(
      appBar: GedfaAppBar(
        title: 'Match reports',
        subtitle: 'Late, to review and to read',
        leading: const AppBackButton(fallback: Routes.adminHome),
      ),
      body: body,
    );
  }
}

class _Rows extends StatelessWidget {
  const _Rows(this.rows);

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => DashboardCard(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
    child: Column(
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0)
            Divider(
              height: 1,
              indent: 12,
              endIndent: 12,
              color: dashboardBorder(context),
            ),
          row,
        ],
      ],
    ),
  );
}

class _ReportRow extends StatelessWidget {
  const _ReportRow({
    required this.fixture,
    required this.line,
    required this.route,
    this.tone,
    this.end,
  });

  final Fixture fixture;
  final String line;
  final String route;

  /// The colour of [line]; null = grey.
  final AccentTone? tone;
  final Widget? end;

  @override
  Widget build(BuildContext context) {
    final f = fixture;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => context.open(route),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 11, 8, 11),
        child: Row(
          children: [
            CrestPair(fixture: f),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${f.home.shortName} v ${f.away.shortName}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    line,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: tone?.foreground(dark) ?? scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            end ??
                Icon(
                  Icons.chevron_right_rounded,
                  color: scheme.onSurfaceVariant,
                ),
          ],
        ),
      ),
    );
  }
}
