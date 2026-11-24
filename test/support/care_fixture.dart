import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:temi_care/core/auth_client.dart';
import 'package:temi_care/core/auth_controller.dart';

class MemorySession implements SessionStore {
  String? token = 'fixture-token';
  @override
  Future<String?> read() async => token;
  @override
  Future<void> save(String value) async {
    token = value;
  }

  @override
  Future<void> clear() async {
    token = null;
  }
}

Map<String, dynamic> person(int id, String name) => {
  'id': id,
  'name': name,
  'birth_year': 1948,
};
Map<String, dynamic> record(
  int id,
  String date, {
  double? speed = 1.2,
  String status = 'completed',
}) => {
  'session_id': id,
  'started_at': date,
  'status': status,
  'synthetic': true,
  'single_speed_mps': speed,
  'dual_task_cost': {'animals': 12.5, 'countdown': null},
  'invalid_trials': 0,
};
Map<String, dynamic> careRequest(
  int id,
  int? resident,
  String priority, {
  String role = 'staff',
}) => {
  'id': id,
  'resident_id': resident,
  'target_role': role,
  'priority': priority,
  'text': '상태를 확인해 주세요.',
  'kind': 'check',
  'created_at': '2026-11-01T00:00:00Z',
};
http.Response jsonResponse(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

class CareFixture {
  CareFixture({this.role = 'staff', List<Map<String, dynamic>>? people})
    : people = people ?? [person(1, 'Alpha'), person(2, 'Beta')];
  final String role;
  final List<Map<String, dynamic>> people;
  final List<Map<String, dynamic>> pending = [];
  int requestsStatus = 200;
  int residentsStatus = 200;
  int? brokenTrend;
  bool noSessions = false;
  final Map<int, List<Map<String, dynamic>>> extraSessions = {};
  final Map<int, List<Map<String, dynamic>>> dayNotes = {};
  /// session id → GET /api/residents/{id}/sessions/{session id} body.
  final Map<int, Map<String, dynamic>> sessionDetails = {};
  final List<Uri> calls = [];

  Future<http.Response> respond(http.Request request) async {
    calls.add(request.url);
    if (request.headers['Authorization'] != 'Bearer fixture-token') {
      return jsonResponse({}, 401);
    }
    final path = request.url.path;
    if (path == '/api/me') {
      return jsonResponse({
        'id': 10,
        'username': 'fixture',
        'name': 'Tester',
        'role': role,
      });
    }
    if (path == '/api/residents') return jsonResponse(people, residentsStatus);
    if (path == '/api/requests') return jsonResponse(pending, requestsStatus);
    for (final resident in people) {
      final id = resident['id'];
      if (path == '/api/residents/$id') return jsonResponse(resident);
      if (path == '/api/residents/$id/trend') {
        if (brokenTrend == id) return jsonResponse({}, 503);
        return jsonResponse(
          noSessions
              ? []
              : [
                  record(1, '2026-10-01T00:00:00Z'),
                  record(2, '2026-11-01T00:00:00Z', speed: null),
                  ...?extraSessions[id],
                ],
        );
      }
      final detail = RegExp('^/api/residents/$id/sessions/(\\d+)\$').firstMatch(path);
      if (detail != null) {
        final body = sessionDetails[int.parse(detail.group(1)!)];
        return body == null ? jsonResponse({}, 404) : jsonResponse(body);
      }
      if (path == '/api/residents/$id/observations') {
        return jsonResponse(dayNotes[id] ?? []);
      }
    }
    return jsonResponse({}, 404);
  }

  AuthController auth({MemorySession? store}) => AuthController(
    client: AuthClient(client: MockClient(respond)),
    store: store ?? MemorySession(),
  );
}
