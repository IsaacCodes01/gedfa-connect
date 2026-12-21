import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/open_link.dart';
import 'package:gedfa_connect/core/utils/phone_call.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/pitch_lines_painter.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/settings/data/app_version_provider.dart';
import 'package:gedfa_connect/features/settings/domain/help_contact.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/more_widgets.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/settings_widgets.dart';

/// One short guide: icon, its colour, the question and the answer.
typedef HelpGuide = (IconData, Color, String, String);

/// The guides for each role (mockup S8, approved by Isaac 21 Dec 2026).
List<HelpGuide> guidesFor(UserRole? role) => switch (role) {
  UserRole.referee => const [
    (
      Icons.sports_rounded,
      AppColors.deepBlue,
      'Your appointments',
      'Home and Matches show the matches the FA gave you, with the other '
          'officials.',
    ),
    (
      Icons.event_busy_rounded,
      AppColors.tileOrange,
      "Can't make a match",
      "Open the match › Can't make it. The FA is told at once and can "
          'appoint someone else.',
    ),
    (
      Icons.face_rounded,
      AppColors.tileViolet,
      'Check players (commissioner)',
      'From the lock to 2 hours after kick-off: Check players, then '
          'Matches, Does not match (with a note) or Absent for each face.',
    ),
    (
      Icons.picture_as_pdf_rounded,
      AppColors.tileTeal,
      'Print the team sheets',
      'Open the match › Official team sheet › Print or Download.',
    ),
  ],
  UserRole.faAdmin => const [
    (
      Icons.how_to_reg_rounded,
      AppColors.deepBlue,
      'Approve teams and players',
      'Home shows what is waiting. Open one, check it, Approve or send it '
          'back with a reason.',
    ),
    (
      Icons.calendar_month_rounded,
      AppColors.tileTeal,
      'Make the season',
      'Fixtures › Make the season, check the draft, then Publish.',
    ),
    (
      Icons.sports_rounded,
      AppColors.tileOrange,
      'Appoint officials',
      'Fixtures › a matchday heading › Appoint, or open a match › '
          'Officials.',
    ),
    (
      Icons.payments_rounded,
      AppColors.greenInk,
      'Confirm payments',
      'More › Season fees › the team › Confirm or Not found.',
    ),
  ],
  _ => const [
    (
      Icons.person_add_rounded,
      AppColors.deepBlue,
      'Add a player',
      'Squad › Add player. Fill in the details and a clear face photo. The '
          'FA checks and approves; you get a note under the bell.',
    ),
    (
      Icons.assignment_rounded,
      AppColors.tileTeal,
      'Make a team sheet',
      'Open the match on Fixtures › Make team sheet. Pick 11 starters and '
          'up to 7 on the bench, then the captain and shirt numbers. It '
          'locks 1 hour before kick-off.',
    ),
    (
      Icons.payments_rounded,
      AppColors.greenInk,
      'Pay the season fee',
      'Pay by MoMo to the number on More › Season fee (tap Copy), then Add '
          'a payment with the transaction ID. The FA confirms it.',
    ),
    (
      Icons.gavel_rounded,
      AppColors.error,
      'A player is suspended',
      'He shows locked on the team sheet until he has missed his matches. '
          'Squad shows how many are left.',
    ),
    (
      Icons.edit_note_rounded,
      AppColors.tileOrange,
      'Change the club name or logo',
      'More › Team profile › Ask. The FA approves; town, ground, kits and '
          'officials save straight away.',
    ),
  ],
};

