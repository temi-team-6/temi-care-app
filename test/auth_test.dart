import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:temi_care/app.dart';
import 'package:temi_care/core/auth_client.dart';
import 'package:temi_care/core/auth_controller.dart';

class MemoryStore implements SessionStore {
  String? token;
  bool failSave = false;
  @override
  Future<String?> read() async => token;
  @override
  Future<void> save(String value) async {
    if (failSave) throw Exception('Storage unavailable');
    token = value;
  }

  @override
  Future<void> clear() async {
    token = null;
  }
}

http.Response account(String role) => http.Response(
  jsonEncode({
    'id': 1,
    'username': 'test_account',
    'name': 'Test User',
    'role': role,
  }),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

AuthController controller(MockClient client, MemoryStore store) =>
    AuthController(
      client: AuthClient(client: client),
      store: store,
    );

void main() {
  for (final role in ['guardian', 'staff']) {
    testWidgets('$role uses verified server role, then logs out', (
      tester,
    ) async {
      final store = MemoryStore();
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/auth/login')) {
          expect(jsonDecode(request.body), {
            'username': 'someone',
            'password': 'test-password',
          });
          // Deliberately misleading login role: /me must decide the home.
          return http.Response(
            '{"access_token":"test-token","user":{"role":"other"}}',
            200,
          );
        }
        if (request.url.path == '/api/residents' ||
            request.url.path == '/api/requests') {
          return http.Response('[]', 200);
        }
        expect(request.url.path, '/api/me');
        expect(request.headers['Authorization'], 'Bearer test-token');
        return account(role);
      });
      await tester.pumpWidget(TemiApp(controller: controller(client, store)));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('username')), ' someone ');
      await tester.enterText(
        find.byKey(const Key('password')),
        'test-password',
      );
      await tester.ensureVisible(find.byKey(const Key('login')));
      await tester.tap(find.byKey(const Key('login')));
      await tester.pumpAndSettle();
      expect(find.text(role == 'guardian' ? '보호자 홈' : '요양사 홈'), findsOneWidget);
      expect(store.token, 'test-token');
      await tester.tap(find.byKey(const Key('logout')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('username')), findsOneWidget);
      expect(store.token, isNull);
    });
  }

  testWidgets('wrong password shows Korean error without leaving login', (
    tester,
  ) async {
    final store = MemoryStore();
    await tester.pumpWidget(
      TemiApp(
        controller: controller(
          MockClient(
            (_) async =>
                http.Response('{"detail":"wrong username or password"}', 401),
          ),
          store,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('username')), 'someone');
    await tester.enterText(find.byKey(const Key('password')), 'wrong');
    await tester.ensureVisible(find.byKey(const Key('login')));
    await tester.tap(find.byKey(const Key('login')));
    await tester.pumpAndSettle();
    expect(find.text('아이디 또는 비밀번호를 확인해 주세요.'), findsOneWidget);
    expect(store.token, isNull);
  });

  test('expired stored session is removed', () async {
    final store = MemoryStore()..token = 'expired';
    final auth = controller(
      MockClient((_) async => http.Response('{}', 401)),
      store,
    );
    addTearDown(auth.dispose);
    await auth.restore();
    expect(store.token, isNull);
    expect(auth.user, isNull);
    expect(auth.initializing, isFalse);
  });

  test('network failure preserves stored token but denies home', () async {
    final store = MemoryStore()..token = 'existing';
    final auth = controller(
      MockClient((_) async => throw http.ClientException('offline')),
      store,
    );
    addTearDown(auth.dispose);
    await auth.restore();
    expect(store.token, 'existing');
    expect(auth.user, isNull);
    expect(auth.error, contains('인터넷'));
  });

  test('stored session is verified again before restoring home', () async {
    final store = MemoryStore()..token = 'existing';
    final auth = controller(
      MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer existing');
        return account('staff');
      }),
      store,
    );
    addTearDown(auth.dispose);
    await auth.restore();
    expect(auth.user?.role, UserRole.staff);
  });

  test('unknown role never grants access', () async {
    final store = MemoryStore()..token = 'existing';
    final auth = controller(MockClient((_) async => account('admin')), store);
    addTearDown(auth.dispose);
    await auth.restore();
    expect(auth.user, isNull);
    expect(auth.error, contains('지원하지'));
  });

  test('duplicate login is ignored while pending', () async {
    var count = 0;
    final pending = Completer<http.Response>();
    final auth = controller(
      MockClient((request) async {
        if (request.method == 'POST') {
          count++;
          return pending.future;
        }
        return account('guardian');
      }),
      MemoryStore(),
    );
    addTearDown(auth.dispose);
    await auth.restore();
    final first = auth.login('a', 'b');
    await auth.login('a', 'b');
    pending.complete(http.Response('{"access_token":"new"}', 200));
    await first;
    expect(count, 1);
  });

  test('secure storage failure prevents entering home', () async {
    final store = MemoryStore()..failSave = true;
    final auth = controller(
      MockClient(
        (request) async => request.method == 'POST'
            ? http.Response('{"access_token":"new"}', 200)
            : account('staff'),
      ),
      store,
    );
    addTearDown(auth.dispose);
    await auth.restore();
    await auth.login('a', 'b');
    expect(auth.user, isNull);
    expect(auth.error, contains('저장'));
  });
}
