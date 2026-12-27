const express = require('express');
const Stop = require('../models/Stop');
const { searchWorldLocations } = require('../utils/geocode');

const router = express.Router();

// GET /api/geocode?q=London&scope=world|local|all&lang=en
router.get('/', async (req, res, next) => {
  try {
    const q = String(req.query.q || '').trim();
    const scope = String(req.query.scope || 'all');
    const lang = String(req.query.lang || 'en');

    if (q.length < 2) {
      return res.json({ results: [] });
    }

    const results = [];

    // 1. Local transit stops matching query
    if (scope === 'local' || scope === 'all') {
      const regex = new RegExp(q.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'i');
      const localStops = await Stop.find({
        $or: [
          { code: regex },
          { area: regex },
          { 'name.en': regex },
          { 'name.hi': regex },
          { 'name.kn': regex },
        ],
      })
        .limit(8)
        .lean();

      for (const s of localStops) {
        results.push({
          id: s._id.toString(),
          code: s.code,
          name: s.name,
          displayName: `${s.name.en} — ${s.area} (Bengaluru Transit Stop)`,
          area: s.area,
          type: s.type,
          source: 'transit',
          lat: s.lat,
          lng: s.lng,
          amenities: s.amenities,
          wheelchairAccessible: s.wheelchairAccessible,
        });
      }
    }

    // 2. Worldwide locations via OpenStreetMap Nominatim
    if (scope === 'world' || scope === 'all') {
      try {
        const worldResults = await searchWorldLocations(q, { lang, limit: 8 });
        results.push(...worldResults);
      } catch (geoErr) {
        console.warn('[Geocode Warning]', geoErr.message);
      }
    }

    res.json({ query: q, scope, results });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
