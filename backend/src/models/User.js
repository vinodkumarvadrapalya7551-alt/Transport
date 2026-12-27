const mongoose = require('mongoose');

const favoriteRouteSchema = new mongoose.Schema(
  {
    label: { type: String, required: true, trim: true },
    fromStopId: { type: mongoose.Schema.Types.ObjectId, ref: 'Stop', required: true },
    toStopId: { type: mongoose.Schema.Types.ObjectId, ref: 'Stop', required: true },
    fromName: { type: String, required: true },
    toName: { type: String, required: true },
    preferredMode: { type: String, enum: ['all', 'bus', 'metro', 'combined'], default: 'all' },
    estimatedFare: { type: Number, default: 0 },
    estimatedMinutes: { type: Number, default: 0 },
    createdAt: { type: Date, default: Date.now },
  },
  { _id: true }
);

const userSchema = new mongoose.Schema(
  {
    name: { type: String, required: true, trim: true },
    email: { type: String, required: true, unique: true, lowercase: true, trim: true },
    passwordHash: { type: String, required: true },
    role: { type: String, enum: ['user', 'admin'], default: 'user' },
    language: { type: String, enum: ['en', 'hi', 'kn'], default: 'en' },
    largeText: { type: Boolean, default: false },
    favorites: { type: [favoriteRouteSchema], default: [] },
    totalTripsLogged: { type: Number, default: 0 },
    totalDistanceKm: { type: Number, default: 0 },
    totalMoneySavedInr: { type: Number, default: 0 },
    totalCo2SavedKg: { type: Number, default: 0 },
  },
  { timestamps: true }
);

module.exports = mongoose.model('User', userSchema);
