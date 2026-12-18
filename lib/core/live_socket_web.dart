import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'live_socket.dart';

Future<LiveSocket> connectLiveSocket(Uri uri) => WebLiveSocket.connect(uri);

/// The browser's WebSocket, for the web build (iPad Safari).
class WebLiveSocket implements LiveSocket {
  WebLiveSocket._(this._socket);
  final web.WebSocket _socket;
  final _messages = StreamController<dynamic>.broadcast();

  static Future<LiveSocket> connect(Uri uri) {
    final socket = web.WebSocket(uri.toString());
    final live = WebLiveSocket._(socket);
    final opened = Completer<LiveSocket>();
    socket.onopen = ((web.Event _) {
      if (!opened.isCompleted) opened.complete(live);
    }).toJS;
    socket.onerror = ((web.Event _) {
      if (!opened.isCompleted) {
        opened.completeError(StateError('live socket failed to open'));
      } else {
        live._messages.addError(StateError('live socket error'));
      }
    }).toJS;
    socket.onmessage = ((web.MessageEvent e) {
      final data = e.data;
      live._messages.add(
        data.isA<JSString>() ? (data as JSString).toDart : data,
      );
    }).toJS;
    socket.onclose = ((web.CloseEvent _) {
      if (!opened.isCompleted) {
        opened.completeError(StateError('live socket closed before opening'));
      }
      unawaited(live._messages.close());
    }).toJS;
    return opened.future;
  }

  @override
  Stream<dynamic> get messages => _messages.stream;
  @override
  void send(String message) => _socket.send(message.toJS);
  @override
  Future<void> close() async => _socket.close();
}
