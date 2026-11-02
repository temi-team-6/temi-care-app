import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:temi_care/core/auth_client.dart';
import 'package:temi_care/core/auth_controller.dart';
import 'package:temi_care/core/care_repository.dart';
import 'package:temi_care/core/dashboard_controller.dart';
import 'package:temi_care/core/live_updates.dart';

class ProbeStore implements SessionStore {
  String? token;
  @override
  Future<String?> read() async => token;
  @override
  Future<void> save(String value) async {
    token = value;
  }

  @override
  Future<void> clear() async {
    token = null;
  }
}

Future<void> until(bool Function() condition) async {
  final end = DateTime.now().add(const Duration(seconds: 15));
  while (!condition()) {
    if (DateTime.now().isAfter(end)) {
      fail('Timed out waiting for local integration update');
    }
    await Future<void>.delayed(const Duration(milliseconds: 30));
  }
}

void main() {
  const configPath = String.fromEnvironment('LOCAL_PROBE_CONFIG');
  const password = String.fromEnvironment('TEST_PASSWORD');
  test(
    'real team server: create -> sockets -> REST -> answer -> other client history',
    () async {
      final config = jsonDecode(
        File(configPath).readAsStringSync(),
      ) as Map<String, dynamic>;
      final base = Uri.parse(config['base_url'] as String);
      // This test writes records; explicitly forbid every non-loopback address.
      expect(base.scheme, 'http');
      expect(base.host, '127.0.0.1');
      expect(password, isNotEmpty);
      final auths = <AuthController>[];
      final dashboards = <DashboardController>[];
      final updates = <LiveUpdates>[];
      final control = http.Client();
      try {
        for (final username in [
          'guardian_a',
          'guardian_a',
          'guardian_b',
          'staff1',
          'staff2',
        ]) {
          final auth = AuthController(
            client: AuthClient(baseUrl: base.toString()),
            store: ProbeStore(),
          );
          auths.add(auth);
          await auth.restore();
          await auth.login(username, password);
          expect(auth.user, isNotNull);
          final dashboard = DashboardController(CareRepository(auth));
          dashboards.add(dashboard);
          final live = LiveUpdates(
            connect: auth.openLive,
            refresh: dashboard.load,
            canRefresh: () => !dashboard.loading && !auth.saving,
            pollInterval: const Duration(minutes: 5),
          );
          updates.add(live);
          live.start();
        }
        await until(
          () =>
              updates.every((u) => u.online) &&
              dashboards.every((d) => d.data != null && !d.loading),
        );
        expect(dashboards[0].data!.residents.single.resident.id, 1);
        expect(dashboards[2].data!.residents.single.resident.id, 2);
        Future<int> create(String role) async {
          final response = await control.post(
            base.replace(path: '/__probe/create'),
            headers: {
              'Content-Type': 'application/json',
              'X-Probe-Key': config['key'] as String,
            },
            body: jsonEncode({'resident_id': 1, 'role': role}),
          );
          expect(response.statusCode, 200);
          return (jsonDecode(response.body) as Map<String, dynamic>)['id']
              as int;
        }

        bool pending(int client, int id) =>
            dashboards[client].data!.requests!.any((r) => r.id == id);
        final guardianId = await create('guardian');
        await until(() => pending(0, guardianId) && pending(1, guardianId));
        expect(pending(2, guardianId), isFalse);
        expect(pending(3, guardianId), isFalse);
        final item = dashboards[0].data!.requests!.firstWhere(
          (r) => r.id == guardianId,
        );
        await CareRepository(auths[0]).answerRequest(item, '예');
        await until(() => !pending(0, guardianId) && !pending(1, guardianId));
        final history = await CareRepository(auths[1])
            .requests(status: 'answered');
        expect(history.singleWhere((r) => r.id == guardianId).answer, '예');
        expect(
          (await CareRepository(auths[2]).requests(status: 'answered'))
              .any((r) => r.id == guardianId),
          isFalse,
        );
        await expectLater(
          CareRepository(auths[0]).answerRequest(item, '아니요'),
          throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'status', 409),
          ),
        );

        final staffId = await create('staff');
        await until(() => pending(3, staffId) && pending(4, staffId));
        final staffItem = dashboards[3].data!.requests!.firstWhere(
          (r) => r.id == staffId,
        );
        await CareRepository(auths[3])
            .answerRequest(staffItem, '[isolated test] checked');
        await until(() => !pending(3, staffId) && !pending(4, staffId));
        expect(
          (await CareRepository(auths[4]).requests(status: 'answered'))
              .singleWhere((r) => r.id == staffId)
              .answer,
          '[isolated test] checked',
        );
        final noteId = await CareRepository(auths[3])
            .saveObservation(1, '[isolated test] memo visibility');
        expect(
          (await CareRepository(auths[0]).observations(1))
              .any((n) => n.id == noteId),
          isTrue,
        );
        updates[1].pause();
        final missedId = await create('guardian');
        await until(() => pending(0, missedId));
        updates[1].start();
        await until(() => updates[1].online && pending(1, missedId));
      } finally {
        for (final live in updates) {
          live.dispose();
        }
        for (final dashboard in dashboards) {
          dashboard.dispose();
        }
        for (final auth in auths) {
          auth.dispose();
        }
        control.close();
      }
    },
    skip: configPath.isEmpty
        ? 'Opt-in: local-only team server runner required'
        : false,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
