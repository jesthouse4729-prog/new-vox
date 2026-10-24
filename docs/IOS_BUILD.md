# iOS build guide (macOS only)

**iOS cannot be cross-compiled from Linux, Termux, or CI runners that are not
macOS.** A signed `.ipa` requires Apple's toolchain:

| Requirement | Notes |
|---|---|
| Mac | Intel or Apple Silicon, macOS 14+ |
| Xcode | 16+ (from the App Store), plus `xcode-select --install` CLI tools |
| CocoaPods | `sudo gem install cocoapods` (or `brew install cocoapods`) |
| Flutter SDK | same stable channel as the Android build |
| Apple ID | added in Xcode → Settings → Accounts, with a **paid** Apple Developer account for device/App Store installs |

Everything below assumes this repo is checked out on the Mac.

---

## 1. Generate the iOS project

The repo ships only the Dart sources; platform folders are generated:

```bash
cd mobile
flutter create . --org com.voiceclub --project-name voice_club --platforms=ios
flutter pub get
```

`flutter create` produces `ios/Runner.xcworkspace` — always open/use the
**workspace**, not `Runner.xcodeproj`.

## 2. Merge the iOS-specific configuration

Follow `docs/PLATFORM_SETUP.md` → **iOS**:

* `ios/Runner/Info.plist` — microphone/speaker/Bluetooth usage strings and the
  `audio`/`voip` background modes (Agora requires the mic string; App Review
  rejects the app without it).
* `NSAppTransportSecurity → NSAllowsLocalNetworking` for development over HTTP.
* `ios/Podfile` — `platform :ios, '13.0'`.

Then let CocoaPods resolve plugins (Agora's `agora_rtc_engine` ships a pod):

```bash
cd ios
pod install
cd ..
```

> The Podfile's `post_install` step should raise any pod's `IPHONEOS_DEPLOYMENT_TARGET`
> that Xcode warns is below 13.0.

## 3. Configure signing

1. Open `ios/Runner.xcworkspace` in Xcode.
2. Select **Runner → Signing & Capabilities**.
3. Pick your Team; Xcode manages the provisioning profile automatically
   (automatic signing is fine for development/TestFlight).
4. If the bundle id `com.voiceclub.voiceClub` is taken, change it to your own
   reverse-DNS id in *both* Xcode and `mobile/pubspec.yaml` (`name:` must stay
   `voice_club` — the bundle id change is Xcode-side only).

Device testing also requires the device's UDID registered in the developer
portal (automatic signing handles this when the device is connected).

## 4. Run on a device (development)

```bash
# device must be unlocked and "Trust this computer" accepted
flutter devices
flutter run -d <device-id>
```

Mic permission triggers the iOS prompt on first join of a voice room — the
`NSMicrophoneUsageDescription` string is what the user sees.

## 5. Build the artifacts

```bash
flutter build ios --release            # compiles + signs Runner.app (no .ipa)
flutter build ipa --release            # produces a .xcarchive + .ipa
```

Outputs:

* `build/ios/iphoneos/Runner.app`
* `build/ios/archive/Runner.xcarchive`
* `build/ios/ipa/Runner.ipa` — uploadable to TestFlight/App Store Connect

Debug/development alternative that skips archive creation:

```bash
flutter build ios --release --no-codesign   # for CI artifact checks
```

## 6. Distribute

* **TestFlight / App Store**: Xcode → *Organizer* → distribute, or
  `xcrun altool` / `notarytool`-style upload via Transporter, or
  `flutter build ipa --release --export-method app-store`.
* **Ad-hoc / enterprise**: `--export-method ad-hoc` (devices must be registered).

## 7. CI option (no Mac of your own)

Both services build Flutter iOS on macOS runners and can sign with stored
certificates:

* **Codemagic** — `codemagic.yaml`, `flutter build ipa`, built-in cert store.
* **GitHub Actions** — `runs-on: macos-14` job running
  `flutter build ipa --release` with certificates imported from repo secrets.

Minimum job skeleton:

```yaml
jobs:
  ios:
    runs-on: macos-14
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with: { channel: stable }
      - run: cd mobile && flutter create . --org com.voiceclub --project-name voice_club --platforms=ios
      - run: cd mobile && flutter pub get
      - run: cd mobile/ios && pod install
      - run: cd mobile && flutter build ipa --release --no-codesign
```

(`--no-codesign` yields an unsigned build — good enough to verify compilation;
add signing secrets for a distributable IPA.)

---

## Backend URL for a physical iPhone

An emulator reaches the dev backend through `10.0.2.2`; a **real device must
use your Mac's LAN IP** (same Wi-Fi, no client isolation):

```bash
flutter build ipa --release \
  --dart-define=API_BASE_URL=http://192.168.1.20:4000/api \
  --dart-define=SOCKET_URL=http://192.168.1.20:4000
```

For App Store builds the API **must** be HTTPS (ATS blocks plain HTTP for
non-local hosts even with `NSAllowsLocalNetworking`).

## Quick checklist

- [ ] `flutter create . --platforms=ios` run in `mobile/`
- [ ] `Info.plist` mic/speaker/Bluetooth strings merged
- [ ] `platform :ios, '13.0'` in the Podfile, `pod install` succeeded
- [ ] Signing team selected, bundle id unique
- [ ] `flutter devices` sees the iPhone
- [ ] Backend URL points at a host the phone can reach
- [ ] `flutter build ipa --release` produces `Runner.ipa`
