import 'package:book_me/models/user_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('toMap writes studentStatus as an integer and round-trips', () {
    final user = UserModel(
      id: 'u1',
      name: 'Ayesha',
      email: 'a@example.com',
      phone: '0300',
      university: '',
      cnicNumber: '',
      avatarUrl: '',
      studentStatus: StudentVerificationStatus.verified,
      isHost: true,
    );
    final map = user.toMap();
    expect(map['studentStatus'], 2);
    expect(map['studentStatus'], isA<int>());
    final copy = UserModel.fromMap(map);
    expect(copy.studentStatus, StudentVerificationStatus.verified);
    expect(copy.isHost, isTrue);
    expect(copy.email, 'a@example.com');
  });

  test('fromMap tolerates missing and out-of-range values', () {
    final user = UserModel.fromMap({'studentStatus': 99});
    expect(user.studentStatus, StudentVerificationStatus.rejected);
    expect(user.isHost, isFalse);
    expect(UserModel.fromMap({}).studentStatus, StudentVerificationStatus.none);
  });

  test('status indexes follow 0 none, 1 pending, 2 verified, 3 rejected', () {
    expect(StudentVerificationStatus.values.map((s) => s.index), [0, 1, 2, 3]);
  });
}
