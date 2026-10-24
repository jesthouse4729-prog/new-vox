'use strict';

const { authenticateSocket } = require('../middleware/auth');
const { EVENTS } = require('../config/constants');
const presence = require('./presenceStore');

const registerRoomHandlers = require('./roomHandlers');
const registerGiftHandlers = require('./giftHandlers');
const registerChatHandlers = require('./chatHandlers');

/**
 * Socket.io wiring.
 *  - JWT on the handshake (`auth.token`)
 *  - one namespace-less server, rooms addressed as `room:<id>`
 */
function initSockets(io) {
  io.use(authenticateSocket);

  io.on('connection', (socket) => {
    console.log(`[socket] connected ${socket.user.username} (${socket.id})`);

    // Track every room this socket is in for cleanup on disconnect.
    socket.data.roomId = null;
    socket.data.role = null;

    socket.emit(EVENTS.NOTIFICATION, {
      kind: 'connected',
      user: socket.user.publicProfile(),
      message: 'Connected to voice cluster',
    });

    registerRoomHandlers(io, socket);
    registerGiftHandlers(io, socket);
    registerChatHandlers(io, socket);

    /** Optional multi-tab presence sync. */
    socket.on('disconnecting', () => {
      for (const room of socket.rooms) {
        if (room.startsWith('room:')) socket.to(room).emit(EVENTS.NOTIFICATION, { kind: 'leaving', user: socket.user.username });
      }
    });

    socket.on('disconnect', (reason) => {
      console.log(`[socket] disconnected ${socket.user.username} (${reason})`);
    });
  });

  // Health snapshot for ops dashboards.
  setInterval(() => {
    const snapshot = [...presence.rooms.entries()].map(([roomId, r]) => ({
      roomId,
      connected: r.users.size,
      seated: [...r.users.values()].filter((u) => u.isSeated).length,
    }));
    io.to('ops:health').emit('ops:rooms', snapshot);
  }, 10000);

  return io;
}

module.exports = { initSockets, presence };
