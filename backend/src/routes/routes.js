const express = require('express');
const Route = require('../models/Route');

const router = express.Router();

function formatRoute(r) {
  return {
    id: r._id.toString(),
    code: r.code,
    name: r.name,
    mode: r.mode,
    operator: r.operator,
    colorHex: r.colorHex,
    description: r.description,
    schedule: r.schedule,
    fare: r.fare,
    active: r.active,
    isSampleData: r.isSampleData,
    stops: (r.stops || [])
      .filter((entry) => entry.stop)
      .sort((a, b) => a.order - b.order)
      .map((entry) => ({
        order: entry.order,
        cumulativeDistanceKm: entry.cumulativeDistanceKm,
        cumulativeMinutes: entry.cumulativeMinutes,
        stop: {
          id: entry.stop._id.toString(),
          code: entry.stop.code,
          name: entry.stop.name,
          type: entry.stop.type,
          area: entry.stop.area,
          lat: entry.stop.lat,
          lng: entry.stop.lng,
          wheelchairAccessible: entry.stop.wheelchairAccessible,
        },
      })),
  };
}

// GET /api/routes?mode=bus|metro&q=&includeInactive=true
router.get('/', async (req, res, next) => {
  try {
    const { mode, q, includeInactive } = req.query;
    const filter = includeInactive === 'true' ? {} : { active: true };
    if (mode && ['bus', 'metro'].includes(mode)) {
      filter.mode = mode;
    }
    if (q && String(q).trim()) {
      const regex = new RegExp(String(q).trim().replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'i');
      filter.$or = [
        { code: regex },
        { 'name.en': regex },
        { 'name.hi': regex },
        { 'name.kn': regex },
        { description: regex },
      ];
    }

    const routes = await Route.find(filter)
      .populate('stops.stop')
      .sort({ mode: -1, code: 1 })
      .lean();

    res.json({ routes: routes.map(formatRoute) });
  } catch (err) {
    next(err);
  }
});

// GET /api/routes/:id
router.get('/:id', async (req, res, next) => {
  try {
    const route = await Route.findById(req.params.id).populate('stops.stop').lean();
    if (!route) {
      return res.status(404).json({ error: 'Route not found.' });
    }
    res.json({ route: formatRoute(route) });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
