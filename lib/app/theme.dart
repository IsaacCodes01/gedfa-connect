import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gedfa_connect/core/widgets/gold_edge_pill.dart';

class AppColors {
  AppColors._();

  // Brand
  static const brandBlue = Color(0xFF1E88E5);
  static const deepBlue = Color(0xFF1259A8);
  static const heroDark = Color(0xFF0F2A4A);

  /// The app bar (R-c, N1): solid navy, a shade deeper in dark mode. The
  /// Ghana stripe sits under it (`GedfaAppBar`).
  static const navy = heroDark;
  static const darkNavy = Color(0xFF081A30);
  static const ghanaRed = Color(0xFFCE1126);
  static const ghanaGold = Color(0xFFFCD116);
  static const ghanaGreen = Color(0xFF006B3F);

  // Light mode
  static const ink = Color(0xFF0F1B2D);
  static const muted = Color(0xFF4A5A70);
  static const background = Color(0xFFEEF3F9);
  static const border = Color(0xFFC9D5E2);

  // Dark mode
  static const darkBackground = Color(0xFF0B1626);
  static const darkSurface = Color(0xFF13233A);
  static const darkField = Color(0xFF0F1D31);
  static const darkInk = Color(0xFFE8EEF6);
  static const darkMuted = Color(0xFF9FB0C4);
  static const darkBorder = Color(0xFF2A3F5C);
  static const darkPrimary = Color(0xFF4FA3F7);
  static const darkGreen = Color(0xFF5BD39A);
  static const darkLink = Color(0xFF7DBBFA);

  // Navigation (bottom bar / rail): pill behind the selected tab
  static const navPill = Color(0xFFDCEAF9);
  static const darkNavPill = Color(0xFF1E3A5F);

  // Status badges
  static const approvedBg = Color(0xFFE3F2EA);
  static const approvedText = Color(0xFF00502F);
  static const pendingBg = Color(0xFFFFF6CC);
  static const pendingText = Color(0xFF5C4700);
  static const rejectedBg = Color(0xFFFDE7EA);
  static const rejectedText = Color(0xFFA10E1F);

  // Status badges in dark mode, and the thin line on a status card (R-e1)
  static const darkApprovedBg = Color(0xFF123D2B);
  static const darkApprovedText = Color(0xFF7BE3B0);
  static const approvedLine = Color(0xFF1E8E5A);
  static const darkApprovedLine = Color(0xFF2E7D57);
  static const darkPendingBg = Color(0xFF3D3410);
  static const darkPendingText = Color(0xFFF5D25B);
  static const darkRejectedBg = Color(0xFF4A1820);
  static const darkRejectedText = Color(0xFFFF9DA6);

  // Info: blue notes, hints and tags (R-e1)
  static const infoBg = Color(0xFFE3EEFA);
  static const infoText = Color(0xFF0B3F7A);
  static const darkInfoBg = Color(0xFF1E3A5F);
  static const darkInfoText = Color(0xFFCFE4FB);

  // Danger: suspensions, corrections, Remove (R-e1). Red is for errors and
  // removing only (R7).
  static const dangerText = Color(0xFF8C1022);
  static const darkDangerText = Color(0xFFFF9AA5);
  static const darkDangerFill = Color(0xFFC8283A);
  static const error = Color(0xFFB3122A);
  static const darkError = Color(0xFFFF8A94);

  // Gold: the selected mark, highlights, waiting (R7)
  static const onGold = Color(0xFF3A2C00); // text on a gold bubble
  static const goldInk = Color(0xFF8A6A00);
  static const goldBg = Color(0xFFFFF4C2);
  static const goldDeep = Color(0xFFE0A800);
  static const goldDark = Color(0xFFC99700);

  // Green and red for progress bars and charts (the bright end)
  static const greenInk = Color(0xFF00703F);
  static const greenGlow = Color(0xFF2FB67A);
  static const redGlow = Color(0xFFFF6B78);

  // Tracks (empty bars, shimmer), segmented switches, soft fills
  static const track = Color(0xFFE6EDF5);
  static const darkTrack = Color(0xFF1B2F4B);
  static const trackSoft = Color(0xFFE3EAF2);
  static const segmentTrack = Color(0xFFDCE6F2);
  static const darkSegmentOn = Color(0xFF24476E);
  static const darkChoiceFill = Color(0xFF16304F);

