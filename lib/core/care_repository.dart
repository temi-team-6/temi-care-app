import 'auth_client.dart';
import 'auth_controller.dart';
import 'care_models.dart';

class CareRepository {
  const CareRepository(this.auth);
  final AuthController auth;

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

  Future<List<Resident>> residents() => _list('residents', Resident.fromJson);
  Future<List<SessionRecord>> sessions(int id) async {
    final items = await _list('residents/$id/trend', SessionRecord.fromJson);
    items.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return items;
  }

  Future<List<CareRequest>> requests() async {
    final items = await _list('requests?status=pending', CareRequest.fromJson);
    final role = auth.user?.role == UserRole.guardian ? 'guardian' : 'staff';
    final scoped = items.where((r) => r.role == role).toList();
    scoped.sort((a, b) {
      final priority = a.rank.compareTo(b.rank);
      return priority != 0 ? priority : b.createdAt.compareTo(a.createdAt);
    });
    return scoped;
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
