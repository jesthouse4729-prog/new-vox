'use strict';

const bcrypt = require('bcryptjs');
const User = require('../models/User');
const { signToken } = require('../middleware/auth');
const { asyncHandler } = require('../middleware/error');
const env = require('../config/env');

const publicUser = (u) => ({
  id: u._id.toString(),
  username: u.username,
  displayName: u.displayName,
  avatarUrl: u.avatarUrl,
  gender: u.gender,
  stats: u.stats,
  wallet: { coins: u.wallet.coins, diamonds: u.wallet.diamonds },
  earnings: {
    points: u.earnings.points,
    pendingPoints: u.earnings.pendingPoints,
    diamondsEarned: u.earnings.diamondsEarned,
  },
  customization: u.customization,
});

/** POST /api/auth/register */
const register = asyncHandler(async (req, res) => {
  const { username, displayName, phone, email, password, avatarUrl } = req.body;

  const clash = await User.findOne({ $or: [{ username }, ...(email ? [{ email }] : []), ...(phone ? [{ phone }] : [])] });
  if (clash) return res.status(409).json({ error: 'conflict', message: 'Username/email/phone already registered' });

  const passwordHash = password ? await bcrypt.hash(password, 10) : null;

  const user = await User.create({
    username,
    displayName: displayName || username,
    phone,
    email,
    passwordHash,
    avatarUrl: avatarUrl || `https://api.dicebear.com/7.x/thumbs/svg?seed=${encodeURIComponent(username)}`,
    wallet: { coins: env.startingCoins, diamonds: 0, totalPurchased: 0, totalSpent: 0 },
  });

  res.status(201).json({ token: signToken(user), user: publicUser(user) });
});

/** POST /api/auth/login  (email+password OR phone+password) */
const login = asyncHandler(async (req, res) => {
  const { identifier, password } = req.body;

  const user = await User.findOne({
    $or: [{ email: (identifier || '').toLowerCase() }, { phone: identifier }, { username: identifier }],
  }).select('+passwordHash');

  if (!user || !user.passwordHash) return res.status(401).json({ error: 'invalid_credentials', message: 'Invalid login details' });

  const ok = await bcrypt.compare(password || '', user.passwordHash);
  if (!ok) return res.status(401).json({ error: 'invalid_credentials', message: 'Invalid login details' });

  res.json({ token: signToken(user), user: publicUser(user) });
});

/** POST /api/auth/guest — one-tap anonymous session (frictionless join). */
const guestLogin = asyncHandler(async (req, res) => {
  const seed = `guest_${Date.now().toString(36)}${Math.floor(Math.random() * 1e4)}`;
  const user = await User.create({
    username: seed,
    displayName: `Guest_${seed.slice(-4).toUpperCase()}`,
    avatarUrl: `https://api.dicebear.com/7.x/thumbs/svg?seed=${seed}`,
    wallet: { coins: env.startingCoins, diamonds: 0, totalPurchased: 0, totalSpent: 0 },
  });
  res.status(201).json({ token: signToken(user), user: publicUser(user) });
});

/** GET /api/auth/me */
const me = asyncHandler(async (req, res) => res.json({ user: publicUser(req.user) }));

module.exports = { register, login, guestLogin, me, publicUser };
