const mongoose = require('mongoose');

const tripHistorySchema = new mongoose.Schema(
  {
    user: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    fromName: { type: String, required: true },
    toName: { type: String, required: true },
    modeSummary: { type: String, required: true },
    distanceKm: { type: Number, required: true },
    transitFareInr: { type: Number, required: true },
    privateVehicleCostInr: { type: Number, required: true },
    moneySavedInr: { type: Number, required: true },
    co2SavedKg: { type: Number, required: true },
    vehicleType: { type: String, enum: ['car_petrol', 'car_diesel', 'scooter'], default: 'car_petrol' },
  },
  { timestamps: true }
);

module.exports = mongoose.model('TripHistory', tripHistorySchema);
