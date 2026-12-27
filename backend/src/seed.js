require('dotenv').config();
const bcrypt = require('bcryptjs');
const mongoose = require('mongoose');
const connectDB = require('./config/db');
const Stop = require('./models/Stop');
const Route = require('./models/Route');
const Facility = require('./models/Facility');
const Alert = require('./models/Alert');
const User = require('./models/User');
const {
  CITY_NAME,
  SAMPLE_STOPS,
  SAMPLE_ROUTES,
  SAMPLE_FACILITIES,
  SAMPLE_ALERTS,
} = require('./data/seedData');

async function seed() {
  await connectDB();

  console.log(`Seeding clearly labelled sample data for ${CITY_NAME}...`);

  await Promise.all([
    Stop.deleteMany({}),
    Route.deleteMany({}),
    Facility.deleteMany({}),
    Alert.deleteMany({}),
    User.deleteMany({}),
  ]);

  // 1. Insert stops
  const stopDocs = await Stop.insertMany(
    SAMPLE_STOPS.map((s) => ({
      code: s.code,
      name: s.name,
      type: s.type,
      area: s.area,
      lat: s.lat,
      lng: s.lng,
      location: { type: 'Point', coordinates: [s.lng, s.lat] },
      amenities: s.amenities,
      wheelchairAccessible: s.wheelchairAccessible,
      isSampleData: true,
    }))
  );
  const stopByCode = new Map(stopDocs.map((d) => [d.code, d]));

  // 2. Insert routes referencing stop ObjectIds
  const routeDocs = await Route.insertMany(
    SAMPLE_ROUTES.map((r) => ({
      code: r.code,
      name: r.name,
      mode: r.mode,
      operator: r.operator,
      colorHex: r.colorHex,
      description: r.description,
      stops: r.stops.map((st, index) => {
        const stopDoc = stopByCode.get(st.code);
        if (!stopDoc) {
          throw new Error(`Route ${r.code} references unknown stop code ${st.code}`);
        }
        return {
          stop: stopDoc._id,
          order: index + 1,
          cumulativeDistanceKm: st.km,
          cumulativeMinutes: st.min,
        };
      }),
      schedule: r.schedule,
      fare: r.fare,
      active: true,
      isSampleData: true,
    }))
  );

  // 3. Insert facilities
  const facilityDocs = await Facility.insertMany(
    SAMPLE_FACILITIES.map((f) => ({
      name: f.name,
      type: f.type,
      address: f.address,
      lat: f.lat,
      lng: f.lng,
      location: { type: 'Point', coordinates: [f.lng, f.lat] },
      openHours: f.openHours,
      capacity: f.capacity,
      notes: f.notes,
      stopCode: f.stopCode,
      isSampleData: true,
    }))
  );

  // 4. Insert delay alerts
  const alertDocs = await Alert.insertMany(
    SAMPLE_ALERTS.map((a) => ({
      ...a,
      isSampleData: true,
    }))
  );

  // 5. Insert demo commuter & admin accounts
  const userHash = await bcrypt.hash('user123', 10);
  const adminHash = await bcrypt.hash('admin123', 10);

  const majStop = stopByCode.get('MAJ');
  const wfdStop = stopByCode.get('WFD');
  const jynStop = stopByCode.get('JYN');
  const ecyStop = stopByCode.get('ECY');

  await User.insertMany([
    {
      name: 'Demo Commuter',
      email: 'user@transit.demo',
      passwordHash: userHash,
      role: 'user',
      language: 'en',
      largeText: false,
      favorites: [
        {
          label: 'Home to Whitefield Office',
          fromStopId: majStop._id,
          toStopId: wfdStop._id,
          fromName: majStop.name.en,
          toName: wfdStop.name.en,
          preferredMode: 'metro',
          estimatedFare: 60,
          estimatedMinutes: 52,
        },
        {
          label: 'South City Weekend',
          fromStopId: jynStop._id,
          toStopId: ecyStop._id,
          fromName: jynStop.name.en,
          toName: ecyStop.name.en,
          preferredMode: 'combined',
          estimatedFare: 42,
          estimatedMinutes: 58,
        },
      ],
      totalTripsLogged: 14,
      totalDistanceKm: 186.4,
      totalMoneySavedInr: 1620,
      totalCo2SavedKg: 27.9,
    },
    {
      name: 'Transit Admin',
      email: 'admin@transit.demo',
      passwordHash: adminHash,
      role: 'admin',
      language: 'en',
      largeText: false,
      favorites: [],
    },
  ]);

  console.log('Seed complete:');
  console.log(`  Stops:      ${stopDocs.length}`);
  console.log(`  Routes:     ${routeDocs.length}`);
  console.log(`  Facilities: ${facilityDocs.length}`);
  console.log(`  Alerts:     ${alertDocs.length}`);
  console.log('  Demo User:  user@transit.demo / user123');
  console.log('  Demo Admin: admin@transit.demo / admin123');

  await mongoose.disconnect();
}

seed().catch((err) => {
  console.error('Seed failed:', err);
  process.exit(1);
});
