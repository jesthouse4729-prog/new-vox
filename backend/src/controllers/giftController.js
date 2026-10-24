'use strict';

const Gift = require('../models/Gift');
const GiftEvent = require('../models/GiftEvent');
const { asyncHandler } = require('../middleware/error');

/** GET /api/gifts — catalogue consumed by the Flutter gift panel. */
const listGifts = asyncHandler(async (req, res) => {
  const gifts = await Gift.find({ isActive: true }).sort({ sortOrder: 1, coinPrice: 1 });
  res.json({
    gifts: gifts.map((g) => ({
      giftId: g.giftId,
      name: g.name,
      emoji: g.emoji,
      coinPrice: g.coinPrice,
      diamondValue: g.diamondValue,
      rarity: g.rarity,
      animationAsset: g.animationAsset,
      soundAsset: g.soundAsset,
      animationLayer: g.animationLayer,
    })),
  });
});

/** GET /api/gifts/history?roomId= — recent gifts in a room or to a user. */
const giftHistory = asyncHandler(async (req, res) => {
  const filter = {};
  if (req.query.roomId) filter.roomId = req.query.roomId;
  if (req.query.toMe) filter.receiverId = req.user._id;

  const docs = await GiftEvent.find(filter)
    .sort({ createdAt: -1 })
    .limit(Math.min(parseInt(req.query.limit, 10) || 30, 100))
    .populate('senderId', 'username displayName avatarUrl')
    .populate('receiverId', 'username displayName avatarUrl');

  res.json({
    gifts: docs.map((g) => ({
      id: g._id.toString(),
      giftId: g.giftId,
      giftName: g.giftName,
      quantity: g.quantity,
      totalCoins: g.totalCoins,
      createdAt: g.createdAt,
      sender: g.senderId ? { id: g.senderId._id.toString(), displayName: g.senderId.displayName, avatarUrl: g.senderId.avatarUrl } : null,
      receiver: g.receiverId ? { id: g.receiverId._id.toString(), displayName: g.receiverId.displayName, avatarUrl: g.receiverId.avatarUrl } : null,
    })),
  });
});

module.exports = { listGifts, giftHistory };
