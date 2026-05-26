const router = require('express').Router();
const { listUsers, me } = require('../controllers/user.controller');
const { requireAuth } = require('../middleware/auth.middleware');

router.use(requireAuth);
router.get('/', listUsers);
router.get('/me', me);

module.exports = router;
