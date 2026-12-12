enum StudentVerificationStatus {
  none,
  pending,
  verified,
  rejected,
}

class UserModel {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String university;
  final String cnicNumber;
  final String avatarUrl;
  final StudentVerificationStatus studentStatus;
  final bool isHost;

  UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.university,
    required this.cnicNumber,
    required this.avatarUrl,
    required this.studentStatus,
    this.isHost = false,
  });

  UserModel copyWith({
    String? id,
    String? name,
    String? email,
    String? phone,
    String? university,
    String? cnicNumber,
    String? avatarUrl,
    StudentVerificationStatus? studentStatus,
    bool? isHost,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      university: university ?? this.university,
      cnicNumber: cnicNumber ?? this.cnicNumber,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      studentStatus: studentStatus ?? this.studentStatus,
      isHost: isHost ?? this.isHost,
    );
  }
}
