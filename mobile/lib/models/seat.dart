import 'app_user.dart';

enum RoomRole { host, moderator, speaker, audience }

RoomRole roleFromString(String? value) {
  switch (value) {
    case 'host':
      return RoomRole.host;
    case 'moderator':
      return RoomRole.moderator;
    case 'speaker':
      return RoomRole.speaker;
    default:
      return RoomRole.audience;
  }
}

String roleToString(RoomRole role) => role.name;

/// One physical seat slot. Index 0 is always the owner/host.
class Seat {
  Seat({
    required this.index,
    this.userId,
    this.role = RoomRole.audience,
    this.isMuted = false,
    this.isLocked = false,
    this.user,
  });

  final int index;
  final String? userId;
  final RoomRole role;
  final bool isMuted;
  final bool isLocked;
  final AppUser? user;

  bool get isEmpty => userId == null;
  bool get isHost => index == 0;

  Seat copyWith({
    String? userId,
    bool clearUser = false,
    RoomRole? role,
    bool? isMuted,
    bool? isLocked,
    AppUser? user,
    bool clearUserObject = false,
  }) {
    return Seat(
      index: index,
      userId: clearUser ? null : (userId ?? this.userId),
      role: clearUser ? RoomRole.audience : (role ?? this.role),
      isMuted: clearUser ? false : (isMuted ?? this.isMuted),
      isLocked: isLocked ?? this.isLocked,
      user: clearUserObject || clearUser ? null : (user ?? this.user),
    );
  }

  factory Seat.fromJson(Map<String, dynamic> json) {
    return Seat(
      index: (json['index'] as num?)?.toInt() ?? 0,
      userId: json['userId'] as String?,
      role: roleFromString(json['role'] as String?),
      isMuted: json['isMuted'] as bool? ?? false,
      isLocked: json['isLocked'] as bool? ?? false,
      user: json['user'] == null ? null : AppUser.fromJson(json['user'] as Map<String, dynamic>),
    );
  }
}
