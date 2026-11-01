import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:temi_care/app.dart';

import 'support/care_fixture.dart';

Future<void> tapKey(WidgetTester tester, String key) async {
  final target = find.byKey(Key(key));
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('staff can preview without guardian; nothing is registered', (
    tester,
  ) async {
    final fixture = CareFixture(people: []);
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    await tapKey(tester, 'add-resident');
    expect(find.textContaining('서버에 저장되거나'), findsOneWidget);
    await tapKey(tester, 'resident-review');
    expect(find.text('어르신 이름을 입력해 주세요.'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('resident-name-input')),
      '테스트 어르신',
    );
    await tapKey(tester, 'resident-review');
    expect(find.text('보호자: 연결 안 함'), findsOneWidget);
    expect(find.text('입력 내용 · 저장되지 않음'), findsOneWidget);
    expect(fixture.people, isEmpty);
    expect(fixture.calls.any((u) => u.path.contains('register')), isFalse);
    await tapKey(tester, 'back-to-list');
    expect(find.text('담당 어르신이 없습니다'), findsOneWidget);
    await tapKey(tester, 'add-resident');
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('resident-name-input')))
          .controller!
          .text,
      isEmpty,
    );
  });

  testWidgets('invalid year blocks preview and edits invalidate confirmation', (
    tester,
  ) async {
    final fixture = CareFixture();
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    await tapKey(tester, 'add-resident');
    await tester.enterText(find.byKey(const Key('resident-name-input')), '테스트');
    await tester.enterText(
      find.byKey(const Key('resident-year-input')),
      '1899',
    );
    await tapKey(tester, 'resident-review');
    expect(
      find.byKey(const Key('resident-registration-preview')),
      findsNothing,
    );
    expect(find.text('1900년부터 올해까지 네 자리로 입력해 주세요.'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('resident-year-input')),
      '1948',
    );
    await tester.enterText(
      find.byKey(const Key('resident-guardian-input')),
      'guardian_test',
    );
    await tapKey(tester, 'resident-review');
    expect(find.text('보호자: guardian_test (확인 전)'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('resident-name-input')), '수정');
    await tester.pump();
    expect(
      find.byKey(const Key('resident-registration-preview')),
      findsNothing,
    );
  });

  testWidgets('guardian has no registration entry', (tester) async {
    await tester.pumpWidget(
      TemiApp(controller: CareFixture(role: 'guardian').auth()),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('add-resident')), findsNothing);
  });
}
