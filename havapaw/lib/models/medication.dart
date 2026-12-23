// A medication reminder for a pet
class Medication {
  final String? id;
  final String petId;
  final String name;
  final String dosage;
  final String frequency;
  final String? notes;
  final DateTime startDate;
  final DateTime? endDate;
  // Reminder times as minutes after midnight (8:30 pm = 1230)
  final List<int> reminderTimes;
  final bool isActive;

  // Remind once a week instead of every day
  final bool weekly;

  Medication({
    this.id,
    required this.petId,
    required this.name,
    required this.dosage,
    required this.frequency,
    this.notes,
    required this.startDate,
    this.endDate,
    required this.reminderTimes,
    this.isActive = true,
    this.weekly = false,
  });

  // Turn into data for Firebase
  Map<String, dynamic> toMap() {
    return {
      'petId': petId,
      'name': name,
      'dosage': dosage,
      'frequency': frequency,
      'notes': notes,
      'startDate': startDate.toIso8601String(),
      'endDate': endDate?.toIso8601String(),
      'reminderTimes': reminderTimes,
      'isActive': isActive,
      'weekly': weekly,
    };
  }

  // Make a medication from Firebase data
  factory Medication.fromMap(Map<String, dynamic> map, String docId) {
    return Medication(
      id: docId,
      petId: map['petId'] ?? '',
      name: map['name'] ?? '',
      dosage: map['dosage'] ?? '',
      frequency: map['frequency'] ?? '',
      notes: map['notes'],
      startDate: DateTime.parse(map['startDate'] ?? DateTime.now().toIso8601String()),
      endDate: map['endDate'] != null ? DateTime.parse(map['endDate']) : null,
      reminderTimes: map['reminderTimes'] != null
          ? List<int>.from((map['reminderTimes'] as List).map((t) => (t as num).toInt()))
          : [],
      isActive: map['isActive'] ?? true,
      weekly: map['weekly'] ?? false,
    );
  }

  // Frequency choices, in the same order as the dropdown
  static const List<String> frequencyKeys = [
    'once_daily',
    'twice_daily',
    'three_times_daily',
    'every_8_hours',
    'every_12_hours',
    'as_needed',
    'weekly',
  ];

  // Suggested reminder times for a frequency
  static List<int> defaultTimesFor(String frequencyKey) {
    switch (frequencyKey) {
      case 'once_daily':
      case 'weekly':
        return [8 * 60];
      case 'twice_daily':
      case 'every_12_hours':
        return [8 * 60, 20 * 60];
      case 'three_times_daily':
        return [8 * 60, 14 * 60, 20 * 60];
      case 'every_8_hours':
        return [6 * 60, 14 * 60, 22 * 60];
      default:
        return [];
    }
  }

  // Show minutes as a time, e.g. 480 becomes "08:00"
  static String formatTime(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
}
