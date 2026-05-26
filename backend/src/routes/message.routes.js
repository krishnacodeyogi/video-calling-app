const router = require('express').Router();
const { getHistory, markRead } = require('../controllers/message.controller');
const { requireAuth } = require('../middleware/auth.middleware');

router.use(requireAuth);
router.get('/:peerId', getHistory);
router.post('/:peerId/read', markRead);

module.exports = router;
