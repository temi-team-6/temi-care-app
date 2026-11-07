import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

abstract interface class LiveSocket {
  Stream<dynamic> get messages;
  void send(String message);
  Future<void> close();
}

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

/// Events only invalidate REST data. No event payload is displayed or written.
class LiveUpdates extends ChangeNotifier {
  LiveUpdates({
    required this.connect,
    required this.refresh,
    required this.canRefresh,
    this.pollInterval = const Duration(seconds: 30),
    this.pingInterval = const Duration(seconds: 25),
    this.retryInterval = const Duration(seconds: 2),
    this.coalesceInterval = const Duration(milliseconds: 400),
    this.connectTimeout = const Duration(seconds: 10),
  });
  final Future<LiveSocket> Function() connect;
  final Future<void> Function() refresh;
  final bool Function() canRefresh;
  final Duration pollInterval,
      pingInterval,
      retryInterval,
      coalesceInterval,
      connectTimeout;
  bool online = false;
  bool pending = false;
  bool _active = false;
  bool _disposed = false;
  bool _refreshing = false;
  bool _awaitingPong = false;
  int _epoch = 0;
  LiveSocket? _socket;
  StreamSubscription<dynamic>? _subscription;
  Timer? _poll, _ping, _retry, _debounce, _handshake;

  void start() {
    if (_active || _disposed) return;
    _active = true;
    _poll = Timer.periodic(pollInterval, (_) => invalidate());
    invalidate(); // Catch up after returning from the background.
    unawaited(_open());
  }

  Future<void> _open() async {
    final epoch = ++_epoch;
    try {
      final attempt = connect();
      // A connect that completes after timeout/pause must not leak a socket.
      unawaited(
        attempt.then((socket) {
          if (!_active || epoch != _epoch) unawaited(socket.close());
        }, onError: (Object _) {}),
      );
      final socket = await attempt.timeout(connectTimeout);
      if (!_active || epoch != _epoch) {
        await socket.close();
        return;
      }
      _socket = socket;
      _handshake = Timer(connectTimeout, () => _lost(epoch));
      _subscription = socket.messages.listen(
        (raw) => _message(raw, epoch),
        onError: (Object _) => _lost(epoch),
        onDone: () => _lost(epoch),
      );
    } catch (_) {
      _lost(epoch);
    }
  }

  void _message(dynamic raw, int epoch) {
    if (!_active || epoch != _epoch || raw is! String) return;
    try {
      final message = jsonDecode(raw);
      if (message is! Map<String, dynamic>) return;
      switch (message['type']) {
        case 'hello':
          if (online) return;
          _handshake?.cancel();
          online = true;
          _awaitingPong = false;
          _ping = Timer.periodic(pingInterval, (_) {
            if (_awaitingPong) {
              _lost(epoch);
              return;
            }
            _awaitingPong = true;
            try {
              _socket?.send(jsonEncode({'type': 'ping', 'payload': {}}));
            } catch (_) {
              _lost(epoch);
            }
          });
          notifyListeners();
          invalidate();
        case 'pong':
          _awaitingPong = false;
        case 'request.created':
        case 'request.updated':
        case 'observation.created':
        case 'session.ended':
          invalidate();
      }
    } on FormatException {
      /* Ignore malformed/unknown frames. */
    }
  }

  void _lost(int epoch) {
    if (!_active || epoch != _epoch) return;
    ++_epoch;
    _disconnect();
    online = false;
    notifyListeners();
    invalidate(); // REST also verifies expired credentials after a denial.
    _retry = Timer(retryInterval, () {
      if (_active) unawaited(_open());
    });
  }

  void invalidate() {
    if (!_active || _disposed) return;
    if (!pending) {
      pending = true;
      notifyListeners();
    }
    _debounce ??= Timer(coalesceInterval, () {
      _debounce = null;
      unawaited(_flush());
    });
  }

  Future<void> _flush() async {
    if (!_active || !pending) return;
    if (_refreshing || !canRefresh()) {
      _debounce ??= Timer(const Duration(seconds: 1), () {
        _debounce = null;
        unawaited(_flush());
      });
      return;
    }
    pending = false;
    _refreshing = true;
    notifyListeners();
    try {
      await refresh();
    } catch (_) {
      /* Screen retains its REST error. */
    } finally {
      _refreshing = false;
      if (_active && pending) invalidate();
    }
  }

  void _disconnect() {
    _handshake?.cancel();
    _ping?.cancel();
    final subscription = _subscription;
    final socket = _socket;
    _subscription = null;
    _socket = null;
    if (subscription != null) unawaited(subscription.cancel());
    if (socket != null) unawaited(socket.close());
  }

  void pause() {
    _active = false;
    ++_epoch;
    _poll?.cancel();
    _retry?.cancel();
    _debounce?.cancel();
    _debounce = null;
    _disconnect();
    online = false;
  }

  @override
  void dispose() {
    _disposed = true;
    pause();
    super.dispose();
  }
}
