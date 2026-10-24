'use strict';

const Room = require('../models/Room');
const User = require('../models/User');
const Message = require('../models/Message');
const { asyncHandler } = require('../middleware/error');
const { SEATS, ROOM_ROLE } = require('../config/constants');
const { tokenForSeat } = require('../services/agoraToken');
const { v4: uuidv4 } = require('uuid');

const seatView = (s, usersById) => ({
  index: s.index,
  userId: s.userId ? s.userId.toString() : null,
  role: s.role,
  isMuted: !!s.isMuted,
  isLocked: !!s.isLocked,
  user: s.userId && usersById.get(s.userId.toString()) ? usersById.get(s.userId.toString()) : null,
});

async function hydrateSeats(room, extraUserIds = []) {
  const ids = new Set(extraUserIds.map(String));
  room.seats.forEach((s) => s.userId && ids.add(s.userId.toString()));
  room.moderatorIds.forEach((m) => ids.add(m.toString()));
  ids.add(room.ownerId.toString());

  const users = await User.find({ _id: { $in: [...ids] } });
  const usersById = new Map(users.map((u) => [u._id.toString(), u.publicProfile()]));
  return usersById;
}

/** Full room snapshot sent to every client on join (and on `room:state`). */
async function roomState(room, { audienceCount } = {}) {
  const usersById = await hydrateSeats(room);
  return {
    id: room._id.toString(),
    title: room.title,
    description: room.description,
    topic: room.topic,
    coverUrl: room.coverUrl,
    tags: room.tags,
    privacy: room.privacy,
    ownerId: room.ownerId.toString(),
    moderatorIds: room.moderatorIds.map((m) => m.toString()),
    agoraChannel: room.agoraChannel,
    maxSeats: room.maxSeats,
    audienceCount: audienceCount ?? room.audienceCount,
    seats: room.seats.map((s) => seatView(s, usersById)),
    handQueue: room.handQueue.map((h) => h.toString()),
    theme: room.theme,
    isLive: room.isLive,
    stats: room.stats,
    totalGiftsReceived: room.totalGiftsReceived,
  };
}

/** POST /api/rooms — create a live room, seat the owner on index 0. */
const createRoom = asyncHandler(async (req, res) => {
  const { title, description = '', topic = 'General', privacy = 1, tags = [], theme } = req.body;

  const existing = await Room.findOne({ ownerId: req.user._id, isLive: true });
  if (existing) {
    return res.status(409).json({
      error: 'room_already_live',
      message: 'You already have a live room. End it first.',
      room: { id: existing._id.toString() },
    });
  }

  const agoraChannel = `room_${uuidv4().replace(/-/g, '').slice(0, 16)}`;

  const room = await Room.create({
    title,
    description,
    topic,
    privacy,
    tags,
    ownerId: req.user._id,
    agoraChannel,
    seats: Room.buildDefaultSeats(SEATS.SPEAKER_SEAT_COUNT, req.user._id),
    theme: theme || undefined,
    isLive: true,
    startedAt: new Date(),
    audienceCount: 1,
  });

  await User.findByIdAndUpdate(req.user._id, { $inc: { 'stats.roomsHosted': 1 } });

  const token = tokenForSeat({ channel: room.agoraChannel, uid: req.user._id.toString(), isSeated: true });
  res.status(201).json({ room: await roomState(room), rtc: token, user: req.user.publicProfile() });
});

/** GET /api/rooms?live=true&limit=20 */
const listRooms = asyncHandler(async (req, res) => {
  const { live = 'true', topic, q, limit = 30, cursor } = req.query;
  const filter = {};
  if (live !== 'all') filter.isLive = live === 'true';
  if (topic) filter.topic = topic;
  if (q) filter.title = { $regex: q, $options: 'i' };
  if (cursor) filter._id = { $lt: cursor };

  const docs = await Room.find(filter)
    .sort({ audienceCount: -1, createdAt: -1 })
    .limit(Math.min(parseInt(limit, 10) || 30, 100))
    .populate('ownerId', 'username displayName avatarUrl customization.avatarFrameId stats.level');

  res.json({
    rooms: docs.map((r) => ({
      id: r._id.toString(),
      title: r.title,
      topic: r.topic,
      coverUrl: r.coverUrl,
      privacy: r.privacy,
      isLive: r.isLive,
      audienceCount: r.audienceCount,
      seatedCount: r.seats.filter((s) => s.userId).length,
      theme: r.theme,
      totalGiftsReceived: r.totalGiftsReceived,
      owner: r.ownerId
        ? {
            id: r.ownerId._id.toString(),
            username: r.ownerId.username,
            displayName: r.ownerId.displayName,
            avatarUrl: r.ownerId.avatarUrl,
            avatarFrameId: r.ownerId.customization?.avatarFrameId,
            level: r.ownerId.stats?.level,
          }
        : null,
      createdAt: r.createdAt,
    })),
    nextCursor: docs.length ? docs[docs.length - 1]._id.toString() : null,
  });
});

