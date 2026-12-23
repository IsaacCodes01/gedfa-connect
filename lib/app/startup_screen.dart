import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/startup_gate.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/web_start_line.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/connectivity/connectivity_provider.dart';
import 'package:gedfa_connect/core/firebase/reconnect.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/core/widgets/flag_stripe.dart';
import 'package:gedfa_connect/core/widgets/loading.dart';
import 'package:gedfa_connect/core/widgets/pitch_lines_painter.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/auth/presentation/widgets/auth_widgets.dart';
import 'package:gedfa_connect/features/dashboard/data/dashboard_providers.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/onboarding/data/intro_seen.dart';
import 'package:gedfa_connect/features/onboarding/domain/intro_pages.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:google_fonts/google_fonts.dart';

/// S3 (Isaac, 20 Dec 2026): how long the start-up screen waits for your
/// account before it says what is wrong and offers Try again.
const startupWaitLimit = Duration(seconds: 8);

/// S3: why the start-up screen can't go on. The words and icon it shows.
enum StartupTrouble {
  /// The phone has no Wi-Fi or mobile data at all.
  noInternet(
    'No internet connection',
    'Turn on your mobile data or Wi-Fi, then try again.',
    Icons.wifi_off_rounded,
  ),

  /// The phone says it is connected, but our server doesn't answer (weak
  /// signal, data bundle finished, Wi-Fi with no internet).
  connectionDropped(
    'Connection dropped',
    "We can't reach GEDFA's server. Your signal may be weak, or your data "
        'has run out.',
    Icons.signal_wifi_bad_rounded,
  );

  const StartupTrouble(this.title, this.message, this.icon);

  final String title;
  final String message;
  final IconData icon;

  /// Which one, from whether the phone has a network.
  static StartupTrouble of({required bool online}) =>
      online ? connectionDropped : noInternet;
}

/// L1 (M1) and R-a2: what a user sees when the app opens. The logo rises a
/// little (SO-b: it keeps the splash's size) from where the phone's splash
/// left it, breathes, and the app moves on once at least [startupMinimum]
/// has passed and the next screen is ready
/// (fonts and pictures loaded; the account loaded). Then the logo glides
/// into Log in (RU1), or the next screen fades in (the intro, your Home).
class StartupScreen extends ConsumerStatefulWidget {
  const StartupScreen({super.key});

