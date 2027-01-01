import 'dart:convert';

const totalDays = 75;

class Task {
  const Task(this.id, this.title, this.detail);

  final String id;
  final String title;
  final String detail;
}

const photoTaskId = 'photo';

// Edit this list to change the daily checklist.
const tasks = [
  Task('diet', 'Follow your diet', 'No cheat meals'),
  Task('alcohol', 'No alcohol', 'Zero'),
  Task('workout1', 'Workout 1', '45 minutes'),
  Task('workout2', 'Workout 2', '45 minutes, one of the two outdoors'),
  Task('water', 'Drink a gallon of water', 'Spread it through the day'),
  Task('read', 'Read 10 pages', 'Nonfiction'),
  Task(photoTaskId, 'Progress photo', 'Tap the camera to add it'),
];

class Challenge {
  Challenge({
    this.start,
    this.attempt = 0,
    Map<int, Set<String>>? done,
    Map<int, String>? notes,
  }) : done = done ?? {},
       notes = notes ?? {};

  factory Challenge.fromJson(String? source) {
    if (source == null) return Challenge();
    final data = jsonDecode(source) as Map<String, dynamic>;
    final start = data['start'] as String?;
    final done = data['done'] as Map<String, dynamic>;
    // Saves made before notes existed don't have this.
    final notes = data['notes'] as Map<String, dynamic>? ?? {};
    return Challenge(
      start: start == null ? null : DateTime.parse(start),
      attempt: data['attempt'] as int,
      done: {
        for (final e in done.entries)
          int.parse(e.key): (e.value as List<dynamic>).cast<String>().toSet(),
      },
      notes: {
        for (final e in notes.entries) int.parse(e.key): e.value as String,
      },
    );
  }

  DateTime? start;
  int attempt;
  Map<int, Set<String>> done;
  Map<int, String> notes;

  String toJson() => jsonEncode({
    'start': start?.toIso8601String(),
    'attempt': attempt,
    'done': {for (final e in done.entries) '${e.key}': e.value.toList()},
    'notes': {for (final e in notes.entries) '${e.key}': e.value},
  });

  void begin(DateTime now) {
    start = DateTime(now.year, now.month, now.day);
    attempt++;
    done = {};
    notes = {};
  }

  /// The calendar date of a day in the challenge.
  DateTime dateOf(int day) {
    final s = start!;
    return DateTime(s.year, s.month, s.day + day - 1);
  }

  void setNote(int day, String text) {
    text.trim().isEmpty ? notes.remove(day) : notes[day] = text;
  }

  /// Which day of the challenge it is, from 1 to 75.
  int today(DateTime now) {
    final s = start!;
    final days = DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime.utc(s.year, s.month, s.day)).inDays;
    return (days + 1).clamp(1, totalDays);
  }

  bool isDone(int day, String taskId) => done[day]?.contains(taskId) ?? false;

  int countDone(int day) => tasks.where((t) => isDone(day, t.id)).length;

  bool isComplete(int day) => countDone(day) == tasks.length;

  void setDone(int day, String taskId, bool value) {
    final set = done.putIfAbsent(day, () => {});
    value ? set.add(taskId) : set.remove(taskId);
  }

  /// The first day before today that wasn't finished, or null.
  int? missedDay(DateTime now) {
    final current = today(now);
    for (var d = 1; d < current; d++) {
      if (!isComplete(d)) return d;
    }
    return null;
  }

  bool get finished {
    for (var d = 1; d <= totalDays; d++) {
      if (!isComplete(d)) return false;
    }
    return true;
  }

  String photoKey(int day) => 'attempt$attempt-day$day';
}
