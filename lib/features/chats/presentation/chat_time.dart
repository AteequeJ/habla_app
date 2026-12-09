// Messaging-app style times, in Spanish (the app's immersion language).

String _two(int n) => n.toString().padLeft(2, '0');

const _weekdays = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

/// "14:05" today, "ayer", a weekday within the last week, else "09/12/26".
String chatListTime(DateTime t, {DateTime? now}) {
  final today = _day(now ?? DateTime.now());
  final days = today.difference(_day(t)).inDays;
  if (days <= 0) return clockTime(t);
  if (days == 1) return 'ayer';
  if (days < 7) return _weekdays[t.weekday - 1];
  return '${_two(t.day)}/${_two(t.month)}/${_two(t.year % 100)}';
}

/// "14:05".
String clockTime(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';

/// Day separator inside a chat: "Hoy", "Ayer", "Lunes", "9/12/2026".
String chatDayLabel(DateTime t, {DateTime? now}) {
  final today = _day(now ?? DateTime.now());
  final days = today.difference(_day(t)).inDays;
  if (days <= 0) return 'Hoy';
  if (days == 1) return 'Ayer';
  if (days < 7) {
    final w = _weekdays[t.weekday - 1];
    return '${w[0].toUpperCase()}${w.substring(1)}';
  }
  return '${t.day}/${t.month}/${t.year}';
}

bool sameDay(DateTime a, DateTime b) => _day(a) == _day(b);
