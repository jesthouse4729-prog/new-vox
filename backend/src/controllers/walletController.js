'use strict';

const User = require('../models/User');
const Transaction = require('../models/Transaction');
const Earning = require('../models/Earning');
const { asyncHandler } = require('../middleware/error');
const { topUpCoins, requestWithdrawal } = require('../services/walletService');
const env = require('../config/env');
const { v4: uuidv4 } = require('uuid');

/** Curated coin bundles — prices in minor currency units (cents). */
const COIN_PACKAGES = [
  { packageId: 'pack_100', coins: 100, priceCents: 99, bonus: 0 },
  { packageId: 'pack_550', coins: 550, priceCents: 499, bonus: 50 },
  { packageId: 'pack_1200', coins: 1200, priceCents: 999, bonus: 200 },
  { packageId: 'pack_3300', coins: 3300, priceCents: 2499, bonus: 800 },
  { packageId: 'pack_6800', coins: 6800, priceCents: 4999, bonus: 1800 },
  { packageId: 'pack_15000', coins: 15000, priceCents: 9999, bonus: 5000 },
];

/** GET /api/wallet */
const getWallet = asyncHandler(async (req, res) => {
  const u = req.user;
  res.json({
    wallet: { coins: u.wallet.coins, diamonds: u.wallet.diamonds, totalPurchased: u.wallet.totalPurchased, totalSpent: u.wallet.totalSpent },
    earnings: u.earnings,
    rules: {
      coinsPerPoint: env.coinsPerPoint,
      withdrawMinimumPoints: env.withdrawMinimumPoints,
      diamondToPoints: 1,
    },
  });
});

/** GET /api/wallet/history?type=&limit=&cursor= — purchase & spend history. */
const getHistory = asyncHandler(async (req, res) => {
  const filter = { userId: req.user._id };
  if (req.query.type) filter.type = req.query.type;
  if (req.query.cursor) filter._id = { $lt: req.query.cursor };

  const docs = await Transaction.find(filter)
    .sort({ createdAt: -1 })
    .limit(Math.min(parseInt(req.query.limit, 10) || 30, 100));

  res.json({
    history: docs.map((t) => ({
      id: t._id.toString(),
      type: t.type,
      amount: t.amount,
      balanceAfter: t.balanceAfter,
      description: t.description,
      status: t.status,
      createdAt: t.createdAt,
    })),
    nextCursor: docs.length ? docs[docs.length - 1]._id.toString() : null,
  });
});

/** GET /api/wallet/packages */
const getPackages = asyncHandler(async (req, res) => res.json({ packages: COIN_PACKAGES }));

/**
 * POST /api/wallet/topup { packageId, paymentReference }
 * In production this is called by your payment webhook after signature
 * verification; kept explicit here so it is easy to swap in Stripe/Razorpay.
 */
const topUp = asyncHandler(async (req, res) => {
  const pack = COIN_PACKAGES.find((p) => p.packageId === req.body.packageId);
  if (!pack) return res.status(404).json({ error: 'not_found', message: 'Package not found' });

  const reference = req.body.paymentReference || `tx_${uuidv4()}`;
  const total = pack.coins + pack.bonus;

  const result = await topUpCoins({
    userId: req.user._id,
    amount: total,
    paymentReference: reference,
    packageId: pack.packageId,
  });

  res.status(201).json({
    ok: true,
    credited: total,
    balance: result.balance,
    reference,
  });
});

/** GET /api/wallet/earnings — host dashboard. */
const getEarnings = asyncHandler(async (req, res) => {
  const [user, monthly, withdrawalDocs] = await Promise.all([
    User.findById(req.user._id).select('earnings wallet.diamonds'),
    Earning.aggregate([
      { $match: { hostId: req.user._id, createdAt: { $gte: new Date(Date.now() - 30 * 864e5) } } },
      { $group: { _id: null, points: { $sum: '$points' }, diamonds: { $sum: '$diamonds' }, count: { $sum: 1 } } },
    ]),
    Earning.Withdrawal.find({ hostId: req.user._id }).sort({ createdAt: -1 }).limit(20),
  ]);

  res.json({
    earnings: user.earnings,
    diamonds: user.wallet.diamonds,
    last30Days: monthly[0] || { points: 0, diamonds: 0, count: 0 },
    withdrawals: withdrawalDocs.map((w) => ({
      id: w._id.toString(),
      points: w.points,
      amountUsd: w.amountUsd,
      method: w.method,
      status: w.status,
      createdAt: w.createdAt,
    })),
    rules: { coinsPerPoint: env.coinsPerPoint, withdrawMinimumPoints: env.withdrawMinimumPoints },
  });
});

/** POST /api/wallet/withdraw { points, method, accountDetails } */
const withdraw = asyncHandler(async (req, res) => {
  const { points, method = 'paypal', accountDetails = {} } = req.body;
  try {
    const result = await requestWithdrawal({ hostId: req.user._id, points, method, accountDetails });
    res.status(201).json({
      ok: true,
      withdrawal: { id: result.withdrawal._id.toString(), points: result.withdrawal.points, status: result.withdrawal.status },
      balance: result.balance,
    });
  } catch (err) {
    err.status = 422;
    throw err;
  }
});

module.exports = { getWallet, getHistory, getPackages, topUp, getEarnings, withdraw, COIN_PACKAGES };
