const { haversineKm, walkingMinutes, calculateSavings } = require('./geo');

const NOMINATIM_BASE = 'https://nominatim.openstreetmap.org/search';
const BENGALURU_CENTER = { lat: 12.9716, lng: 77.5946 };

// Simple in-memory cache so repeated queries are instant & polite to Nominatim
const geocodeCache = new Map();

/**
 * Searches any location in the world using OpenStreetMap Nominatim.
 */
async function searchWorldLocations(query, { lang = 'en', limit = 8 } = {}) {
  const q = String(query || '').trim();
  if (q.length < 2) return [];

  const cacheKey = `${lang}:${limit}:${q.toLowerCase()}`;
  const cached = geocodeCache.get(cacheKey);
  if (cached && Date.now() - cached.at < 1000 * 60 * 10) {
    return cached.data;
  }

  const params = new URLSearchParams({
    q,
    format: 'jsonv2',
    limit: String(Math.min(12, Math.max(1, limit))),
    addressdetails: '1',
    'accept-language': lang === 'hi' ? 'hi,en' : lang === 'kn' ? 'kn,en' : 'en',
  });

  const resp = await fetch(`${NOMINATIM_BASE}?${params.toString()}`, {
    headers: {
      'User-Agent': 'NammaTransit-RouteAssistant/1.0 (educational-project)',
      Accept: 'application/json',
    },
    signal: AbortSignal.timeout(8000),
  });

  if (!resp.ok) {
    throw new Error(`Geocoding service returned HTTP ${resp.status}`);
  }

  const rows = await resp.json();
  const mapped = (Array.isArray(rows) ? rows : []).map((r) => {
    const addr = r.address || {};
    const shortName =
      r.name ||
      addr.city ||
      addr.town ||
      addr.village ||
      addr.suburb ||
      (r.display_name || '').split(',')[0].trim();
    const country = addr.country || '';
    const areaParts = [
      addr.suburb || addr.neighbourhood || addr.city_district || '',
      addr.city || addr.town || addr.village || addr.state || '',
      country,
    ].filter(Boolean);

    return {
      id: `world_${r.place_id}`,
      code: (addr.country_code || 'WLD').toUpperCase(),
      name: { en: shortName || r.display_name, hi: shortName || r.display_name, kn: shortName || r.display_name },
      displayName: r.display_name,
      area: areaParts.slice(0, 3).join(', '),
      type: r.type || r.category || 'place',
      source: 'world',
      lat: Number(r.lat),
      lng: Number(r.lon),
      amenities: [],
      wheelchairAccessible: true,
    };
  });

  geocodeCache.set(cacheKey, { at: Date.now(), data: mapped });
  return mapped;
}

function isNearBengaluru(lat, lng) {
  return haversineKm(lat, lng, BENGALURU_CENTER.lat, BENGALURU_CENTER.lng) <= 45;
}

/**
 * Generates estimated multi-modal route options between any two locations on Earth
 * when at least one endpoint lies outside the seeded local Bengaluru transit graph.
 */
