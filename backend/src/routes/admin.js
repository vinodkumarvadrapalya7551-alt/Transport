const express = require('express');
const Stop = require('../models/Stop');
const Route = require('../models/Route');
const Alert = require('../models/Alert');
const Facility = require('../models/Facility');
const User = require('../models/User');
const { requireAuth, requireAdmin } = require('../middleware/auth');

const router = express.Router();

// Every admin route requires a valid JWT with role === 'admin'
router.use(requireAuth, requireAdmin);

// GET /api/admin/overview
router.get('/overview', async (req, res, next) => {
  try {
    const [stops, routes, activeAlerts, facilities, users] = await Promise.all([
      Stop.countDocuments(),
      Route.countDocuments(),
      Alert.countDocuments({ active: true }),
      Facility.countDocuments(),
      User.countDocuments(),
    ]);
    res.json({ stops, routes, activeAlerts, facilities, users });
  } catch (err) {
    next(err);
  }
});

// ---------------- STOPS ----------------
router.post('/stops', async (req, res, next) => {
  try {
    const { code, name, type, area, lat, lng, amenities = [], wheelchairAccessible = true } = req.body;
    if (!code || !name?.en || !type || lat === undefined || lng === undefined) {
      return res.status(400).json({ error: 'code, name.en, type, lat, and lng are required.' });
    }
    const stop = await Stop.create({
      code: String(code).toUpperCase().trim(),
      name: {
        en: String(name.en).trim(),
        hi: String(name.hi || name.en).trim(),
        kn: String(name.kn || name.en).trim(),
      },
      type,
      area: String(area || '').trim(),
      lat: Number(lat),
      lng: Number(lng),
      location: { type: 'Point', coordinates: [Number(lng), Number(lat)] },
      amenities: Array.isArray(amenities) ? amenities : [],
      wheelchairAccessible: Boolean(wheelchairAccessible),
      isSampleData: false,
    });
    res.status(201).json({ stop });
  } catch (err) {
    next(err);
  }
});

router.put('/stops/:id', async (req, res, next) => {
  try {
    const updates = { ...req.body };
    if (updates.code) updates.code = String(updates.code).toUpperCase().trim();
    if (updates.lat !== undefined && updates.lng !== undefined) {
      updates.lat = Number(updates.lat);
      updates.lng = Number(updates.lng);
      updates.location = { type: 'Point', coordinates: [updates.lng, updates.lat] };
    }
    const stop = await Stop.findByIdAndUpdate(req.params.id, updates, { new: true, runValidators: true });
    if (!stop) return res.status(404).json({ error: 'Stop not found.' });
    res.json({ stop });
  } catch (err) {
    next(err);
  }
});

router.delete('/stops/:id', async (req, res, next) => {
  try {
    const stop = await Stop.findByIdAndDelete(req.params.id);
    if (!stop) return res.status(404).json({ error: 'Stop not found.' });
    // Remove deleted stop reference from any route
    await Route.updateMany({}, { $pull: { stops: { stop: stop._id } } });
    res.json({ deleted: true, id: req.params.id });
  } catch (err) {
    next(err);
  }
});

// ---------------- ROUTES (including schedules & fares) ----------------
router.post('/routes', async (req, res, next) => {
  try {
    const {
      code,
      name,
      mode,
      operator = 'BMTC',
      colorHex = '#1565C0',
      description = '',
      stops = [],
      schedule = {},
      fare = {},
      active = true,
    } = req.body;

    if (!code || !name?.en || !mode) {
      return res.status(400).json({ error: 'code, name.en, and mode are required.' });
    }

    const route = await Route.create({
      code: String(code).toUpperCase().trim(),
      name: {
        en: String(name.en).trim(),
        hi: String(name.hi || name.en).trim(),
        kn: String(name.kn || name.en).trim(),
      },
      mode,
      operator,
      colorHex,
      description,
      stops: stops.map((s, idx) => ({
        stop: s.stopId || s.stop,
        order: s.order || idx + 1,
        cumulativeDistanceKm: Number(s.cumulativeDistanceKm ?? idx * 3),
        cumulativeMinutes: Number(s.cumulativeMinutes ?? idx * 8),
      })),
      schedule: {
        firstDeparture: schedule.firstDeparture || '05:30',
        lastDeparture: schedule.lastDeparture || '23:00',
        frequencyMinutes: Number(schedule.frequencyMinutes) || 10,
        peakFrequencyMinutes: Number(schedule.peakFrequencyMinutes) || 6,
        sampleDepartures: Array.isArray(schedule.sampleDepartures) ? schedule.sampleDepartures : ['06:00', '08:00', '12:00', '18:00', '21:00'],
        daysOfOperation: schedule.daysOfOperation || 'Daily',
      },
      fare: {
        baseFare: Number(fare.baseFare) || 10,
        perKmRate: Number(fare.perKmRate) || 2,
        maxFare: Number(fare.maxFare) || 60,
      },
      active: Boolean(active),
      isSampleData: false,
    });
    res.status(201).json({ route });
  } catch (err) {
    next(err);
  }
});

