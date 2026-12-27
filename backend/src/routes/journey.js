const express = require('express');
const Stop = require('../models/Stop');
const Route = require('../models/Route');
const Alert = require('../models/Alert');
const { planJourneys } = require('../utils/routing');
const { haversineKm, PRIVATE_VEHICLE_RATES } = require('../utils/geo');
const { isNearBengaluru, planGlobalJourney } = require('../utils/geocode');

const router = express.Router();

async function resolveStop({ stopId, lat, lng, name }) {
  if (stopId && !String(stopId).startsWith('world_')) {
    try {
      const found = await Stop.findById(stopId).lean();
      if (found) return { stop: found, isWorld: false };
    } catch (_) {}
  }
  if (lat !== undefined && lng !== undefined) {
    const nLat = Number(lat);
    const nLng = Number(lng);
    if (!Number.isNaN(nLat) && !Number.isNaN(nLng)) {
      if (!isNearBengaluru(nLat, nLng)) {
        return {
          stop: {
            id: stopId || `world_${nLat}_${nLng}`,
            code: 'WLD',
            name: { en: name || `${nLat.toFixed(3)}, ${nLng.toFixed(3)}`, hi: name || '', kn: name || '' },
            lat: nLat,
            lng: nLng,
          },
          isWorld: true,
        };
      }
      const allStops = await Stop.find({}).lean();
      let best = null;
      let bestDist = Infinity;
      for (const s of allStops) {
        const d = haversineKm(nLat, nLng, s.lat, s.lng);
        if (d < bestDist) {
          bestDist = d;
          best = s;
        }
      }
      if (best && bestDist <= 15) {
        return { stop: best, isWorld: false };
      }
      return {
        stop: {
          id: stopId || `world_${nLat}_${nLng}`,
          code: 'LOC',
          name: { en: name || `${nLat.toFixed(3)}, ${nLng.toFixed(3)}`, hi: name || '', kn: name || '' },
          lat: nLat,
          lng: nLng,
        },
        isWorld: true,
      };
    }
  }
  return null;
}

// POST /api/journey/plan
router.post('/plan', async (req, res, next) => {
  try {
    const {
      fromStopId,
      toStopId,
      fromLat,
      fromLng,
      fromName,
      toLat,
      toLng,
      toName,
      sort = 'fastest',
      vehicleType = 'car_petrol',
    } = req.body;

    const fromRes = await resolveStop({ stopId: fromStopId, lat: fromLat, lng: fromLng, name: fromName });
    const toRes = await resolveStop({ stopId: toStopId, lat: toLat, lng: toLng, name: toName });

    if (!fromRes || !toRes) {
      return res.status(400).json({ error: 'Please select valid start and destination locations.' });
    }

    const fromStop = fromRes.stop;
    const toStop = toRes.stop;

    if (
      haversineKm(fromStop.lat, fromStop.lng, toStop.lat, toStop.lng) < 0.05 &&
      String(fromStop._id || fromStop.id) === String(toStop._id || toStop.id)
    ) {
      return res.status(400).json({ error: 'Start and destination must be different locations.' });
    }

    let options;
    let isGlobal = fromRes.isWorld || toRes.isWorld;
    let alerts = [];

    if (isGlobal) {
      options = planGlobalJourney(fromStop, toStop, { sort, vehicleType });
    } else {
      const routes = await Route.find({ active: true }).populate('stops.stop').lean();
      options = planJourneys(fromStop, toStop, routes, { sort, vehicleType });

      const usedCodes = new Set();
      for (const opt of options) {
        for (const leg of opt.legs) {
          if (leg.routeCode && leg.routeCode !== 'WALK') usedCodes.add(leg.routeCode);
        }
      }
      alerts = await Alert.find({
        active: true,
        $or: [{ routeCode: { $in: [...usedCodes] } }, { routeCode: '' }],
      })
        .sort({ createdAt: -1 })
        .lean();
    }

    res.json({
      isGlobalEstimate: isGlobal,
      fromStop: {
        id: (fromStop._id || fromStop.id).toString(),
        code: fromStop.code,
        name: fromStop.name,
        lat: fromStop.lat,
        lng: fromStop.lng,
      },
      toStop: {
        id: (toStop._id || toStop.id).toString(),
        code: toStop.code,
        name: toStop.name,
        lat: toStop.lat,
        lng: toStop.lng,
      },
      sort,
      vehicleType,
      vehicleRates: PRIVATE_VEHICLE_RATES,
      options,
      alerts: alerts.map((a) => ({
        id: a._id.toString(),
        title: a.title,
        message: a.message,
        severity: a.severity,
        mode: a.mode,
        routeCode: a.routeCode,
        delayMinutes: a.delayMinutes,
      })),
    });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
