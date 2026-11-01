import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'auth_client.dart';
import 'live_updates.dart';

abstract interface class SessionStore {
  Future<String?> read();
  Future<void> save(String token);
  Future<void> clear();
}

class SecureSessionStore implements SessionStore {
  static const _storage = FlutterSecureStorage();
  static const _key = 'temi.access_token';
  @override
  Future<String?> read() => _storage.read(key: _key);
  @override
  Future<void> save(String token) => _storage.write(key: _key, value: token);
  @override
  Future<void> clear() => _storage.delete(key: _key);
}

class AuthController extends ChangeNotifier {
  AuthController({required this.client, required this.store});
  final AuthClient client;
  final SessionStore store;
  AppUser? user;
  bool initializing = true;
  bool busy = false;
  bool saving = false;
  String? error;
  bool _disposed = false;
  String? _token;
  int _generation = 0;
  final Set<Object> _editors = {};
  bool get hasPendingInput => _editors.isNotEmpty;
  void holdUpdates(Object owner, bool hold) {
    if (hold) {
      _editors.add(owner);
    } else {
      _editors.remove(owner);
    }
  }

  Future<LiveSocket> openLive() =>
      _authorized((token) => IoLiveSocket.connect(client.liveUri(token)));
  void _update() {
    if (!_disposed) notifyListeners();
  }

  Future<void> restore() async {
    try {
      final token = await store.read();
      if (token != null && token.isNotEmpty) {
        user = await client.me(token);
        _token = token;
        _generation++;
      }
    } on ApiException catch (e) {
      error = e.message;
      if (e.unauthorized) {
        try {
          await store.clear();
        } catch (_) {
          /* A new login can replace it. */
        }
      }
    } catch (_) {
      error = '로그인 정보를 불러오지 못했습니다. 다시 로그인해 주세요.';
    } finally {
      initializing = false;
      _update();
    }
  }

  Future<void> login(String username, String password) async {
    if (busy || initializing) return;
    busy = true;
    error = null;
    _update();
    try {
      final token = await client.login(username.trim(), password);
      // Identity and role come from the protected endpoint, never the input ID.
      final verifiedUser = await client.me(token);
      await store.save(token);
      _token = token;
      _generation++;
      user = verifiedUser;
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = '로그인 정보를 안전하게 저장하지 못했습니다. 다시 시도해 주세요.';
    } finally {
      busy = false;
      _update();
    }
  }

  Future<void> logout() async {
    if (busy || saving) return;
    busy = true;
    error = null;
    _update();
    try {
      await store.clear();
      _token = null;
      _generation++;
      user = null;
    } catch (_) {
      error = '로그인 정보를 지우지 못했습니다. 로그아웃을 다시 시도해 주세요.';
    } finally {
      busy = false;
      _update();
    }
  }

  Future<T> _authorized<T>(Future<T> Function(String token) request) async {
    final token = _token;
    final generation = _generation;
    if (token == null) {
      throw const ApiException('다시 로그인해 주세요.', unauthorized: true);
    }
    try {
      return await request(token);
    } on ApiException catch (e) {
      if (e.unauthorized && generation == _generation && !_disposed) {
        _token = null;
        _generation++;
        user = null;
        error = e.message;
        busy = true;
        _update();
        try {
          await store.clear();
        } catch (_) {
          /* A new login can replace it. */
        } finally {
          busy = false;
          _update();
        }
      }
      rethrow;
    }
  }

  Future<List<dynamic>> getList(String path) =>
      _authorized((token) => client.getList(path, token));
  Future<Map<String, dynamic>> getObject(String path) =>
      _authorized((token) => client.getObject(path, token));

  Future<Map<String, dynamic>> postObject(
    String path,
    Map<String, dynamic> body,
  ) async {
    if (saving) throw const ApiException('다른 내용을 저장 중입니다. 잠시 기다려 주세요.');
    saving = true;
    _update();
    try {
      return await _authorized((token) => client.postObject(path, token, body));
    } finally {
      saving = false;
      _update();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    client.close();
    super.dispose();
  }
}
