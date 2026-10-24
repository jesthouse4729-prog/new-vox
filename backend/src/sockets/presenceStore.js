'use strict';

/**
 * Shared in-memory presence for live rooms.
 * DB holds the durable truth; this map answers "who is connected right now"
 * without a query on every disconnect.
 *
 * roomId -> { users: Map<userId, {user, socketId, isSeated}>, count }
 */
const rooms = new Map();

function ensureRoom(roomId) {
  if (!rooms.has(roomId)) {
    rooms.set(roomId, { users: new Map() });
  }
  return rooms.get(roomId);
}

function addParticipant(roomId, userId, payload) {
  const room = ensureRoom(roomId);
  room.users.set(String(userId), payload);
  return room;
}

function removeParticipant(roomId, userId) {
  const room = rooms.get(roomId);
  if (!room) return null;
  room.users.delete(String(userId));
  if (room.users.size === 0) rooms.delete(roomId);
  return room;
}

function getParticipant(roomId, userId) {
  const room = rooms.get(roomId);
  return room ? room.users.get(String(userId)) || null : null;
}

function listParticipants(roomId) {
  const room = rooms.get(roomId);
  return room ? [...room.users.values()] : [];
}

function countAudience(roomId) {
  return listParticipants(roomId).filter((p) => !p.isSeated).length;
}

function isHost(roomId, userId) {
  const p = getParticipant(roomId, userId);
  return !!p && p.role === 'host';
}

/** Host or moderator may moderate. */
function canModerate(roomId, userId) {
  const p = getParticipant(roomId, userId);
  return !!p && (p.role === 'host' || p.role === 'moderator');
}

/** Socket id -> (roomId, userId) reverse lookup for fast disconnect handling. */
const bySocket = new Map();
function bindSocket(socketId, roomId, userId) {
  bySocket.set(socketId, { roomId, userId: String(userId) });
}
function unbindSocket(socketId) {
  const found = bySocket.get(socketId);
  bySocket.delete(socketId);
  return found;
}

function reset() {
  rooms.clear();
  bySocket.clear();
}

module.exports = {
  ensureRoom,
  addParticipant,
  removeParticipant,
  getParticipant,
  listParticipants,
  countAudience,
  isHost,
  canModerate,
  bindSocket,
  unbindSocket,
  reset,
  rooms,
};
