import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/widgets/empty_art.dart';

// MT-b (mockup MT2, Isaac 21 Dec 2026): search lives in the app bar. Tap
// the magnifier: a round search box floats down under the bar, ready to
// type, and the list filters as you type. ✕ (or the magnifier again)
// closes it and clears the words. FA Teams first; Players, Squad and
// Profiles use the same pieces.
//
// MT-k (Isaac, 21 Dec 2026): like a search engine, the names that match
// float under the box on a white card as you type ([SearchSuggestion]);
// tap one to open it. "Show all N in the list" (or the keyboard's search
// key) folds the card away to show the filtered page underneath.

/// One name on the floating card under the search box: a picture, the
/// name, a small line, and what a tap opens. [group] ("Teams", "Players")
/// puts a small heading over the first name of each group.
class SearchSuggestion {
  const SearchSuggestion({
    required this.title,
    required this.onTap,
    this.subtitle,
    this.leading,
    this.group,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final String? group;
  final VoidCallback onTap;
}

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
    this.suggestions = const [],
    this.maxPanelHeight = 360,
    this.noMatchHint,
    this.pinned = false,
    this.onOutside,
  });

  /// The FA's Home (HT6): there is no list underneath, so the names stay
  /// and there is no "Show all"; every name given is on the card.
  final bool pinned;

  /// A tap beside a [pinned] box (a laptop closes it).
  final VoidCallback? onOutside;

  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback onClose;

  /// The names that match the words so far (the page works them out).
  final List<SearchSuggestion> suggestions;
  final double maxPanelHeight;

  /// Under "Nothing matches …" on the card, e.g. "Search by name, player
  /// ID or #number."
  final String? noMatchHint;

  /// At most this many names on the card; the rest are in the list.
  static const shown = 6;

  @override
  State<FloatingSearchBox> createState() => _FloatingSearchBoxState();
}

class _FloatingSearchBoxState extends State<FloatingSearchBox> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  /// The card is folded away (search key, Show all, a tap outside or on
  /// a name); typing or tapping the box brings it back.
  bool _folded = false;

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _fold() {
    if (!_folded && !widget.pinned) setState(() => _folded = true);
  }

  void _unfold() {
    if (_folded) setState(() => _folded = false);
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
                focusNode: _focus,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: (value) {
                  _unfold();
                  widget.onChanged(value);
                },
                onTap: _unfold,
                onSubmitted: (_) => _fold(),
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
    final query = _controller.text;
    final searching = query.trim().isNotEmpty;
    final showPanel = !_folded && searching && widget.suggestions.isNotEmpty;
    // Nothing matches: the picture on the card itself, not on the page
    // under it (Isaac, 21 Dec 2026); it stays until the words change
    final noMatch = searching && widget.suggestions.isEmpty;
    final withPanel = TapRegion(
      onTapOutside: (_) => widget.pinned ? widget.onOutside?.call() : _fold(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          shadowed,
          if (showPanel) ...[
            const SizedBox(height: 8),
            _SuggestionPanel(
              query: query,
              suggestions: widget.suggestions,
              maxHeight: widget.maxPanelHeight,
              calm: calm,
              pinned: widget.pinned,
              onPick: (s) {
                _focus.unfocus();
                _fold();
                s.onTap();
              },
              onShowAll: () {
                _focus.unfocus();
                _fold();
              },
            ),
          ],
          if (noMatch) ...[
            const SizedBox(height: 8),
            _NoMatchCard(query: query, hint: widget.noMatchHint, calm: calm),
          ],
        ],
      ),
    );
    if (calm) return withPanel;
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
      child: withPanel,
    );
  }
}

/// The white card under the box when nothing matches: the "No match"
/// picture and what to search by.
class _NoMatchCard extends StatelessWidget {
  const _NoMatchCard({required this.query, required this.calm, this.hint});

  final String query;
  final String? hint;
  final bool calm;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final card = DecoratedBox(
      key: const ValueKey('searchNoMatch'),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: dark ? AppColors.darkCardBorder : AppColors.cardBorder,
        ),
        boxShadow: const [
          BoxShadow(
            color: AppColors.softShadow,
            blurRadius: 30,
            offset: Offset(0, 14),
            spreadRadius: -4,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: EmptyArt.noMatch(
          query: query,
          message:
              'Nothing matches "${query.trim()}". ${hint ?? 'Check the spelling.'}',
        ),
      ),
    );
    if (calm) return card;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(opacity: t, child: child),
      child: card,
    );
  }
}

