import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:temi_care/app.dart';
import 'package:temi_care/core/auth_controller.dart';

Future<void> waitFor(WidgetTester tester, Finder finder) async {
  final deadline = DateTime.now().add(const Duration(seconds: 40));
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(deadline)) fail('Timed out waiting for $finder');
    await tester.pump(const Duration(milliseconds: 250));
  }
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const password = String.fromEnvironment('TEST_PASSWORD');

  testWidgets(
    'live server: invalid password, both roles, session restore, logout',
    (tester) async {
      expect(
        password,
        isNotEmpty,
        reason: 'Pass TEST_PASSWORD with --dart-define',
      );
      await SecureSessionStore().clear();
      await tester.pumpWidget(const TemiApp());
      await waitFor(tester, find.byKey(const Key('username')));

      Future<void> signIn(String username, String secret) async {
        await tester.enterText(find.byKey(const Key('username')), username);
        await tester.enterText(find.byKey(const Key('password')), secret);
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const Key('login')));
        await tester.tap(find.byKey(const Key('login')));
      }

      await signIn('guardian_a', 'incorrect-for-check');
      await waitFor(tester, find.text('아이디 또는 비밀번호를 확인해 주세요.'));
      await signIn('guardian_a', password);
      await waitFor(tester, find.text('보호자 홈'));

      // Recreate the app to exercise the actual device secure store and /me.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(const TemiApp());
      await waitFor(tester, find.text('보호자 홈'));
      await tester.tap(find.byKey(const Key('logout')));
      await waitFor(tester, find.byKey(const Key('username')));

      await signIn('staff1', password);
      await waitFor(tester, find.text('요양사 홈'));
      await tester.tap(find.byKey(const Key('logout')));
      await waitFor(tester, find.byKey(const Key('username')));
      expect(await SecureSessionStore().read(), isNull);
    },
  );
}