  /// The soft shadow under photos and the intro pictures
  static const softShadow = Color(0x38000000);

  /// A stronger shadow: the intro picture, the crests on Match details
  static const deepShadow = Color(0x55000000);

  // Soft fills: a picked choice, an unread note, the shimmer's light (R-e2)
  static const softFill = Color(0xFFF3F7FB);
  static const darkSoftFill = Color(0xFF172C47);
  static const darkShimmer = Color(0xFF24406A);

  /// White glass on the navy start-up screen
  static const glassWhite = Color(0x2EFFFFFF);

  /// The dark veil behind the Sending sheet
  static const scrim = Color(0x8C081220);

  // Thin borders on info, gold and danger boxes (R-e2)
  static const infoLine = Color(0xFF9DBBDD);
  static const darkInfoLine = Color(0xFF3F6690);
  static const goldLine = Color(0xFFEAD27A);
  static const darkGoldLine = Color(0xFF6B5A1C);
  static const dangerLine = Color(0xFFE9B7C0);
  static const darkDangerLine = Color(0xFF7A2A36);

  // Violet: Gala and the FA's tiles (also `AccentTone.violet`)
  static const violetBg = Color(0xFFECE8FB);
  static const violetInk = Color(0xFF5B3FC4);
  static const darkVioletBg = Color(0xFF2A2450);
  static const darkVioletInk = Color(0xFFB6A6FF);
  static const violetGlow = Color(0xFF8E77F0);

  // SO-c: the More screen's solid icon squares (each kind its own colour;
  // blue = deepBlue, green = greenInk, gold = goldInk are reused)
  static const tileOrange = Color(0xFFC2410C);
  static const tileViolet = Color(0xFF7C3AED);

  /// The gold square on a Home tile (MT8).
  static const tileGold = Color(0xFFC9A000);
  static const tileTeal = Color(0xFF0E7490);
  static const tileSlate = Color(0xFF475569);
  static const tileGrey = Color(0xFF64748B);

  // MS-a: Settings › Data saver's little "photos in lists" preview
  static const photoSkin = Color(0xFFD9B38C);
  static const photoBackA = Color(0xFF8A6A3A);
  static const photoBackB = Color(0xFF5B4636);
  static const photoBackC = Color(0xFF6E5040);

  // BK2: WhatsApp's own green, behind its logo in Help & contact
  static const whatsAppGreen = Color(0xFF25D366);

  // MS-c: the Juvenile screening summary card (violet) and the teal
  // "Referee" tag on People and roles
  static const violetDeep = Color(0xFF2A1A6B);
  static const darkVioletDeep = Color(0xFF1A1045);
  static const darkVioletMid = Color(0xFF4A2FA8);
  static const violetGradient = [violetDeep, violetInk, tileViolet];
  static const darkVioletGradient = [darkVioletDeep, violetDeep, darkVioletMid];
  static const tealBg = Color(0xFFDCEFF3);
  static const darkTealBg = Color(0xFF123A45);
  static const darkTealInk = Color(0xFF7FD3E6);

  // MS-d Help & contact: the soft tinted Call / WhatsApp / Email cards
  static const callTint = Color(0xFFE3F4EA);
  static const callLine = Color(0xFFBFE3CD);
  static const chatTint = Color(0xFFDDF7E4);
  static const chatLine = Color(0xFFB5EBC4);
  static const mailTint = Color(0xFFFDECEE);
  static const mailLine = Color(0xFFF5C6CC);
  static const darkCallTint = Color(0xFF15372A);
  static const darkCallLine = Color(0xFF235C44);
  static const darkChatTint = Color(0xFF143A26);
  static const darkChatLine = Color(0xFF1F6B40);
  static const darkMailTint = Color(0xFF3A1A20);
  static const darkMailLine = Color(0xFF6B2A35);

  // Headers: Match details (coming up / played or off) and a cup's page
  static const matchHeroBlue = [
    Color(0xFF2E7BD6),
    Color(0xFF12407A),
    darkNavy,
  ];
  static const matchHeroGrey = [
    Color(0xFF3A5C7E),
    Color(0xFF1B3350),
    darkNavy,
  ];
  static const cupGradient = [Color(0xFF7A5E00), Color(0xFF2B2200)];

