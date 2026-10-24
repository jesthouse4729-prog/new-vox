'use strict';

const router = require('express').Router();
const { body } = require('express-validator');
const ctrl = require('../controllers/authController');
const { validate } = require('../middleware/error');
const { requireAuth } = require('../middleware/auth');

router.post(
  '/register',
  [
    body('username').isLength({ min: 3, max: 24 }).matches(/^[a-zA-Z0-9_]+$/).withMessage('3-24 chars, letters/numbers/underscore'),
    body('displayName').isLength({ min: 1, max: 32 }),
    body('password').optional().isLength({ min: 6 }).withMessage('Password must be at least 6 chars'),
    body('email').optional().isEmail().normalizeEmail(),
    body('phone').optional().matches(/^\+?[0-9\s-]{6,20}$/),
  ],
  validate,
  ctrl.register
);

router.post(
  '/login',
  [body('identifier').notEmpty(), body('password').notEmpty()],
  validate,
  ctrl.login
);

router.post('/guest', ctrl.guestLogin);
router.get('/me', requireAuth, ctrl.me);

module.exports = router;
