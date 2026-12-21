import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:havapaw/screens/app_tour_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('tour pages through to the end and closes', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AppTourScreen()));
    expect(find.text('tour_welcome_title'), findsOneWidget);
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.text('tour_next'));
      await tester.pumpAndSettle();
    }
    expect(find.text('tour_profile_title'), findsOneWidget);
    expect(find.text('tour_done'), findsOneWidget);
  });

  testWidgets('tour opens only the first time', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => AppTourScreen.showIfFirstTime(context),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(AppTourScreen), findsOneWidget);
    await tester.tap(find.text('tour_skip'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(AppTourScreen), findsNothing);
  });
}
