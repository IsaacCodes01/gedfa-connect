import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gedfa_connect/core/widgets/soft_image.dart';

class TeamLogo extends StatelessWidget {
  const TeamLogo({
    super.key,
    required this.label,
    required this.color,
    this.bytes,
    this.url,
    this.size = 72,
    this.square = false,
  });

  final String label;
  final Color color;
  final Uint8List? bytes;
  final String? url;
  final double size;

  /// A rounded square with a soft shadow (MT-b team cards), not a circle.
  final bool square;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textColor = color.computeLuminance() > 0.5
        ? Colors.black
        : Colors.white;

    final fallback = Container(
      color: color,
      alignment: Alignment.center,
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.32,
        ),
      ),
    );

    final url = this.url;
    final Widget image;
    if (bytes != null) {
      image = Image.memory(bytes!, fit: BoxFit.cover);
    } else if (url != null && url.isNotEmpty) {
      image = SoftImage(url, placeholder: fallback);
    } else {
      image = fallback;
    }

    return Semantics(
      image: true,
      label: '$label logo',
      child: square
          ? Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(size * 0.3),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(size * 0.3),
                child: image,
              ),
            )
          : Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: scheme.onSurface.withValues(alpha: 0.2),
                ),
              ),
              child: ClipOval(child: image),
            ),
    );
  }
}
