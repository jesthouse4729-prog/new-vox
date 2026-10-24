'use strict';

const mongoose = require('mongoose');

const { Schema, model } = mongoose;

const TRANSACTION_TYPES = ['topup', 'gift_sent', 'gift_received', 'withdrawal', 'refund', 'adjustment'];

/**
 * Append-only coin ledger. Every balance change writes a row so the wallet
 * can never drift out of sync (and purchase history comes free).
 */
const transactionSchema = new Schema(
  {
    userId: { type: Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    type: { type: String, enum: TRANSACTION_TYPES, required: true, index: true },
    /** Positive = credit, negative = debit. In COINS. */
    amount: { type: Number, required: true },
    balanceAfter: { type: Number, required: true },
    /** What caused it. */
    refType: { type: String, default: null }, // 'gift' | 'room' | 'topup'
    refId: { type: String, default: null },
    description: { type: String, default: '' },
    meta: { type: Schema.Types.Mixed, default: {} },
    /** Gateway reference for real money top-ups. */
    paymentReference: { type: String, default: null, index: true },
    status: { type: String, enum: ['pending', 'completed', 'failed'], default: 'completed' },
  },
  { timestamps: true }
);

transactionSchema.index({ userId: 1, createdAt: -1 });

module.exports = model('Transaction', transactionSchema);
module.exports.TRANSACTION_TYPES = TRANSACTION_TYPES;
