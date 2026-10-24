/// Central app configuration.
///
/// Switch [baseUrl] to your deployed API. For a physical device use your
/// machine's LAN IP, not `localhost`.
class AppConfig {
  AppConfig._();

  static const String appName = 'VoiceClub';

  // ---- Backend ----
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:4000', // Android emulator -> host machine
  );
  static const String socketUrl = String.fromEnvironment(
    'SOCKET_URL',
    defaultValue: 'http://10.0.2.2:4000',
  );

  static const Duration httpTimeout = Duration(seconds: 20);

  // ---- Agora ----
  // Must match AGORA_APP_ID on the server. Tokens always come from the API.
  static const String agoraAppId = String.fromEnvironment(
    'AGORA_APP_ID',
    defaultValue: 'YOUR_AGORA_APP_ID',
  );

  // ---- Limits mirrored from the backend ----
  static const int speakerSeatCount = 9; // index 0 = host + 8 speaker slots
  static const int maxRoomAudience = 500;
  static const int chatPageSize = 50;
  static const int maxGiftQuantity = 99;

  /// iOS/Android mic + speaker permissions (Android 13 = bluetooth too).
  static const List<String> permissions = [
    'android.permission.RECORD_AUDIO',
    'android.permission.MODIFY_AUDIO_SETTINGS',
    'android.permission.BLUETOOTH_CONNECT',
  ];
}
