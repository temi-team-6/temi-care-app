import 'dart:io';

import 'live_socket.dart';

Future<LiveSocket> connectLiveSocket(Uri uri) => IoLiveSocket.connect(uri);

class IoLiveSocket implements LiveSocket {
  IoLiveSocket(this.socket);
  final WebSocket socket;
  static Future<LiveSocket> connect(Uri uri) async =>
      IoLiveSocket(await WebSocket.connect(uri.toString()));
  @override
  Stream<dynamic> get messages => socket;
  @override
  void send(String message) => socket.add(message);
  @override
  Future<void> close() async {
    try {
      await socket.close();
    } catch (_) {
      /* Already disconnected. */
    }
  }
}
