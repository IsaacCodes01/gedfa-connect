import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/phone.dart';
import 'package:gedfa_connect/core/utils/validators.dart';
import 'package:gedfa_connect/core/widgets/answer_boxes.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/teams/domain/home_ground.dart';

/// What is typed and tapped on the Home ground form, before it is saved.
class HomeGroundDraft {
  HomeGroundDraft(HomeGround? saved)
    : pitch = saved?.pitch,
      dressingRooms = saved?.dressingRooms,
      officialsRoom = saved?.officialsRoom,
      toilets = saved?.toilets,
      medicalRoom = saved?.medicalRoom,
      vehicle = saved?.vehicle,
      medicName = TextEditingController(text: saved?.medicName),
      medicRole = TextEditingController(text: saved?.medicRole),
      medicPhone = _phone(saved?.medicPhone),
      securityName = TextEditingController(text: saved?.securityName),
      securityPhone = _phone(saved?.securityPhone);

  static TextEditingController _phone(String? saved) =>
      TextEditingController(text: displayGhanaPhone(saved ?? ''));

  PitchType? pitch;
  DressingRooms? dressingRooms;
  bool? officialsRoom;
  bool? toilets;
  MedicalRoom? medicalRoom;
  UsualVehicle? vehicle;
  final TextEditingController medicName;
  final TextEditingController medicRole;
  final TextEditingController medicPhone;
  final TextEditingController securityName;
  final TextEditingController securityPhone;

  HomeGround toGround() => HomeGround(
    pitch: pitch,
    dressingRooms: dressingRooms,
    officialsRoom: officialsRoom,
    toilets: toilets,
    medicalRoom: medicalRoom,
    vehicle: vehicle,
    medicName: medicName.text,
    medicRole: medicRole.text,
    medicPhone: medicPhone.text,
    securityName: securityName.text,
    securityPhone: securityPhone.text,
  );

  void dispose() {
    for (final c in [
      medicName,
      medicRole,
      medicPhone,
      securityName,
      securityPhone,
    ]) {
      c.dispose();
    }
  }
}

/// The Home ground questions (mockup 4d, FM4): at registration, and from
/// Team profile or the FA's team page.
class HomeGroundForm extends StatelessWidget {
  const HomeGroundForm({
    super.key,
    required this.formKey,
    required this.draft,
    required this.enabled,
    required this.onChanged,
    this.groundName,
    this.directions,
    this.intro,
  });

  final GlobalKey<FormState> formKey;
  final HomeGroundDraft draft;
  final bool enabled;

  /// An answer was tapped (the draft has it already).
  final VoidCallback onChanged;

  /// The ground's name and where it is, saved on the team. Null for the
  /// FA, who corrects those with a reason.
  final TextEditingController? groundName;
  final TextEditingController? directions;
  final String? intro;

  static const _yesNo = {true: 'Yes', false: 'No'};

  static Map<T, String> _labels<T extends Enum>(
    List<T> values,
    String Function(T) label,
  ) => {for (final v in values) v: label(v)};

  static String? _optionalPhone(String? value) =>
      (value ?? '').trim().isEmpty ? null : Validators.ghanaPhone(value);

