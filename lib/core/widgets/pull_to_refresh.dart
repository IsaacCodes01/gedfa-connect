import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/connectivity/connectivity_provider.dart';
import 'package:gedfa_connect/core/constants/firestore_paths.dart';
import 'package:gedfa_connect/core/firebase/reconnect.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';

/// S11e (Isaac, 23 Dec 2026): pull a main list down to fetch it again.
///
/// One shared piece for every role's main lists (Homes, Fixtures, the
/// referee's Matches, Squad, Profiles, Teams, Players, Notifications):
/// the GEDFA ball comes down with the finger, spins while the page is
/// asked for again, then "Up to date". Offline it never spins for
/// nothing: a dark pill says so and the page springs back. On a laptop
/// (a mouse can't pull) [RefreshButton] does the same from the app bar.

/// How a refresh ended.
enum RefreshResult { done, offline, failed }

/// The longest the ball spins before "Couldn't refresh".
const refreshLimit = Duration(seconds: 8);

/// The shortest spin, so a fast answer still reads as "it refreshed".
const refreshMinimum = Duration(milliseconds: 700);

/// How long the little note (Up to date, offline, couldn't) stays.
const refreshNoteTime = Duration(seconds: 2);

const refreshedWords = 'Up to date · just now';
const refreshOfflineWords = "You're offline · showing what you saw last";
const refreshFailedWords = "Couldn't refresh. Check the internet.";

/// Reconnects and asks the server one tiny question; true = it answered
/// within [limit]. A provider so tests can answer without Firebase.
typedef ServerReach = Future<bool> Function(Duration limit);

final serverReachProvider = Provider<ServerReach>((ref) {
  final db = ref.watch(firestoreProvider);
  return (limit) => reachServer(db, limit);
});

/// Turns Firestore's network off and on (past its back-off, S11b), then
/// reads the league settings from the server (any signed-in user may):
/// an answer, even a refusal, means the internet works.
Future<bool> reachServer(FirebaseFirestore db, Duration limit) async {
  final watch = Stopwatch()..start();
  await reconnectFirestore(db);
  final left = limit - watch.elapsed;
  if (left <= Duration.zero) return false;
  try {
    await db
        .doc(FirestorePaths.leagueSettings)
        .get(const GetOptions(source: Source.server))
        .timeout(left);
    return true;
  } on TimeoutException {
    return false;
  } on FirebaseException catch (e) {
    return e.code != 'unavailable';
  } catch (_) {
    return false;
  }
}

/// Fetches [lists] again: offline → nothing to do; otherwise reconnect,
/// ask the server, and invalidate the page's live lists (they keep showing
/// what they had until the new answer arrives, no skeleton flash).
///
/// Give the leaf lists the page shows, not the ones others wait on
/// (`myTeamProvider`, `appUserProvider`): those would make every list
/// under them load again from nothing.
Future<RefreshResult> refreshLiveLists(
  ProviderContainer container,
  List<ProviderOrFamily> lists,
) async {
  if (container.read(isOnlineProvider).value == false) {
    return RefreshResult.offline;
  }
  final watch = Stopwatch()..start();
  final reached = await container.read(serverReachProvider)(refreshLimit);
  for (final list in lists) {
    container.invalidate(list);
  }
  final rest = refreshMinimum - watch.elapsed;
  if (rest > Duration.zero) await Future<void>.delayed(rest);
  return reached ? RefreshResult.done : RefreshResult.failed;
}

/// Wrap a page's body (its main scrolling list) in this. Short lists can
/// be pulled too (always scrollable), on Android, the web home-screen app
/// and iPhone Safari alike; it only pulls from the top.
class PullToRefresh extends ConsumerStatefulWidget {
  const PullToRefresh({super.key, required this.lists, required this.child});

  /// The live lists to fetch again (providers or whole families).
  final List<ProviderOrFamily> lists;
  final Widget child;

  @override
  ConsumerState<PullToRefresh> createState() => _PullToRefreshState();
}

