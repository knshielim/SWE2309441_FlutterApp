import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:havapaw/widgets/emergency_card.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: child)));

void main() {
  testWidgets('off: one turn-on button and a small share link', (tester) async {
    var toggles = 0, shares = 0;
    await tester.pumpWidget(_wrap(EmergencyCardView(
      petName: 'Peach', active: false, busy: false, loadingLocation: false, locationLabel: '16 Dec, 12:40',
      onToggle: () => toggles++, onShare: () => shares++, onRefresh: () {},
    )));
    expect(find.byType(OutlinedButton), findsOneWidget);
    expect(find.byType(ElevatedButton), findsNothing);
    await tester.tap(find.byType(OutlinedButton));
    await tester.tap(find.byType(TextButton));
    expect((toggles, shares), (1, 1));
  });

  testWidgets('on: share is the main button and turn off is secondary', (tester) async {
    var toggles = 0, shares = 0;
    await tester.pumpWidget(_wrap(EmergencyCardView(
      petName: 'Peach', active: true, busy: false, loadingLocation: false, locationLabel: null,
      onToggle: () => toggles++, onShare: () => shares++, onRefresh: () {},
    )));
    await tester.tap(find.byType(ElevatedButton));
    await tester.tap(find.byType(OutlinedButton));
    expect((toggles, shares), (1, 1));
    expect(tester.takeException(), isNull);
  });
}
