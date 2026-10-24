'use strict';

const mongoose = require('mongoose');

const { Schema, model } = mongoose;

/** A sent gift (history + combo tracking + auditing). */
const giftEventSchema = new Schema(
  {
    roomId: { type: Schema.Types.ObjectId, ref: 'Room', required: true, index: true },
    senderId: { type: Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    receiverId: { type: Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    giftId: { type: String, required: true },
    giftName: { type: String, default: '' },
    quantity: { type: Number, default: 1, min: 1, max: 99 },
    coinPrice: { type: Number, required: true }, // unit price at time of purchase
    totalCoins: { type: Number, required: true },
    diamondsAwarded: { type: Number, default: 0 },
    pointsAwarded: { type: Number, default: 0 },
    comboKey: { type: String, default: null, index: true },
  },
  { timestamps: true }
);

giftEventSchema.index({ createdAt: -1 });
giftEventSchema.index({ receiverId: 1, createdAt: -1 });

module.exports = model('GiftEvent', giftEventSchema);
