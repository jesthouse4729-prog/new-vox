import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/ui.dart';
import '../../models/room_state.dart';
import '../../providers/auth_provider.dart';
import '../../providers/room_list_provider.dart';
import '../profile/profile_screen.dart';
import '../room/voice_room_screen.dart';
import '../wallet/wallet_screen.dart';
import 'create_room_sheet.dart';

/// Lobby: browse live rooms, start your own, jump to wallet/profile.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<RoomListProvider>().fetch();
      context.read<AuthProvider>().refresh();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openRoom(RoomSummary room) async {
    final joined = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => VoiceRoomScreen(roomId: room.id, initialTitle: room.title)),
    );
    if (joined == true && mounted) {
      context.read<RoomListProvider>().fetch();
      context.read<AuthProvider>().refresh();
    }
  }

  Future<void> _createRoom() async {
    final payload = await Ui.sheet<Map<String, dynamic>>(context, const CreateRoomSheet());
    if (payload == null || !mounted) return;

    final roomId = (payload['room'] as Map<String, dynamic>?)?['id'] as String?;
    if (roomId == null) return;

    if (!mounted) return;
    final joined = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => VoiceRoomScreen(roomId: roomId, initialTitle: (payload['room'] as Map<String, dynamic>)['title'] as String?)),
    );
    if (joined == true && mounted) {
      context.read<RoomListProvider>().fetch();
      context.read<AuthProvider>().refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final rooms = context.watch<RoomListProvider>();
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.bgGradient),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hi, ${auth.user.displayName} 👋',
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              _pill('🪙 ${Ui.formatCoins(auth.user.coins)}', AppTheme.gold),
                              const SizedBox(width: 8),
                              _pill('💎 ${Ui.formatCoins(auth.user.diamonds)}', AppTheme.accent),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Wallet',
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WalletScreen())),
                      icon: const Icon(Icons.account_balance_wallet_outlined),
                    ),
                    IconButton(
                      tooltip: 'Profile',
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProfileScreen())),
                      icon: const Icon(Icons.person_outline),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => context.read<RoomListProvider>().fetch(query: _search.text),
                  decoration: const InputDecoration(
                    hintText: 'Search rooms…',
                    prefixIcon: Icon(Icons.search, color: AppTheme.textSecondary),
                  ),
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  color: AppTheme.accent,
                  onRefresh: () => context.read<RoomListProvider>().fetch(),
                  child: rooms.loading && rooms.rooms.isEmpty
                      ? const Center(child: CircularProgressIndicator(color: AppTheme.accent))
                      : rooms.rooms.isEmpty
                          ? ListView(
                              children: const [
                                SizedBox(height: 120),
                                Center(child: Text('🕊️', style: TextStyle(fontSize: 64))),
                                SizedBox(height: 12),
                                Center(
                                  child: Text(
                                    'No live rooms yet.\nBe the first to start one!',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: AppTheme.textSecondary),
                                  ),
                                ),
                              ],
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                              itemCount: rooms.rooms.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 12),
                              itemBuilder: (context, i) => _RoomCard(
                                room: rooms.rooms[i],
                                onTap: () => _openRoom(rooms.rooms[i]),
                              ),
                            ),
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: rooms.creating ? null : _createRoom,
        backgroundColor: AppTheme.primary,
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('Start room'),
      ),
    );
  }

  Widget _pill(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Text(text, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
      );
}

class _RoomCard extends StatelessWidget {
  const _RoomCard({required this.room, required this.onTap});
  final RoomSummary room;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final owner = room.owner ?? const {};
    final accent = AppTheme.fromHex(room.primaryColor);

    return Material(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accent.withValues(alpha: 0.35)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(colors: [accent, accent.withValues(alpha: 0.4)]),
                ),
                child: const Icon(Icons.mic_rounded, color: Colors.white, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      room.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.person, size: 14, color: AppTheme.textSecondary),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            (owner['displayName'] ?? 'Unknown') as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _tag(room.topic, accent),
                        const Spacer(),
                        const Icon(Icons.headset_mic_outlined, size: 15, color: AppTheme.textSecondary),
                        const SizedBox(width: 4),
                        Text('${room.audienceCount + room.seatedCount}',
                            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
                        const SizedBox(width: 12),
                        const Icon(Icons.mic, size: 15, color: AppTheme.textSecondary),
                        const SizedBox(width: 4),
                        Text('${room.seatedCount}', style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tag(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
      );
}
