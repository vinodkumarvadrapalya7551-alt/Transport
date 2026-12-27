const mongoose = require('mongoose');

const localizedTextSchema = new mongoose.Schema(
  {
    en: { type: String, required: true, trim: true },
    hi: { type: String, default: '' },
    kn: { type: String, default: '' },
  },
  { _id: false }
);

const facilitySchema = new mongoose.Schema(
  {
    name: { type: localizedTextSchema, required: true },
    type: {
      type: String,
      enum: ['bus_stop', 'metro_station', 'auto_stand', 'taxi_stand', 'parking'],
      required: true,
    },
    address: { type: String, default: '', trim: true },
    location: {
      type: { type: String, enum: ['Point'], default: 'Point' },
      coordinates: { type: [Number], required: true }, // [lng, lat]
    },
    lat: { type: Number, required: true },
    lng: { type: Number, required: true },
    openHours: { type: String, default: '24/7' },
    capacity: { type: String, default: '' },
    notes: { type: String, default: '' },
    stopCode: { type: String, default: '', uppercase: true, trim: true },
    isSampleData: { type: Boolean, default: true },
  },
  { timestamps: true }
);

facilitySchema.index({ location: '2dsphere' });

module.exports = mongoose.model('Facility', facilitySchema);
