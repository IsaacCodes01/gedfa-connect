import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';

/// The friendly empty picture (MT-b, mockup MT2): a soft blue disc, a white
/// card with the team crest on it, a green tick and three small dots in
/// Ghana's colours, then the words. "You're all caught up".
///
/// [EmptyArt.noMatch] is the search version: a magnifier, no tick.
class EmptyArt extends StatelessWidget {
  const EmptyArt({
    super.key,
    required this.title,
    required this.message,
    this.icon = AppIcons.teamCrest,
    this.tick = true,
  });

  /// Nothing matches the search: "No match", the magnifier, no tick.
  EmptyArt.noMatch({super.key, required String query, String? message})
    : title = 'No match',
      message =
          message ??
          'Nothing matches "${query.trim()}". Check the spelling, or search '
              'by town or short name.',
      icon = Icons.search_off_rounded,
      tick = false;

  final String title;
  final String message;

  /// On the white card (the crest, or a magnifier).
  final IconData icon;

  /// The green tick: done, nothing waiting.
  final bool tick;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;

    Widget dot(double left, double top, double size, Color colour) =>
        Positioned(
          left: left,
          top: top,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
          ),
        );

    final art = SizedBox(
      width: 150,
      height: 130,
      child: Stack(
        children: [
          Positioned(
            left: 20,
            top: 8,
            child: Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: const Alignment(-0.3, -0.4),
                  radius: 0.7,
                  colors: dark
                      ? const [AppColors.darkInfoBg, AppColors.darkDiscShade]
                      : const [AppColors.discLight, AppColors.discShade],
                ),
              ),
            ),
          ),
          if (tick) ...[
            dot(16, 24, 8, AppColors.ghanaRed),
            dot(128, 96, 7, AppColors.ghanaGold),
            dot(30, 104, 6, AppColors.ghanaGreen),
          ],
          Positioned(
            left: 38,
            top: 44,
            child: Container(
              width: 74,
              height: 58,
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [
                  BoxShadow(
                    color: AppColors.trayShadow,
                    blurRadius: 18,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: AppIcon(
                icon,
                size: 38,
                color: dark ? AppColors.darkLink : AppColors.deepBlue,
              ),
            ),
          ),
          if (tick)
            Positioned(
              left: 96,
              top: 30,
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.greenInk,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    width: 3,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.greenInk.withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 20,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(child: art),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 240),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.5,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
