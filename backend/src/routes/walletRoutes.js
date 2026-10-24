'use strict';

const router = require('express').Router();
const { body } = require('express-validator');
const ctrl = require('../controllers/walletController');
const { validate } = require('../middleware/error');
const { requireAuth } = require('../middleware/auth');

router.use(requireAuth);

router.get('/', ctrl.getWallet);
router.get('/history', ctrl.getHistory);
router.get('/packages', ctrl.getPackages);
router.post('/topup', [body('packageId').notEmpty()], validate, ctrl.topUp);
router.get('/earnings', ctrl.getEarnings);
router.post(
  '/withdraw',
  [body('points').isInt({ min: 1 }), body('method').optional().isIn(['bank', 'paypal', 'upi', 'crypto'])],
  validate,
  ctrl.withdraw
);

module.exports = router;
