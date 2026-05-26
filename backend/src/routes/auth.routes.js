const router = require('express').Router();
const { googleSignIn, updateFcmToken, logout } = require('../controllers/auth.controller');
const { requireAuth } = require('../middleware/auth.middleware');

router.post('/google', googleSignIn);
router.post('/fcm-token', requireAuth, updateFcmToken);
router.post('/logout', requireAuth, logout);

module.exports = router;
