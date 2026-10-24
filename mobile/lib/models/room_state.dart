import 'app_user.dart';
import 'seat.dart';

/// Room background / visual identity (Step 4).
class RoomTheme {
  RoomTheme({
    this.themeId = 'theme_default',
    this.wallpaperUrl,
    this.primaryColor = '#6C5CE7',
    this.accentColor = '#00D2A0',
    this.animationAsset,
    this.musicBoxEnabled = false,
  });

  final String themeId;
  final String? wallpaperUrl;
  final String primaryColor;
  final String accentColor;
  final String? animationAsset;
  final bool musicBoxEnabled;

  factory RoomTheme.fromJson(Map<String, dynamic> json) => RoomTheme(
        themeId: json['themeId'] as String? ?? 'theme_default',
        wallpaperUrl: json['wallpaperUrl'] as String?,
        primaryColor: json['primaryColor'] as String? ?? '#6C5CE7',
        accentColor: json['accentColor'] as String? ?? '#00D2A0',
        animationAsset: json['animationAsset'] as String?,
        musicBoxEnabled: json['musicBoxEnabled'] as bool? ?? false,
      );

  RoomTheme copyWith({
    String? themeId,
    String? wallpaperUrl,
    String? primaryColor,
    String? accentColor,
    String? animationAsset,
    bool? musicBoxEnabled,
  }) =>
      RoomTheme(
        themeId: themeId ?? this.themeId,
        wallpaperUrl: wallpaperUrl ?? this.wallpaperUrl,
        primaryColor: primaryColor ?? this.primaryColor,
        accentColor: accentColor ?? this.accentColor,
        animationAsset: animationAsset ?? this.animationAsset,
        musicBoxEnabled: musicBoxEnabled ?? this.musicBoxEnabled,
      );
}

/// Authoritative room snapshot pushed by `room:state`.
class RoomState {
  RoomState({
    required this.id,
    required this.title,
    this.description = '',
    this.topic = '',
    this.coverUrl = '',
    this.tags = const [],
    this.privacy = 1,
    required this.ownerId,
    this.moderatorIds = const [],
    required this.agoraChannel,
    this.maxSeats = 9,
    this.audienceCount = 0,
    this.seats = const [],
    this.handQueue = const [],
    this.theme,
    this.isLive = true,
    this.totalGiftsReceived = 0,
    this.peakAudience = 0,
  });

  final String id;
  final String title;
  final String description;
  final String topic;
  final String coverUrl;
  final List<String> tags;
  final int privacy;
  final String ownerId;
  final List<String> moderatorIds;
  final String agoraChannel;
  final int maxSeats;
  final int audienceCount;
  final List<Seat> seats;
  final List<AppUser> handQueue;
  final RoomTheme? theme;
  final bool isLive;
  final int totalGiftsReceived;
  final int peakAudience;

  bool isOwner(String userId) => ownerId == userId;
  bool isModerator(String userId) => moderatorIds.contains(userId);

  Seat? seatOf(String? userId) {
    if (userId == null) return null;
    for (final s in seats) {
      if (s.userId == userId) return s;
    }
    return null;
  }

  int get occupiedSeats => seats.where((s) => !s.isEmpty).length;

  factory RoomState.fromJson(Map<String, dynamic> json) {
    final stats = json['stats'] as Map<String, dynamic>? ?? const {};
    return RoomState(
      id: json['id'] as String? ?? json['_id'] as String? ?? '',
      title: json['title'] as String? ?? 'Room',
      description: json['description'] as String? ?? '',
      topic: json['topic'] as String? ?? '',
      coverUrl: json['coverUrl'] as String? ?? '',
      tags: (json['tags'] as List? ?? const []).cast<String>(),
      privacy: (json['privacy'] as num?)?.toInt() ?? 1,
      ownerId: json['ownerId'] as String? ?? '',
      moderatorIds: (json['moderatorIds'] as List? ?? const []).cast<String>(),
      agoraChannel: json['agoraChannel'] as String? ?? '',
      maxSeats: (json['maxSeats'] as num?)?.toInt() ?? 9,
      audienceCount: (json['audienceCount'] as num?)?.toInt() ?? 0,
      seats: (json['seats'] as List? ?? const [])
          .map((s) => Seat.fromJson(s as Map<String, dynamic>))
          .toList(),
      handQueue: (json['handQueue'] as List? ?? const [])
          .map((h) => AppUser.fromJson(h as Map<String, dynamic>))
          .toList(),
      theme: json['theme'] == null ? null : RoomTheme.fromJson(json['theme'] as Map<String, dynamic>),
      isLive: json['isLive'] as bool? ?? true,
      totalGiftsReceived: (json['totalGiftsReceived'] as num?)?.toInt() ?? 0,
      peakAudience: (stats['peakAudience'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Lobby list entry.
class RoomSummary {
  const RoomSummary({
    required this.id,
    required this.title,
    this.topic = '',
    this.coverUrl = '',
    this.privacy = 1,
    this.isLive = true,
    this.audienceCount = 0,
    this.seatedCount = 0,
    this.owner,
    this.primaryColor = '#6C5CE7',
  });

  final String id;
  final String title;
  final String topic;
  final String coverUrl;
  final int privacy;
  final bool isLive;
  final int audienceCount;
  final int seatedCount;
  final Map<String, dynamic>? owner;
  final String primaryColor;

  factory RoomSummary.fromJson(Map<String, dynamic> json) => RoomSummary(
        id: json['id'] as String? ?? json['_id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        topic: json['topic'] as String? ?? '',
        coverUrl: json['coverUrl'] as String? ?? '',
        privacy: (json['privacy'] as num?)?.toInt() ?? 1,
        isLive: json['isLive'] as bool? ?? true,
        audienceCount: (json['audienceCount'] as num?)?.toInt() ?? 0,
        seatedCount: (json['seatedCount'] as num?)?.toInt() ?? 0,
        owner: json['owner'] as Map<String, dynamic>?,
        primaryColor: (json['theme'] as Map<String, dynamic>?)?['primaryColor'] as String? ?? '#6C5CE7',
      );
}
