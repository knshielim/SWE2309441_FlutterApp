import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:havapaw/services/emergency_contacts_service.dart';
import 'package:havapaw/services/live_share_service.dart';
import 'package:havapaw/widgets/emergency_share_sheet.dart';

void main() {
  test('tokens are 32 lowercase hex characters and differ', () {
    final a = LiveShareService.newToken(Random(1));
    final b = LiveShareService.newToken(Random(2));
    expect(RegExp(r'^[a-f0-9]{32}$').hasMatch(a), isTrue);
    expect(a, isNot(b));
    expect(LiveShareService.urlFor(a), endsWith('/liveLocation?t=$a'));
  });

  test('phone numbers are cleaned for SMS and WhatsApp', () {
    const intl = EmergencyContact(name: 'Mum', phone: '+60 12-345 6789');
    expect(intl.smsNumber, '+60123456789');
    expect(intl.whatsappNumber, '60123456789');
    const local = EmergencyContact(name: 'Friend', phone: '012-345 6789');
    expect(local.whatsappNumber, '60123456789'); // Malaysian local number gets +60
  });

  test('contacts without a phone number are ignored', () {
    final list = EmergencyContactsService.parse([
      {'name': 'A', 'phone': '+60123'},
      {'name': 'B'},
      'junk',
    ]);
    expect(list.map((c) => c.name), ['A']);
  });

  test('SMS and WhatsApp links carry the encoded message', () {
    const c = EmergencyContact(name: 'Mum', phone: '+60 12-345 6789');
    const msg = 'Peach is lost: https://x.test/liveLocation?t=abc&y=1';
    expect(smsUri(c, msg).toString(), startsWith('sms:+60123456789?body=Peach%20is%20lost'));
    expect(whatsappUri(c, msg).toString(), contains('wa.me/60123456789?text='));
    expect(whatsappUri(c, msg).toString(), contains('%26y%3D1'));
  });
}
