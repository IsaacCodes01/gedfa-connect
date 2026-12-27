import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/utils/picture_out.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/core/widgets/slide_up_sheet.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture_lists.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/list_dropdowns.dart';
import 'package:gedfa_connect/features/match_reports/domain/season_stats.dart';
import 'package:gedfa_connect/features/match_reports/domain/stats_picture.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/stats_picture_view.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/stats_ranking.dart';
import 'package:google_fonts/google_fonts.dart';

/// "Share a picture" (HT8), from the Season stats page: Matchday facts or
/// General stats, of what the page's filters show.
Future<void> showStatsPictures(
  BuildContext context, {
  required SeasonStats stats,
  required StatSide side,
  required StatComp comp,
}) => showSlideUpSheet<void>(
  context,
  builder: (_) => _SharePicture(stats: stats, side: side, comp: comp),
);

class _SharePicture extends ConsumerStatefulWidget {
  const _SharePicture({
    required this.stats,
    required this.side,
    required this.comp,
  });

  final SeasonStats stats;
  final StatSide side;
  final StatComp comp;

  @override
  ConsumerState<_SharePicture> createState() => _SharePictureState();
}

class _SharePictureState extends ConsumerState<_SharePicture> {
  final _drawing = GlobalKey();
  final _shareButton = GlobalKey();

  /// The matchdays there is something to say about, the newest first.
  late final List<MatchdayChoice> _days = StatsPicture.matchdayPart(
    widget.stats,
    widget.comp,
  ).$1.matchdays;
  late int? _round = _days.firstOrNull?.round;

  /// Only cup matches so far: no matchday to choose.
  late var _general = _days.isEmpty;

  /// The PNG, made as soon as the picture shows: a browser only shares
  /// right after the tap, so there is no time to make it then.
  Uint8List? _png;
  var _making = 0;
  var _busy = false;
  String? _said;
  var _failed = false;

  late StatsPicture _picture = _compose();

