const mongoose = require('mongoose');

const localizedTextSchema = new mongoose.Schema(
  {
    en: { type: String, required: true, trim: true },
    hi: { type: String, default: '' },
    kn: { type: String, default: '' },
  },
  { _id: false }
);

const routeStopSchema = new mongoose.Schema(
  {
    stop: { type: mongoose.Schema.Types.ObjectId, ref: 'Stop', required: true },
    order: { type: Number, required: true },
    cumulativeDistanceKm: { type: Number, required: true, default: 0 },
    cumulativeMinutes: { type: Number, required: true, default: 0 },
  },
  { _id: false }
);

const scheduleSchema = new mongoose.Schema(
  {
    firstDeparture: { type: String, default: '05:30' },
    lastDeparture: { type: String, default: '23:00' },
    frequencyMinutes: { type: Number, default: 10 },
    peakFrequencyMinutes: { type: Number, default: 6 },
    sampleDepartures: { type: [String], default: [] },
    daysOfOperation: { type: String, default: 'Daily' },
  },
  { _id: false }
);

const fareRuleSchema = new mongoose.Schema(
  {
    baseFare: { type: Number, required: true, default: 10 },
    perKmRate: { type: Number, required: true, default: 2 },
    maxFare: { type: Number, required: true, default: 60 },
  },
  { _id: false }
);

const routeSchema = new mongoose.Schema(
  {
    code: { type: String, required: true, unique: true, uppercase: true, trim: true },
    name: { type: localizedTextSchema, required: true },
    mode: { type: String, enum: ['bus', 'metro'], required: true },
    operator: { type: String, default: 'BMTC' },
    colorHex: { type: String, default: '#1565C0' },
    description: { type: String, default: '' },
    stops: { type: [routeStopSchema], default: [] },
    schedule: { type: scheduleSchema, default: () => ({}) },
    fare: { type: fareRuleSchema, default: () => ({}) },
    active: { type: Boolean, default: true },
    isSampleData: { type: Boolean, default: true },
  },
  { timestamps: true }
);

module.exports = mongoose.model('Route', routeSchema);
