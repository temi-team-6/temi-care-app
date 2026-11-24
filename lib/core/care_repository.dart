import 'auth_client.dart';
import 'auth_controller.dart';
import 'care_models.dart';
import 'weekly_report.dart';

class CareRepository {
  const CareRepository(this.auth);
  final AuthController auth;

  Future<ChatReply> chat(int residentId, String message) async {
    if (auth.user?.role != UserRole.guardian) {
      throw const ApiException('질문 챗봇은 보호자 계정에서 사용할 수 있습니다.');
    }
    final text = message.trim();
    if (text.isEmpty || text.length > 2000) {
      throw const ApiException('질문을 1~2000자로 입력해 주세요.');
    }
    final json = await auth.postObject('chat', {
      'resident_id': residentId,
      'message': text,
    });
    try {
      final reply = ChatReply.fromJson(json);
      if (reply.text.trim().isEmpty) throw const FormatException('Empty reply');
      return reply;
    } on TypeError {
      throw const ApiException(
        '질문은 저장됐을 수 있으나 답변을 읽지 못했습니다. 관찰 기록을 확인해 주세요.',
        uncertain: true,
      );
    } on FormatException {
      throw const ApiException(
        '질문은 저장됐을 수 있으나 답변을 읽지 못했습니다. 관찰 기록을 확인해 주세요.',
        uncertain: true,
      );
    }
  }

  Future<List<T>> _list<T>(
    String path,
    T Function(Map<String, dynamic>) parse,
  ) async {
    final data = await auth.getList(path);
    try {
      return data.map((item) => parse(item as Map<String, dynamic>)).toList();
    } on TypeError {
      throw const ApiException('받은 정보의 형식을 확인하지 못했습니다. 다시 시도해 주세요.');
    } on FormatException {
      throw const ApiException('기록 날짜를 읽지 못했습니다. 다시 시도해 주세요.');
    }
  }

  /// Previous chatbot conversation of this account about the resident.
  Future<List<ChatMessage>> chatHistory(int residentId) async {
    final items = await _list('residents/$residentId/chat', ChatMessage.fromJson);
    items.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return items;
  }

  Future<List<Resident>> residents() => _list('residents', Resident.fromJson);
  Future<List<SessionRecord>> sessions(int id) async {
    final items = await _list('residents/$id/trend', SessionRecord.fromJson);
    items.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return items;
  }

  Future<SessionDetail> session(int residentId, int sessionId) async {
    try {
      return SessionDetail.fromJson(
        await auth.getObject('residents/$residentId/sessions/$sessionId'),
      );
    } on TypeError {
      throw const ApiException('검사 내용을 읽지 못했습니다. 다시 시도해 주세요.');
    }
  }

  Future<List<CareRequest>> requests({String? status = 'pending'}) async {
    final items = await _list(
      status == null ? 'requests' : 'requests?status=$status',
      CareRequest.fromJson,
    );
    final role = auth.user?.role == UserRole.guardian ? 'guardian' : 'staff';
    final scoped = items
        .where((r) => r.role == role && (status == null || r.status == status))
        .toList();
    scoped.sort((a, b) {
      if (status == 'answered') {
        return (b.answeredAt ?? b.createdAt).compareTo(
          a.answeredAt ?? a.createdAt,
        );
      }
      final priority = a.rank.compareTo(b.rank);
      return priority != 0 ? priority : b.createdAt.compareTo(a.createdAt);
    });
    return scoped;
  }

  Future<CareRequest?> request(int id) async {
    final all = await requests(status: null);
    return all.where((r) => r.id == id).firstOrNull;
  }

  Future<CareRequest> answerRequest(CareRequest request, String answer) async {
    final role = auth.user?.role == UserRole.guardian ? 'guardian' : 'staff';
    if (request.role != role || auth.user == null) {
      throw const ApiException('이 요청에 답변할 권한이 없습니다.');
    }
    if (request.status != 'pending') {
      throw const ApiException('이미 종료된 요청입니다.', statusCode: 409);
    }
    final value = answer.trim();
    if (value.isEmpty) throw const ApiException('답변을 입력하거나 선택해 주세요.');
    if (request.options.isNotEmpty && !request.options.contains(value)) {
      throw const ApiException('제공된 답변 중 하나를 선택해 주세요.');
    }
    final json = await auth.postObject('requests/${request.id}/answer', {
      'answer': value,
    });
    try {
      final saved = CareRequest.fromJson(json);
      if (saved.id != request.id ||
          saved.status != 'answered' ||
          saved.answer != value) {
        throw const ApiException(
          '답변 저장 결과를 확인하지 못했습니다. 요청 상태를 확인해 주세요.',
          uncertain: true,
        );
      }
      return saved;
    } on TypeError {
      throw const ApiException(
        '답변 저장 응답을 읽지 못했습니다. 요청 상태를 확인해 주세요.',
        uncertain: true,
      );
    } on FormatException {
      throw const ApiException(
        '답변 저장 응답을 읽지 못했습니다. 요청 상태를 확인해 주세요.',
        uncertain: true,
      );
    }
  }

  Future<int> saveObservation(int residentId, String text) async {
    if (auth.user?.role != UserRole.staff) {
      throw const ApiException('현장 메모는 요양사 계정에서 작성할 수 있습니다.');
    }
    final value = text.trim();
    if (value.isEmpty) throw const ApiException('메모 내용을 입력해 주세요.');
    final json = await auth.postObject('residents/$residentId/observations', {
      'text': value,
    });
    final id = json['id'];
    if (id is! int) {
      throw const ApiException(
        '메모 저장 응답을 확인하지 못했습니다. 관찰 기록을 확인해 주세요.',
        uncertain: true,
      );
    }
    return id;
  }

  Future<Resident> resident(int id) async {
    try {
      return Resident.fromJson(await auth.getObject('residents/$id'));
    } on TypeError {
      throw const ApiException('어르신 정보를 읽지 못했습니다. 다시 시도해 주세요.');
    }
  }

  Future<List<Observation>> observations(int id) async {
    final items = await _list(
      'residents/$id/observations',
      Observation.fromJson,
    );
    items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return items;
  }

  Future<DashboardData> dashboard() async {
    // Start both independent requests, but retain per-section failures.
    List<CareRequest>? pending;
    String? pendingError;
    final pendingTask = requests().then<void>(
      (value) {
        pending = value;
      },
      onError: (Object e) {
        pendingError = errorMessage(e);
      },
    );
    final people = await residents();
    final result = List<ResidentSummary?>.filled(people.length, null);
    var index = 0;
    Future<void> worker() async {
      while (index < people.length) {
        final current = index++;
        final person = people[current];
        try {
          result[current] = ResidentSummary(
            resident: person,
            sessions: await sessions(person.id),
          );
        } catch (e) {
          result[current] = ResidentSummary(
            resident: person,
            sessions: null,
            error: errorMessage(e),
          );
        }
      }
    }

    // At most four requests at once even when many residents are assigned.
    await Future.wait(
      List.generate(people.length < 4 ? people.length : 4, (_) => worker()),
    );
    await pendingTask;
    return DashboardData(
      residents: result.cast<ResidentSummary>(),
      requests: pending,
      requestsError: pendingError,
      loadedAt: DateTime.now(),
    );
  }
}

String errorMessage(Object error) =>
    error is ApiException ? error.message : '정보를 불러오지 못했습니다. 다시 시도해 주세요.';
