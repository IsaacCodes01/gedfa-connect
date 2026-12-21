import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';

// From MS-c (S7, the screening days); shared since MT-b2 (the FA's Players
// tab shows the next screening with it, mockup MT3).

const _monthCaps = [
  'JAN',
  'FEB',
  'MAR',
  'APR',
  'MAY',
  'JUN',
  'JUL',
  'AUG',
  'SEP',
  'OCT',
  'NOV',
  'DEC',
];

/// The calendar block: violet "JAN" over "9" and "Sat". A Gala's day on
/// Competitions is green ([colour], [line]; MT-e).
class DateBlock extends StatelessWidget {
  const DateBlock({
    super.key,
    required this.day,
    this.compact = false,
    this.colour = AppColors.tileViolet,
    this.line,
  });

  final DateTime day;

  /// The month band.
  final Color colour;

  /// The border (light mode); null = the card border.
  final Color? line;

  /// The smaller one (44 px) on a strip (MT3's next screening).
  final bool compact;

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return ExcludeSemantics(
      child: Container(
        width: compact ? 44 : 52,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(compact ? 12 : 14),
          border: Border.all(
            color: dark
                ? AppColors.darkCardBorder
                : (line ?? AppColors.cardBorder),
          ),
        ),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              color: colour,
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                _monthCaps[day.month - 1],
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: compact ? 9 : 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '${day.day}',
                style: TextStyle(
                  fontSize: compact ? 17 : 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                _weekdays[day.weekday - 1],
                style: TextStyle(
                  fontSize: compact ? 8.5 : 9.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
