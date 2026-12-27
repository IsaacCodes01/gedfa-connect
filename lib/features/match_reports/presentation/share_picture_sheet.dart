import 'dart:async';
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
import 'package:gedfa_connect/features/match_reports/presentation/widgets/stats_ground.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/stats_picture_view.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';
import 'package:google_fonts/google_fonts.dart';

/// "Share a picture" (HT8; Season Stats 2, C), from the Season stats page:
/// the ranking on the page, General stats, Matchday facts or the coming
/// fixtures, as a post or a story. It opens on what the page shows.
Future<void> showStatsPictures(
  BuildContext context, {
  required SeasonStats stats,
  required StatSide side,
  required StatComp comp,
  required StatCategory category,
  required bool teams,
  required List<Player> players,
}) => _show(
  context,
  _SharePicture(
    stats: stats,
    side: side,
    comp: comp,
    category: category,
    teams: teams,
    players: players,
  ),
);

/// A club's own pictures, from My team: only its own numbers (Isaac, 27
/// Dec 2026). [by] is how its players are sorted on the page: it opens on
/// that list. [players] are the club's own, for the photo of the first.
Future<void> showTeamPictures(
  BuildContext context, {
  required SeasonStats stats,
  required TeamSeason team,
  required StatSide side,
  required StatComp comp,
  required StatCategory by,
  required List<Player> players,
}) => _show(
  context,
  _SharePicture(
    stats: stats,
    side: side,
    comp: comp,
    category: by,
    teams: false,
    players: players,
    team: team,
  ),
);

/// A line of the "Picture" list; the stat only for a club's own lists.
typedef _Choice = (PictureKind, StatCategory?);

Future<void> _show(BuildContext context, _SharePicture sheet) =>
    showSlideUpSheet<void>(context, builder: (_) => sheet);

class _SharePicture extends ConsumerStatefulWidget {
  const _SharePicture({
    required this.stats,
    required this.side,
    required this.comp,
    required this.category,
    required this.teams,
    required this.players,
    this.team,
  });

  final SeasonStats stats;
  final StatSide side;
  final StatComp comp;
  final StatCategory category;
  final bool teams;
  final List<Player> players;

  /// Only this club's own pictures.
  final TeamSeason? team;

  @override
  ConsumerState<_SharePicture> createState() => _SharePictureState();
}

class _SharePictureState extends ConsumerState<_SharePicture> {
  final _drawing = GlobalKey();
  final _shareButton = GlobalKey();

  /// How many names each of the club's own lists has.
  late final _ownLists = switch (widget.team) {
    final team? => Map.fromEntries([
      for (final (c, n) in StatsPicture.ownLists(widget.stats, team.side.id))
        MapEntry(c, n),
    ]),
    null => const <StatCategory, int>{},
  };
  late final List<_Choice> _choices = switch (widget.team) {
    final team? => [
      (PictureKind.ourSeason, null),
      if (team.players().isNotEmpty) (PictureKind.ourPlayers, null),
      for (final c in _ownLists.keys) (PictureKind.ourList, c),
    ],
    null => [
      for (final k in StatsPicture.kindsFor(
        widget.stats,
        category: widget.category,
        comp: widget.comp,
        teams: widget.teams,
      ))
        (k, null),
    ],
  };

  /// A club: the stat its page is sorted by, when it has a list.
  late _Choice _choice = _ownLists.containsKey(widget.category)
      ? (PictureKind.ourList, widget.category)
      : _choices.first;
  PictureKind get _kind => _choice.$1;
  StatCategory get _category => _choice.$2 ?? widget.category;
  late final _part = StatsPicture.matchdayPart(widget.stats, widget.comp).$1;

  /// Played matchdays, the newest first; coming ones, the next first.
  late final List<MatchdayChoice> _played = _part.matchdays;
  late final List<MatchdayChoice> _coming = _part.comingMatchdays;
  late int? _playedRound = _played.firstOrNull?.round;
  late int? _comingRound = _coming.firstOrNull?.round;

  var _size = PictureSize.post;
  var _all = false;

