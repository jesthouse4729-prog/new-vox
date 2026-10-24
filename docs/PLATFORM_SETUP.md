# Platform setup (Android & iOS)

After generating the platform folders:

```bash
cd mobile
flutter create . --platforms=android,ios
```

merge the following into the generated files.

---

## Android

### `android/app/src/main/AndroidManifest.xml`

Add **inside** `<manifest>`:

```xml
<!-- Voice chat -->
<uses-permission android:name="android.permission.RECORD_AUDIO" />
<uses-permission android:name="android.permission.MODIFY_AUDIO_SETTINGS" />
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />
<uses-permission android:name="android.permission.BLUETOOTH_SCAN" />

<!-- Networking -->
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />

<uses-feature android:name="android.hardware.microphone" android:required="true" />
```

Agora's SDK also needs the **Flutter Android embedding v2** — `flutter create`
already produces this.

### `android/app/src/main/res/xml/network_security_config.xml` (dev only)

The dev API runs over plain HTTP. Create this file:

```xml
<?xml version="1.0" encoding="utf-8"?>
<network-security-config>
    <domain-config cleartextTrafficPermitted="true">
        <domain includeSubdomains="false">10.0.2.2</domain>
        <domain includeSubdomains="false">localhost</domain>
        <domain includeSubdomains="false">192.168.0.0/16</domain>
        <domain includeSubdomains="false">10.0.0.0/8</domain>
    </domain-config>
</network-security-config>
```

and reference it from the `<application>` tag:

```xml
<application
    android:name="${applicationName}"
    android:icon="@mipmap/ic_launcher"
    android:networkSecurityConfig="@xml/network_security_config"
    ... >
```

> Release builds must serve the API over **HTTPS**; remove the cleartext rules
> then.

### `android/app/build.gradle`

Make sure `minSdkVersion` is **24** (Agora requirement):

```gradle
defaultConfig {
    minSdkVersion 24
}
```

---

## iOS

### `ios/Runner/Info.plist`

```xml
<key>NSMicrophoneUsageDescription</key>
<string>VoiceClub needs your microphone so you can speak in live rooms.</string>
<key>NSSpeakerUsageDescription</key>
<string>VoiceClub plays live room audio through the speaker.</string>
<key>NSBluetoothAlwaysUsageDescription</key>
<string>Used to connect Bluetooth headsets during voice chats.</string>
<key>NSBluetoothPeripheralUsageDescription</key>
<string>Used to connect Bluetooth headsets during voice chats.</string>
<key>UIBackgroundModes</key>
<array>
    <string>audio</string>
    <string>voip</string>
</array>
```

### Transport security (dev)

For local development over HTTP, add inside `<dict>`:

```xml
<key>NSAppTransportSecurity</key>
<dict>
    <key>NSAllowsLocalNetworking</key>
    <true/>
</dict>
```

### Podfile

`ios/Podfile` must target iOS 12+:

```ruby
platform :ios, '13.0'
```

---

## Checklist before a real device test

1. Backend reachable from the phone (`curl http://<lan-ip>:4000/api/health`).
2. `--dart-define=API_BASE_URL` / `SOCKET_URL` point at the **LAN IP**, not `localhost`.
3. `AGORA_APP_ID` matches the backend's `.env`.
4. Microphone permission is granted on first launch.
5. `npm run seed` has been run (otherwise the gift panel is empty).
