enum StudentVerificationStatus { none, pending, verified, rejected }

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

  factory UserModel.fromMap(Map<String, dynamic> map) {
    final statusIndex = map['studentStatus'] is int
        ? map['studentStatus'] as int
        : StudentVerificationStatus.none.index;
    final safeStatusIndex = statusIndex
        .clamp(0, StudentVerificationStatus.values.length - 1)
        .toInt();

    return UserModel(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      email: map['email']?.toString() ?? '',
      phone: map['phone']?.toString() ?? '',
      university: map['university']?.toString() ?? '',
      cnicNumber: map['cnicNumber']?.toString() ?? '',
      avatarUrl: map['avatarUrl']?.toString() ?? '',
      studentStatus: StudentVerificationStatus.values[safeStatusIndex],
      isHost: map['isHost'] == true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'university': university,
      'cnicNumber': cnicNumber,
      'avatarUrl': avatarUrl,
      'studentStatus': studentStatus.index,
      'isHost': isHost,
    };
  }
}
