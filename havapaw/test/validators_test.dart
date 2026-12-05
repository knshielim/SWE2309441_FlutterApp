import 'package:flutter_test/flutter_test.dart';
import 'package:havapaw/utils/validators.dart';

// Without loaded translations .tr() returns the key, so the tests check which rule fired.
void main() {
  test('email', () {
    expect(Validators.email(''), 'email_required');
    expect(Validators.email('abc'), 'enter_valid_email');
    expect(Validators.email('a@b'), 'enter_valid_email');
    expect(Validators.email('keisha.n+pets@student.xmu.edu.my'), isNull);
  });

  test('new password', () {
    expect(Validators.newPassword('Ab1'), 'v_password_length');
    expect(Validators.newPassword('abcdefg1'), 'v_password_upper');
    expect(Validators.newPassword('ABCDEFG1'), 'v_password_lower');
    expect(Validators.newPassword('Abcdefgh'), 'v_password_number');
    expect(Validators.newPassword('Abcd efg1'), 'v_password_spaces');
    expect(Validators.newPassword('Abcdefg1', mustDifferFrom: 'Abcdefg1'), 'v_password_same');
    expect(Validators.newPassword('Abcdefg1'), isNull);
  });

  test('names', () {
    expect(Validators.personName('A'), 'v_min_length');
    expect(Validators.personName('Siti Nur'), isNull);
    expect(Validators.personName("O'Neil-Lee"), isNull);
    expect(Validators.personName('R2D2'), 'v_name_letters');
  });

  test('numbers and ranges', () {
    expect(Validators.number('', min: 0.1, max: 150, optional: true), isNull);
    expect(Validators.number('', min: 0.1, max: 150), 'v_required');
    expect(Validators.number('abc', min: 0.1, max: 150), 'v_number');
    expect(Validators.number('0', min: 0.1, max: 150), 'v_range');
    expect(Validators.number('12,5', min: 0.1, max: 150), isNull);
    expect(Validators.parseNumber('12,5'), 12.5);
  });

  test('phone, collar id, wifi', () {
    expect(Validators.phone(''), isNull);
    expect(Validators.phone('+60 12-345 6789'), isNull);
    expect(Validators.phone('12ab'), 'v_phone');
    expect(Validators.collarId(''), isNull);
    expect(Validators.collarId('HavaPaw-ESP32-7BCC'), isNull);
    expect(Validators.collarId('my collar'), 'v_collar_id');
    expect(Validators.wifiSsid(''), 'v_required');
    expect(Validators.wifiSsid('x' * 33), 'v_max_length');
    expect(Validators.wifiPassword(''), isNull);
    expect(Validators.wifiPassword('short'), 'v_wifi_password');
    expect(Validators.wifiPassword('longenough'), isNull);
  });
}
