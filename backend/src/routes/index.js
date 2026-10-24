'use strict';

const router = require('express').Router();

router.use('/auth', require('./authRoutes'));
router.use('/rooms', require('./roomRoutes'));
router.use('/wallet', require('./walletRoutes'));
router.use('/gifts', require('./giftRoutes'));
router.use('/users', require('./userRoutes'));

router.get('/health', (req, res) => res.json({ ok: true, uptime: process.uptime(), ts: Date.now() }));

module.exports = router;