class _PullToRefreshState extends ConsumerState<PullToRefresh>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin;
  RefreshIndicatorStatus? _status;
  bool _tracking = false;
  double _pull = 0;
  bool _offline = false;
  RefreshResult? _note;
  bool _noteShown = false;
  Timer? _noteTimer;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void dispose() {
    _noteTimer?.cancel();
    _spin.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final container = ProviderScope.containerOf(context, listen: false);
    if (container.read(isOnlineProvider).value == false) {
      setState(() => _offline = true);
      _showNote(RefreshResult.offline);
      return;
    }
    unawaited(_spin.repeat());
    final result = await refreshLiveLists(container, widget.lists);
    if (!mounted) return;
    _spin.stop();
    _showNote(result);
  }

  void _showNote(RefreshResult result) {
    _noteTimer?.cancel();
    setState(() {
      _note = result;
      _noteShown = true;
    });
    _noteTimer = Timer(refreshNoteTime, () {
      if (mounted) setState(() => _noteShown = false);
    });
  }

  void _onStatus(RefreshIndicatorStatus? status) {
    setState(() {
      _status = status;
      if (status == null) {
        _pull = 0;
        _offline = false;
      }
    });
  }

  /// Follows the finger like RefreshIndicator does (its own drag maths is
  /// private), only to place the ball.
  bool _track(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    final atTop = n.metrics.extentBefore == 0;
    var pull = _pull;
    if (n is ScrollStartNotification) {
      _tracking = atTop && n.dragDetails != null;
      pull = 0;
    } else if (!_tracking) {
      return false;
    } else if (n is OverscrollNotification) {
      pull -= n.overscroll;
    } else if (n is ScrollUpdateNotification) {
      pull = atTop ? pull - (n.scrollDelta ?? 0) : 0;
    } else if (n is ScrollEndNotification) {
      _tracking = false;
    }
    pull = math.max(0, pull);
    if (pull != _pull) setState(() => _pull = pull);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    // Kept alive here, so a pull knows at once whether the phone is online
    ref.watch(isOnlineProvider);
    final behaviour = ScrollConfiguration.of(context);
    final physics = AlwaysScrollableScrollPhysics(
      parent: behaviour.getScrollPhysics(context),
    );

    return LayoutBuilder(
      builder: (context, box) {
        // RefreshIndicator arms at a sixth of the height (a quarter, over
        // its 1.5 size factor): the ring is full there.
        final armAt = math.max(box.maxHeight / 6, 1.0);
        final progress = (_pull / armAt).clamp(0.0, 1.0);
        final refreshing = _status == RefreshIndicatorStatus.refresh;
        final pulling =
            _status == RefreshIndicatorStatus.drag ||
            _status == RefreshIndicatorStatus.armed;
        final ballShown = !_offline && (pulling || refreshing);
        final top = refreshing ? 20.0 : -44 + progress * 84;

        return Stack(
          fit: StackFit.expand,
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: _track,
              child: RefreshIndicator.noSpinner(
                onRefresh: _refresh,
                onStatusChange: _onStatus,
                child: ScrollConfiguration(
                  behavior: behaviour.copyWith(physics: physics),
                  child: widget.child,
                ),
              ),
            ),
            Positioned(
              top: top,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  key: const ValueKey('pullBall'),
                  duration: const Duration(milliseconds: 200),
                  opacity: ballShown
                      ? (refreshing ? 1 : (progress * 1.6).clamp(0.0, 1.0))
                      : 0,
                  child: Column(
                    children: [
                      AnimatedBuilder(
                        animation: _spin,
                        builder: (_, _) => RefreshBall(
                          progress: progress,
                          spin: refreshing ? _spin.value : null,
                        ),
                      ),
                      if (pulling && progress > 0.25)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            _status == RefreshIndicatorStatus.armed
                                ? 'Release to refresh'
                                : 'Pull to refresh',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (_note != null) _NotePlace(result: _note!, shown: _noteShown),
          ],
        );
      },
    );
  }
}

/// The white disc with the gold ring and the rolling ball (approved:
/// "our rolling ball"). [progress] fills the ring while pulling; [spin]
/// (0 to 1, repeating) turns it while refreshing.
class RefreshBall extends StatelessWidget {
  const RefreshBall({super.key, required this.progress, this.spin});

