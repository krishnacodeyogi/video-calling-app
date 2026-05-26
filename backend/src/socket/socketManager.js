const { Server } = require('socket.io');
const { verifySocketToken } = require('../middleware/auth.middleware');
const User = require('../models/User');
const Message = require('../models/Message');
const { buildRoomId } = require('../utils/roomId');
const { sendIncomingCallPush } = require('../services/fcm.service');
const logger = require('../utils/logger');

/**
 * In-memory presence map: userId -> socketId.
 * For a single-instance deployment this is fine. For horizontal scaling,
 * swap for the Socket.io Redis adapter + Redis-backed presence.
 */
const userSockets = new Map();

function getSocketIdForUser(userId) {
  return userSockets.get(String(userId)) || null;
}

function attachSocketServer(httpServer, corsOrigin) {
  const io = new Server(httpServer, {
    cors: { origin: corsOrigin, credentials: true },
    pingTimeout: 30000,
    pingInterval: 25000,
  });

  // ---- AUTH: JWT on handshake -----------------------------------------------
  io.use((socket, next) => {
    try {
      const token = socket.handshake.auth && socket.handshake.auth.token;
      const decoded = verifySocketToken(token);
      socket.userId = decoded.sub;
      next();
    } catch (err) {
      next(new Error('UNAUTHORIZED'));
    }
  });

  io.on('connection', async (socket) => {
    const { userId } = socket;
    logger.info(`[socket] connected uid=${userId} sid=${socket.id}`);

    // mark online + remember socket id
    userSockets.set(userId, socket.id);
    await User.findByIdAndUpdate(userId, {
      $set: { isOnline: true, socketId: socket.id, lastSeen: new Date() },
    });
    socket.broadcast.emit('presence:update', { userId, isOnline: true });

    // =========================================================================
    // CHAT
    // =========================================================================

    /**
     * Client emits: send_message { to, body, clientMsgId }
     * Server persists, ACKs sender, pushes to receiver.
     */
    socket.on('send_message', async (payload, ack) => {
      try {
        const { to, body, clientMsgId } = payload || {};
        if (!to || !body || typeof body !== 'string') {
          return ack && ack({ ok: false, error: 'Invalid payload' });
        }

        const roomId = buildRoomId(userId, to);
        const msg = await Message.create({
          roomId,
          sender: userId,
          receiver: to,
          body: body.trim(),
          clientMsgId: clientMsgId || null,
        });

        const wire = {
          _id: msg._id,
          roomId,
          sender: userId,
          receiver: to,
          body: msg.body,
          createdAt: msg.createdAt,
          clientMsgId: msg.clientMsgId,
          read: false,
        };

        // deliver to receiver if online
        const peerSid = getSocketIdForUser(to);
        if (peerSid) {
          io.to(peerSid).emit('receive_message', wire);
          msg.delivered = true;
          await msg.save();
        }

        return ack && ack({ ok: true, message: wire });
      } catch (err) {
        logger.error(`[socket] send_message error: ${err.message}`);
        return ack && ack({ ok: false, error: 'Server error' });
      }
    });

    /** Typing indicators */
    socket.on('typing', ({ to, isTyping }) => {
      const peerSid = getSocketIdForUser(to);
      if (peerSid) io.to(peerSid).emit('typing', { from: userId, isTyping: !!isTyping });
    });

    /** Receipts: client confirms it has rendered a message */
    socket.on('message_read', async ({ peerId }) => {
      if (!peerId) return;
      const roomId = buildRoomId(userId, peerId);
      await Message.updateMany(
        { roomId, sender: peerId, receiver: userId, read: false },
        { $set: { read: true, readAt: new Date() } }
      );
      const peerSid = getSocketIdForUser(peerId);
      if (peerSid) io.to(peerSid).emit('message_read', { by: userId, roomId });
    });

    // =========================================================================
    // WEBRTC SIGNALING
    // =========================================================================
    //
    // Flow:
    //   Caller  -> video_call_initiate { to, callType }
    //                Server -> Callee  : incoming_call { from, callerInfo, roomId }
    //                Server -> Caller  : call_ringing  { roomId } (or call_offline)
    //                Server also sends FCM data-push to wake the callee app
    //   Callee  -> video_call_accepted { to(=caller), roomId }
    //                Server -> Caller  : video_call_accepted { from, roomId }
    //   Caller  -> sdp_exchange { to, sdp(offer) }
    //                Server -> Callee
    //   Callee  -> sdp_exchange { to, sdp(answer) }
    //                Server -> Caller
    //   Either  -> ice_candidate { to, candidate }
    //                Server -> Peer
    //   Either  -> video_call_rejected | video_call_ended { to, roomId }
    //                Server -> Peer

    socket.on('video_call_initiate', async ({ to, callType = 'video' }, ack) => {
      try {
        if (!to) return ack && ack({ ok: false, error: 'to required' });
        const [caller, callee] = await Promise.all([
          User.findById(userId).lean(),
          User.findById(to).lean(),
        ]);
        if (!callee) return ack && ack({ ok: false, error: 'Callee not found' });

        const roomId = buildRoomId(userId, to);
        const peerSid = getSocketIdForUser(to);
        const callerInfo = {
          _id: caller._id,
          name: caller.name,
          profilePicture: caller.profilePicture,
        };

        if (peerSid) {
          io.to(peerSid).emit('incoming_call', { from: userId, callerInfo, roomId, callType });
        }

        // Always fire FCM as well — the in-app socket event delivers to a
        // foregrounded peer; the FCM data-push wakes a backgrounded/killed app
        // so flutter_callkit_incoming can render the full-screen ringer.
        if (callee.fcmToken) {
          await sendIncomingCallPush({
            toToken: callee.fcmToken,
            caller,
            roomId,
            callType,
          });
        }

        return ack && ack({ ok: true, roomId, ringingViaSocket: !!peerSid });
      } catch (err) {
        logger.error(`[socket] video_call_initiate error: ${err.message}`);
        return ack && ack({ ok: false, error: 'Server error' });
      }
    });

    socket.on('video_call_accepted', ({ to, roomId }) => {
      const peerSid = getSocketIdForUser(to);
      if (peerSid) io.to(peerSid).emit('video_call_accepted', { from: userId, roomId });
    });

    socket.on('video_call_rejected', ({ to, roomId, reason }) => {
      const peerSid = getSocketIdForUser(to);
      if (peerSid) {
        io.to(peerSid).emit('video_call_rejected', { from: userId, roomId, reason: reason || 'declined' });
      }
    });

    socket.on('video_call_ended', ({ to, roomId }) => {
      const peerSid = getSocketIdForUser(to);
      if (peerSid) io.to(peerSid).emit('video_call_ended', { from: userId, roomId });
    });

    socket.on('sdp_exchange', ({ to, sdp }) => {
      const peerSid = getSocketIdForUser(to);
      if (peerSid) io.to(peerSid).emit('sdp_exchange', { from: userId, sdp });
    });

    socket.on('ice_candidate', ({ to, candidate }) => {
      const peerSid = getSocketIdForUser(to);
      if (peerSid) io.to(peerSid).emit('ice_candidate', { from: userId, candidate });
    });

    // =========================================================================
    // DISCONNECT
    // =========================================================================
    socket.on('disconnect', async (reason) => {
      logger.info(`[socket] disconnect uid=${userId} reason=${reason}`);
      // Only clear presence if this is still the active socket for the user.
      // (Prevents a stale disconnect from a previous device clobbering a new login.)
      if (userSockets.get(userId) === socket.id) {
        userSockets.delete(userId);
        await User.findByIdAndUpdate(userId, {
          $set: { isOnline: false, socketId: null, lastSeen: new Date() },
        });
        socket.broadcast.emit('presence:update', { userId, isOnline: false });
      }
    });
  });

  return io;
}

module.exports = { attachSocketServer, getSocketIdForUser };
