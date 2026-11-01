import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:temi_care/app.dart';
import 'package:temi_care/core/auth_controller.dart';
import 'package:temi_care/core/care_repository.dart';
import 'package:temi_care/screens/home_screen.dart';

import '../test/support/write_fixture.dart';

Future<void> waitFor(WidgetTester tester, Finder finder) async {
  final deadline = DateTime.now().add(const Duration(seconds: 45));
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(deadline)) fail('Timed out waiting for $finder');
    await tester.pump(const Duration(milliseconds: 250));
  }
  await tester.pumpAndSettle();
}

Future<void> tapKey(WidgetTester tester, Key key) async {
  final target = find.byKey(key);
  await waitFor(tester, target);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> preview(String name) async {
  if (const bool.fromEnvironment('CAPTURE_PREVIEWS')) {
    debugPrint('PREVIEW_READY:$name');
    await Future<void>.delayed(const Duration(seconds: 25));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'device forms: guardian answer, staff check and memo persistence',
    (tester) async {
      final guardian = WriteFixture(role: 'guardian')
        ..addRequest(options: ['예', '아니요', '모르겠어요']);
      await tester.pumpWidget(TemiApp(controller: guardian.auth()));
      await waitFor(tester, find.text('최근 검사 기록'));
      await tapKey(tester, const ValueKey('answer-option-501-0'));
      await preview('guardian-answer');
      await tapKey(tester, const ValueKey('submit-answer-501'));
      await tapKey(tester, const ValueKey('history-1-false'));
      expect(find.text('저장된 답변 · 예'), findsOneWidget);
      expect(guardian.answerPosts, 1);

      await tester.pumpWidget(const SizedBox.shrink());
      final staff = WriteFixture()..addRequest();
      await tester.pumpWidget(TemiApp(controller: staff.auth()));
      await tapKey(tester, const ValueKey('resident-1'));
      final answerField = find.byKey(const ValueKey('answer-input-501'));
      await waitFor(tester, answerField);
      await tester.ensureVisible(answerField);
      await tester.pumpAndSettle();
      await tester.enterText(answerField, '[테스트 결과] 실제 관찰이 아닌 화면 검사');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('submit-answer-501'));
      expect(staff.answerPosts, 1);
      expect(staff.pending.single['status'], 'answered');
      await tapKey(tester, const ValueKey('note-open-1'));
      final memoField = find.byKey(const ValueKey('note-input-1'));
      await tester.ensureVisible(memoField);
      await tester.pumpAndSettle();
      await tester.enterText(memoField, '[테스트 메모] 실제 관찰이 아닌 화면 검사');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('note-save-1')));
      await tester.pumpAndSettle();
      await preview('staff-note');
      await tapKey(tester, const ValueKey('note-save-1'));
      await waitFor(tester, find.text('[테스트 메모] 실제 관찰이 아닌 화면 검사'));
      expect(staff.notePosts, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(TemiApp(controller: staff.auth()));
      await tapKey(tester, const ValueKey('resident-1'));
      await waitFor(tester, find.text('[테스트 메모] 실제 관찰이 아닌 화면 검사'));
    },
  );

  testWidgets('live server memo is saved once and survives app recreation', (
    tester,
  ) async {
    const allowed = bool.fromEnvironment('ALLOW_LIVE_WRITES');
    if (!allowed) return;
    const password = String.fromEnvironment('TEST_PASSWORD');
    expect(password, isNotEmpty);
    await SecureSessionStore().clear();
    await tester.pumpWidget(const TemiApp());
    await waitFor(tester, find.byKey(const Key('username')));
    await tester.enterText(find.byKey(const Key('username')), 'staff1');
    await tester.enterText(find.byKey(const Key('password')), password);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tapKey(tester, const Key('login'));
    await waitFor(tester, find.byKey(const Key('resident-search')));
    final auth = tester.widget<HomeScreen>(find.byType(HomeScreen)).auth;
    final people = await CareRepository(auth).residents();
    expect(people, isNotEmpty);
    final id = people.first.id;
    await tapKey(tester, ValueKey('resident-$id'));
    await tapKey(tester, ValueKey('note-open-$id'));
    final marker =
        '[앱 연동 테스트] 실제 관찰이 아닌 저장·재조회 확인용 메모 ${DateTime.now().toUtc().toIso8601String()}';
    final field = find.byKey(ValueKey('note-input-$id'));
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    await tester.enterText(field, marker);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tapKey(tester, ValueKey('note-save-$id'));
    await waitFor(tester, find.text(marker));
    final saved = (await CareRepository(auth).observations(id))
        .where((note) => note.text == marker)
        .toList();
    expect(saved.length, 1);
    expect(saved.single.source, 'staff');
    debugPrint('LIVE_MEMO_VERIFIED:resident=$id,id=${saved.single.id}');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const TemiApp());
    await waitFor(tester, find.byKey(const Key('resident-search')));
    await tapKey(tester, ValueKey('resident-$id'));
    await waitFor(tester, find.text(marker));
    await tapKey(tester, const Key('logout'));
    await waitFor(tester, find.byKey(const Key('username')));
    expect(await SecureSessionStore().read(), isNull);
  });
}
