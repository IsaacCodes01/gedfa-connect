import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/domain/season_stats.dart';
import 'package:gedfa_connect/features/match_reports/domain/stats_picture.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_icons.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/stats_ground.dart';
import 'package:google_fonts/google_fonts.dart';

/// One picture to share (HT8), drawn at its real size, 1080 wide. The
/// header, the side and the foot are the same for all; the middle is the
/// picture's [PictureContent]. It looks the same in light and dark mode and
/// doesn't follow the phone's text size: everybody's picture is the same.
class StatsPictureView extends StatelessWidget {
  const StatsPictureView(
    this.picture, {
    super.key,
    this.photo,
    this.without = const {},
  });

  final StatsPicture picture;

  /// The first place's photo ([photoForPicture]); null: the team's crest.
  final String? photo;

  /// Logos that couldn't load, when the person chose the letters instead.
  final Set<String> without;

  static const logo = AssetImage('assets/images/gedfa_logo.png');
  static const signature = AssetImage(
    'assets/branding/powered_by_iqolabs_dark.png',
  );

  /// The pictures from the internet it needs; loaded before it is drawn.
  static Set<String> linksOf(StatsPicture p, {String? photo}) => {
    for (final side in switch (p.content) {
      BoxesContent() => const <FixtureSide>[],
      TeamContent(:final team) => [team.side],
      ListContent(:final rows) => [for (final r in rows) r.team],
      FixturesContent(:final days) => [
        for (final (_, matches) in days)
          for (final f in matches) ...[f.home, f.away],
      ],
    })
      if (side.logoUrl case final url? when url.isNotEmpty) url,
    if (p.content case ListContent(leader: true)) ?photo,
  };

  /// The real Poppins of each weight, not a regular one made thicker.
  static TextStyle _text(double size, FontWeight weight, [Color? color]) =>
      GoogleFonts.poppins(
        fontSize: size,
        fontWeight: weight,
        color: color ?? Colors.white,
        height: 1.12,
        letterSpacing: 0,
      );

  /// A story's top and foot stay free: Instagram puts its buttons there.
  static double _above(StatsPicture p) =>
      p.size == PictureSize.story ? 240 : (p.light ? 46 : 58);
  static double _below(StatsPicture p) =>
      p.size == PictureSize.story ? 250 : (p.light ? 18 : 40);

