const User = require('../models/User');

/** GET /api/users — list all registered users except self (basic dir listing for the Home Screen) */
async function listUsers(req, res) {
  const users = await User.find({ _id: { $ne: req.userId } })
    .select('name email profilePicture isOnline lastSeen')
    .sort({ isOnline: -1, name: 1 })
    .lean();
  return res.json({ ok: true, users });
}

/** GET /api/users/me */
async function me(req, res) {
  return res.json({ ok: true, user: req.user });
}

module.exports = { listUsers, me };
