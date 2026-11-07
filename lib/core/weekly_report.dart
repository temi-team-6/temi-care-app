import 'care_models.dart';

/// Seoul calendar dates represented as UTC dates for timezone-independent ranges.
DateTime seoulDate(DateTime time) {
  final d = time.toUtc().add(const Duration(hours: 9));
  return DateTime.utc(d.year, d.month, d.day);
}

DateTime weekStart(DateTime date) => DateTime.utc(
  date.year,
  date.month,
  date.day,
).subtract(Duration(days: date.weekday - 1));

class WeeklyReport {
  WeeklyReport(List<SessionRecord> all, this.start, {required this.synthetic})
    : records = all.where((r) {
        final date = seoulDate(r.startedAt);
        return r.synthetic == synthetic &&
            !date.isBefore(start) &&
            date.isBefore(start.add(const Duration(days: 7)));
      }).toList();
  final DateTime start;
  final bool synthetic;
  final List<SessionRecord> records;
  List<SessionRecord> get completed =>
      records.where((r) => r.status == 'completed').toList();
  List<double> values(
    double? Function(SessionRecord) metric, {
    DateTime? day,
  }) => completed
      .where((r) => day == null || seoulDate(r.startedAt) == day)
      .map(metric)
      .whereType<double>()
      .where((v) => v.isFinite)
      .toList();
  static double? average(List<double> values) =>
      values.isEmpty ? null : values.reduce((a, b) => a + b) / values.length;
}

class ChatReply {
  const ChatReply({
    required this.text,
    required this.mock,
    required this.generatedAt,
  });
  factory ChatReply.fromJson(Map<String, dynamic> json) => ChatReply(
    text: json['reply'] as String,
    mock: json['mock'] as bool,
    generatedAt: DateTime.parse(json['generated_at'] as String),
  );
  final String text;
  final bool mock;
  final DateTime generatedAt;
}

/// One stored chatbot message for the signed-in account (oldest first).
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.fromUser,
    required this.text,
    required this.mock,
    required this.createdAt,
  });
  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    id: json['id'] as int,
    fromUser: json['role'] == 'user',
    text: json['text'] as String,
    mock: json['mock'] as bool? ?? false,
    createdAt: DateTime.parse(json['created_at'] as String),
  );
  final int id;
  final bool fromUser;
  final String text;
  final bool mock;
  final DateTime createdAt;
}
