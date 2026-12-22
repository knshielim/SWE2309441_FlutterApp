// Firestore saves only finish when the server confirms them. Without a good
// connection the change is kept on the phone and sent later, but the save would
// keep waiting, leaving a form spinning forever. This waits a few seconds, then
// treats the change as saved on the phone.
import 'dart:async';

import 'package:flutter/foundation.dart';

enum SaveOutcome { saved, savedOffline }

Future<SaveOutcome> saveWithTimeout(Future<void> save, {Duration wait = const Duration(seconds: 10)}) async {
  // A rejection that arrives after the timeout is only logged, never left unhandled
  unawaited(save.catchError((Object e) => debugPrint('Save failed: $e')));
  try {
    await save.timeout(wait);
    return SaveOutcome.saved;
  } on TimeoutException {
    return SaveOutcome.savedOffline;
  }
}
