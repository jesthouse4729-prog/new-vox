'use strict';

const { EVENTS } = require('../config/constants');
const presence = require('./presenceStore');

const Room = require('../models/Room');
const User = require('../models/User');
const Gift = require('../models/Gift');
const GiftEvent = require('../models/GiftEvent');

const { debitCoins, awardGiftValue, InsufficientBalanceError } = require('../services/walletService');
const { broadcastState } = require('./roomHandlers');

/**
 * Combo windows: rapid repeats of the same gift merge into one animation
 * ("Lion x5"). Key = `${roomId}:${senderId}:${giftId}`.
 */
const comboWindows = new Map();
const COMBO_TTL_MS = 3000;
const MAX_QUANTITY = 99;

function comboKeyFor(roomId, senderId, giftId) {
  return `${roomId}:${senderId}:${giftId}`;
}

module.exports = function registerGiftHandlers(io, socket) {
  const sendErr = (cb, message, code = 'gift_error') => {
    cb?.({ error: code, message });
    socket.emit(EVENTS.ERROR, { code, message });
  };

  /**
   * SEND GIFT -----------------------------------------------
   * Client: socket.emit('gift:send', { giftId, quantity, receiverId }, cb)
   *
   * Flow (all in one transaction-ish sequence):
   *  1. load catalogue entry + validate quantity
   *  2. atomic debit of sender's coins
   *  3. award diamonds + host points to receiver
   *  4. persist GiftEvent
   *  5. emit gift:sent (animation) + wallet:updated to both parties
   */
  socket.on(EVENTS.SEND_GIFT, async (payload, cb) => {
    try {
      const roomId = socket.data.roomId;
      if (!roomId) return sendErr(cb, 'Not in a room', 'not_in_room');

      const { giftId, receiverId } = payload || {};
      const quantity = Math.min(Math.max(parseInt(payload?.quantity, 10) || 1, 1), MAX_QUANTITY);

      const [gift, room] = await Promise.all([Gift.findOne({ giftId, isActive: true }), Room.findById(roomId)]);
      if (!gift) return sendErr(cb, 'Gift not available', 'gift_not_found');
      if (!room) return sendErr(cb, 'Room not found', 'room_not_found');
      if (!room.isLive) return sendErr(cb, 'Room is no longer live', 'room_closed');

      // The receiver must be in the room (seated host/speaker, or whole room).
      let receiver = null;
      let targetSeat = room.findSeatByUser(receiverId);

      if (receiverId) {
        receiver = await User.findById(receiverId);
        if (!receiver) return sendErr(cb, 'Receiver not found', 'receiver_not_found');
        // If a specific seat was not named, fall back to the room owner (host).
        if (!targetSeat && room.ownerId.toString() !== receiverId.toString()) {
          const inRoom = presence.getParticipant(roomId, receiverId);
          if (!inRoom) return sendErr(cb, 'Receiver is not in this room', 'receiver_not_in_room');
        }
      } else {
        receiver = await User.findById(room.ownerId);
        targetSeat = room.findSeatByUser(room.ownerId);
      }

      const totalCoins = gift.coinPrice * quantity;

      // --- 1. debit sender (atomic, throws on insufficient balance) ---
      let senderBalance;
      try {
        const debit = await debitCoins({
          userId: socket.user._id,
          amount: totalCoins,
          refType: 'gift',
          refId: gift.giftId,
          description: `Sent ${quantity}x ${gift.name} in "${room.title}"`,
          meta: { roomId: room._id.toString(), receiverId: receiver._id.toString(), quantity },
        });
        senderBalance = debit.balance;
      } catch (err) {
        if (err instanceof InsufficientBalanceError) {
          return sendErr(cb, 'Not enough coins — top up your wallet', 'insufficient_coins');
        }
        throw err;
      }

      // --- 2. value split ---
      const diamondsAwarded = Math.round(gift.diamondValue * quantity);
      const pointsAwarded = diamondsAwarded; // 1 diamond -> 1 point

      // --- 3. persist event first so we have an id for the earnings row ---
      const key = comboKeyFor(roomId, socket.user._id, gift.giftId);
      const giftEvent = await GiftEvent.create({
        roomId: room._id,
        senderId: socket.user._id,
        receiverId: receiver._id,
        giftId: gift.giftId,
        giftName: gift.name,
        quantity,
        coinPrice: gift.coinPrice,
        totalCoins,
        diamondsAwarded,
        pointsAwarded,
        comboKey: key,
      });

      // --- 4. award receiver diamonds + host points ---
      const receiverWallet = await awardGiftValue({
        receiverId: receiver._id,
        diamonds: diamondsAwarded,
        roomId: room._id,
        giftEventId: giftEvent._id,
        description: `Received ${quantity}x ${gift.name}`,
      });

      await Room.findByIdAndUpdate(room._id, {
        $inc: { totalGiftsReceived: totalCoins, 'stats.giftValueCoins': totalCoins },
      });

      // --- 5. realtime broadcast -------------------------------------
      const senderProfile = socket.user.publicProfile();
      const event = {
        id: giftEvent._id.toString(),
        roomId: room._id.toString(),
        gift: {
          giftId: gift.giftId,
          name: gift.name,
          emoji: gift.emoji,
          coinPrice: gift.coinPrice,
          rarity: gift.rarity,
          animationAsset: gift.animationAsset,
          soundAsset: gift.soundAsset,
          animationLayer: gift.animationLayer,
        },
        sender: senderProfile,
        receiver: receiver.publicProfile(),
        receiverSeatIndex: targetSeat ? targetSeat.index : null,
        quantity,
        totalCoins,
        diamondsAwarded,
        combo: { key, count: quantity },
        at: Date.now(),
      };

      // Everyone in the room plays the animation.
      io.to(`room:${roomId}`).emit(EVENTS.GIFT_SENT, event);

      // Combo ticker: intermediate quantities while a combo is running.
      const existing = comboWindows.get(key);
      const now = Date.now();
      if (existing && now - existing.updatedAt < COMBO_TTL_MS) {
        existing.count += quantity;
        existing.updatedAt = now;
        io.to(`room:${roomId}`).emit(EVENTS.GIFT_COMBOS, { key, count: existing.count, giftId: gift.giftId });
      } else {
        comboWindows.set(key, { count: quantity, updatedAt: now });
        io.to(`room:${roomId}`).emit(EVENTS.GIFT_COMBOS, { key, count: quantity, giftId: gift.giftId });
      }
      setTimeout(() => {
        const w = comboWindows.get(key);
        if (w && Date.now() - w.updatedAt >= COMBO_TTL_MS) comboWindows.delete(key);
      }, COMBO_TTL_MS + 50);

      // Only the two involved parties get precise wallet numbers.
      const senderSockets = [...io.sockets.sockets.values()].filter(
        (s) => s.user && s.user._id.toString() === socket.user._id.toString()
      );
      senderSockets.forEach((s) =>
        s.emit(EVENTS.WALLET_UPDATED, { coins: senderBalance, diamonds: s.user.wallet.diamonds, reason: 'gift_sent' })
      );

      const receiverSockets = [...io.sockets.sockets.values()].filter(
        (s) => s.user && s.user._id.toString() === receiver._id.toString()
      );
      receiverSockets.forEach((s) =>
        s.emit(EVENTS.WALLET_UPDATED, {
          coins: s.user.wallet.coins,
          diamonds: receiverWallet.diamonds,
          reason: 'gift_received',
        })
      );

      // Host earnings panel refresh (Step 5).
      receiverSockets.forEach((s) =>
        s.emit(EVENTS.EARNINGS_UPDATED, { points: receiverWallet.points, diamonds: receiverWallet.diamonds })
      );

      // Keep room totals fresh for everyone.
      await broadcastState(io, roomId);

      cb?.({
        ok: true,
        eventId: event.id,
        quantity,
        totalCoins,
        balance: senderBalance,
        diamondsAwarded,
      });
    } catch (err) {
      console.error('[socket:gift]', err);
      sendErr(cb, err.message || 'Gift failed', err.code || 'gift_failed');
    }
  });
};
