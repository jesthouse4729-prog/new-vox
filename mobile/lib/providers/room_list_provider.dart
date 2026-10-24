import 'package:flutter/foundation.dart';

import '../models/room_state.dart';
import '../services/api_service.dart';

/// Lobby: the list of live rooms + room creation.
class RoomListProvider extends ChangeNotifier {
  final ApiService _api = ApiService.instance;

  final List<RoomSummary> _rooms = [];
  bool _loading = false;
  bool _creating = false;
  String? _error;

  List<RoomSummary> get rooms => List.unmodifiable(_rooms);
  bool get loading => _loading;
  bool get creating => _creating;
  String? get error => _error;

  Future<void> fetch({String live = 'true', String? query}) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.listRooms(live: live, q: query);
      final list = (res['rooms'] as List? ?? const []).cast<Map<String, dynamic>>();
      _rooms
        ..clear()
        ..addAll(list.map(RoomSummary.fromJson));
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Create a room; returns the full payload `{room, rtc, user}` or null.
  Future<Map<String, dynamic>?> createRoom({
    required String title,
    String description = '',
    String topic = 'General',
    int privacy = 1,
    List<String> tags = const [],
    Map<String, dynamic>? theme,
  }) async {
    _creating = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.createRoom(
        title: title,
        description: description,
        topic: topic,
        privacy: privacy,
        tags: tags,
        theme: theme,
      );
      await fetch();
      return res;
    } on ApiException catch (e) {
      _error = e.message;
      return null;
    } finally {
      _creating = false;
      notifyListeners();
    }
  }

  void upsertLiveRoom(RoomSummary room) {
    _rooms.removeWhere((r) => r.id == room.id);
    _rooms.insert(0, room);
    notifyListeners();
  }
}
