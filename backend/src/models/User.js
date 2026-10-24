'use strict';

const mongoose = require('mongoose');
const env = require('../config/env');

const { Schema, model } = mongoose;

/** Embedded wallet: single source of truth for spendable currency. */
const walletSchema = new Schema(
  {
    coins: { type: Number, default: env.startingCoins, min: 0 },
    diamonds: { type: Number, default: 0, min: 0 }, // received from gifts
    totalPurchased: { type: Number, default: 0, min: 0 },
    totalSpent: { type: Number, default: 0, min: 0 },
  },
  { _id: false }
);

/** Host earnings: diamonds -> points -> withdrawal. */
const earningsSchema = new Schema(
  {
    points: { type: Number, default: 0, min: 0 },
    diamondsEarned: { type: Number, default: 0, min: 0 },
    lifetimePointsWithdrawn: { type: Number, default: 0, min: 0 },
    pendingPoints: { type: Number, default: 0, min: 0 },
  },
  { _id: false }
);

const customizationSchema = new Schema(
  {
    avatarFrameId: { type: String, default: 'frame_none' },
    entryEffectId: { type: String, default: 'effect_none' },
    customWallpaperUrl: { type: String, default: null },
    bio: { type: String, default: '', maxlength: 160 },
    badges: [{ type: String }],
  },
  { _id: false }
);

const userSchema = new Schema(
  {
    // Auth -------------------------------------------------
    phone: { type: String, unique: true, sparse: true, index: true },
    email: { type: String, unique: true, sparse: true, lowercase: true, trim: true },
    passwordHash: { type: String, select: false },

    // Profile ----------------------------------------------
    username: { type: String, required: true, unique: true, trim: true, minlength: 3, maxlength: 24 },
    displayName: { type: String, required: true, trim: true, maxlength: 32 },
    avatarUrl: { type: String, default: '' },
    gender: { type: String, enum: ['male', 'female', 'other', 'hidden'], default: 'hidden' },
    country: { type: String, default: '' },

    // Monetisation -----------------------------------------
    wallet: { type: walletSchema, default: () => ({}) },
    earnings: { type: earningsSchema, default: () => ({}) },

    // Cosmetics --------------------------------------------
    customization: { type: customizationSchema, default: () => ({}) },

    // Stats -------------------------------------------------
    stats: {
      followers: { type: Number, default: 0 },
      following: { type: Number, default: 0 },
      roomsHosted: { type: Number, default: 0 },
      giftsReceived: { type: Number, default: 0 },
      level: { type: Number, default: 1 },
      exp: { type: Number, default: 0 },
    },

    // Moderation -------------------------------------------
    isBanned: { type: Boolean, default: false },
    banReason: { type: String, default: null },
    blockedUserIds: [{ type: Schema.Types.ObjectId, ref: 'User' }],
  },
  { timestamps: true, toJSON: { virtuals: true } }
);

userSchema.index({ 'earnings.points': -1 });
userSchema.index({ createdAt: -1 });

/** Never leak the password hash through normal queries. */
userSchema.pre('findOne', function hide(next) {
  this.select('-passwordHash');
  next();
});

userSchema.methods.publicProfile = function publicProfile() {
  return {
    id: this._id.toString(),
    username: this.username,
    displayName: this.displayName,
    avatarUrl: this.avatarUrl,
    gender: this.gender,
    level: this.stats.level,
    avatarFrameId: this.customization.avatarFrameId,
    entryEffectId: this.customization.entryEffectId,
    badges: this.customization.badges,
    // Public "flex" stats. Coins are private and never leave the owner.
    diamonds: this.wallet.diamonds,
    points: this.earnings.points,
  };
};

module.exports = model('User', userSchema);
