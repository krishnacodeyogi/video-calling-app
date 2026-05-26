# VidCall — Flutter App

Custom 1-to-1 chat + WebRTC video calling client. **Feature-first + light
clean layers** with **Provider + ChangeNotifier**. Talks to the Node.js
backend in `../backend`.

---

## 1. Folder structure

```
flutter_app/
├── pubspec.yaml
├── android/app/src/main/AndroidManifest.xml      # all required permissions
└── lib/
    ├── main.dart                                 # bootstrap + DI roots
    ├── app.dart                                  # MaterialApp + routes + AuthGate
    ├── core/
    │   ├── config/
    │   │   ├── app_config.dart                   # API/socket URL, TURN creds
    │   │   └── ice_servers.dart                  # passed to RTCPeerConnection
    │   ├── theme/                                # colors, theme
    │   ├── network/                              # api client, endpoints
    │   ├── storage/                              # secure storage for JWT
    │   ├── utils/                                # room_id, date_format, logger
    │   └── widgets/                              # shared UI (avatar, …)
    ├── services/                                 # global singletons
    │   ├── socket_service.dart                   # JWT handshake + typed streams
    │   ├── webrtc_service.dart                   # PC lifecycle, offer/answer/ICE
    │   ├── call_service.dart                     # flutter_callkit_incoming glue
    │   └── fcm_service.dart                      # foreground + background handler
    └── features/
        ├── auth/{data, presentation}             # Google Sign-In → JWT
        ├── home/{data, presentation}             # user list w/ online indicator
        ├── chat/{data, presentation}             # cursor-paginated 1-to-1 chat
        └── call/presentation                     # video call + incoming UI
```

---

## 2. Prerequisites

- **Flutter** ≥ 3.22, Dart ≥ 3.3.
- **Backend** running and reachable (`../backend` — `npm run dev`).
- A **Google Cloud OAuth Web Client ID** (the same value as backend `GOOGLE_CLIENT_ID`).
- A **Firebase project** linked to your Android app — drop `google-services.json`
  into `android/app/`.
- **Coturn** server reachable (or use only STUN for first local tests).

---

## 3. Run

```bash
cd flutter_app
flutter pub get
flutter run \
  --dart-define=API_BASE_URL=http://10.0.2.2:5000 \
  --dart-define=SOCKET_URL=http://10.0.2.2:5000 \
  --dart-define=GOOGLE_SERVER_CLIENT_ID=YOUR_WEB_CLIENT_ID.apps.googleusercontent.com \
  --dart-define=TURN_URL=turn:turn.yourdomain.com:3478 \
  --dart-define=TURN_USERNAME=vidcalluser \
  --dart-define=TURN_PASSWORD=replace_with_strong_password
```

> `10.0.2.2` is the Android emulator alias for the host's `localhost`.
> On a physical device, use your machine's LAN IP (e.g. `http://192.168.1.10:5000`).

---

## 4. Android setup

Add at the top of `android/app/build.gradle`:
```gradle
apply plugin: 'com.google.gms.google-services'
```
And in `android/build.gradle` add the classpath:
```gradle
classpath 'com.google.gms:google-services:4.4.2'
```

The `AndroidManifest.xml` we shipped already includes:

- Camera / mic / Bluetooth permissions
- `POST_NOTIFICATIONS`, `USE_FULL_SCREEN_INTENT`, `SYSTEM_ALERT_WINDOW`
- `showWhenLocked` + `turnScreenOn` on `MainActivity` so the call can wake the device
- Foreground-service flags for microphone, camera, and phone call

Set `minSdkVersion 23` and `targetSdkVersion 34` in `android/app/build.gradle`.

---

## 5. Real-time architecture

```
                  ┌──────────────────────────────────────┐
                  │           VidCallApp (UI)            │
                  └───────┬──────────────────┬───────────┘
                          │                  │
                  ChangeNotifier        ChangeNotifier
                          │                  │
                ┌─────────▼──────┐  ┌────────▼────────┐
                │ HomeProvider   │  │ ChatProvider    │
                │ AuthProvider   │  │ CallProvider    │
                └─────────┬──────┘  └────────┬────────┘
                          │                  │
                  ┌───────▼──────────────────▼──────────┐
                  │              services/              │
                  │  SocketService  WebRtcService       │
                  │  CallService    FcmService          │
                  └─────────────────┬───────────────────┘
                                    │
                          Socket.io + FCM + WebRTC
                                    │
                          ───── Backend / Peer ─────
```

### Caller flow

1. User taps **video icon** → `CallProvider.startOutgoing()`.
2. `SocketService.initiateCall()` → backend → callee (socket + FCM).
3. `WebRtcService.startCall()` → `getUserMedia()` + `createOffer()` + `sendSdp`.
4. Navigator pushes `VideoCallScreen` immediately ("Ringing…").
5. Callee accepts → `video_call_accepted` arrives → SDP answer arrives → `setRemoteDescription`.
6. ICE candidates exchange both directions, `onConnectionState` reaches `connected`.

### Callee flow (any app state)

1. Backend sends `incoming_call` socket event (if foreground) and a high-priority
   data-only FCM push (works even when app killed).
2. `fcmBackgroundHandler` (top-level, registered in `main.dart`) hands the data
   to `CallService.showIncoming()` → system renders the **full-screen ringer** via
   `flutter_callkit_incoming`.
3. User taps **Accept** → `CallService` emits `actionCallAccept` →
   `CallProvider._handleCallkitAccepted` → `WebRtcService.prepareIncoming` →
   `socket.acceptCall` → SDP offer arrives → answer is built and sent.

---

## 6. Where to look first when debugging

| Symptom | First place to look |
|---|---|
| Sign-in fails | `auth_provider.dart` — confirm `GOOGLE_SERVER_CLIENT_ID` matches backend's `GOOGLE_CLIENT_ID` |
| Socket never connects | Check `--dart-define=SOCKET_URL` and JWT is valid; backend `[socket]` logs |
| No remote video | TURN unreachable → `ice_servers.dart`; verify via webrtc-internals or trickle-ICE test |
| Incoming ringer doesn't appear when app killed | FCM `type:'INCOMING_CALL'` data-only payload + `USE_FULL_SCREEN_INTENT` permission granted at runtime |
| Chat history scroll loses messages | `ChatProvider.loadOlder` — confirm `nextCursor` is being threaded |

---

## 7. What's deliberately NOT here yet

- iOS support (CallKit + PushKit + APNs).
- Group calls (would need an SFU on the backend).
- E2E media encryption (Insertable Streams / SFrame).
- Background message persistence when offline (would need a queue + push fan-out).
- TURN credentials rotation (Phase 3 backend endpoint).

These are deliberate — we stayed scoped to what your spec asked for.
