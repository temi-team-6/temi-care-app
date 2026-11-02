import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:temi_care/app.dart';

import 'support/care_fixture.dart';

Future<void> tapSignup(WidgetTester tester, String key) async {
  final target = find.byKey(Key(key));
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> fillDetails(WidgetTester tester) async {
  for (final entry in {
    'signup-name': '화면 테스트',
    'signup-username': 'preview_user',
    'signup-password': 'preview-pass-123',
    'signup-confirmation': 'preview-pass-123',
  }.entries) {
    final input = find.byKey(Key(entry.key));
    await tester.ensureVisible(input);
    await tester.pumpAndSettle();
    await tester.enterText(input, entry.value);
  }
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'guardian preview makes no API/store writes and clears passwords',
    (tester) async {
      final fixture = CareFixture();
      final store = MemorySession()..token = null;
      await tester.pumpWidget(TemiApp(controller: fixture.auth(store: store)));
      await tester.pumpAndSettle();
      await tapSignup(tester, 'open-signup');
      await tapSignup(tester, 'signup-role-guardian');
      expect(find.byKey(const Key('signup-invitation')), findsNothing);
      await fillDetails(tester);
      await tapSignup(tester, 'signup-review');
      expect(find.text('실제 가입되지 않았습니다.'), findsOneWidget);
      expect(find.text('아이디: preview_user'), findsOneWidget);
      expect(find.textContaining('preview-pass-123'), findsNothing);
      expect(fixture.calls, isEmpty);
      expect(store.token, isNull);
      await tapSignup(tester, 'signup-edit');
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('signup-password')))
            .controller!
            .text,
        isEmpty,
      );
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('signup-confirmation')))
            .controller!
            .text,
        isEmpty,
      );
      await tapSignup(tester, 'signup-back');
      await tapSignup(tester, 'signup-back');
      expect(find.byKey(const Key('login')), findsOneWidget);
      await tapSignup(tester, 'open-signup');
      await tapSignup(tester, 'signup-role-guardian');
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('signup-name')))
            .controller!
            .text,
        isEmpty,
      );
    },
  );

  testWidgets(
    'staff needs a code but does not claim code verification or approval',
    (tester) async {
      final fixture = CareFixture();
      final store = MemorySession()..token = null;
      await tester.pumpWidget(TemiApp(controller: fixture.auth(store: store)));
      await tester.pumpAndSettle();
      await tapSignup(tester, 'open-signup');
      await tapSignup(tester, 'signup-role-staff');
      await tapSignup(tester, 'signup-code-next');
      expect(find.text('기관 초대코드를 입력해 주세요.'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('signup-invitation')),
        'PREVIEW-CODE',
      );
      await tapSignup(tester, 'signup-code-next');
      expect(find.text('초대코드 입력됨 · 기관 확인 전'), findsOneWidget);
      await fillDetails(tester);
      await tapSignup(tester, 'signup-review');
      expect(find.text('기관 초대코드: PREVIEW-CODE (확인 전)'), findsOneWidget);
      expect(find.text('실제 가입되지 않았습니다.'), findsOneWidget);
      expect(fixture.calls, isEmpty);
      expect(store.token, isNull);
      await tapSignup(tester, 'signup-return-login');
      expect(find.byKey(const Key('login')), findsOneWidget);
    },
  );

  testWidgets(
    'invalid details cannot reach review; changing roles resets data',
    (tester) async {
      await tester.pumpWidget(
        TemiApp(
          controller: CareFixture().auth(store: MemorySession()..token = null),
        ),
      );
      await tester.pumpAndSettle();
      await tapSignup(tester, 'open-signup');
      await tapSignup(tester, 'signup-role-guardian');
      await fillDetails(tester);
      await tester.enterText(find.byKey(const Key('signup-username')), '가');
      await tester.enterText(
        find.byKey(const Key('signup-confirmation')),
        'mismatch',
      );
      await tapSignup(tester, 'signup-review');
      expect(find.text('비밀번호가 일치하지 않습니다.'), findsOneWidget);
      expect(find.text('실제 가입되지 않았습니다.'), findsNothing);
      await tapSignup(tester, 'signup-back');
      await tapSignup(tester, 'signup-role-staff');
      await tester.enterText(
        find.byKey(const Key('signup-invitation')),
        'SAMPLE',
      );
      await tapSignup(tester, 'signup-code-next');
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('signup-name')))
            .controller!
            .text,
        isEmpty,
      );
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('signup-password')))
            .controller!
            .text,
        isEmpty,
      );
    },
  );

  testWidgets(
    'small screen remains scrollable through preview',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        TemiApp(
          controller: CareFixture().auth(store: MemorySession()..token = null),
        ),
      );
      await tester.pumpAndSettle();
      await tapSignup(tester, 'open-signup');
      await tapSignup(tester, 'signup-role-staff');
      await tester.enterText(
        find.byKey(const Key('signup-invitation')),
        'SAMPLE',
      );
      await tapSignup(tester, 'signup-code-next');
      await fillDetails(tester);
      await tapSignup(tester, 'signup-review');
      expect(find.text('실제 가입되지 않았습니다.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
