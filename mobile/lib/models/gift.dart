/// A purchasable/sendable virtual gift (Step 3).
class Gift {
  const Gift({
    required this.giftId,
    required this.name,
    required this.coinPrice,
    this.emoji = '🎁',
    this.diamondValue = 1,
    this.rarity = 'common',
    this.animationAsset,
    this.soundAsset,
    this.animationLayer = 'overlay',
  });

  final String giftId;
  final String name;
  final int coinPrice;
  final String emoji;
  final int diamondValue;
  final String rarity;
  final String? animationAsset;
  final String? soundAsset;
  final String animationLayer;

  bool get isFullscreen => animationLayer == 'fullscreen';

  factory Gift.fromJson(Map<String, dynamic> json) => Gift(
        giftId: json['giftId'] as String? ?? '',
        name: json['name'] as String? ?? '',
        emoji: json['emoji'] as String? ?? '🎁',
        coinPrice: (json['coinPrice'] as num?)?.toInt() ?? 0,
        diamondValue: (json['diamondValue'] as num?)?.toInt() ?? 1,
        rarity: json['rarity'] as String? ?? 'common',
        animationAsset: json['animationAsset'] as String?,
        soundAsset: json['soundAsset'] as String?,
        animationLayer: json['animationLayer'] as String? ?? 'overlay',
      );
}

/// `gift:sent` broadcast payload.
class GiftEvent {
  const GiftEvent({
    required this.id,
    required this.gift,
    required this.sender,
    required this.receiver,
    required this.quantity,
    required this.totalCoins,
    required this.diamondsAwarded,
    this.receiverSeatIndex,
    this.comboCount = 1,
    this.at,
  });

  final String id;
  final Gift gift;
  final Map<String, dynamic> sender;
  final Map<String, dynamic> receiver;
  final int quantity;
  final int totalCoins;
  final int diamondsAwarded;
  final int? receiverSeatIndex;
  final int comboCount;
  final DateTime? at;

  String get senderName => (sender['displayName'] ?? sender['username'] ?? '') as String;
  String get senderAvatar => (sender['avatarUrl'] ?? '') as String;
  String get receiverName => (receiver['displayName'] ?? receiver['username'] ?? '') as String;

  factory GiftEvent.fromJson(Map<String, dynamic> json) {
    final combo = json['combo'] as Map<String, dynamic>? ?? const {};
    return GiftEvent(
      id: json['id'] as String? ?? '',
      gift: Gift.fromJson(json['gift'] as Map<String, dynamic>? ?? const {}),
      sender: json['sender'] as Map<String, dynamic>? ?? const {},
      receiver: json['receiver'] as Map<String, dynamic>? ?? const {},
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      totalCoins: (json['totalCoins'] as num?)?.toInt() ?? 0,
      diamondsAwarded: (json['diamondsAwarded'] as num?)?.toInt() ?? 0,
      receiverSeatIndex: (json['receiverSeatIndex'] as num?)?.toInt(),
      comboCount: (combo['count'] as num?)?.toInt() ?? (json['quantity'] as num?)?.toInt() ?? 1,
      at: json['at'] == null ? null : DateTime.fromMillisecondsSinceEpoch(json['at'] as int),
    );
  }
}
