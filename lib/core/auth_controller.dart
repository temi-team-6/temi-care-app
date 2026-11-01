import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'auth_client.dart';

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
  String? error;
  bool _disposed = false;
  void _update() {
    if (!_disposed) notifyListeners();
  }

  Future<void> restore() async {
    try {
      final token = await store.read();
      if (token != null && token.isNotEmpty) user = await client.me(token);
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
    if (busy) return;
    busy = true;
    error = null;
    _update();
    try {
      await store.clear();
      user = null;
    } catch (_) {
      error = '로그인 정보를 지우지 못했습니다. 로그아웃을 다시 시도해 주세요.';
    } finally {
      busy = false;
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
