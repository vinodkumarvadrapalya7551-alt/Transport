const EARTH_RADIUS_KM = 6371;

function toRad(deg) {
  return (deg * Math.PI) / 180;
}

function haversineKm(lat1, lng1, lat2, lng2) {
  const dLat = toRad(lat2 - lat1);
  const dLng = toRad(lng2 - lng1);
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLng / 2) * Math.sin(dLng / 2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return Number((EARTH_RADIUS_KM * c).toFixed(2));
}

function walkingMinutes(distanceKm) {
  // Average walking speed ~ 4.5 km/h (75 m/min), minimum 1 minute
  return Math.max(1, Math.round((distanceKm / 4.5) * 60));
}

function compassDirection(lat1, lng1, lat2, lng2) {
  const dLng = toRad(lng2 - lng1);
  const rLat1 = toRad(lat1);
  const rLat2 = toRad(lat2);
  const y = Math.sin(dLng) * Math.cos(rLat2);
  const x = Math.cos(rLat1) * Math.sin(rLat2) - Math.sin(rLat1) * Math.cos(rLat2) * Math.cos(dLng);
  let deg = (Math.atan2(y, x) * 180) / Math.PI;
  deg = (deg + 360) % 360;
  const dirs = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
  return dirs[Math.round(deg / 45) % 8];
}

// Savings estimator comparing public transit against private vehicle
const PRIVATE_VEHICLE_RATES = {
  car_petrol: { label: 'Petrol Car', costPerKmInr: 12.0, co2KgPerKm: 0.192 },
  car_diesel: { label: 'Diesel Car', costPerKmInr: 9.8, co2KgPerKm: 0.171 },
  scooter: { label: 'Petrol Scooter/Bike', costPerKmInr: 4.5, co2KgPerKm: 0.084 },
};

const TRANSIT_CO2_KG_PER_KM = {
  metro: 0.029,
  bus: 0.052,
  walk: 0,
};

function calculateSavings(legs, totalDistanceKm, totalFareInr, vehicleType = 'car_petrol') {
  const rate = PRIVATE_VEHICLE_RATES[vehicleType] || PRIVATE_VEHICLE_RATES.car_petrol;
  const privateCost = Math.round(totalDistanceKm * rate.costPerKmInr);
  const privateCo2 = totalDistanceKm * rate.co2KgPerKm;

  let transitCo2 = 0;
  for (const leg of legs) {
    transitCo2 += (leg.distanceKm || 0) * (TRANSIT_CO2_KG_PER_KM[leg.mode] ?? 0.04);
  }

  return {
    vehicleType: vehicleType in PRIVATE_VEHICLE_RATES ? vehicleType : 'car_petrol',
    vehicleLabel: rate.label,
    privateVehicleCostInr: privateCost,
    transitFareInr: totalFareInr,
    moneySavedInr: Math.max(0, privateCost - totalFareInr),
    privateCo2Kg: Number(privateCo2.toFixed(2)),
    transitCo2Kg: Number(transitCo2.toFixed(2)),
    co2SavedKg: Number(Math.max(0, privateCo2 - transitCo2).toFixed(2)),
  };
}

module.exports = {
  haversineKm,
  walkingMinutes,
  compassDirection,
  calculateSavings,
  PRIVATE_VEHICLE_RATES,
};
