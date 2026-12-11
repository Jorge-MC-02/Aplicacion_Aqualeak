import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

class ApiException implements Exception {
  final String message;
  final int? status;
  ApiException(this.message, [this.status]);

  @override
  String toString() => message;
}

/// Cliente de la API del servidor (FastAPI).
/// - Si la web la sirve el mismo backend, usa el mismo origen.
/// - En desarrollo: flutter run -d chrome --dart-define=API_URL=http://localhost:8000
class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  static const String _envUrl = String.fromEnvironment('API_URL');
  static const String _tokenKey = 'aqualeak_web_token';

  String get baseUrl => _envUrl.isNotEmpty ? _envUrl : Uri.base.origin;

  String? _token;

  /// Usuario con sesión activa (null = sin sesión).
  final ValueNotifier<AppUser?> authState = ValueNotifier<AppUser?>(null);

  /// Mensaje para mostrar en el login (ej. "La sesión expiró").
  String? notice;

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString(_tokenKey);
    if (_token == null) return;
    try {
      final j = await _request('GET', '/api/auth/me');
      authState.value = AppUser.fromJson(j as Map<String, dynamic>);
    } catch (_) {
      await _clear();
    }
  }

  Future<void> _clear() async {
    _token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    authState.value = null;
  }

  Future<dynamic> _request(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
  }) async {
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (_token != null) headers['Authorization'] = 'Bearer $_token';

    late http.Response r;
    try {
      final enc = body == null ? null : jsonEncode(body);
      switch (method) {
        case 'GET':
          r = await http.get(uri, headers: headers);
          break;
        case 'POST':
          r = await http.post(uri, headers: headers, body: enc);
          break;
        case 'PATCH':
          r = await http.patch(uri, headers: headers, body: enc);
          break;
        case 'DELETE':
          r = await http.delete(uri, headers: headers);
          break;
        default:
          throw ApiException('Método no soportado: $method');
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('No se pudo conectar con el servidor');
    }

    if (r.statusCode >= 200 && r.statusCode < 300) {
      if (r.body.isEmpty) return null;
      return jsonDecode(utf8.decode(r.bodyBytes));
    }

    final msg = _errorMessage(r);
    if (r.statusCode == 401 && _token != null && path != '/api/auth/login') {
      notice = msg;
      await _clear();
    }
    throw ApiException(msg, r.statusCode);
  }

  String _errorMessage(http.Response r) {
    try {
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      final d = j['detail'];
      if (d is String) return d;
      if (d is List && d.isNotEmpty) {
        return d
            .map((e) => (e['msg'] ?? '').toString().replaceFirst('Value error, ', ''))
            .join('. ');
      }
    } catch (_) {}
    return 'Error del servidor (${r.statusCode})';
  }

  // ---------- sesión ----------
  Future<void> register(String name, String email, String password) async {
    await _request('POST', '/api/auth/register',
        body: {'name': name, 'email': email, 'password': password});
  }

  Future<void> login(String email, String password) async {
    final j = await _request('POST', '/api/auth/login',
        body: {'email': email, 'password': password}) as Map<String, dynamic>;
    _token = j['access_token'] as String;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, _token!);
    notice = null;
    authState.value = AppUser.fromJson(j['user'] as Map<String, dynamic>);
  }

  Future<void> logout() async {
    try {
      await _request('POST', '/api/auth/logout');
    } catch (_) {}
    await _clear();
  }

  // ---------- dispositivos ----------
  Future<List<DeviceItem>> devices() async {
    final j = await _request('GET', '/api/devices') as List;
    return j.map((e) => DeviceItem.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> createDevice(Map<String, dynamic> data) =>
      _request('POST', '/api/devices', body: data);

  Future<void> updateDevice(int id, Map<String, dynamic> data) =>
      _request('PATCH', '/api/devices/$id', body: data);

  Future<void> deleteDevice(int id) => _request('DELETE', '/api/devices/$id');

  Future<Telemetry> telemetry(int id) async {
    final j = await _request('GET', '/api/devices/$id/telemetry');
    return Telemetry.fromJson(j as Map<String, dynamic>);
  }

  Future<void> command(int id, String method, bool value) => _request(
      'POST', '/api/devices/$id/commands',
      body: {'method': method, 'value': value});

  // ---------- bitácora ----------
  Future<List<EventItem>> events({int? deviceId, String? kind}) async {
    final q = <String, String>{'limit': '200'};
    if (deviceId != null) q['device_id'] = '$deviceId';
    if (kind != null) q['kind'] = kind;
    final j = await _request('GET', '/api/events', query: q) as List;
    return j.map((e) => EventItem.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> createEvent(Map<String, dynamic> data) =>
      _request('POST', '/api/events', body: data);

  Future<void> updateEvent(int id, Map<String, dynamic> data) =>
      _request('PATCH', '/api/events/$id', body: data);

  Future<void> deleteEvent(int id) => _request('DELETE', '/api/events/$id');

  // ---------- administración ----------
  Future<List<AppUser>> adminUsers() async {
    final j = await _request('GET', '/api/admin/users') as List;
    return j.map((e) => AppUser.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> adminCreateUser(Map<String, dynamic> data) =>
      _request('POST', '/api/admin/users', body: data);

  Future<void> adminUpdateUser(int id, Map<String, dynamic> data) =>
      _request('PATCH', '/api/admin/users/$id', body: data);

  Future<void> adminDeleteUser(int id) =>
      _request('DELETE', '/api/admin/users/$id');

  Future<Map<String, dynamic>> adminStats() async {
    final j = await _request('GET', '/api/admin/stats');
    return j as Map<String, dynamic>;
  }
}
