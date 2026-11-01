import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:temi_care/core/live_updates.dart';
import 'package:temi_care/screens/home_screen.dart';

import 'support/write_fixture.dart';

class FakeSocket implements LiveSocket {
  final incoming = StreamController<dynamic>();
  final sent = <String>[];
  bool closed = false;
  void event(String type) => incoming.add(jsonEncode({'type': type}));
  @override
  Stream<dynamic> get messages => incoming.stream;
  @override
  void send(String message) => sent.add(message);
  @override
  Future<void> close() async {
    closed = true;
    if (!incoming.isClosed) await incoming.close();
  }
}

class DelayedFixture extends WriteFixture {
  bool delay = false;
  final trendGate = Completer<void>();
  @override
  Future<http.Response> respond(http.Request request) async {
    if (delay && request.url.path.endsWith('/trend')) await trendGate.future;
    return super.respond(request);
  }
}

void main() {
  testWidgets('input started during an automatic fetch is not replaced', (
    tester,
  ) async {
    final fixture = DelayedFixture();
    final auth = fixture.auth();
    await auth.restore();
    final socket = FakeSocket();
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          auth: auth,
          enableLiveUpdates: true,
          liveConnector: () async => socket,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final resident = find.byKey(const ValueKey('resident-1'));
    await tester.ensureVisible(resident);
    await tester.tap(resident);
    await tester.pumpAndSettle();
    fixture.delay = true;
    socket.event('request.updated');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final open = find.byKey(const ValueKey('note-open-1'));
    await tester.ensureVisible(open);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.ensureVisible(open);
    await tester.pump();
    await tester.tap(open);
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('note-input-1')),
      '조회 도중 작성',
    );
    fixture.trendGate.complete();
    await tester.pumpAndSettle();
    expect(find.text('조회 도중 작성'), findsOneWidget);
    expect(auth.hasPendingInput, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    auth.dispose();
    await tester.pump();
  });
  testWidgets('coalesces events; draft lock defers; periodic catch-up works', (
    tester,
  ) async {
    final socket = FakeSocket();
    var loads = 0;
    var blocked = true;
    final live = LiveUpdates(
      connect: () async => socket,
      refresh: () async {
        loads++;
      },
      canRefresh: () => !blocked,
    );
    live.start();
    await tester.pump();
    socket.event('hello');
    socket.event('request.created');
    socket.event('request.updated');
    await tester.pump(const Duration(milliseconds: 500));
    expect(live.online, isTrue);
    expect(loads, 0);
    blocked = false;
    await tester.pump(const Duration(seconds: 1));
    expect(loads, 1);
    socket.incoming.add('{broken');
    socket.event('unknown');
    await tester.pump(const Duration(seconds: 1));
    expect(loads, 1);
    await tester.pump(const Duration(seconds: 30));
    await tester.pump(const Duration(milliseconds: 500));
    expect(loads, greaterThan(1));
    live.dispose();
    await tester.pump();
    expect(socket.closed, isTrue);
  });

  testWidgets('ping receives pong; disconnect retries; pause stops all work', (
    tester,
  ) async {
    final sockets = <FakeSocket>[];
    final live = LiveUpdates(
      connect: () async {
        final socket = FakeSocket();
        sockets.add(socket);
        return socket;
      },
      refresh: () async {},
      canRefresh: () => true,
    );
    live.start();
    await tester.pump();
    sockets.last.event('hello');
    await tester.pump();
    await tester.pump(const Duration(seconds: 25));
    expect(jsonDecode(sockets.last.sent.single)['type'], 'ping');
    sockets.last.event('pong');
    await tester.pump();
    await tester.pump(const Duration(seconds: 25));
    expect(sockets.length, 1);
    await sockets.last.incoming.close();
    await tester.pump();
    expect(live.online, isFalse);
    await tester.pump(const Duration(seconds: 2));
    expect(sockets.length, 2);
    live.pause();
    await tester.pump(const Duration(seconds: 60));
    expect(sockets.length, 2);
    expect(sockets.last.closed, isTrue);
    live.start();
    await tester.pump();
    expect(sockets.length, 3);
    live.dispose();
    await tester.pump();
  });

  testWidgets('missed pong reconnects and late connect is closed after pause', (
    tester,
  ) async {
    final socket = FakeSocket();
    final late = Completer<LiveSocket>();
    var connections = 0;
    final live = LiveUpdates(
      connect: () {
        connections++;
        return connections == 1 ? Future.value(socket) : late.future;
      },
      refresh: () async {},
      canRefresh: () => true,
    );
    live.start();
    await tester.pump();
    socket.event('hello');
    await tester.pump();
    await tester.pump(const Duration(seconds: 25));
    await tester.pump(const Duration(seconds: 25));
    expect(live.online, isFalse);
    await tester.pump(const Duration(seconds: 2));
    expect(connections, 2);
    live.pause();
    final lateSocket = FakeSocket();
    late.complete(lateSocket);
    await tester.pump();
    expect(lateSocket.closed, isTrue);
    live.dispose();
    await tester.pump();
  });

  testWidgets(
    'automatic update preserves staff draft and reloads after closing',
    (tester) async {
      final fixture = WriteFixture();
      final auth = fixture.auth();
      await auth.restore();
      final socket = FakeSocket();
      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            auth: auth,
            enableLiveUpdates: true,
            liveConnector: () async => socket,
          ),
        ),
      );
      await tester.pumpAndSettle();
      socket.event('hello');
      await tester.pumpAndSettle();
      Future<void> tap(String key) async {
        final finder = find.byKey(ValueKey(key));
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap('resident-1');
      await tap('note-open-1');
      await tester.enterText(
        find.byKey(const ValueKey('note-input-1')),
        '유지할 메모',
      );
      final calls = fixture.calls.length;
      socket.event('request.created');
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(auth.hasPendingInput, isTrue);
      expect(find.text('유지할 메모'), findsOneWidget);
      expect(fixture.calls.length, calls);
      await tap('back-to-list');
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(auth.hasPendingInput, isFalse);
      expect(fixture.calls.length, greaterThan(calls));
      await tester.pumpWidget(const SizedBox.shrink());
      auth.dispose();
      await tester.pump();
      expect(socket.closed, isTrue);
    },
  );
}
