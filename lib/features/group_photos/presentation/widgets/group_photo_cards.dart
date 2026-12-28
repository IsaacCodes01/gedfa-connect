import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/locked_views.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/fa_match_day.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_draft.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_repository.dart';
import 'package:gedfa_connect/features/group_photos/domain/group_photo.dart';
import 'package:gedfa_connect/features/group_photos/presentation/widgets/group_photo_pieces.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_outcome.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/sent_steps.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';

/// Whose Match details it is: each area has its own page.
enum PhotoArea {
  referee,
  fa,
  team;

  String route(GroupPhotoAsk ask) => switch (this) {
    referee => Routes.refereeGroupPhoto(ask.fixtureId, ask.teamId),
    fa => Routes.adminGroupPhoto(ask.fixtureId, ask.teamId),
    team => Routes.teamGroupPhoto(ask.fixtureId, ask.teamId),
  };
}

/// On Match details, for the commissioner and the player's club (mockup
/// FM3): "A face doesn't match", until the FA has a photo.
class GroupPhotoAlert extends ConsumerWidget {
  const GroupPhotoAlert({
    super.key,
    required this.fixture,
    required this.now,
    required this.area,
  });

  final Fixture fixture;
  final DateTime now;
  final PhotoArea area;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = fixture;
    final read = ref.watch(groupPhotoAsksProvider);
    // The FA's own card says it
    if (read.hasError && !read.hasValue && area != PhotoArea.fa) {
      return f.lockedViewsOpen(now)
          ? _Problem(onRetry: () => ref.invalidate(groupPhotoAsksProvider))
          : const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final ask in ref.watch(myGroupPhotoAsksProvider))
          if (ask.fixtureId == f.id && ask.isAsked && f.kickoffAt != null)
            _alert(context, ref, PhotoDuty(f, ask)),
      ],
    );
  }

  Widget _alert(BuildContext context, WidgetRef ref, PhotoDuty duty) {
    final ask = duty.ask;
    final waiting = ref.watch(groupPhotoDraftsProvider(ask.id)).isNotEmpty;
    final mine = ref.watch(groupPhotosProvider(ask.id)).value ?? const [];
    final sentAt = ask.sentAt;
    final due = sentWhen(duty.dueAt);
    void open() => context.open(area.route(ask));
    final done = ask.isDone;
    final onPhone = !done && waiting;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: DashboardCard(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Inset(
              done
                  ? ToneBox(
                      tone: AccentTone.green,
                      icon: Icons.check_rounded,
                      title: 'Group photo sent',
                      line:
                          '${sentAt == null ? '' : '${sentWhen(sentAt)}. '}'
                          'The FA decides.',
                    )
                  : onPhone
                  ? const ToneBox(
                      tone: AccentTone.gold,
                      icon: Icons.schedule_rounded,
                      title: 'The photo waits on this phone',
                      line: 'It goes to the FA by itself when there is signal.',
                    )
                  : duty.isLate(now)
                  ? ToneBox(
                      tone: AccentTone.red,
                      icon: Icons.schedule_rounded,
                      title: 'The group photo is late',
                      line: 'It was due $due. You can still send it.',
                    )
                  : duty.isSoon(now)
                  ? ToneBox(
                      tone: AccentTone.red,
                      icon: Icons.warning_amber_rounded,
                      title: 'No group photo yet',
                      line:
                          '${duty.left(now)}: send it by '
                          '${formatTime(duty.dueAt)}'
                          '${DateUtils.isSameDay(duty.dueAt, now) ? ' today' : ''}',
                    )
                  : ToneBox(
                      tone: AccentTone.red,
                      icon: Icons.warning_amber_rounded,
                      title: "A face doesn't match",
                      line: 'Due within 1 day: $due',
                    ),
            ),
            if (done || onPhone) ...[
              // The other one's photo can't be opened, only that it is there
              if (onPhone || mine.isNotEmpty) ...[
                const SizedBox(height: 12),
                _Inset(
                  FilledButton.tonal(
                    onPressed: open,
                    child: const OneLine(Text('See the photo')),
                  ),
                ),
              ],
            ] else ...[
              const SizedBox(height: 12),
              _Inset(
                Text(
                  'Take a group photo of the referee, the opposing captain and '
                  '${ask.missing.length == 1 ? 'this player' : 'these players'}, '
                  'and send it to the FA. The match goes on; the FA decides.',
                  style: const TextStyle(fontSize: 13, height: 1.45),
                ),
              ),
              const SizedBox(height: 8),
              for (final p in ask.missing)
                WrongFaceRow(
                  label: p.label,
                  name: p.name,
                  detail: [duty.side.shortName, ?p.code].join(' · '),
                ),
              const SizedBox(height: 8),
              _Inset(
                FilledButton(
                  onPressed: open,
                  child: const OneLine(Text('Take the photo')),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// On the FA's Match details: every photo, who sent it and when; or that
/// it is late, with Call (mockup FM3).
class FaGroupPhotoCard extends ConsumerWidget {
  const FaGroupPhotoCard({super.key, required this.fixture, required this.now});

  final Fixture fixture;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(groupPhotoAsksProvider);
    if (read.hasError && !read.hasValue) {
      return fixture.lockedViewsOpen(now)
          ? _Problem(onRetry: () => ref.invalidate(groupPhotoAsksProvider))
          : const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final ask in read.value ?? const <GroupPhotoAsk>[])
          if (ask.fixtureId == fixture.id &&
              fixture.kickoffAt != null &&
              (ask.isAsked || ask.sent.isNotEmpty))
            _card(context, ref, PhotoDuty(fixture, ask)),
      ],
    );
  }

  Widget _card(BuildContext context, WidgetRef ref, PhotoDuty duty) {
    final ask = duty.ask;
    final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
    final photos = ref.watch(groupPhotosProvider(ask.id));
    final club = duty.side;
    final late_ = ask.isAsked && !ask.isDone && duty.isLate(now);
    final asker = ref.watch(photoAskerProvider(ask));
    final wrong = ask.players.map((p) => p.label).join(', ');
    final muted = TextStyle(
      fontSize: 13,
      height: 1.45,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: DashboardCard(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Inset(
              Text(
                'Group photo',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 4),
            if (!late_)
              _Inset(
                Text(
                  !ask.isAsked
                      ? 'The $asker corrected the check: every face '
                            'matches now.'
                      : '$wrong (${club.shortName}): the '
                            '${ask.players.length == 1 ? 'face doesn\'t match the registered player' : 'faces don\'t match the registered players'}'
                            '${ask.isDone ? '' : '. The $asker and ${club.name} have until ${sentWhen(duty.dueAt)}.'}',
                  style: muted,
                ),
              )
            else ...[
              const SizedBox(height: 8),
              _Inset(
                ToneBox(
                  tone: AccentTone.red,
                  icon: Icons.schedule_rounded,
                  title:
                      'Late, ${duty.left(now).replaceFirst(' late', '')}. No '
                      'photo sent',
                  line: '${duty.who}. It was due ${sentWhen(duty.dueAt)}',
                ),
              ),
              const SizedBox(height: 12),
              if (ask.commissionerId != uid)
                _Inset(
                  CallOfficial(
                    official: AppointedOfficial(
                      uid: ask.commissionerId,
                      name: ask.commissionerName,
                    ),
                    label: 'Call the $asker',
                    late: true,
                  ),
                ),
              const SizedBox(height: 8),
              _Inset(CallClubButton(team: club, label: 'Call ${club.name}')),
            ],
            if (photos.hasError && !photos.hasValue)
              _Inset(
                LoadProblemLine(
                  title: "The photos didn't open",
                  onRetry: () => ref.invalidate(groupPhotosProvider(ask.id)),
                ),
              )
            else if ((photos.value ?? const []) case final all
                when all.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final p in all)
                GroupPhotoRow(
                  url: p.url,
                  names: switch (ask.namesOf(p.playerIds)) {
                    '' => 'Not asked for any more',
                    final names => names,
                  },
                  by: p.byCommissioner
                      ? '${p.byName}, $asker'
                      : '${club.name}, team admin',
                  takenAt: p.takenAt,
                  fromGallery: p.fromGallery,
                  sentAt: p.sentAt ?? now,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Group photo: due Sun 5:00 pm" in the commissioner's form, under Player
/// check (mockup FM2).
class GroupPhotoButtons extends ConsumerWidget {
  const GroupPhotoButtons({
    super.key,
    required this.fixture,
    required this.isFa,
  });

  final Fixture fixture;
  final bool isFa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final area = isFa ? PhotoArea.fa : PhotoArea.referee;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final ask in ref.watch(myGroupPhotoAsksProvider))
          if (ask.fixtureId == fixture.id && ask.isAsked)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: FilledButton.tonal(
                onPressed: () => context.open(area.route(ask)),
                child: OneLine(
                  Text(
                    ask.isDone
                        ? 'Group photo sent'
                        : 'Group photo: due '
                              '${sentWhen(PhotoDuty(fixture, ask).dueAt)}',
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

class _Inset extends StatelessWidget {
  const _Inset(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: child,
  );
}

class _Problem extends StatelessWidget {
  const _Problem({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: DashboardCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: LoadProblemLine(title: 'Group photo', onRetry: onRetry),
    ),
  );
}
