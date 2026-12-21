import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/widgets/flag_stripe.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/pitch_lines_painter.dart';
import 'package:gedfa_connect/features/settings/data/app_version_provider.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/more_widgets.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';

/// Who made the app (Isaac, 21 Dec 2026). Shown on About and its More tile.
const poweredBy = 'Powered by IQOLabs';

/// About Gedfa Connect (MS-a, mockup S5, Isaac 21 Dec 2026): the GEDFA logo
/// on the navy banner, the app's name and version, one sentence on what it
/// is, the season and district, the open-source licences, and "Made in
/// Ghana for GEDFA · Powered by IQOLabs".
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(appVersionProvider).value;
    final scheme = Theme.of(context).colorScheme;

    var step = 0;
    Widget enter(Widget child) => EnterUp(index: step++, child: child);

    return Scaffold(
      appBar: const GedfaAppBar(title: 'About'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          enter(_AboutHero(version: version)),
          const FlagStripe(height: 4),
          ResponsiveCenter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  enter(
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text.rich(
                        const TextSpan(
                          children: [
                            TextSpan(text: 'The official app of the '),
                            TextSpan(
                              text: 'Gomoa East District Football Association',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            TextSpan(
                              text:
                                  ': team registration, players, fixtures, '
                                  'team sheets and match day, in one place.',
                            ),
                          ],
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.55,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  enter(
                    SoftCard(
                      children: [
                        ValueRow(
                          icon: Icons.sports_soccer_rounded,
                          color: AppColors.deepBlue,
                          label: 'Season',
                          value: Season.label(Season.current),
                        ),
                        const ValueRow(
                          icon: Icons.location_on_rounded,
                          color: AppColors.greenInk,
                          label: 'District',
                          value: 'Gomoa East, Central Region',
                        ),
                        ValueRow(
                          icon: Icons.description_rounded,
                          color: AppColors.tileSlate,
                          title: 'Licences',
                          subtitle: 'The open-source software inside the app',
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: scheme.onSurfaceVariant,
                          ),
                          onTap: () => showLicensePage(
                            context: context,
                            applicationName: 'Gedfa Connect',
                            applicationVersion: version,
                            applicationLegalese: poweredBy,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  enter(const AboutFooter()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The navy banner: pitch lines, the GEDFA logo, the name, the version.
class _AboutHero extends StatelessWidget {
  const _AboutHero({required this.version});

  final String? version;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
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
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 26, 16, 30),
            child: Center(
              child: Column(
                children: [
                  Image.asset(
                    'assets/images/gedfa_logo.png',
                    width: 200,
                    semanticLabel: 'GEDFA logo',
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Gedfa Connect',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (version != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.glassWhite,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        'Version $version',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Made in Ghana [flag] for GEDFA" and the PB1 "Powered by IQOLabs".
class AboutFooter extends StatelessWidget {
  const AboutFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 11, color: scheme.onSurfaceVariant);
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Made in Ghana ', style: muted),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: Image.asset(
                'assets/images/ghana-flag.png',
                width: 20,
                height: 12,
                // The picture is square with space above and below the
                // flag: cover fills the 20 × 12 box with the flag itself.
                fit: BoxFit.cover,
                semanticLabel: 'Ghana flag',
              ),
            ),
            Text(' for GEDFA', style: muted),
          ],
        ),
        const SizedBox(height: 12),
        const PoweredBySignature(),
      ],
    );
  }
}

/// PB1 "Signature" (Isaac, 21 Dec 2026): a small spaced "POWERED BY"
/// between two fading lines, then "IQO" in ink and "Labs" in gold. The
/// same design is in assets/branding/powered_by_iqolabs_light.png / _dark.png.
class PoweredBySignature extends StatelessWidget {
  const PoweredBySignature({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurfaceVariant;

    Widget fadingLine({required bool toLeft}) => Container(
      width: 46,
      height: 1,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: toLeft
              ? [muted.withValues(alpha: 0), muted.withValues(alpha: 0.5)]
              : [muted.withValues(alpha: 0.5), muted.withValues(alpha: 0)],
        ),
      ),
    );

    return Semantics(
      label: poweredBy,
      excludeSemantics: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          fadingLine(toLeft: true),
          const SizedBox(width: 10),
          Column(
            children: [
              Text(
                'POWERED BY',
                style: TextStyle(
                  fontSize: 8.5,
                  letterSpacing: 2,
                  fontWeight: FontWeight.w600,
                  color: muted,
                ),
              ),
              Text.rich(
                TextSpan(
                  text: 'IQO',
                  style: TextStyle(color: scheme.onSurface),
                  children: const [
                    TextSpan(
                      text: 'Labs',
                      style: TextStyle(color: AppColors.goldDeep),
                    ),
                  ],
                ),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
          const SizedBox(width: 10),
          fadingLine(toLeft: false),
        ],
      ),
    );
  }
}