  @override
  ConsumerState<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends ConsumerState<StartupScreen> {
  /// False when the start-up screen shows again later (after Log in, while
  /// your role loads): then the logo is in place at once and there is no gate.
  late final bool _opening = !ref.read(startupGateProvider);

  bool _started = false;

  /// S3: the wait has passed [startupWaitLimit]: show what is wrong.
  bool _waitedTooLong = false;
  Timer? _waitTimer;

  /// Goes up with each Try again, so the friendly lines start over.
  int _attempt = 0;

  /// The minimum time has passed and the fonts and pictures are loaded.
  bool _ready = false;
  bool _gliding = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _startWaiting();
      if (_opening) unawaited(_getReady());
    }
  }

  @override
  void dispose() {
    _waitTimer?.cancel();
    super.dispose();
  }

  /// S3: still here after [startupWaitLimit]? Then something is wrong (the
  /// router moves you on, and this screen goes away, as soon as it can).
  void _startWaiting() {
    _waitTimer?.cancel();
    _waitTimer = Timer(startupWaitLimit, () {
      if (mounted && !_gliding) setState(() => _waitedTooLong = true);
    });
  }

  /// Try again: the lines start over, your account is asked for again, and
  /// the wait starts again. S11b: Firestore is made to reconnect NOW first
  /// (it may be waiting out its back-off and would do nothing for a while).
  Future<void> _tryAgain() async {
    setState(() {
      _attempt++;
      _waitedTooLong = false;
    });
    _startWaiting();
    await reconnectFirestore(ref.read(firestoreProvider));
    if (mounted) ref.invalidate(appUserProvider);
  }

  Future<void> _getReady() async {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    // S11a: with no internet the fonts can't come: don't wait for them
    // (up to 6 s); the next screen draws them when they arrive
    final online = ref.read(isOnlineProvider).value ?? true;
    final assets = _loadFontsAndPictures();
    await Future.wait([
      Future<void>.delayed(reduceMotion ? Duration.zero : startupMinimum),
      if (online) assets,
    ]);
    if (!mounted) return;
    _ready = true;
    _leaveIfReady();
  }

  /// The next screen's fonts (Poppins) and pictures, so it doesn't draw
  /// with the wrong font and then jump. Never blocks the app: after 6 s
  /// (no connection) it goes on anyway.
  Future<void> _loadFontsAndPictures() async {
    try {
      await Future.wait([
        precacheImage(
          const AssetImage('assets/images/gedfa_logo.png'),
          context,
        ),
        precacheImage(const AssetImage(_glowAsset), context),
        precacheImage(const AssetImage('assets/images/google_g.png'), context),
        // S9: the intro's photos, so they never pop in late
        if (!ref.read(introSeenProvider))
          for (final page in introPages)
            precacheImage(AssetImage(page.photo), context),
        GoogleFonts.pendingFonts(),
      ]).timeout(const Duration(seconds: 6));
    } catch (_) {
      // A font or picture that didn't load is drawn when it arrives.
    }
  }

  /// Once ready and the app knows who is signed in: glide into Log in, or
  /// open the gate (the router then fades in the intro or your Home).
  void _leaveIfReady() {
    if (!_ready || _gliding || ref.read(startupGateProvider)) return;
    final auth = ref.read(authStateProvider);
    if (!auth.hasValue) return; // still finding out: wait
    final goingToLogin = auth.value == null && ref.read(introSeenProvider);
    if (goingToLogin) {
      setState(() => _gliding = true); // StartupView calls _glided after
    } else {
      ref.read(startupGateProvider.notifier).open();
    }
  }

  void _glided() {
    ref.read(startupGateProvider.notifier).open(glideToLogin: true);
  }

  /// Your Home's first data starts loading during the breath (RU2), so Home
  /// opens filled in. These stay loaded after the start-up screen.
  void _warmUp(UserRole? role) {
    switch (role) {
      case UserRole.faAdmin:
        ref.listen(faWaitingProvider, (_, _) {});
        ref.listen(dashboardStatsProvider, (_, _) {});
      case UserRole.teamAdmin:
        ref.listen(myTeamProvider, (_, _) {});
        ref.listen(myFixturesProvider, (_, _) {});
      case UserRole.referee:
        ref.listen(myAppointmentsProvider, (_, _) {});
        ref.listen(seasonFixturesProvider, (_, _) {});
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final appUser = ref.watch(appUserProvider);
    final failed = appUser.hasError && !appUser.isLoading;
    final online = ref.watch(isOnlineProvider).value ?? true;
    final trouble = failed || _waitedTooLong
        ? StartupTrouble.of(online: online)
        : null;
    // S11b: the internet came back while we wait: try again by itself
    ref.listen(isOnlineProvider, (before, now) {
      if (cameBackOnline(before?.value, now.value)) unawaited(_tryAgain());
    });
    if (_opening) {
      ref.listen(authStateProvider, (_, _) => _leaveIfReady());
      _warmUp(appUser.value?.role);
    }

    return StartupView(
      trouble: trouble,
      onRetry: _tryAgain,
      attempt: _attempt,
      entrance: _opening,
      // S11a: after Log in / Sign up only "Signing you in"; when the app
      // opens, the greeting once, then the lines after the web's last one
      signingIn: !_opening,
      carryOnAfter: _opening ? webStartLine() : -1,
      glideToLogin: _gliding,
      onGlided: _glided,
    );
  }
}

/// The friendly lines, in order, after the greeting (Isaac, 12 Nov 2026).
const startupLines = [
  'Warming up…',
  'Pumping the balls…',
  'Checking the team sheets…',
  'Marking the pitch lines…',
  'Calling the players in…',
  'Almost kick-off…',
];

/// "Good morning!" / "Good afternoon!" / "Good evening!" for [hour] (0–23).
String greetingFor(int hour) {
  if (hour < 12) return 'Good morning!';
  if (hour < 17) return 'Good afternoon!';
  return 'Good evening!';
}

/// How wide the phone's own splash draws the logo (R-a: `splash.png`, 728 px
/// at 4×). SO-b (Isaac, 20 Dec 2026): the start-up screen keeps exactly this
/// size, so you see one logo from the tap to the greeting; it only moves up.
const splashLogoWidth = 182.0;

