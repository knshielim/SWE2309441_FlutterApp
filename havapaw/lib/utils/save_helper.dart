// A save can hang without internet, so after 10 seconds we treat it as saved on the phone (it uploads later)
import 'dart:async';

import 'package:flutter/foundation.dart';

// Saved, or saved on the phone only
enum SaveOutcome { saved, savedOffline }

// Wait for a save, but not forever
Future<SaveOutcome> saveWithTimeout(Future<void> save, {Duration wait = const Duration(seconds: 10)}) async {
  // Log a late error instead of crashing
  unawaited(save.catchError((Object e) => debugPrint('Save failed: $e')));
  try {
    await save.timeout(wait);
    return SaveOutcome.saved;
  } on TimeoutException {
    return SaveOutcome.savedOffline;
  }
}
