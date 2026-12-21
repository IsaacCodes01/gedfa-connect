import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/people/data/people_repository.dart';
import 'package:gedfa_connect/features/people/domain/invite.dart';
import 'package:gedfa_connect/features/people/domain/member.dart';
import 'package:gedfa_connect/core/utils/initials.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/more_widgets.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';

enum _Tab { fa, referees, invited }

/// FA, More › People and roles: FA admins, referees and open invitations.
class PeopleScreen extends ConsumerStatefulWidget {
  const PeopleScreen({super.key});

  @override
  ConsumerState<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends ConsumerState<PeopleScreen> {
  _Tab _tab = _Tab.fa;

  @override
  Widget build(BuildContext context) {
    final membersAsync = ref.watch(membersProvider);
    final invitesAsync = ref.watch(pendingInvitesProvider);

    Widget body;
    final error = membersAsync.error ?? invitesAsync.error;
    if (error != null) {
      body = ErrorView(message: appErrorMessage(error));
    } else if (!membersAsync.hasValue || !invitesAsync.hasValue) {
      body = const SkeletonList(message: 'Getting the people…');
    } else {
      body = _body(membersAsync.requireValue, invitesAsync.requireValue);
    }

    return Scaffold(
      appBar: const GedfaAppBar(
        title: 'People and roles',
        subtitle: 'Gomoa East District FA',
      ),
      floatingActionButton: PageFab(
        icon: Icons.person_add_alt_1_rounded,
        label: 'Invite someone',
        onPressed: () => context.open(Routes.adminInvite),
      ),
      body: body,
    );
  }

  Widget _body(List<Member> members, List<Invite> invites) {
    final myUid = ref.watch(authStateProvider).value?.uid;

    final fa = members.where((m) => m.role == UserRole.faAdmin).toList();
    final referees = members.where((m) => m.role == UserRole.referee).toList();

    final hint = switch (_tab) {
      _Tab.fa =>
        'FA admins approve teams and players. Only the chairman can '
            'invite or remove FA officials.',
      _Tab.referees =>
        'Referees will see their assigned matches and send '
            'match reports (Phase 4).',
      _Tab.invited =>
        'Invitations wait until the person signs up with that '
            'email and accepts. Tap one to share it again or cancel it.',
    };

    final rows = switch (_tab) {
      _Tab.fa => [
        for (final m in fa)
          _PersonRow(
            name: m.name.isEmpty ? m.email : m.name,
            isYou: m.uid == myUid,
            subtitle: m.email,
            chip: _roleChip(m),
            onTap: () => context.open(Routes.adminMember(m.uid)),
          ),
      ],
      _Tab.referees => [
        for (final m in referees)
          _PersonRow(
            name: m.name,
            isYou: m.uid == myUid,
            subtitle: m.email,
            chip: _roleChip(m),
            onTap: () => context.open(Routes.adminMember(m.uid)),
          ),
      ],
      _Tab.invited => [
        for (final i in invites)
          _PersonRow(
            name: i.name,
            isYou: false,
            subtitle: '${roleLabelFor(i.role)} · ${_inviteState(i)}',
            chip: i.isExpired
                ? const TonePill('Expired', PillTone.red)
                : const TonePill('Waiting', PillTone.gold),
            onTap: () => context.open(Routes.adminInviteReady(i.email)),
          ),
      ],
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
      children: [
        ResponsiveCenter(
          maxWidth: 720,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // "15 officials" (Isaac, 21 Dec 2026: officials, not
              // "people on the app")
              EnterUp(
                index: 0,
                child: SummaryCard(
                  label: 'Gomoa East District FA',
                  big: '${fa.length + referees.length}',
                  small: fa.length + referees.length == 1
                      ? 'official'
                      : 'officials',
                  facts: [
                    ('${fa.length}', 'FA admins'),
                    ('${referees.length}', 'referees'),
                    ('${invites.length}', 'invited'),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              FilterPills<_Tab>(
                pills: [
                  FilterPill(_Tab.fa, 'FA admins', fa.length),
                  FilterPill(_Tab.referees, 'Referees', referees.length),
                  FilterPill(_Tab.invited, 'Invited', invites.length),
                ],
                selected: _tab,
                onChanged: (tab) => setState(() => _tab = tab),
              ),
              HintLine(icon: Icons.info_outline_rounded, text: hint),
              const SizedBox(height: 12),
              if (rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: EmptyView(
                    icon: Icons.people_outline_rounded,
                    title: switch (_tab) {
                      _Tab.fa => 'No FA admins',
                      _Tab.referees => 'No referees yet',
                      _Tab.invited => 'No open invitations',
                    },
                    message: 'Tap "Invite someone" to add people.',
                  ),
                )
              else
                EnterUp(index: 1, child: SoftCard(children: rows)),
            ],
          ),
        ),
      ],
    );
  }

  static String _inviteState(Invite invite) {
    if (invite.isExpired) return 'expired';
    final days = invite.daysLeft;
    return days == 1 ? 'expires in 1 day' : 'expires in $days days';
  }
}

/// One person: a gradient circle with initials, the name ("(you)"), the
/// email and a role pill.
class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.name,
    required this.isYou,
    required this.subtitle,
    required this.chip,
    required this.onTap,
  });

  final String name;
  final bool isYou;
  final String subtitle;
  final TonePill chip;
  final VoidCallback onTap;

  static const _gradients = [
    [AppColors.deepBlue, AppColors.navy],
    [AppColors.tileTeal, AppColors.navy],
    [AppColors.tileViolet, AppColors.navy],
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colours = _gradients[name.hashCode.abs() % _gradients.length];

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: colours,
                ),
              ),
              child: Text(
                initialsFor(name),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      text: name,
                      children: [
                        if (isYou)
                          TextSpan(
                            text: ' (you)',
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            chip,
          ],
        ),
      ),
    );
  }
}

/// The role pill: Chairman (gold), FA official (blue), Referee (teal);
/// invitations: Waiting (gold), Expired (red).
TonePill _roleChip(Member m) => TonePill(
  m.roleLabel,
  m.isChairman
      ? PillTone.gold
      : (m.role == UserRole.referee ? PillTone.teal : PillTone.blue),
);