  static String? _optionalName(String? value) =>
      (value ?? '').trim().length == 1 ? 'Write the full name' : null;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    Widget answers<T extends Object>(
      String title,
      Map<T, String> options,
      T? value,
      ValueChanged<T?> set, {
      String? note,
    }) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        if (note != null)
          Text(note, style: TextStyle(fontSize: 12, color: muted)),
        const SizedBox(height: 8),
        AnswerBoxes<T>(
          question: title,
          options: options,
          value: value,
          onChanged: enabled
              ? (v) {
                  set(v);
                  onChanged();
                }
              : null,
        ),
      ],
    );

    return Form(
      key: formKey,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          ResponsiveCenter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (intro != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: Text(
                      intro!,
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                  ),
                if (groundName != null) ...[
                  const _Heading('The ground'),
                  _Band([
                    [
                      _Field(
                        'Name',
                        groundName!,
                        enabled: enabled,
                        max: 80,
                        hint: 'e.g. Fetteh Park',
                        validator: (v) => (v ?? '').trim().length < 2
                            ? 'Enter the home ground'
                            : null,
                      ),
                      _Field(
                        'Where it is',
                        directions!,
                        enabled: enabled,
                        max: 300,
                        hint: 'e.g. Behind the Methodist school',
                        words: false,
                      ),
                    ],
                  ]),
                ],
                const _Heading('What it has'),
                _Band([
                  [
                    answers(
                      'Type of pitch',
                      _labels(PitchType.values, (v) => v.label),
                      draft.pitch,
                      (v) => draft.pitch = v,
                    ),
                  ],
                  [
                    answers(
                      'Dressing rooms',
                      _labels(DressingRooms.values, (v) => v.label),
                      draft.dressingRooms,
                      (v) => draft.dressingRooms = v,
                    ),
                  ],
                  [
                    answers(
                      'A room for the officials',
                      _yesNo,
                      draft.officialsRoom,
                      (v) => draft.officialsRoom = v,
                    ),
                  ],
                  [
                    answers(
                      'Toilets',
                      _yesNo,
                      draft.toilets,
                      (v) => draft.toilets = v,
                    ),
                  ],
                  [
                    answers(
                      'Medical room',
                      _labels(MedicalRoom.values, (v) => v.label),
                      draft.medicalRoom,
                      (v) => draft.medicalRoom = v,
                    ),
                  ],
                  [
                    answers(
                      'Usual vehicle',
                      _labels(UsualVehicle.values, (v) => v.label),
                      draft.vehicle,
                      (v) => draft.vehicle = v,
                      note: 'There for the whole match',
                    ),
                  ],
                ]),
                const _Heading('Medical person'),
                _Band([
                  [
                    _Field(
                      'Name',
                      draft.medicName,
                      enabled: enabled,
                      validator: _optionalName,
                    ),
                    _Field(
                      'Role',
                      draft.medicRole,
                      enabled: enabled,
                      max: 40,
                      hint: 'Doctor, nurse, paramedic…',
                      validator: _optionalName,
                    ),
                    _Field.phone(
                      draft.medicPhone,
                      enabled: enabled,
                      validator: _optionalPhone,
                    ),
                  ],
                ]),
                const _Heading('Security contact'),
                _Band([
                  [
                    _Field(
                      'Name',
                      draft.securityName,
                      enabled: enabled,
                      validator: _optionalName,
                    ),
                    _Field.phone(
                      draft.securityPhone,
                      enabled: enabled,
                      validator: _optionalPhone,
                    ),
                  ],
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
    child: Text(
      text,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    ),
  );
}

/// White bands edge to edge, a line between the questions.
class _Band extends StatelessWidget {
  const _Band(this.blocks);

  final List<List<Widget>> blocks;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final line = BorderSide(color: scheme.outline);
    return Material(
      color: scheme.surface,
      shape: Border(bottom: line),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final block in blocks)
            Container(
              decoration: BoxDecoration(border: Border(top: line)),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, child) in block.indexed) ...[
                    if (i > 0) const SizedBox(height: 12),
                    child,
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A box to type in, its name above it.
class _Field extends StatelessWidget {
  const _Field(
    this.label,
    this.controller, {
    required this.enabled,
    this.max = 60,
    this.hint,
    this.words = true,
    this.validator,
  }) : phone = false;

  const _Field.phone(this.controller, {required this.enabled, this.validator})
    : label = 'Phone',
      max = 16,
      hint = '024 123 4567',
      words = false,
      phone = true;

  final String label;
  final TextEditingController controller;
  final bool enabled;
  final int max;
  final String? hint;
  final bool words;
  final bool phone;
  final FormFieldValidator<String>? validator;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
          ),
        ),
        const SizedBox(height: 4),
        Semantics(
          label: label,
          child: TextFormField(
            controller: controller,
            enabled: enabled,
            decoration: InputDecoration(hintText: hint),
            keyboardType: phone ? TextInputType.phone : null,
            textCapitalization: phone
                ? TextCapitalization.none
                : words
                ? TextCapitalization.words
                : TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            inputFormatters: [LengthLimitingTextInputFormatter(max)],
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: validator,
          ),
        ),
      ],
    );
  }
}

/// Team profile and the FA's team page: what the club said, with Change;
/// or "Not filled in yet" with Fill it in.
class HomeGroundCard extends StatelessWidget {
  const HomeGroundCard({
    super.key,
    required this.ground,
    this.place,
    this.onChange,
  });

  final HomeGround? ground;

  /// "Ojobi Park, Ojobi"; null where the page already says it.
  final String? place;

  /// Null: only to look at.
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ground = this.ground;

    if (ground == null || ground.isEmpty) {
      final ink = dark ? AppColors.darkPendingText : AppColors.pendingText;
      return SoftCard(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: dark ? AppColors.darkPendingBg : AppColors.pendingBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.location_on_outlined, size: 20, color: ink),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              const TextSpan(
                                text: 'Not filled in yet\n',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              TextSpan(
                                text:
                                    'It helps the commissioner on match day.'
                                    '${onChange == null ? '' : ' You can do it any time.'}',
                              ),
                            ],
                          ),
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (onChange != null) ...[
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: onChange,
                    child: const Text('Fill it in'),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    }

    return SoftCard(
      children: [
        for (final (label, value) in [
          if (place != null) ('Ground', place),
          ...ground.lines,
        ])
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: Text(
                    value ?? 'Not said',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: value == null
                          ? FontWeight.w400
                          : FontWeight.w600,
                      color: value == null ? scheme.onSurfaceVariant : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (onChange != null)
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(
              style: softButtonStyle(context),
              onPressed: onChange,
              child: const Text('Change'),
            ),
          ),
      ],
    );
  }
}
