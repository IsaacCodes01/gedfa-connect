import 'package:gedfa_connect/core/constants/user_role.dart';

class AppUser {
  const AppUser({
    required this.uid,
    required this.role,
    this.teamId,
    this.displayName,
    this.email,
    this.isChairman = false,
    this.phone,
  });

  final String uid;
  final UserRole? role;
  final String? teamId;
  final String? displayName;
  final String? email;

  /// The FA chairman (set by hand in the console). Only he invites and
  /// removes FA officials.
  final bool isChairman;

  /// A referee's own number, "+233241234567": for the FA only (4b2).
  final String? phone;

  factory AppUser.fromMap(String uid, Map<String, dynamic> data) {
    return AppUser(
      uid: uid,
      role: UserRole.fromString(data['role'] as String?),
      teamId: data['teamId'] as String?,
      displayName: data['displayName'] as String?,
      email: data['email'] as String?,
      isChairman: data['isChairman'] == true,
      phone: data['phone'] as String?,
    );
  }

  /// The same fields as [AppUser.fromMap] reads, so the phone can keep a
  /// copy (`RememberedUser`, S3) and read it back.
  Map<String, dynamic> toMap() => {
    'role': ?role?.name,
    'teamId': ?teamId,
    'displayName': ?displayName,
    'email': ?email,
    if (isChairman) 'isChairman': true,
    'phone': ?phone,
  };
}
