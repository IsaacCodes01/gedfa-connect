import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/player_charts.dart';

/// The deep blue card of Season stats, with faint bars in the corner (HT2):
/// a title, a line, "Open", then [child].
class NavyCard extends StatelessWidget {
  const NavyCard({
    super.key,
    required this.title,
    required this.line,
    required this.child,
    this.onOpen,
    this.soon = false,
  });

  /// Its page isn't there yet: "Open" shows, switched off.
  final bool soon;

  final String title;
  final String line;
  final Widget child;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [AppColors.darkNavy, AppColors.darkHeroBlue]
              : const [AppColors.heroDark, AppColors.deepBlue],
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onOpen,
          child: Stack(
            children: [
              Positioned(
                right: -40,
                bottom: -60,
                child: Container(
                  width: 160,
                  height: 160,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.ghanaGold.withValues(alpha: 0.12),
                  ),
                ),
              ),
              Positioned(
                right: -12,
                bottom: -12,
                child: ExcludeSemantics(
                  child: GhostBars(ink: Colors.white.withValues(alpha: 0.10)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                line,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontSize: 12,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (onOpen != null || soon) ...[
                          const SizedBox(width: 10),
                          Opacity(
                            opacity: onOpen == null ? 0.55 : 1,
                            child: const _OpenPill(),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    child,
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OpenPill extends StatelessWidget {
  const _OpenPill();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(99),
    ),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Open',
          style: TextStyle(
            color: Colors.white,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(width: 4),
        Icon(Icons.arrow_forward_rounded, size: 16, color: Colors.white),
      ],
    ),
  );
}
