import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/data/played_match.dart';
import 'package:gedfa_connect/features/match_reports/domain/played_match.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/team_sheets/data/team_sheet_repository.dart';
import 'package:gedfa_connect/features/team_sheets/domain/official_sheet.dart';
import 'package:gedfa_connect/features/team_sheets/domain/team_sheet.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/official_sheet_pdf.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/locked_views.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/web_page_image.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:pdf/pdf.dart' show PdfPageFormat;
import 'package:printing/printing.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';

/// Who opened the PDF: what they may read decides what it shows.
enum SheetViewer {
  /// Both teams any time (a DRAFT before the lock).
  fa,

  /// The appointed officials: both teams from the lock (3.5c).
  official,

  /// A team: its own sheet only (3.3b); the officials' names from 24 h
  /// before, like Match details.
  team,
}

/// How this device shows the PDF preview.
enum SheetPreview {
  /// The `printing` package's own preview: the Android and iPhone apps
  /// (the phone's PDF tools), Chrome, Edge, Firefox, Android browsers.
  plugin,

  /// Safari (3.3d): the page picture as a normal web `<img>`. Flutter's own
  /// painting leaves it out there and the page stays white (3.3c).
  webImage,
}

/// Which preview this device gets (3.3d). Safari's engine: every browser on
/// an iPhone or iPad (Flutter calls an iPad in Safari iOS too) and Safari
/// on a Mac, found by its name tag ([userAgent]: "Safari" with "Version/",
/// none of Chrome's, Edge's, Firefox's or Opera's names).
SheetPreview sheetPreviewFor({
  required bool isWeb,
  required TargetPlatform platform,
  String userAgent = '',
}) {
  if (!isWeb) return SheetPreview.plugin;
  if (platform == TargetPlatform.iOS) return SheetPreview.webImage;
  final ua = userAgent;
  final safari =
      ua.contains('Safari/') &&
      ua.contains('Version/') &&
      !RegExp(
        r'Chrome|Chromium|CriOS|FxiOS|Firefox|Edg|OPR|Android',
      ).hasMatch(ua);
  return safari ? SheetPreview.webImage : SheetPreview.plugin;
}

/// The team sheet as a PDF (3.3, mockup MC4), ready to print or share:
/// the official sheet with both teams for the FA and the officials, or a
/// team's own sheet (3.3b). Player IDs, kits (drawn or their photos), the
/// match officials and the captains' signature lines.
class OfficialSheetScreen extends ConsumerStatefulWidget {
  const OfficialSheetScreen({
    super.key,
    required this.fixtureId,
    required this.viewer,
  });

  final String fixtureId;
  final SheetViewer viewer;

  @override
  ConsumerState<OfficialSheetScreen> createState() =>
      _OfficialSheetScreenState();
}

