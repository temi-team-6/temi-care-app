import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:temi_care/app.dart';
import 'package:temi_care/core/auth_client.dart';
import 'package:temi_care/core/care_models.dart';
import 'package:temi_care/core/care_repository.dart';
import 'package:temi_care/core/weekly_report.dart';
import 'package:temi_care/screens/weekly_report_screen.dart';

import 'support/care_fixture.dart';
import 'support/write_fixture.dart';

class ChatFixture extends WriteFixture {
  ChatFixture({super.role});
  int posts = 0;
  Map<String, dynamic>? body;
  bool lost = false;
  bool malformed = false;
  Completer<void>? chatGate;
  @override
  Future<http.Response> respond(http.Request request) async {
    if (request.url.path == '/api/chat') {
      posts++;
      body = jsonDecode(request.body) as Map<String, dynamic>;
      if (chatGate != null) await chatGate!.future;
      if (lost) throw http.ClientException('simulated response loss');
      return jsonResponse(
        malformed
            ? {'reply': 'missing metadata'}
            : {
                'reply': '[테스트] 관찰 내용을 알려 주세요.',
                'mock': true,
                'generated_at': '2026-11-01T03:00:00Z',
              },
      );
    }
    return super.respond(request);
  }
}

Future<void> tap(WidgetTester tester, String key) async {
  final target = find.byKey(Key(key));
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

SessionRecord session(
  String time, {
  bool synthetic = false,
  String status = 'completed',
  double? speed = 1,
}) => SessionRecord(
  id: 1,
  startedAt: DateTime.parse(time),
  status: status,
  synthetic: synthetic,
  speed: speed,
  animalsCost: null,
  countdownCost: null,
  invalidTrials: 0,
);

void main() {
  test(
    'Seoul week boundary, synthetic separation and missing/zero measurements',
    () {
      final rows = [
        session('2026-11-01T14:59:59Z', speed: 0),
        session('2026-11-01T15:00:00Z', speed: 2),
        session('2026-10-31T00:00:00Z', synthetic: true, speed: 9),
        session('2026-10-30T00:00:00Z', status: 'aborted', speed: 9),
        session('2026-10-29T00:00:00Z', speed: null),
      ];
      final report = WeeklyReport(
        rows,
        DateTime.utc(2026, 10, 26),
        synthetic: false,
      );
      expect(report.records.length, 3);
      expect(report.completed.length, 2);
      expect(report.values((r) => r.speed), [0]);
      expect(WeeklyReport.average(report.values((r) => r.speed)), 0);
      expect(WeeklyReport.average(report.values((r) => r.animalsCost)), isNull);
      expect(
        weekStart(seoulDate(DateTime.parse('2026-11-01T15:00:00Z'))),
        DateTime.utc(2026, 11, 2),
      );
    },
  );

  testWidgets('report navigates weeks and separates error from no records', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime.now().toUtc();
    final summary = ResidentSummary(
      resident: const Resident(id: 1, name: '테스트'),
      sessions: [session(now.toIso8601String(), synthetic: true)],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: WeeklyReportScreen(summary: summary, onRefresh: () async {}),
          ),
        ),
      ),
    );
    expect(find.textContaining('시연용 가상 데이터입니다'), findsOneWidget);
    expect(find.textContaining('검사 완료 1회'), findsOneWidget);
    await tap(tester, 'report-previous');
    expect(find.text('이 주의 검사 기록이 없습니다'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WeeklyReportScreen(
            key: const Key('error'),
            summary: const ResidentSummary(
              resident: Resident(id: 1, name: '테스트'),
              sessions: null,
              error: '연결 실패',
            ),
            onRefresh: () async {},
          ),
        ),
      ),
    );
    expect(find.text('연결 실패'), findsOneWidget);
    expect(find.text('이 주의 검사 기록이 없습니다'), findsNothing);
  });

  testWidgets(
    'guardian report/chat target selected resident and mock reply is labelled',
    (tester) async {
      final fixture = ChatFixture(role: 'guardian');
      await tester.pumpWidget(TemiApp(controller: fixture.auth()));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Beta님').last);
      await tester.pumpAndSettle();
      await tap(tester, 'open-weekly-report');
      expect(find.text('Beta님의 주간 리포트'), findsOneWidget);
      await tap(tester, 'back-to-list');
      await tap(tester, 'open-chat');
      await tester.enterText(
        find.byKey(const Key('chat-input')),
        '  [화면 테스트] 질문  ',
      );
      await tap(tester, 'chat-send');
      expect(fixture.body, {'resident_id': 2, 'message': '[화면 테스트] 질문'});
      expect(find.text('시연용 고정 응답'), findsOneWidget);
      expect(find.text('[테스트] 관찰 내용을 알려 주세요.'), findsOneWidget);
      await tap(tester, 'back-to-list');
      await tap(tester, 'open-chat');
      expect(find.text('[테스트] 관찰 내용을 알려 주세요.'), findsNothing);
    },
  );

  testWidgets('chat pending submission prevents duplicates and navigation', (
    tester,
  ) async {
    final fixture = ChatFixture(role: 'guardian')..chatGate = Completer<void>();
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    await tap(tester, 'open-chat');
    await tester.enterText(find.byKey(const Key('chat-input')), '테스트 질문');
    await tap(tester, 'chat-send');
    expect(fixture.posts, 1);
    expect(
      tester.widget<FilledButton>(find.byKey(const Key('chat-send'))).onPressed,
      isNull,
    );
    expect(
      tester
          .widget<IconButton>(find.byKey(const Key('back-to-list')))
          .onPressed,
      isNull,
    );
    fixture.chatGate!.complete();
    await tester.pumpAndSettle();
    expect(fixture.posts, 1);
  });

  testWidgets('lost chat reply preserves question and does not resend', (
    tester,
  ) async {
    final fixture = ChatFixture(role: 'guardian')..lost = true;
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    await tap(tester, 'open-chat');
    await tester.enterText(find.byKey(const Key('chat-input')), '보존할 질문');
    await tap(tester, 'chat-send');
    expect(find.text('보존할 질문'), findsOneWidget);
    expect(find.byKey(const Key('chat-send')), findsNothing);
    expect(find.text('관찰 기록으로 돌아가기'), findsOneWidget);
    expect(fixture.posts, 1);
  });

  test('malformed committed reply is uncertain; staff cannot submit', () async {
    final guardian = ChatFixture(role: 'guardian')..malformed = true;
    final auth = guardian.auth();
    await auth.restore();
    addTearDown(auth.dispose);
    await expectLater(
      CareRepository(auth).chat(1, '질문'),
      throwsA(
        isA<ApiException>().having((e) => e.uncertain, 'uncertain', true),
      ),
    );
    final staff = ChatFixture();
    final staffAuth = staff.auth();
    await staffAuth.restore();
    addTearDown(staffAuth.dispose);
    await expectLater(
      CareRepository(staffAuth).chat(1, '질문'),
      throwsA(isA<ApiException>()),
    );
    expect(staff.posts, 0);
  });
}
