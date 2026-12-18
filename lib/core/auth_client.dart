import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

enum UserRole { guardian, staff }

class AppUser {
  const AppUser({
    required this.id,
    required this.username,
    required this.name,
    required this.role,
  });
  factory AppUser.fromJson(Map<String, dynamic> json) {
    final role = switch (json['role']) {
      'guardian' => UserRole.guardian,
      'staff' => UserRole.staff,
      _ => throw const ApiException('이 계정의 역할은 지원하지 않습니다.'),
    };
    return AppUser(
      id: json['id'] as int,
      username: json['username'] as String,
      name: json['name'] as String,
      role: role,
    );
  }
  final int id;
  final String username;
  final String name;
  final UserRole role;
  String get roleLabel => role == UserRole.guardian ? '보호자' : '요양사';
}

class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.unauthorized = false,
    this.statusCode,
    this.uncertain = false,
  });
  final String message;
  final bool unauthorized;
  final int? statusCode;
  final bool uncertain;
}

/// API_BASE_URL wins. Otherwise phones use the public server, and the web
/// build talks to the server it was opened from (same origin as /app/).
String defaultBaseUrl() {
  const fromBuild = String.fromEnvironment('API_BASE_URL');
  if (fromBuild.isNotEmpty) return fromBuild;
  if (kIsWeb) return '${Uri.base.origin}/api';
  return 'https://temi.hylink.kr/api';
}

class AuthClient {
  AuthClient({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = (baseUrl ?? defaultBaseUrl()).replaceAll(RegExp(r'/+$'), '');
  final http.Client _client;
  final String _baseUrl;
  static const _timeout = Duration(seconds: 15);

  Uri liveUri(String token) {
    final base = Uri.parse(_baseUrl);
    return base.replace(
      scheme: base.scheme == 'https' ? 'wss' : 'ws',
      path: '/ws/app',
      queryParameters: {'token': token},
    );
  }

  Future<String> login(String username, String password) async {
    final data = await _request(
      () => _client.post(
        Uri.parse('$_baseUrl/auth/login'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({'username': username, 'password': password}),
      ),
      login: true,
    );
    if (data is! Map<String, dynamic>) {
      throw const ApiException('로그인 응답을 확인하지 못했습니다. 다시 시도해 주세요.');
    }
    final token = data['access_token'];
    if (token is! String || token.isEmpty) {
      throw const ApiException('로그인 응답을 확인하지 못했습니다. 다시 시도해 주세요.');
    }
    return token;
  }

  Future<AppUser> me(String token) async {
    final data = await _request(
      () => _client.get(
        Uri.parse('$_baseUrl/me'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      ),
    );
    if (data is! Map<String, dynamic>) {
      throw const ApiException('계정 정보를 확인하지 못했습니다. 다시 시도해 주세요.');
    }
    try {
      return AppUser.fromJson(data);
    } on TypeError {
      throw const ApiException('계정 정보를 확인하지 못했습니다. 다시 시도해 주세요.');
    }
  }

  Future<List<dynamic>> getList(String path, String token) async {
    final data = await _get(path, token);
    if (data is! List<dynamic>) {
      throw const ApiException('목록 정보를 읽지 못했습니다. 다시 시도해 주세요.');
    }
    return data;
  }

  Future<Map<String, dynamic>> getObject(String path, String token) async {
    final data = await _get(path, token);
    if (data is! Map<String, dynamic>) {
      throw const ApiException('상세 정보를 읽지 못했습니다. 다시 시도해 주세요.');
    }
    return data;
  }

  Future<Object?> _get(String path, String token) => _request(
    () => _client.get(
      Uri.parse('$_baseUrl/$path'),
      headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'},
    ),
  );

  Future<Map<String, dynamic>> postObject(
    String path,
    String token,
    Map<String, dynamic> body,
  ) async {
    final result = await _request(
      () => _client.post(
        Uri.parse('$_baseUrl/$path'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode(body),
      ),
      writing: true,
    );
    if (result is! Map<String, dynamic>) {
      throw const ApiException(
        '저장 응답을 확인하지 못했습니다. 기록을 조회해 저장 여부를 확인해 주세요.',
        uncertain: true,
      );
    }
    return result;
  }

  Future<Object?> _request(
    Future<http.Response> Function() send, {
    bool login = false,
    bool writing = false,
  }) async {
    try {
      final response = await send().timeout(_timeout);
      if (response.statusCode == 401 || (login && response.statusCode == 403)) {
        throw ApiException(
          login ? '아이디 또는 비밀번호를 확인해 주세요.' : '로그인이 만료되었습니다. 다시 로그인해 주세요.',
          unauthorized: true,
          statusCode: response.statusCode,
        );
      }
      if (response.statusCode == 403) {
        throw const ApiException('이 정보에 접근할 권한이 없습니다.', statusCode: 403);
      }
      if (response.statusCode == 404) {
        throw const ApiException(
          '요청한 정보를 찾을 수 없습니다. 새로고침해 주세요.',
          statusCode: 404,
        );
      }
      if (response.statusCode == 409) {
        throw const ApiException(
          '이미 처리되었거나 종료된 요청입니다. 상태를 다시 확인해 주세요.',
          statusCode: 409,
        );
      }
      if (response.statusCode == 422) {
        throw const ApiException('입력 내용을 확인해 주세요.', statusCode: 422);
      }
      if (response.statusCode == 429) {
        throw const ApiException('요청이 많습니다. 잠시 후 다시 시도해 주세요.');
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          writing && response.statusCode >= 500
              ? '저장 결과를 확인하지 못했습니다. 기록을 조회해 저장 여부를 확인해 주세요.'
              : '서버 요청을 처리하지 못했습니다. 잠시 후 다시 시도해 주세요.',
          statusCode: response.statusCode,
          uncertain: writing && response.statusCode >= 500,
        );
      }
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on TimeoutException {
      throw ApiException(
        writing
            ? '응답이 늦어 저장 여부를 확인하지 못했습니다. 기록을 먼저 확인해 주세요.'
            : '서버 응답이 늦어지고 있습니다. 다시 시도해 주세요.',
        uncertain: writing,
      );
    } on http.ClientException {
      throw ApiException(
        writing
            ? '연결이 끊겨 저장 여부를 확인하지 못했습니다. 기록을 먼저 확인해 주세요.'
            : '서버에 연결할 수 없습니다. 인터넷 연결을 확인해 주세요.',
        uncertain: writing,
      );
    } on FormatException {
      throw ApiException(
        writing
            ? '저장 응답을 읽지 못했습니다. 기록을 먼저 확인해 주세요.'
            : '서버 응답을 읽지 못했습니다. 잠시 후 다시 시도해 주세요.',
        uncertain: writing,
      );
    }
  }

  void close() => _client.close();
}
