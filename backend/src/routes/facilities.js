const express = require('express');
const Facility = require('../models/Facility');
const { haversineKm, walkingMinutes, compassDirection } = require('../utils/geo');

const router = express.Router();

// GET /api/facilities/nearby?lat=&lng=&type=all|bus_stop|metro_station|auto_stand|taxi_stand|parking&radiusKm=15
router.get('/nearby', async (req, res, next) => {
  try {
    const lat = req.query.lat !== undefined ? Number(req.query.lat) : 12.9716;
    const lng = req.query.lng !== undefined ? Number(req.query.lng) : 77.5946;
    const type = req.query.type;
    const radiusKm = req.query.radiusKm !== undefined ? Number(req.query.radiusKm) : 30;

    const filter = {};
    if (type && type !== 'all' && ['bus_stop', 'metro_station', 'auto_stand', 'taxi_stand', 'parking'].includes(type)) {
      filter.type = type;
    }

    const docs = await Facility.find(filter).lean();
    const results = docs
      .map((f) => {
        const distanceKm = haversineKm(lat, lng, f.lat, f.lng);
        return {
          id: f._id.toString(),
          name: f.name,
          type: f.type,
          address: f.address,
          lat: f.lat,
          lng: f.lng,
          openHours: f.openHours,
          capacity: f.capacity,
          notes: f.notes,
          stopCode: f.stopCode,
          distanceKm,
          walkingMinutes: walkingMinutes(distanceKm),
          direction: compassDirection(lat, lng, f.lat, f.lng),
          isSampleData: f.isSampleData,
        };
      })
      .filter((f) => f.distanceKm <= radiusKm)
      .sort((a, b) => a.distanceKm - b.distanceKm);

    res.json({
      origin: { lat, lng },
      facilities: results,
    });
  } catch (err) {
    next(err);
  }
});

// GET /api/facilities
router.get('/', async (req, res, next) => {
  try {
    const docs = await Facility.find({}).sort({ type: 1, 'name.en': 1 }).lean();
    res.json({
      facilities: docs.map((f) => ({
        id: f._id.toString(),
        name: f.name,
        type: f.type,
        address: f.address,
        lat: f.lat,
        lng: f.lng,
        openHours: f.openHours,
        capacity: f.capacity,
        notes: f.notes,
        stopCode: f.stopCode,
        isSampleData: f.isSampleData,
      })),
    });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
