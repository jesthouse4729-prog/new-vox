import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'providers/auth_provider.dart';
import 'providers/room_list_provider.dart';
import 'providers/wallet_provider.dart';
import 'services/api_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Color(0xFF12101C),
  ));

  // Restore the persisted token before the first frame.
  final auth = AuthProvider();
  await auth.init();

  // Bounce to login automatically if the backend rejects our token later.
  ApiService.instance.unauthenticated = auth.onSessionExpired;

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider(create: (_) => RoomListProvider()..fetch()),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
      ],
      child: const VoiceClubApp(),
    ),
  );
}
