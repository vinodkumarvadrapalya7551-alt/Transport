const express = require('express');
const { haversineKm, walkingMinutes } = require('../utils/geo');

const router = express.Router();

const OSRM_BASE = 'https://router.project-osrm.org/route/v1';

/**
 * Fetches a real street-following route + turn-by-turn directions from OSRM
 * (free, no API key required) for driving, walking, or cycling.
 */
async function getRoadDirections(fromLat, fromLng, toLat, toLng, profile = 'driving') {
  const safeProfile = ['driving', 'foot', 'cycling'].includes(profile) ? profile : 'driving';
  const url =
    `${OSRM_BASE}/${safeProfile}/${fromLng},${fromLat};${toLng},${toLat}` +
    `?overview=full&geometries=geojson&steps=true`;

  try {
    const resp = await fetch(url, {
      headers: { 'User-Agent': 'NammaTransit-RouteAssistant/1.0' },
      signal: AbortSignal.timeout(8000),
    });
    if (!resp.ok) throw new Error(`OSRM HTTP ${resp.status}`);
    const data = await resp.json();
    if (!data.routes || !data.routes.length) throw new Error('No road route found');

    const route = data.routes[0];
    const coords = (route.geometry?.coordinates || []).map(([lng, lat]) => ({ lat, lng }));
    const distanceKm = Number(((route.distance || 0) / 1000).toFixed(2));
    // OSRM duration is seconds; adjust walking/cycling nicely if needed
    const durationMinutes = Math.max(1, Math.round((route.duration || 0) / 60));

    const steps = [];
    for (const leg of route.legs || []) {
      for (const st of leg.steps || []) {
        const m = st.maneuver || {};
        const action = m.type ? m.type.replace(/_/g, ' ') : 'Continue';
        const mod = m.modifier ? ` ${m.modifier}` : '';
        const road = st.name ? ` onto ${st.name}` : '';
        const text =
          m.type === 'arrive'
            ? 'Arrive at destination'
            : `${action.charAt(0).toUpperCase() + action.slice(1)}${mod}${road}`.trim();
        steps.push({
          instruction: text,
          distanceMeters: Math.round(st.distance || 0),
          durationSeconds: Math.round(st.duration || 0),
        });
      }
    }

    return {
      profile: safeProfile,
      isRoadRouted: true,
      distanceKm,
      durationMinutes,
      polyline: coords,
      steps: steps.slice(0, 60),
    };
  } catch (err) {
    // Graceful fallback (e.g., trans-oceanic route or offline OSRM)
    const dist = haversineKm(fromLat, fromLng, toLat, toLng);
    const speed = safeProfile === 'foot' ? 4.5 : safeProfile === 'cycling' ? 14 : 45;
    return {
      profile: safeProfile,
      isRoadRouted: false,
      fallbackReason: err.message,
      distanceKm: dist,
      durationMinutes: safeProfile === 'foot' ? walkingMinutes(dist) : Math.max(1, Math.round((dist / speed) * 60)),
      polyline: [
        { lat: fromLat, lng: fromLng },
        { lat: toLat, lng: toLng },
      ],
      steps: [
        {
          instruction: 'Direct path estimate (road route unavailable across this distance/region).',
          distanceMeters: Math.round(dist * 1000),
          durationSeconds: Math.round((dist / speed) * 3600),
        },
      ],
    };
  }
}

// GET /api/directions?fromLat=&fromLng=&toLat=&toLng=&profile=driving|foot|cycling
router.get('/', async (req, res, next) => {
  try {
    const fromLat = Number(req.query.fromLat);
    const fromLng = Number(req.query.fromLng);
    const toLat = Number(req.query.toLat);
    const toLng = Number(req.query.toLng);
    const profile = String(req.query.profile || 'driving');

    if ([fromLat, fromLng, toLat, toLng].some((v) => Number.isNaN(v))) {
      return res.status(400).json({ error: 'Valid fromLat, fromLng, toLat, toLng are required.' });
    }
    const result = await getRoadDirections(fromLat, fromLng, toLat, toLng, profile);
    res.json(result);
  } catch (err) {
    next(err);
  }
});

module.exports = router;
module.exports.getRoadDirections = getRoadDirections;
