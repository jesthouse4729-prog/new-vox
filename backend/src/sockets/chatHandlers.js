'use strict';

const { EVENTS, ROOM_ROLE } = require('../config/constants');
const presence = require('./presenceStore');

const Message = require('../models/Message');
const Room = require('../models/Room');

const MAX_MESSAGE_LEN = 500;
const RATE_LIMIT = { windowMs: 6000, max: 12 }; // 12 msgs / 6s
const recent = new Map(); // userId -> [timestamps]

function allowMessage(userId) {
  const now = Date.now();
  const list = (recent.get(userId) || []).filter((t) => now - t < RATE_LIMIT.windowMs);
  list.push(now);
  recent.set(userId, list);
  if (recent.size > 5000) recent.clear();
  return list.length <= RATE_LIMIT.max;
}

function senderSnapshot(user, role) {
  return {
    senderId: user._id.toString(),
    senderName: user.displayName,
    senderAvatar: user.avatarUrl,
    senderFrame: user.customization.avatarFrameId,
    senderRole: role || 'audience',
  };
}

module.exports = function registerChatHandlers(io, socket) {
  /**
   * TEXT CHAT (Step 5) ---------------------------------------
   * Client: socket.emit('chat:send', { type, body, assetUrl }, cb)
   * Types: text | sticker | emoji  (system/gift are server-authored)
   */
  socket.on(EVENTS.SEND_CHAT, async (payload, cb) => {
    try {
      const roomId = socket.data.roomId;
      if (!roomId) return cb?.({ error: 'not_in_room' });

      const type = ['text', 'sticker', 'emoji'].includes(payload?.type) ? payload.type : 'text';
      const body = String(payload?.body ?? '').trim();

      if (!body) return cb?.({ error: 'empty_message' });
      if (body.length > MAX_MESSAGE_LEN) return cb?.({ error: 'message_too_long' });
      if (!allowMessage(socket.user._id.toString())) return cb?.({ error: 'rate_limited', retryIn: 3000 });

      const room = await Room.findById(roomId).select('bannedUserIds ownerId moderatorIds');
      if (room?.bannedUserIds.some((b) => b.toString() === socket.user._id.toString())) {
        return cb?.({ error: 'banned_from_room' });
      }

      const p = presence.getParticipant(roomId, socket.user._id);
      const role = p?.role || ROOM_ROLE.AUDIENCE;

      const doc = await Message.create({
        roomId,
        senderId: socket.user._id,
        type,
        body: body.slice(0, MAX_MESSAGE_LEN),
        assetUrl: payload?.assetUrl || null,
        ...senderSnapshot(socket.user, role),
      });

      const event = {
        id: doc._id.toString(),
        roomId,
        type,
        body: doc.body,
        assetUrl: doc.assetUrl,
        senderId: doc.senderId.toString(),
        senderName: doc.senderName,
        senderAvatar: doc.senderAvatar,
        senderFrame: doc.senderFrame,
        senderRole: doc.senderRole,
        createdAt: doc.createdAt,
      };

      // Sender gets a confirmed copy with the id; the room gets the message.
      cb?.({ ok: true, message: event });
      io.to(`room:${roomId}`).emit(EVENTS.CHAT_MESSAGE, event);
    } catch (err) {
      console.error('[socket:chat]', err);
      cb?.({ error: 'send_failed', message: err.message });
    }
  });

  /** Typing indicator (debounced by the client). */
  socket.on(EVENTS.TYPING, () => {
    const roomId = socket.data.roomId;
    if (!roomId) return;
    socket.to(`room:${roomId}`).emit(EVENTS.TYPING_UPDATE, {
      userId: socket.user._id.toString(),
      displayName: socket.user.displayName,
      typing: true,
    });
  });

  /** Host deletes a message for everyone. */
  socket.on('chat:delete', async ({ messageId } = {}, cb) => {
    try {
      const roomId = socket.data.roomId;
      if (!roomId || !presence.canModerate(roomId, socket.user._id)) return cb?.({ error: 'forbidden' });

      const msg = await Message.findOne({ _id: messageId, roomId });
      if (!msg) return cb?.({ error: 'not_found' });

      msg.isDeleted = true;
      await msg.save();
      cb?.({ ok: true });
      io.to(`room:${roomId}`).emit(EVENTS.CHAT_DELETED, { messageId: msg._id.toString(), by: socket.user.publicProfile() });
    } catch (err) {
      cb?.({ error: err.message });
    }
  });
};
