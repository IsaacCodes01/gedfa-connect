import 'dart:typed_data';

import 'package:flutter/painting.dart' show Color;
import 'package:flutter/services.dart' show rootBundle;
import 'package:gedfa_connect/core/utils/color_hex.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/played_match.dart';
import 'package:gedfa_connect/features/team_sheets/domain/official_sheet.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/kit_photos.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart' show networkImage;

/// The fonts of the paper: Noto Sans, bundled in `assets/fonts/` so the
/// PDF works with no internet at the ground, and Twi letters (ɛ, ɔ) print.
class OfficialSheetFonts {
  const OfficialSheetFonts({required this.regular, required this.bold});

  final pw.Font regular;
  final pw.Font bold;

  static OfficialSheetFonts? _loaded;

  /// Loaded once, then kept.
  static Future<OfficialSheetFonts> load() async {
    if (_loaded case final f?) return f;
    final regular = await rootBundle.load('assets/fonts/NotoSans-Regular.ttf');
    final bold = await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');
    return _loaded = OfficialSheetFonts(
      regular: pw.Font.ttf(regular),
      bold: pw.Font.ttf(bold),
    );
  }
}

const _ink = PdfColor.fromInt(0xFF1A1C1E);
const _grey = PdfColor.fromInt(0xFF5F6368);
const _line = PdfColor.fromInt(0xFFC4C7C5);
const _band = PdfColor.fromInt(0xFFEFF1F3);
const _green = PdfColor.fromInt(0xFF00703F);
const _gold = PdfColor.fromInt(0xFFFFF4D6);
const _goldInk = PdfColor.fromInt(0xFF7A5200);
const _greenBand = PdfColor.fromInt(0xFFE3F2EA);
const _greenInk = PdfColor.fromInt(0xFF00502D);
const _red = PdfColor.fromInt(0xFFB3122A);
const _faint = PdfColor.fromInt(0xFF85898D);

/// Kit photos for the PDF (3.3b): the photo's URL → the image, loaded
/// before drawing ([loadKitPhotos]).
typedef KitPictures = Map<String, pw.ImageProvider>;

/// Downloads the photos of every kit made from photos on [s]. A photo that
/// can't load is left out (its kit says "photos in the app").
Future<KitPictures> loadKitPhotos(OfficialSheet s) async {
  final urls = {
    for (final t in s.teams)
      for (final kit in [t.kit, t.goalkeeperKit])
        if (kit.photos case final p?)
          for (final part in [p.shirt, p.shorts, p.socks]) ?part.url,
  };
  final loaded = await Future.wait([
    for (final url in urls)
      networkImage(url).then<(String, pw.ImageProvider?)>(
        (image) => (url, image),
        onError: (Object _) => (url, null),
      ),
  ]);
  return {for (final (url, image) in loaded) url: ?image};
}

/// The official team sheet as A4 PDF bytes (3.3, MC4): one page, both
/// teams side by side, then the match officials and the captains'
/// signature lines. A team's own copy (3.3b) has its one team across the
/// page. Kits made from photos show the photos ([photos]). No QR code
/// (Isaac).
Future<Uint8List> officialSheetPdf(
  OfficialSheet s, {
  required OfficialSheetFonts fonts,
  required DateTime printedAt,
  KitPictures photos = const {},
}) {
  final doc = pw.Document(
    title: '${s.matchLine}, ${s.title.toLowerCase()}',
    author: 'Gedfa Connect',
  );
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(28, 26, 28, 22),
      theme: pw.ThemeData.withFont(base: fonts.regular, bold: fonts.bold)
          .copyWith(
            defaultTextStyle: pw.TextStyle(
              font: fonts.regular,
              fontBold: fonts.bold,
              fontSize: 8.5,
              color: _ink,
            ),
          ),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          _header(s),
          // Green once it is played and approved, gold while it is a draft
          if (s.playedNote ?? s.draftNote case final note?) ...[
            pw.SizedBox(height: 8),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 5,
              ),
              decoration: pw.BoxDecoration(
                color: s.playedNote != null ? _greenBand : _gold,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
              ),
              child: pw.Text(
                note,
                style: pw.TextStyle(
                  color: s.playedNote != null ? _greenInk : _goldInk,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
          ],
          pw.SizedBox(height: 10),
          if (s.isOneTeam)
            _team(s.teams.single, photos)
          else
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(child: _team(s.teams.first, photos)),
                pw.SizedBox(width: 12),
                pw.Expanded(child: _team(s.teams.last, photos)),
              ],
            ),
          if (s.hasMarks) _marksKey(isPlayed: s.playedNote != null),
          pw.SizedBox(height: 10),
          _officials(s.officials),
          pw.SizedBox(height: 26),
          _signatures(s),
          pw.Spacer(),
          pw.Divider(color: _line, thickness: 0.5),
          pw.Text(
            'Gedfa Connect · printed ${formatDateTime(printedAt)}',
            style: const pw.TextStyle(fontSize: 7, color: _grey),
          ),
        ],
      ),
    ),
  );
  return doc.save();
}