/** GET /api/rooms/:id */
const getRoom = asyncHandler(async (req, res) => {
  const room = await Room.findById(req.params.id);
  if (!room) return res.status(404).json({ error: 'not_found', message: 'Room not found' });

  const token = tokenForSeat({
    channel: room.agoraChannel,
    uid: req.user._id.toString(),
    isSeated: !!room.findSeatByUser(req.user._id),
  });

  res.json({ room: await roomState(room), rtc: token });
});

/** GET /api/rooms/:id/messages?before=<ISO> */
const getMessages = asyncHandler(async (req, res) => {
  const filter = { roomId: req.params.id, isDeleted: false, deletedFor: { $ne: req.user._id } };
  if (req.query.before) filter.createdAt = { $lt: new Date(req.query.before) };

  const docs = await Message.find(filter).sort({ createdAt: -1 }).limit(Math.min(parseInt(req.query.limit, 10) || 50, 100));
  res.json({ messages: docs.reverse().map((m) => ({ ...m.toObject(), id: m._id.toString() })) });
});

/** PATCH /api/rooms/:id — only the owner can edit metadata/theme. */
const updateRoom = asyncHandler(async (req, res) => {
  const room = await Room.findById(req.params.id);
  if (!room) return res.status(404).json({ error: 'not_found', message: 'Room not found' });
  if (room.ownerId.toString() !== req.user._id.toString() && !room.moderatorIds.some((m) => m.toString() === req.user._id.toString())) {
    return res.status(403).json({ error: 'forbidden', message: 'Only the host can update the room' });
  }

  const allowed = ['title', 'description', 'topic', 'tags', 'privacy', 'coverUrl'];
  allowed.forEach((k) => {
    if (req.body[k] !== undefined) room[k] = req.body[k];
  });
  if (req.body.theme) Object.assign(room.theme, req.body.theme);

  await room.save();
  res.json({ room: await roomState(room) });
});

/** POST /api/rooms/:id/end */
const endRoom = asyncHandler(async (req, res) => {
  const room = await Room.findById(req.params.id);
  if (!room) return res.status(404).json({ error: 'not_found', message: 'Room not found' });
  if (room.ownerId.toString() !== req.user._id.toString()) {
    return res.status(403).json({ error: 'forbidden', message: 'Only the host can end the room' });
  }

  room.isLive = false;
  room.endedAt = new Date();
  room.audienceCount = 0;
  room.handQueue = [];
  await room.save();
  res.json({ ok: true, roomId: room._id.toString() });
});

/** DELETE /api/rooms/:id/messages/:messageId — moderation. */
const deleteMessage = asyncHandler(async (req, res) => {
  const room = await Room.findById(req.params.id);
  if (!room) return res.status(404).json({ error: 'not_found', message: 'Room not found' });

  const isOwner = room.ownerId.toString() === req.user._id.toString();
  const isMod = room.moderatorIds.some((m) => m.toString() === req.user._id.toString());
  const msg = await Message.findById(req.params.messageId);
  if (!msg) return res.status(404).json({ error: 'not_found', message: 'Message not found' });

  if (!isOwner && !isMod && msg.senderId.toString() !== req.user._id.toString()) {
    return res.status(403).json({ error: 'forbidden', message: 'Not allowed' });
  }

  msg.isDeleted = true;
  await msg.save();
  res.json({ ok: true, messageId: msg._id.toString() });
});

module.exports = {
  createRoom,
  listRooms,
  getRoom,
  getMessages,
  updateRoom,
  endRoom,
  deleteMessage,
  roomState,
  hydrateSeats,
  seatView,
};
