const express = require('express');
const User = require('../models/User');
const TripHistory = require('../models/TripHistory');
const { requireAuth } = require('../middleware/auth');

const router = express.Router();

router.use(requireAuth);

// GET /api/favorites
router.get('/', async (req, res) => {
  res.json({ favorites: req.user.favorites || [] });
});

// POST /api/favorites
router.post('/', async (req, res, next) => {
  try {
    const {
      label,
      fromStopId,
      toStopId,
      fromName,
      toName,
      preferredMode = 'all',
      estimatedFare = 0,
      estimatedMinutes = 0,
    } = req.body;

    if (!fromStopId || !toStopId || !fromName || !toName) {
      return res.status(400).json({ error: 'Start and destination details are required.' });
    }

    const user = await User.findById(req.user._id);
    const exists = user.favorites.find(
      (f) =>
        f.fromStopId.toString() === String(fromStopId) &&
        f.toStopId.toString() === String(toStopId)
    );
    if (exists) {
      return res.json({ favorite: exists, favorites: user.favorites, duplicate: true });
    }

    user.favorites.unshift({
      label: label && String(label).trim() ? String(label).trim() : `${fromName} → ${toName}`,
      fromStopId,
      toStopId,
      fromName,
      toName,
      preferredMode: ['all', 'bus', 'metro', 'combined'].includes(preferredMode) ? preferredMode : 'all',
      estimatedFare: Number(estimatedFare) || 0,
      estimatedMinutes: Number(estimatedMinutes) || 0,
    });
    await user.save();

    res.status(201).json({ favorite: user.favorites[0], favorites: user.favorites });
  } catch (err) {
    next(err);
  }
});

// DELETE /api/favorites/:favId
router.delete('/:favId', async (req, res, next) => {
  try {
    const user = await User.findById(req.user._id);
    user.favorites = user.favorites.filter((f) => f._id.toString() !== req.params.favId);
    await user.save();
    res.json({ favorites: user.favorites });
  } catch (err) {
    next(err);
  }
});

// POST /api/favorites/log-trip  (records savings for CO2 and money tracker)
router.post('/log-trip', async (req, res, next) => {
  try {
    const {
      fromName,
      toName,
      modeSummary,
      distanceKm,
      transitFareInr,
      privateVehicleCostInr,
      moneySavedInr,
      co2SavedKg,
      vehicleType = 'car_petrol',
    } = req.body;

    const trip = await TripHistory.create({
      user: req.user._id,
      fromName: fromName || 'Start',
      toName: toName || 'Destination',
      modeSummary: modeSummary || 'Public Transit',
      distanceKm: Number(distanceKm) || 0,
      transitFareInr: Number(transitFareInr) || 0,
      privateVehicleCostInr: Number(privateVehicleCostInr) || 0,
      moneySavedInr: Number(moneySavedInr) || 0,
      co2SavedKg: Number(co2SavedKg) || 0,
      vehicleType: ['car_petrol', 'car_diesel', 'scooter'].includes(vehicleType)
        ? vehicleType
        : 'car_petrol',
    });

    const user = await User.findByIdAndUpdate(
      req.user._id,
      {
        $inc: {
          totalTripsLogged: 1,
          totalDistanceKm: Number(distanceKm) || 0,
          totalMoneySavedInr: Number(moneySavedInr) || 0,
          totalCo2SavedKg: Number(co2SavedKg) || 0,
        },
      },
      { new: true }
    );

    res.status(201).json({
      trip,
      summary: {
        totalTripsLogged: user.totalTripsLogged,
        totalDistanceKm: Number(user.totalDistanceKm.toFixed(2)),
        totalMoneySavedInr: Math.round(user.totalMoneySavedInr),
        totalCo2SavedKg: Number(user.totalCo2SavedKg.toFixed(2)),
      },
    });
  } catch (err) {
    next(err);
  }
});

// GET /api/favorites/trips
router.get('/trips', async (req, res, next) => {
  try {
    const trips = await TripHistory.find({ user: req.user._id })
      .sort({ createdAt: -1 })
      .limit(20)
      .lean();
    res.json({
      trips,
      summary: {
        totalTripsLogged: req.user.totalTripsLogged || 0,
        totalDistanceKm: Number((req.user.totalDistanceKm || 0).toFixed(2)),
        totalMoneySavedInr: Math.round(req.user.totalMoneySavedInr || 0),
        totalCo2SavedKg: Number((req.user.totalCo2SavedKg || 0).toFixed(2)),
      },
    });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
