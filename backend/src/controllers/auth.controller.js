const { OAuth2Client } = require('google-auth-library');
const env = require('../config/env');
const User = require('../models/User');
const { signJwtForUser } = require('../middleware/auth.middleware');
const logger = require('../utils/logger');

const googleClient = new OAuth2Client(env.GOOGLE_CLIENT_ID);

/**
 * POST /api/auth/google
 * Body: { idToken, fcmToken? }
 *
 * Verifies the Google ID token, upserts the user, returns our JWT.
 */
async function googleSignIn(req, res) {
  try {
    const { idToken, fcmToken } = req.body || {};
    if (!idToken) return res.status(400).json({ ok: false, error: 'idToken required' });

    const ticket = await googleClient.verifyIdToken({
      idToken,
      audience: env.GOOGLE_CLIENT_ID,
    });
    const payload = ticket.getPayload();
    if (!payload || !payload.sub) {
      return res.status(401).json({ ok: false, error: 'Invalid Google token' });
    }

    const update = {
      googleId: payload.sub,
      name: payload.name || payload.email,
      email: payload.email,
      profilePicture: payload.picture || '',
    };
    if (fcmToken) update.fcmToken = fcmToken;

    const user = await User.findOneAndUpdate(
      { googleId: payload.sub },
      { $set: update },
      { new: true, upsert: true, setDefaultsOnInsert: true }
    );

    const token = signJwtForUser(user);
    return res.json({ ok: true, token, user: user.toClientJSON() });
  } catch (err) {
    logger.error(`[auth] googleSignIn failed: ${err.message}`);
    return res.status(401).json({ ok: false, error: 'Authentication failed' });
  }
}

/** POST /api/auth/fcm-token — update FCM token after login (or token refresh) */
async function updateFcmToken(req, res) {
  const { fcmToken } = req.body || {};
  if (!fcmToken) return res.status(400).json({ ok: false, error: 'fcmToken required' });
  await User.findByIdAndUpdate(req.userId, { $set: { fcmToken } });
  return res.json({ ok: true });
}

/** POST /api/auth/logout — clear FCM + mark offline */
async function logout(req, res) {
  await User.findByIdAndUpdate(req.userId, {
    $set: { fcmToken: null, isOnline: false, lastSeen: new Date(), socketId: null },
  });
  return res.json({ ok: true });
}

module.exports = { googleSignIn, updateFcmToken, logout };