/// The white card of names under the search box.
class _SuggestionPanel extends StatelessWidget {
  const _SuggestionPanel({
    required this.query,
    required this.suggestions,
    required this.maxHeight,
    required this.calm,
    required this.onPick,
    required this.onShowAll,
    required this.pinned,
  });

  final bool pinned;

  final String query;
  final List<SearchSuggestion> suggestions;
  final double maxHeight;
  final bool calm;
  final ValueChanged<SearchSuggestion> onPick;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final line = dark ? AppColors.darkCardBorder : AppColors.cardBorder;
    final total = suggestions.length;
    final first = pinned
        ? suggestions
        : suggestions.take(FloatingSearchBox.shown).toList();

    final rows = <Widget>[];
    String? group;
    for (var i = 0; i < first.length; i++) {
      final s = first[i];
      if (s.group != null && s.group != group) {
        group = s.group;
        rows.add(
          Padding(
            padding: EdgeInsets.fromLTRB(16, i == 0 ? 10 : 8, 16, 2),
            child: Text(
              pinned ? s.group! : s.group!.toUpperCase(),
              style: TextStyle(
                fontSize: pinned ? 12 : 10,
                fontWeight: pinned ? FontWeight.w600 : FontWeight.w700,
                letterSpacing: pinned ? 0 : 0.6,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        );
      } else if (i > 0) {
        rows.add(Divider(height: 1, thickness: 1, indent: 62, color: line));
      }
      rows.add(_SuggestionRow(suggestion: s, query: query, onTap: onPick));
    }

    final card = Material(
      key: const ValueKey('searchSuggestions'),
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: line),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 4),
                children: rows,
              ),
            ),
            if (!pinned) ...[
              Divider(height: 1, thickness: 1, color: line),
              InkWell(
                onTap: onShowAll,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.view_agenda_outlined,
                        size: 17,
                        color: dark ? AppColors.darkLink : AppColors.deepBlue,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          total > FloatingSearchBox.shown
                              ? 'Show all $total in the list'
                              : total == 1
                              ? 'Show it in the list'
                              : 'Show all $total in the list',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: dark
                                ? AppColors.darkLink
                                : AppColors.deepBlue,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );

    final shadowed = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: AppColors.softShadow,
            blurRadius: 30,
            offset: Offset(0, 14),
            spreadRadius: -4,
          ),
        ],
      ),
      child: card,
    );
    if (calm) return shadowed;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, -8 * (1 - t)),
          child: child,
        ),
      ),
      child: shadowed,
    );
  }
}

/// One name on the card: picture, the name and small line with the typed
/// words marked, and a › . Tap to open it.
class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({
    required this.suggestion,
    required this.query,
    required this.onTap,
  });

  final SearchSuggestion suggestion;
  final String query;
  final ValueChanged<SearchSuggestion> onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = suggestion;
    return InkWell(
      onTap: () => onTap(s),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 9, 10, 9),
        child: Row(
          children: [
            SizedBox(width: 36, height: 36, child: Center(child: s.leading)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  HighlightText(
                    s.title,
                    query: query,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                  if (s.subtitle != null && s.subtitle!.isNotEmpty)
                    HighlightText(
                      s.subtitle!,
                      query: query,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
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
    this.suggestions = const [],
    this.noMatchHint,
  });

  final bool open;

  /// Under "Nothing matches …" on the floating card.
  final String? noMatchHint;

  /// The names matching the words so far, shown on the floating card.
  final List<SearchSuggestion> suggestions;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback onClose;
  final Widget child;
  final double maxWidth;

  /// How far the page moves down while the box is open.
  static const boxSpace = 66.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => _stack(context, constraints.maxHeight),
    );
  }

  Widget _stack(BuildContext context, double height) {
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
                  suggestions: suggestions,
                  noMatchHint: noMatchHint,
                  // Under the box, leaving a little page below the card
                  maxPanelHeight: (height - 10 - 48 - 8 - 16).clamp(
                    120.0,
                    420.0,
                  ),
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
