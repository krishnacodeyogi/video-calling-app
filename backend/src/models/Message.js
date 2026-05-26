const mongoose = require('mongoose');

const messageSchema = new mongoose.Schema(
  {
    roomId: { type: String, required: true, index: true },
    sender: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    receiver: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    body: { type: String, required: true, trim: true, maxlength: 4000 },

    // delivery / read tracking
    delivered: { type: Boolean, default: false },
    read: { type: Boolean, default: false, index: true },
    readAt: { type: Date, default: null },

    // Optional client-generated id (idempotency / optimistic UI reconciliation)
    clientMsgId: { type: String, default: null, index: true },
  },
  { timestamps: true }
);

// Compound index — single most important query: "give me the last N messages of this room, newest first"
messageSchema.index({ roomId: 1, createdAt: -1 });

module.exports = mongoose.model('Message', messageSchema);