  // Dashboard (2.12): softer card border, and the header gradient
  static const cardBorder = Color(0xFFDCE5EF);
  static const darkCardBorder = Color(0xFF22385A);
  static const heroGradient = [heroDark, deepBlue, brandBlue];
  static const darkHeroBlue = Color(0xFF15467F);

  // Season stats (HT7), always on navy: away sides, the quiet words
  static const statBlue = Color(0xFF8FC4FA);
  static const onNavySoft = Color(0xFFC5D6EA);

  // The pictures to share (HT8)
  static const pictureNight = Color(0xFF0B1F38);
  static const pictureSide = Color(0x80050E1B);
  static const pictureBlue = Color(0xFF1E6FC4);
  // The light ones (Season Stats 2, look B): the sheet, the quiet words
  static const pictureMist = Color(0xFFEDF3FA);
  static const pictureInkSoft = Color(0xFF33425A);
  static const pictureGold = Color(0xFFFFE26A);

  /// The strip with the club's name, and the sky behind one big photo.
  static const pictureBand = Color(0x6B050E1B);
  static const pictureSkyLight = Color(0xFF8FB4DC);
  static const pictureSkyDeep = Color(0xFF3E6EA5);

  /// The blue behind GEDFA's own logo.
  static const gedfaBlue = Color(0xFF0086FC);
  static const darkHeroGradient = [
    Color(0xFF081A30),
    heroDark,
    darkHeroBlue,
  ];

  // MT-b (mockup MT2): the light-gold glass box in dark mode, the "all
  // caught up" picture (a soft blue disc, a white tray with a shadow) and
  // the green edge of an approved card in dark mode
  static const darkGoldGlass = Color(0x38FCD116);
  static const darkGoldGlassInk = Color(0xFFFFE58A);
  static const discLight = Color(0xFFE1ECFA);
  static const discShade = Color(0xFFC9DCF5);
  static const darkDiscShade = Color(0xFF142B47);
  static const trayShadow = Color(0x2E0F2A4A);
  static const darkApprovedEdge = Color(0xFF3FBF7F);

  // MT-d (mockup MT4e): the Today card beside the season card (navy to
  // teal; violet to blue for Juvenile), its live dot, and a red glass box
  static const todayTeal = Color(0xFF0D5C6E);
  static const todayCyan = Color(0xFF1590A8);
  static const todayGradient = [heroDark, todayTeal, todayCyan];
  static const darkTodayGradient = [darkNavy, Color(0xFF0B3F4C), todayTeal];
  static const todayVioletMid = Color(0xFF47309E);
  static const todayVioletBlue = Color(0xFF2F7FB0);
  static const todayVioletGradient = [
    violetDeep,
    todayVioletMid,
    todayVioletBlue,
  ];
  static const darkTodayVioletGradient = [
    darkVioletDeep,
    violetDeep,
    Color(0xFF1F5578),
  ];
  static const glassRed = Color(0x38FF9DA6);
  static const glassRedInk = Color(0xFFFFD3D8);

  // MT-g (mockup MT4b): the FA's Results card (green), the navy date strip
  // of a result card in dark mode, and a draw's grey circle
  static const resultsGreenDeep = Color(0xFF06331F);
  static const resultsGreenLight = Color(0xFF1E9E5E);
  static const resultsGradient = [resultsGreenDeep, greenInk, resultsGreenLight];
  static const darkResultsGradient = [
    Color(0xFF03200F),
    resultsGreenDeep,
    Color(0xFF0B5A33),
  ];

  /// Player profiles' card (MT-k, MT7): Ghana green into navy, so Profiles
  /// looks apart from the Squad.
  static const profilesGradient = [resultsGreenDeep, heroDark, deepBlue];
  static const darkResultStrip = Color(0xFF1B3354);

  // MT-i (mockup MT5): the Squad's summary boxes (green, the one chosen),
  // the photo cards' number bubble and the backgrounds behind a player
  // with no photo (navy at the bottom)
  static const glassGreen = Color(0x385BD39A);
  static const glassGreenInk = Color(0xFFC9F5DD);
  static const glassChosen = Color(0x42FFFFFF);
  static const numberBubble = Color(0xD90F2A4A);
  static const photoTones = [
    Color(0xFF3B5B85),
    Color(0xFF56708F),
    Color(0xFF2F4F6F),
    Color(0xFF6B4F3A),
    Color(0xFF4B5D6B),
    Color(0xFF365F5A),
  ];

