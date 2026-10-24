'use strict';

/** Seat layout rules for a voice room. */
const SEATS = {
  HOST_INDEX: 0, // index 0 is always the owner/host
  SPEAKER_SEAT_COUNT: 9, // total seats incl. host => 8 guest speaker slots
  MAX_ROOM_CAPACITY: 500,
};

/** Roles a participant can hold inside a room. */
const ROOM_ROLE = {
  HOST: 'host', // owner of the room
  MODERATOR: 'moderator', // co-host / admin
  SPEAKER: 'speaker', // seated
  AUDIENCE: 'audience', // listening only
};

/** Moderation actions the host may perform. */
const MODERATION_ACTION = {
  MUTE: 'mute',
  UNMUTE: 'unmute',
  KICK: 'kick',
  INVITE_SEAT: 'invite_seat', // host pulls audience onto a seat
  REMOVE_SEAT: 'remove_seat', // host pulls a speaker off a seat
  MOVE_SEAT: 'move_seat',
  MAKE_MODERATOR: 'make_moderator',
  REMOVE_MODERATOR: 'remove_moderator',
};

/** Socket.io channel names. */
const EVENTS = {
  // client -> server
  JOIN_ROOM: 'room:join',
  LEAVE_ROOM: 'room:leave',
  RAISE_HAND: 'seat:raise_hand',
  LOWER_HAND: 'seat:lower_hand',
  APPROVE_HAND: 'seat:approve',
  DECLINE_HAND: 'seat:decline',
  INVITE_SEAT: 'seat:invite',
  LEAVE_SEAT: 'seat:leave',
  MOVE_SEAT: 'seat:move',
  MODERATE: 'room:moderate',
  SEND_CHAT: 'chat:send',
  TYPING: 'chat:typing',
  SEND_GIFT: 'gift:send',
  PRESENCE_SYNC: 'presence:sync',

  // server -> client
  ROOM_STATE: 'room:state',
  SEAT_UPDATED: 'seat:updated',
  HAND_QUEUE_UPDATED: 'hand:queue',
  USER_JOINED: 'user:joined',
  USER_LEFT: 'user:left',
  USER_MUTED: 'user:muted',
  USER_KICKED: 'user:kicked',
  KICKED: 'room:kicked',
  SPEAKING: 'voice:speaking',
  CHAT_MESSAGE: 'chat:message',
  CHAT_DELETED: 'chat:deleted',
  TYPING_UPDATE: 'chat:typing',
  GIFT_SENT: 'gift:sent',
  GIFT_COMBOS: 'gift:combo',
  WALLET_UPDATED: 'wallet:updated',
  EARNINGS_UPDATED: 'earnings:updated',
  ROOM_THEME_UPDATED: 'room:theme',
  ENTRY_EFFECT: 'user:entry_effect',
  NOTIFICATION: 'app:notification',
  ERROR: 'app:error',
};

module.exports = { SEATS, ROOM_ROLE, MODERATION_ACTION, EVENTS };
