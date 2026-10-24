'use strict';

const mongoose = require('mongoose');

const { Schema, model } = mongoose;

/**
 * Virtual gift catalogue. Seeded once (npm run seed).
 * `animationAsset` maps to a Lottie/Flare asset bundled in the Flutter app.
 */
const giftSchema = new Schema(
  {
    giftId: { type: String, required: true, unique: true, index: true }, // gift_lion
    name: { type: String, required: true, maxlength: 24 },
    emoji: { type: String, default: '🎁' },
    coinPrice: { type: Number, required: true, min: 1 },
    /** Multiplier applied to the receiver's diamonds. */
    diamondValue: { type: Number, default: 1 },
    /** 0..1 share of the coin price the receiver's wallet keeps. */
    hostSharePercent: { type: Number, default: 0.5, min: 0, max: 1 },
    rarity: { type: String, enum: ['common', 'rare', 'epic', 'legendary'], default: 'common' },
    animationAsset: { type: String, default: null }, // assets/lottie/gift_lion.json
    soundAsset: { type: String, default: null },
    animationLayer: { type: String, enum: ['overlay', 'fullscreen', 'banner'], default: 'overlay' },
    sortOrder: { type: Number, default: 0 },
    isActive: { type: Boolean, default: true },
  },
  { timestamps: true }
);

module.exports = model('Gift', giftSchema);