  // 4a1 (mockup 4a-match-report): the drawn match icons (cards, the red
  // ball of an own goal, the substitution arrows) and the scoreboard's
  // flipping number cards
  static const cardYellowLine = Color(0xFFB98F00);
  static const cardRed = Color(0xFFD3122A);
  static const cardRedLine = Color(0xFF8E0C1B);
  static const subOn = Color(0xFF12935A);
  static const subOff = Color(0xFFDB2B40);
  static const flapTop = [Color(0xFF2A4D79), Color(0xFF1F3E64)];
  static const flapBottom = [Color(0xFF17304F), Color(0xFF1C395D)];
  static const flapEdge = Color(0xFF4A6E9C);
  static const flapShadow = Color(0xFF040C17);
  static const boardSoft = Color(0xFFB9C8DA);
}

/// The coloured icon chips on the dashboard (2.12): a soft background
/// with a stronger icon colour, one pair for light and one for dark mode.
enum AccentTone {
  blue(Color(0xFFE3EEFB), Color(0xFF1259A8), Color(0xFF17345A),
      Color(0xFF7DBBFA)),
  violet(AppColors.violetBg, AppColors.violetInk, AppColors.darkVioletBg,
      AppColors.darkVioletInk),
  green(Color(0xFFE3F2EA), Color(0xFF00703F), Color(0xFF12382B),
      Color(0xFF5BD39A)),
  gold(Color(0xFFFFF4C2), Color(0xFF8A6A00), Color(0xFF3A3110),
      Color(0xFFFCD116)),
  red(Color(0xFFFDE7EA), Color(0xFFB3122A), Color(0xFF3D1820),
      Color(0xFFFF8A94)),
  // Nothing to do now (no match yet; waiting on the FA): the track colour
  grey(Color(0xFFE6EDF5), Color(0xFF4A5A70), Color(0xFF1B2F4B),
      Color(0xFF9FB0C4));

  const AccentTone(this._bg, this._fg, this._darkBg, this._darkFg);

  final Color _bg;
  final Color _fg;
  final Color _darkBg;
  final Color _darkFg;

  Color background(bool isDark) => isDark ? _darkBg : _bg;
  Color foreground(bool isDark) => isDark ? _darkFg : _fg;

  /// The solid square of a Home tile, and its soft wash (MT8).
  Color get solid => switch (this) {
    blue => AppColors.deepBlue,
    violet => AppColors.tileViolet,
    green => AppColors.greenInk,
    gold => AppColors.tileGold,
    red => AppColors.ghanaRed,
    grey => AppColors.tileGrey,
  };
}