  @override
  Widget build(BuildContext context) {
    final p = picture;
    return MediaQuery.withNoTextScaling(
      child: _Without(
        links: without,
        child: SizedBox(
          width: p.size.width,
          height: p.size.height,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: p.light ? AppColors.pictureMist : null,
              gradient: p.light
                  ? null
                  : const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppColors.pictureNight,
                        AppColors.heroDark,
                        AppColors.deepBlue,
                      ],
                      stops: [0, 0.35, 1],
                    ),
            ),
            child: CustomPaint(
              painter: _Rings(light: p.light),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _side(p),
                  const _Stripe(),
                  Expanded(child: p.light ? _light(p) : _navy(p)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _navy(StatsPicture p) => Padding(
    padding: EdgeInsets.fromLTRB(46, _above(p), 50, _below(p)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _top(p),
        const SizedBox(height: 38),
        Expanded(child: _content(p)),
        const SizedBox(height: 34),
        _foot(p),
      ],
    ),
  );

  Widget _light(StatsPicture p) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        padding: EdgeInsets.only(top: _above(p)),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: AppColors.heroGradient,
            stops: [0, 0.8, 1],
          ),
          border: Border(
            bottom: BorderSide(color: AppColors.ghanaGold, width: 8),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(46, 0, 50, 0),
              child: _top(p),
            ),
            switch (p.content) {
              ListContent(:final own?) => _band(own),
              _ => const SizedBox(height: 34),
            },
          ],
        ),
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(46, 28, 50, 24),
          child: _content(p),
        ),
      ),
      Container(
        color: AppColors.heroDark,
        padding: EdgeInsets.fromLTRB(46, 18, 50, _below(p)),
        child: _foot(p),
      ),
    ],
  );

  /// Whose list it is, once, under the title.
  static Widget _band(FixtureSide team) => Container(
    margin: const EdgeInsets.only(top: 26),
    padding: const EdgeInsets.fromLTRB(46, 12, 50, 12),
    color: AppColors.pictureBand,
    child: Row(
      children: [
        _Crest(team, size: 62),
        const SizedBox(width: 20),
        Expanded(
          child: Text(
            team.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _text(38, FontWeight.w600).copyWith(letterSpacing: -0.5),
          ),
        ),
      ],
    ),
  );

  Widget _content(StatsPicture p) => switch (p.content) {
    final BoxesContent c => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, row) in c.rows.indexed) ...[
          if (i > 0) const SizedBox(height: 26),
          Expanded(child: _row(row, c.few)),
        ],
      ],
    ),
    final ListContent c => _list(c, p.size.gap),
    final FixturesContent c => _fixtures(c, p.size.gap),
    final TeamContent c => _team(c, p.size),
  };

  static Widget _foot(StatsPicture p) => Row(
    children: [
      Expanded(child: Text('GEDFA Connect', style: _text(25, FontWeight.w500))),
      if (p.pages > 1)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
          decoration: const ShapeDecoration(
            color: AppColors.ghanaGold,
            shape: StadiumBorder(),
          ),
          child: Text(
            '${p.page} of ${p.pages}',
            style: _text(25, FontWeight.w600, AppColors.ink),
          ),
        ),
      const Expanded(
        child: Align(
          alignment: Alignment.centerRight,
          child: Image(image: signature, height: 46),
        ),
      ),
    ],
  );

  // ---------- A list ----------

  static const _shadow = [
    BoxShadow(
      color: AppColors.softShadow,
      blurRadius: 14,
      offset: Offset(0, 3),
      spreadRadius: -4,
    ),
  ];

  Widget _list(ListContent c, double gap) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, r) in c.rows.indexed) ...[
        if (i > 0) SizedBox(height: gap),
        if (c.solo)
          _solo(r, c.category)
        else if (i == 0 && c.leader)
          _first(r, c.category, own: c.own != null)
        else
          _line(r, c.category, own: c.own != null),
      ],
      if (c.rest case final words?)
        Padding(
          padding: EdgeInsets.only(top: gap),
          child: Text(
            words,
            textAlign: TextAlign.center,
            maxLines: 1,
            style: _text(27, FontWeight.w500, AppColors.pictureInkSoft),
          ),
        ),
    ],
  );

  /// "penalties · 1 missed"
  static String _unit(StatRow r, StatCategory c) =>
      [c.unitFor(r.count), if (r.missed > 0) '${r.missed} missed'].join(' · ');

  /// The only name of a club's own list: the photo (or the crest) big above
  /// it, so the picture isn't empty.
  Widget _solo(StatRow r, StatCategory c) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(32),
      gradient: const LinearGradient(
        colors: [AppColors.ghanaGold, AppColors.pictureGold],
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 470,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.heroDark,
            gradient: photo == null
                ? null
                : const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.pictureSkyLight,
                      AppColors.pictureSkyDeep,
                    ],
                  ),
          ),
          child: switch (photo) {
            // The whole passport photo: a wide cut would lose the face
            final url? => Image.network(
              url,
              height: 470,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => _Crest(r.team, size: 250),
            ),
            null => _Crest(r.team, size: 250),
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(40, 22, 40, 26),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '1st',
                      style: _text(27, FontWeight.w600, AppColors.onGold),
                    ),
                    Text(
                      r.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: _text(
                        54,
                        FontWeight.w600,
                        AppColors.onGold,
                      ).copyWith(height: 1.08, letterSpacing: -1),
                    ),
                    Text(
                      _unit(r, c),
                      style: _text(29, FontWeight.w500, AppColors.onGold),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 26),
              Text(
                '${r.count}',
                style: _text(
                  160,
                  FontWeight.w600,
                  AppColors.onGold,
                ).copyWith(height: 1, letterSpacing: -5),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _first(StatRow r, StatCategory c, {bool own = false}) => Container(
    height: 190,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(28),
      gradient: const LinearGradient(
        colors: [AppColors.ghanaGold, AppColors.pictureGold],
      ),
    ),
    child: Row(
      children: [
        Container(
          width: 190,
          height: 190,
          color: AppColors.heroDark,
          alignment: Alignment.center,
          child: switch (photo) {
            final url? => Image.network(
              url,
              width: 190,
              height: 190,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              errorBuilder: (_, _, _) => _Crest(r.team, size: 144),
            ),
            null => _Crest(r.team, size: 144),
          },
        ),
        const SizedBox(width: 26),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('1st', style: _text(25, FontWeight.w600, AppColors.onGold)),
              Text(
                r.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _text(
                  47,
                  FontWeight.w600,
                  AppColors.onGold,
                ).copyWith(height: 1.08, letterSpacing: -1),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (photo != null && !own) ...[
                    _Crest(r.team, size: 44),
                    const SizedBox(width: 13),
                  ],
                  Expanded(
                    child: Text(
                      own
                          ? _unit(r, c)
                          : r.playerName == null
                          ? [
                              c.unit,
                              if (r.missed > 0) '${r.missed} missed',
                            ].join(' · ')
                          : r.team.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _text(28, FontWeight.w500, AppColors.onGold),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 18),
        _number(r, c, big: true),
        const SizedBox(width: 34),
      ],
    ),
  );

  // ---------- A club's own ----------

  static Widget _team(TeamContent c, PictureSize size) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        height: 190,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: const LinearGradient(
            colors: [AppColors.ghanaGold, AppColors.pictureGold],
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 190,
              height: 190,
              color: AppColors.heroDark,
              alignment: Alignment.center,
              child: _Crest(c.team.side, size: 144),
            ),
            const SizedBox(width: 26),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.team.side.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _text(
                      47,
                      FontWeight.w600,
                      AppColors.onGold,
                    ).copyWith(height: 1.08, letterSpacing: -1),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    c.team.record,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _text(28, FontWeight.w500, AppColors.onGold),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 24),
          ],
        ),
      ),
      const SizedBox(height: 23),
      if (c.players.isEmpty)
        for (final (i, row) in c.boxes.indexed) ...[
          if (i > 0) const SizedBox(height: 23),
          Expanded(child: _row(row, false)),
        ]
      else
        _players(c.players, size),
    ],
  );

  static Widget _players(List<TeamPlayer> players, PictureSize size) {
    Widget row(double height, Widget name, List<Widget> numbers) => SizedBox(
      height: height,
      child: Row(
        children: [
          const SizedBox(width: 24),
          Expanded(child: name),
          for (final n in numbers) SizedBox(width: 84, child: Center(child: n)),
          const SizedBox(width: 20),
        ],
      ),
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: _shadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: const BoxDecoration(
              color: AppColors.pictureBlue,
              border: Border(
                bottom: BorderSide(color: AppColors.ghanaGold, width: 6),
              ),
            ),
            child: row(60, Text('Player', style: _text(25, FontWeight.w600)), [
              for (final c in TeamPlayer.columns)
                StatIcon(c, size: 44, color: Colors.white),
            ]),
          ),
          for (final (i, p) in players.indexed)
            DecoratedBox(
              decoration: BoxDecoration(
                border: i == 0
                    ? null
                    : const Border(
                        top: BorderSide(color: AppColors.trackSoft, width: 2),
                      ),
              ),
              child: row(
                size == PictureSize.post ? 77 : 88,
                Text(
                  p.name,
                  // A long name takes two lines, in smaller letters
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _text(
                    p.name.length > 22 ? 27 : 31,
                    FontWeight.w600,
                    AppColors.ink,
                  ).copyWith(height: 1.08),
                ),
                [
                  for (final c in TeamPlayer.columns)
                    Text(
                      p.count(c) == 0 ? '–' : '${p.count(c)}',
                      style: _text(36, FontWeight.w600, AppColors.ink),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// [own]: the club is named once above, so only its colour stays.
  static Widget _line(StatRow r, StatCategory c, {bool own = false}) {
    final small = [
      if (r.playerName != null && !own) r.team.name,
      if (r.missed > 0) '${r.missed} missed',
    ].join(' · ');
    return Container(
      height: 78,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: _shadow,
      ),
      foregroundDecoration: r.place == 1
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.ghanaGold, width: 5),
            )
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (own) Container(width: 14, color: r.team.colour),
          SizedBox(
            width: own ? 88 : 76,
            child: Center(
              child: Text(
                '${r.place}',
                style: _text(34, FontWeight.w600, AppColors.deepBlue),
              ),
            ),
          ),
          if (!own)
            Container(
              width: 92,
              color: r.team.colour,
              alignment: Alignment.center,
              child: _Crest(r.team, size: 60),
            ),
          SizedBox(width: own ? 6 : 22),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _text(
                    small.isEmpty ? 38 : 35,
                    FontWeight.w600,
                    AppColors.ink,
                  ),
                ),
                if (small.isNotEmpty)
                  Text(
                    small,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _text(25, FontWeight.w500, AppColors.pictureInkSoft),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 18),
          Center(child: _number(r, c)),
          const SizedBox(width: 32),
        ],
      ),
    );
  }

  /// The number; for all cards the yellow and red apart.
  static Widget _number(StatRow r, StatCategory c, {bool big = false}) {
    final ink = big ? AppColors.onGold : AppColors.ink;
    if (c != StatCategory.cards) {
      return Text(
        '${r.count}',
        style: _text(
          big ? 124 : 58,
          FontWeight.w600,
          ink,
        ).copyWith(height: 1, letterSpacing: big ? -4 : 0),
      );
    }
    final size = big ? 54.0 : 40.0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (glyph, n) in [
          (MatchGlyph.yellow, r.yellow),
          (MatchGlyph.red, r.red),
        ]) ...[
          const SizedBox(width: 16),
          MatchIcon(glyph, size: size),
          const SizedBox(width: 10),
          SizedBox(
            width: big ? 48 : 40,
            child: Text(
              '$n',
              maxLines: 1,
              softWrap: false,
              style: _text(big ? 70 : 52, FontWeight.w600, ink),
            ),
          ),
        ],
      ],
    );
  }

  // ---------- Coming matches ----------

  static Widget _fixtures(FixturesContent c, double gap) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, (day, matches)) in c.days.indexed) ...[
        if (i > 0) SizedBox(height: gap),
        SizedBox(
          height: FixturesContent.headingHeight,
          child: Row(
            children: [
              Text(day, style: _text(34, FontWeight.w600, AppColors.heroDark)),
              const SizedBox(width: 18),
              Expanded(
                child: Container(
                  height: 3,
                  color: AppColors.ghanaGold.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
        for (final f in matches) ...[SizedBox(height: gap), _match(f)],
      ],
    ],
  );

  static Widget _match(Fixture f) {
    Widget name(FixtureSide side, TextAlign align) => Expanded(
      child: Text(
        side.name,
        textAlign: align,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: _text(31, FontWeight.w600, AppColors.ink),
      ),
    );
    final at = f.kickoffAt;
    return Container(
      height: FixturesContent.matchHeight,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: _shadow,
      ),
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  name(f.home, TextAlign.right),
                  const SizedBox(width: 14),
                  _Crest(f.home, size: 74),
                  const SizedBox(width: 14),
                  Container(
                    width: 172,
                    height: 62,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: at == null ? AppColors.goldBg : AppColors.heroDark,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      at == null ? 'Postponed' : formatTime(at),
                      style: at == null
                          ? _text(27, FontWeight.w600, AppColors.onGold)
                          : _text(32, FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 14),
                  _Crest(f.away, size: 74),
                  const SizedBox(width: 14),
                  name(f.away, TextAlign.left),
                ],
              ),
            ),
          ),
          Container(
            height: 44,
            width: double.infinity,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: AppColors.trackSoft, width: 2),
              ),
            ),
            child: Text(
              at == null
                  ? 'Waiting for a new date'
                  : f.venue.isEmpty
                  ? 'Ground to come'
                  : f.venue,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _text(25, FontWeight.w500, AppColors.pictureInkSoft),
            ),
          ),
        ],
      ),
    );
  }

  /// Reads upwards: the matchday from the bottom, the season at the top.
  static Widget _side(StatsPicture p) => Container(
    width: 104,
    decoration: BoxDecoration(
      color: p.light ? null : AppColors.pictureSide,
      gradient: p.light
          ? const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.heroDark, AppColors.deepBlue],
            )
          : null,
    ),
    padding: EdgeInsets.symmetric(
      vertical: p.size == PictureSize.story ? 250 : 56,
    ),
    child: RotatedBox(
      quarterTurns: 3,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            p.side,
            maxLines: 1,
            style: _text(58, FontWeight.w600, AppColors.ghanaGold),
          ),
          Text(p.sideSmall, maxLines: 1, style: _text(31, FontWeight.w500)),
        ],
      ),
    ),
  );

  /// Title and GEDFA's logo; under them whose picture it is.
  static Widget _top(StatsPicture p) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              p.titleLines.join('\n'),
              style: _text(
                92,
                FontWeight.w600,
              ).copyWith(height: 0.98, letterSpacing: -2),
            ),
          ),
          // The logo as GEDFA uses it, on its own blue
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.gedfaBlue,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Image(image: logo, width: 336),
          ),
        ],
      ),
      const SizedBox(height: 18),
      Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.ghanaGold,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              p.category.toUpperCase(),
              style: _text(34, FontWeight.w600, AppColors.ink),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Text(
              p.competition,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _text(34, FontWeight.w500),
            ),
          ),
        ],
      ),
    ],
  );

  static Widget _row(List<StatBox> boxes, bool few) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, box) in boxes.indexed) ...[
        if (i > 0) const SizedBox(width: 22),
        Expanded(child: _boxOf(box, few)),
      ],
    ],
  );

  static Widget _boxOf(StatBox box, bool few) {
    final (fill, ink) = switch (box.tone) {
      BoxTone.blue => (AppColors.pictureBlue, Colors.white),
      BoxTone.yellow => (AppColors.ghanaGold, AppColors.onGold),
      BoxTone.red => (AppColors.ghanaRed, Colors.white),
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: ColoredBox(
        color: Colors.white,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: few ? 100 : 84,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: fill,
                border: const Border(
                  bottom: BorderSide(color: AppColors.ghanaGold, width: 6),
                ),
              ),
              child: Text(
                box.label,
                textAlign: TextAlign.center,
                style: _text(few ? 31 : 27, FontWeight.w600, ink),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Center(
                  // A big number (1204) gets smaller, never cut
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      box.words ?? '${box.count}',
                      style: _text(
                        few ? 150 : 104,
                        FontWeight.w600,
                        AppColors.ink,
                      ).copyWith(height: 1, letterSpacing: -3),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tells every crest which logos are left out.
class _Without extends InheritedWidget {
  const _Without({required this.links, required super.child});

  final Set<String> links;

  static Set<String> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Without>()!.links;

  @override
  bool updateShouldNotify(_Without old) => old.links != links;
}

/// A team's logo in a white ring (a gold one for a "B" side), or its
/// letters on its colour.
class _Crest extends StatelessWidget {
  const _Crest(this.side, {required this.size});

  final FixtureSide side;
  final double size;

  @override
  Widget build(BuildContext context) {
    final letters = Container(
      color: side.colour,
      alignment: Alignment.center,
      padding: EdgeInsets.symmetric(horizontal: size * 0.1),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          side.shortName,
          style: StatsPictureView._text(
            size * 0.29,
            FontWeight.w600,
            side.colour.computeLuminance() > 0.5 ? AppColors.ink : null,
          ),
        ),
      ),
    );
    final link = side.logoUrl;
    final url = _Without.of(context).contains(link) ? null : link;
    return Container(
      width: size,
      height: size,
      foregroundDecoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: side.isBSide ? AppColors.ghanaGold : Colors.white,
          width: size > 100 ? 5 : 3,
        ),
      ),
      child: ClipOval(
        child: url == null || url.isEmpty
            ? letters
            : ColoredBox(
                color: Colors.white,
                child: Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => letters,
                ),
              ),
      ),
    );
  }
}

