import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/widgets/empty_art.dart';

// LoadingView, LoadingLine and the shimmer live in loading.dart (M1)
export 'package:gedfa_connect/core/widgets/loading.dart';

/// Nothing to show. Draws the friendly picture of FA Teams ([EmptyArt]:
/// the soft disc, a white card with this page's own [icon], Ghana dots)
/// everywhere in the app (Isaac, 21 Dec 2026). [tick] adds the green tick
/// where nothing waiting is good news ("Nothing to review").
class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.tick = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final bool tick;

  @override
  Widget build(BuildContext context) {
    final art = EmptyArt(
      title: title,
      message: message,
      icon: icon,
      tick: tick,
    );
    return LayoutBuilder(
      builder: (context, constraints) => constraints.hasBoundedHeight
          // A page's whole body: in the middle, and it scrolls when short
          ? Center(child: SingleChildScrollView(child: art))
          // Inside a list: just the picture
          : Center(child: art),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              size: 48,
              color: AppColors.ghanaRed,
            ),
            const SizedBox(height: 12),
            Text('Something went wrong', style: textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              message,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(color: AppColors.muted),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: onRetry,
                child: const Text('Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