/// SO-b: the gold glow, blurred once on the computer (not by the phone on
/// every frame): the logo's shape in Ghana gold, blur 12 at this size, with
/// [_glowPad] px of room on each side of the 728 px logo.
const _glowAsset = 'assets/images/gedfa_logo_glow.png';
const _glowPad = 144.0;
const _glowPictureWidth = 1016.0;

/// The logo's height for a width (the picture is 728 × 237).
double _logoHeight(double width) => width * 237 / 728;

/// The start-up look on its own (L1; R-a2 breathe, glide; S3 trouble; SO-b
/// rise without growing), so tests can build it without Firebase.
class StartupView extends StatefulWidget {
  const StartupView({
    super.key,
    this.trouble,
    this.onRetry,
    this.attempt = 0,
    this.entrance = true,
    this.glideToLogin = false,
    this.onGlided,
    this.signingIn = false,
    this.carryOnAfter = -1,
  });

  /// S11a: shown after Log in / Sign up while your role loads: the logo in
  /// the middle, the rolling ball and "Signing you in"; no greeting, no
  /// friendly lines, no gold bar. After 8 s, [trouble] as usual.
  final bool signingIn;

  /// S11a: the friendly line (index in [startupLines]) the web page's start
  /// screen showed last: after the greeting the lines carry on from the
  /// next one, not from the start. -1: from the start.
  final int carryOnAfter;

  /// S3: what is wrong (no internet, connection dropped), shown with Try
  /// again in place of the friendly lines. Null while all is well.
  final StartupTrouble? trouble;
  final VoidCallback? onRetry;

  /// Goes up with each Try again: the friendly lines start over.
  final int attempt;

  /// Rise from where the phone's splash left the logo (the app opening).
  /// False: already in place.
  final bool entrance;

  /// Becomes true when the app goes on to Log in: the logo glides up into
  /// Log in's header, then [onGlided].
  final bool glideToLogin;
  final VoidCallback? onGlided;

  @override
  State<StartupView> createState() => _StartupViewState();
}

