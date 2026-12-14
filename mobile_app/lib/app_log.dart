// categories for filtering events on the logs page
enum LogCategory { door, lamp, plug, alarm, system }

// single timestamped event item stored in history
class AppLogEntry {
  final String time;
  final LogCategory category;
  final String title;
  final String detail;

  const AppLogEntry({
    required this.time,
    required this.category,
    required this.title,
    required this.detail,
  });

  Map<String, String> toMap() => {
        'time': time,
        'category': category.name,
        'title': title,
        'detail': detail,
      };

  factory AppLogEntry.fromMap(Map<String, dynamic> map) {
    final rawCat = map['category'] as String? ?? 'system';
    final cat = LogCategory.values.firstWhere(
      (e) => e.name == rawCat,
      orElse: () => LogCategory.system,
    );
    return AppLogEntry(
      time: map['time'] as String? ?? '',
      category: cat,
      title: map['title'] as String? ?? '',
      detail: map['detail'] as String? ?? '',
    );
  }
}
