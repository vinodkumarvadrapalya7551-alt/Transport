const mongoose = require('mongoose');

const localizedTextSchema = new mongoose.Schema(
  {
    en: { type: String, required: true, trim: true },
    hi: { type: String, default: '' },
    kn: { type: String, default: '' },
  },
  { _id: false }
);

const alertSchema = new mongoose.Schema(
  {
    title: { type: localizedTextSchema, required: true },
    message: { type: localizedTextSchema, required: true },
    severity: { type: String, enum: ['info', 'warning', 'critical'], default: 'warning' },
    mode: { type: String, enum: ['all', 'bus', 'metro'], default: 'all' },
    routeCode: { type: String, default: '', uppercase: true, trim: true },
    delayMinutes: { type: Number, default: 0 },
    active: { type: Boolean, default: true },
    expiresAt: { type: Date, default: null },
    isSampleData: { type: Boolean, default: true },
  },
  { timestamps: true }
);

module.exports = mongoose.model('Alert', alertSchema);
