'use strict';

const jwt = require('jsonwebtoken');
const env = require('../config/env');
const User = require('../models/User');

function signToken(user) {
  return jwt.sign({ sub: user._id.toString(), u: user.username }, env.jwtSecret, {
    expiresIn: env.jwtExpiresIn,
  });
}

/** Rejects requests without a valid Bearer token. */
async function requireAuth(req, res, next) {
  try {
    const header = req.headers.authorization || '';
    const token = header.startsWith('Bearer ') ? header.slice(7) : null;
    if (!token) return res.status(401).json({ error: 'unauthorized', message: 'Missing token' });

    const payload = jwt.verify(token, env.jwtSecret);
    const user = await User.findById(payload.sub);
    if (!user) return res.status(401).json({ error: 'unauthorized', message: 'User not found' });
    if (user.isBanned) return res.status(403).json({ error: 'banned', message: user.banReason || 'Account banned' });

    req.user = user;
    next();
  } catch (err) {
    return res.status(401).json({ error: 'unauthorized', message: 'Invalid or expired token' });
  }
}

/** Same token contract, but for the Socket.io handshake. */
async function authenticateSocket(socket, next) {
  try {
    const raw = socket.handshake.auth?.token || socket.handshake.query?.token;
    if (!raw) return next(new Error('missing token'));

    const payload = jwt.verify(raw, env.jwtSecret);
    const user = await User.findById(payload.sub);
    if (!user) return next(new Error('user not found'));
    if (user.isBanned) return next(new Error('account banned'));

    socket.user = user;
    next();
  } catch (err) {
    next(new Error('unauthorized'));
  }
}

module.exports = { signToken, requireAuth, authenticateSocket };
