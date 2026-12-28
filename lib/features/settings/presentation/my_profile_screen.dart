import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/more_paths.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/phone.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/core/widgets/sending.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/more_widgets.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/team_logo.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/settings_widgets.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';

/// Your own details: full name, email, password and the account itself.
///
/// MS-a (mockup S5, Isaac 21 Dec 2026): a short blue banner like More's,
/// then cards with solid coloured icons and pill buttons.
class MyProfileScreen extends ConsumerWidget {
  const MyProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider).value;
    final appUser = ref.watch(appUserProvider).value;
    final team = ref.watch(myTeamProvider).value;
    final hasPassword = ref.watch(authRepositoryProvider).hasPassword;

    final name = (user?.displayName ?? appUser?.displayName ?? '').trim();
    final isTeamAdmin = appUser?.role == UserRole.teamAdmin;

    var step = 0;
    Widget enter(Widget child) => EnterUp(index: step++, child: child);

    return Scaffold(
      appBar: const GedfaAppBar(title: 'My profile'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          enter(
            ProfileBanner.compact(
              name: name.isEmpty ? 'Add your name' : name,
              roleLabel: (appUser?.role?.label ?? 'Account').toUpperCase(),
              club: isTeamAdmin && team != null
                  ? ClubChip(
                      label: team.name,
                      leading: TeamLogo(
                        label: team.shortName,
                        color: team.logoColor,
                        url: team.logoUrl,
                        size: 20,
                      ),
                    )
                  : const ClubChip(
                      label: 'Gomoa East DFA',
                      leading: Icon(Icons.verified_rounded, size: 14),
                    ),
            ),
          ),
          ResponsiveCenter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  enter(const SectionTitle('Personal')),
                  enter(_NameCard(name: name)),
                  if (appUser?.role
                      case UserRole.referee || UserRole.faAdmin) ...[
                    const SizedBox(height: 10),
                    enter(_PhoneCard(uid: appUser!.uid, phone: appUser.phone)),
                  ],
                  const SizedBox(height: 22),
                  enter(const SectionTitle('Sign-in')),
                  enter(
                    SoftCard(
                      children: [
                        _EmailRow(
                          email: user?.email ?? '',
                          confirmed: user?.emailVerified ?? false,
                          canChange: hasPassword,
                        ),
                        _PasswordRow(canChange: hasPassword),
                      ],
                    ),
                  ),
                  if (!hasPassword) ...[
                    const SizedBox(height: 10),
                    enter(const _GoogleNote()),
                  ],
                  const SizedBox(height: 22),
                  enter(const SectionTitle('Account')),
                  enter(
                    _DeleteAccountBox(
                      isTeamAdmin: isTeamAdmin,
                      teamName: team?.name,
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

/// "You sign in with Google…", with Google's G.
class _GoogleNote extends StatelessWidget {
  const _GoogleNote();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: dark ? AppColors.darkCardBorder : AppColors.cardBorder,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Image.asset(
              'assets/images/google_g.png',
              excludeFromSemantics: true,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'You sign in with Google, so Google manages your email '
              'and password.',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Phone (referees 4b2, FA officials 4d6) ───────────────────────────────

/// The number the FA calls, for example when a report is late. An FA
/// official can be a match's commissioner.
class _PhoneCard extends ConsumerWidget {
  const _PhoneCard({required this.uid, required this.phone});

  final String uid;
  final String? phone;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SoftCard(
    children: [
      ValueRow(
        icon: Icons.call_rounded,
        color: AppColors.ghanaGreen,
        label: 'Phone, for the FA only',
        value: phone ?? 'Not added',
        trailing: PillButton(
          label: phone == null ? 'Add' : 'Edit',
          onPressed: () async {
            final number = await showDialog<String>(
              context: context,
              builder: (_) => _PhoneDialog(phone: phone),
            );
            if (number == null) return;
            try {
              await ref.read(phoneBookProvider).saveMine(uid, number);
              if (context.mounted) AppToast.success(context, 'Phone saved.');
            } catch (error) {
              if (context.mounted) {
                AppToast.error(context, appErrorMessage(error));
              }
            }
          },
        ),
      ),
    ],
  );
}

class _PhoneDialog extends StatefulWidget {
  const _PhoneDialog({required this.phone});

  final String? phone;

  @override
  State<_PhoneDialog> createState() => _PhoneDialogState();
}

class _PhoneDialogState extends State<_PhoneDialog> {
  late final _number = TextEditingController(text: widget.phone ?? '');
  String? _error;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  void _save() {
    final phone = normalizeGhanaPhone(_number.text);
    if (phone == null) {
      setState(() => _error = 'Enter a Ghana number, like 024 123 4567');
    } else {
      Navigator.of(context).pop(phone);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Your phone number'),
    content: TextField(
      controller: _number,
      autofocus: true,
      keyboardType: TextInputType.phone,
      decoration: InputDecoration(
        labelText: 'Phone',
        hintText: '024 123 4567',
        helperText: 'Only the FA sees it',
        errorText: _error,
      ),
      onSubmitted: (_) => _save(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}

// ── Full name ────────────────────────────────────────────────────────────

/// Shows the name with an Edit button; Edit turns it into a text field.
class _NameCard extends ConsumerStatefulWidget {
  const _NameCard({required this.name});

  final String name;

  @override
  ConsumerState<_NameCard> createState() => _NameCardState();
}

class _NameCardState extends ConsumerState<_NameCard> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();
  bool _editing = false;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _startEditing() {
    _controller.text = widget.name;
    setState(() => _editing = true);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final newName = _controller.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (newName == widget.name) {
      setState(() => _editing = false);
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).updateName(newName);
      if (!mounted) return;
      setState(() => _editing = false);
      AppToast.success(context, 'Name saved.');
    } catch (error) {
      if (mounted) AppToast.error(context, appErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_editing) {
      return SoftCard(
        children: [
          ValueRow(
            icon: Icons.badge_rounded,
            color: AppColors.deepBlue,
            label: 'Full name',
            value: widget.name.isEmpty ? 'Not added' : widget.name,
            trailing: PillButton(label: 'Edit', onPressed: _startEditing),
          ),
        ],
      );
    }
    return SoftCard(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _controller,
                  enabled: !_busy,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Full name',
                    helperText:
                        'First name and surname, as on official documents',
                  ),
                  textCapitalization: TextCapitalization.words,
                  inputFormatters: [LengthLimitingTextInputFormatter(60)],
                  onFieldSubmitted: (_) => _save(),
                  validator: (value) {
                    final text = value?.trim() ?? '';
                    if (text.isEmpty) return 'Enter your full name';
                    if (!text.contains(' ')) {
                      return 'Enter first name and surname';
                    }
                    if (text.length < 3) return 'The name is too short';
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() => _editing = false),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 40),
                      ),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    BusyButton(
                      label: 'Save',
                      busyLabel: 'Saving…',
                      busy: _busy,
                      onPressed: _save,
                      showSlowNote: false,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(96, 40),
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ── Email ────────────────────────────────────────────────────────────────

class _EmailRow extends StatelessWidget {
  const _EmailRow({
    required this.email,
    required this.confirmed,
    required this.canChange,
  });

  final String email;
  final bool confirmed;
  final bool canChange;

  @override
  Widget build(BuildContext context) {
    return ValueRow(
      icon: Icons.mail_rounded,
      color: AppColors.tileTeal,
      label: 'Email',
      value: email,
      below: confirmed
          ? const StatusPill.ok('Confirmed')
          : const StatusPill.waiting('Not confirmed yet'),
      trailing: canChange
          ? PillButton(
              label: 'Change',
              onPressed: () => context.open(MorePaths.of(context).changeEmail),
            )
          : null,
    );
  }
}

// ── Password ─────────────────────────────────────────────────────────────

/// "Change" emails a reset link to the account's address.
class _PasswordRow extends ConsumerStatefulWidget {
  const _PasswordRow({required this.canChange});

  final bool canChange;

  @override
  ConsumerState<_PasswordRow> createState() => _PasswordRowState();
}

class _PasswordRowState extends ConsumerState<_PasswordRow> {
  bool _busy = false;
  bool _sent = false;

  Future<void> _sendLink() async {
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).sendPasswordResetToMe();
      if (mounted) setState(() => _sent = true);
    } catch (error) {
      if (mounted) AppToast.error(context, appErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = ref.watch(currentUserProvider).value?.email ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ValueRow(
          icon: Icons.lock_rounded,
          color: AppColors.tileSlate,
          label: 'Password',
          value: '••••••••',
          valueStyle: const TextStyle(letterSpacing: 2),
          trailing: widget.canChange
              ? PillButton(
                  label: 'Change',
                  busy: _busy,
                  onPressed: _sent ? null : _sendLink,
                )
              : null,
        ),
        if (_sent) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: InfoBox(
              icon: Icons.mark_email_read_outlined,
              color: AppColors.ghanaGreen,
              child: Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: 'We sent a link to '),
                    TextSpan(
                      text: email,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const TextSpan(
                      text:
                          '. Open it to choose a new password. '
                          'Your old password works until then. '
                          "Check spam if you don't see it.",
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ── Delete account ───────────────────────────────────────────────────────

/// A soft red box that says why the account can't be deleted here; the
/// button stays greyed out (same words as before MS-a).
class _DeleteAccountBox extends StatelessWidget {
  const _DeleteAccountBox({required this.isTeamAdmin, this.teamName});

  final bool isTeamAdmin;
  final String? teamName;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final red = dark ? AppColors.darkError : AppColors.error;
    final ink = Theme.of(context).colorScheme.onSurface;
    final bold = TextStyle(fontWeight: FontWeight.w700, color: ink);

    final message = isTeamAdmin
        ? TextSpan(
            children: [
              const TextSpan(text: 'You manage '),
              TextSpan(text: teamName ?? 'a team', style: bold),
              const TextSpan(
                text:
                    ", so you can't delete your account here. Ask the FA "
                    'to hand the team to another official first.',
              ),
            ],
          )
        : const TextSpan(
            text: 'To delete your account, contact the GEDFA office.',
          );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: dark ? AppColors.darkRejectedBg : AppColors.rejectedBg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.shield_rounded, size: 19, color: red),
              const SizedBox(width: 8),
              Text(
                'Delete my account',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: red,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text.rich(
            message,
            style: TextStyle(fontSize: 12, height: 1.45, color: ink),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: null,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 36),
              shape: const StadiumBorder(),
              side: BorderSide(color: red.withValues(alpha: 0.45), width: 1.5),
              disabledForegroundColor: red.withValues(alpha: 0.45),
              textStyle: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: const Text('Delete my account'),
          ),
        ],
      ),
    );
  }
}
