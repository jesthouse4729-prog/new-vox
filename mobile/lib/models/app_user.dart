/// Auth + profile model (mirrors backend `User.publicProfile()`).
class AppUser {
  const AppUser({
    required this.id,
    required this.username,
    required this.displayName,
    this.avatarUrl = '',
    this.gender = 'hidden',
    this.level = 1,
    this.avatarFrameId = 'frame_none',
    this.entryEffectId = 'effect_none',
    this.badges = const [],
    this.coins = 0,
    this.diamonds = 0,
    this.points = 0,
    this.pendingPoints = 0,
  });

  final String id;
  final String username;
  final String displayName;
  final String avatarUrl;
  final String gender;
  final int level;
  final String avatarFrameId;
  final String entryEffectId;
  final List<String> badges;
  final int coins;
  final int diamonds;
  final int points;
  final int pendingPoints;

  bool get hasCoins => coins > 0;

  factory AppUser.fromJson(Map<String, dynamic> json) {
    final wallet = json['wallet'] as Map<String, dynamic>? ?? const {};
    final earnings = json['earnings'] as Map<String, dynamic>? ?? const {};
    final custom = json['customization'] as Map<String, dynamic>? ?? const {};
    final stats = json['stats'] as Map<String, dynamic>? ?? const {};
    return AppUser(
      id: json['id'] as String? ?? json['_id'] as String? ?? '',
      username: json['username'] as String? ?? '',
      displayName: json['displayName'] as String? ?? json['username'] as String? ?? 'Unknown',
      avatarUrl: json['avatarUrl'] as String? ?? '',
      gender: json['gender'] as String? ?? 'hidden',
      level: (stats['level'] as num?)?.toInt() ?? (json['level'] as num?)?.toInt() ?? 1,
      avatarFrameId: custom['avatarFrameId'] as String? ?? json['avatarFrameId'] as String? ?? 'frame_none',
      entryEffectId: custom['entryEffectId'] as String? ?? json['entryEffectId'] as String? ?? 'effect_none',
      badges: (custom['badges'] as List? ?? json['badges'] as List? ?? const []).cast<String>(),
      // Full wallet comes from /wallet; public profiles only carry these.
      coins: (wallet['coins'] as num?)?.toInt() ?? 0,
      diamonds: (wallet['diamonds'] as num?)?.toInt() ?? (json['diamonds'] as num?)?.toInt() ?? 0,
      points: (earnings['points'] as num?)?.toInt() ?? (json['points'] as num?)?.toInt() ?? 0,
      pendingPoints: (earnings['pendingPoints'] as num?)?.toInt() ?? 0,
    );
  }

  AppUser copyWith({int? coins, int? diamonds, int? points, int? pendingPoints, String? avatarFrameId, String? entryEffectId}) {
    return AppUser(
      id: id,
      username: username,
      displayName: displayName,
      avatarUrl: avatarUrl,
      gender: gender,
      level: level,
      avatarFrameId: avatarFrameId ?? this.avatarFrameId,
      entryEffectId: entryEffectId ?? this.entryEffectId,
      badges: badges,
      coins: coins ?? this.coins,
      diamonds: diamonds ?? this.diamonds,
      points: points ?? this.points,
      pendingPoints: pendingPoints ?? this.pendingPoints,
    );
  }

  static const empty = AppUser(id: '', username: '', displayName: '');
}
