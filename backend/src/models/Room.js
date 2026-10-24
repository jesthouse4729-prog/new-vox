'use strict';

const mongoose = require('mongoose');
const { SEATS, ROOM_ROLE } = require('../config/constants');

const { Schema, model } = mongoose;

/** One of the 9 physical seats (index 0 = host). */
const seatSchema = new Schema(
  {
    index: { type: Number, required: true, min: 0, max: SEATS.SPEAKER_SEAT_COUNT - 1 },
    userId: { type: Schema.Types.ObjectId, ref: 'User', default: null },
    role: { type: String, enum: Object.values(ROOM_ROLE), default: ROOM_ROLE.AUDIENCE },
    isMuted: { type: Boolean, default: false },
    isLocked: { type: Boolean, default: false }, // host can lock a seat from the public
    joinedAt: { type: Date, default: null },
  },
  { _id: false }
);

const themeSchema = new Schema(
  {
    /** Built-in animated theme id, e.g. theme_lion, theme_ocean, theme_neon. */
    themeId: { type: String, default: 'theme_default' },
    /** Custom wallpaper image/url used when themeId === 'theme_custom'. */
    wallpaperUrl: { type: String, default: null },
    /** Colour tokens used by the Flutter UI for gradients/accents. */
    primaryColor: { type: String, default: '#6C5CE7' },
    accentColor: { type: String, default: '#00D2A0' },
    /** Lottie/Spine asset key for the animated background. */
    animationAsset: { type: String, default: null },
    musicBoxEnabled: { type: Boolean, default: false },
  },
  { _id: false }
);

const roomSchema = new Schema(
  {
    title: { type: String, required: true, trim: true, maxlength: 60 },
    description: { type: String, default: '', maxlength: 300 },
    coverUrl: { type: String, default: '' },
    topic: { type: String, default: 'General', maxlength: 40 },
    tags: [{ type: String, maxlength: 24 }],

    ownerId: { type: Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    moderatorIds: [{ type: Schema.Types.ObjectId, ref: 'User' }],

    /** Agora channel name == room id string. */
    agoraChannel: { type: String, unique: true, index: true },
    /** 1 = public lobby, 2 = social, 3 = private (invite only). */
    privacy: { type: Number, enum: [1, 2, 3], default: 1 },

    seats: { type: [seatSchema], default: () => [] },
    maxSeats: { type: Number, default: SEATS.SPEAKER_SEAT_COUNT },
    audienceCount: { type: Number, default: 0 },

    handQueue: [{ type: Schema.Types.ObjectId, ref: 'User' }], // raise-hand queue
    bannedUserIds: [{ type: Schema.Types.ObjectId, ref: 'User' }],

    theme: { type: themeSchema, default: () => ({}) },

    isLive: { type: Boolean, default: false, index: true },
    startedAt: { type: Date, default: null },
    endedAt: { type: Date, default: null },
    totalGiftsReceived: { type: Number, default: 0 },

    stats: {
      peakAudience: { type: Number, default: 0 },
      totalViews: { type: Number, default: 0 },
      giftValueCoins: { type: Number, default: 0 },
    },
  },
  { timestamps: true }
);

roomSchema.index({ isLive: 1, createdAt: -1 });
roomSchema.index({ ownerId: 1, isLive: -1 });

/** Build the default seat grid: host at 0, the rest empty. */
roomSchema.statics.buildDefaultSeats = function buildDefaultSeats(maxSeats, ownerId) {
  return Array.from({ length: maxSeats }, (_, index) => ({
    index,
    userId: index === SEATS.HOST_INDEX ? ownerId : null,
    role: index === SEATS.HOST_INDEX ? ROOM_ROLE.HOST : ROOM_ROLE.AUDIENCE,
    isMuted: false,
    isLocked: false,
    joinedAt: index === SEATS.HOST_INDEX ? new Date() : null,
  }));
};

/** Find the seat occupied by a user, or null. */
roomSchema.methods.findSeatByUser = function findSeatByUser(userId) {
  const id = userId.toString();
  return this.seats.find((s) => s.userId && s.userId.toString() === id) || null;
};

/** First free, unlocked seat index or -1. */
roomSchema.methods.findFreeSeat = function findFreeSeat() {
  const free = this.seats.find((s) => s.userId === null && !s.isLocked && s.index !== SEATS.HOST_INDEX);
  return free ? free.index : -1;
};

module.exports = model('Room', roomSchema);
