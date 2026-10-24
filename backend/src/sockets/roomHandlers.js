'use strict';

const Room = require('../models/Room');
const User = require('../models/User');
const { EVENTS, SEATS, ROOM_ROLE, MODERATION_ACTION } = require('../config/constants');
const presence = require('./presenceStore');
const { roomState, hydrateSeats, seatView } = require('../controllers/roomController');
const { tokenForSeat } = require('../services/agoraToken');

/**
 * Broadcast the authoritative seat/hand-queue snapshot to everyone in the room.
 * The Flutter client simply replaces its local state with this payload.
 */
async function broadcastState(io, roomId, audienceCount) {
  const room = await Room.findById(roomId);
  if (!room) return null;
  const state = await roomState(room, { audienceCount });
  io.to(`room:${roomId}`).emit(EVENTS.ROOM_STATE, state);
  return state;
}

function roleOf(room, user) {
  if (room.ownerId.toString() === user._id.toString()) return ROOM_ROLE.HOST;
  if (room.moderatorIds.some((m) => m.toString() === user._id.toString())) return ROOM_ROLE.MODERATOR;
  if (room.findSeatByUser(user._id)) return ROOM_ROLE.SPEAKER;
  return ROOM_ROLE.AUDIENCE;
}

module.exports = function registerRoomHandlers(io, socket) {
  const sendErr = (message, code = 'room_error') => socket.emit(EVENTS.ERROR, { code, message });

  /**
   * JOIN ----------------------------------------------------
   * Client: socket.emit('room:join', { roomId }, cb)
   * Server: joins the socket room, registers presence, replies with
   *         { room, rtc, seat, role } so the client can start Agora.
   */
  socket.on(EVENTS.JOIN_ROOM, async (payload, cb) => {
    try {
      const roomId = String(payload?.roomId);
      const room = await Room.findById(roomId);
      if (!room) return cb?.({ error: 'room_not_found' });
      if (room.bannedUserIds.some((b) => b.toString() === socket.user._id.toString())) {
        return cb?.({ error: 'banned_from_room' });
      }
      if (room.seats.length === 0) {
        room.seats = Room.buildDefaultSeats(room.maxSeats || SEATS.SPEAKER_SEAT_COUNT, room.ownerId);
        await room.save();
      }

      const role = roleOf(room, socket.user);
      const seat = room.findSeatByUser(socket.user._id);
      const isSeated = !!seat;

      await socket.join(`room:${roomId}`);
      socket.data.roomId = roomId;
      socket.data.role = role;

      presence.addParticipant(roomId, socket.user._id, {
        user: socket.user.publicProfile(),
        socketId: socket.id,
        isSeated,
        role,
        isMuted: seat ? seat.isMuted : false,
        isSpeaking: false,
      });
      presence.bindSocket(socket.id, roomId, socket.user._id);

      // audienceCount tracks *listening* connections.
      const audienceCount = presence.countAudience(roomId) + (isSeated ? 0 : 0);
      const totalAudience = (await Room.findById(roomId)).audienceCount;
      await Room.findByIdAndUpdate(roomId, {
        $max: { 'stats.peakAudience': audienceCount },
      });

      const state = await broadcastState(io, roomId, Math.max(audienceCount, totalAudience));

      // Entry effect + join notice (Step 4).
      socket.to(`room:${roomId}`).emit(EVENTS.USER_JOINED, {
        user: socket.user.publicProfile(),
        role,
        seatIndex: seat ? seat.index : null,
        entryEffectId: socket.user.customization.entryEffectId,
        avatarFrameId: socket.user.customization.avatarFrameId,
        at: Date.now(),
      });

      const rtc = tokenForSeat({ channel: room.agoraChannel, uid: socket.user._id.toString(), isSeated });

      cb?.({
        ok: true,
        room: state,
        role,
        seatIndex: seat ? seat.index : null,
        isMuted: seat ? seat.isMuted : false,
        rtc,
      });
    } catch (err) {
      console.error('[socket:join]', err);
      cb?.({ error: 'join_failed', message: err.message });
    }
  });

  /** LEAVE -------------------------------------------------- */
  socket.on(EVENTS.LEAVE_ROOM, async (payload = {}) => {
    await handleLeave(io, socket, payload.reason || 'left');
  });

  /**
   * RAISE HAND (Step 2) --------------------------------------
   * Audience asks to speak. Owner gets the queue, everyone sees the badge.
   */
  socket.on(EVENTS.RAISE_HAND, async (cb) => {
    try {
      const { roomId } = socket.data;
      const room = await Room.findById(roomId);
      if (!room) return cb?.({ error: 'not_found' });
      if (room.findSeatByUser(socket.user._id)) return cb?.({ error: 'already_seated' });
      if (room.handQueue.some((h) => h.toString() === socket.user._id.toString())) {
        return cb?.({ error: 'already_raised' });
      }
      if (room.handQueue.length >= 50) return cb?.({ error: 'queue_full' });

      room.handQueue.push(socket.user._id);
      await room.save();

      const users = await User.find({ _id: { $in: room.handQueue } });
      const byId = new Map(users.map((u) => [u._id.toString(), u.publicProfile()]));

      io.to(`room:${roomId}`).emit(EVENTS.HAND_QUEUE_UPDATED, {
        queue: room.handQueue.map((id) => byId.get(id.toString())).filter(Boolean),
      });
      socket.to(`room:${roomId}`).emit(EVENTS.NOTIFICATION, {
        kind: 'hand_raised',
        user: socket.user.publicProfile(),
        message: `${socket.user.displayName} raised their hand`,
      });
      cb?.({ ok: true });
    } catch (err) {
      cb?.({ error: err.message });
    }
  });

  socket.on(EVENTS.LOWER_HAND, async (cb) => {
    await removeFromHandQueue(io, socket.data.roomId, socket.user._id);
    cb?.({ ok: true });
  });

  /** HOST approves a raised hand -> assign first free seat. */
  socket.on(EVENTS.APPROVE_HAND, async ({ userId } = {}, cb) => {
    try {
      const { roomId } = socket.data;
      const room = await Room.findById(roomId);
      if (!room) return cb?.({ error: 'not_found' });
      if (!presence.canModerate(roomId, socket.user._id)) return cb?.({ error: 'forbidden' });

      const target = userId || room.handQueue[0];
      if (!target) return cb?.({ error: 'empty_queue' });

      await seatUser(io, room, target, { by: socket.user._id, fromHandQueue: true });
      cb?.({ ok: true });
    } catch (err) {
      cb?.({ error: err.message });
    }
  });

  socket.on(EVENTS.DECLINE_HAND, async ({ userId } = {}, cb) => {
    if (!presence.canModerate(socket.data.roomId, socket.user._id)) return cb?.({ error: 'forbidden' });
    await removeFromHandQueue(io, socket.data.roomId, userId);
    io.to(`room:${socket.data.roomId}`).emit(EVENTS.NOTIFICATION, {
      kind: 'hand_declined',
      userId: String(userId),
      message: 'Your request to speak was declined',
    });
    cb?.({ ok: true });
  });

  /** HOST invites an audience member directly onto a seat. */
  socket.on(EVENTS.INVITE_SEAT, async ({ userId, seatIndex } = {}, cb) => {
    if (!presence.canModerate(socket.data.roomId, socket.user._id)) return cb?.({ error: 'forbidden' });
    try {
      const room = await Room.findById(socket.data.roomId);
      await seatUser(io, room, userId, { by: socket.user._id, forcedIndex: seatIndex, invited: true });
      cb?.({ ok: true });
    } catch (err) {
      cb?.({ error: err.message });
    }
  });

  /** A speaker voluntarily stands up. */
  socket.on(EVENTS.LEAVE_SEAT, async (cb) => {
    try {
      const room = await Room.findById(socket.data.roomId);
      if (!room) return cb?.({ error: 'not_found' });
      if (room.ownerId.toString() === socket.user._id.toString()) return cb?.({ error: 'host_cannot_leave_seat' });
      await unseatUser(io, room, socket.user._id, 'voluntary');
      cb?.({ ok: true });
    } catch (err) {
      cb?.({ error: err.message });
    }
  });

  /** HOST drags a speaker to another seat. */
  socket.on(EVENTS.MOVE_SEAT, async ({ userId, toIndex } = {}, cb) => {
    try {
      const { roomId } = socket.data;
      if (!presence.canModerate(roomId, socket.user._id)) return cb?.({ error: 'forbidden' });

      const room = await Room.findById(roomId);
      const from = room.findSeatByUser(userId);
      if (!from) return cb?.({ error: 'not_seated' });
      if (from.index === SEATS.HOST_INDEX) return cb?.({ error: 'cannot_move_host' });

      const target = room.seats.find((s) => s.index === Number(toIndex));
      if (!target) return cb?.({ error: 'invalid_seat' });
      if (target.userId && target.userId.toString() !== String(userId)) {
        return cb?.({ error: 'seat_taken' });
      }

      const previousIndex = from.index;
      target.userId = from.userId;
      target.role = from.role;
      target.isMuted = from.isMuted;
      target.joinedAt = from.joinedAt;
      from.userId = null;
      from.role = ROOM_ROLE.AUDIENCE;
      from.isMuted = false;
      from.joinedAt = null;

      await room.save();
      await broadcastState(io, roomId);
      socket.to(`room:${roomId}`).emit(EVENTS.SEAT_UPDATED, {
        type: 'move',
        userId: String(userId),
        fromIndex: previousIndex,
        toIndex: target.index,
        by: socket.user.publicProfile(),
      });
      cb?.({ ok: true });
    } catch (err) {
      cb?.({ error: err.message });
    }
  });

  /**
   * MODERATION (Step 2) --------------------------------------
   * mute | unmute | kick | remove_seat | make_moderalator | ...
   */
  socket.on(EVENTS.MODERATE, async ({ action, userId, reason } = {}, cb) => {
    try {
      const { roomId } = socket.data;
      if (!presence.canModerate(roomId, socket.user._id)) return cb?.({ error: 'forbidden' });

      const room = await Room.findById(roomId);
      if (!room) return cb?.({ error: 'not_found' });

      // Nobody may act on the owner.
      if (room.ownerId.toString() === String(userId) && action !== MODERATION_ACTION.MAKE_MODERATOR) {
        return cb?.({ error: 'cannot_moderate_owner' });
      }
      // Only the owner may kick / demote other moderators.
      const targetIsMod = room.moderatorIds.some((m) => m.toString() === String(userId));
      const isOwner = room.ownerId.toString() === socket.user._id.toString();
      if (targetIsMod && !isOwner) return cb?.({ error: 'only_owner_moderates_moderators' });

      const seat = room.findSeatByUser(userId);

      switch (action) {
        case MODERATION_ACTION.MUTE:
        case MODERATION_ACTION.UNMUTE: {
          if (!seat) return cb?.({ error: 'not_seated' });
          seat.isMuted = action === MODERATION_ACTION.MUTE;
          await room.save();

          // Tell that user's socket to disable/enable the mic.
          const target = presence.getParticipant(roomId, userId);
          if (target) io.to(target.socketId).emit(EVENTS.USER_MUTED, { muted: seat.isMuted, by: socket.user.publicProfile() });
          await broadcastState(io, roomId);
          socket.to(`room:${roomId}`).emit(EVENTS.USER_MUTED, {
            userId: String(userId),
            muted: seat.isMuted,
            seatIndex: seat.index,
            by: socket.user.publicProfile(),
          });
          break;
        }

        case MODERATION_ACTION.KICK: {
          const banned = !!reason;
          if (banned) {
            room.bannedUserIds.push(userId);
            await room.save();
          }
          await unseatUser(io, room, userId, 'kick');

          const target = presence.getParticipant(roomId, userId);
          if (target) {
            io.to(target.socketId).emit(EVENTS.KICKED, {
              roomId: room._id.toString(),
              banned,
              reason: reason || 'You were removed by the host',
              by: socket.user.publicProfile(),
            });
            const targetSocket = io.sockets.sockets.get(target.socketId);
            if (targetSocket) {
              targetSocket.leave(`room:${roomId}`);
              targetSocket.data.roomId = null;
            }
          }
          presence.removeParticipant(roomId, userId);
          await broadcastState(io, roomId);
          socket.to(`room:${roomId}`).emit(EVENTS.USER_KICKED, {
            userId: String(userId),
            displayName: target?.user?.displayName,
            by: socket.user.publicProfile(),
          });
          break;
        }

        case MODERATION_ACTION.REMOVE_SEAT: {
          await unseatUser(io, room, userId, 'host_removed');
          break;
        }

        case MODERATION_ACTION.INVITE_SEAT: {
          await seatUser(io, room, userId, { by: socket.user._id, invited: true });
          break;
        }

        case MODERATION_ACTION.MAKE_MODERATOR: {
          if (!isOwner) return cb?.({ error: 'only_owner' });
          if (!room.moderatorIds.some((m) => m.toString() === String(userId))) {
            room.moderatorIds.push(userId);
            await room.save();
          }
          const target = presence.getParticipant(roomId, userId);
          if (target) {
            target.role = ROOM_ROLE.MODERATOR;
            io.to(target.socketId).emit(EVENTS.NOTIFICATION, { kind: 'promoted', message: 'You are now a moderator' });
          }
          await broadcastState(io, roomId);
          break;
        }

        case MODERATION_ACTION.REMOVE_MODERATOR: {
          if (!isOwner) return cb?.({ error: 'only_owner' });
          room.moderatorIds = room.moderatorIds.filter((m) => m.toString() !== String(userId));
          await room.save();
          const target = presence.getParticipant(roomId, userId);
          if (target) target.role = room.findSeatByUser(userId) ? ROOM_ROLE.SPEAKER : ROOM_ROLE.AUDIENCE;
          await broadcastState(io, roomId);
          break;
        }

        default:
          return cb?.({ error: 'unknown_action' });
      }

      cb?.({ ok: true, action });
    } catch (err) {
      console.error('[socket:moderate]', err);
      cb?.({ error: err.message });
    }
  });

  /**
   * VOICE ACTIVITY (Step 4) ----------------------------------
   * Agora reports volume on the client; we relay a lightweight indicator
   * so every seat avatar can show a "speaking ring".
   */
  /**
   * AUDIENCE ROSTER (host invite flow) ----------------------
   * Client: socket.emit('room:audience', cb) -> { audience: [...] }
   * Returns everyone currently connected but not seated.
   */
  socket.on('room:audience', (cb) => {
    try {
      const roomId = socket.data.roomId;
      if (!roomId) return cb?.({ error: 'not_in_room' });
      const audience = presence
        .listParticipants(roomId)
        .filter((p) => !p.isSeated)
        .map((p) => p.user);
      cb?.({ ok: true, audience });
    } catch (err) {
      cb?.({ error: err.message });
    }
  });

  socket.on(EVENTS.PRESENCE_SYNC, ({ speaking = false, level = 0 } = {}) => {
    const { roomId } = socket.data;
    if (!roomId) return;
    const p = presence.getParticipant(roomId, socket.user._id);
    if (p) p.isSpeaking = speaking;

    socket.to(`room:${roomId}`).emit(EVENTS.SPEAKING, {
      userId: socket.user._id.toString(),
      speaking,
      level: Math.round(level), // 0..100
    });
  });

  socket.on('disconnect', async () => {
    await handleLeave(io, socket, 'disconnect');
  });

  /** Internal: shared leave path for explicit leave + disconnect. */
  async function handleLeave(ioRef, sock, reason) {
    const roomId = sock.data.roomId;
    if (!roomId) return;

    // A seated user who drops connection keeps the seat for 30s? -> simple: free it.
    try {
      const room = await Room.findById(roomId);
      if (room) {
        const seat = room.findSeatByUser(sock.user._id);
        const isOwner = room.ownerId.toString() === sock.user._id.toString();

        if (seat && !isOwner) {
          await unseatUser(ioRef, room, sock.user._id, reason);
        }

        room.handQueue = room.handQueue.filter((h) => h.toString() !== sock.user._id.toString());
        await room.save();
      }
    } catch (err) {
      console.error('[socket:leave]', err.message);
    }

    sock.leave(`room:${roomId}`);
    const removed = presence.removeParticipant(roomId, sock.user._id);
    presence.unbindSocket(sock.id);

    if (removed) {
      sock.to(`room:${roomId}`).emit(EVENTS.USER_LEFT, {
        userId: sock.user._id.toString(),
        displayName: sock.user.displayName,
        reason,
      });
      const audienceCount = presence.countAudience(roomId);
      await broadcastState(ioRef, roomId, audienceCount);
      if (audienceCount === 0 && presence.rooms.get(roomId)?.users.size === 0) {
        await Room.findByIdAndUpdate(roomId, { isLive: false, endedAt: new Date(), audienceCount: 0 });
      }
    }
    sock.data.roomId = null;
  }
};