class _StartupViewState extends State<StartupView>
    with TickerProviderStateMixin {
  // All made in initState, not lazily: a lazy one first made in dispose()
  // (the failed screen never breathes) crashes.
  late final AnimationController _rise;
  late final AnimationController _breathe;

  /// The breath, eased (0 → 1 → 0). Drives only the logo's own layer.
  late final Animation<double> _breath = CurvedAnimation(
    parent: _breathe,
    curve: Curves.easeInOut,
  );
  late final AnimationController _glide;

  late List<String> _lines = [
    greetingFor(DateTime.now().hour),
    ...startupLines.skip(
      (widget.carryOnAfter + 1).clamp(0, startupLines.length - 1),
    ),
  ];
  int _line = 0;
  Timer? _timer;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _rise =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 800),
          value: widget.entrance ? 0 : 1,
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) _startBreathing();
        });
    _breathe = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _glide = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    if (!widget.signingIn) _startLines();
  }

  void _startLines() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) {
      // The last line stays: the app is nearly ready.
      if (mounted && _line < _lines.length - 1) setState(() => _line++);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _rise.value = 1;
      _breathe.value = 0;
    } else if (_rise.value == 0 && !_rise.isAnimating) {
      _rise.forward();
    } else if (_rise.isCompleted) {
      _startBreathing();
    }
  }

  @override
  void didUpdateWidget(StartupView old) {
    super.didUpdateWidget(old);
    if (widget.glideToLogin && !old.glideToLogin) _startGlide();
    if (widget.trouble != null) _restBreath();
    if (widget.trouble == null && old.trouble != null) _startBreathing();
    if (widget.attempt != old.attempt && !widget.signingIn) {
      // Try again: the lines start over (no greeting this time)
      _lines = [...startupLines];
      _line = 0;
      _startLines();
    }
  }

  void _startBreathing() {
    if (_reduceMotion || widget.trouble != null || widget.glideToLogin) {
      return;
    }
    if (!_breathe.isAnimating) _breathe.repeat(reverse: true);
  }

  /// Stop breathing, settling gently to the logo's normal size.
  void _restBreath() {
    if (_reduceMotion) {
      _breathe.value = 0;
    } else {
      _breathe.animateTo(0, duration: const Duration(milliseconds: 250));
    }
  }

  Future<void> _startGlide() async {
    _restBreath();
    if (_reduceMotion) {
      _glide.value = 1;
    } else {
      await _glide.forward();
    }
    if (mounted) widget.onGlided?.call();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _rise.dispose();
    _breathe.dispose();
    _glide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final top = MediaQuery.paddingOf(context).top;
    final pageColor = Theme.of(context).scaffoldBackgroundColor;

    return Scaffold(
      // The phone's splash colour, so the first frame matches it exactly
      backgroundColor: AppColors.heroDark,
      body: LayoutBuilder(
        builder: (context, box) => AnimatedBuilder(
          // The breath is not here: it moves only the logo's own layer
          // (SO-b), so the rest of the screen isn't redrawn 60 times a second
          animation: Listenable.merge([_rise, _glide]),
          builder: (context, _) {
            final w = box.maxWidth;
            final h = box.maxHeight;
            final rise = Curves.easeOutCubic.transform(_rise.value);
            final glide = Curves.easeInOutCubic.transform(_glide.value);

            // The logo: the splash's size in the middle → the same size a
            // little higher (SO-b) → Log in's header (RU1).
            const restWidth = splashLogoWidth;
            final logoWidth = lerpDouble(
              restWidth,
              AuthScaffold.loginLogoWidth,
              glide,
            )!;
            // S11a: signing in, the logo stays in the middle
            final restCenter = widget.signingIn ? h / 2 : h * 0.40;
            final logoCenter = lerpDouble(
              lerpDouble(h / 2, restCenter, rise),
              AuthScaffold.heroCenterY(top, AuthScaffold.loginHeroHeight),
              glide,
            )!;

            // The stripe: slides down at the top, then settles under Log
            // in's header.
            final headerBottom = top + AuthScaffold.loginHeroHeight;
            final stripeTop = lerpDouble(-6 * (1 - rise), headerBottom, glide)!;
            final stripeHeight = lerpDouble(
              6,
              AuthScaffold.stripeHeight,
              glide,
            )!;

            final wordsShown =
                Curves.easeOut.transform(
                  ((_rise.value - 0.4) / 0.6).clamp(0, 1),
                ) *
                (1 - glide);
            final wordsTop =
                restCenter +
                _logoHeight(restWidth) / 2 +
                (widget.signingIn ? 22 : 26);

            return Stack(
              children: [
                // The blue gradient fades in over the splash's navy
                Positioned.fill(
                  child: Opacity(
                    // S11a: signing in stays on the plain navy
                    opacity: widget.signingIn ? 0 : rise * (1 - glide),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: dark
                              ? AppColors.darkHeroGradient
                              : AppColors.heroGradient,
                        ),
                      ),
                    ),
                  ),
                ),
                // Gliding to Log in: its pitch lines and its page colour
                if (glide > 0) ...[
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: headerBottom,
                    child: Opacity(
                      opacity: glide,
                      child: const CustomPaint(painter: PitchLinesPainter()),
                    ),
                  ),
                  Positioned(
                    top: headerBottom + AuthScaffold.stripeHeight,
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Opacity(
                      opacity: glide,
                      child: ColoredBox(color: pageColor),
                    ),
                  ),
                ],
                Positioned(
                  top: stripeTop,
                  left: 0,
                  right: 0,
                  child: FlagStripe(height: stripeHeight),
                ),
                Positioned(
                  left: (w - logoWidth) / 2,
                  top: logoCenter - _logoHeight(logoWidth) / 2,
                  width: logoWidth,
                  child: RepaintBoundary(
                    child: _BreathingLogo(width: logoWidth, breath: _breath),
                  ),
                ),
                Positioned(
                  top: wordsTop,
                  left: 30,
                  right: 30,
                  child: Opacity(
                    opacity: wordsShown,
                    child: Transform.translate(
                      offset: Offset(0, 10 * (1 - rise)),
                      child: widget.signingIn
                          ? _SigningIn(
                              trouble: widget.trouble,
                              onRetry: widget.onRetry,
                            )
                          : _Words(
                              trouble: widget.trouble,
                              line: _lines[_line],
                              lineKey: '${widget.attempt}-$_line',
                              onRetry: widget.onRetry,
                            ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 22,
                  left: 0,
                  right: 0,
                  child: Opacity(
                    opacity: widget.signingIn ? 0 : rise * (1 - glide),
                    child: Text(
                      'Season ${Season.label(Season.current)}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The logo with its soft gold glow (SO-b). The breath swells the logo 5 %
/// and fades the ready-made glow picture in and out: both are done by the
/// graphics chip on the logo's own layer (`ScaleTransition`,
/// `FadeTransition`), with no rebuild and no blur on the phone.
class _BreathingLogo extends StatelessWidget {
  const _BreathingLogo({required this.width, required this.breath});

  final double width;

  /// 0 (at rest) → 1 (full breath).
  final Animation<double> breath;

  static const _asset = 'assets/images/gedfa_logo.png';

  @override
  Widget build(BuildContext context) {
    final scale = width / 728; // the logo picture is 728 px wide
    return ScaleTransition(
      scale: breath.drive(Tween(begin: 1, end: 1.05)),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: -_glowPad * scale,
            top: -_glowPad * scale,
            width: _glowPictureWidth * scale,
            child: FadeTransition(
              opacity: breath.drive(Tween(begin: 0, end: 0.45)),
              child: Image.asset(
                _glowAsset,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
              ),
            ),
          ),
          Image.asset(
            _asset,
            width: width,
            fit: BoxFit.contain,
            semanticLabel: 'GEDFA, Gomoa East District Football Association',
            errorBuilder: (_, _, _) => const Text(
              'GEDFA',
              style: TextStyle(
                color: Colors.white,
                fontSize: 40,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Under the logo: the name, then the friendly line and the gold bar; or
/// (S3) what is wrong, with Try again. The two fade into each other.
class _Words extends StatelessWidget {
  const _Words({
    required this.trouble,
    required this.line,
    required this.lineKey,
    required this.onRetry,
  });

  final StartupTrouble? trouble;
  final String line;
  final String lineKey;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final trouble = this.trouble;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Gedfa Connect',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0, 0.04),
                end: Offset.zero,
              ).animate(a),
              child: child,
            ),
          ),
          // Both start at the top, so the name above never moves
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topCenter,
            children: [...previous, ?current],
          ),
          child: trouble == null
              ? _Loading(
                  key: const ValueKey('loading'),
                  line: line,
                  lineKey: lineKey,
                )
              : _Trouble(
                  key: ValueKey(trouble),
                  trouble: trouble,
                  onRetry: onRetry,
                ),
        ),
      ],
    );
  }
}

/// S11a: after Log in / Sign up, while your role loads: the rolling ball
/// (white, gold ring, like the web start) and "Signing you in"; or, after
/// 8 s, what is wrong with Try again.
class _SigningIn extends StatelessWidget {
  const _SigningIn({required this.trouble, required this.onRetry});

  final StartupTrouble? trouble;
  final VoidCallback? onRetry;

  static const words = 'Signing you in...';

  @override
  Widget build(BuildContext context) {
    final trouble = this.trouble;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [...previous, ?current],
      ),
      child: trouble == null
          ? const Column(
              key: ValueKey('signing-in'),
              mainAxisSize: MainAxisSize.min,
              children: [
                RollingBall(
                  size: 32,
                  color: Colors.white,
                  ringColor: AppColors.ghanaGold,
                  trackColor: AppColors.glassWhite,
                ),
                SizedBox(height: 10),
                Text(
                  words,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            )
          : _Trouble(
              key: ValueKey(trouble),
              trouble: trouble,
              onRetry: onRetry,
            ),
    );
  }
}

/// The friendly line (changing every 2 s) and the gold bar.
class _Loading extends StatelessWidget {
  const _Loading({super.key, required this.line, required this.lineKey});

  final String line;
  final String lineKey;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 24,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 0.3),
                    end: Offset.zero,
                  ).animate(a),
                  child: child,
                ),
              ),
              child: Text(
                line,
                key: ValueKey(lineKey),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: const SizedBox(
              width: 160,
              child: LinearProgressIndicator(
                minHeight: 4,
                color: AppColors.ghanaGold,
                backgroundColor: AppColors.glassWhite,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// S3: "No internet connection" / "Connection dropped", a line that says
/// what to do, and Try again.
class _Trouble extends StatelessWidget {
  const _Trouble({super.key, required this.trouble, required this.onRetry});

  final StartupTrouble trouble;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              color: AppColors.glassWhite,
              shape: BoxShape.circle,
            ),
            child: Icon(trouble.icon, color: AppColors.ghanaGold, size: 28),
          ),
          const SizedBox(height: 12),
          Text(
            trouble.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            trouble.message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: onRetry,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(160, 44),
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white70, width: 1.5),
            ),
            child: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}
