import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:temi_care/app.dart';
import 'package:temi_care/core/auth_controller.dart';
import 'package:temi_care/core/care_repository.dart';
import 'package:temi_care/screens/home_screen.dart';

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

  Future<void> preview(String role) async {
    const captureRole = String.fromEnvironment('CAPTURE_ROLE');
    if (const bool.fromEnvironment('CAPTURE_PREVIEWS') &&
        (captureRole.isEmpty || captureRole == role)) {
      debugPrint('PREVIEW_READY:$role');
      await Future<void>.delayed(const Duration(seconds: 30));
    }
  }

  testWidgets(
    'live server: scoped guardian records, staff overview, detail and session lifecycle',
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
      await waitFor(tester, find.text('최근 검사 기록'));
      final guardianAuth = tester
          .widget<HomeScreen>(find.byType(HomeScreen))
          .auth;
      final guardianPeople = await CareRepository(guardianAuth).residents();
      expect(guardianPeople, isNotEmpty);
      expect(
        find.byKey(ValueKey('person-name-${guardianPeople.first.id}')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('resident-search')), findsNothing);
      await preview('guardian');

      // Recreate the app to exercise the actual device secure store and /me.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(const TemiApp());
      await waitFor(tester, find.text('보호자 홈'));
      await waitFor(tester, find.text('최근 검사 기록'));
      await tester.tap(find.byKey(const Key('logout')));
      await waitFor(tester, find.byKey(const Key('username')));

      await signIn('guardian_b', password);
      await waitFor(tester, find.text('최근 검사 기록'));
      final secondAuth = tester
          .widget<HomeScreen>(find.byType(HomeScreen))
          .auth;
      final secondPeople = await CareRepository(secondAuth).residents();
      expect(secondPeople, isNotEmpty);
      expect(
        find.byKey(ValueKey('person-name-${secondPeople.first.id}')),
        findsOneWidget,
      );
      if (guardianPeople.first.id != secondPeople.first.id) {
        expect(
          find.byKey(ValueKey('person-name-${guardianPeople.first.id}')),
          findsNothing,
        );
      }
      await tester.tap(find.byKey(const Key('logout')));
      await waitFor(tester, find.byKey(const Key('username')));

      await signIn('staff1', password);
      await waitFor(tester, find.text('요양사 홈'));
      await waitFor(tester, find.byKey(const Key('resident-search')));
      final staffAuth = tester.widget<HomeScreen>(find.byType(HomeScreen)).auth;
      final staffPeople = await CareRepository(staffAuth).residents();
      expect(staffPeople, isNotEmpty);
      for (final person in staffPeople) {
        expect(find.byKey(ValueKey('resident-${person.id}')), findsOneWidget);
      }
      await preview('staff');
      final firstTile = find.byKey(
        ValueKey('resident-${staffPeople.first.id}'),
      );
      await tester.ensureVisible(firstTile);
      await tester.tap(firstTile);
      await waitFor(tester, find.text('최근 검사 기록'));
      expect(
        find.byKey(ValueKey('person-name-${staffPeople.first.id}')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('back-to-list')));
      await waitFor(tester, find.byKey(const Key('resident-search')));
      await tester.enterText(
        find.byKey(const Key('resident-search')),
        '-no-such-resident-',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(find.text('조건에 맞는 어르신이 없습니다'), findsOneWidget);
      await tester.tap(find.byKey(const Key('logout')));
      await waitFor(tester, find.byKey(const Key('username')));
      expect(await SecureSessionStore().read(), isNull);
    },
  );
}
