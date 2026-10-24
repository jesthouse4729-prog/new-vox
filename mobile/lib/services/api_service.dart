import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/app_config.dart';

/// Thin HTTP client with bearer auth + JSON helpers.
///
/// The token is persisted so users stay logged in across restarts.
class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  static const _tokenKey = 'vc_token';
  String? _token;
  SharedPreferences? _prefs;

  String? get token => _token;
  bool get isAuthenticated => _token != null && _token!.isNotEmpty;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _token = _prefs?.getString(_tokenKey);
  }

  Future<void> setToken(String? token) async {
    _token = token;
    if (token == null) {
      await _prefs?.remove(_tokenKey);
    } else {
      await _prefs?.setString(_tokenKey, token);
    }
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = Uri.parse(AppConfig.baseUrl);
    final normalized = path.startsWith('/') ? path : '/$path';
    return base.replace(path: '${base.path}$normalized'.replaceFirst('//', '/'), queryParameters: query);
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? query}) async {
    final res = await http.get(_uri(path, query), headers: _headers).timeout(AppConfig.httpTimeout);
    return _handle(res);
  }

  Future<Map<String, dynamic>> post(String path, {Object? body}) async {
    final res = await http
        .post(_uri(path), headers: _headers, body: jsonEncode(body ?? const {}))
        .timeout(AppConfig.httpTimeout);
    return _handle(res);
  }

  Future<Map<String, dynamic>> patch(String path, {Object? body}) async {
    final res = await http
        .patch(_uri(path), headers: _headers, body: jsonEncode(body ?? const {}))
        .timeout(AppConfig.httpTimeout);
    return _handle(res);
  }

  Future<Map<String, dynamic>> delete(String path) async {
    final res = await http.delete(_uri(path), headers: _headers).timeout(AppConfig.httpTimeout);
    return _handle(res);
  }

  Map<String, dynamic> _handle(http.Response res) {
    final raw = res.body.isEmpty ? '{}' : res.body;
    Map<String, dynamic> json;
    try {
      json = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException(res.statusCode, 'Invalid server response');
    }
    if (res.statusCode >= 400) {
      if (res.statusCode == 401) unauthenticated?.call();
      throw ApiException(res.statusCode, (json['message'] as String?) ?? (json['error'] as String?) ?? 'Request failed');
    }
    return json;
  }

  /// Called on 401 so the app can bounce the user to login.
  void Function()? unauthenticated;

  // ---------- Auth ----------
  Future<Map<String, dynamic>> register({
    required String username,
    required String displayName,
    String? password,
    String? email,
    String? phone,
  }) =>
      post('/api/auth/register', body: {
        'username': username,
        'displayName': displayName,
        if (password != null && password.isNotEmpty) 'password': password,
        if (email != null && email.isNotEmpty) 'email': email,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
      });

  Future<Map<String, dynamic>> login({required String identifier, required String password}) =>
      post('/api/auth/login', body: {'identifier': identifier, 'password': password});

  Future<Map<String, dynamic>> guestLogin() => post('/api/auth/guest');

  Future<Map<String, dynamic>> me() => get('/api/auth/me');

  // ---------- Rooms ----------
  Future<Map<String, dynamic>> listRooms({String live = 'true', String? q}) =>
      get('/api/rooms', query: {'live': live, if (q != null && q.isNotEmpty) 'q': q, 'limit': '40'});

  Future<Map<String, dynamic>> createRoom({
    required String title,
    String description = '',
    String topic = 'General',
    int privacy = 1,
    List<String> tags = const [],
    Map<String, dynamic>? theme,
  }) =>
      post('/api/rooms', body: {
        'title': title,
        'description': description,
        'topic': topic,
        'privacy': privacy,
        'tags': tags,
        if (theme != null) 'theme': theme,
      });

  Future<Map<String, dynamic>> getRoom(String roomId) => get('/api/rooms/$roomId');

  Future<Map<String, dynamic>> updateRoom(String roomId, Map<String, dynamic> body) =>
      patch('/api/rooms/$roomId', body: body);

  Future<Map<String, dynamic>> endRoom(String roomId) => post('/api/rooms/$roomId/end');

  Future<Map<String, dynamic>> roomHistory(String roomId, {String? before}) =>
      get('/api/rooms/$roomId/messages', query: {if (before != null) 'before': before, 'limit': '50'});

  // ---------- Gifts ----------
  Future<Map<String, dynamic>> listGifts() => get('/api/gifts');
  Future<Map<String, dynamic>> giftHistory({String? roomId}) =>
      get('/api/gifts/history', query: {if (roomId != null) 'roomId': roomId});

  // ---------- Wallet ----------
  Future<Map<String, dynamic>> wallet() => get('/api/wallet');
  Future<Map<String, dynamic>> walletHistory({String? type}) =>
      get('/api/wallet/history', query: {if (type != null) 'type': type});
  Future<Map<String, dynamic>> packages() => get('/api/wallet/packages');
  Future<Map<String, dynamic>> topUp(String packageId, {String? paymentReference}) =>
      post('/api/wallet/topup', body: {'packageId': packageId, if (paymentReference != null) 'paymentReference': paymentReference});
  Future<Map<String, dynamic>> earnings() => get('/api/wallet/earnings');
  Future<Map<String, dynamic>> withdraw({required int points, required String method, Map<String, dynamic>? accountDetails}) =>
      post('/api/wallet/withdraw', body: {'points': points, 'method': method, 'accountDetails': accountDetails ?? {}});
}

class ApiException implements Exception {
  const ApiException(this.statusCode, this.message);
  final int statusCode;
  final String message;

  @override
  String toString() => message;
}