pw.Widget _header(OfficialSheet s) => pw.Row(
  crossAxisAlignment: pw.CrossAxisAlignment.start,
  children: [
    pw.Expanded(
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            s.heading,
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: _green,
              letterSpacing: 0.4,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            s.title,
            style: pw.TextStyle(fontSize: 17, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            s.matchLine,
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(s.whenWhere, style: const pw.TextStyle(fontSize: 9.5)),
        ],
      ),
    ),
    pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _ink, width: 0.8),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Text(
        s.roundLabel,
        style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
      ),
    ),
  ],
);

pw.Widget _label(String text) => pw.Container(
  margin: const pw.EdgeInsets.only(top: 8, bottom: 2),
  padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
  color: _band,
  child: pw.Text(
    text,
    style: pw.TextStyle(
      fontSize: 7.5,
      fontWeight: pw.FontWeight.bold,
      letterSpacing: 0.5,
    ),
  ),
);

pw.Widget _team(OfficialSheetTeam t, KitPictures photos) => pw.Container(
  padding: const pw.EdgeInsets.all(8),
  decoration: pw.BoxDecoration(
    border: pw.Border.all(color: _line, width: 0.8),
    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
  ),
  child: pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          _kitBox(t.kit, 42, photos),
          pw.SizedBox(width: 3),
          _kitBox(t.goalkeeperKit, 28, photos),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  t.name.toUpperCase(),
                  style: pw.TextStyle(
                    fontSize: 10.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  '${t.sideLabel} · ${t.kitLabel}'
                  '${_photosMissing(t.kit, photos) ? ' (photos in the app)' : ''}',
                  style: const pw.TextStyle(fontSize: 8, color: _grey),
                ),
                pw.Text(
                  t.goalkeeperKitLabel +
                      (_photosMissing(t.goalkeeperKit, photos)
                          ? ' (photos in the app)'
                          : ''),
                  style: const pw.TextStyle(fontSize: 8, color: _grey),
                ),
              ],
            ),
          ),
        ],
      ),
      if (!t.saved)
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 16),
          child: pw.Text(
            'No team sheet saved.',
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(fontSize: 10, color: _grey),
          ),
        )
      else ...[
        _label('STARTING 11'),
        _players(t.starters),
        if (t.bench.isNotEmpty) ...[
          _label('SUBSTITUTES (${t.bench.length})'),
          _players(t.bench),
        ],
        if (t.teamOfficials.isNotEmpty) ...[
          _label('TEAM OFFICIALS'),
          for (final (role, name) in t.teamOfficials)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 1.2,
              ),
              child: pw.RichText(
                text: pw.TextSpan(
                  children: [
                    pw.TextSpan(
                      text: '$role: ',
                      style: const pw.TextStyle(color: _grey),
                    ),
                    pw.TextSpan(text: name),
                  ],
                ),
              ),
            ),
        ],
      ],
    ],
  ),
);

pw.Widget _players(List<OfficialSheetLine> lines) => pw.Table(
  columnWidths: {
    for (final (i, w) in [
      // The P / S box
      if (lines.any((l) => l.mark != null)) const pw.FixedColumnWidth(12),
      const pw.FixedColumnWidth(18),
      const pw.FlexColumnWidth(),
      const pw.FixedColumnWidth(24),
      const pw.FixedColumnWidth(56),
    ].indexed)
      i: w,
  },
  border: const pw.TableBorder(
    horizontalInside: pw.BorderSide(color: _line, width: 0.4),
  ),
  children: [
    for (final l in lines)
      pw.TableRow(
        verticalAlignment: pw.TableCellVerticalAlignment.middle,
        children: [
          if (l.mark case final m?) _tick(m.tick, unused: l.isUnused),
          _cell(
            '${l.number ?? ''}',
            bold: true,
            align: pw.TextAlign.right,
            color: l.isUnused ? _faint : null,
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.fromLTRB(5, 2.2, 2, 2.2),
            child: _nameAndMarks(l),
          ),
          _cell(l.position, color: l.isUnused ? _faint : _grey),
          _cell(l.code ?? '', size: 7.5, color: l.isUnused ? _faint : null),
        ],
      ),
  ],
);

