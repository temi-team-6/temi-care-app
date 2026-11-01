import 'package:flutter/material.dart';

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:temi_care/app.dart';

import 'support/write_fixture.dart';

Future<void> tapVisible(WidgetTester tester, Key key) async {
  final finder = find.byKey(key);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> staffDetail(WidgetTester tester, WriteFixture fixture) async {
  await tester.pumpWidget(TemiApp(controller: fixture.auth()));
  await tester.pumpAndSettle();
  await tapVisible(tester, const ValueKey('resident-1'));
}

Future<void> typeNote(WidgetTester tester, String text) async {
  await tapVisible(tester, const ValueKey('note-open-1'));
  await tester.enterText(find.byKey(const ValueKey('note-input-1')), text);
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('saving locks navigation and a second save', (tester) async {
    final fixture = WriteFixture()..gate = Completer<void>();
    await staffDetail(tester, fixture);
    await typeNote(tester, '중복 저장 방지 테스트');
    final save = find.byKey(const ValueKey('note-save-1'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(fixture.notePosts, 1);
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    expect(
      tester.widget<TextButton>(find.byKey(const Key('logout'))).onPressed,
      isNull,
    );
    expect(
      tester
          .widget<IconButton>(find.byKey(const Key('back-to-list')))
          .onPressed,
      isNull,
    );
    expect(
      tester.widget<IconButton>(find.byKey(const Key('refresh'))).onPressed,
      isNull,
    );
    fixture.gate!.complete();
    await tester.pumpAndSettle();
    expect(fixture.notePosts, 1);
    expect(find.text('현장 메모를 저장했습니다.'), findsOneWidget);
  });
  testWidgets(
    'another staff response cannot be overwritten and is shown on refresh',
    (tester) async {
      final fixture = WriteFixture()..addRequest();
      await staffDetail(tester, fixture);
      await tester.enterText(
        find.byKey(const ValueKey('answer-input-501')),
        '나의 결과',
      );
      fixture.pending.single['status'] = 'answered';
      fixture.pending.single['answer'] = '다른 요양사의 처리 결과';
      fixture.pending.single['answered_at'] = DateTime.now()
          .toUtc()
          .toIso8601String();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tapVisible(tester, const ValueKey('submit-answer-501'));
      expect(find.byKey(const ValueKey('submit-answer-501')), findsNothing);
      await tapVisible(tester, const ValueKey('check-answer-501'));
      await tapVisible(tester, const ValueKey('history-1-false'));
      expect(find.text('저장된 답변 · 다른 요양사의 처리 결과'), findsOneWidget);
      expect(fixture.answerPosts, 1);
    },
  );
  testWidgets('guardian selects an answer and sees it in server history', (
    tester,
  ) async {
    final fixture = WriteFixture(role: 'guardian')
      ..addRequest(options: ['예', '아니요']);
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    await tapVisible(tester, const ValueKey('submit-answer-501'));
    expect(fixture.answerPosts, 0);
    expect(find.text('답변을 하나 선택해 주세요.'), findsOneWidget);
    await tapVisible(tester, const ValueKey('answer-option-501-0'));
    await tapVisible(tester, const ValueKey('submit-answer-501'));
    expect(fixture.answerPosts, 1);
    await tapVisible(tester, const ValueKey('history-1-false'));
    expect(find.text('저장된 답변 · 예'), findsOneWidget);
    expect(find.byKey(const ValueKey('note-open-1')), findsNothing);
  });
  testWidgets('staff submits a free-text check result', (tester) async {
    final fixture = WriteFixture()..addRequest();
    await staffDetail(tester, fixture);
    await tapVisible(tester, const ValueKey('submit-answer-501'));
    expect(fixture.answerPosts, 0);
    await tester.enterText(
      find.byKey(const ValueKey('answer-input-501')),
      '[테스트] 현장 확인 결과',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tapVisible(tester, const ValueKey('submit-answer-501'));
    expect(fixture.pending.single['answer'], '[테스트] 현장 확인 결과');
    expect(fixture.pending.single['status'], 'answered');
  });
  testWidgets('staff memo saves and is still visible after app recreation', (
    tester,
  ) async {
    final fixture = WriteFixture();
    await staffDetail(tester, fixture);
    await typeNote(tester, '[테스트 메모] 다시 조회 확인');
    await tapVisible(tester, const ValueKey('note-save-1'));
    expect(find.text('[테스트 메모] 다시 조회 확인'), findsOneWidget);
    expect(fixture.notePosts, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    await staffDetail(tester, fixture);
    expect(find.text('[테스트 메모] 다시 조회 확인'), findsOneWidget);
  });
  testWidgets('memo permission error preserves entered text and login', (
    tester,
  ) async {
    final fixture = WriteFixture()..noteStatus = 403;
    await staffDetail(tester, fixture);
    await typeNote(tester, '보존할 작성 내용');
    await tapVisible(tester, const ValueKey('note-save-1'));
    expect(find.text('보존할 작성 내용'), findsOneWidget);
    expect(find.text('이 정보에 접근할 권한이 없습니다.'), findsOneWidget);
    expect(find.byKey(const Key('logout')), findsOneWidget);
  });
  testWidgets('uncertain memo cannot be resubmitted and can be checked', (
    tester,
  ) async {
    final fixture = WriteFixture()..loseNoteReply = true;
    await staffDetail(tester, fixture);
    await typeNote(tester, '응답 손실 테스트');
    await tapVisible(tester, const ValueKey('note-save-1'));
    expect(find.byKey(const ValueKey('note-save-1')), findsNothing);
    await tapVisible(tester, const ValueKey('note-check-1'));
    expect(fixture.notePosts, 1);
    expect(find.text('응답 손실 테스트'), findsNWidgets(2));
  });
  testWidgets('uncertain answer reconciles with server without a new POST', (
    tester,
  ) async {
    final fixture = WriteFixture(role: 'guardian')
      ..addRequest(options: ['예'])
      ..loseAnswerReply = true;
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    await tapVisible(tester, const ValueKey('answer-option-501-0'));
    await tapVisible(tester, const ValueKey('submit-answer-501'));
    await tapVisible(tester, const ValueKey('check-answer-501'));
    expect(fixture.answerPosts, 1);
    expect(find.byKey(const ValueKey('submit-answer-501')), findsNothing);
  });
  testWidgets('confirmed save stays confirmed even if history reload fails', (
    tester,
  ) async {
    final fixture = WriteFixture()..failNotesAfterSave = true;
    await staffDetail(tester, fixture);
    await typeNote(tester, '저장은 성공');
    await tapVisible(tester, const ValueKey('note-save-1'));
    expect(find.text('현장 메모를 저장했습니다.'), findsOneWidget);
    expect(find.byKey(const ValueKey('note-save-1')), findsNothing);
    expect(find.text('관찰 기록 다시 불러오기'), findsOneWidget);
    expect(fixture.notePosts, 1);
  });
}
