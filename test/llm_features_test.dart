import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:temi_care/app.dart';

import 'support/care_fixture.dart';

/// Guardian fixture whose server returns a stored chat conversation.
class HistoryFixture extends CareFixture {
  HistoryFixture() : super(role: 'guardian', people: [person(1, 'Alpha')]);
  @override
  Future<http.Response> respond(http.Request request) async {
    if (request.url.path == '/api/residents/1/chat') {
      return jsonResponse([
        {
          'id': 1,
          'role': 'user',
          'text': '어제 길을 헤매셨어요',
          'mock': false,
          'created_at': '2026-11-06T01:00:00Z',
        },
        {
          'id': 2,
          'role': 'assistant',
          'text': '[저장된 답변] 언제부터 그러셨나요?',
          'mock': false,
          'created_at': '2026-11-06T01:00:05Z',
        },
      ]);
    }
    return super.respond(request);
  }
}

Future<void> tapKey(WidgetTester tester, String key) async {
  final target = find.byKey(Key(key));
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('guardian question shows the AI explanation, labelled', (
    tester,
  ) async {
    final fixture =
        CareFixture(role: 'guardian', people: [person(1, 'Alpha')])
          ..pending.add({
            ...careRequest(3, 1, 'normal', role: 'guardian'),
            'kind': 'question',
            'explanation': '두 과제 모두 개인 기준보다 높았습니다.',
          });
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('request-explanation-3')), findsOneWidget);
    expect(find.text('왜 이 질문을 드리나요?'), findsOneWidget);
    expect(find.text('두 과제 모두 개인 기준보다 높았습니다.'), findsOneWidget);
    expect(find.textContaining('진단이 아닙니다'), findsOneWidget);
  });

  testWidgets('requests without explanation show no explanation box', (
    tester,
  ) async {
    final fixture =
        CareFixture(role: 'guardian', people: [person(1, 'Alpha')])
          ..pending.add(careRequest(4, 1, 'normal', role: 'guardian'));
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    expect(find.text('왜 이 질문을 드리나요?'), findsNothing);
  });

  testWidgets('chat screen shows the stored conversation', (tester) async {
    final fixture = HistoryFixture();
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    await tapKey(tester, 'open-chat');
    expect(find.text('어제 길을 헤매셨어요'), findsOneWidget);
    expect(find.text('[저장된 답변] 언제부터 그러셨나요?'), findsOneWidget);
    expect(find.text('AI 답변'), findsOneWidget);
  });
}
