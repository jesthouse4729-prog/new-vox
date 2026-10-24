'use strict';

/**
 * Seeds the gift catalogue and default room themes.
 *   cd backend && npm run seed
 */

const mongoose = require('mongoose');
const env = require('../config/env');
const Gift = require('../models/Gift');
const Room = require('../models/Room');

const GIFTS = [
  { giftId: 'gift_rose', name: 'Rose', emoji: '🌹', coinPrice: 10, diamondValue: 1, rarity: 'common', animationLayer: 'overlay', sortOrder: 1, animationAsset: 'assets/lottie/gift_rose.json', soundAsset: 'assets/sfx/rose.mp3' },
  { giftId: 'gift_clap', name: 'Clap', emoji: '👏', coinPrice: 20, diamondValue: 2, rarity: 'common', animationLayer: 'overlay', sortOrder: 2, animationAsset: 'assets/lottie/gift_clap.json', soundAsset: 'assets/sfx/clap.mp3' },
  { giftId: 'gift_heart', name: 'Love Heart', emoji: '❤️', coinPrice: 50, diamondValue: 5, rarity: 'common', animationLayer: 'overlay', sortOrder: 3, animationAsset: 'assets/lottie/gift_heart.json', soundAsset: 'assets/sfx/heart.mp3' },
  { giftId: 'gift_beer', name: 'Cold Beer', emoji: '🍺', coinPrice: 100, diamondValue: 10, rarity: 'common', animationLayer: 'overlay', sortOrder: 4, animationAsset: 'assets/lottie/gift_beer.json', soundAsset: 'assets/sfx/beer.mp3' },
  { giftId: 'gift_rocket', name: 'Rocket', emoji: '🚀', coinPrice: 300, diamondValue: 30, rarity: 'rare', animationLayer: 'overlay', sortOrder: 5, animationAsset: 'assets/lottie/gift_rocket.json', soundAsset: 'assets/sfx/rocket.mp3' },
  { giftId: 'gift_crown', name: 'Golden Crown', emoji: '👑', coinPrice: 520, diamondValue: 52, rarity: 'rare', animationLayer: 'overlay', sortOrder: 6, animationAsset: 'assets/lottie/gift_crown.json', soundAsset: 'assets/sfx/crown.mp3' },
  { giftId: 'gift_car', name: 'Sports Car', emoji: '🏎️', coinPrice: 1500, diamondValue: 150, rarity: 'epic', animationLayer: 'fullscreen', sortOrder: 7, animationAsset: 'assets/lottie/gift_car.json', soundAsset: 'assets/sfx/car.mp3' },
  { giftId: 'gift_lion', name: 'Lion', emoji: '🦁', coinPrice: 3000, diamondValue: 300, rarity: 'epic', animationLayer: 'fullscreen', sortOrder: 8, animationAsset: 'assets/lottie/gift_lion.json', soundAsset: 'assets/sfx/lion.mp3' },
  { giftId: 'gift_diamond', name: 'Diamond', emoji: '💎', coinPrice: 5000, diamondValue: 500, rarity: 'legendary', animationLayer: 'fullscreen', sortOrder: 9, animationAsset: 'assets/lottie/gift_diamond.json', soundAsset: 'assets/sfx/diamond.mp3' },
  { giftId: 'gift_plane', name: 'Private Jet', emoji: '✈️', coinPrice: 10000, diamondValue: 1000, rarity: 'legendary', animationLayer: 'fullscreen', sortOrder: 10, animationAsset: 'assets/lottie/gift_plane.json', soundAsset: 'assets/sfx/plane.mp3' },
];

async function seed() {
  await mongoose.connect(env.mongoUri);
  console.log('[seed] connected');

  for (const g of GIFTS) {
    await Gift.findOneAndUpdate({ giftId: g.giftId }, g, { upsert: true, new: true });
  }
  console.log(`[seed] upserted ${GIFTS.length} gifts`);

  // Default themes are stored on rooms at creation time; nothing to insert.
  const counts = { gifts: await Gift.countDocuments() };
  console.log('[seed] done ->', counts);

  await mongoose.disconnect();
}

seed().catch(async (err) => {
  console.error('[seed] failed:', err);
  try { await mongoose.disconnect(); } catch (_) { /* noop */ }
  process.exit(1);
});