pw.Widget _nameAndMarks(OfficialSheetLine l) {
  final name = pw.RichText(
    text: pw.TextSpan(
      children: [
        pw.TextSpan(
          text: l.nameWithRoles,
          style: l.roles.contains('C')
              ? pw.TextStyle(fontWeight: pw.FontWeight.bold)
              : l.isUnused
              ? const pw.TextStyle(color: _faint)
              : null,
        ),
        if (l.ageGroup case final g?)
          pw.TextSpan(
            text: '  $g',
            style: const pw.TextStyle(fontSize: 7, color: _grey),
          ),
        if (l.usual case final u?)
          pw.TextSpan(
            text: '  usual $u',
            style: const pw.TextStyle(fontSize: 7, color: _grey),
          ),
      ],
    ),
  );
  final marks = l.mark == null ? const <pw.Widget>[] : _marks(l.mark!);
  if (marks.isEmpty) return name;
  return pw.Wrap(
    spacing: 4,
    runSpacing: 1,
    crossAxisAlignment: pw.WrapCrossAlignment.center,
    children: [name, ...marks],
  );
}

// ---------- the played sheet (4c2) ----------

/// Before the match a substitute's box is empty with a dark edge: the
/// official ticks it by hand. Pale = the player never came on.
pw.Widget _tick(String? letter, {required bool unused}) => pw.Center(
  child: pw.Container(
    width: 9.5,
    height: 9.5,
    alignment: pw.Alignment.center,
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: unused ? _line : _ink, width: 0.7),
      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(2)),
    ),
    child: pw.Text(
      letter ?? '',
      style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold),
    ),
  ),
);

/// The same marks as on the screen (`playedMarks`), as small drawings.
List<pw.Widget> _marks(PlayedMark m) => [
  if (m.goals > 0) _mark(_ballSvg(), m.goals > 1 ? '×${m.goals}' : ''),
  if (m.ownGoals > 0)
    _mark(_ballSvg(own: true), m.ownGoals > 1 ? '×${m.ownGoals}' : ''),
  if (m.yellow case final e?) _mark(_cardSvg(_yellow), e.minuteText),
  if (m.on case final e?) _mark(_arrowSvg(on: true), e.minuteText, _green),
  if (m.off case final MatchEvent e)
    _mark(e.isInjury ? _injurySvg : _arrowSvg(on: false), e.minuteText, _red),
  if (m.sentOff case final e?)
    _mark(
      m.isSecondYellow ? _twoCardsSvg : _cardSvg(_redCard),
      e.minuteText,
      _red,
    ),
];

pw.Widget _mark(String svg, String text, [PdfColor color = _grey]) => pw.Row(
  mainAxisSize: pw.MainAxisSize.min,
  children: [
    pw.SvgImage(svg: svg, width: 7.5, height: 7.5),
    if (text.isNotEmpty) ...[
      pw.SizedBox(width: 1),
      pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 7,
          color: color,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    ],
  ],
);

pw.Widget _marksKey({required bool isPlayed}) {
  pw.Widget item(String svg, String text) => pw.Row(
    mainAxisSize: pw.MainAxisSize.min,
    children: [
      pw.SvgImage(svg: svg, width: 7.5, height: 7.5),
      pw.SizedBox(width: 2),
      pw.Text(text, style: const pw.TextStyle(fontSize: 7, color: _grey)),
    ],
  );
  pw.Widget words(String text) =>
      pw.Text(text, style: const pw.TextStyle(fontSize: 7, color: _grey));
  return pw.Padding(
    padding: const pw.EdgeInsets.only(top: 6),
    child: pw.Wrap(
      spacing: 10,
      runSpacing: 2,
      crossAxisAlignment: pw.WrapCrossAlignment.center,
      children: [
        words('P starting 11'),
        if (!isPlayed)
          words('Empty box: write S when the substitute comes on')
        else ...[
          words('S came on'),
          item(_arrowSvg(on: false), 'went off'),
          item(_injurySvg, 'went off injured'),
          item(_arrowSvg(on: true), 'came on'),
          item(_cardSvg(_redCard), 'sent off'),
          item(_twoCardsSvg, 'second yellow'),
        ],
      ],
    ),
  );
}

String _svg(String body) =>
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">$body</svg>';

