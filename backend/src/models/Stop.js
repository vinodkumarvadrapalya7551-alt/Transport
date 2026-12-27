const mongoose = require('mongoose');

const localizedTextSchema = new mongoose.Schema(
  {
    en: { type: String, required: true, trim: true },
    hi: { type: String, default: '' },
    kn: { type: String, default: '' },
  },
  { _id: false }
);

const stopSchema = new mongoose.Schema(
  {
    code: { type: String, required: true, unique: true, uppercase: true, trim: true },
    name: { type: localizedTextSchema, required: true },
    type: { type: String, enum: ['bus', 'metro', 'interchange'], required: true },
    area: { type: String, default: '', trim: true },
    location: {
      type: { type: String, enum: ['Point'], default: 'Point' },
      coordinates: {
        type: [Number], // [longitude, latitude]
        required: true,
        validate: {
          validator: (v) => Array.isArray(v) && v.length === 2,
          message: 'Coordinates must be [lng, lat]',
        },
      },
    },
    lat: { type: Number, required: true },
    lng: { type: Number, required: true },
    amenities: { type: [String], default: [] },
    wheelchairAccessible: { type: Boolean, default: true },
    isSampleData: { type: Boolean, default: true },
  },
  { timestamps: true }
);

stopSchema.index({ location: '2dsphere' });
stopSchema.index({ 'name.en': 'text', area: 'text', code: 'text' });

module.exports = mongoose.model('Stop', stopSchema);