  late List<StatsPicture> _pictures = _compose();

  /// The one that shows (and is being drawn).
  var _page = 0;

  /// The PNGs, made as soon as the picture shows: a browser only shares
  /// right after the tap, so there is no time to make them then.
  List<PictureFile>? _files;
  var _making = 0;
  var _makingFailed = false;

  /// The photos and logos of the pictures. No picture is made before the
  /// real ones are here, unless the person chooses the crest instead.
  final _held = <_HeldImage>[];
  Timer? _slowTimer;

  /// It takes long: how many are still on their way is told.
  var _slow = false;

  /// The links that couldn't load.
  var _lost = <String>{};

  /// The links the person chose to leave out.
  final _without = <String>{};
  var _busy = false;
  String? _said;
  var _failed = false;

  bool get _isList =>
      _kind == PictureKind.players ||
      _kind == PictureKind.teams ||
      _kind == PictureKind.ourList;

  List<StatsPicture> _compose() {
    final season = Season.label(Season.current);
    final (stats, side, comp) = (widget.stats, widget.side, widget.comp);
    return switch (_kind) {
      PictureKind.players ||
      PictureKind.teams ||
      PictureKind.ourList => StatsPicture.list(
        stats,
        category: _category,
        own: widget.team?.side.id,
        teams: _kind == PictureKind.teams,
        side: side,
        comp: comp,
        season: season,
        size: _size,
        all: _all,
      ),
      PictureKind.general => [
        StatsPicture.general(
          stats,
          side: side,
          comp: comp,
          season: season,
          size: _size,
        ),
      ],
      PictureKind.facts => [
        StatsPicture.matchday(
          stats,
          round: _playedRound!,
          side: side,
          comp: comp,
          season: season,
          size: _size,
        ),
      ],
      PictureKind.ourSeason => [
        StatsPicture.ourSeason(
          widget.team!,
          side: side,
          comp: comp,
          season: season,
          size: _size,
        ),
      ],
      PictureKind.ourPlayers => StatsPicture.ourPlayers(
        widget.team!,
        side: side,
        comp: comp,
        season: season,
        by: widget.category,
        size: _size,
      ),
      PictureKind.fixtures => StatsPicture.fixtures(
        stats,
        round: _comingRound!,
        side: side,
        comp: comp,
        season: season,
        size: _size,
      ),
    };
  }

  /// The first place's photo, when this picture may show one.
  String? _photoOf(StatsPicture p) {
    if (p.content case ListContent(leader: true, :final rows)) {
      final id = rows.first.playerId;
      final link = photoForPicture(
        widget.players.where((q) => q.id == id).firstOrNull,
        widget.side,
      );
      return _without.contains(link) ? null : link;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _make());
  }

  @override
  void dispose() {
    _letGo();
    super.dispose();
  }

  void _letGo() {
    _slowTimer?.cancel();
    for (final h in _held) {
      h.dispose();
    }
    _held.clear();
  }

  /// Asks for the missing ones again.
  void _again() {
    for (final h in _held) {
      if (!h.here) unawaited(NetworkImage(h.url).evict());
    }
    _make();
  }

  /// The team's crest instead of a photo, its letters instead of a logo.
  void _leaveOut() {
    _without.addAll(_lost);
    _make();
  }