/** Put `userId` on a free seat and broadcast. */
async function seatUser(io, room, userId, { by, forcedIndex, fromHandQueue, invited } = {}) {
  if (room.findSeatByUser(userId)) throw new Error('already_seated');

  let index = forcedIndex != null ? Number(forcedIndex) : room.findFreeSeat();
  if (index < 0) throw new Error('no_free_seats');

  const seat = room.seats.find((s) => s.index === index);
  if (!seat) throw new Error('invalid_seat');
  if (seat.userId) throw new Error('seat_taken');
  if (seat.index === SEATS.HOST_INDEX) throw new Error('host_seat_reserved');

  const user = await User.findById(userId);
  if (!user) throw new Error('user_not_found');

  seat.userId = user._id;
  seat.role = ROOM_ROLE.SPEAKER;
  seat.isMuted = false;
  seat.joinedAt = new Date();

  if (fromHandQueue) room.handQueue = room.handQueue.filter((h) => h.toString() !== String(userId));

  const audience = room.audienceCount;
  await room.save();

  // Tell the seated user to switch Agora to publisher + unmute.
  const p = require('./presenceStore').getParticipant(room._id.toString(), userId);
  if (p) {
    p.isSeated = true;
    p.role = ROOM_ROLE.SPEAKER;
    const room2 = room;
    const rtc = require('../services/agoraToken').tokenForSeat({
      channel: room2.agoraChannel,
      uid: String(userId),
      isSeated: true,
    });
    io.to(p.socketId).emit(EVENTS.SEAT_UPDATED, {
      type: 'seated',
      seatIndex: seat.index,
      role: ROOM_ROLE.SPEAKER,
      rtc,
      byUserId: by ? by.toString() : null,
      invited: !!invited,
    });
  }

  await broadcastState(io, room._id.toString(), audience);
  io.to(`room:${room._id}`).emit(EVENTS.NOTIFICATION, {
    kind: invited ? 'seat_invited' : 'seated',
    userId: String(userId),
    displayName: user.displayName,
    seatIndex: seat.index,
    message: `${user.displayName} is now speaking`,
  });

  const usersById = await hydrateSeats(room);
  io.to(`room:${room._id}`).emit(EVENTS.SEAT_UPDATED, {
    type: 'public',
    action: 'join_seat',
    seat: seatView(seat, usersById),
  });
}