const _yellow = ('#FCD116', '#B98F00');
const _redCard = ('#D3122A', '#8E0C1B');

String _cardSvg((String, String) c) => _svg(
  '<rect x="5" y="2" width="14" height="20" rx="2" fill="${c.$1}" '
  'stroke="${c.$2}" stroke-width="1.2"/>',
);

final _twoCardsSvg = _svg(
  '<rect x="2" y="1" width="12" height="17" rx="2" fill="${_yellow.$1}" '
  'stroke="${_yellow.$2}" stroke-width="1.2"/>'
  '<rect x="9" y="6" width="12" height="17" rx="2" fill="${_redCard.$1}" '
  'stroke="#FFFFFF" stroke-width="1.2"/>',
);

String _arrowSvg({required bool on}) => _svg(
  '<path d="${on ? 'M12 21V4M5 11l7-7 7 7' : 'M12 3v17M5 13l7 7 7-7'}" '
  'fill="none" stroke="${on ? '#00703F' : '#B3122A'}" stroke-width="4" '
  'stroke-linecap="round" stroke-linejoin="round"/>',
);

/// The red curved arrow with a plus: went off injured.
final _injurySvg = _svg(
  '<path d="M20.5 13A8.6 8.6 0 0 1 5.4 17.6M4.6 21.8v-4.6h4.6" fill="none" '
  'stroke="#DB2B40" stroke-width="2.6" stroke-linecap="round" '
  'stroke-linejoin="round"/>'
  '<path d="M12 5v10M7 10h10" fill="none" stroke="#D3122A" '
  'stroke-width="3.2"/>',
);

String _ballSvg({bool own = false}) {
  final skin = own ? '#D3122A' : '#FFFFFF', ink = own ? '#FFFFFF' : '#0F1B2D';
  return _svg(
    '<circle cx="12" cy="12" r="10" fill="$skin" '
    'stroke="${own ? '#8E0C1B' : ink}" stroke-width="1.8"/>'
    '<path d="M12 7.6l4.2 3-1.6 5H9.4l-1.6-5z" fill="$ink"/>'
    '<path d="M12 7.6V2.4M16.2 10.6l5-1.6M14.6 15.6l3 4.4M9.4 15.6l-3 4.4'
    'M7.8 10.6L2.8 9" fill="none" stroke="$ink" stroke-width="1.6"/>',
  );
}

pw.Widget _cell(
  String text, {
  bool bold = false,
  PdfColor? color,
  double? size,
  pw.TextAlign align = pw.TextAlign.left,
}) => pw.Padding(
  padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 2.2),
  child: pw.Text(
    text,
    textAlign: align,
    style: pw.TextStyle(
      fontWeight: bold ? pw.FontWeight.bold : null,
      color: color,
      fontSize: size,
    ),
  ),
);

pw.Widget _officials(List<(String, String?)> places) {
  pw.Widget place((String, String?) p) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 3),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        pw.SizedBox(
          width: 70,
          child: pw.Text(p.$1, style: const pw.TextStyle(color: _grey)),
        ),
        pw.Expanded(
          child: pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 1),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: _line, width: 0.6),
              ),
            ),
            child: pw.Text(
              p.$2 ?? ' ',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
          ),
        ),
      ],
    ),
  );
  final half = (places.length + 1) ~/ 2;
  return pw.Container(
    padding: const pw.EdgeInsets.all(8),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: _line, width: 0.8),
      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Text(
          'MATCH OFFICIALS',
          style: pw.TextStyle(
            fontSize: 7.5,
            fontWeight: pw.FontWeight.bold,
            letterSpacing: 0.5,
          ),
        ),
        pw.SizedBox(height: 2),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                children: [for (final p in places.take(half)) place(p)],
              ),
            ),
            pw.SizedBox(width: 16),
            pw.Expanded(
              child: pw.Column(
                children: [for (final p in places.skip(half)) place(p)],
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

pw.Widget _signatures(OfficialSheet s) {
  pw.Widget one(OfficialSheetTeam t) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Container(
        height: 0.8,
        color: _ink,
        margin: const pw.EdgeInsets.only(bottom: 3),
      ),
      pw.Text(
        "Captain's signature · ${t.name}",
        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
      ),
      pw.Text(t.captain ?? ' ', style: const pw.TextStyle(color: _grey)),
    ],
  );
  return pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Expanded(child: one(s.teams.first)),
      pw.SizedBox(width: 24),
      pw.Expanded(child: s.isOneTeam ? pw.SizedBox() : one(s.teams.last)),
    ],
  );
}

