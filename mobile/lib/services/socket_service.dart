import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as io;

import '../core/config/app_config.dart';

/// Type-safe wrapper around Socket.io.
///
/// Every event the app listens to is declared here so screens never deal with
/// raw string literals twice.
class SocketService {
  SocketService._();
  static final SocketService instance = SocketService._();

  io.Socket? _socket;
  final Map<String, List<void Function(dynamic)>> _listeners = {};

  bool get isConnected => _socket?.connected ?? false;
  io.Socket? get socket => _socket;

  /// Connect with the JWT from [ApiService] and auto-reconnect.
  void connect({required String token}) {
    if (_socket != null && _socket!.connected) return;

    _socket = io.io(
      AppConfig.socketUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .enableAutoConnect()
          .setAuth({'token': token})
          .setExtraHeaders({'Authorization': 'Bearer $token'})
          .setTimeout(15000)
          .build(),
    );

    _socket!.onConnect((_) => _resubscribeAll());
    _socket!.onDisconnect((_) {});
    _socket!.onConnectError((err) => _emitLocal('connect_error', err));
    _socket!.onError((err) => _emitLocal('error', err));
  }

  void disconnect() {
    _socket?.dispose();
    _socket = null;
    _listeners.clear();
  }

  // ---------- events ----------

  /// Register a handler for a server event (idempotent per call site).
  void on(String event, void Function(dynamic data) handler) {
    _listeners.putIfAbsent(event, () => []).add(handler);
    _socket?.on(event, handler);
  }

  void off(String event) {
    _listeners.remove(event);
    _socket?.off(event);
  }

  void _resubscribeAll() {
    _listeners.forEach((event, handlers) {
      for (final h in handlers) {
        _socket?.on(event, h);
      }
    });
  }

  void _emitLocal(String event, dynamic data) {
    for (final h in _listeners[event] ?? <void Function(dynamic)>[]) {
      h(data);
    }
  }

  /// Send an event and await the server acknowledgement.
  Future<dynamic> emitWithAck(String event, [dynamic payload]) {
    final socket = _socket;
    if (socket == null || !socket.connected) {
      return Future.error(StateError('Socket not connected'));
    }
    final completer = Completer<dynamic>();
    socket.emitWithAck(event, payload ?? const {}, ack: (data) {
      if (!completer.isCompleted) completer.complete(data);
    });
    return completer.future.timeout(const Duration(seconds: 8), onTimeout: () {
      if (!completer.isCompleted) completer.completeError(TimeoutException('No ack for $event'));
      return null;
    });
  }

  void emit(String event, [dynamic payload]) => _socket?.emit(event, payload ?? const {});

  // ---------- named helpers (Step 2-5) ----------

  Future<dynamic> joinRoom(String roomId) => emitWithAck('room:join', {'roomId': roomId});
  void leaveRoom({String reason = 'left'}) => emit('room:leave', {'reason': reason});

  Future<dynamic> raiseHand() => emitWithAck('seat:raise_hand');
  Future<dynamic> lowerHand() => emitWithAck('seat:lower_hand');
  Future<dynamic> approveHand({String? userId}) => emitWithAck('seat:approve', {if (userId != null) 'userId': userId});
  Future<dynamic> declineHand({String? userId}) => emitWithAck('seat:decline', {if (userId != null) 'userId': userId});
  Future<dynamic> inviteSeat({required String userId, int? seatIndex}) =>
      emitWithAck('seat:invite', {'userId': userId, if (seatIndex != null) 'seatIndex': seatIndex});
  Future<dynamic> leaveSeat() => emitWithAck('seat:leave');
  Future<dynamic> moveSeat({required String userId, required int toIndex}) =>
      emitWithAck('seat:move', {'userId': userId, 'toIndex': toIndex});

  Future<dynamic> moderate({required String action, String? userId, String? reason}) =>
      emitWithAck('room:moderate', {'action': action, if (userId != null) 'userId': userId, if (reason != null) 'reason': reason});

  Future<dynamic> sendChat({required String type, required String body, String? assetUrl}) =>
      emitWithAck('chat:send', {'type': type, 'body': body, if (assetUrl != null) 'assetUrl': assetUrl});
  void typing() => emit('chat:typing');

  Future<dynamic> sendGift({required String giftId, required int quantity, String? receiverId}) =>
      emitWithAck('gift:send', {'giftId': giftId, 'quantity': quantity, if (receiverId != null) 'receiverId': receiverId});

  void syncPresence({required bool speaking, int level = 0}) =>
      emit('presence:sync', {'speaking': speaking, 'level': level});
}