/** Free a seat and broadcast. */
async function unseatUser(io, room, userId, reason) {
  const seat = room.findSeatByUser(userId);
  if (!seat) return;
  if (seat.index === SEATS.HOST_INDEX) throw new Error('host_cannot_be_unseated');

  seat.userId = null;
  seat.role = ROOM_ROLE.AUDIENCE;
  seat.isMuted = false;
  seat.joinedAt = null;
  await room.save();

  const p = require('./presenceStore').getParticipant(room._id.toString(), userId);
  if (p) {
    p.isSeated = false;
    p.role = ROOM_ROLE.AUDIENCE;
    const rtc = require('../services/agoraToken').tokenForSeat({
      channel: room.agoraChannel,
      uid: String(userId),
      isSeated: false,
    });
    io.to(p.socketId).emit(EVENTS.SEAT_UPDATED, { type: 'unseated', reason, rtc });
  }

  await broadcastState(io, room._id.toString(), room.audienceCount);
  io.to(`room:${room._id}`).emit(EVENTS.SEAT_UPDATED, {
    type: 'public',
    action: 'leave_seat',
    seatIndex: seat.index,
    userId: String(userId),
    reason,
  });
}

async function removeFromHandQueue(io, roomId, userId) {
  if (!roomId || !userId) return;
  const room = await Room.findById(roomId);
  if (!room) return;
  room.handQueue = room.handQueue.filter((h) => h.toString() !== String(userId));
  await room.save();

  const users = await User.find({ _id: { $in: room.handQueue } });
  const byId = new Map(users.map((u) => [u._id.toString(), u.publicProfile()]));
  io.to(`room:${roomId}`).emit(EVENTS.HAND_QUEUE_UPDATED, {
    queue: room.handQueue.map((id) => byId.get(id.toString())).filter(Boolean),
  });
}

module.exports.broadcastState = broadcastState;
module.exports.seatUser = seatUser;
module.exports.unseatUser = unseatUser;
