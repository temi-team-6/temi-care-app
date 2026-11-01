import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:temi_care/core/auth_client.dart';
import 'package:temi_care/core/live_updates.dart';

void main() {
  const password = String.fromEnvironment('TEST_PASSWORD');
  test(
    'live server accepts both roles and answers protocol heartbeat',
    () async {
      for (final account in {
        'guardian_a': 'guardian',
        'staff1': 'staff',
      }.entries) {
        final client = AuthClient();
        try {
          final token = await client.login(account.key, password);
          final socket = await IoLiveSocket.connect(client.liveUri(token))
              .timeout(const Duration(seconds: 15));
          final messages = StreamIterator(socket.messages);
          try {
            expect(
              await messages.moveNext().timeout(const Duration(seconds: 10)),
              isTrue,
            );
            final hello = jsonDecode(messages.current as String);
            expect(hello['type'], 'hello');
            expect(hello['payload']['role'], account.value);
            socket.send(jsonEncode({'type': 'ping', 'payload': {}}));
            var pong = false;
            for (var i = 0; i < 10 && !pong; i++) {
              expect(
                await messages.moveNext().timeout(const Duration(seconds: 10)),
                isTrue,
              );
              pong = jsonDecode(messages.current as String)['type'] == 'pong';
            }
            expect(pong, isTrue);
          } finally {
            await messages.cancel();
            await socket.close();
          }
        } finally {
          client.close();
        }
      }
    },
    skip: password.isEmpty
        ? 'Opt-in: provide TEST_PASSWORD for read-only live handshake'
        : false,
  );
}
