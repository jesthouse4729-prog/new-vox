import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/gift.dart';
import '../services/api_service.dart';
import '../services/socket_service.dart';

/// An animation the UI should render right now.
class GiftAnimation {
  GiftAnimation({required this.event, required this.comboCount});
  final GiftEvent event;
  int comboCount;
  final DateTime createdAt = DateTime.now();
}

/// Step 3 — gift catalogue, sending, and the real-time animation queue.
class GiftProvider extends ChangeNotifier {
  GiftProvider({required this.roomId});

  final String roomId;
  final ApiService _api = ApiService.instance;
  final SocketService _socket = SocketService.instance;

  final List<Gift> _catalog = [];
  final List<GiftAnimation> _queue = [];
  final List<GiftEvent> _recent = [];

  /// comboKey -> running count (shows "Lion x12" in the corner)
  final Map<String, int> _combos = {};

  bool _loading = false;
  bool _sending = false;
  String? _error;
  int _selectedIndex = 0;
  int _quantity = 1;
  bool _attached = false;

  List<Gift> get catalog => List.unmodifiable(_catalog);
  List<GiftAnimation> get queue => List.unmodifiable(_queue);
  List<GiftEvent> get recent => List.unmodifiable(_recent);
  Map<String, int> get combos => Map.unmodifiable(_combos);
  bool get loading => _loading;
  bool get sending => _sending;
  String? get error => _error;
  int get selectedIndex => _selectedIndex;
  int get quantity => _quantity;

  Gift? get selectedGift => _catalog.isEmpty ? null : _catalog[_selectedIndex.clamp(0, _catalog.length - 1)];

  void attach() {
    if (_attached) return;
    _attached = true;
    _socket.on('gift:sent', _onGiftSent);
    _socket.on('gift:combo', _onCombo);
    loadCatalog();
  }

  void detach() {
    if (!_attached) return;
    _attached = false;
    _socket.off('gift:sent');
    _socket.off('gift:combo');
  }

  Future<void> loadCatalog() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.listGifts();
      final list = (res['gifts'] as List? ?? const []).cast<Map<String, dynamic>>();
      _catalog
        ..clear()
        ..addAll(list.map(Gift.fromJson));
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void select(int index) {
    _selectedIndex = index;
    _quantity = 1;
    notifyListeners();
  }

  void setQuantity(int value) {
    _quantity = value.clamp(1, 99);
    notifyListeners();
  }

  /// Estimated cost of the current selection.
  int get estimatedCost => (selectedGift?.coinPrice ?? 0) * _quantity;

  /// Send the selected gift to [receiverId] (null = room host).
  Future<bool> send({String? receiverId}) async {
    final gift = selectedGift;
    if (gift == null) return false;

    _sending = true;
    _error = null;
    notifyListeners();

    try {
      final ack = await _socket.sendGift(giftId: gift.giftId, quantity: _quantity, receiverId: receiverId);
      if (ack is Map && ack['ok'] == true) {
        return true;
      }
      _error = ack is Map ? (ack['message'] ?? ack['error']).toString() : 'Gift failed';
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

  void _onGiftSent(dynamic data) {
    if (data is! Map) return;
    final event = GiftEvent.fromJson(Map<String, dynamic>.from(data));
    _recent.insert(0, event);
    if (_recent.length > 30) _recent.removeLast();

    // Merge into the running combo if one is already on screen.
    _queue.add(GiftAnimation(event: event, comboCount: event.comboCount));
    if (_queue.length > 5) _queue.removeAt(0);

    _startCleanupTimer();
    notifyListeners();
  }

  void _onCombo(dynamic data) {
    if (data is! Map) return;
    final key = data['key'] as String?;
    final count = (data['count'] as num?)?.toInt();
    if (key == null || count == null) return;
    _combos[key] = count;

    // Update the running count on the newest matching animation.
    for (final anim in _queue.reversed) {
      if (anim.comboCount < count) anim.comboCount = count;
    }
    notifyListeners();
  }

  Timer? _cleanup;
  void _startCleanupTimer() {
    _cleanup?.cancel();
    _cleanup = Timer.periodic(const Duration(seconds: 1), (_) {
      final cutoff = DateTime.now().subtract(const Duration(seconds: 6));
      final before = _queue.length;
      _queue.removeWhere((a) => a.createdAt.isBefore(cutoff));
      if (_queue.isNotEmpty || before != _queue.length) notifyListeners();
      if (_queue.isEmpty) _cleanup?.cancel();
    });
  }

  /// The UI removes an animation once its Lottie finishes.
  void removeAnimation(GiftAnimation anim) {
    _queue.remove(anim);
    notifyListeners();
  }

  void clear() {
    _queue.clear();
    _recent.clear();
    _combos.clear();
    _cleanup?.cancel();
    notifyListeners();
  }
}
