'use strict';

const mongoose = require('mongoose');

const { Schema, model } = mongoose;

/** Host payout ledger: diamonds -> points -> withdrawal requests. */
const earningSchema = new Schema(
  {
    hostId: { type: Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    /** Points added (gift diamonds converted 1:1 by default). */
    points: { type: Number, required: true },
    diamonds: { type: Number, required: true },
    sourceType: { type: String, enum: ['gift', 'room_bonus', 'adjustment'], default: 'gift' },
    sourceId: { type: Schema.Types.ObjectId, ref: 'GiftEvent', default: null },
    roomId: { type: Schema.Types.ObjectId, ref: 'Room', default: null },
    description: { type: String, default: '' },
  },
  { timestamps: true }
);

earningSchema.index({ hostId: 1, createdAt: -1 });

/** Withdrawal request made by a host. */
const withdrawalSchema = new Schema(
  {
    hostId: { type: Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    points: { type: Number, required: true, min: 1 },
    /** Fiat value approximation, e.g. 10000 points = $1. */
    amountUsd: { type: Number, default: 0 },
    method: { type: String, enum: ['bank', 'paypal', 'upi', 'crypto'], default: 'paypal' },
    accountDetails: { type: Schema.Types.Mixed, default: {} },
    status: { type: String, enum: ['pending', 'approved', 'rejected', 'paid'], default: 'pending' },
    note: { type: String, default: '' },
    processedAt: { type: Date, default: null },
  },
  { timestamps: true }
);

withdrawalSchema.index({ hostId: 1, createdAt: -1 });

module.exports = model('Earning', earningSchema);
module.exports.Withdrawal = model('Withdrawal', withdrawalSchema);
