import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/utils/initials.dart';
import 'package:gedfa_connect/core/widgets/soft_image.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/sent_steps.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/sheet_photo_step.dart';

/// The small parts of the group photo (4d7, mockup FM3).

/// "Face doesn't match the registered player": who, on a white row.
class WrongFaceRow extends StatelessWidget {
  const WrongFaceRow({
    super.key,
    required this.label,
    required this.name,
    required this.detail,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
  });

  /// "6 B. Otoo", and "OJO · GE26-0131" (the player ID is the licence).
  final String label;
  final String name;
  final String detail;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      padding: padding,
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: dark ? AppColors.darkNavPill : AppColors.navPill,
            child: Text(
              initialsFor(name),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: scheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  detail,
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  "Face doesn't match the registered player",
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.error,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The coloured box on a card: a bold line and a line under it.
class ToneBox extends StatelessWidget {
  const ToneBox({
    super.key,
    required this.tone,
    required this.icon,
    required this.title,
    required this.line,
  });

  final AccentTone tone;
  final IconData icon;
  final String title;
  final String line;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = tone.foreground(dark);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tone.background(dark),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: ink),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$title\n',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(text: line),
                ],
              ),
              style: TextStyle(fontSize: 13, height: 1.45, color: ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// One photo: small, who it shows, who sent it and when. A tap opens it.
class GroupPhotoRow extends StatelessWidget {
  const GroupPhotoRow({
    super.key,
    this.photo,
    this.url,
    required this.names,
    required this.by,
    required this.takenAt,
    required this.fromGallery,
    this.sentAt,
    this.refused = false,
    this.onRetry,
    this.onRemove,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
  });

  /// Still on this phone, or else with GEDFA.
  final Uint8List? photo;
  final String? url;
  final String names;
  final String by;
  final DateTime takenAt;
  final bool fromGallery;
  final DateTime? sentAt;
  final bool refused;
  final VoidCallback? onRetry;
  final VoidCallback? onRemove;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final sent = sentAt;
    // The app can't say when a photo from the gallery was taken
    final when =
        '${fromGallery ? 'From the gallery' : 'Taken'} '
        '${formatTime(takenAt)}';
    final (String text, Color ink, IconData? icon) = sent != null
        ? (
            'Sent to the FA',
            AccentTone.green.foreground(dark),
            Icons.check_rounded,
          )
        : refused
        ? ("GEDFA didn't take it", scheme.error, null)
        : (
            'Waiting to send',
            AccentTone.gold.foreground(dark),
            Icons.schedule_rounded,
          );
    final placeholder = ColoredBox(
      color: dark ? AppColors.darkNavPill : AppColors.navPill,
      child: Icon(Icons.groups_rounded, color: scheme.primary),
    );
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            button: true,
            label: 'Open the photo of $names',
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => openPhoto(
                context,
                title: 'Group photo',
                photo: photo,
                url: url,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 92,
                  height: 68,
                  child: switch ((photo, url)) {
                    (final bytes?, _) => Image.memory(
                      bytes,
                      fit: BoxFit.cover,
                      cacheWidth: 276,
                      errorBuilder: (_, _, _) => placeholder,
                    ),
                    (_, final link?) => SoftImage(
                      link,
                      placeholder: placeholder,
                    ),
                    _ => placeholder,
                  },
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  names,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '$by\n$when${sent == null ? '' : ', sent ${sentWhen(sent)}'}',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        text,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                    ),
                    if (icon != null) ...[
                      const SizedBox(width: 4),
                      Icon(icon, size: 14, color: ink),
                    ],
                  ],
                ),
                if (refused && sent == null)
                  Wrap(
                    children: [
                      TextButton(
                        onPressed: onRetry,
                        child: const Text('Try again'),
                      ),
                      TextButton(
                        onPressed: onRemove,
                        child: const Text('Remove'),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