class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;

    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.brandBlue,
      brightness: brightness,
    ).copyWith(
      primary: isDark ? AppColors.darkPrimary : AppColors.deepBlue,
      onPrimary: isDark ? const Color(0xFF06121F) : Colors.white,
      surface: isDark ? AppColors.darkSurface : Colors.white,
      onSurface: isDark ? AppColors.darkInk : AppColors.ink,
      onSurfaceVariant: isDark ? AppColors.darkMuted : AppColors.muted,
      outline: isDark ? AppColors.darkBorder : AppColors.border,
      error: isDark ? const Color(0xFFFF8A94) : const Color(0xFFB3122A),
    );

    final navActive = isDark ? AppColors.darkLink : AppColors.deepBlue;
    final cardBorder = isDark ? AppColors.darkCardBorder : AppColors.cardBorder;
    // Buttons: a little less space at the sides, so their words fit on
    // one line when buttons share a row (with `OneLine`)
    const buttonPadding = EdgeInsets.symmetric(horizontal: 18);
    final navPill = isDark ? AppColors.darkNavPill : AppColors.navPill;

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor:
          isDark ? AppColors.darkBackground : AppColors.background,
    );

    final textTheme = GoogleFonts.poppinsTextTheme(base.textTheme).apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );

    OutlineInputBorder outline(Color color, double width) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );
    }

    return base.copyWith(
      textTheme: textTheme.copyWith(
        headlineMedium: textTheme.headlineMedium
            ?.copyWith(fontSize: 24, fontWeight: FontWeight.w600),
        titleLarge: textTheme.titleLarge
            ?.copyWith(fontSize: 20, fontWeight: FontWeight.w600),
      ),
      // R-c (N1): solid navy, the Ghana stripe under it in GedfaAppBar
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? AppColors.darkNavy : AppColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.poppins(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? AppColors.darkField : Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        enabledBorder: outline(scheme.outline, 1.5),
        disabledBorder: outline(scheme.outline.withValues(alpha: 0.5), 1.5),
        focusedBorder: outline(scheme.primary, 2),
        errorBorder: outline(scheme.error, 2),
        focusedErrorBorder: outline(scheme.error, 2),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          padding: buttonPadding,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(50),
          padding: buttonPadding,
          foregroundColor: scheme.onSurface,
          side: BorderSide(color: scheme.outline, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: isDark ? AppColors.darkLink : AppColors.deepBlue,
          textStyle: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      // R-c (R5): white cards, a soft border and shadow, round corners
      cardTheme: CardThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: isDark ? 0 : 1.5,
        shadowColor: const Color(0x2E0F1B2D),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: cardBorder),
        ),
      ),
      // Dialogs: round, the page's surface, Poppins titles
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        titleTextStyle: GoogleFonts.poppins(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
        contentTextStyle: GoogleFonts.poppins(
          fontSize: 14,
          height: 1.5,
          color: scheme.onSurfaceVariant,
        ),
      ),
      // Bottom sheets (a match's ⋯, pickers): round top corners
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        modalBackgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: cardBorder,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      // Filter chips as pills; a picked one has a gold edge
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surface,
        selectedColor: navPill,
        checkmarkColor: navActive,
        shape: const StadiumBorder(),
        side: WidgetStateBorderSide.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.selected)
                ? AppColors.ghanaGold
                : scheme.outline,
            width: 1.5,
          ),
        ),
        labelStyle: GoogleFonts.poppins(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          color: scheme.onSurface,
        ),
        secondaryLabelStyle: GoogleFonts.poppins(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: navActive,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      ),
      // Snack bars: dark, rounded, floating, a gold action
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? AppColors.darkInk : AppColors.ink,
        contentTextStyle: GoogleFonts.poppins(
          fontSize: 13,
          color: isDark ? AppColors.ink : Colors.white,
        ),
        actionTextColor: isDark ? AppColors.deepBlue : AppColors.ghanaGold,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        insetPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      ),
      // "Add player" and other main actions: filled deep blue, white text
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        extendedTextStyle: GoogleFonts.poppins(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 72,
        indicatorColor: navPill,
        // The gold lower edge of the selected tab (HT1)
        indicatorShape: const GoldEdgePill(gold: AppColors.ghanaGold),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? navActive
                : scheme.onSurfaceVariant,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) {
            final selected = states.contains(WidgetState.selected);
            return GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? navActive : scheme.onSurfaceVariant,
            );
          },
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: navPill,
        indicatorShape: const GoldEdgePill(gold: AppColors.ghanaGold),
        selectedIconTheme: IconThemeData(color: navActive),
        unselectedIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
        selectedLabelTextStyle: GoogleFonts.poppins(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: navActive,
        ),
        unselectedLabelTextStyle: GoogleFonts.poppins(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: scheme.onSurfaceVariant,
        ),
      ),
      // Phones slide; the web (laptops, and phones in a browser) fades,
      // which feels less like a phone on a big screen (R-c)
      pageTransitionsTheme: kIsWeb
          ? const PageTransitionsTheme(
              builders: {
                TargetPlatform.android: _FadePageTransitionsBuilder(),
                TargetPlatform.iOS: _FadePageTransitionsBuilder(),
                TargetPlatform.windows: _FadePageTransitionsBuilder(),
                TargetPlatform.macOS: _FadePageTransitionsBuilder(),
                TargetPlatform.linux: _FadePageTransitionsBuilder(),
              },
            )
          : const PageTransitionsTheme(
              builders: {
                TargetPlatform.android: CupertinoPageTransitionsBuilder(),
                TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
                TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
                TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
                TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
              },
            ),
    );
  }
}

/// A quick fade between pages on the web (R-c).
class _FadePageTransitionsBuilder extends PageTransitionsBuilder {
  const _FadePageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 220);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
      child: child,
    );
  }
}
