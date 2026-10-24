import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../services/api_service.dart';
import '../services/socket_service.dart';

/// Session state: login, signup, guest entry, persisted token.
class AuthProvider extends ChangeNotifier {
  final ApiService _api = ApiService.instance;
  final SocketService _socket = SocketService.instance;

  AppUser _user = AppUser.empty;
  bool _ready = false;
  bool _busy = false;
  String? _error;

  AppUser get user => _user;
  bool get ready => _ready;
  bool get busy => _busy;
  String? get error => _error;
  bool get isLoggedIn => _api.isAuthenticated && _user.id.isNotEmpty;

  Future<void> init() async {
    await _api.init();
    if (_api.isAuthenticated) {
      try {
        final res = await _api.me();
        _user = AppUser.fromJson(res['user'] as Map<String, dynamic>);
      } catch (_) {
        await _api.setToken(null);
        _user = AppUser.empty;
      }
    }
    _ready = true;
    notifyListeners();
    _connectSocket();
  }

  void _connectSocket() {
    if (!isLoggedIn) return;
    _socket.connect(token: _api.token!);
    _socket.on('wallet:updated', (data) {
      if (data is! Map) return;
      _user = _user.copyWith(
        coins: (data['coins'] as num?)?.toInt() ?? _user.coins,
        diamonds: (data['diamonds'] as num?)?.toInt() ?? _user.diamonds,
      );
      notifyListeners();
    });
    _socket.on('earnings:updated', (data) {
      if (data is! Map) return;
      _user = _user.copyWith(
        points: (data['points'] as num?)?.toInt() ?? _user.points,
        diamonds: (data['diamonds'] as num?)?.toInt() ?? _user.diamonds,
      );
      notifyListeners();
    });
  }

  Future<bool> _authenticate(Future<Map<String, dynamic>> Function() call) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final res = await call();
      await _api.setToken(res['token'] as String?);
      _user = AppUser.fromJson(res['user'] as Map<String, dynamic>);
      _connectSocket();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> register({required String username, required String displayName, String? password, String? email}) =>
      _authenticate(() => _api.register(username: username, displayName: displayName, password: password, email: email));

  Future<bool> login({required String identifier, required String password}) =>
      _authenticate(() => _api.login(identifier: identifier, password: password));

  Future<bool> continueAsGuest() => _authenticate(() => _api.guestLogin());

  Future<void> refresh() async {
    if (!isLoggedIn) return;
    try {
      final res = await _api.me();
      _user = AppUser.fromJson(res['user'] as Map<String, dynamic>);
      notifyListeners();
    } catch (_) {}
  }

  /// Called by ApiService on HTTP 401.
  void onSessionExpired() {
    _user = AppUser.empty;
    _socket.disconnect();
    notifyListeners();
  }

  Future<void> logout() async {
    await _api.setToken(null);
    _socket.disconnect();
    _user = AppUser.empty;
    notifyListeners();
  }

  /// Local-only balance sync (used before the socket round-trip lands).
  void applyBalance({int? coins, int? diamonds, int? points}) {
    _user = _user.copyWith(coins: coins, diamonds: diamonds, points: points);
    notifyListeners();
  }

  /// Optimistic cosmetic update (avatar frame / entry effect).
  void applyCustomization({String? frameId, String? effectId}) {
    _user = _user.copyWith(avatarFrameId: frameId, entryEffectId: effectId);
    notifyListeners();
  }
}
