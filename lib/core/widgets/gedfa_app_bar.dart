import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/flag_stripe.dart';
import 'package:go_router/go_router.dart';

/// The navy app bar with the Ghana flag stripe (4 px) underneath (R-c, N1).
///
/// Only frequent actions go in [actions]. Log out and dark mode live on the
/// Settings screen, not here.
class GedfaAppBar extends StatelessWidget implements PreferredSizeWidget {
  const GedfaAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions,
    this.leading,
  });

  final String title;

  /// Optional smaller second line, e.g. "SSF · Gomoa Fetteh".
  final String? subtitle;
  final List<Widget>? actions;
  final Widget? leading;

  static const _stripeHeight = 4.0;

  @override
  Size get preferredSize =>
      const Size.fromHeight(kToolbarHeight + _stripeHeight);

  @override
  Widget build(BuildContext context) {
    final titleWidget = subtitle == null
        ? Text(title)
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 18, height: 1.2),
              ),
              Text(
                subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: AppColors.navPill,
                ),
              ),
            ],
          );

    // Opened with back= (3.0f2) and no ← of its own: one that goes there
    final back = leading == null ? _backParam(context) : null;

    return AppBar(
      leading: leading ?? (back == null ? null : BackParamButton(back: back)),
      title: titleWidget,
      actions: actions == null ? null : [...actions!, const SizedBox(width: 8)],
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(_stripeHeight),
        child: FlagStripe(height: _stripeHeight),
      ),
    );
  }

  /// The page's `back=`; null outside go_router (tests, dialogs, and
  /// pages pushed by hand like "Coming soon", where looking it up would
  /// never end and freeze the app).
  static String? _backParam(BuildContext context) {
    if (ModalRoute.of(context)?.settings is! Page) return null;
    try {
      return Routes.backOf(GoRouterState.of(context).uri);
    } on GoError {
      return null;
    }
  }
}