router.put('/routes/:id', async (req, res, next) => {
  try {
    const existing = await Route.findById(req.params.id);
    if (!existing) return res.status(404).json({ error: 'Route not found.' });

    const { code, name, mode, operator, colorHex, description, stops, schedule, fare, active } = req.body;
    if (code) existing.code = String(code).toUpperCase().trim();
    if (name) {
      existing.name = {
        en: name.en ?? existing.name.en,
        hi: name.hi ?? existing.name.hi,
        kn: name.kn ?? existing.name.kn,
      };
    }
    if (mode && ['bus', 'metro'].includes(mode)) existing.mode = mode;
    if (operator !== undefined) existing.operator = operator;
    if (colorHex !== undefined) existing.colorHex = colorHex;
    if (description !== undefined) existing.description = description;
    if (typeof active === 'boolean') existing.active = active;

    if (Array.isArray(stops)) {
      existing.stops = stops.map((s, idx) => ({
        stop: s.stopId || s.stop,
        order: s.order || idx + 1,
        cumulativeDistanceKm: Number(s.cumulativeDistanceKm ?? idx * 3),
        cumulativeMinutes: Number(s.cumulativeMinutes ?? idx * 8),
      }));
    }
    if (schedule) {
      existing.schedule = {
        firstDeparture: schedule.firstDeparture ?? existing.schedule.firstDeparture,
        lastDeparture: schedule.lastDeparture ?? existing.schedule.lastDeparture,
        frequencyMinutes: Number(schedule.frequencyMinutes ?? existing.schedule.frequencyMinutes),
        peakFrequencyMinutes: Number(schedule.peakFrequencyMinutes ?? existing.schedule.peakFrequencyMinutes),
        sampleDepartures: Array.isArray(schedule.sampleDepartures)
          ? schedule.sampleDepartures
          : existing.schedule.sampleDepartures,
        daysOfOperation: schedule.daysOfOperation ?? existing.schedule.daysOfOperation,
      };
    }
    if (fare) {
      existing.fare = {
        baseFare: Number(fare.baseFare ?? existing.fare.baseFare),
        perKmRate: Number(fare.perKmRate ?? existing.fare.perKmRate),
        maxFare: Number(fare.maxFare ?? existing.fare.maxFare),
      };
    }

    await existing.save();
    res.json({ route: existing });
  } catch (err) {
    next(err);
  }
});

router.delete('/routes/:id', async (req, res, next) => {
  try {
    const route = await Route.findByIdAndDelete(req.params.id);
    if (!route) return res.status(404).json({ error: 'Route not found.' });
    res.json({ deleted: true, id: req.params.id });
  } catch (err) {
    next(err);
  }
});

// ---------------- ALERTS ----------------
router.post('/alerts', async (req, res, next) => {
  try {
    const { title, message, severity = 'warning', mode = 'all', routeCode = '', delayMinutes = 0, active = true } = req.body;
    if (!title?.en || !message?.en) {
      return res.status(400).json({ error: 'title.en and message.en are required.' });
    }
    const alert = await Alert.create({
      title: {
        en: String(title.en).trim(),
        hi: String(title.hi || title.en).trim(),
        kn: String(title.kn || title.en).trim(),
      },
      message: {
        en: String(message.en).trim(),
        hi: String(message.hi || message.en).trim(),
        kn: String(message.kn || message.en).trim(),
      },
      severity,
      mode,
      routeCode: String(routeCode || '').toUpperCase().trim(),
      delayMinutes: Number(delayMinutes) || 0,
      active: Boolean(active),
      isSampleData: false,
    });
    res.status(201).json({ alert });
  } catch (err) {
    next(err);
  }
});

router.put('/alerts/:id', async (req, res, next) => {
  try {
    const alert = await Alert.findByIdAndUpdate(req.params.id, req.body, { new: true, runValidators: true });
    if (!alert) return res.status(404).json({ error: 'Alert not found.' });
    res.json({ alert });
  } catch (err) {
    next(err);
  }
});

router.delete('/alerts/:id', async (req, res, next) => {
  try {
    const alert = await Alert.findByIdAndDelete(req.params.id);
    if (!alert) return res.status(404).json({ error: 'Alert not found.' });
    res.json({ deleted: true, id: req.params.id });
  } catch (err) {
    next(err);
  }
});

// ---------------- FACILITIES ----------------
router.post('/facilities', async (req, res, next) => {
  try {
    const { name, type, address = '', lat, lng, openHours = '24/7', capacity = '', notes = '', stopCode = '' } = req.body;
    if (!name?.en || !type || lat === undefined || lng === undefined) {
      return res.status(400).json({ error: 'name.en, type, lat, and lng are required.' });
    }
    const facility = await Facility.create({
      name: {
        en: String(name.en).trim(),
        hi: String(name.hi || name.en).trim(),
        kn: String(name.kn || name.en).trim(),
      },
      type,
      address,
      lat: Number(lat),
      lng: Number(lng),
      location: { type: 'Point', coordinates: [Number(lng), Number(lat)] },
      openHours,
      capacity,
      notes,
      stopCode: String(stopCode || '').toUpperCase().trim(),
      isSampleData: false,
    });
    res.status(201).json({ facility });
  } catch (err) {
    next(err);
  }
});

router.put('/facilities/:id', async (req, res, next) => {
  try {
    const updates = { ...req.body };
    if (updates.lat !== undefined && updates.lng !== undefined) {
      updates.lat = Number(updates.lat);
      updates.lng = Number(updates.lng);
      updates.location = { type: 'Point', coordinates: [updates.lng, updates.lat] };
    }
    const facility = await Facility.findByIdAndUpdate(req.params.id, updates, { new: true, runValidators: true });
    if (!facility) return res.status(404).json({ error: 'Facility not found.' });
    res.json({ facility });
  } catch (err) {
    next(err);
  }
});

router.delete('/facilities/:id', async (req, res, next) => {
  try {
    const facility = await Facility.findByIdAndDelete(req.params.id);
    if (!facility) return res.status(404).json({ error: 'Facility not found.' });
    res.json({ deleted: true, id: req.params.id });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
