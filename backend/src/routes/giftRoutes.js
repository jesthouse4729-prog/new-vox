'use strict';

const router = require('express').Router();
const ctrl = require('../controllers/giftController');
const { requireAuth } = require('../middleware/auth');

router.use(requireAuth);
router.get('/', ctrl.listGifts);
router.get('/history', ctrl.giftHistory);

module.exports = router;