/// The kit box: the drawn kit, or a kit made from photos with its shirt,
/// shorts and socks stacked in the same box (3.3b), each photo scaled to
/// fit its part. [height] is the box's height; its width follows the drawn
/// kit (40 : 61).
pw.Widget _kitBox(Kit kit, double height, KitPictures photos) {
  final p = kit.photos;
  if (p == null) return pw.SvgImage(svg: kitSvg(kit), height: height);
  pw.ImageProvider? image(KitPhoto part) =>
      part.url == null ? null : photos[part.url];
  final width = height * 40 / 61;
  if (_photosMissing(kit, photos)) {
    // Not loaded (no internet): a grey kit, and the label says so
    return pw.SvgImage(
      svg: kitSvg(
        const Kit(
          primary: Color(0xFFE6E6E6),
          shorts: Color(0xFFE6E6E6),
          socks: Color(0xFFE6E6E6),
        ),
      ),
      height: height,
    );
  }
  // A thin box around the photos, the same size as a drawn kit; inside,
  // the same parts as the drawing (shirt 35, shorts 11, socks 11 of 61)
  const pad = 1.5;
  final inner = height - 2 * pad;
  pw.Widget part(KitPhoto photo, double share) => pw.SizedBox(
    width: width - 2 * pad,
    height: inner * share,
    child: switch (image(photo)) {
      final img? => pw.Image(img, fit: pw.BoxFit.contain),
      null => pw.SizedBox(),
    },
  );
  return pw.Container(
    width: width,
    height: height,
    padding: const pw.EdgeInsets.all(pad),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: _line, width: 0.6),
      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
    ),
    child: pw.Column(
      children: [
        part(p.shirt, 35 / 61),
        pw.SizedBox(height: inner * 2 / 61),
        part(p.shorts, 11 / 61),
        pw.SizedBox(height: inner * 2 / 61),
        part(p.socks, 11 / 61),
      ],
    ),
  );
}

/// A kit made from photos whose photos didn't load (or has none).
bool _photosMissing(Kit kit, KitPictures photos) {
  final p = kit.photos;
  if (p == null) return false;
  return ![
    p.shirt,
    p.shorts,
    p.socks,
  ].any((part) => part.url != null && photos.containsKey(part.url));
}

/// A small drawing of [kit] (shirt with its pattern, shorts, socks) as SVG
/// for the PDF. Not for a kit made from photos (it has no colours).
String kitSvg(Kit kit) {
  String hex(Color c) => colorToHex(c);
  const shirt =
      'M13 3 L27 3 L38 10 L34 18 L29.5 15.5 L29.5 35 L10.5 35 L10.5 15.5 '
      'L6 18 L2 10 Z';
  final second = kit.secondary;
  final pattern = second == null
      ? ''
      : switch (kit.pattern) {
          KitPattern.plain => '',
          KitPattern.stripes =>
            '<rect x="7" y="0" width="4" height="40"/>'
                '<rect x="15" y="0" width="4" height="40"/>'
                '<rect x="23" y="0" width="4" height="40"/>'
                '<rect x="31" y="0" width="4" height="40"/>',
          KitPattern.hoops =>
            '<rect x="0" y="10" width="40" height="4"/>'
                '<rect x="0" y="19" width="40" height="4"/>'
                '<rect x="0" y="28" width="40" height="4"/>',
          KitPattern.halves => '<rect x="20" y="0" width="20" height="40"/>',
          KitPattern.sash => '<polygon points="8,3 15,3 33,36 26,36"/>',
        };
  const outline = 'stroke="#555555" stroke-width="0.7"';
  return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 61">'
      '<defs><clipPath id="s"><path d="$shirt"/></clipPath></defs>'
      '<path d="$shirt" fill="${hex(kit.primary)}"/>'
      '${pattern.isEmpty ? '' : '<g clip-path="url(#s)" fill="${hex(second!)}">$pattern</g>'}'
      '<path d="$shirt" fill="none" $outline/>'
      '<path d="M10.5 37 L29.5 37 L30.5 48 L21 48 L20 43 L19 48 L9.5 48 Z" '
      'fill="${hex(kit.shorts)}" $outline/>'
      '<rect x="11.5" y="50" width="6" height="10" fill="${hex(kit.socks)}" '
      '$outline/>'
      '<rect x="22.5" y="50" width="6" height="10" fill="${hex(kit.socks)}" '
      '$outline/>'
      '</svg>';
}
