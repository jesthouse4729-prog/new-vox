import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ui.dart';
import '../../../models/chat_message.dart';
import '../../../providers/chat_provider.dart';

/// In-room text chat with stickers, animated emoji and typing indicators.
class ChatSheet extends StatefulWidget {
  const ChatSheet({super.key, required this.roomId, required this.myUserId, this.onModerateDelete});

  final String roomId;
  final String myUserId;
  final Future<bool> Function(String messageId)? onModerateDelete;

  @override
  State<ChatSheet> createState() => _ChatSheetState();
}

class _ChatSheetState extends State<ChatSheet> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  Timer? _typingTimer;

  static const _stickers = <(String, String)>[
    ('sticker_party', '🎉'),
    ('sticker_love', '🥰'),
    ('sticker_lol', '😂'),
    ('sticker_cry', '😭'),
    ('sticker_clap', '👏'),
    ('sticker_fire', '🔥'),
    ('sticker_wow', '😲'),
    ('sticker_sleep', '😴'),
    ('sticker_angry', '🤬'),
    ('sticker_hug', '🤗'),
    ('sticker_salute', '🫡'),
    ('sticker_think', '🤔'),
  ];

  static const _emoji = [
    '😀', '😂', '🥰', '😍', '🤩', '😎', '🥳', '😇',
    '🤔', '🙃', '😴', '😭', '😱', '🥳', '🤝', '👏',
    '🔥', '💯', '🎉', '❤️', '⭐', '🏆', '👑', '💎',
  ];

  @override
  void initState() {
    super.initState();
    final chat = context.read<ChatProvider>();
    chat.attach();
    _typingTimer = Timer.periodic(const Duration(seconds: 2), (_) => chat.pruneTyping());
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    _input.dispose();
    _scroll.dispose();
    context.read<ChatProvider>().detach();
    super.dispose();
  }

  Future<void> _send({String type = 'text', String? body, String? assetUrl}) async {
    final text = body ?? _input.text;
    if (text.trim().isEmpty) return;
    final chat = context.read<ChatProvider>();
    final ok = await chat.send(type: type, body: text, assetUrl: assetUrl);
    if (ok && type == 'text') _input.clear();
    if (mounted && _scroll.hasClients) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
    }
    if (!mounted) return;
    if (chat.error != null) Ui.snack(context, chat.error!, error: true);
  }

  void _onChanged(String _) => context.read<ChatProvider>().notifyTyping();

  void _togglePanel(_Panel panel) => setState(() => _panel = panel);

  _Panel _panel = _Panel.keyboard;

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatProvider>();

    return Container(
      height: MediaQuery.of(context).size.height * 0.68,
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
            child: Row(
              children: [
                const Icon(Icons.chat_bubble_outline, size: 18, color: AppTheme.accent),
                const SizedBox(width: 8),
                const Text('Room chat', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                const Spacer(),
                if (chat.loading) const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // Typing indicator
          if (chat.typingUserIds.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              child: Row(
                children: [
                  const SizedBox(
                    width: 10,
                    height: 10,
                    child: CircularProgressIndicator(strokeWidth: 1.5, color: AppTheme.accent),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${chat.typingUserIds.length} typing…',
                    style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),

          Expanded(
            child: chat.messages.isEmpty
                ? const Center(
                    child: Text('Say hello 👋', style: TextStyle(color: AppTheme.textSecondary)),
                  )
                : ListView.builder(
                    controller: _scroll,
                    reverse: true,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    itemCount: chat.messages.length,
                    itemBuilder: (context, i) {
                      final msg = chat.messages[chat.messages.length - 1 - i];
                      return _MessageBubble(
                        message: msg,
                        isMe: msg.senderId == widget.myUserId,
                        canDelete: widget.onModerateDelete != null,
                        onDelete: () => widget.onModerateDelete?.call(msg.id),
                      );
                    },
                  ),
          ),

          if (_panel == _Panel.stickers) _buildStickers(),
          if (_panel == _Panel.emoji) _buildEmoji(),

          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
            decoration: const BoxDecoration(
              color: AppTheme.surfaceLight,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Row(
              children: [
                _iconBtn(Icons.emoji_emotions_outlined, _panel == _Panel.emoji, () {
                  FocusScope.of(context).unfocus();
                  _togglePanel(_panel == _Panel.emoji ? _Panel.keyboard : _Panel.emoji);
                }),
                const SizedBox(width: 6),
                _iconBtn(Icons.auto_awesome_outlined, _panel == _Panel.stickers, () {
                  FocusScope.of(context).unfocus();
                  _togglePanel(_panel == _Panel.stickers ? _Panel.keyboard : _Panel.stickers);
                }),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _input,
                    onChanged: _onChanged,
                    onTap: () => _togglePanel(_Panel.keyboard),
                    onSubmitted: (_) => _send(),
                    maxLength: 500,
                    decoration: InputDecoration(
                      hintText: 'Message…',
                      counterText: '',
                      isDense: true,
                      fillColor: AppTheme.surface,
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.gif_box_outlined, color: AppTheme.textSecondary),
                        onPressed: () => _send(type: 'emoji', body: '😀'),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => _send(),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(colors: [AppTheme.primary, AppTheme.accent]),
                      shape: BoxShape.circle,
                    ),
                    child: chat.sending
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStickers() {
    return SizedBox(
      height: 150,
      child: GridView.builder(
        padding: const EdgeInsets.all(14),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 6, mainAxisSpacing: 10, crossAxisSpacing: 10),
        itemCount: _stickers.length,
        itemBuilder: (context, i) {
          final (id, glyph) = _stickers[i];
          return GestureDetector(
            onTap: () => _send(type: 'sticker', body: id, assetUrl: 'assets/lottie/$id.json'),
            child: Container(
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white10),
              ),
              child: Center(child: Text(glyph, style: const TextStyle(fontSize: 26))),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmoji() {
    return SizedBox(
      height: 150,
      child: GridView.builder(
        padding: const EdgeInsets.all(14),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 8, mainAxisSpacing: 8, crossAxisSpacing: 8),
        itemCount: _emoji.length,
        itemBuilder: (context, i) => GestureDetector(
          onTap: () {
            _input.text += _emoji[i];
            _input.selection = TextSelection.collapsed(offset: _input.text.length);
          },
          child: Center(child: Text(_emoji[i], style: const TextStyle(fontSize: 24))),
        ),
      ),
    );
  }

  Widget _iconBtn(IconData icon, bool active, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: active ? AppTheme.primary.withValues(alpha: 0.3) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: active ? AppTheme.accent : AppTheme.textSecondary, size: 22),
        ),
      );
}

enum _Panel { keyboard, stickers, emoji }

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isMe,
    required this.canDelete,
    required this.onDelete,
  });

  final ChatMessage message;
  final bool isMe;
  final bool canDelete;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    if (message.isSystem) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: AppTheme.gold.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(message.body, style: const TextStyle(fontSize: 12, color: AppTheme.gold)),
          ),
        ),
      );
    }

    if (message.type == ChatType.sticker || message.type == ChatType.emoji) {
      return Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(message.body, style: const TextStyle(fontSize: 40)),
        ),
      );
    }

    return GestureDetector(
      onLongPress: canDelete ? onDelete : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!isMe) ...[
              CircleAvatar(
                radius: 12,
                backgroundColor: AppTheme.surfaceLight,
                foregroundImage: message.senderAvatar.isEmpty ? null : NetworkImage(message.senderAvatar),
                child: const Icon(Icons.person, size: 12, color: AppTheme.textSecondary),
              ),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isMe ? AppTheme.primary : AppTheme.surfaceLight,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(isMe ? 16 : 4),
                    bottomRight: Radius.circular(isMe ? 4 : 16),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!isMe)
                      Text(
                        message.senderName,
                        style: const TextStyle(fontSize: 11, color: AppTheme.accent, fontWeight: FontWeight.w700),
                      ),
                    Text(message.body, style: const TextStyle(fontSize: 14.5, height: 1.3)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
