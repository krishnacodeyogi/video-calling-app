# VidCall Backend — Node.js + Socket.io + MongoDB

Custom signaling + chat backend for the Flutter video-calling app.
**No third-party video SDKs** — only your own server + Coturn STUN/TURN.

---

## 1. Architecture at a glance

```
        ┌────────────────────────┐
        │  Flutter app (Android) │
        │  - flutter_webrtc      │
        │  - socket_io_client    │
        │  - flutter_callkit_*   │
        └─────────┬──────────────┘
       Socket.io │ FCM data-push (incoming call)
                 │
        ┌────────▼───────────────────┐
        │  Node.js (Express + IO)    │
        │  - REST  /api/auth /users  │
        │          /messages         │
        │  - Socket.io signaling     │
        │  - Mongoose models         │
        │  - Firebase Admin (FCM)    │
        └────────┬───────────────────┘
                 │
            MongoDB                Coturn (own VM)
                                   stun:3478 / turn:3478 / turns:5349
```

The server **never touches media**. It only relays SDP + ICE.
Media flows peer-to-peer (or via TURN relay when peers are behind symmetric NAT).

---

## 2. Folder structure

```
backend/
├── package.json
├── .env.example
└── src/
    ├── server.js                # http + socket.io bootstrap
    ├── app.js                   # express wiring
    ├── config/
    │   ├── env.js               # env validation
    │   └── db.js                # mongoose connect
    ├── models/
    │   ├── User.js
    │   └── Message.js
    ├── middleware/
    │   └── auth.middleware.js   # JWT + socket auth
    ├── controllers/
    │   ├── auth.controller.js   # Google ID-token verify → JWT
    │   ├── user.controller.js
    │   └── message.controller.js
    ├── routes/
    │   ├── auth.routes.js
    │   ├── user.routes.js
    │   └── message.routes.js
    ├── socket/
    │   └── socketManager.js     # chat + WebRTC signaling
    ├── services/
    │   └── fcm.service.js       # full-screen-call push
    └── utils/
        ├── logger.js
        └── roomId.js
```

---

## 3. Setup

```bash
cd backend
cp .env.example .env             # fill in values
npm install
npm run dev                      # starts on :5000
```

Required env vars:

| Key | Notes |
|---|---|
| `MONGO_URI` | e.g. `mongodb://127.0.0.1:27017/vidcall` |
| `JWT_SECRET` | 64+ random chars |
| `GOOGLE_CLIENT_ID` | The **Web** OAuth client id from Google Cloud Console (also accepted by Android client) |
| `FIREBASE_SERVICE_ACCOUNT_PATH` | Path to your Firebase service-account JSON |
| `TURN_URL` / `TURN_USERNAME` / `TURN_PASSWORD` | Consumed by Flutter; kept here for reference |

---

## 4. REST API

| Method | Path | Auth | Purpose |
|---|---|---|---|
| `POST` | `/api/auth/google` | – | Verify Google `idToken`, return our JWT + user |
| `POST` | `/api/auth/fcm-token` | JWT | Update FCM device token |
| `POST` | `/api/auth/logout` | JWT | Clear FCM + mark offline |
| `GET`  | `/api/users` | JWT | All users (for Home list) |
| `GET`  | `/api/users/me` | JWT | Current user |
| `GET`  | `/api/messages/:peerId?cursor=&limit=20` | JWT | Cursor-paginated history |
| `POST` | `/api/messages/:peerId/read` | JWT | Mark all peer→me as read |

---

## 5. Socket.io contract

**Handshake:** `io(url, { auth: { token: <jwt> } })`

### Chat events
| Direction | Event | Payload |
|---|---|---|
| C→S | `send_message` | `{ to, body, clientMsgId }` (ack returns saved message) |
| S→C | `receive_message` | `{ _id, roomId, sender, receiver, body, createdAt }` |
| C→S | `typing` | `{ to, isTyping }` |
| S→C | `typing` | `{ from, isTyping }` |
| C→S | `message_read` | `{ peerId }` |
| S→C | `message_read` | `{ by, roomId }` |
| S→C | `presence:update` | `{ userId, isOnline }` |

### WebRTC signaling
| Direction | Event | Payload |
|---|---|---|
| C→S | `video_call_initiate` | `{ to, callType }` |
| S→C | `incoming_call` | `{ from, callerInfo, roomId, callType }` |
| C→S | `video_call_accepted` | `{ to, roomId }` |
| S→C | `video_call_accepted` | `{ from, roomId }` |
| C→S | `video_call_rejected` | `{ to, roomId, reason }` |
| C→S | `video_call_ended` | `{ to, roomId }` |
| C→S | `sdp_exchange` | `{ to, sdp }` |
| C→S | `ice_candidate` | `{ to, candidate }` |

**Why also FCM?** Socket events only reach a connected (foreground) app.
For a backgrounded or killed callee, the server also sends a high-priority
**data-only** FCM message. The Flutter side hands it to
`flutter_callkit_incoming` which renders the full-screen WhatsApp-style ringer.

---

## 6. MongoDB schemas (summary)

**User**: `googleId`, `name`, `email`, `profilePicture`, `fcmToken`, `isOnline`, `lastSeen`, `socketId`.

**Message**: `roomId` (deterministic `min(a,b)_max(a,b)`), `sender`, `receiver`, `body`, `delivered`, `read`, `readAt`, `clientMsgId`. Compound index on `(roomId, createdAt desc)` for fast history pagination.

---

## 7. Coturn (your own STUN/TURN)

Install on a small public-IP VM (Ubuntu 22.04):

```bash
sudo apt update && sudo apt install -y coturn
sudo sed -i 's/#TURNSERVER_ENABLED=1/TURNSERVER_ENABLED=1/' /etc/default/coturn
```

`/etc/turnserver.conf` (minimum viable, replace placeholders):

```conf
listening-port=3478
tls-listening-port=5349
fingerprint
lt-cred-mech
realm=turn.yourdomain.com
server-name=turn.yourdomain.com
user=vidcalluser:replace_with_strong_password
external-ip=YOUR_PUBLIC_IP
min-port=49152
max-port=65535
no-multicast-peers
no-cli
cert=/etc/letsencrypt/live/turn.yourdomain.com/fullchain.pem
pkey=/etc/letsencrypt/live/turn.yourdomain.com/privkey.pem
log-file=/var/log/turnserver.log
verbose
```

Open firewall: `3478/tcp+udp`, `5349/tcp`, and the relay range `49152-65535/udp`.

```bash
sudo systemctl enable --now coturn
```

Test from any laptop:
```
trickle-ice → https://webrtc.github.io/samples/src/content/peerconnection/trickle-ice/
add turn:turn.yourdomain.com:3478 with user/pass → expect "relay" candidate ✅
```

The Flutter side will use:
```dart
final iceServers = {
  'iceServers': [
    {'urls': 'stun:stun.l.google.com:19302'},
    {
      'urls': 'turn:turn.yourdomain.com:3478',
      'username': 'vidcalluser',
      'credential': 'replace_with_strong_password',
    },
  ],
};
```

> **Production hardening:** rotate TURN credentials per-call using time-limited
> credentials (HMAC-SHA1 over `username = "<expiry-timestamp>:<userid>"`).
> We'll add a `/api/turn-credentials` endpoint in Phase 3.

---

## 8. What comes next

- **Phase 2:** Flutter app — folder structure, WebRTC service, Socket service, UI screens.
- **Phase 3:** Time-limited TURN credentials, group calls (SFU), recording, e2e perfect-forward-secrecy.
