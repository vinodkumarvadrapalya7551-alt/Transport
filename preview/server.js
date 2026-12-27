/**
 * Zero-dependency Live Web Preview Server for NammaTransit
 * --------------------------------------------------------
 * Reuses the real Bengaluru sample data, geo math, and multi-modal routing
 * engine from backend/src/ so the user can open and interact with the web app
 * immediately at http://localhost:8080 without installing Flutter or MongoDB.
 */

const http = require('http');
const fs = require('fs');
const path = require('path');

const {
  CITY_NAME,
  CITY_CENTER,
  SAMPLE_STOPS,
  SAMPLE_ROUTES,
  SAMPLE_FACILITIES,
  SAMPLE_ALERTS,
} = require('../backend/src/data/seedData');
const { haversineKm, walkingMinutes, compassDirection, PRIVATE_VEHICLE_RATES } = require('../backend/src/utils/geo');
const { planJourneys } = require('../backend/src/utils/routing');
const { searchWorldLocations, isNearBengaluru, planGlobalJourney } = require('../backend/src/utils/geocode');
const { getRoadDirections } = require('../backend/src/routes/directions');

// Build in-memory database matching the MongoDB API shape
let nextId = 100;
const genId = (prefix) => `${prefix}_${++nextId}`;

const stops = SAMPLE_STOPS.map((s, i) => ({
  ...s,
  _id: `stop_${i + 1}`,
  id: `stop_${i + 1}`,
  isSampleData: true,
}));
const stopByCode = () => new Map(stops.map((s) => [s.code, s]));

const initMap = stopByCode();
const routes = SAMPLE_ROUTES.map((r, i) => ({
  ...r,
  _id: `route_${i + 1}`,
  id: `route_${i + 1}`,
  active: true,
  isSampleData: true,
  stops: r.stops.map((st, idx) => ({
    stop: initMap.get(st.code),
    order: idx + 1,
    cumulativeDistanceKm: st.km,
    cumulativeMinutes: st.min,
  })),
}));

const facilities = SAMPLE_FACILITIES.map((f, i) => ({
  ...f,
  _id: `fac_${i + 1}`,
  id: `fac_${i + 1}`,
  isSampleData: true,
}));

const alerts = SAMPLE_ALERTS.map((a, i) => ({
  ...a,
  _id: `alert_${i + 1}`,
  id: `alert_${i + 1}`,
  active: true,
  isSampleData: true,
}));

const maj = initMap.get('MAJ');
const wfd = initMap.get('WFD');
const jyn = initMap.get('JYN');
const ecy = initMap.get('ECY');

const users = [
  {
    id: 'user_1',
    name: 'Demo Commuter',
    email: 'user@transit.demo',
    password: 'user123',
    role: 'user',
    favorites: [
      {
        id: 'fav_1',
        label: 'Home to Whitefield Office',
        fromStopId: maj.id,
        toStopId: wfd.id,
        fromName: maj.name.en,
        toName: wfd.name.en,
        estimatedFare: 60,
        estimatedMinutes: 43,
      },
      {
        id: 'fav_2',
        label: 'South City Weekend',
        fromStopId: jyn.id,
        toStopId: ecy.id,
        fromName: jyn.name.en,
        toName: ecy.name.en,
        estimatedFare: 35,
        estimatedMinutes: 62,
      },
    ],
    totalTripsLogged: 14,
    totalMoneySavedInr: 1620,
    totalCo2SavedKg: 27.9,
  },
  {
    id: 'user_2',
    name: 'Transit Admin',
    email: 'admin@transit.demo',
    password: 'admin123',
    role: 'admin',
    favorites: [],
    totalTripsLogged: 0,
    totalMoneySavedInr: 0,
    totalCo2SavedKg: 0,
  },
];

function sendJson(res, status, data) {
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization',
    'Access-Control-Allow-Methods': 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
  });
  res.end(JSON.stringify(data));
}

function readBody(req) {
  return new Promise((resolve) => {
    let raw = '';
    req.on('data', (chunk) => (raw += chunk));
    req.on('end', () => {
      try {
        resolve(raw ? JSON.parse(raw) : {});
      } catch {
        resolve({});
      }
    });
  });
}

function publicUser(u) {
  return {
    id: u.id,
    name: u.name,
    email: u.email,
    role: u.role,
    favorites: u.favorites,
    totalTripsLogged: u.totalTripsLogged,
    totalMoneySavedInr: Math.round(u.totalMoneySavedInr),
    totalCo2SavedKg: Number(u.totalCo2SavedKg.toFixed(2)),
  };
}