function planGlobalJourney(fromLoc, toLoc, { sort = 'fastest', vehicleType = 'car_petrol' } = {}) {
  const straightKm = haversineKm(fromLoc.lat, fromLoc.lng, toLoc.lat, toLoc.lng);
  const roadKm = Number(Math.max(0.2, straightKm * (straightKm > 500 ? 1.08 : 1.24)).toFixed(2));

  const makeStopObj = (loc, fallbackId) => ({
    id: loc.id || fallbackId,
    code: loc.code || 'LOC',
    name: typeof loc.name === 'string' ? { en: loc.name, hi: loc.name, kn: loc.name } : loc.name,
    lat: Number(loc.lat),
    lng: Number(loc.lng),
  });

  const fromObj = makeStopObj(fromLoc, 'from_world');
  const toObj = makeStopObj(toLoc, 'to_world');
  const polyline = [
    { lat: fromObj.lat, lng: fromObj.lng },
    { lat: toObj.lat, lng: toObj.lng },
  ];

  const options = [];

  const pushOpt = (category, mode, routeCode, routeTitle, colorHex, speedKmh, fareInr, extraTransferMin = 0, transfers = 0) => {
    const durationMinutes = Math.max(2, Math.round((roadKm / speedKmh) * 60) + extraTransferMin);
    const legs = [
      {
        mode,
        routeCode,
        routeName: { en: routeTitle, hi: routeTitle, kn: routeTitle },
        operator: 'Global Estimate (Sample)',
        colorHex,
        fromStop: fromObj,
        toStop: toObj,
        stopCount: 2,
        intermediateStops: [],
        distanceKm: roadKm,
        durationMinutes,
        fareInr,
        nextDepartureMinutes: mode === 'walk' ? 0 : 10,
        frequencyMinutes: mode === 'walk' ? 0 : 20,
        polyline,
      },
    ];
    const savings = calculateSavings(legs, roadKm, fareInr, vehicleType);
    options.push({
      id: `glob_${options.length + 1}`,
      category,
      durationMinutes,
      transferWaitMinutes: extraTransferMin,
      distanceKm: roadKm,
      fareInr,
      transfers,
      modes: [mode],
      legs,
      savings,
      isGlobalEstimate: true,
    });
  };

  if (straightKm <= 35) {
    // City / local-range estimate anywhere in the world
    pushOpt('metro', 'metro', 'METRO/RAIL', 'Local Rail / Metro (Estimate)', '#7B1FA2', 32, Math.min(180, Math.max(15, Math.round(roadKm * 4.5))));
    pushOpt('bus', 'bus', 'BUS', 'City Bus (Estimate)', '#1565C0', 18, Math.min(120, Math.max(10, Math.round(roadKm * 2.5))));
    pushOpt('combined', 'metro', 'MIXED', 'Walk + Transit Combined (Estimate)', '#00897B', 24, Math.min(150, Math.max(12, Math.round(roadKm * 3.5))), 6, 1);
    pushOpt('walk', 'walk', 'WALK', 'Walking', '#2E7D32', 4.5, 0);
  } else if (straightKm <= 600) {
    // Regional / intercity estimate
    pushOpt('metro', 'metro', 'RAIL', 'Express Rail / Train (Estimate)', '#7B1FA2', 75, Math.round(120 + roadKm * 1.4), 10, 0);
    pushOpt('bus', 'bus', 'COACH', 'Intercity Bus / Coach (Estimate)', '#1565C0', 52, Math.round(80 + roadKm * 1.25), 10, 0);
    pushOpt('combined', 'bus', 'MIXED', 'Local Transit + Coach (Estimate)', '#00897B', 58, Math.round(100 + roadKm * 1.35), 25, 1);
  } else {
    // Long-distance / international estimate
    const airFare = Math.round(3500 + straightKm * 4.8);
    const railFare = Math.round(450 + roadKm * 1.2);
    pushOpt('combined', 'metro', 'AIR/LINK', 'Flight + Airport Transit (Estimate)', '#00897B', 720, airFare, 120, 1);
    if (straightKm <= 3500) {
      pushOpt('metro', 'metro', 'RAIL', 'Long-Distance Rail (Estimate)', '#7B1FA2', 85, railFare, 30, 1);
      pushOpt('bus', 'bus', 'COACH', 'Long-Distance Coach (Estimate)', '#1565C0', 55, Math.round(350 + roadKm * 1.05), 45, 2);
    }
  }

  if (sort === 'cheapest') {
    options.sort((a, b) => {
      const aLongWalk = a.category === 'walk' && a.distanceKm > 8 ? 1 : 0;
      const bLongWalk = b.category === 'walk' && b.distanceKm > 8 ? 1 : 0;
      if (aLongWalk !== bLongWalk) return aLongWalk - bLongWalk;
      return a.fareInr - b.fareInr || a.durationMinutes - b.durationMinutes;
    });
  } else if (sort === 'fewest_transfers') {
    options.sort((a, b) => a.transfers - b.transfers || a.durationMinutes - b.durationMinutes);
  } else {
    options.sort((a, b) => a.durationMinutes - b.durationMinutes || a.fareInr - b.fareInr);
  }

  return options.map((opt, idx) => ({ ...opt, id: `opt_${idx + 1}`, recommended: idx === 0 }));
}

module.exports = { searchWorldLocations, isNearBengaluru, planGlobalJourney };
