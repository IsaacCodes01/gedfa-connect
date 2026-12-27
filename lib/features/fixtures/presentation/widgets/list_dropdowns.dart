import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/widgets/empty_art.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture_lists.dart';

/// The two pills under Division | Juvenile on Fixtures (MT-f, mockup MT4b
/// and MT4d), for the FA and for teams: the list ("Coming up 12 ▾":
/// Coming up, Results, Postponed and cancelled) and the matchday ("All
/// matchdays ▾"). A chosen matchday turns its pill navy and adds "✕ Show
/// all matchdays" under them.
class FixtureListDropdowns extends StatelessWidget {
  const FixtureListDropdowns({
    super.key,
    required this.list,
    required this.counts,
    required this.onList,
    required this.matchdays,
    required this.round,
    required this.onRound,
  });

  final FixtureList list;

  /// How many matches each list has.
  final Map<FixtureList, int> counts;
  final ValueChanged<FixtureList> onList;
  final List<MatchdayChoice> matchdays;

  /// The chosen matchday; null = all.
  final int? round;
  final ValueChanged<int?> onRound;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final round = this.round;

    final listMenu = MenuAnchor(
      style: dropdownMenuStyle(context),
      alignmentOffset: const Offset(0, 6),
      menuChildren: [
        for (final l in FixtureList.values)
          DropdownMenuLine(
            key: ValueKey('list-${l.name}'),
            on: l == list,
            leading: MenuSquare(
              colour: switch (l) {
                FixtureList.coming => AppColors.deepBlue,
                FixtureList.results => AppColors.greenInk,
                FixtureList.off => AppColors.ghanaRed,
              },
              child: Icon(
                switch (l) {
                  FixtureList.coming => Icons.event_available_rounded,
                  FixtureList.results => Icons.scoreboard_rounded,
                  FixtureList.off => Icons.event_busy_rounded,
                },
                size: 18,
                color: Colors.white,
              ),
            ),
            title: l.label,
            line: l.line,
            count: counts[l] ?? 0,
            onPressed: () => onList(l),
          ),
      ],
      builder: (context, menu, _) => DropdownPill(
        key: const ValueKey('listPill'),
        open: menu.isOpen,
        onTap: () => menu.isOpen ? menu.close() : menu.open(),
        fill: scheme.surface,
        ink: scheme.primary,
        line: scheme.primary,
        semantics: 'List: ${list.label}, ${counts[list] ?? 0}. Change list',
        children: [
          Flexible(
            child: Text(
              list.short,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: scheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(
              color: dark ? AppColors.darkNavPill : AppColors.navPill,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              '${counts[list] ?? 0}',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: scheme.primary,
              ),
            ),
          ),
        ],
      ),
    );

    final set = round != null;
    final (mdFill, mdInk, mdLine) = set
        ? (dark
              ? (AppColors.ghanaGold, AppColors.navy, AppColors.ghanaGold)
              : (AppColors.navy, Colors.white, AppColors.navy))
        : (
            scheme.surface,
            scheme.onSurface,
            dark ? AppColors.darkCardBorder : AppColors.cardBorder,
          );
    final matchdayMenu = MenuAnchor(
      style: dropdownMenuStyle(context, maxHeight: 330),
      alignmentOffset: const Offset(0, 6),
      menuChildren: [
        DropdownMenuLine(
          key: const ValueKey('matchday-all'),
          on: !set,
          leading: MenuSquare(
            colour: menuSquareGrey(dark),
            child: Icon(
              Icons.select_all_rounded,
              size: 18,
              color: scheme.onSurface,
            ),
          ),
          title: 'All matchdays',
          line: 'The whole season',
          onPressed: () => onRound(null),
        ),
        for (final m in matchdays)
          DropdownMenuLine(
            key: ValueKey('matchday-${m.round}'),
            on: m.round == round,
            leading: MenuSquare(
              colour: switch (m.state) {
                MatchdayState.played =>
                  dark ? AppColors.darkApprovedBg : AppColors.approvedBg,
                MatchdayState.next => AppColors.deepBlue,
                MatchdayState.later => menuSquareGrey(dark),
              },
              child: Text(
                '${m.round}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: switch (m.state) {
                    MatchdayState.played =>
                      dark ? AppColors.darkApprovedText : AppColors.greenInk,
                    MatchdayState.next => Colors.white,
                    MatchdayState.later => scheme.onSurface,
                  },
                ),
              ),
            ),
            title: 'Matchday ${m.round}',
            line: [
              m.dates,
              if (m.state == MatchdayState.played) 'played',
              if (m.state == MatchdayState.next) 'next',
            ].join(' · '),
            onPressed: () => onRound(m.round),
          ),
      ],
      builder: (context, menu, _) => DropdownPill(
        key: const ValueKey('matchdayPill'),
        open: menu.isOpen,
        onTap: () => menu.isOpen ? menu.close() : menu.open(),
        fill: mdFill,
        ink: mdInk,
        line: mdLine,
        semantics: '${set ? 'Matchday $round' : 'All matchdays'}. Change',
        children: [
          Flexible(
            child: Text(
              set ? 'Matchday $round' : 'All matchdays',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: mdInk,
              ),
            ),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: listMenu),
            const SizedBox(width: 8),
            Expanded(child: matchdayMenu),
          ],
        ),
        if (set)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              onPressed: () => onRound(null),
              icon: const Icon(Icons.close_rounded, size: 15),
              // The size on the words: a button's own text style would
              // drop the app's font
              label: const Text(
                'Show all matchdays',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
            ),
          ),
      ],
    );
  }
}

