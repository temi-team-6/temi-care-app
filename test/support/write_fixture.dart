import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'care_fixture.dart';

class WriteFixture extends CareFixture {
  WriteFixture({super.role, super.people});
  int notePosts = 0;
  int answerPosts = 0;
  int noteStatus = 201;
  int answerStatus = 200;
  bool loseNoteReply = false;
  bool loseAnswerReply = false;
  bool failNotesAfterSave = false;
  Completer<void>? gate;
  final started = Completer<void>();
  final Map<int, List<Map<String, dynamic>>> notes = {};
  final List<Map<String, dynamic>> sentBodies = [];

  void addRequest({
    int id = 501,
    int residentId = 1,
    List<String> options = const [],
    String? targetRole,
  }) {
    pending.add({
      ...careRequest(id, residentId, 'normal', role: targetRole ?? role),
      'text': '[테스트 요청] 확인한 내용을 알려 주세요.',
      'options': options,
      'status': 'pending',
      'answer': null,
      'answered_at': null,
    });
  }

  @override
  Future<http.Response> respond(http.Request request) async {
    if (request.headers['Authorization'] != 'Bearer fixture-token') {
      return jsonResponse({}, 401);
    }
    final path = request.url.path;
    if (path == '/api/requests') {
      calls.add(request.url);
      final status = request.url.queryParameters['status'];
      return jsonResponse(
        pending.where((r) => status == null || r['status'] == status).toList(),
      );
    }
    final answerMatch = RegExp(r'^/api/requests/(\d+)/answer$')
        .firstMatch(path);
    if (request.method == 'POST' && answerMatch != null) {
      calls.add(request.url);
      answerPosts++;
      if (!started.isCompleted) started.complete();
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      sentBodies.add(body);
      if (gate != null) await gate!.future;
      final item = pending
          .where((r) => r['id'] == int.parse(answerMatch[1]!))
          .firstOrNull;
      if (item == null || item['target_role'] != role) {
        return jsonResponse({}, 404);
      }
      if (item['status'] != 'pending') return jsonResponse({}, 409);
      if (answerStatus != 200) return jsonResponse({}, answerStatus);
      item['status'] = 'answered';
      item['answer'] = body['answer'];
      item['answered_at'] = DateTime.now().toUtc().toIso8601String();
      if (loseAnswerReply) {
        throw http.ClientException('simulated lost reply after commit');
      }
      return jsonResponse(item);
    }
    final noteMatch = RegExp(r'^/api/residents/(\d+)/observations$')
        .firstMatch(path);
    if (noteMatch != null) {
      final id = int.parse(noteMatch[1]!);
      if (!people.any((p) => p['id'] == id)) return jsonResponse({}, 404);
      calls.add(request.url);
      if (request.method == 'POST') {
        notePosts++;
        if (!started.isCompleted) started.complete();
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        sentBodies.add(body);
        if (gate != null) await gate!.future;
        if (noteStatus != 201) return jsonResponse({}, noteStatus);
        final noteId = 1000 + notePosts;
        notes.putIfAbsent(id, () => []).add({
          'id': noteId,
          'text': body['text'],
          'source': role,
          'data': {},
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
        if (loseNoteReply) {
          throw http.ClientException('simulated lost reply after commit');
        }
        return jsonResponse({'id': noteId}, 201);
      }
      if (failNotesAfterSave && notePosts > 0) return jsonResponse({}, 503);
      return jsonResponse(notes[id] ?? []);
    }
    return super.respond(request);
  }
}
