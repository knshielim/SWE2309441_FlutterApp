import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Remembers which pet is selected across the app
class SelectedPetService {
  static String? selectedPetId;
  static final ValueNotifier<int> notifier = ValueNotifier(0);
  static const String _keySelectedPetId = 'selected_pet_id';

  // Tell the screens the pet changed (after drawing, if a screen is being drawn)
  static void _notify() {
    try {
      final scheduler = SchedulerBinding.instance;
      if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
        scheduler.addPostFrameCallback((_) => notifier.value++);
        return;
      }
    } catch (_) {
      // No app running (tests), tell them now
    }
    notifier.value++;
  }

  // Load the saved pet
  static Future<void> loadSelectedPetId() async {
    final prefs = await SharedPreferences.getInstance();
    selectedPetId = prefs.getString(_keySelectedPetId);
  }

  // Save the selected pet
  static Future<void> _saveSelectedPetId() async {
    final prefs = await SharedPreferences.getInstance();
    if (selectedPetId != null) {
      await prefs.setString(_keySelectedPetId, selectedPetId!);
    } else {
      await prefs.remove(_keySelectedPetId);
    }
  }

  // Position of the selected pet in the list
  static int activeIndex(List<String> petIds) {
    if (petIds.isEmpty) return 0;
    if (selectedPetId != null) {
      final index = petIds.indexOf(selectedPetId!);
      if (index >= 0) return index;
    }
    return 0;
  }

  // Pick the first pet if the selected one is gone
  static void ensureValidSelection(List<String> petIds) {
    if (petIds.isEmpty) {
      if (selectedPetId != null) {
        selectedPetId = null;
        _saveSelectedPetId();
        _notify();
      }
      return;
    }
    if (selectedPetId == null || !petIds.contains(selectedPetId)) {
      selectedPetId = petIds.first;
      _saveSelectedPetId();
      _notify();
    }
  }

  // Select a pet
  static void selectPet(String petId) {
    if (selectedPetId == petId) return;
    selectedPetId = petId;
    _saveSelectedPetId();
    _notify();
  }

  // Select the next pet
  static void selectNext(List<String> petIds) {
    if (petIds.isEmpty) return;
    final current = activeIndex(petIds);
    selectPet(petIds[(current + 1) % petIds.length]);
  }

  // Select the previous pet
  static void selectPrevious(List<String> petIds) {
    if (petIds.isEmpty) return;
    final current = activeIndex(petIds);
    selectPet(petIds[(current - 1 + petIds.length) % petIds.length]);
  }

  // Update the selection after a pet is deleted
  static void handlePetRemoved(String removedPetId, List<String> remainingPetIds) {
    if (remainingPetIds.isEmpty) {
      if (selectedPetId != null) {
        selectedPetId = null;
        _saveSelectedPetId();
        _notify();
      }
      return;
    }
    if (selectedPetId == removedPetId || !remainingPetIds.contains(selectedPetId)) {
      selectPet(remainingPetIds.first);
    }
  }
}
