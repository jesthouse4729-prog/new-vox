import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/chat_message.dart';
import '../services/api_service.dart';
import '../services/socket_service.dart';

/// In-room text chat + stickers + animated emoji (Step 5).
class ChatProvider extends ChangeNotifier {
  ChatProvider({required this.roomId, required this.myUserId});

  final String roomId;
  final String myUserId;
  final ApiService _api = ApiService.instance;
  final SocketService _socket = SocketService.instance;

  final List<ChatMessage> _messages = [];
  final Map<String, DateTime> _typing = {};

  bool _loading = false;
  bool _sending = false;
  String? _error;
  bool _attached = false;

  List<ChatMessage> get messages => List.unmodifiable(_messages);
  bool get loading => _loading;
  bool get sending => _sending;
  String? get error => _error;
  Map<String, DateTime> get typing => Map.unmodifiable(_typing);

  /// Ids of messages currently typing, pruned by the UI ticker.
  Set<String> get typingUserIds => _typing.keys.toSet();

  void attach() {
    if (_attached) return;
    _attached = true;
    _socket.on('chat:message', _onMessage);
    _socket.on('chat:deleted', _onDelete);
    _socket.on('chat:typing', _onTyping);
    loadHistory();
  }

  void detach() {
    if (!_attached) return;
    _attached = false;
    _socket.off('chat:message');
    _socket.off('chat:deleted');
    _socket.off('chat:typing');
    _typing.clear();
  }

  Future<void> loadHistory() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.roomHistory(roomId);
      final list = (res['messages'] as List? ?? const []).cast<Map<String, dynamic>>();
      _messages
        ..clear()
        ..addAll(list.map(ChatMessage.fromJson));
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void _onMessage(dynamic data) {
    if (data is! Map) return;
    final msg = ChatMessage.fromJson(Map<String, dynamic>.from(data));
    if (_messages.any((m) => m.id == msg.id)) return;
    _messages.add(msg);
    if (_messages.length > 300) _messages.removeAt(0);
    _typing.remove(msg.senderId);
    notifyListeners();
  }

  void _onDelete(dynamic data) {
    if (data is! Map) return;
    final id = data['messageId'] as String?;
    if (id == null) return;
    _messages.removeWhere((m) => m.id == id);
    notifyListeners();
  }

  void _onTyping(dynamic data) {
    if (data is! Map) return;
    final userId = data['userId'] as String?;
    if (userId == null || userId == myUserId) return;
    _typing[userId] = DateTime.now().add(const Duration(seconds: 4));
    notifyListeners();
  }

  /// Drop stale typing indicators (call from a Timer in the UI).
  void pruneTyping() {
    final now = DateTime.now();
    final stale = _typing.entries.where((e) => e.value.isBefore(now)).map((e) => e.key).toList();
    if (stale.isEmpty) return;
    stale.forEach(_typing.remove);
    notifyListeners();
  }

  Future<bool> send({required String type, required String body, String? assetUrl}) async {
    if (body.trim().isEmpty) return false;
    _sending = true;
    notifyListeners();
    try {
      final ack = await _socket.sendChat(type: type, body: body.trim(), assetUrl: assetUrl);
      if (ack is Map && ack['ok'] == true) {
        final msg = ChatMessage.fromJson(ack['message'] as Map<String, dynamic>);
        if (!_messages.any((m) => m.id == msg.id)) _messages.add(msg);
        notifyListeners();
        return true;
      }
      _error = ack is Map ? (ack['message'] ?? ack['error']).toString() : 'Message failed';
      notifyListeners();
      return false;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    } finally {
      _sending = false;
      notifyListeners();
    }
  }

  void notifyTyping() => _socket.typing();

  Future<bool> deleteMessage(String messageId) async {
    try {
      final ack = await _socket.emitWithAck('chat:delete', {'messageId': messageId});
      if (ack is Map && ack['ok'] == true) {
        _messages.removeWhere((m) => m.id == messageId);
        notifyListeners();
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  void clear() {
    _messages.clear();
    _typing.clear();
    notifyListeners();
  }
}
