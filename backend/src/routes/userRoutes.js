'use strict';

const router = require('express').Router();
const { body } = require('express-validator');
const User = require('../models/User');
const { asyncHandler, validate } = require('../middleware/error');
const { requireAuth } = require('../middleware/auth');

router.use(requireAuth);

/** GET /api/users/:id — public profile. */
router.get(
  '/:id',
  asyncHandler(async (req, res) => {
    const user = await User.findById(req.params.id);
    if (!user) return res.status(404).json({ error: 'not_found', message: 'User not found' });

    res.json({
      user: {
        ...user.publicProfile(),
        stats: user.stats,
        diamonds: user.wallet.diamonds,
        gender: user.gender,
      },
    });
  })
);

/**
 * POST /api/users/me/customization
 * Persist avatar frame + entry effect (Step 4 cosmetics).
 */
router.post(
  '/me/customization',
  [
    body('avatarFrameId').optional().isString().isLength({ max: 40 }),
    body('entryEffectId').optional().isString().isLength({ max: 40 }),
    body('customWallpaperUrl').optional().isURL().withMessage('Must be a valid URL'),
    body('bio').optional().isLength({ max: 160 }),
  ],
  validate,
  asyncHandler(async (req, res) => {
    const allowed = ['avatarFrameId', 'entryEffectId', 'customWallpaperUrl', 'bio'];
    const set = {};
    for (const key of allowed) {
      if (req.body[key] !== undefined) set[`customization.${key}`] = req.body[key];
    }
    if (Object.keys(set).length === 0) {
      return res.status(400).json({ error: 'empty_update', message: 'Nothing to update' });
    }

    const user = await User.findByIdAndUpdate(req.user._id, { $set: set }, { new: true, runValidators: true });
    res.json({ ok: true, customization: user.customization });
  })
);

/** PATCH /api/users/me — display name / avatar / gender. */
router.patch(
  '/me',
  [
    body('displayName').optional().isLength({ min: 1, max: 32 }),
    body('avatarUrl').optional().isURL(),
    body('gender').optional().isIn(['male', 'female', 'other', 'hidden']),
  ],
  validate,
  asyncHandler(async (req, res) => {
    const allowed = ['displayName', 'avatarUrl', 'gender', 'country'];
    const set = {};
    for (const key of allowed) {
      if (req.body[key] !== undefined) set[key] = req.body[key];
    }
    const user = await User.findByIdAndUpdate(req.user._id, { $set: set }, { new: true, runValidators: true });
    res.json({ ok: true, user: user.publicProfile() });
  })
);

module.exports = router;