class _OfficialSheetScreenState extends ConsumerState<OfficialSheetScreen>
    with RelistenAtLock {
  /// What the PDF was last made from; it is made again only when one of
  /// them changes (a team saves, the FA appoints), not on every rebuild.
  (Fixture, TeamSheet?, TeamSheet?, MatchOfficials?, PlayedMatch?)? _madeFrom;
  OfficialSheet? _sheet;
  Future<Uint8List>? _pdf;
  bool _busy = false;

  String get _fallback => switch (widget.viewer) {
    SheetViewer.fa => Routes.adminMatch(widget.fixtureId),
    SheetViewer.official => Routes.refereeMatch(widget.fixtureId),
    SheetViewer.team => Routes.teamMatch(widget.fixtureId),
  };

  void _make(
    Fixture f,
    TeamSheet? home,
    TeamSheet? away,
    MatchOfficials? o, {
    String? onlyTeamId,
    PlayedMatch? played,
  }) {
    final last = _madeFrom;
    if (last != null &&
        identical(last.$1, f) &&
        identical(last.$2, home) &&
        identical(last.$3, away) &&
        identical(last.$4, o) &&
        last.$5 == played) {
      return;
    }
    final now = DateTime.now();
    final sheet = OfficialSheet.of(
      fixture: f,
      homeSheet: home,
      awaySheet: away,
      officials: o,
      now: now,
      onlyTeamId: onlyTeamId,
      played: played,
    );
    _madeFrom = (f, home, away, o, played);
    _sheet = sheet;
    _pdf = () async {
      // Fonts and kit photos first, then the page
      final (fonts, photos) = await (
        OfficialSheetFonts.load(),
        loadKitPhotos(sheet),
      ).wait;
      try {
        return await officialSheetPdf(
          sheet,
          fonts: fonts,
          photos: photos,
          printedAt: now,
        );
      } catch (e, st) {
        if (photos.isEmpty) rethrow;
        // A kit photo the PDF can't use: the sheet without the photos
        debugPrint('Team sheet PDF with kit photos failed: $e\n$st');
        return officialSheetPdf(sheet, fonts: fonts, printedAt: now);
      }
    }();
  }

  Future<void> _run(Future<void> Function(Uint8List bytes) action) async {
    final pdf = _pdf;
    if (pdf == null || _busy) return;
    setState(() => _busy = true);
    try {
      await action(await pdf);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(appErrorMessage(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Share (phone) or Download (web): on an iPhone the browser opens the
  /// PDF in its own viewer.
  void _download() {
    final name = _sheet?.fileName;
    if (name == null) return;
    _run((bytes) => Printing.sharePdf(bytes: bytes, filename: name));
  }

  @override
  Widget build(BuildContext context) {
    final viewer = widget.viewer;
    final isTeam = viewer == SheetViewer.team;
    final fixture = ref.watch(fixtureProvider(widget.fixtureId));
    final myTeam = isTeam ? ref.watch(myTeamProvider) : null;
    final f = fixture.value;
    final now = DateTime.now();
    // MD-fix: the lock (or kept from before a postpone with no new date);
    // the officials' copy opens a minute after it, by the phone's clock
    final due = f?.lockAt;
    final locked = f != null && f.lockedViewsOpen(now);
    relistenAtLock(f);

    // A team reads only its own sheet; the officials only from the lock
    final myTeamId = myTeam?.value?.id;
    final mine = f == null || myTeamId == null
        ? null
        : f.home.id == myTeamId || f.away.id == myTeamId
        ? myTeamId
        : null;
    final mayRead =
        f != null &&
        switch (viewer) {
          SheetViewer.fa => true,
          SheetViewer.official => locked,
          SheetViewer.team => mine != null,
        };
    bool reads(FixtureSide side) => mayRead && (!isTeam || side.id == mine);
    final home = f != null && reads(f.home)
        ? ref.watch(teamSheetProvider((f.id, f.home.id)))
        : null;
    final away = f != null && reads(f.away)
        ? ref.watch(teamSheetProvider((f.id, f.away.id)))
        : null;
    // The clubs see the officials only from 24 h before (3.5a)
    final officials = mayRead && (!isTeam || MatchOfficials.clubsMaySee(f, now))
        ? ref.watch(matchOfficialsProvider(widget.fixtureId))
        : null;
    // Approved: the paper says who really played (4c2). Before that it stays
    // as it is, so nothing half-known is printed.
    final marks = mayRead ? ref.watch(playedMatchProvider(f.id)) : null;
    final played = marks != null && marks.isFinal ? marks : null;
    final ownSheet = isTeam ? (home ?? away)?.value : null;

    final error =
        fixture.error ??
        myTeam?.error ??
        home?.error ??
        away?.error ??
        officials?.error;
    Widget body;
    if (error != null) {
      // MD-fix: Try again fetches it afresh
      body = ErrorView(
        message: appErrorMessage(error),
        onRetry: () {
          ref.invalidate(fixtureProvider(widget.fixtureId));
          if (f != null) relistenMatch(ref, f);
        },
      );
    } else if (fixture.isLoading || (myTeam?.isLoading ?? false)) {
      body = const LoadingView(message: 'Getting the official sheet…');
    } else if (f == null || (isTeam && mine == null)) {
      body = const EmptyView(
        icon: Icons.event_busy_outlined,
        title: 'Match not found',
        message: 'This match may have been removed.',
      );
    } else if (!mayRead) {
      body = EmptyView(
        icon: Icons.lock_clock_outlined,
        title: 'Not yet',
        message: due == null
            ? 'The official sheet opens 1 hour before kick-off.'
            : 'The official sheet opens at ${formatTime(due)} on '
                  '${formatShortDate(due)}, 1 hour before kick-off.',
      );
    } else if ((home?.isLoading ?? false) ||
        (away?.isLoading ?? false) ||
        (officials?.isLoading ?? false)) {
      body = const LoadingView(message: 'Getting the official sheet…');
    } else if (isTeam && ownSheet == null) {
      body = const EmptyView(
        icon: Icons.assignment_outlined,
        title: 'No team sheet yet',
        message: 'Save your team sheet first, then print it from here.',
      );
    } else {
      _make(
        f,
        home?.value,
        away?.value,
        officials?.value,
        onlyTeamId: isTeam ? mine : null,
        played: played,
      );
      final pdf = _pdf!;
      final preview = sheetPreviewFor(
        isWeb: kIsWeb,
        platform: defaultTargetPlatform,
        userAgent: browserUserAgent(),
      );
      body = preview == SheetPreview.webImage
          // Safari: the same page, shown as a web picture (3.3d)
          ? _SafariPreview(key: ValueKey(pdf), pdf: pdf)
          : PdfPreview(
              // The same function while nothing changed, so the preview is not
              // drawn again on every rebuild
              key: ValueKey(pdf),
              build: (_) => pdf,
              useActions: false,
              canChangePageFormat: false,
              canChangeOrientation: false,
              canDebug: false,
              maxPageWidth: 760,
              pdfFileName: _sheet!.fileName,
              loadingWidget: const LoadingView(
                message: 'Getting the official sheet…',
              ),
              onError: (_, e) {
                debugPrint('Team sheet PDF preview failed: $e');
                final text = e.toString();
                final details = text.length > 300
                    ? text.substring(0, 300)
                    : text;
                // Made but not shown: the browser can't draw the preview (older
                // Safari, e.g. iPhone 8). The PDF is fine, so offer to open it.
                // Not made at all: a real fault, with the reason in small print.
                return FutureBuilder<Uint8List>(
                  future: pdf,
                  builder: (context, made) => made.hasData
                      ? _PreviewUnavailable(
                          message:
                              "This browser can't show the preview here, but the "
                              'PDF is fine. Open it to see, save or print it.',
                          details: details,
                          showOpen: true,
                          onOpen: _busy ? null : _download,
                        )
                      : made.hasError
                      ? ErrorView(
                          message:
                              '${appErrorMessage(made.error!)}\n\nDetails: '
                              '${made.error}',
                        )
                      : const LoadingView(
                          message: 'Getting the official sheet…',
                        ),
                );
              },
            );
    }

    final sheet = _sheet;
    final ready =
        sheet != null &&
        _pdf != null &&
        mayRead &&
        error == null &&
        (!isTeam || ownSheet != null);
    return Scaffold(
      appBar: GedfaAppBar(
        title: isTeam ? 'Team sheet' : 'Official team sheet',
        subtitle: 'PDF · A4',
        leading: AppBackButton(fallback: _fallback, close: true),
      ),
      body: body,
      bottomNavigationBar: !ready
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: _busy
                            ? null
                            : () => _run(
                                (bytes) => Printing.layoutPdf(
                                  onLayout: (_) async => bytes,
                                  name: sheet.fileName,
                                ),
                              ),
                        icon: const Icon(Icons.print_outlined),
                        label: const OneLine(Text('Print')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      // On the web, sharing a file means downloading it
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _download,
                        icon: Icon(
                          kIsWeb ? Icons.download_outlined : Icons.share,
                        ),
                        label: Text(kIsWeb ? 'Download' : 'Share'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// How much of a page picture is ink (0 to 1): the share of its pixels
/// that are not near white, looking at every 5th pixel. [rgba] is the
/// picture's pixels, 4 bytes each. The team sheet has lines and words, so
/// a real page is well above [blankPageInk] (3.3e).
double pageInkShare(Uint8List rgba) {
  var looked = 0;
  var ink = 0;
  for (var i = 0; i + 3 < rgba.length; i += 4 * 5) {
    looked++;
    if (rgba[i] < 200 || rgba[i + 1] < 200 || rgba[i + 2] < 200) ink++;
  }
  return looked == 0 ? 0 : ink / looked;
}

/// Below this share of ink a page picture counts as blank (3.3e): an
/// empty sheet still has its title, boxes and signature lines (about 3%).
const blankPageInk = 0.001;

/// The page picture came out blank (3.3e: an iPhone 8 drew a white page).
/// [details] is the clue line shown in small print.
class _BlankPage implements Exception {
  const _BlankPage(this.details);

  final String details;
}

/// Safari's preview (3.3d): pdf.js draws the page as a PNG, then it is
/// shown as a web `<img>` ([webPageImage]) on the same grey background,
/// as a white page with a shadow, like the other preview. It scrolls;
/// double-tap to zoom; the buttons below stay. If the picture can't be
/// made or comes out blank (3.3e), it says the sheet is ready instead,
/// with a clue line.
class _SafariPreview extends StatefulWidget {
  const _SafariPreview({super.key, required this.pdf});

  final Future<Uint8List> pdf;

  @override
  State<_SafariPreview> createState() => _SafariPreviewState();
}

class _SafariPreviewState extends State<_SafariPreview> {
  Future<({String url, double aspect})>? _page;
  final _zoom = TransformationController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Sharp on this screen and a little zoom: the page's width in real
    // pixels, times 1.5, at most 1400 pixels. Kept light because older
    // iPhones have little memory for pictures (3.3e)
    _page ??= () async {
      final mq = MediaQuery.of(context);
      final widthPx = math.min(
        math.min(mq.size.width - 32, 760) * mq.devicePixelRatio * 1.5,
        1400.0,
      );
      final dpi = widthPx / PdfPageFormat.a4.width * PdfPageFormat.inch;
      final raster = await Printing.raster(
        await widget.pdf,
        pages: const [0],
        dpi: dpi,
      ).first;
      final png = await raster.toPng();
      // A blank picture would show as a white page: say so instead
      final ink = pageInkShare(raster.pixels);
      if (ink < blankPageInk) {
        throw _BlankPage(
          'pdf.js ${pdfJsBuildName()} · ${raster.width}×${raster.height} '
          'px · ink ${(ink * 100).toStringAsFixed(2)}% · '
          '${_shortAgent(browserUserAgent())}',
        );
      }
      return (
        url: 'data:image/png;base64,${base64Encode(png)}',
        aspect: raster.width / raster.height,
      );
    }();
  }

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  /// Double-tap: into the zoom view, twice as big around the finger
  /// (pinch and move there); double-tap again: back to the page that
  /// scrolls. Like the other preview's double-tap.
  bool _zoomed = false;

  void _zoomAt(TapDownDetails at) {
    final p = at.localPosition;
    _zoom.value = Matrix4.identity()
      ..translateByDouble(-p.dx, -p.dy, 0, 1)
      ..scaleByDouble(2, 2, 1, 1);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _page,
    builder: (context, made) {
      if (made.error case final e?) {
        debugPrint('Team sheet Safari preview failed: $e');
        final text = e is _BlankPage ? e.details : '$e';
        return _PreviewUnavailable(
          message:
              "This browser can't show the preview here, but the PDF is "
              'fine. Tap Print to print it, or Download to open it and '
              'save it.',
          details: text.length > 300 ? text.substring(0, 300) : text,
        );
      }
      final page = made.data;
      if (page == null) {
        return const LoadingView(message: 'Getting the official sheet…');
      }
      // The white page with a shadow, like the other preview
      final paper = DecoratedBox(
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [BoxShadow(offset: Offset(0, 3), blurRadius: 5)],
        ),
        child: AspectRatio(
          aspectRatio: page.aspect,
          child: webPageImage(page.url),
        ),
      );
      return DecoratedBox(
        // The same grey as the other preview
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.grey.shade400, Colors.grey.shade200],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: GestureDetector(
          onDoubleTapDown: _zoomed ? null : _zoomAt,
          onDoubleTap: () => setState(() => _zoomed = !_zoomed),
          child: _zoomed
              ? InteractiveViewer(
                  transformationController: _zoom,
                  minScale: 1,
                  maxScale: 5,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: paper,
                    ),
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: paper,
                    ),
                  ),
                ),
        ),
      );
    },
  );
}

/// The part of a browser's name tag that says the device and system, e.g.
/// "iPhone; CPU iPhone OS 16_7 like Mac OS X" (for the clue line, 3.3e).
String _shortAgent(String ua) {
  final m = RegExp(r'\(([^)]*)\)').firstMatch(ua);
  return m?.group(1) ?? ua;
}

/// The PDF is made but this screen doesn't show the preview: Safari's
/// picture couldn't be made (Print and Download below it), or the preview
/// failed ([details], with Open the PDF). Says so calmly.
class _PreviewUnavailable extends StatelessWidget {
  const _PreviewUnavailable({
    required this.message,
    this.details,
    this.showOpen = false,
    this.onOpen,
  });

  /// Shows Open the PDF (when the plugin's preview failed; Safari uses the
  /// Print and Download buttons below).
  final bool showOpen;

  final String message;

  /// The preview's error, when it failed.
  final String? details;

  /// Open the PDF; only when the preview failed (the iPhone uses the
  /// buttons below).
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.picture_as_pdf_outlined,
                size: 56,
                color: scheme.primary,
              ),
              const SizedBox(height: 14),
              Text(
                'Your sheet is ready',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              if (showOpen) ...[
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Open the PDF'),
                ),
              ],
              if (details case final d?) ...[
                const SizedBox(height: 18),
                Text(
                  'Details: $d',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
