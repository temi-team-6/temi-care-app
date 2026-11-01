import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:temi_care/core/auth_client.dart';
import 'package:temi_care/core/auth_controller.dart';
import 'package:temi_care/core/care_repository.dart';

import 'support/care_fixture.dart';

void main() {
  test(
    'latest session is date-sorted and missing measurement stays missing',
    () async {
      final fixture = CareFixture();
      final auth = fixture.auth();
      addTearDown(auth.dispose);
      await auth.restore();
      final data = await CareRepository(auth).dashboard();
      expect(data.residents.first.latest?.id, 2);
      expect(data.residents.first.latest?.speedLabel, '측정값 없음');
      expect(
        fixture.calls
            .where((uri) => uri.path == '/api/requests')
            .single
            .queryParameters['status'],
        'pending',
      );
    },
  );
  test(
    'only server-scoped residents are loaded and requests rank urgent first',
    () async {
      final fixture = CareFixture()
        ..pending.addAll([
          careRequest(1, 1, 'normal'),
          careRequest(2, 2, 'urgent'),
          careRequest(3, 1, 'urgent', role: 'guardian'),
        ]);
      final auth = fixture.auth();
      addTearDown(auth.dispose);
      await auth.restore();
      final data = await CareRepository(auth).dashboard();
      expect(data.prioritized.map((s) => s.resident.id), [2, 1]);
      expect(data.requests?.length, 2);
      expect(
        fixture.calls.any((uri) => uri.path.contains('/residents/3')),
        isFalse,
      );
    },
  );
  test('failed request list remains unknown, never zero pending', () async {
    final fixture = CareFixture()..requestsStatus = 503;
    final auth = fixture.auth();
    addTearDown(auth.dispose);
    await auth.restore();
    final data = await CareRepository(auth).dashboard();
    expect(data.requests, isNull);
    expect(data.requestsError, isNotNull);
    expect(data.residents.length, 2);
  });
  test(
    'one failed trend does not hide other residents or become no records',
    () async {
      final fixture = CareFixture()..brokenTrend = 1;
      final auth = fixture.auth();
      addTearDown(auth.dispose);
      await auth.restore();
      final data = await CareRepository(auth).dashboard();
      expect(data.residents[0].sessions, isNull);
      expect(data.residents[0].error, isNotNull);
      expect(data.residents[1].sessions?.length, 2);
    },
  );
  test('many residents use at most four simultaneous trend requests', () async {
    final fixture = CareFixture(
      people: List.generate(10, (i) => person(i + 1, 'P$i')),
    );
    var active = 0;
    var maximum = 0;
    final auth = AuthController(
      store: MemorySession(),
      client: AuthClient(
        client: MockClient((request) async {
          if (request.url.path.endsWith('/trend')) {
            active++;
            if (active > maximum) maximum = active;
            await Future<void>.delayed(const Duration(milliseconds: 5));
            final response = await fixture.respond(request);
            active--;
            return response;
          }
          return fixture.respond(request);
        }),
      ),
    );
    addTearDown(auth.dispose);
    await auth.restore();
    expect((await CareRepository(auth).dashboard()).residents.length, 10);
    expect(maximum, lessThanOrEqualTo(4));
  });
  for (final status in [401, 403]) {
    test(
      'data $status ${status == 401 ? 'expires login' : 'preserves login'}',
      () async {
        final store = MemorySession();
        final fixture = CareFixture()..residentsStatus = status;
        final auth = fixture.auth(store: store);
        addTearDown(auth.dispose);
        await auth.restore();
        await expectLater(
          auth.getList('residents'),
          throwsA(isA<ApiException>()),
        );
        if (status == 401) {
          expect(auth.user, isNull);
          expect(store.token, isNull);
        } else {
          expect(auth.user, isNotNull);
          expect(store.token, 'fixture-token');
        }
      },
    );
  }
  test('malformed list response is reported', () async {
    final fixture = CareFixture();
    final auth = AuthController(
      store: MemorySession(),
      client: AuthClient(
        client: MockClient(
          (request) async => request.url.path == '/api/residents'
              ? jsonResponse({'unexpected': true})
              : fixture.respond(request),
        ),
      ),
    );
    addTearDown(auth.dispose);
    await auth.restore();
    await expectLater(
      CareRepository(auth).residents(),
      throwsA(isA<ApiException>()),
    );
  });
}
