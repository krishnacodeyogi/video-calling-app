const mongoose = require('mongoose');

const userSchema = new mongoose.Schema(
  {
    googleId: { type: String, required: true, unique: true, index: true },
    name: { type: String, required: true, trim: true },
    email: { type: String, required: true, unique: true, lowercase: true, index: true },
    profilePicture: { type: String, default: '' },

    fcmToken: { type: String, default: null, index: true },

    isOnline: { type: Boolean, default: false, index: true },
    lastSeen: { type: Date, default: Date.now },

    // Single-active-socket model: if user logs in from a new device, we overwrite this.
    socketId: { type: String, default: null },
  },
  { timestamps: true }
);

userSchema.methods.toClientJSON = function toClientJSON() {
  return {
    _id: this._id,
    name: this.name,
    email: this.email,
    profilePicture: this.profilePicture,
    isOnline: this.isOnline,
    lastSeen: this.lastSeen,
  };
};

module.exports = mongoose.model('User', userSchema);
