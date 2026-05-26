const jwt = require('jsonwebtoken');
const env = require('../config/env');
const User = require('../models/User');

/**
 * Express middleware: verifies `Authorization: Bearer <jwt>` and attaches req.user.
 */
async function requireAuth(req, res, next) {
  try {
    const header = req.headers.authorization || '';
    const token = header.startsWith('Bearer ') ? header.slice(7) : null;
    if (!token) return res.status(401).json({ ok: false, error: 'Missing token' });

    const decoded = jwt.verify(token, env.JWT_SECRET);
    const user = await User.findById(decoded.sub).lean();
    if (!user) return res.status(401).json({ ok: false, error: 'Invalid token' });

    req.user = user;
    req.userId = String(user._id);
    next();
  } catch (err) {
    return res.status(401).json({ ok: false, error: 'Token verification failed' });
  }
}

/**
 * Socket.io middleware variant — reads token from handshake.auth.token.
 */
function verifySocketToken(token) {
  if (!token) throw new Error('Missing socket token');
  return jwt.verify(token, env.JWT_SECRET);
}

function signJwtForUser(user) {
  return jwt.sign({ sub: String(user._id), email: user.email }, env.JWT_SECRET, {
    expiresIn: env.JWT_EXPIRES_IN,
  });
}

module.exports = { requireAuth, verifySocketToken, signJwtForUser };
