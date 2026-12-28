import 'package:gedfa_connect/core/utils/phone.dart';

enum PitchType {
  grass('Natural grass'),
  artificial('Artificial'),
  bare('Bare');

  const PitchType(this.label);
  final String label;
}

enum DressingRooms {
  each('One each'),
  shared('Shared'),
  none('None');

  const DressingRooms(this.label);
  final String label;
}

enum MedicalRoom {
  couch('With a couch'),
  noCouch('No couch'),
  none('None');

  const MedicalRoom(this.label);
  final String label;
}

enum UsualVehicle {
  ambulance('Ambulance'),
  standby('Standby vehicle'),
  none('None');

  const UsualVehicle(this.label);
  final String label;
}

/// 4d2: what a club says its ground has, `homeGrounds/{teamId}`. The match
/// commissioner checks it on match day. All of it is optional; null or ''
/// = the club hasn't said.
///
/// The ground's name and directions stay on the team (`homeGround`,
/// `homeGroundDirections`), where the matches take the venue from. [name]
/// is only a copy, for the commissioner, who can't read the team (4d4).
class HomeGround {
  const HomeGround({
    this.pitch,
    this.dressingRooms,
    this.officialsRoom,
    this.toilets,
    this.medicalRoom,
    this.vehicle,
    this.medicName = '',
    this.medicRole = '',
    this.medicPhone = '',
    this.securityName = '',
    this.securityPhone = '',
    this.name = '',
  });

  final PitchType? pitch;
  final DressingRooms? dressingRooms;

  /// A room for the match officials.
  final bool? officialsRoom;
  final bool? toilets;
  final MedicalRoom? medicalRoom;
  final UsualVehicle? vehicle;

  final String medicName;

  /// "Nurse"
  final String medicRole;
  final String medicPhone;
  final String securityName;
  final String securityPhone;

  /// Written by the repository, never typed here; '' = saved before 4d4.
  final String name;

  bool get isEmpty => toMap().isEmpty;

  /// Only what the club has said, without the [name].
  Map<String, Object> toMap() {
    String? text(String value) => value.trim().isEmpty ? null : value.trim();
    String? phone(String value) => normalizeGhanaPhone(value) ?? text(value);
    return {
      'pitch': ?pitch?.name,
      'dressingRooms': ?dressingRooms?.name,
      'officialsRoom': ?officialsRoom,
      'toilets': ?toilets,
      'medicalRoom': ?medicalRoom?.name,
      'vehicle': ?vehicle?.name,
      'medicName': ?text(medicName),
      'medicRole': ?text(medicRole),
      'medicPhone': ?phone(medicPhone),
      'securityName': ?text(securityName),
      'securityPhone': ?phone(securityPhone),
    };
  }

  static HomeGround? fromMap(Map<String, dynamic>? data) => data == null
      ? null
      : HomeGround(
          pitch: PitchType.values.asNameMap()[data['pitch']],
          dressingRooms:
              DressingRooms.values.asNameMap()[data['dressingRooms']],
          officialsRoom: data['officialsRoom'] as bool?,
          toilets: data['toilets'] as bool?,
          medicalRoom: MedicalRoom.values.asNameMap()[data['medicalRoom']],
          vehicle: UsualVehicle.values.asNameMap()[data['vehicle']],
          medicName: data['medicName'] as String? ?? '',
          medicRole: data['medicRole'] as String? ?? '',
          medicPhone: data['medicPhone'] as String? ?? '',
          securityName: data['securityName'] as String? ?? '',
          securityPhone: data['securityPhone'] as String? ?? '',
          name: data['ground'] as String? ?? '',
        );

  /// The rows people read, in order; null = "Not said".
  List<(String, String?)> get lines => [
    ('Pitch', pitch?.label),
    ('Dressing rooms', _rooms),
    ('Toilets', _yesNo(toilets)),
    ('Medical room', medicalRoom?.label),
    ('Usual vehicle', vehicle?.label),
    ('Medical person', medic),
    ('Security', security),
  ];

  /// "Akosua Badu, nurse" over "024 555 0143"; null = not said.
  String? get medic => _person(medicName, medicRole, medicPhone);
  String? get security => _person(securityName, '', securityPhone);

  static String? _yesNo(bool? value) => switch (value) {
    true => 'Yes',
    false => 'No',
    null => null,
  };

  /// "One each, and one for the officials"
  String? get _rooms => switch ((dressingRooms, officialsRoom)) {
    (null, null) => null,
    (null, true) => 'One for the officials',
    (null, false) => 'None for the officials',
    (final rooms?, null) => rooms.label,
    (DressingRooms.none, true) => 'Only one for the officials',
    (DressingRooms.none, false) => 'None',
    (final rooms?, true) => '${rooms.label}, and one for the officials',
    (final rooms?, false) => '${rooms.label}, none for the officials',
  };

  static String? _person(String name, String role, String phone) {
    final who = [
      if (name.trim().isNotEmpty) name.trim(),
      if (role.trim().isNotEmpty)
        name.trim().isEmpty ? role.trim() : role.trim().toLowerCase(),
    ].join(', ');
    final lines = [
      if (who.isNotEmpty) who,
      if (phone.trim().isNotEmpty) displayGhanaPhone(phone),
    ];
    return lines.isEmpty ? null : lines.join('\n');
  }
}

/// The reminder on the team's Home: until the club has said something, and
/// not for 7 days after "Not now" (Isaac, 28 Dec 2026).
bool showsHomeGroundReminder({
  required HomeGround? ground,
  required DateTime? hiddenAt,
  required DateTime now,
}) =>
    (ground?.isEmpty ?? true) &&
    (hiddenAt == null ||
        !now.isBefore(hiddenAt.add(const Duration(days: 7))));
