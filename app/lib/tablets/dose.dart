/// One tablet at one time of the day. "1-0-1" becomes two doses.
class Dose {
  const Dose({required this.id, required this.name, required this.minutes});

  final int id;
  final String name;

  /// Minutes after midnight: 8:00 pm is 1200.
  final int minutes;
}

/// 25 December 2026 -> "2026-12-25".
String dayKey(DateTime t) =>
    '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

/// The dose to show on the home screen: the first one today that is not taken yet, even if its
/// time has passed. When all are taken, it is the first one of tomorrow.
Dose? nextDose(List<Dose> doses, Set<int> taken) {
  if (doses.isEmpty) return null;
  final sorted = [...doses]..sort((a, b) => a.minutes.compareTo(b.minutes));
  return sorted.firstWhere((d) => !taken.contains(d.id), orElse: () => sorted.first);
}