function formatRoute(r) {
  return {
    id: r.id,
    code: r.code,
    name: r.name,
    mode: r.mode,
    operator: r.operator,
    colorHex: r.colorHex,
    description: r.description,
    schedule: r.schedule,
    fare: r.fare,
    active: r.active,
    stops: r.stops
      .filter((e) => e.stop)
      .map((e) => ({
        order: e.order,
        cumulativeDistanceKm: e.cumulativeDistanceKm,
        cumulativeMinutes: e.cumulativeMinutes,
        stop: {
          id: e.stop.id,
          code: e.stop.code,
          name: e.stop.name,
          type: e.stop.type,
          area: e.stop.area,
          lat: e.stop.lat,
          lng: e.stop.lng,
          wheelchairAccessible: e.stop.wheelchairAccessible,
        },
      })),
  };
}

function getAuthUser(req) {
  const auth = req.headers.authorization || '';
  if (!auth.startsWith('Bearer ')) return null;
  const id = auth.slice(7).trim();
  return users.find((u) => u.id === id) || null;
}

const server = http.createServer(async (req, res) => {
  const parsed = new URL(req.url, `http://${req.headers.host || 'localhost:8090'}`);
  const p = parsed.pathname;
  const q = Object.fromEntries(parsed.searchParams.entries());

  if (req.method === 'OPTIONS') {
    res.writeHead(204, {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Headers': 'Content-Type, Authorization',
      'Access-Control-Allow-Methods': 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
    });
    return res.end();
  }

  // ---- Serve Web App HTML ----
  if (p === '/' || p === '/index.html') {
    const html = fs.readFileSync(path.join(__dirname, 'index.html'), 'utf8');
    res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
    return res.end(html);
  }

  // ---- Health ----
  if (p === '/api/health') {
    return sendJson(res, 200, {
      status: 'ok',
      mode: 'live-preview (in-memory sample data)',
      city: CITY_NAME,
      center: CITY_CENTER,
    });
  }

  // ---- Auth ----
  if (p === '/api/auth/login' && req.method === 'POST') {
    const body = await readBody(req);
    const u = users.find(
      (x) => x.email.toLowerCase() === String(body.email || '').toLowerCase().trim() && x.password === body.password
    );
    if (!u) return sendJson(res, 401, { error: 'Invalid email or password.' });
    return sendJson(res, 200, { token: u.id, user: publicUser(u) });
  }

  if (p === '/api/auth/register' && req.method === 'POST') {
    const body = await readBody(req);
    if (!body.name || !body.email || !body.password) {
      return sendJson(res, 400, { error: 'Name, email, and password are required.' });
    }
    if (users.some((x) => x.email.toLowerCase() === String(body.email).toLowerCase())) {
      return sendJson(res, 409, { error: 'Email already exists.' });
    }
    const u = {
      id: genId('user'),
      name: String(body.name).trim(),
      email: String(body.email).toLowerCase().trim(),
      password: String(body.password),
      role: 'user',
      favorites: [],
      totalTripsLogged: 0,
      totalMoneySavedInr: 0,
      totalCo2SavedKg: 0,
    };
    users.push(u);
    return sendJson(res, 201, { token: u.id, user: publicUser(u) });
  }

  if (p === '/api/auth/me') {
    const u = getAuthUser(req);
    if (!u) return sendJson(res, 401, { error: 'Please log in.' });
    return sendJson(res, 200, { user: publicUser(u) });
  }

  // ---- Stops ----
  if (p === '/api/stops' && req.method === 'GET') {
    const lat = q.lat !== undefined ? Number(q.lat) : null;
    const lng = q.lng !== undefined ? Number(q.lng) : null;
    let out = stops.map((s) => {
      if (lat !== null && lng !== null && !Number.isNaN(lat) && !Number.isNaN(lng)) {
        const d = haversineKm(lat, lng, s.lat, s.lng);
        return { ...s, distanceKm: d, walkingMinutes: walkingMinutes(d), direction: compassDirection(lat, lng, s.lat, s.lng) };
      }
      return s;
    });
    if (lat !== null && lng !== null) out.sort((a, b) => a.distanceKm - b.distanceKm);
    return sendJson(res, 200, { stops: out });
  }

  // ---- Routes ----
  if (p === '/api/routes' && req.method === 'GET') {
    const filtered = q.mode && q.mode !== 'all' ? routes.filter((r) => r.mode === q.mode) : routes;
    return sendJson(res, 200, { routes: filtered.map(formatRoute) });
  }

  // ---- Real Road-Snapped Turn-by-Turn Directions (OSRM) ----
  if (p === '/api/directions' && req.method === 'GET') {
    const fromLat = Number(q.fromLat);
    const fromLng = Number(q.fromLng);
    const toLat = Number(q.toLat);
    const toLng = Number(q.toLng);
    const profile = String(q.profile || 'driving');
    if ([fromLat, fromLng, toLat, toLng].some((v) => Number.isNaN(v))) {
      return sendJson(res, 400, { error: 'Valid coordinates required.' });
    }
    const result = await getRoadDirections(fromLat, fromLng, toLat, toLng, profile);
    return sendJson(res, 200, result);
  }

  // ---- Worldwide Geocode Search ----
  if (p === '/api/geocode' && req.method === 'GET') {
    const query = String(q.q || '').trim();
    const scope = String(q.scope || 'all');
    const lang = String(q.lang || 'en');
    if (query.length < 2) return sendJson(res, 200, { results: [] });

    const results = [];
    if (scope === 'local' || scope === 'all') {
      const ql = query.toLowerCase();
      const localMatches = stops
        .filter((s) =>
          s.name.en.toLowerCase().includes(ql) ||
          s.name.hi.toLowerCase().includes(ql) ||
          s.name.kn.toLowerCase().includes(ql) ||
          s.area.toLowerCase().includes(ql) ||
          s.code.toLowerCase().includes(ql)
        )
        .slice(0, 8)
        .map((s) => ({
          ...s,
          source: 'transit',
          displayName: `${s.name.en} — ${s.area} (Bengaluru Transit Stop)`,
        }));
      results.push(...localMatches);
    }
    if (scope === 'world' || scope === 'all') {
      try {
        const worldMatches = await searchWorldLocations(query, { lang, limit: 8 });
        results.push(...worldMatches);
      } catch (err) {
        return sendJson(res, 200, { results, warning: err.message });
      }
    }
    return sendJson(res, 200, { query, scope, results });
  }

  // ---- Journey Planner (Local Transit + Worldwide Locations) ----
  if (p === '/api/journey/plan' && req.method === 'POST') {
    const body = await readBody(req);
    const resolveLoc = (stopId, lat, lng, name) => {
      if (stopId && !String(stopId).startsWith('world_')) {
        const local = stops.find((s) => s.id === stopId);
        if (local) return { stop: local, isWorld: false };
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
          const nearest = [...stops].sort(
            (a, b) => haversineKm(nLat, nLng, a.lat, a.lng) - haversineKm(nLat, nLng, b.lat, b.lng)
          )[0];
          if (nearest && haversineKm(nLat, nLng, nearest.lat, nearest.lng) <= 15) {
            return { stop: nearest, isWorld: false };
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
    };

    const fromRes = resolveLoc(body.fromStopId, body.fromLat, body.fromLng, body.fromName);
    const toRes = resolveLoc(body.toStopId, body.toLat, body.toLng, body.toName);
    if (!fromRes || !toRes) return sendJson(res, 400, { error: 'Select valid start and destination locations.' });

    const fromStop = fromRes.stop;
    const toStop = toRes.stop;
    if (haversineKm(fromStop.lat, fromStop.lng, toStop.lat, toStop.lng) < 0.05 && fromStop.id === toStop.id) {
      return sendJson(res, 400, { error: 'Start and destination must differ.' });
    }

    const isGlobal = fromRes.isWorld || toRes.isWorld;
    const options = isGlobal
      ? planGlobalJourney(fromStop, toStop, {
          sort: body.sort || 'fastest',
          vehicleType: body.vehicleType || 'car_petrol',
        })
      : planJourneys(fromStop, toStop, routes, {
          sort: body.sort || 'fastest',
          vehicleType: body.vehicleType || 'car_petrol',
        });

    return sendJson(res, 200, { isGlobalEstimate: isGlobal, fromStop, toStop, vehicleRates: PRIVATE_VEHICLE_RATES, options });
  }

  // ---- Nearby Facilities ----
  if (p === '/api/facilities/nearby' && req.method === 'GET') {
    const lat = Number(q.lat ?? CITY_CENTER.lat);
    const lng = Number(q.lng ?? CITY_CENTER.lng);
    const type = q.type || 'all';
    const out = facilities
      .filter((f) => type === 'all' || f.type === type)
      .map((f) => {
        const d = haversineKm(lat, lng, f.lat, f.lng);
        return { ...f, distanceKm: d, walkingMinutes: walkingMinutes(d), direction: compassDirection(lat, lng, f.lat, f.lng) };
      })
      .sort((a, b) => a.distanceKm - b.distanceKm);
    return sendJson(res, 200, { facilities: out });
  }

  // ---- Alerts ----
  if (p === '/api/alerts' && req.method === 'GET') {
    return sendJson(res, 200, { alerts: alerts.filter((a) => a.active) });
  }

  // ---- Favorites & Trip Logging ----
  if (p === '/api/favorites' && req.method === 'POST') {
    const u = getAuthUser(req);
    if (!u) return sendJson(res, 401, { error: 'Please log in to save favorites.' });
    const b = await readBody(req);
    const exists = u.favorites.find((f) => f.fromStopId === b.fromStopId && f.toStopId === b.toStopId);
    if (!exists) {
      u.favorites.unshift({
        id: genId('fav'),
        label: b.label || `${b.fromName} → ${b.toName}`,
        fromStopId: b.fromStopId,
        toStopId: b.toStopId,
        fromName: b.fromName,
        toName: b.toName,
        estimatedFare: b.estimatedFare || 0,
        estimatedMinutes: b.estimatedMinutes || 0,
      });
    }
    return sendJson(res, 201, { favorites: u.favorites, user: publicUser(u) });
  }

  if (p.startsWith('/api/favorites/') && req.method === 'DELETE') {
    const u = getAuthUser(req);
    if (!u) return sendJson(res, 401, { error: 'Please log in.' });
    const favId = p.split('/').pop();
    u.favorites = u.favorites.filter((f) => f.id !== favId);
    return sendJson(res, 200, { favorites: u.favorites, user: publicUser(u) });
  }

  if (p === '/api/favorites/log-trip' && req.method === 'POST') {
    const u = getAuthUser(req);
    if (!u) return sendJson(res, 401, { error: 'Please log in to log trips.' });
    const b = await readBody(req);
    u.totalTripsLogged += 1;
    u.totalMoneySavedInr += Number(b.moneySavedInr) || 0;
    u.totalCo2SavedKg += Number(b.co2SavedKg) || 0;
    return sendJson(res, 201, { user: publicUser(u) });
  }

  // ---- Admin CRUD ----
  if (p.startsWith('/api/admin/')) {
    const u = getAuthUser(req);
    if (!u || u.role !== 'admin') return sendJson(res, 403, { error: 'Admin login required.' });

    if (p === '/api/admin/stops' && req.method === 'POST') {
      const b = await readBody(req);
      const id = genId('stop');
      const s = {
        _id: id,
        id,
        code: String(b.code || 'NEW').toUpperCase(),
        name: { en: b.name?.en || 'New Stop', hi: b.name?.hi || b.name?.en || 'New Stop', kn: b.name?.kn || b.name?.en || 'New Stop' },
        type: b.type || 'bus',
        area: b.area || 'Bengaluru',
        lat: Number(b.lat) || CITY_CENTER.lat,
        lng: Number(b.lng) || CITY_CENTER.lng,
        amenities: ['Shelter'],
        wheelchairAccessible: true,
      };
      stops.push(s);
      return sendJson(res, 201, { stop: s });
    }
    if (p.startsWith('/api/admin/stops/') && req.method === 'DELETE') {
      const id = p.split('/').pop();
      const idx = stops.findIndex((s) => s.id === id);
      if (idx >= 0) stops.splice(idx, 1);
      return sendJson(res, 200, { deleted: true });
    }
    if (p.startsWith('/api/admin/routes/') && req.method === 'PUT') {
      const id = p.split('/').pop();
      const r = routes.find((x) => x.id === id);
      if (!r) return sendJson(res, 404, { error: 'Route not found.' });
      const b = await readBody(req);
      if (b.fare) r.fare = { ...r.fare, ...b.fare };
      if (b.schedule) r.schedule = { ...r.schedule, ...b.schedule };
      return sendJson(res, 200, { route: formatRoute(r) });
    }
    if (p === '/api/admin/alerts' && req.method === 'POST') {
      const b = await readBody(req);
      const id = genId('alert');
      const a = {
        _id: id,
        id,
        title: { en: b.title?.en || 'Alert', hi: b.title?.en || 'Alert', kn: b.title?.en || 'Alert' },
        message: { en: b.message?.en || '', hi: b.message?.en || '', kn: b.message?.en || '' },
        severity: b.severity || 'warning',
        mode: b.mode || 'bus',
        routeCode: String(b.routeCode || '').toUpperCase(),
        delayMinutes: Number(b.delayMinutes) || 0,
        active: true,
      };
      alerts.unshift(a);
      return sendJson(res, 201, { alert: a });
    }
    if (p.startsWith('/api/admin/alerts/') && req.method === 'DELETE') {
      const id = p.split('/').pop();
      const idx = alerts.findIndex((a) => a.id === id);
      if (idx >= 0) alerts.splice(idx, 1);
      return sendJson(res, 200, { deleted: true });
    }
  }

  return sendJson(res, 404, { error: `Not found: ${p}` });
});

const PORT = Number(process.env.PREVIEW_PORT) || 8090;
server.listen(PORT, '127.0.0.1', () => {
  console.log(`NammaTransit Live Web Preview running at http://localhost:${PORT}`);
});
