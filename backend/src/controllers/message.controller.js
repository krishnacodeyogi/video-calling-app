const Message = require('../models/Message');
const { buildRoomId } = require('../utils/roomId');

/**
 * GET /api/messages/:peerId?cursor=<ISO date>&limit=20
 *
 * Cursor-based pagination: client passes the createdAt of the OLDEST message
 * currently rendered; we return the 20 messages older than that, newest first.
 * No cursor → return the newest 20 (initial load).
 */
async function getHistory(req, res) {
  const peerId = req.params.peerId;
  const limit = Math.min(parseInt(req.query.limit, 10) || 20, 50);
  const cursor = req.query.cursor ? new Date(req.query.cursor) : null;

  const roomId = buildRoomId(req.userId, peerId);
  const query = { roomId };
  if (cursor && !Number.isNaN(cursor.getTime())) {
    query.createdAt = { $lt: cursor };
  }

  const messages = await Message.find(query)
    .sort({ createdAt: -1 })
    .limit(limit)
    .lean();

  // Returned newest-first; client reverses for chronological display
  const nextCursor = messages.length === limit ? messages[messages.length - 1].createdAt : null;

  return res.json({ ok: true, roomId, messages, nextCursor });
}

/** POST /api/messages/:peerId/read — mark all messages from peer as read */
async function markRead(req, res) {
  const peerId = req.params.peerId;
  const roomId = buildRoomId(req.userId, peerId);
  await Message.updateMany(
    { roomId, sender: peerId, receiver: req.userId, read: false },
    { $set: { read: true, readAt: new Date() } }
  );
  return res.json({ ok: true });
}

module.exports = { getHistory, markRead };
