import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';

// MT-b (mockup MT2, Isaac 21 Dec 2026): search lives in the app bar. Tap
// the magnifier: a round search box floats down under the bar, ready to
// type, and the list filters as you type. ✕ (or the magnifier again)
// closes it and clears the words. FA Teams first; Players, Squad and
// Profiles use the same pieces.

/// The magnifier in the app bar. While the box is [open] it shows "search
/// off" on a soft round background.
class SearchToggleButton extends StatelessWidget {
  const SearchToggleButton({
    super.key,
    required this.open,
    required this.onPressed,
  });

  final bool open;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: open ? 'Close search' : 'Search',
      onPressed: onPressed,
      style: open
          ? IconButton.styleFrom(backgroundColor: AppColors.glassWhite)
          : null,
      icon: Icon(open ? Icons.search_off_rounded : Icons.search_rounded),
    );
  }
}

/// The round search box floating under the app bar. Put it in a [Stack]
/// over the page (see [FloatingSearchLayout]).
class FloatingSearchBox extends StatefulWidget {
  const FloatingSearchBox({
    super.key,
    required this.hint,
    required this.onChanged,
    required this.onClose,
  });

  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback onClose;

  @override
  State<FloatingSearchBox> createState() => _FloatingSearchBoxState();
}

class _FloatingSearchBoxState extends State<FloatingSearchBox> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final calm = MediaQuery.disableAnimationsOf(context);

    final box = Material(
      color: scheme.surface,
      elevation: 0,
      shape: StadiumBorder(
        side: BorderSide(
          color: dark ? AppColors.darkLink : AppColors.deepBlue,
          width: 1.5,
        ),
      ),
      shadowColor: AppColors.softShadow,
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            const SizedBox(width: 14),
            Icon(Icons.search_rounded, color: scheme.onSurfaceVariant),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                key: const ValueKey('floatingSearchField'),
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: widget.onChanged,
                style: const TextStyle(fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: widget.hint,
                  isCollapsed: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Material(
                color: dark ? AppColors.darkTrack : AppColors.track,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: widget.onClose,
                  child: SizedBox(
                    width: 34,
                    height: 34,
                    child: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                      semanticLabel: 'Close search',
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    // A soft shadow under the pill, and it drops in from the bar
    final shadowed = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        boxShadow: const [
          BoxShadow(
            color: AppColors.softShadow,
            blurRadius: 28,
            offset: Offset(0, 10),
            spreadRadius: -6,
          ),
        ],
      ),
      child: box,
    );
    if (calm) return shadowed;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, -14 * (1 - t)),
          child: Transform.scale(scale: 0.97 + 0.03 * t, child: child),
        ),
      ),
      child: shadowed,
    );
  }
}

/// A page with the floating search box over it: when [open], the page
/// moves down by the box's height and the box sits on top.
class FloatingSearchLayout extends StatelessWidget {
  const FloatingSearchLayout({
    super.key,
    required this.open,
    required this.hint,
    required this.onChanged,
    required this.onClose,
    required this.child,
    this.maxWidth = 720,
  });

  final bool open;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback onClose;
  final Widget child;
  final double maxWidth;

  /// How far the page moves down while the box is open.
  static const boxSpace = 66.0;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: AnimatedPadding(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.only(top: open ? boxSpace : 0),
            child: child,
          ),
        ),
        if (open)
          Positioned(
            top: 10,
            left: 12,
            right: 12,
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: FloatingSearchBox(
                  hint: hint,
                  onChanged: onChanged,
                  onClose: onClose,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// True when [query] is empty or one of [texts] contains it (any case).
bool matchesSearch(String query, Iterable<String> texts) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  return texts.any((t) => t.toLowerCase().contains(q));
}

/// [text] with every place that matches [query] marked in light gold.
class HighlightText extends StatelessWidget {
  const HighlightText(
    this.text, {
    super.key,
    required this.query,
    this.style,
    this.maxLines = 1,
    this.textAlign,
  });

  final String text;
  final String query;
  final TextStyle? style;
  final int maxLines;
  final TextAlign? textAlign;

  /// The pieces of [text]: (words, is it a match).
  static List<(String, bool)> pieces(String text, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return [(text, false)];
    final lower = text.toLowerCase();
    final out = <(String, bool)>[];
    var from = 0;
    while (true) {
      final at = lower.indexOf(q, from);
      if (at < 0) break;
      if (at > from) out.add((text.substring(from, at), false));
      out.add((text.substring(at, at + q.length), true));
      from = at + q.length;
    }
    if (from < text.length) out.add((text.substring(from), false));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final mark = dark ? AppColors.darkPendingBg : AppColors.goldBg;
    return Text.rich(
      TextSpan(
        children: [
          for (final (words, hit) in pieces(text, query))
            TextSpan(
              text: words,
              style: hit ? TextStyle(backgroundColor: mark) : null,
            ),
        ],
      ),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      textAlign: textAlign,
      style: style,
    );
  }
}

/// "3 teams match "o"" above a filtered list.
class SearchFoundLine extends StatelessWidget {
  const SearchFoundLine({
    super.key,
    required this.count,
    required this.query,
    required this.one,
    required this.many,
  });

  final int count;
  final String query;

  /// "team matches" / "teams match"
  final String one;
  final String many;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$count',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
              ),
            ),
            TextSpan(text: ' ${count == 1 ? one : many} "${query.trim()}"'),
          ],
        ),
        style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
      ),
    );
  }
}