/// The Ghana stripe, standing.
class _Stripe extends StatelessWidget {
  const _Stripe();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 12,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: ColoredBox(color: AppColors.ghanaRed)),
        Expanded(child: ColoredBox(color: AppColors.ghanaGold)),
        Expanded(child: ColoredBox(color: AppColors.ghanaGreen)),
      ],
    ),
  );
}

class _Rings extends CustomPainter {
  const _Rings({required this.light});

  final bool light;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    void ring(Offset at, double radius, double width, Color color) =>
        canvas.drawCircle(
          at,
          radius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = width
            ..color = color,
        );
    final low = Offset(1000, size.height - 60);
    final gold = light ? AppColors.deepBlue : AppColors.ghanaGold;
    final pale = light ? AppColors.deepBlue : Colors.white;
    canvas.drawCircle(
      low,
      330,
      Paint()..color = gold.withValues(alpha: light ? 0.05 : 0.10),
    );
    ring(low, 470, 64, gold.withValues(alpha: light ? 0.06 : 0.09));
    ring(low, 640, 74, pale.withValues(alpha: light ? 0.06 : 0.045));
    ring(
      const Offset(190, 60),
      280,
      70,
      pale.withValues(alpha: light ? 0.06 : 0.045),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Rings old) => old.light != light;
}
