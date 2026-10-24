'use strict';

const mongoose = require('mongoose');

const { Schema, model } = mongoose;

/** In-room text chat message (also holds stickers & animated emoji). */
const messageSchema = new Schema(
  {
    roomId: { type: Schema.Types.ObjectId, ref: 'Room', required: true, index: true },
    senderId: { type: Schema.Types.ObjectId, ref: 'User', required: true, index: true },

    type: {
      type: String,
      enum: ['text', 'sticker', 'emoji', 'system', 'gift'],
      default: 'text',
    },
    /** Raw text for `text`, sticker id for `sticker`, emoji key for `emoji`. */
    body: { type: String, required: true, maxlength: 500 },
    /** Optional asset key for animated stickers/emoji. */
    assetUrl: { type: String, default: null },
    /** Pre-resolved sender snapshot so rendering never blocks on a join. */
    senderName: { type: String, default: '' },
    senderAvatar: { type: String, default: '' },
    senderFrame: { type: String, default: 'frame_none' },
    senderRole: { type: String, default: 'audience' },

    isDeleted: { type: Boolean, default: false },
    deletedFor: [{ type: Schema.Types.ObjectId, ref: 'User' }], // shadow-ban per user
  },
  { timestamps: true }
);

messageSchema.index({ roomId: 1, createdAt: -1 });

module.exports = model('Message', messageSchema);
