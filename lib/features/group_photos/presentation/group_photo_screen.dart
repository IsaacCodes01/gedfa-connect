import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/sheet_photo.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/core/widgets/sending.dart';
import 'package:gedfa_connect/core/widgets/slide_up_sheet.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_draft.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_repository.dart';
import 'package:gedfa_connect/features/group_photos/domain/group_photo.dart';
import 'package:gedfa_connect/features/group_photos/presentation/widgets/group_photo_cards.dart';
import 'package:gedfa_connect/features/group_photos/presentation/widgets/group_photo_pieces.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/locked_views.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_editor.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/sent_steps.dart';
import 'package:image_picker/image_picker.dart';

/// The camera or the gallery (in a phone's browser too).
Future<Uint8List?> pickGroupPhoto(ImageSource source) async {
  final file = await ImagePicker().pickImage(
    source: source,
    maxWidth: 2000,
    maxHeight: 2000,
    imageQuality: 90,
  );
  return file?.readAsBytes();
}

/// "Group photo for the FA" (4d7, mockup FM3): the same page for the
/// commissioner and the player's club. Take a photo, tick who it shows,
/// and it goes by itself, now or when there is signal.
class GroupPhotoScreen extends ConsumerStatefulWidget {
  const GroupPhotoScreen({
    super.key,
    required this.fixtureId,
    required this.teamId,
    required this.area,
    this.pick = pickGroupPhoto,
    this.now,
  });

  final String fixtureId;
  final String teamId;
  final PhotoArea area;

  /// For tests.
  final Future<Uint8List?> Function(ImageSource source) pick;
  final DateTime? now;

  @override
  ConsumerState<GroupPhotoScreen> createState() => _GroupPhotoScreenState();
}

class _GroupPhotoScreenState extends ConsumerState<GroupPhotoScreen> {
  bool _working = false;

  String get _askId => GroupPhotoAsk.idOf(widget.fixtureId, widget.teamId);

  String get _fallback => switch (widget.area) {
    PhotoArea.referee => Routes.refereeMatch(widget.fixtureId),
    PhotoArea.fa => Routes.adminMatch(widget.fixtureId),
    PhotoArea.team => Routes.teamMatch(widget.fixtureId),
  };

