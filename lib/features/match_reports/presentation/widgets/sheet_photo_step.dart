import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute, kIsWeb;
import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/utils/sheet_photo.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/dashed_border.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:image_picker/image_picker.dart';

/// Picks the photo: the camera or the gallery (in a browser the browser
/// itself asks). For tests, [SheetPhotoFields.pick] replaces it.
Future<Uint8List?> pickSheetPhoto(BuildContext context) async {
  var source = ImageSource.gallery;
  if (!kIsWeb) {
    final chosen = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (chosen == null) return null;
    source = chosen;
  }
  final file = await ImagePicker().pickImage(
    source: source,
    maxWidth: 2000,
    maxHeight: 2000,
    imageQuality: 90,
  );
  return file?.readAsBytes();
}

/// "Signed sheet photo" (4b3, mockup SR5): only while the chairman's switch
/// is on. A box to tap; then the photo, and Take it again.
class SheetPhotoFields extends StatefulWidget {
  const SheetPhotoFields({
    super.key,
    required this.photo,
    required this.url,
    required this.onPicked,
    this.pick = pickSheetPhoto,
  });

  /// On this phone, or with GEDFA already (a report sent back).
  final Uint8List? photo;
  final String? url;
  final Future<bool> Function(Uint8List) onPicked;
  final Future<Uint8List?> Function(BuildContext) pick;

  @override
  State<SheetPhotoFields> createState() => _SheetPhotoFieldsState();
}

class _SheetPhotoFieldsState extends State<SheetPhotoFields> {
  bool _working = false;

  Future<void> _choose() async {
    try {
      final picked = await widget.pick(context);
      if (picked == null || !mounted) return;
      setState(() => _working = true);
      // Let the spinner show before the heavy work starts
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final photo = await compute(makeSheetPhoto, picked);
      if (!mounted) return;
      if (photo == null) {
        AppToast.error(context, "Couldn't read that photo. Try another one.");
      } else if (!await widget.onPicked(photo) && mounted) {
        AppToast.warning(
          context,
          "This phone is full, so the photo isn't kept. Send the report "
          'before you close the app.',
        );
      }
    } catch (_) {
      if (mounted) {
        AppToast.error(context, "Couldn't open that photo. Try another one.");
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final photo = widget.photo, url = widget.url;
    final has = photo != null || url != null;
    final radius = BorderRadius.circular(14);
    final Widget inside;
    if (_working) {
      inside = const Center(child: CircularProgressIndicator());
    } else if (has) {
      inside = ClipRRect(
        borderRadius: radius,
        child: SheetPhoto(photo: photo, url: url, fit: BoxFit.contain),
      );
    } else {
      inside = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.photo_camera_outlined, size: 32, color: scheme.primary),
            const SizedBox(height: 8),
            Text(
              'Take or choose a photo',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: scheme.primary,
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Photo of the signed team sheet',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            "Both captains' signatures must be easy to read.",
            style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          Semantics(
            button: true,
            label: has ? 'The signed sheet. Take it again' : 'Take the photo',
            child: InkWell(
              borderRadius: radius,
              onTap: _working ? null : _choose,
              child: has && !_working
                  ? Container(
                      height: 320,
                      decoration: BoxDecoration(
                        borderRadius: radius,
                        border: Border.all(
                          color: AppColors.ghanaGreen,
                          width: 2,
                        ),
                      ),
                      child: inside,
                    )
                  : DashedBorder(
                      radius: 14,
                      color: scheme.onSurfaceVariant,
                      child: SizedBox(height: 200, child: inside),
                    ),
            ),
          ),
          if (has && !_working)
            TextButton(onPressed: _choose, child: const Text('Take it again')),
        ],
      ),
    );
  }
}

class SheetPhoto extends StatelessWidget {
  const SheetPhoto({super.key, this.photo, this.url, this.fit});

  final Uint8List? photo;
  final String? url;
  final BoxFit? fit;

  @override
  Widget build(BuildContext context) => switch ((photo, url)) {
    (final bytes?, _) => Image.memory(
      bytes,
      fit: fit,
      errorBuilder: (_, _, _) => const _NoPicture(),
    ),
    (_, final link?) => Image.network(
      link,
      fit: fit,
      loadingBuilder: (_, child, progress) => progress == null
          ? child
          : const Center(child: CircularProgressIndicator()),
      errorBuilder: (_, _, _) => const _NoPicture(),
    ),
    _ => const SizedBox.shrink(),
  };
}

class _NoPicture extends StatelessWidget {
  const _NoPicture();

  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.all(24),
      child: Text(
        "The photo didn't load. Check the internet, then open it again.",
        textAlign: TextAlign.center,
      ),
    ),
  );
}

/// The FA looks closely: pinch or scroll to zoom.
void openSheetPhoto(BuildContext context, String url) =>
    openPhoto(context, title: 'Signed sheet photo', url: url);

/// A photo on its own page; still on this phone ([photo]) or with GEDFA.
void openPhoto(
  BuildContext context, {
  required String title,
  Uint8List? photo,
  String? url,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => Scaffold(
      appBar: GedfaAppBar(title: title, leading: const BackButton()),
      body: InteractiveViewer(
        maxScale: 6,
        child: Center(
          child: SheetPhoto(photo: photo, url: url),
        ),
      ),
    ),
  ),
);
