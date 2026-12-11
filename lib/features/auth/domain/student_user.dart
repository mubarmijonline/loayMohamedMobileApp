import 'package:equatable/equatable.dart';

/// A student linked to a parent account (summary, not full student profile).
class LinkedStudent extends Equatable {
  const LinkedStudent({
    required this.id,
    required this.name,
    this.grade,
    this.avatarUrl,
  });

  final String id;
  final String name;
  final String? grade;
  final String? avatarUrl;

  factory LinkedStudent.fromJson(Map<String, dynamic> json) => LinkedStudent(
        id: (json['_id'] ?? json['id'] ?? '').toString(),
        name: (json['name'] ?? json['full_name'] ?? '').toString(),
        grade: json['grade']?.toString(),
        avatarUrl: (json['avatar_url'] ?? json['avatar'])?.toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'grade': grade,
        'avatar_url': avatarUrl,
      };

  @override
  List<Object?> get props => [id, name, grade, avatarUrl];
}

class StudentUser extends Equatable {
  const StudentUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.phone,
    this.parentPhone,
    this.school,
    this.avatarUrl,
    this.grade,
    this.linkedStudents = const [],
    this.hasPassword = true,
    this.mustChangePassword = false,
  });

  final String id;
  final String name;
  final String email;
  final String role; // expected: 'student'
  final String? phone;
  final String? parentPhone;
  final String? school;
  final String? avatarUrl;
  final String? grade;

  /// Populated for parent accounts — list of students linked to this parent.
  final List<LinkedStudent> linkedStudents;

  /// False only for legacy accounts from the removed Google/Apple sign-in,
  /// which never set a password. Decides how account deletion confirms: a
  /// password prompt for an account without one would make deletion
  /// impossible, which is itself a store rejection.
  final bool hasPassword;

  /// Still on the password the school set: the website asks for a new one
  /// before anything else, and so does the app (parents).
  final bool mustChangePassword;

  bool get isStudent => role.toLowerCase() == 'student';
  bool get isParent => role.toLowerCase() == 'parent';

  /// True if the email is an Apple "Hide My Email" relay address.
  ///
  /// Apple sign-in has been removed from the app, so no NEW account can arrive
  /// with one. This is kept because accounts created before that removal still
  /// carry relay addresses server-side, and `PATCH /student/profile` rejects
  /// them with `422 relay_email_not_allowed` (API_BRIEF §3). Such users are
  /// still routed through Complete-Profile to enter a reachable address.
  bool get hasApplePrivateRelayEmail =>
      email.toLowerCase().endsWith('@privaterelay.appleid.com');

  /// Returns true when one or more of the fields required to actually use the
  /// app (mobile, parent mobile, school, grade) is missing. Gates the app
  /// behind the "Complete your profile" screen. Registration collects all of
  /// these, so in practice this now catches legacy accounts created through
  /// the removed social sign-in flows, which only had name + email.
  bool get isProfileComplete {
    bool has(String? v) => (v ?? '').trim().isNotEmpty;
    return has(phone) &&
        has(parentPhone) &&
        has(school) &&
        has(grade) &&
        !hasApplePrivateRelayEmail;
  }

  factory StudentUser.fromJson(Map<String, dynamic> json) {
    return StudentUser(
      id: (json['_id'] ?? json['id'] ?? json['student_id'] ?? '').toString(),
      name: (json['name'] ?? json['full_name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      role: (json['role'] ?? 'student').toString(),
      phone: (json['phone'] ?? json['mobile'])?.toString(),
      parentPhone: (json['parent_phone'] ??
              json['guardian_phone'] ??
              json['parent_mobile'])
          ?.toString(),
      school: (json['school'] ?? json['school_name'])?.toString(),
      avatarUrl: (json['avatar_url'] ??
              json['avatar'] ??
              json['profile_image'] ??
              json['profile_image_url'] ??
              json['photo_url'] ??
              json['image'] ??
              json['picture'])
          ?.toString(),
      grade: json['grade']?.toString(),
      // Anything but an explicit false counts as having a password: asking
      // for one is the safe default, and the server answers
      // confirmation_required if it was wrong.
      hasPassword: json['has_password'] != false,
      mustChangePassword: json['must_change_password'] == true,
      linkedStudents: (json['linked_students'] as List<dynamic>? ?? [])
          .map(
            (e) => LinkedStudent.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'role': role,
        'phone': phone,
        'parent_phone': parentPhone,
        'school': school,
        'avatar_url': avatarUrl,
        'grade': grade,
        'linked_students': linkedStudents.map((s) => s.toJson()).toList(),
        'has_password': hasPassword,
        'must_change_password': mustChangePassword,
      };

  StudentUser copyWith({
    String? phone,
    String? parentPhone,
    String? school,
    String? name,
    String? avatarUrl,
    String? grade,
    List<LinkedStudent>? linkedStudents,
    bool? mustChangePassword,
  }) =>
      StudentUser(
        id: id,
        name: name ?? this.name,
        email: email,
        role: role,
        phone: phone ?? this.phone,
        parentPhone: parentPhone ?? this.parentPhone,
        school: school ?? this.school,
        avatarUrl: avatarUrl ?? this.avatarUrl,
        grade: grade ?? this.grade,
        linkedStudents: linkedStudents ?? this.linkedStudents,
        hasPassword: hasPassword,
        mustChangePassword: mustChangePassword ?? this.mustChangePassword,
      );

  @override
  List<Object?> get props => [
        id,
        name,
        email,
        role,
        phone,
        parentPhone,
        school,
        avatarUrl,
        grade,
        linkedStudents,
        hasPassword,
        mustChangePassword,
      ];
}