  void _change(VoidCallback change) {
    setState(() {
      change();
      _pictures = _compose();
      _page = 0;
      _files = null;
      _said = null;
      _makingFailed = false;
      _slow = false;
      _lost = {};
      // Whatever was being made is of the old choice
      _making++;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _make());
  }

  Future<void> _make() async {
    if (!mounted) return;
    final mine = ++_making;
    bool old() => !mounted || mine != _making;
    _letGo();
    if (_makingFailed || _slow || _lost.isNotEmpty) {
      setState(() {
        _makingFailed = false;
        _slow = false;
        _lost = {};
        _files = null;
      });
    }
    try {
      // The letters and the logos first, or the picture is made without them
      await GoogleFonts.pendingFonts();
      if (!mounted || old()) return;
      Object? missing;
      for (final url in {
        for (final p in _pictures)
          ...StatsPictureView.linksOf(p, photo: _photoOf(p)),
      }) {
        if (!_without.contains(url)) _held.add(_HeldImage(url));
      }
      _slowTimer = Timer(_slowAfter, () {
        if (!old()) setState(() => _slow = true);
      });
      await Future.wait([
        for (final logo in [StatsPictureView.logo, StatsPictureView.signature])
          precacheImage(logo, context, onError: (e, _) => missing = e),
        for (final h in _held)
          h.settled.then((_) {
            // One less to wait for
            if (!old() && _slow) setState(() {});
          }),
      ]);
      if (old()) return;
      _slowTimer?.cancel();
      if (missing case final e?) throw StateError('$e');
      final lost = {
        for (final h in _held)
          if (!h.here) h.url,
      };
      if (_slow || lost.isNotEmpty) {
        setState(() {
          _slow = false;
          _lost = lost;
        });
      }
      if (lost.isNotEmpty) return;

      final files = <PictureFile>[];
      for (var i = 0; i < _pictures.length; i++) {
        setState(() => _page = i);
        await WidgetsBinding.instance.endOfFrame;
        if (old()) return;
        final box =
            _drawing.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await box.toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        if (old()) return;
        files.add((
          png: data!.buffer.asUint8List(),
          name: _pictures[i].fileName,
        ));
      }
      setState(() {
        _page = 0;
        _files = files;
      });
      _letGo();
    } catch (_) {
      if (!old()) {
        _slowTimer?.cancel();
        setState(() {
          _page = 0;
          _slow = false;
          _makingFailed = true;
        });
      }
    }
  }

  void _say(String? words, [bool failed = false]) => setState(() {
    _said = words;
    _failed = failed;
  });

  Future<void> _send(
    Future<String?> Function() send, {
    required String failed,
  }) async {
    setState(() {
      _busy = true;
      _said = null;
    });
    try {
      final words = await send();
      if (mounted) _say(words);
    } catch (_) {
      if (mounted) _say(failed, true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Set<String> get _photos => {for (final p in _pictures) ?_photoOf(p)};

  /// "1 photo", "2 logos", "3 photos and logos"
  String _count(Set<String> links) {
    final n = links.length;
    final photos = links.where(_photos.contains).length;
    return switch (photos) {
      0 => n == 1 ? '1 logo' : '$n logos',
      _ when photos == n => n == 1 ? '1 photo' : '$n photos',
      _ => '$n photos and logos',
    };
  }

  Widget? _icon(_Choice choice) {
    final scheme = Theme.of(context).colorScheme;
    return switch (choice) {
      (PictureKind.ourSeason, _) => Icon(
        Icons.leaderboard_rounded,
        size: 21,
        color: scheme.primary,
      ),
      (PictureKind.ourPlayers, _) => Icon(
        Icons.groups_rounded,
        size: 21,
        color: scheme.primary,
      ),
      (PictureKind.ourList, final c?) => SizedBox(
        width: 21,
        child: Center(
          child: StatIcon(
            c,
            color: c == StatCategory.cleanSheets
                ? scheme.primary
                : scheme.onSurface,
          ),
        ),
      ),
      _ => null,
    };
  }

  String _name(_Choice choice) => switch (choice.$1) {
    PictureKind.players =>
      '${widget.category.label}, '
          '${widget.category == StatCategory.cleanSheets ? 'goalkeepers' : 'players'}',
    PictureKind.teams => '${widget.category.label}, teams',
    PictureKind.general => 'General stats',
    PictureKind.facts => 'Matchday facts',
    PictureKind.fixtures => 'Coming fixtures',
    PictureKind.ourSeason => 'Our season',
    PictureKind.ourPlayers => 'Our players',
    PictureKind.ourList => choice.$2!.label,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final out = ref.watch(pictureOutProvider);
    final files = _busy ? null : _files;
    final canShare = out.canShare;
    final many = _pictures.length;

    void save() => _send(() async {
      for (final (i, f) in files!.indexed) {
        // A browser drops downloads that come all at once
        if (i > 0) {
          await Future<void>.delayed(const Duration(milliseconds: 400));
        }
        if (await out.save(f)) continue;
        return i == 0 ? null : 'Saved $i of $many. Look in your downloads.';
      }
      return 'Saved. Look in your downloads.';
    }, failed: 'It could not be saved. Please try again.');
    void share() {
      final box = _shareButton.currentContext?.findRenderObject() as RenderBox?;
      _send(() async {
        await out.share(
          files!,
          from: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
        );
        return null;
      }, failed: 'It could not be shared. Use Download instead.');
    }

    final missing = _pictures[_page].missing;
    final waiting = {
      for (final h in _held)
        if (!h.isSettled) h.url,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Share a picture',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        Text(
          '${widget.side.fullLabel} · ${widget.comp.fullLabel}. '
          'It follows the filters on the page',
          style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 11),
        _Field<_Choice>(
          key: const ValueKey('pictureKind'),
          name: 'Picture',
          value: _choice,
          choices: [for (final c in _choices) (c, _name(c), null)],
          keyOf: (c) => switch (c.$2) {
            final stat? => 'picture-our-${stat.name}',
            null => 'picture-${c.$1.name}',
          },
          iconOf: widget.team == null ? null : _icon,
          asideOf: (c) => switch (_ownLists[c.$2]) {
            final n? => n == 1 ? '1 player' : '$n players',
            null => null,
          },
          onChanged: (c) => _change(() => _choice = c),
        ),
        if (_kind == PictureKind.facts || _kind == PictureKind.fixtures) ...[
          const SizedBox(height: 9),
          _Field<int>(
            key: const ValueKey('pictureMatchday'),
            name: 'Matchday',
            value: _kind == PictureKind.facts ? _playedRound! : _comingRound!,
            choices: [
              for (final d in _kind == PictureKind.facts ? _played : _coming)
                (d.round, 'Matchday ${d.round}', d.dates),
            ],
            keyOf: (r) => 'picture-matchday-$r',
            onChanged: (r) => _change(
              () => _kind == PictureKind.facts
                  ? _playedRound = r
                  : _comingRound = r,
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 150, child: _preview(context)),
            const SizedBox(width: 14),
            Expanded(child: _options()),
          ],
        ),
        if (_makingFailed)
          _Box(
            tone: AccentTone.red,
            icon: Icons.error_rounded,
            words:
                'The picture could not be made. Check your internet and try '
                'again.',
            onAgain: _make,
          ),
        if (_slow && waiting.isNotEmpty)
          _Box(
            tone: AccentTone.gold,
            icon: Icons.hourglass_top_rounded,
            words:
                '${_count(waiting)} ${waiting.length == 1 ? 'is' : 'are'} '
                'still loading. The picture is made when '
                '${waiting.length == 1 ? 'it is' : 'they are'} here.',
            choices: [('Try again', _again)],
          ),
        if (_lost.isNotEmpty)
          _Box(
            tone: AccentTone.gold,
            icon: Icons.image_rounded,
            words: "${_count(_lost)} couldn't load.",
            choices: [
              ('Try again', _again),
              (
                _lost.every(_photos.contains)
                    ? 'Use the crest instead'
                    : _lost.any(_photos.contains)
                    ? 'Use the crest or letters instead'
                    : "Use the team's letters instead",
                _leaveOut,
              ),
            ],
          ),
        if (missing > 0)
          _Box(
            tone: AccentTone.gold,
            icon: Icons.info_rounded,
            words: missing == 1
                ? "1 match of this matchday isn't counted: it wasn't played "
                      'yet, or its report is not approved.'
                : "$missing matches of this matchday aren't counted: they "
                      "weren't played yet, or their reports are not approved.",
          ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: canShare
                  ? FilledButton.tonalIcon(
                      key: const ValueKey('downloadPicture'),
                      onPressed: files == null ? null : save,
                      icon: const Icon(Icons.download_rounded, size: 20),
                      label: const OneLine(Text('Download')),
                    )
                  : FilledButton.icon(
                      key: const ValueKey('downloadPicture'),
                      onPressed: files == null ? null : save,
                      icon: const Icon(Icons.download_rounded, size: 20),
                      label: OneLine(
                        Text(
                          many == 1
                              ? 'Download PNG'
                              : 'Download $many pictures',
                        ),
                      ),
                    ),
            ),
            if (canShare) ...[
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  key: _shareButton,
                  onPressed: files == null ? null : share,
                  icon: const Icon(Icons.share_rounded, size: 20),
                  label: OneLine(
                    Text(many == 1 ? 'Share' : 'Share $many pictures'),
                  ),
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

  /// The real picture, small. While it is being made something lies over
  /// it: with many, each one is drawn in turn.
  Widget _preview(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final p = _pictures[_page];
    final width = _size == PictureSize.post ? 150.0 : 112.0;
    return Column(
      children: [
        Container(
          width: width,
          height: width * _size.height / _size.width,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Semantics(
                label:
                    'Picture: ${p.titleLines.join(' ')}, '
                    '${p.category}, ${p.competition}, ${p.side}'
                    '${p.pages > 1 ? ', ${p.page} of ${p.pages}' : ''}',
                excludeSemantics: true,
                child: FittedBox(
                  child: RepaintBoundary(
                    key: _drawing,
                    child: StatsPictureView(
                      // Try again asks for the logos again
                      key: ValueKey('attempt-$_making'),
                      p,
                      photo: _photoOf(p),
                      without: {..._without},
                    ),
                  ),
                ),
              ),
              if (_files == null)
                Container(
                  color: dark ? AppColors.darkTrack : AppColors.track,
                  padding: const EdgeInsets.all(10),
                  alignment: Alignment.center,
                  child: Text(
                    _makingFailed
                        ? 'No preview'
                        : _lost.isNotEmpty
                        ? 'No picture yet'
                        : _slow
                        ? (_held.any(
                                (h) => !h.isSettled && _photos.contains(h.url),
                              )
                              ? 'Waiting for the photo…'
                              : 'Waiting for the logo…')
                        : 'Making your picture…',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (_pictures.length > 1) ...[
          const SizedBox(height: 7),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _turn(Icons.chevron_left_rounded, 'Previous picture', -1),
              Flexible(
                child: Text(
                  '${_files == null ? 1 : _page + 1} of ${_pictures.length}',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              _turn(Icons.chevron_right_rounded, 'Next picture', 1),
            ],
          ),
        ],
      ],
    );
  }

  Widget _turn(IconData icon, String tip, int by) => IconButton(
    tooltip: tip,
    icon: Icon(icon),
    onPressed: _files == null
        ? null
        : () => setState(() => _page = (_page + by) % _pictures.length),
  );

  Widget _options() {
    final n = _isList
        ? StatsPicture.listLength(
            widget.stats,
            category: _category,
            teams: _kind == PictureKind.teams,
            size: _size,
            own: widget.team?.side.id,
          )
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _OptionTitle('Size'),
        for (final s in PictureSize.values)
          _Option(
            title: s.label,
            line: '${s.width.toInt()} × ${s.height.toInt()}',
            on: s == _size,
            onTap: () => _change(() => _size = s),
          ),
        if (n != null && n.pages > 1) ...[
          const SizedBox(height: 4),
          _OptionTitle(_kind == PictureKind.teams ? 'Teams' : 'Names'),
          _Option(
            title: 'Top ${n.first}',
            line: '1 picture',
            on: !_all,
            onTap: () => _change(() => _all = false),
          ),
          _Option(
            title: 'All ${n.all}',
            line: '${n.pages} pictures',
            on: _all,
            onTap: () => _change(() => _all = true),
          ),
        ],
      ],
    );
  }
}

class _OptionTitle extends StatelessWidget {
  const _OptionTitle(this.words);

  final String words;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 2, bottom: 5),
    child: Text(
      words,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

/// "Post / 1080 × 1350", blue when chosen.
class _Option extends StatelessWidget {
  const _Option({
    required this.title,
    required this.line,
    required this.on,
    required this.onTap,
  });

  final String title;
  final String line;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        button: true,
        selected: on,
        child: Material(
          color: on
              ? (dark ? AppColors.darkNavPill : AppColors.navPill)
              : scheme.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              width: 1.5,
              color: on
                  ? scheme.primary
                  : (dark ? AppColors.darkBorder : AppColors.border),
            ),
          ),
          child: InkWell(
            onTap: on ? null : onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OneLine(
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: on ? scheme.primary : scheme.onSurface,
                      ),
                    ),
                  ),
                  OneLine(
                    Text(
                      line,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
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

/// A note or an error, with "Try again" when that can help.
class _Box extends StatelessWidget {
  const _Box({
    required this.tone,
    required this.icon,
    required this.words,
    this.onAgain,
    this.choices = const [],
  });

  final AccentTone tone;
  final IconData icon;
  final String words;
  final VoidCallback? onAgain;

  /// What the person can choose, under the words.
  final List<(String, VoidCallback)> choices;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = tone.foreground(dark);
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tone.background(dark),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: ink),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    words,
                    style: TextStyle(fontSize: 12.5, color: ink),
                  ),
                ),
                if (choices.isNotEmpty)
                  Wrap(
                    spacing: 14,
                    children: [
                      for (final (label, onPressed) in choices)
                        TextButton(
                          onPressed: onPressed,
                          style: TextButton.styleFrom(
                            foregroundColor: ink,
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 40),
                          ),
                          child: Text(
                            label,
                            style: const TextStyle(
                              fontSize: 13,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          if (onAgain case final again?)
            TextButton(
              onPressed: again,
              style: TextButton.styleFrom(foregroundColor: ink),
              child: const Text('Try again'),
            ),
        ],
      ),
    );
  }
}

/// "Picture / Goals, players ▾", "Matchday / Matchday 6 · Sat 12 Dec ▾"
class _Field<T> extends StatelessWidget {
  const _Field({
    super.key,
    required this.name,
    required this.value,
    required this.choices,
    required this.keyOf,
    required this.onChanged,
    this.iconOf,
    this.asideOf,
  });

  final String name;
  final T value;

  /// The value, its words, and a small line under them.
  final List<(T, String, String?)> choices;
  final String Function(T) keyOf;
  final Widget? Function(T)? iconOf;

  /// Small words at the right of a line: "12 players"
  final String? Function(T)? asideOf;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final chosen = choices.firstWhere((c) => c.$1 == value);
    final words = [chosen.$2, ?chosen.$3].join(' · ');
    return MenuAnchor(
      style: dropdownMenuStyle(context, maxHeight: 330),
      alignmentOffset: const Offset(0, 6),
      menuChildren: [
        for (final (v, title, line) in choices)
          DropdownMenuLine(
            key: ValueKey(keyOf(v)),
            on: v == value,
            title: title,
            line: line,
            leading: iconOf?.call(v),
            aside: asideOf?.call(v),
            onPressed: () => onChanged(v),
          ),
      ],
      builder: (context, menu, _) => Semantics(
        button: true,
        expanded: menu.isOpen,
        label: '$name: $words. Change',
        excludeSemantics: true,
        onTap: menu.open,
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
                          name,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          words,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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

/// How long a photo may take before the sheet says it is still loading.
const _slowAfter = Duration(seconds: 12);

/// One photo or logo, loading. It is held until the pictures are made, so
/// it can't leave the phone's memory just before it is drawn.
class _HeldImage {
  _HeldImage(this.url) {
    _listener = ImageStreamListener((info, _) {
      info.dispose();
      here = true;
      _settle();
    }, onError: (_, _) => _settle());
    _stream.addListener(_listener);
  }

  final String url;
  late final _stream = NetworkImage(url).resolve(ImageConfiguration.empty);
  late final ImageStreamListener _listener;
  final _done = Completer<void>();

  /// It loaded.
  var here = false;

  /// It loaded, or it can't.
  bool get isSettled => _done.isCompleted;
  Future<void> get settled => _done.future;

  void _settle() {
    if (!_done.isCompleted) _done.complete();
  }

  void dispose() => _stream.removeListener(_listener);
}