  Future<void> _add(ImageSource source, GroupPhotoAsk ask) async {
    if (_working) return;
    final taken = widget.now ?? DateTime.now();
    try {
      final picked = await widget.pick(source);
      if (picked == null || !mounted) return;
      setState(() => _working = true);
      // Let the button say so before the heavy work starts
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final photo = await compute(makeSheetPhoto, picked);
      if (!mounted) return;
      if (photo == null) {
        AppToast.error(context, "Couldn't read that photo. Try another one.");
        return;
      }
      // Behind the sheet the button is itself again
      setState(() => _working = false);
      final players = await showSlideUpSheet<List<String>>(
        context,
        builder: (_) => _WhoIsInIt(photo: photo, players: ask.players),
      );
      if (players == null || !mounted) return;
      final kept = await ref
          .read(groupPhotoDraftsProvider(ask.id).notifier)
          .save(
            GroupPhotoDraft(
              id: '${taken.millisecondsSinceEpoch}',
              photo: photo,
              playerIds: players,
              takenAt: taken,
              fromGallery: source == ImageSource.gallery,
            ),
          );
      if (!mounted) return;
      if (!kept) {
        AppToast.warning(
          context,
          "This phone is full, so the photo isn't kept. Keep the app open "
          'until it says "Sent to the FA".',
        );
      }
      await ref.read(groupPhotoSenderProvider(ask.id).notifier).send();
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
    final fixture = ref.watch(fixtureProvider(widget.fixtureId));
    final asks = ref.watch(groupPhotoAsksProvider);
    final f = fixture.value;
    final ask = ref
        .watch(myGroupPhotoAsksProvider)
        .where((a) => a.id == _askId)
        .firstOrNull;
    final error = fixture.hasValue ? null : fixture.error;
    final asksError = asks.hasValue ? null : asks.error;
    if (error != null || asksError != null) {
      return _page(
        f,
        ErrorView(
          message: appErrorMessage((error ?? asksError)!),
          onRetry: () => ref
            ..invalidate(fixtureProvider(widget.fixtureId))
            ..invalidate(groupPhotoAsksProvider),
        ),
      );
    }
    if (!fixture.hasValue || !asks.hasValue) {
      return _page(f, const LoadingView(message: 'Opening the group photo…'));
    }
    if (f == null || f.kickoffAt == null || ask == null || !ask.isAsked) {
      return _page(
        f,
        const EmptyView(
          icon: Icons.photo_camera_outlined,
          title: 'No photo needed',
          message:
              'The commissioner has recorded no player here whose face '
              "doesn't match.",
        ),
      );
    }
    // Keeps on trying while the page is open
    final refused = ref.watch(groupPhotoSenderProvider(ask.id));
    final drafts = ref.watch(groupPhotoDraftsProvider(ask.id));
    final photosRead = ref.watch(groupPhotosProvider(ask.id));
    // One's own: an FA official's list has everybody's
    final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
    final sent = [
      for (final p in photosRead.value ?? const <GroupPhoto>[])
        if (p.byCommissioner == (ask.commissionerId == uid) && p.sentAt != null)
          p,
    ];
    final waiting = [
      for (final d in drafts)
        if (!sent.any((p) => p.id == d.id)) d,
    ];
    final duty = PhotoDuty(f, ask);
    final me = ask.commissionerId == uid
        ? 'You, ${ref.watch(photoAskerProvider(ask))}'
        : 'You, ${duty.side.name}';
    final none = sent.isEmpty && waiting.isEmpty;
    final scheme = Theme.of(context).colorScheme;
    const bold = TextStyle(fontWeight: FontWeight.w600);
    return _page(
      f,
      ListView(
        padding: EdgeInsets.zero,
        children: [
          _Clock(duty: duty, now: widget.now ?? ref.watch(minuteProvider)),
          ResponsiveCenter(
            maxWidth: 620,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(text: 'Take a group photo of '),
                        TextSpan(
                          text: 'the referee',
                          style: bold.copyWith(color: scheme.onSurface),
                        ),
                        const TextSpan(text: ', '),
                        TextSpan(
                          text: 'the opposing captain',
                          style: bold.copyWith(color: scheme.onSurface),
                        ),
                        const TextSpan(text: ' and '),
                        TextSpan(
                          text: ask.players.length == 1
                              ? 'the player below'
                              : 'the players below',
                          style: bold.copyWith(color: scheme.onSurface),
                        ),
                        const TextSpan(
                          text: '. The whole face of each person must show.',
                        ),
                      ],
                    ),
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                _White([
                  for (final p in ask.players)
                    WrongFaceRow(
                      label: p.label,
                      name: p.name,
                      detail: [
                        duty.side.shortName,
                        ?p.code,
                        if (ask.players.length > 1 && ask.sent.contains(p.id))
                          'the FA has a photo',
                      ].join(' · '),
                    ),
                ]),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                  child: Text(
                    none ? 'No photos yet' : 'Photos',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (photosRead.hasError && !photosRead.hasValue)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: LoadProblemLine(
                      title: "The photos you sent didn't open",
                      onRetry: () =>
                          ref.invalidate(groupPhotosProvider(ask.id)),
                    ),
                  )
                else if (none)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      'With no signal, take it now: it waits on this phone and '
                      'goes by itself.',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.45,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                if (!none)
                  _White([
                    // The newest on top
                    for (final d in waiting.reversed)
                      GroupPhotoRow(
                        photo: d.photo,
                        names: ask.namesOf(d.playerIds),
                        by: me,
                        takenAt: d.takenAt,
                        fromGallery: d.fromGallery,
                        refused: refused,
                        onRetry: () => ref
                            .read(groupPhotoSenderProvider(ask.id).notifier)
                            .send(),
                        onRemove: () => ref
                            .read(groupPhotoDraftsProvider(ask.id).notifier)
                            .remove(d.id),
                      ),
                    for (final p in sent.reversed)
                      GroupPhotoRow(
                        url: p.url,
                        names: ask.namesOf(p.playerIds),
                        by: me,
                        takenAt: p.takenAt,
                        fromGallery: p.fromGallery,
                        sentAt: p.sentAt,
                      ),
                  ]),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
      dock: EditorBottomBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BusyButton(
              label: none ? 'Take a photo' : 'Add another photo',
              busyLabel: 'Getting it ready…',
              busy: _working,
              showSlowNote: false,
              onPressed: () => _add(ImageSource.camera, ask),
            ),
            TextButton(
              onPressed: _working ? null : () => _add(ImageSource.gallery, ask),
              child: const Text('Choose from the gallery'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _page(Fixture? f, Widget body, {Widget? dock}) => Scaffold(
    appBar: GedfaAppBar(
      title: 'Group photo for the FA',
      subtitle: f == null
          ? null
          : '${f.home.shortName} v ${f.away.shortName} · Matchday ${f.round}',
      leading: AppBackButton(fallback: _fallback),
    ),
    body: body,
    bottomNavigationBar: dock,
  );
}

/// "23 h left. Due Sun 20 Dec, 4:56 pm", or "The FA has a photo".
class _Clock extends StatelessWidget {
  const _Clock({required this.duty, required this.now});

  final PhotoDuty duty;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final due = sentWhen(duty.dueAt);
    final (tone, icon, bold, rest) = duty.ask.isDone
        ? (AccentTone.green, Icons.check_rounded, 'The FA has a photo', '')
        : duty.isLate(now)
        ? (
            AccentTone.red,
            Icons.schedule_rounded,
            '${duty.left(now)}.',
            ' It was due $due. You can still send it',
          )
        : (
            AccentTone.gold,
            Icons.schedule_rounded,
            '${duty.left(now)}.',
            ' Due $due',
          );
    final ink = tone.foreground(dark);
    return ColoredBox(
      color: tone.background(dark),
      child: ResponsiveCenter(
        maxWidth: 620,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: ink),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: bold,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      TextSpan(text: rest),
                    ],
                  ),
                  style: TextStyle(fontSize: 13, color: ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// White rows from side to side, closed by a line.
class _White extends StatelessWidget {
  const _White(this.rows);

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(bottom: BorderSide(color: scheme.outline)),
      ),
      child: Column(children: rows),
    );
  }
}

/// "Who is in the photo?": all ticked to start with.
class _WhoIsInIt extends StatefulWidget {
  const _WhoIsInIt({required this.photo, required this.players});

  final Uint8List photo;
  final List<AskedPlayer> players;

  @override
  State<_WhoIsInIt> createState() => _WhoIsInItState();
}

class _WhoIsInItState extends State<_WhoIsInIt> {
  late final _ticked = {for (final p in widget.players) p.id};

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(
      fontSize: 12,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Who is in the photo?',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                  Text('Tick each player it shows', style: muted),
                ],
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.4,
            ),
            child: Image.memory(
              widget.photo,
              fit: BoxFit.contain,
              semanticLabel: 'The photo',
            ),
          ),
        ),
        const SizedBox(height: 6),
        for (final p in widget.players)
          CheckboxListTile(
            value: _ticked.contains(p.id),
            onChanged: (on) => setState(
              () => on ?? false ? _ticked.add(p.id) : _ticked.remove(p.id),
            ),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: Text(
              p.label,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              "Face doesn't match the registered player",
              style: muted,
            ),
          ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _ticked.isEmpty
              ? null
              : () => Navigator.of(context).pop([
                  for (final p in widget.players)
                    if (_ticked.contains(p.id)) p.id,
                ]),
          child: const OneLine(Text('Send to the FA')),
        ),
      ],
    );
  }
}
