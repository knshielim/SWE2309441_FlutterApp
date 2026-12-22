import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:havapaw/utils/save_helper.dart';

void main() {
  test('a save that finishes is saved', () async {
    expect(await saveWithTimeout(Future.value()), SaveOutcome.saved);
  });

  test('a save still waiting for the server counts as saved on the phone', () async {
    final pending = Completer<void>();
    expect(await saveWithTimeout(pending.future, wait: const Duration(milliseconds: 20)), SaveOutcome.savedOffline);
  });

  test('a refused save reports the error', () async {
    expect(saveWithTimeout(Future.error(StateError('permission-denied'))), throwsStateError);
  });
}
