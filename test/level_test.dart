import 'package:flutter_test/flutter_test.dart';
import 'package:habla/features/profile/domain/cefr.dart';
import 'package:habla/features/profile/domain/profile.dart';

void main() {
  test('Cefr.tryParse', () {
    expect(Cefr.tryParse('B1'), Cefr.b1);
    expect(Cefr.tryParse(null), isNull);
    expect(Cefr.tryParse('Z9'), isNull);
  });

  test('Profile level is null until chosen', () {
    expect(Profile.fromJson({'user_id': 'u', 'cefr_level': null}).level, isNull);
    expect(Profile.fromJson({'user_id': 'u', 'cefr_level': 'A2'}).level, Cefr.a2);
  });
}