  final double progress;
  final double? spin;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final turning = spin;
    final ballTurns = turning == null ? progress * 0.8 : turning * 1.2;
    return Material(
      key: const ValueKey('refreshBall'),
      color: dark ? AppColors.darkSurface : Colors.white,
      shape: const CircleBorder(),
      elevation: 4,
      shadowColor: Colors.black38,
      child: SizedBox(
        width: 40,
        height: 40,
        child: CustomPaint(
          painter: _RingPainter(
            track: dark ? AppColors.darkTrack : AppColors.track,
            arc: AppColors.goldDeep,
            start: turning ?? 0,
            sweep: turning == null ? progress * 0.8 : 0.28,
          ),
          child: Center(
            child: Transform.rotate(
              angle: ballTurns * 2 * math.pi,
              child: Icon(
                Icons.sports_soccer_rounded,
                size: 18,
                color: dark ? AppColors.darkInk : AppColors.navy,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.track,
    required this.arc,
    required this.start,
    required this.sweep,
  });

  final Color track;
  final Color arc;

  /// Both in turns (1 = all the way round).
  final double start;
  final double sweep;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.shortestSide / 2 - 5,
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * math.pi, false, line..color = track);
    if (sweep > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2 + start * 2 * math.pi,
        sweep * 2 * math.pi,
        false,
        line..color = arc,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.start != start ||
      old.sweep != sweep ||
      old.track != track ||
      old.arc != arc;
}

/// Offline: the dark pill at the top. Done / couldn't: the navy pill at
/// the bottom (as drawn in the S11e mockup).
class _NotePlace extends StatelessWidget {
  const _NotePlace({required this.result, required this.shown});

  final RefreshResult result;
  final bool shown;

  @override
  Widget build(BuildContext context) {
    final atTop = result == RefreshResult.offline;
    final pill = RefreshNote(result: result);
    return Positioned(
      top: atTop ? 14 : null,
      bottom: atTop ? null : 16,
      left: 16,
      right: 16,
      child: IgnorePointer(
        child: AnimatedSlide(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          offset: shown ? Offset.zero : Offset(0, atTop ? -1.5 : 1.5),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 250),
            opacity: shown ? 1 : 0,
            child: Center(child: pill),
          ),
        ),
      ),
    );
  }
}

/// The small pill that says how a refresh ended.
class RefreshNote extends StatelessWidget {
  const RefreshNote({super.key, required this.result});

  final RefreshResult result;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (icon, colour, words) = switch (result) {
      RefreshResult.done => (
        Icons.check_circle_rounded,
        AppColors.darkGreen,
        refreshedWords,
      ),
      RefreshResult.offline => (
        Icons.wifi_off_rounded,
        AppColors.ghanaGold,
        refreshOfflineWords,
      ),
      RefreshResult.failed => (
        Icons.cloud_off_rounded,
        AppColors.ghanaGold,
        refreshFailedWords,
      ),
    };
    final background = dark
        ? AppColors.darkNavPill
        : (result == RefreshResult.offline ? AppColors.ink : AppColors.navy);
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(99),
          boxShadow: const [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 18,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: colour),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  words,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Laptops only (Isaac: a mouse can't pull): a ↻ in the app bar that does
/// the same refresh and says how it went in a toast. Shows nothing on a
/// phone or tablet, so every screen can always put it in.
class RefreshButton extends ConsumerStatefulWidget {
  const RefreshButton({super.key, required this.lists});

  final List<ProviderOrFamily> lists;

  @override
  ConsumerState<RefreshButton> createState() => _RefreshButtonState();
}

class _RefreshButtonState extends ConsumerState<RefreshButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _busy = true);
    unawaited(_spin.repeat());
    final result = await refreshLiveLists(container, widget.lists);
    if (!mounted) return;
    _spin
      ..stop()
      ..reset();
    setState(() => _busy = false);
    switch (result) {
      case RefreshResult.done:
        AppToast.success(context, refreshedWords);
      case RefreshResult.offline:
        AppToast.warning(context, refreshOfflineWords);
      case RefreshResult.failed:
        AppToast.error(context, refreshFailedWords);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(isOnlineProvider);
    if (screenSizeOf(context) != ScreenSize.expanded) {
      return const SizedBox.shrink();
    }
    return IconButton(
      key: const ValueKey('refreshButton'),
      tooltip: 'Refresh',
      onPressed: _busy ? null : _go,
      icon: RotationTransition(
        turns: _spin,
        child: const Icon(Icons.refresh_rounded),
      ),
    );
  }
}
