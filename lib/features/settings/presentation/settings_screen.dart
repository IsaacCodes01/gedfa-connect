import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/features/settings/data/data_saver_provider.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/more_widgets.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/settings_widgets.dart';

/// How the app behaves on this phone: appearance, data saver and (later)
/// notifications. Personal details live on My profile instead.
///
/// MS-a (mockup S5, Isaac 21 Dec 2026): three picture cards for the look,
/// Data saver with a small preview, and the notification switches under a
/// gold "coming before the pilot" band.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    var step = 0;
    Widget enter(Widget child) => EnterUp(index: step++, child: child);

    return Scaffold(
      appBar: const GedfaAppBar(title: 'Settings'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
        children: [
          ResponsiveCenter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                enter(const SectionTitle('Appearance')),
                enter(const _AppearancePicker()),
                const SizedBox(height: 22),
                enter(const SectionTitle('Mobile data')),
                enter(const _DataSaverCard()),
                const SizedBox(height: 22),
                enter(const SectionTitle('Notifications')),
                enter(const _NotificationsPreview()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Appearance ───────────────────────────────────────────────────────────

class _AppearancePicker extends ConsumerWidget {
  const _AppearancePicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    void pick(ThemeMode m) => ref.read(themeModeProvider.notifier).setMode(m);

    Widget card(ThemeMode m, IconData icon, String name) => Expanded(
      child: LookCard(
        mode: m,
        icon: icon,
        name: name,
        selected: mode == m,
        onTap: () => pick(m),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            card(ThemeMode.light, Icons.light_mode_rounded, 'Light'),
            const SizedBox(width: 10),
            card(ThemeMode.dark, Icons.dark_mode_rounded, 'Dark'),
            const SizedBox(width: 10),
            card(ThemeMode.system, Icons.brightness_auto_rounded, 'System'),
          ],
        ),
        const HintLine(
          icon: Icons.info_outline_rounded,
          text: "System follows your phone's setting.",
        ),
      ],
    );
  }
}

/// One look to pick: a tiny phone drawn in that look, its name, and a gold
/// edge with a tick when it is the one in use.
class LookCard extends StatelessWidget {
  const LookCard({
    super.key,
    required this.mode,
    required this.icon,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final ThemeMode mode;
  final IconData icon;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final edge = selected
        ? AppColors.ghanaGold
        : (dark ? AppColors.darkCardBorder : AppColors.cardBorder);

    return Semantics(
      button: true,
      selected: selected,
      label: '$name look',
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: edge, width: 2),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: AppColors.ghanaGold.withValues(alpha: 0.25),
                          spreadRadius: 3,
                        ),
                      ]
                    : null,
              ),
              child: Column(
                children: [
                  _TinyPhone(mode: mode),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: 15),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (selected)
              Positioned(
                top: -8,
                right: -8,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: const BoxDecoration(
                    color: AppColors.ghanaGold,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 15,
                    color: AppColors.navy,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A tiny phone screen: the navy bar with its gold line and three rows.
/// System is half light, half dark.
class _TinyPhone extends StatelessWidget {
  const _TinyPhone({required this.mode});

  final ThemeMode mode;

  @override
  Widget build(BuildContext context) {
    final (page, row) = switch (mode) {
      ThemeMode.light => (AppColors.background, Colors.white),
      ThemeMode.dark => (AppColors.darkBackground, AppColors.darkSurface),
      ThemeMode.system => (
        AppColors.background,
        AppColors.tileGrey.withValues(alpha: 0.45),
      ),
    };
    Widget bar(double widthFactor) => FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: widthFactor,
      child: Container(
        height: 8,
        decoration: BoxDecoration(
          color: row,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );

    return Container(
      height: 74,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: mode == ThemeMode.system ? null : page,
        borderRadius: BorderRadius.circular(10),
        gradient: mode == ThemeMode.system
            ? const LinearGradient(
                stops: [0.5, 0.5],
                colors: [AppColors.background, AppColors.darkBackground],
              )
            : null,
      ),
      padding: const EdgeInsets.all(6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 14,
            decoration: const BoxDecoration(
              color: AppColors.navy,
              borderRadius: BorderRadius.vertical(top: Radius.circular(4)),
              border: Border(
                bottom: BorderSide(color: AppColors.ghanaGold, width: 2),
              ),
            ),
          ),
          const SizedBox(height: 4),
          bar(0.8),
          const SizedBox(height: 4),
          bar(1),
          const SizedBox(height: 4),
          bar(0.6),
        ],
      ),
    );
  }
}

// ── Data saver ───────────────────────────────────────────────────────────

class _DataSaverCard extends ConsumerWidget {
  const _DataSaverCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(dataSaverProvider);
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return SoftCard(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ValueRow(
              icon: Icons.data_saver_on_rounded,
              color: AppColors.greenInk,
              title: 'Data saver',
              subtitle:
                  "Don't load player photos in lists; show initials "
                  'instead. Opening a player still shows their photo.',
              trailing: Switch(
                value: on,
                onChanged: (value) =>
                    ref.read(dataSaverProvider.notifier).setOn(value),
              ),
            ),
            // What lists look like with it off (photos) or on (initials)
            Padding(
              padding: const EdgeInsets.fromLTRB(60, 0, 14, 12),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: Row(
                  key: ValueKey(on),
                  children: [
                    if (on)
                      const Faces(names: ['Kwame M', 'Yaw D', 'Esi A'], more: 0)
                    else
                      const _PhotoFaces(),
                    const SizedBox(width: 6),
                    Text(
                      on ? 'Lists show initials' : 'Lists show photos',
                      style: TextStyle(fontSize: 11, color: muted),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Three little drawn "photos" (a head and shoulders).
class _PhotoFaces extends StatelessWidget {
  const _PhotoFaces();

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    const backs = [
      AppColors.photoBackA,
      AppColors.photoBackB,
      AppColors.photoBackC,
    ];
    return SizedBox(
      width: 3 * 16.0 + 6,
      height: 22,
      child: Stack(
        children: [
          for (var i = 0; i < backs.length; i++)
            Positioned(
              left: i * 16.0,
              child: Container(
                width: 22,
                height: 22,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: backs[i],
                  shape: BoxShape.circle,
                  border: Border.all(color: surface, width: 2),
                ),
                child: const Stack(
                  children: [
                    Positioned(
                      left: 5,
                      top: 3,
                      child: CircleAvatar(
                        radius: 4,
                        backgroundColor: AppColors.photoSkin,
                      ),
                    ),
                    Positioned(
                      left: 1,
                      top: 12,
                      child: CircleAvatar(
                        radius: 8,
                        backgroundColor: AppColors.deepBlue,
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

// ── Notifications (not built yet) ────────────────────────────────────────

class _NotificationsPreview extends StatelessWidget {
  const _NotificationsPreview();

  @override
  Widget build(BuildContext context) {
    const items = [
      (
        Icons.how_to_reg_rounded,
        'Player approvals',
        'Approved or rejected by the FA',
        AppColors.deepBlue,
      ),
      (
        Icons.calendar_month_rounded,
        'Fixtures',
        'New and changed matches',
        AppColors.tileTeal,
      ),
      (
        Icons.campaign_rounded,
        'FA announcements',
        'News from the district FA',
        AppColors.tileOrange,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SoftCard(
          header: const SoonBand(
            text: 'Phone alerts are coming before the pilot',
          ),
          children: [
            for (final (icon, title, subtitle, color) in items)
              ValueRow(
                icon: icon,
                color: color,
                title: title,
                subtitle: subtitle,
                dimmed: true,
                // Greyed out until notifications exist
                trailing: const Switch(value: false, onChanged: null),
              ),
          ],
        ),
        const HintLine(
          icon: Icons.notifications_rounded,
          text: 'Everything always appears under the bell.',
        ),
      ],
    );
  }
}
