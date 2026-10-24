# VoiceClub — Group Voice Chat (Clubhouse / Hiya style)

Full-stack group voice chat application.

| Layer    | Stack |
|----------|-------|
| Mobile   | **Flutter** (Android + iOS), `provider` state management |
| Realtime | **Socket.io** over WebSocket with JWT handshake auth |
| Backend  | **Node.js + Express** |
| Database | **MongoDB** (Mongoose) |
| Voice    | **Agora RTC SDK** (LiveKit can be swapped in — see below) |

```
voice_club/
├── backend/                 # Node.js + Express + Socket.io + Mongoose
│   ├── server.js            # HTTP + Socket.io bootstrap
│   └── src/
│       ├── config/          # env, mongo, constants (events, seats, roles)
│       ├── models/          # User, Room, Gift, GiftEvent, Message, Transaction, Earning
│       ├── services/        # agoraToken, walletService (atomic ledger)
│       ├── controllers/     # auth, room, wallet, gift
│       ├── routes/          # REST API
│       ├── middleware/      # JWT auth (HTTP + socket), validation, errors
│       ├── sockets/         # presence store + room/gift/chat handlers
│       └── scripts/seed.js  # gift catalogue seed
└── mobile/                  # Flutter app
    ├── lib/
    │   ├── core/            # config, theme, ui helpers
    │   ├── models/          # AppUser, Seat, RoomState, Gift, ChatMessage, wallet
    │   ├── services/        # ApiService, SocketService, AgoraService
    │   ├── providers/       # auth, room_list, room, chat, gift, wallet
    │   ├── screens/         # splash, auth, home, room, wallet, profile
    │   └── widgets/         # SpeakerAvatar, RoomBackground, GiftAnimationOverlay
    └── pubspec.yaml
```

---

## Running it

### 1. Backend

```bash
cd backend
npm install
cp .env.example .env        # then edit values
npm run seed                # seeds the gift catalogue (needs MongoDB running)
npm run dev                 # http://localhost:4000
```

Required in `.env`:

| Key | Purpose |
|-----|---------|
| `MONGO_URI` | MongoDB connection string |
| `JWT_SECRET` | long random string |
| `AGORA_APP_ID` | Agora project App ID |
| `AGORA_APP_CERTIFICATE` | Agora App Certificate (enables token mode) |

> Without `AGORA_APP_CERTIFICATE` the server still runs and hands out
> `mode: "testing"` tokens — fine for local development.

### 2. Mobile

```bash
cd mobile
flutter create . --platforms=android,ios   # generates the android/ + ios/ folders
flutter pub get
flutter run \
  --dart-define=API_BASE_URL=http://<your-lan-ip>:4000 \
  --dart-define=SOCKET_URL=http://<your-lan-ip>:4000 \
  --dart-define=AGORA_APP_ID=<your-agora-app-id>
```

`10.0.2.2` (the default) reaches the host machine from the **Android
emulator**. Use your LAN IP for a real device.

**Permissions** — after `flutter create .`, merge the snippets in
[`docs/PLATFORM_SETUP.md`](docs/PLATFORM_SETUP.md) into
`android/app/src/main/AndroidManifest.xml` and `ios/Runner/Info.plist`.

---

## Feature map (the 5 build steps)

### Step 1 — Project setup & architecture
- `backend/server.js`, `src/config/*`, `src/routes/index.js`
- `mobile/lib/main.dart`, `app.dart`, `core/`
- State management: `mobile/lib/providers/*` (6 `ChangeNotifier`s wired with `provider`)

### Step 2 — Live voice room & seat system
- Seat grid: `Room.buildDefaultSeats()` (index 0 = host + 8 speaker slots)
- **Raise hand** → `seat:raise_hand` → host approval queue
- Moderation → `room:moderate` with `mute / unmute / kick / remove_seat / move_seat / make_moderator`
- Audience joins as Agora **subscriber**; seating promotes to **publisher**
- Flutter: `seat_grid.dart`, `hand_queue_panel.dart`, `moderation_sheet.dart`, `room_provider.dart`
- Tokens: `backend/src/services/agoraToken.js` → client `agora_service.dart`

