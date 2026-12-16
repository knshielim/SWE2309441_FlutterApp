import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:havapaw/widgets/shortcut_widgets.dart';

void main() {
  testWidgets('shortcut strip and list render and respond to taps', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          ShortcutStrip(items: [
            ShortcutItem(icon: Icons.chat, label: 'Vet', color: ShortcutColors.indigo, onTap: () => taps++),
            const ShortcutItem(icon: Icons.picture_as_pdf, label: 'Report', color: ShortcutColors.rose, busy: true),
          ]),
          ShortcutList(items: [
            ShortcutItem(icon: Icons.show_chart, label: 'Trends', subtitle: 'Charts', color: ShortcutColors.teal, onTap: () => taps++),
          ]),
        ]),
      ),
    ));
    expect(find.text('Charts'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.text('Vet'));
    await tester.tap(find.text('Trends'));
    expect(taps, 2);
  });
}
