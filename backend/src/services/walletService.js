'use strict';

const mongoose = require('mongoose');
const User = require('../models/User');
const Transaction = require('../models/Transaction');
const Earning = require('../models/Earning');
const env = require('../config/env');

class InsufficientBalanceError extends Error {
  constructor(need, have) {
    super(`Insufficient balance: need ${need}, have ${have}`);
    this.name = 'InsufficientBalanceError';
    this.code = 'INSUFFICIENT_BALANCE';
    this.need = need;
    this.have = have;
  }
}

/**
 * Atomic, idempotent debit. Uses a conditional update so two parallel gift
 * events can never overdraw the wallet.
 * @returns {Promise<{userId:string,balance:number}>}
 */
async function debitCoins({ userId, amount, refType = null, refId = null, description = '', meta = {} }) {
  if (!Number.isInteger(amount) || amount <= 0) throw new Error('amount must be a positive integer');

  const user = await User.findOneAndUpdate(
    { _id: userId, 'wallet.coins': { $gte: amount } },
    { $inc: { 'wallet.coins': -amount, 'wallet.totalSpent': amount } },
    { new: true }
  );

  if (!user) {
    const current = await User.findById(userId).select('wallet.coins');
    throw new InsufficientBalanceError(amount, current ? current.wallet.coins : 0);
  }

  await Transaction.create({
    userId,
    type: 'gift_sent',
    amount: -amount,
    balanceAfter: user.wallet.coins,
    refType,
    refId,
    description,
    meta,
  });

  return { userId: userId.toString(), balance: user.wallet.coins };
}

/** Atomic credit (gift received, refund, admin adjustment). */
async function creditCoins({ userId, amount, type = 'gift_received', refType = null, refId = null, description = '', meta = {} }) {
  if (!Number.isInteger(amount) || amount <= 0) throw new Error('amount must be a positive integer');

  const user = await User.findByIdAndUpdate(
    userId,
    { $inc: { 'wallet.coins': amount } },
    { new: true }
  );
  if (!user) throw new Error('user not found');

  await Transaction.create({
    userId,
    type,
    amount,
    balanceAfter: user.wallet.coins,
    refType,
    refId,
    description,
    meta,
  });

  return { userId: userId.toString(), balance: user.wallet.coins };
}

/** Top-up after a verified payment (purchase history row included). */
async function topUpCoins({ userId, amount, paymentReference, packageId }) {
  const result = await creditCoins({
    userId,
    amount,
    type: 'topup',
    refType: 'topup',
    refId: packageId,
    description: `Purchased ${amount} coins`,
    meta: { packageId },
    paymentReference,
  });
  await User.findByIdAndUpdate(userId, { $inc: { 'wallet.totalPurchased': amount } });
  return result;
}

/**
 * Award diamonds to a receiver and convert them into host points.
 * Diamonds stay in `wallet.diamonds`; points feed the withdrawal system.
 */
async function awardGiftValue({ receiverId, diamonds, roomId, giftEventId, description }) {
  const [user] = await Promise.all([
    User.findByIdAndUpdate(
      receiverId,
      {
        $inc: {
          'wallet.diamonds': diamonds,
          'earnings.diamondsEarned': diamonds,
          'earnings.points': diamonds,
          'stats.giftsReceived': 1,
        },
      },
      { new: true }
    ),
    Earning.create({
      hostId: receiverId,
      points: diamonds,
      diamonds,
      sourceType: 'gift',
      sourceId: giftEventId,
      roomId,
      description,
    }),
  ]);

  if (!user) throw new Error('receiver not found');
  return {
    userId: receiverId.toString(),
    diamonds: user.wallet.diamonds,
    points: user.earnings.points,
  };
}

/**
 * Host converts accumulated points into a withdrawal request.
 * Points are locked (moved to pending) until an admin approves.
 */
async function requestWithdrawal({ hostId, points, method, accountDetails }) {
  if (!Number.isInteger(points) || points < env.withdrawMinimumPoints) {
    const err = new Error(`Minimum withdrawal is ${env.withdrawMinimumPoints} points`);
    err.code = 'WITHDRAW_MINIMUM';
    throw err;
  }

  const user = await User.findOneAndUpdate(
    { _id: hostId, 'earnings.points': { $gte: points } },
    { $inc: { 'earnings.points': -points, 'earnings.pendingPoints': points } },
    { new: true }
  );

  if (!user) {
    const err = new Error('Not enough points');
    err.code = 'INSUFFICIENT_POINTS';
    throw err;
  }

  const Withdrawal = Earning.Withdrawal;
  const withdrawal = await Withdrawal.create({
    hostId,
    points,
    amountUsd: Number((points / env.coinsPerPoint).toFixed(2)),
    method,
    accountDetails,
  });

  return {
    withdrawal,
    balance: { points: user.earnings.points, pending: user.earnings.pendingPoints },
  };
}

module.exports = {
  InsufficientBalanceError,
  debitCoins,
  creditCoins,
  topUpCoins,
  awardGiftValue,
  requestWithdrawal,
};