### Step 3 — Real-time virtual gift system
- Catalogue: `models/Gift.js` + `npm run seed` (Lion 🦁, Car 🏎️, Diamond 💎, Jet ✈️ …)
- Atomic deduction: `services/walletService.debitCoins()` (conditional `$inc`, never overdrafts)
- Award: diamonds → receiver wallet, points → host earnings
- Broadcast `gift:sent` + `gift:combo` → `gift_animation_overlay.dart` plays
  fullscreen Lottie/emoji animations with combo counters (`x12`) for everyone
- Ledger: `models/Transaction.js` (every coin movement is auditable)

### Step 4 — Room themes, animations & profile customization
- `RoomTheme` on the room document → `room:theme` broadcast → `room_background.dart`
  (animated lion / ocean / neon / starfall layers, or a custom wallpaper URL)
- Avatar frames (`AvatarFrames`) + entry effects (`EntryEffects`) shown on join
- Active-speaking ring: Agora `enableAudioVolumeIndication` → `voice:speaking` relay →
  pulsing `SpeakerAvatar` ring with a volume bar
- Customisation UI: `profile_screen.dart` → `POST /api/users/me/customization`

### Step 5 — Text chat & in-app wallet
- Chat: `chat:send` (text / sticker / emoji) with rate limiting, typing indicators,
  host message deletion → `chat_sheet.dart`
- Wallet: `models/Transaction.js`, `GET /api/wallet`, `/history`, `/packages`, `/topup`
- Earnings: `models/Earning.js` — diamonds → points → withdrawal request,
  shown in `wallet_screen.dart` with a progress-to-minimum bar

---

## Socket.io event reference

<details>
<summary>Client → server</summary>

| Event | Payload | Ack |
|-------|---------|-----|
| `room:join` | `{roomId}` | `{ok, room, role, seatIndex, isMuted, rtc}` |
| `room:leave` | `{reason}` | – |
| `seat:raise_hand` / `seat:lower_hand` | – | `{ok}` |
| `seat:approve` / `seat:decline` | `{userId?}` | `{ok}` |
| `seat:invite` | `{userId, seatIndex?}` | `{ok}` |
| `seat:leave` / `seat:move` | `{userId, toIndex}` | `{ok}` |
| `room:moderate` | `{action, userId, reason?}` | `{ok, action}` |
| `chat:send` | `{type, body, assetUrl?}` | `{ok, message}` |
| `gift:send` | `{giftId, quantity, receiverId?}` | `{ok, balance}` |
| `presence:sync` | `{speaking, level}` | – |

</details>

<details>
<summary>Server → client</summary>

`room:state`, `seat:updated`, `hand:queue`, `user:joined`, `user:left`,
`user:muted`, `user:kicked`, `room:kicked`, `voice:speaking`,
`chat:message`, `chat:deleted`, `chat:typing`, `gift:sent`, `gift:combo`,
`wallet:updated`, `earnings:updated`, `room:theme`, `user:entry_effect`,
`app:notification`, `app:error`

</details>

All names live in `backend/src/config/constants.js`.

---

## Swapping Agora → LiveKit

The client only talks to voice through `mobile/lib/services/agora_service.dart`.
Reimplement that class's public API (`join`, `leave`, `becomePublisher`,
`becomeAudience`, `setMuted`, `muteRemote`) with `livekit_client`, and replace
`backend/src/services/agoraToken.js` with LiveKit room access tokens. Nothing
else in the app changes.

---

## Security notes

- JWT is verified on **both** HTTP (`middleware/auth.requireAuth`) and the
  socket handshake (`authenticateSocket`).
- Wallet debits are conditional atomic updates — parallel gift sends cannot
  overdraw a balance.
- Host/moderator privileges are re-checked **server-side** on every
  moderation event; the UI hiding a button is cosmetic only.
- `.env` and generated platform secrets are git-ignored.
