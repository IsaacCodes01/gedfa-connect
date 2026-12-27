import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/match_reports/domain/stats_picture.dart';
import 'package:google_fonts/google_fonts.dart';

/// One picture to share (HT8), drawn at its real size, 1080 × 1350. It has
/// one look, the same in light and dark, and doesn't follow the phone's
/// text size: everybody's picture is the same.
class StatsPictureView extends StatelessWidget {
  const StatsPictureView(this.picture, {super.key});

  final StatsPicture picture;

  static const size = Size(1080, 1350);
  static const logo = AssetImage('assets/images/gedfa_logo.png');
  static const signature = AssetImage(
    'assets/branding/powered_by_iqolabs_dark.png',
  );

  /// The real Poppins of each weight, not a regular one made thicker.
  static TextStyle _text(double size, FontWeight weight, [Color? color]) =>
      GoogleFonts.poppins(
        fontSize: size,
        fontWeight: weight,
        color: color ?? Colors.white,
        height: 1.12,
        letterSpacing: 0,
      );

  @override
  Widget build(BuildContext context) {
    final p = picture;
    return MediaQuery.withNoTextScaling(
      child: SizedBox.fromSize(
        size: size,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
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
            painter: const _Rings(),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _side(p),
                const _Stripe(),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(46, 58, 50, 40),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _top(p),
                        const SizedBox(height: 38),
                        for (final (i, row) in p.rows.indexed) ...[
                          if (i > 0) const SizedBox(height: 26),
                          Expanded(child: _row(row, p.few)),
                        ],
                        const SizedBox(height: 34),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'GEDFA Connect',
                              style: _text(25, FontWeight.w500),
                            ),
                            const Image(image: signature, height: 46),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Reads upwards: the matchday from the bottom, the season at the top.
  static Widget _side(StatsPicture p) => Container(
    width: 104,
    color: AppColors.pictureSide,
    padding: const EdgeInsets.symmetric(vertical: 56),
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

  static Widget _top(StatsPicture p) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              p.titleLines.join('\n'),
              style: _text(
                92,
                FontWeight.w600,
              ).copyWith(height: 0.98, letterSpacing: -2),
            ),
            const SizedBox(height: 20),
            Text(
              p.competition,
              style: _text(34, FontWeight.w500, AppColors.ghanaGold),
            ),
          ],
        ),
      ),
      const Padding(
        padding: EdgeInsets.only(top: 10),
        child: Image(image: logo, width: 330),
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
                      '${box.count}',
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
  const _Rings();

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
    const low = Offset(1000, 1290);
    canvas.drawCircle(
      low,
      330,
      Paint()..color = AppColors.ghanaGold.withValues(alpha: 0.10),
    );
    ring(low, 470, 64, AppColors.ghanaGold.withValues(alpha: 0.09));
    ring(low, 640, 74, Colors.white.withValues(alpha: 0.045));
    ring(const Offset(190, 60), 280, 70, Colors.white.withValues(alpha: 0.045));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Rings old) => false;
}
