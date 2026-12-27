const express = require('express');
const Stop = require('../models/Stop');
const Route = require('../models/Route');
const { haversineKm, walkingMinutes, compassDirection } = require('../utils/geo');

const router = express.Router();

// GET /api/stops?q=&type=bus|metro|interchange&lat=&lng=&limit=
router.get('/', async (req, res, next) => {
  try {
    const { q, type, lat, lng, limit } = req.query;
    const filter = {};
    if (type && ['bus', 'metro', 'interchange'].includes(type)) {
      filter.type = type;
    }
    if (q && String(q).trim()) {
      const regex = new RegExp(String(q).trim().replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'i');
      filter.$or = [
        { code: regex },
        { area: regex },
        { 'name.en': regex },
        { 'name.hi': regex },
        { 'name.kn': regex },
      ];
    }

    let stops = await Stop.find(filter).sort({ 'name.en': 1 }).lean();

    const userLat = lat !== undefined ? Number(lat) : null;
    const userLng = lng !== undefined ? Number(lng) : null;

    stops = stops.map((s) => {
      const base = {
        id: s._id.toString(),
        code: s.code,
        name: s.name,
        type: s.type,
        area: s.area,
        lat: s.lat,
        lng: s.lng,
        amenities: s.amenities,
        wheelchairAccessible: s.wheelchairAccessible,
        isSampleData: s.isSampleData,
      };
      if (userLat !== null && userLng !== null && !Number.isNaN(userLat) && !Number.isNaN(userLng)) {
        const distanceKm = haversineKm(userLat, userLng, s.lat, s.lng);
        return {
          ...base,
          distanceKm,
          walkingMinutes: walkingMinutes(distanceKm),
          direction: compassDirection(userLat, userLng, s.lat, s.lng),
        };
      }
      return base;
    });

    if (userLat !== null && userLng !== null && !Number.isNaN(userLat) && !Number.isNaN(userLng)) {
      stops.sort((a, b) => a.distanceKm - b.distanceKm);
    }

    if (limit && Number(limit) > 0) {
      stops = stops.slice(0, Number(limit));
    }

    res.json({ stops });
  } catch (err) {
    next(err);
  }
});

// GET /api/stops/:id
router.get('/:id', async (req, res, next) => {
  try {
    const stop = await Stop.findById(req.params.id).lean();
    if (!stop) {
      return res.status(404).json({ error: 'Stop not found.' });
    }
    const servingRoutes = await Route.find({ 'stops.stop': stop._id, active: true })
      .select('code name mode operator colorHex schedule fare')
      .lean();

    res.json({
      stop: {
        id: stop._id.toString(),
        code: stop.code,
        name: stop.name,
        type: stop.type,
        area: stop.area,
        lat: stop.lat,
        lng: stop.lng,
        amenities: stop.amenities,
        wheelchairAccessible: stop.wheelchairAccessible,
        isSampleData: stop.isSampleData,
      },
      routes: servingRoutes.map((r) => ({
        id: r._id.toString(),
        code: r.code,
        name: r.name,
        mode: r.mode,
        operator: r.operator,
        colorHex: r.colorHex,
        schedule: r.schedule,
        fare: r.fare,
      })),
    });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
