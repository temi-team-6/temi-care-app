class Resident {
  const Resident({required this.id, required this.name, this.birthYear});
  factory Resident.fromJson(Map<String, dynamic> json) => Resident(
    id: json['id'] as int,
    name: json['name'] as String,
    birthYear: json['birth_year'] as int?,
  );
  final int id;
  final String name;
  final int? birthYear;
  String get birthLabel => birthYear == null ? '출생연도 미등록' : '$birthYear년생';
}

class CareRequest {
  const CareRequest({
    required this.id,
    required this.residentId,
    required this.role,
    required this.priority,
    required this.text,
    required this.kind,
    required this.createdAt,
    this.options = const [],
    this.status = 'pending',
    this.answer,
    this.answeredAt,
    this.explanation,
  });
  factory CareRequest.fromJson(Map<String, dynamic> json) => CareRequest(
    id: json['id'] as int,
    residentId: json['resident_id'] as int?,
    role: json['target_role'] as String,
    priority: json['priority'] as String,
    text: json['text'] as String,
    kind: json['kind'] as String,
    createdAt: DateTime.parse(json['created_at'] as String),
    options: (json['options'] as List<dynamic>? ?? []).cast<String>(),
    status: json['status'] as String? ?? 'pending',
    answer: json['answer'] as String?,
    answeredAt: json['answered_at'] == null
        ? null
        : DateTime.parse(json['answered_at'] as String),
    explanation: json['explanation'] as String?,
  );
  final int id;
  final int? residentId;
  final String role;
  final String priority;
  final String text;
  final String kind;
  final DateTime createdAt;
  final List<String> options;
  final String status;
  final String? answer;
  final DateTime? answeredAt;

  /// Why the agent is asking (written by Claude from the rule-based draft).
  /// Null for older servers and for request kinds without an explanation.
  final String? explanation;
  bool get hasExplanation => (explanation ?? '').trim().isNotEmpty;
  bool get urgent => priority == 'urgent';
  int get rank => switch (priority) {
    'urgent' => 0,
    'normal' => 1,
    'digest' => 2,
    _ => 3,
  };
  String get priorityLabel => switch (priority) {
    'urgent' => '즉시 확인 요청',
    'digest' => '일일 요약',
    _ => '확인 요청',
  };
}

class SessionRecord {
  const SessionRecord({
    required this.id,
    required this.startedAt,
    required this.status,
    required this.synthetic,
    required this.speed,
    required this.animalsCost,
    required this.countdownCost,
    required this.invalidTrials,
  });
  factory SessionRecord.fromJson(Map<String, dynamic> json) {
    final cost = json['dual_task_cost'] as Map<String, dynamic>;
    return SessionRecord(
      id: json['session_id'] as int,
      startedAt: DateTime.parse(json['started_at'] as String),
      status: json['status'] as String,
      synthetic: json['synthetic'] as bool,
      speed: (json['single_speed_mps'] as num?)?.toDouble(),
      animalsCost: (cost['animals'] as num?)?.toDouble(),
      countdownCost: (cost['countdown'] as num?)?.toDouble(),
      invalidTrials: json['invalid_trials'] as int,
    );
  }
  final int id;
  final DateTime startedAt;
  final String status;
  final bool synthetic;
  final double? speed;
  final double? animalsCost;
  final double? countdownCost;
  final int invalidTrials;
  String get statusLabel => switch (status) {
    'completed' => '검사 완료',
    'active' => '검사 진행 중',
    'aborted' => '검사 중단',
    _ => '상태 미확인',
  };
  String get speedLabel =>
      speed == null ? '측정값 없음' : '${speed!.toStringAsFixed(2)} m/s';
}

class Observation {
  const Observation({
    required this.id,
    required this.text,
    required this.source,
    required this.createdAt,
  });
  factory Observation.fromJson(Map<String, dynamic> json) => Observation(
    id: json['id'] as int,
    text: json['text'] as String,
    source: json['source'] as String,
    createdAt: DateTime.parse(json['created_at'] as String),
  );
  final int id;
  final String text;
  final String source;
  final DateTime createdAt;
  String get sourceLabel => switch (source) {
    'staff' => '요양사',
    'guardian' => '보호자',
    'agent' => '검사 안내',
    _ => '시스템',
  };
}

class ResidentSummary {
  const ResidentSummary({
    required this.resident,
    required this.sessions,
    this.error,
  });
  final Resident resident;
  // Null means the request failed; an empty list means no records exist.
  final List<SessionRecord>? sessions;
  final String? error;
  SessionRecord? get latest =>
      sessions == null || sessions!.isEmpty ? null : sessions!.first;
}

class DashboardData {
  const DashboardData({
    required this.residents,
    required this.requests,
    required this.requestsError,
    required this.loadedAt,
  });
  final List<ResidentSummary> residents;
  final List<CareRequest>? requests;
  final String? requestsError;
  final DateTime loadedAt;
  List<CareRequest> requestsFor(int id) =>
      (requests ?? []).where((r) => r.residentId == id).toList();
  List<ResidentSummary> get prioritized {
    final result = residents.toList();
    int rank(ResidentSummary s) {
      final items = requestsFor(s.resident.id);
      return items.isEmpty
          ? 4
          : items.map((r) => r.rank).reduce((a, b) => a < b ? a : b);
    }

    result.sort((a, b) {
      final priority = rank(a).compareTo(rank(b));
      if (priority != 0) return priority;
      final count = requestsFor(b.resident.id).length
          .compareTo(requestsFor(a.resident.id).length);
      return count != 0 ? count : a.resident.name.compareTo(b.resident.name);
    });
    return result;
  }
}

String displayTime(DateTime value) {
  final d = value.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}.${two(d.month)}.${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}
