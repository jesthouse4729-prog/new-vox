enum ChatType { text, sticker, emoji, system, gift }

ChatType chatTypeFrom(String? v) {
  switch (v) {
    case 'sticker':
      return ChatType.sticker;
    case 'emoji':
      return ChatType.emoji;
    case 'system':
      return ChatType.system;
    case 'gift':
      return ChatType.gift;
    default:
      return ChatType.text;
  }
}

/// In-room chat message: plain text, sticker or animated emoji (Step 5).
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.type,
    required this.body,
    required this.senderId,
    required this.senderName,
    this.senderAvatar = '',
    this.senderFrame = 'frame_none',
    this.senderRole = 'audience',
    this.assetUrl,
    required this.createdAt,
  });

  final String id;
  final ChatType type;
  final String body;
  final String senderId;
  final String senderName;
  final String senderAvatar;
  final String senderFrame;
  final String senderRole;
  final String? assetUrl;
  final DateTime createdAt;

  bool get isSystem => type == ChatType.system || type == ChatType.gift;

  bool get isSticker => type == ChatType.sticker || type == ChatType.emoji;

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'] as String? ?? json['_id'] as String? ?? '',
        type: chatTypeFrom(json['type'] as String?),
        body: json['body'] as String? ?? '',
        senderId: json['senderId'] as String? ?? '',
        senderName: json['senderName'] as String? ?? '',
        senderAvatar: json['senderAvatar'] as String? ?? '',
        senderFrame: json['senderFrame'] as String? ?? 'frame_none',
        senderRole: json['senderRole'] as String? ?? 'audience',
        assetUrl: json['assetUrl'] as String?,
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            (json['createdAt'] is int
                ? DateTime.fromMillisecondsSinceEpoch(json['createdAt'] as int)
                : DateTime.now()),
      );
}
