require('dotenv').config();
const express = require('express');
const cors = require('cors');
const connectDB = require('./config/db');
const { CITY_NAME, CITY_CENTER } = require('./data/seedData');

const authRoutes = require('./routes/auth');
const stopRoutes = require('./routes/stops');
const routeRoutes = require('./routes/routes');
const journeyRoutes = require('./routes/journey');
const facilityRoutes = require('./routes/facilities');
const alertRoutes = require('./routes/alerts');
const favoriteRoutes = require('./routes/favorites');
const adminRoutes = require('./routes/admin');
const geocodeRoutes = require('./routes/geocode');
const directionsRoutes = require('./routes/directions');

const app = express();

// CORS (open for local dev / Flutter Web / Android emulator / LAN phone testing)
const allowedOrigin = process.env.CORS_ORIGIN || '*';
app.use(
  cors({
    origin: allowedOrigin === '*' ? true : allowedOrigin.split(',').map((s) => s.trim()),
    credentials: true,
  })
);
app.use(express.json({ limit: '2mb' }));

// Health check & city metadata
app.get('/api/health', (req, res) => {
  res.json({
    status: 'ok',
    service: 'Local Public Transportation Information and Route Assistance API',
    city: CITY_NAME,
    center: CITY_CENTER,
    sampleDataNotice: 'All transit schedules, fares, and alerts are clearly labelled sample data for Bengaluru.',
    timestamp: new Date().toISOString(),
  });
});

// Mount API routes
app.use('/api/auth', authRoutes);
app.use('/api/stops', stopRoutes);
app.use('/api/routes', routeRoutes);
app.use('/api/journey', journeyRoutes);
app.use('/api/facilities', facilityRoutes);
app.use('/api/alerts', alertRoutes);
app.use('/api/favorites', favoriteRoutes);
app.use('/api/admin', adminRoutes);
app.use('/api/geocode', geocodeRoutes);
app.use('/api/directions', directionsRoutes);

// 404 handler
app.use((req, res) => {
  res.status(404).json({ error: `Endpoint not found: ${req.method} ${req.originalUrl}` });
});

// Central error handler
app.use((err, req, res, next) => {
  console.error('[API Error]', err);
  if (err.code === 11000) {
    return res.status(409).json({ error: 'A record with that unique code or email already exists.' });
  }
  if (err.name === 'ValidationError' || err.name === 'CastError') {
    return res.status(400).json({ error: err.message });
  }
  res.status(500).json({ error: 'Internal server error.' });
});

const PORT = Number(process.env.PORT) || 5000;

async function start() {
  try {
    await connectDB();
    app.listen(PORT, '0.0.0.0', () => {
      console.log(`Transit API server running on http://localhost:${PORT}`);
      console.log(`Health check: http://localhost:${PORT}/api/health`);
    });
  } catch (err) {
    console.error('Server startup aborted.');
    process.exit(1);
  }
}

start();
