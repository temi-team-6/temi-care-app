import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:temi_care/core/auth_client.dart';
import 'package:temi_care/core/care_repository.dart';

import 'support/write_fixture.dart';

void main() {
  for (final role in ['guardian', 'staff']) {
    test(
      '$role sends the exact selected option and can read saved history',
      () async {
        final fixture = WriteFixture(role: role)
          ..addRequest(options: ['예', '아니요']);
        final auth = fixture.auth();
        addTearDown(auth.dispose);
        await auth.restore();
        final repository = CareRepository(auth);
        final request = (await repository.requests()).single;
        final saved = await repository.answerRequest(request, '예');
        expect(saved.status, 'answered');
        expect(fixture.sentBodies.single, {'answer': '예'});
        expect(await repository.requests(), isEmpty);
        expect(
          (await repository.requests(status: 'answered')).single.answer,
          '예',
        );
      },
    );
  }
  test('blank and unsupported option answers never reach the server', () async {
    final fixture = WriteFixture(role: 'guardian')
      ..addRequest(options: ['예', '아니요']);
    final auth = fixture.auth();
    addTearDown(auth.dispose);
    await auth.restore();
    final repository = CareRepository(auth);
    final item = (await repository.requests()).single;
    for (final value in ['  ', '기타']) {
      await expectLater(
        repository.answerRequest(item, value),
        throwsA(isA<ApiException>()),
      );
    }
    expect(fixture.answerPosts, 0);
  });
  test('guardian cannot write staff observations', () async {
    final fixture = WriteFixture(role: 'guardian');
    final auth = fixture.auth();
    addTearDown(auth.dispose);
    await auth.restore();
    await expectLater(
      CareRepository(auth).saveObservation(1, '내용'),
      throwsA(isA<ApiException>()),
    );
    expect(fixture.notePosts, 0);
  });
  test('staff memo uses exact resident and trimmed JSON, persisted through a new session', () async {
    final fixture = WriteFixture();
    final auth = fixture.auth();
    await auth.restore();
    final id = await CareRepository(auth).saveObservation(2, '  [테스트 메모] 기록  ');
    expect(fixture.sentBodies.single, {'text': '[테스트 메모] 기록'});
    expect(fixture.notes[1], isNull);
    auth.dispose();
    final next = fixture.auth();
    addTearDown(next.dispose);
    await next.restore();
    final note = (await CareRepository(next).observations(2)).single;
    expect(note.id, id);
    expect(note.source, 'staff');
  });
  test('concurrent writes are rejected without a second POST', () async {
    final fixture = WriteFixture()..gate = Completer<void>();
    final auth = fixture.auth();
    addTearDown(auth.dispose);
    await auth.restore();
    final repository = CareRepository(auth);
    final first = repository.saveObservation(1, '첫 메모');
    await fixture.started.future;
    await expectLater(
      repository.saveObservation(1, '두 번째 메모'),
      throwsA(isA<ApiException>()),
    );
    expect(fixture.notePosts, 1);
    await auth.logout();
    expect(auth.user, isNotNull);
    fixture.gate!.complete();
    await first;
    expect(auth.saving, isFalse);
  });
  test(
    'lost memo reply is uncertain and never automatically retried',
    () async {
      final fixture = WriteFixture()..loseNoteReply = true;
      final auth = fixture.auth();
      addTearDown(auth.dispose);
      await auth.restore();
      final repository = CareRepository(auth);
      await expectLater(
        repository.saveObservation(1, '테스트'),
        throwsA(
          isA<ApiException>().having((e) => e.uncertain, 'uncertain', true),
        ),
      );
      expect(fixture.notePosts, 1);
      expect((await repository.observations(1)).single.text, '테스트');
    },
  );
  test(
    'already handled answer reports conflict without overwriting it',
    () async {
      final fixture = WriteFixture()..addRequest();
      final auth = fixture.auth();
      addTearDown(auth.dispose);
      await auth.restore();
      final repository = CareRepository(auth);
      final old = (await repository.requests()).single;
      await repository.answerRequest(old, '첫 결과');
      await expectLater(
        repository.answerRequest(old, '덮어쓰기'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 409)),
      );
      expect((await repository.request(old.id))?.answer, '첫 결과');
    },
  );
  test('write authentication failure expires session', () async {
    final fixture = WriteFixture()..noteStatus = 401;
    final auth = fixture.auth();
    addTearDown(auth.dispose);
    await auth.restore();
    await expectLater(
      CareRepository(auth).saveObservation(1, '테스트'),
      throwsA(isA<ApiException>()),
    );
    expect(auth.user, isNull);
    expect(auth.saving, isFalse);
  });
}