  StatsPicture _compose() {
    final season = Season.label(Season.current);
    return _general
        ? StatsPicture.general(
            widget.stats,
            side: widget.side,
            comp: widget.comp,
            season: season,
          )
        : StatsPicture.matchday(
            widget.stats,
            round: _round!,
            side: widget.side,
            comp: widget.comp,
            season: season,
          );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _make());
  }

  void _change(VoidCallback change) {
    setState(() {
      change();
      _picture = _compose();
      _png = null;
      _said = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _make());
  }

  Future<void> _make() async {
    if (!mounted) return;
    final mine = ++_making;
    try {
      // The letters and the logos first, or the picture is made without them
      await GoogleFonts.pendingFonts();
      if (!mounted) return;
      Object? missing;
      await Future.wait([
        for (final logo in [StatsPictureView.logo, StatsPictureView.signature])
          precacheImage(logo, context, onError: (e, _) => missing = e),
      ]);
      if (missing case final e?) throw StateError('$e');
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || mine != _making) return;
      final box =
          _drawing.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await box.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (!mounted || mine != _making) return;
      setState(() => _png = data!.buffer.asUint8List());
    } catch (_) {
      if (mounted && mine == _making) {
        _say('The picture could not be made. Close this and try again.', true);
      }
    }
  }

  void _say(String? words, [bool failed = false]) => setState(() {
    _said = words;
    _failed = failed;
  });

  Future<void> _send(
    Future<bool> Function() send, {
    String? done,
    required String failed,
  }) async {
    setState(() {
      _busy = true;
      _said = null;
    });
    try {
      final sent = await send();
      if (mounted) _say(sent ? done : null);
    } catch (_) {
      if (mounted) _say(failed, true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final out = ref.watch(pictureOutProvider);
    final png = _busy ? null : _png;
    final canShare = out.canShare;

    final download = OneLine(
      Text(_png == null && _said == null ? 'Making it…' : 'Download PNG'),
    );
    void save() => _send(
      () => out.save(png!, _picture.fileName),
      done: 'Saved. Look in your downloads.',
      failed: 'It could not be saved. Please try again.',
    );
    void share() {
      final box = _shareButton.currentContext?.findRenderObject() as RenderBox?;
      _send(
        () => out.share(
          png!,
          _picture.fileName,
          from: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
        ),
        failed: 'It could not be shared. Use Download PNG instead.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Share a picture',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        Text(
          '${widget.side.fullLabel} · '
          '${widget.comp == StatComp.all ? 'All competitions' : widget.comp.label}'
          '. It follows the filters on the page',
          style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 11),
        if (_days.isNotEmpty)
          StatsSwitch(
            onSheet: true,
            left: 'Matchday facts',
            right: 'General stats',
            onRight: _general,
            onChanged: (general) {
              if (general != _general) _change(() => _general = general);
            },
          ),
        if (!_general) ...[
          const SizedBox(height: 10),
          _MatchdayField(
            days: _days,
            round: _round!,
            onChanged: (r) => _change(() => _round = r),
          ),
        ],
        const SizedBox(height: 12),
        Center(
          child: Container(
            width: 212,
            height: 265,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(10)),
            child: Semantics(
              label:
                  'Picture: ${_picture.titleLines.join(' ')}, '
                  '${_picture.competition}, ${_picture.side}',
              excludeSemantics: true,
              child: FittedBox(
                child: RepaintBoundary(
                  key: _drawing,
                  child: StatsPictureView(_picture),
                ),
              ),
            ),
          ),
        ),
        if (_picture.missing > 0) ...[
          const SizedBox(height: 12),
          _Note(
            _picture.missing == 1
                ? "1 match of this matchday isn't counted: it wasn't played "
                      'yet, or its report is not approved.'
                : "${_picture.missing} matches of this matchday aren't "
                      "counted: they weren't played yet, or their reports "
                      'are not approved.',
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: canShare
                  ? FilledButton.tonalIcon(
                      key: const ValueKey('downloadPicture'),
                      onPressed: png == null ? null : save,
                      icon: const Icon(Icons.download_rounded, size: 20),
                      label: download,
                    )
                  : FilledButton.icon(
                      key: const ValueKey('downloadPicture'),
                      onPressed: png == null ? null : save,
                      icon: const Icon(Icons.download_rounded, size: 20),
                      label: download,
                    ),
            ),
            if (canShare) ...[
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  key: _shareButton,
                  onPressed: png == null ? null : share,
                  icon: const Icon(Icons.share_rounded, size: 20),
                  label: const OneLine(Text('Share')),
                ),
              ),
            ],
          ],
        ),
        if (_said case final words?)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Semantics(
              liveRegion: true,
              child: Text(
                words,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: (_failed ? AccentTone.red : AccentTone.green)
                      .foreground(dark),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The picture would be shared with a match missing: say so first.
class _Note extends StatelessWidget {
  const _Note(this.words);

  final String words;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = AccentTone.gold.foreground(dark);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AccentTone.gold.background(dark),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.info_rounded, size: 20, color: ink),
          const SizedBox(width: 10),
          Expanded(
            child: Text(words, style: TextStyle(fontSize: 12.5, color: ink)),
          ),
        ],
      ),
    );
  }
}

/// "Matchday / Matchday 6 · Sat 12 Dec ▾"
class _MatchdayField extends StatelessWidget {
  const _MatchdayField({
    required this.days,
    required this.round,
    required this.onChanged,
  });

  final List<MatchdayChoice> days;
  final int round;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final chosen = days.firstWhere((d) => d.round == round);
    return MenuAnchor(
      style: dropdownMenuStyle(context, maxHeight: 330),
      alignmentOffset: const Offset(0, 6),
      menuChildren: [
        for (final d in days)
          DropdownMenuLine(
            key: ValueKey('picture-matchday-${d.round}'),
            on: d.round == round,
            title: 'Matchday ${d.round}',
            line: d.dates,
            onPressed: () => onChanged(d.round),
          ),
      ],
      builder: (context, menu, _) => Semantics(
        button: true,
        expanded: menu.isOpen,
        label: 'Matchday $round, ${chosen.dates}. Change',
        excludeSemantics: true,
        child: Material(
          color: scheme.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              width: 1.5,
              color: dark ? AppColors.darkBorder : AppColors.border,
            ),
          ),
          child: InkWell(
            key: const ValueKey('pictureMatchday'),
            onTap: () => menu.isOpen ? menu.close() : menu.open(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Matchday',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          'Matchday $round · ${chosen.dates}',
                          style: const TextStyle(fontSize: 14.5),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.expand_more_rounded),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
