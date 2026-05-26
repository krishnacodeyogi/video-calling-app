const path = require('path');
const fs = require('fs');
const admin = require('firebase-admin');
const env = require('../config/env');
const logger = require('../utils/logger');

let initialized = false;

function init() {
  if (initialized) return;
  const svcPath = path.resolve(process.cwd(), env.FIREBASE_SERVICE_ACCOUNT_PATH);
  if (!fs.existsSync(svcPath)) {
    logger.warn(`[fcm] service account not found at ${svcPath} — push disabled`);
    return;
  }
  // eslint-disable-next-line global-require, import/no-dynamic-require
  const serviceAccount = require(svcPath);
  admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
  initialized = true;
  logger.info('[fcm] Firebase Admin initialized');
}

/**
 * Send a high-priority DATA-only push so flutter_callkit_incoming can render
 * the full-screen incoming-call UI even when the app is killed.
 *
 * NOTE: data-only (no `notification` block) so Android FCM routes it to the
 * background isolate / data handler — required for full-screen ringer.
 */
async function sendIncomingCallPush({ toToken, caller, roomId, callType = 'video' }) {
  if (!initialized) init();
  if (!initialized || !toToken) return null;

  const message = {
    token: toToken,
    data: {
      type: 'INCOMING_CALL',
      callType,
      roomId,
      callerId: String(caller._id),
      callerName: caller.name || 'Unknown',
      callerAvatar: caller.profilePicture || '',
      // Used by client to discard stale rings
      sentAt: String(Date.now()),
    },
    android: {
      priority: 'high',
      ttl: 30 * 1000, // 30s — calls are time-critical
    },
    apns: {
      headers: { 'apns-priority': '10', 'apns-push-type': 'voip' },
    },
  };

  try {
    const res = await admin.messaging().send(message);
    logger.info(`[fcm] incoming-call push sent: ${res}`);
    return res;
  } catch (err) {
    logger.error(`[fcm] send failed: ${err.message}`);
    return null;
  }
}

module.exports = { init, sendIncomingCallPush };
