import 'package:flutter/material.dart';

/// A player's photo or a team's logo from the internet, never an empty box:
/// [placeholder] (the human icon, the initials, the team's letters) shows
/// until the picture is here, and stays when it can't come. The picture
/// then fades in softly over it.
///
/// It fills its box, so the box keeps its size and nothing jumps. Not for a
/// picture to share: that one waits for the real photos.
class SoftImage extends StatefulWidget {
  const SoftImage(
    this.url, {
    super.key,
    required this.placeholder,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.filterQuality = FilterQuality.medium,
  });

  final String url;
  final Widget placeholder;
  final BoxFit fit;
  final Alignment alignment;
  final FilterQuality filterQuality;

  static const fade = Duration(milliseconds: 200);

  @override
  State<SoftImage> createState() => _SoftImageState();
}

class _SoftImageState extends State<SoftImage> {
  /// Links that were shown before: they don't fade in again.
  static final _seen = <String>{};

  late bool _seenBefore = _seen.contains(widget.url);

  @override
  void didUpdateWidget(SoftImage old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) _seenBefore = _seen.contains(widget.url);
  }

  @override
  Widget build(BuildContext context) {
    final calm = _seenBefore || MediaQuery.disableAnimationsOf(context);
    return Image.network(
      widget.url,
      fit: widget.fit,
      alignment: widget.alignment,
      filterQuality: widget.filterQuality,
      errorBuilder: (_, _, _) => widget.placeholder,
      frameBuilder: (_, picture, frame, atOnce) {
        if (frame == null && !atOnce) return widget.placeholder;
        _seen.add(widget.url);
        // Still in the phone's memory: there from the first moment
        if (atOnce || calm) return picture;
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: SoftImage.fade,
          builder: (_, t, picture) => Stack(
            fit: StackFit.expand,
            children: [
              // It goes away under the picture: a logo can be see-through
              if (t < 1)
                Opacity(
                  opacity: t < 0.6 ? 1 : (1 - t) / 0.4,
                  child: widget.placeholder,
                ),
              Opacity(opacity: t < 0.6 ? t / 0.6 : 1, child: picture),
            ],
          ),
          child: picture,
        );
      },
    );
  }
}