/// More › Help & contact (MS-d, mockup S8): how to reach the FA (the
/// chairman fills the details in League settings), guides for your role,
/// and Report a problem.
class HelpScreen extends ConsumerWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(leagueSettingsProvider).value ?? const LeagueSettings();
    final role = ref.watch(appUserProvider).value?.role;
    final version = ref.watch(appVersionProvider).value;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    var step = 0;
    Widget enter(Widget child) => EnterUp(index: step++, child: child);

    void notYet(String what) =>
        AppToast.warning(context, "The FA hasn't added $what yet.");

    return Scaffold(
      appBar: const GedfaAppBar(title: 'Help & contact'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          ResponsiveCenter(
            maxWidth: 640,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                enter(_HelpHero(settings: s)),
                const SizedBox(height: 14),
                enter(
                  Row(
                    children: [
                      Expanded(
                        child: _ActionCard(
                          picture: 'assets/images/mobile.png',
                          title: 'Call',
                          subtitle: s.contactPhone.isEmpty
                              ? 'Not added yet'
                              : 'FA office',
                          tone: _Tone.call,
                          // Straight from the tap (iPhone Safari)
                          onTap: () {
                            if (s.contactPhone.isEmpty) {
                              notYet('a phone number');
                            } else {
                              callPhone(s.contactPhone);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ActionCard(
                          picture: 'assets/images/whatsapp.png',
                          title: 'WhatsApp',
                          subtitle: s.contactWhatsApp.isEmpty
                              ? 'Not added yet'
                              : 'Chat',
                          tone: _Tone.chat,
                          onTap: () {
                            final link = whatsAppChatLink(s.contactWhatsApp);
                            if (link == null) {
                              notYet('a WhatsApp number');
                            } else {
                              openLink(link);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ActionCard(
                          picture: 'assets/images/gmail.png',
                          title: 'Email',
                          subtitle: s.contactEmail.isEmpty
                              ? 'Not added yet'
                              : 'Write to us',
                          tone: _Tone.mail,
                          onTap: () {
                            if (s.contactEmail.isEmpty) {
                              notYet('an email address');
                            } else {
                              openLink(mailLink(s.contactEmail));
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                enter(
                  SoftCard(
                    children: [
                      ValueRow(
                        icon: Icons.location_on_rounded,
                        color: AppColors.tileOrange,
                        label: 'Office',
                        value: s.officePlace.isEmpty
                            ? 'Not added yet'
                            : s.officePlace,
                        valueStyle: s.officePlace.isEmpty
                            ? TextStyle(
                                fontWeight: FontWeight.w500,
                                color: muted,
                              )
                            : null,
                        below: s.officeDirections.isEmpty
                            ? null
                            : Text(
                                s.officeDirections,
                                style: TextStyle(fontSize: 11.5, color: muted),
                              ),
                        trailing: s.officePlace.isEmpty
                            ? null
                            : PillButton(
                                label: 'Map',
                                onPressed: () =>
                                    openLink(mapLink(s.officePlace)),
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const SectionTitle('Guides for you'),
                enter(_Guides(guides: guidesFor(role))),
                const SizedBox(height: 14),
                enter(
                  SoftCard(
                    children: [
                      ValueRow(
                        icon: Icons.bug_report_rounded,
                        color: AppColors.tileSlate,
                        title: 'Something not working?',
                        subtitle:
                            'Report a problem with the app. Your app version '
                            'is added for you.',
                        trailing: PillButton(
                          label: 'Report',
                          onPressed: () {
                            if (s.contactEmail.isEmpty) {
                              notYet('an email address');
                              return;
                            }
                            openLink(
                              mailLink(
                                s.contactEmail,
                                subject: 'Gedfa Connect: a problem',
                                body:
                                    'What happened:\n\n\n'
                                    '---\n'
                                    'Gedfa Connect ${version ?? ''}\n'
                                    'Signed in as: '
                                    '${role?.label ?? 'unknown'}',
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  [
                    'Gedfa Connect',
                    if (version != null) 'Version $version',
                  ].join(' · '),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.5, color: muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The navy card: GEDFA's logo, "How can we help?" and the office hours
/// with a green dot (open now) or a grey one (closed now).
class _HelpHero extends StatelessWidget {
  const _HelpHero({required this.settings});

  final LeagueSettings settings;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final s = settings;
    final hours = hoursText(s.officeDays, s.officeOpens, s.officeCloses);
    final open =
        hours != null &&
        isOfficeOpen(
          s.officeDays,
          s.officeOpens,
          s.officeCloses,
          DateTime.now(),
        );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark ? AppColors.darkHeroGradient : AppColors.heroGradient,
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(painter: PitchLinesPainter()),
          ),
          // The whole card's width, so the words sit in the middle (a
          // Stack lays a plain child at its top left).
          SizedBox(
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Image.asset(
                    'assets/images/gedfa_logo.png',
                    height: 50,
                    semanticLabel: 'GEDFA',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'How can we help?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'The Gomoa East District FA office',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.glassWhite,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: open ? AppColors.darkGreen : Colors.white54,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            hours == null
                                ? 'Office hours not added yet'
                                : '${open ? 'Open now' : 'Closed now'} · $hours',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _Tone { call, chat, mail }

/// Call / WhatsApp / Email: the app's own picture on a soft tinted card.
class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.picture,
    required this.title,
    required this.subtitle,
    required this.tone,
    required this.onTap,
  });

  final String picture;
  final String title;
  final String subtitle;
  final _Tone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final (tint, line) = switch (tone) {
      _Tone.call =>
        dark
            ? (AppColors.darkCallTint, AppColors.darkCallLine)
            : (AppColors.callTint, AppColors.callLine),
      _Tone.chat =>
        dark
            ? (AppColors.darkChatTint, AppColors.darkChatLine)
            : (AppColors.chatTint, AppColors.chatLine),
      _Tone.mail =>
        dark
            ? (AppColors.darkMailTint, AppColors.darkMailLine)
            : (AppColors.mailTint, AppColors.mailLine),
    };

    return Semantics(
      button: true,
      label: '$title, $subtitle',
      excludeSemantics: true,
      child: Material(
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: line),
        ),
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              stops: const [0, 0.75],
              colors: [tint, scheme.surface],
            ),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
              child: Column(
                children: [
                  Image.asset(picture, width: 46, height: 46, cacheWidth: 160),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Guides for you": tap a question to open its answer (one at a time).
class _Guides extends StatefulWidget {
  const _Guides({required this.guides});

  final List<HelpGuide> guides;

  @override
  State<_Guides> createState() => _GuidesState();
}

class _GuidesState extends State<_Guides> {
  int _open = 0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SoftCard(
      children: [
        for (var i = 0; i < widget.guides.length; i++)
          _guide(widget.guides[i], i, scheme),
      ],
    );
  }

  Widget _guide(HelpGuide g, int i, ColorScheme scheme) {
    final (icon, colour, question, answer) = g;
    final open = _open == i;
    return Semantics(
      expanded: open,
      child: InkWell(
        onTap: () => setState(() => _open = open ? -1 : i),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ColourSquare(
                    icon: icon,
                    color: colour,
                    size: 34,
                    glow: false,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      question,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: open ? 0.25 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                alignment: Alignment.topCenter,
                child: open
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(46, 6, 24, 0),
                        child: Text(
                          answer,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
