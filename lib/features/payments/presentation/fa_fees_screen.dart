import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/initials.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/spotlight.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/payments/data/payment_repository.dart';
import 'package:gedfa_connect/features/payments/domain/payment.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/more_widgets.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/team_logo.dart';

enum _Filter { all, owing, paid }

/// FA: More › Season fees. Every approved team with what it has paid this
/// season, what's left and how many payments wait for the FA. Teams with
/// payments to confirm come first, then the ones that owe the most.
class FaFeesScreen extends ConsumerStatefulWidget {
  const FaFeesScreen({
    super.key,
    this.fromHome = false,
    this.owing = false,
    this.tap,
  });

  /// From the Fees tile on Home (HT6): only who still owes, with a ring
  /// for a moment. [tap] is new for every tap.
  final bool owing;
  final String? tap;

  /// Opened from a "Needs you" row on Home: back arrow to Home (2.12a)
  final bool fromHome;

  @override
  ConsumerState<FaFeesScreen> createState() => _FaFeesScreenState();
}

class _FaFeesScreenState extends ConsumerState<FaFeesScreen> {
  late _Filter _filter = widget.owing ? _Filter.owing : _Filter.all;

  @override
  void didUpdateWidget(FaFeesScreen old) {
    super.didUpdateWidget(old);
    if (widget.owing && widget.tap != old.tap) _filter = _Filter.owing;
  }

  @override
  Widget build(BuildContext context) {
    final teamsAsync = ref.watch(allTeamsProvider);
    final totals = ref.watch(seasonTotalsProvider).value ?? const {};
    final waiting = ref.watch(waitingPaymentsProvider).value ?? const [];

    return Scaffold(
      appBar: GedfaAppBar(
        title: 'Season fees',
        subtitle:
            '${Season.label(Season.current)} · '
            '${cedis(Season.fee)} per team',
        leading: widget.fromHome ? const BackToHomeButton() : null,
      ),
      body: teamsAsync.when(
        loading: () => const SkeletonList(message: 'Getting the fees…'),
        error: (error, _) => ErrorView(message: appErrorMessage(error)),
        data: (teams) {
          final rows =
              [
                for (final team in teams)
                  _Row(
                    team: team,
                    summary: FeeSummary(
                      confirmed: totals[team.requestUid] ?? 0,
                      fee: Season.fee,
                    ),
                    toConfirm: waiting
                        .where((p) => p.requestUid == team.requestUid)
                        .length,
                  ),
              ]..sort((a, b) {
                // To confirm first, then who owes the most, then A to Z
                final c = b.toConfirm.compareTo(a.toConfirm);
                if (c != 0) return c;
                final d = b.summary.left.compareTo(a.summary.left);
                return d != 0 ? d : a.team.name.compareTo(b.team.name);
              });
          final owing = rows.where((r) => !r.summary.isPaid).toList();
          final paid = rows.where((r) => r.summary.isPaid).toList();
          final shown = switch (_filter) {
            _Filter.all => rows,
            _Filter.owing => owing,
            _Filter.paid => paid,
          };
          final collected = rows.fold<int>(
            0,
            (sum, r) => sum + r.summary.confirmed,
          );

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              ResponsiveCenter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    EnterUp(
                      index: 0,
                      child: _Totals(
                        collected: collected,
                        expected: rows.length * Season.fee,
                        toConfirm: waiting.length,
                        paid: paid.length,
                        owing: owing.length,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Spotlight(
                      key: ValueKey(widget.tap),
                      on: widget.owing,
                      child: FilterPills<_Filter>(
                        pills: [
                          FilterPill(_Filter.all, 'All', rows.length),
                          FilterPill(_Filter.owing, 'Owing', owing.length),
                          FilterPill(_Filter.paid, 'Paid', paid.length),
                        ],
                        selected: _filter,
                        onChanged: (value) => setState(() => _filter = value),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (shown.isEmpty)
                      const EmptyView(
                        icon: Icons.payments_outlined,
                        title: 'No teams here',
                        message:
                            'Approved teams appear here with their '
                            'season fee.',
                      )
                    else
                      EnterUp(
                        index: 1,
                        child: SoftCard(
                          children: [
                            for (final row in shown) _TeamFeeTile(row: row),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Row {
  const _Row({
    required this.team,
    required this.summary,
    required this.toConfirm,
  });

  final Team team;
  final FeeSummary summary;
  final int toConfirm;
}

/// The navy card: a ring with how much is collected, "GH₵ 3,000 of
/// 5,000", a gold "2 payments to confirm" and paid / owing / left.
class _Totals extends StatelessWidget {
  const _Totals({
    required this.collected,
    required this.expected,
    required this.toConfirm,
    required this.paid,
    required this.owing,
  });

  final int collected;
  final int expected;
  final int toConfirm;
  final int paid;
  final int owing;

  @override
  Widget build(BuildContext context) {
    final summary = FeeSummary(
      confirmed: collected,
      fee: expected == 0 ? 1 : expected,
    );
    return SummaryCard(
      ring: SummaryRing(
        progress: expected == 0 ? 0 : summary.progress,
        word: 'collected',
        semanticsLabel: 'Season fees collected',
      ),
      label: '${Season.label(Season.current)} · confirmed',
      big: cedis(collected),
      small: 'of ${cedis(expected).substring(4)}',
      pill: toConfirm == 0
          ? null
          : GoldPill(
              toConfirm == 1
                  ? '1 payment to confirm'
                  : '$toConfirm payments to confirm',
            ),
      facts: [
        ('$paid', 'paid'),
        ('$owing', 'owing'),
        (cedis((expected - collected).clamp(0, expected)), 'left'),
      ],
    );
  }
}

/// One team: crest, name, a thin green bar, "GH₵ 600 paid · GH₵ 400 left"
/// and a green "Paid" or a gold "1 to confirm" (otherwise a >).
class _TeamFeeTile extends StatelessWidget {
  const _TeamFeeTile({required this.row});

  final _Row row;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final team = row.team;
    final summary = row.summary;

    return InkWell(
      onTap: () => context.open(Routes.adminTeamFee(team.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            TeamLogo(
              label: initialsFor(team.name),
              color: team.logoColor,
              url: team.logoUrl,
              size: 34,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    team.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 5),
                  ThinBar(
                    progress: summary.progress,
                    color: AppColors.greenInk,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    summary.isPaid
                        ? '${cedis(summary.confirmed)} · fully paid'
                        : '${cedis(summary.confirmed)} paid · '
                              '${cedis(summary.left)} left',
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (row.toConfirm > 0)
              TonePill('${row.toConfirm} to confirm', PillTone.gold)
            else if (summary.isPaid)
              const TonePill('Paid', PillTone.green)
            else
              Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