/// Every dropdown menu is this wide (S11f: the list menu matches the
/// matchday one, on the FA's, the teams' and the referee's Fixtures).
const dropdownMenuWidth = 260.0;

/// One line of a menu: the menu's width less its 6 px padding each side.
const _menuLineWidth = dropdownMenuWidth - 12;

/// The look of every Fixtures dropdown menu (MT-f; S11d's too).
MenuStyle dropdownMenuStyle(BuildContext context, {double? maxHeight}) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return MenuStyle(
    backgroundColor: WidgetStatePropertyAll(
      Theme.of(context).colorScheme.surface,
    ),
    elevation: const WidgetStatePropertyAll(10),
    shadowColor: const WidgetStatePropertyAll(AppColors.deepShadow),
    padding: const WidgetStatePropertyAll(EdgeInsets.all(6)),
    // S11f: a fixed width, so no line can push the menu wider (and get
    // cut at the screen's edge)
    minimumSize: const WidgetStatePropertyAll(Size(dropdownMenuWidth, 0)),
    maximumSize: WidgetStatePropertyAll(
      Size(dropdownMenuWidth, maxHeight ?? double.infinity),
    ),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: dark ? AppColors.darkCardBorder : AppColors.cardBorder,
        ),
      ),
    ),
  );
}

/// The grey number square of a matchday still to come.
Color menuSquareGrey(bool dark) => dark ? AppColors.darkTrack : AppColors.track;

/// A round pill with an arrow that turns when its menu is open (MT-f;
/// S11d's dropdowns too).
class DropdownPill extends StatelessWidget {
  const DropdownPill({
    super.key,
    required this.open,
    required this.onTap,
    required this.fill,
    required this.ink,
    required this.line,
    required this.semantics,
    required this.children,
  });

  final bool open;
  final VoidCallback onTap;
  final Color fill;
  final Color ink;
  final Color line;
  final String semantics;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      expanded: open,
      label: semantics,
      excludeSemantics: true,
      child: Material(
        color: fill,
        shape: StadiumBorder(side: BorderSide(color: line, width: 1.5)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 8, 0),
              child: Row(
                children: [
                  Expanded(child: Row(children: children)),
                  AnimatedRotation(
                    turns: open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      Icons.expand_more_rounded,
                      size: 19,
                      color: ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MenuSquare extends StatelessWidget {
  const MenuSquare({super.key, required this.colour, required this.child});

  final Color colour;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: 32,
    height: 32,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: colour,
      borderRadius: BorderRadius.circular(10),
    ),
    child: child,
  );
}

/// One line of a dropdown: a square, the name over a short line, a count
/// (or a tick when it is the chosen line and has no count).
class DropdownMenuLine extends StatelessWidget {
  const DropdownMenuLine({
    super.key,
    required this.on,
    required this.title,
    required this.onPressed,
    this.leading,
    this.line,
    this.count,
    this.aside,
  });

  final bool on;
  final Widget? leading;
  final String title;
  final String? line;
  final int? count;

  /// Small words at the right, instead of a number: "12 players"
  final String? aside;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final count = this.count;
    return MenuItemButton(
      onPressed: onPressed,
      // S11f: the name and its grey line wrap inside the line instead of
      // running under the count
      overflowAxis: Axis.vertical,
      style: MenuItemButton.styleFrom(
        backgroundColor: on
            ? (dark ? AppColors.darkNavPill : AppColors.navPill)
            : null,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        minimumSize: const Size(_menuLineWidth, 52),
        maximumSize: const Size(_menuLineWidth, double.infinity),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      leadingIcon: leading,
      trailingIcon: aside != null
          ? Text(
              aside!,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            )
          : count == null
          ? (on
                ? Icon(Icons.check_rounded, size: 18, color: scheme.primary)
                : null)
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
              decoration: BoxDecoration(
                color: menuSquareGrey(dark),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                '$count',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
      child: Padding(
        padding: const EdgeInsets.only(left: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: on ? scheme.primary : scheme.onSurface,
              ),
            ),
            if (line case final line?)
              Text(
                line,
                style: TextStyle(
                  fontSize: 10.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A list with nothing in it for this matchday (MT4b): the picture with a
/// calendar note, or a tick when nothing is postponed.
/// A small grey title between the lines of a dropdown ("MY PLACE", S11d).
class DropdownGroupTitle extends StatelessWidget {
  const DropdownGroupTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 8, 10, 2),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.6,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

class ListEmptyArt extends StatelessWidget {
  const ListEmptyArt({
    super.key,
    required this.title,
    required this.message,
    this.allGood = false,
  });

  final String title;
  final String message;

  /// Nothing postponed: a calendar with a tick.
  final bool allGood;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: EmptyArt(
      icon: allGood ? Icons.event_available_rounded : Icons.event_note_rounded,
      tick: allGood,
      title: title,
      message: message,
    ),
  );
}
