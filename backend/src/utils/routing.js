const { haversineKm, walkingMinutes, calculateSavings } = require('./geo');

function computeFare(fareRule, distanceKm) {
  const raw = fareRule.baseFare + Math.max(0, distanceKm) * fareRule.perKmRate;
  return Math.min(fareRule.maxFare, Math.max(fareRule.baseFare, Math.round(raw)));
}

function buildRouteLeg(route, startIdx, endIdx) {
  const isForward = startIdx <= endIdx;
  const slice = isForward
    ? route.stops.slice(startIdx, endIdx + 1)
    : route.stops.slice(endIdx, startIdx + 1).reverse();

  const first = route.stops[startIdx];
  const last = route.stops[endIdx];
  const distanceKm = Number(
    Math.abs(last.cumulativeDistanceKm - first.cumulativeDistanceKm).toFixed(2)
  );
  const durationMinutes = Math.max(
    2,
    Math.round(Math.abs(last.cumulativeMinutes - first.cumulativeMinutes))
  );
  const fareInr = computeFare(route.fare, distanceKm);

  const pathStops = slice.map((entry) => ({
    id: entry.stop._id.toString(),
    code: entry.stop.code,
    name: entry.stop.name,
    lat: entry.stop.lat,
    lng: entry.stop.lng,
  }));

  return {
    mode: route.mode,
    routeId: route._id.toString(),
    routeCode: route.code,
    routeName: route.name,
    operator: route.operator,
    colorHex: route.colorHex,
    fromStop: pathStops[0],
    toStop: pathStops[pathStops.length - 1],
    stopCount: pathStops.length,
    intermediateStops: pathStops.slice(1, -1).map((s) => s.name),
    distanceKm,
    durationMinutes,
    fareInr,
    nextDepartureMinutes: Math.max(
      2,
      Math.round((route.schedule?.frequencyMinutes || 10) / 2)
    ),
    frequencyMinutes: route.schedule?.frequencyMinutes || 10,
    polyline: pathStops.map((s) => ({ lat: s.lat, lng: s.lng })),
  };
}

function buildWalkLeg(fromStop, toStop) {
  // Straight-line * 1.25 approximates street walking path
  const dist = Number((haversineKm(fromStop.lat, fromStop.lng, toStop.lat, toStop.lng) * 1.25).toFixed(2));
  return {
    mode: 'walk',
    routeId: null,
    routeCode: 'WALK',
    routeName: { en: 'Walking', hi: 'पैदल', kn: 'ನಡಿಗೆ' },
    operator: 'Pedestrian',
    colorHex: '#2E7D32',
    fromStop: {
      id: fromStop._id.toString(),
      code: fromStop.code,
      name: fromStop.name,
      lat: fromStop.lat,
      lng: fromStop.lng,
    },
    toStop: {
      id: toStop._id.toString(),
      code: toStop.code,
      name: toStop.name,
      lat: toStop.lat,
      lng: toStop.lng,
    },
    stopCount: 2,
    intermediateStops: [],
    distanceKm: dist,
    durationMinutes: walkingMinutes(dist),
    fareInr: 0,
    nextDepartureMinutes: 0,
    frequencyMinutes: 0,
    polyline: [
      { lat: fromStop.lat, lng: fromStop.lng },
      { lat: toStop.lat, lng: toStop.lng },
    ],
  };
}

function finalizeOption(id, type, legs, vehicleType) {
  const totalMinutes = legs.reduce((sum, l) => sum + l.durationMinutes, 0);
  // Add small transfer buffer per boarding after first transit leg
  const transitLegs = legs.filter((l) => l.mode !== 'walk');
  const transfers = Math.max(0, transitLegs.length - 1);
  const transferWait = transfers * 5;
  const durationMinutes = totalMinutes + transferWait;
  const distanceKm = Number(legs.reduce((sum, l) => sum + l.distanceKm, 0).toFixed(2));
  const fareInr = legs.reduce((sum, l) => sum + l.fareInr, 0);
  const savings = calculateSavings(legs, distanceKm, fareInr, vehicleType);

  const signature = legs
    .map((l) => `${l.mode}:${l.routeCode}:${l.fromStop.code}->${l.toStop.code}`)
    .join('|');

  return {
    id,
    signature,
    category: type, // 'bus' | 'metro' | 'walk' | 'combined'
    durationMinutes,
    transferWaitMinutes: transferWait,
    distanceKm,
    fareInr,
    transfers,
    modes: [...new Set(legs.map((l) => l.mode))],
    legs,
    savings,
  };
}

/**
 * Generates direct bus, direct metro, walking, 1-transfer combined/same-mode,
 * and nearby-stop walk+transit journey options between two stops.
 */
function planJourneys(fromStop, toStop, routes, { sort = 'fastest', vehicleType = 'car_petrol' } = {}) {
  const fromId = fromStop._id.toString();
  const toId = toStop._id.toString();

  if (fromId === toId) {
    return [];
  }

  const options = [];
  const seenSignatures = new Set();

  function addOption(type, legs) {
    const opt = finalizeOption(`opt_${options.length + 1}`, type, legs, vehicleType);
    if (!seenSignatures.has(opt.signature)) {
      seenSignatures.add(opt.signature);
      options.push(opt);
    }
  }

  // Index routes by stop ID for fast lookup
  const routeIndex = new Map(); // stopId -> Array<{route, idx}>
  for (const route of routes) {
    if (!route.active || !route.stops || route.stops.length < 2) continue;
    route.stops.forEach((entry, idx) => {
      if (!entry.stop) return;
      const sid = entry.stop._id.toString();
      if (!routeIndex.has(sid)) routeIndex.set(sid, []);
      routeIndex.get(sid).push({ route, idx });
    });
  }

  const fromRoutes = routeIndex.get(fromId) || [];
  const toRoutes = routeIndex.get(toId) || [];
  const toRouteMap = new Map(toRoutes.map((x) => [x.route._id.toString(), x.idx]));

  // 1. Direct routes (bus or metro)
  for (const fr of fromRoutes) {
    const rId = fr.route._id.toString();
    if (toRouteMap.has(rId)) {
      const toIdx = toRouteMap.get(rId);
      if (toIdx !== fr.idx) {
        const leg = buildRouteLeg(fr.route, fr.idx, toIdx);
        addOption(fr.route.mode, [leg]);
      }
    }
  }

  // 2. Single-transfer routes (either same mode or combined bus+metro)
  const transferCandidates = [];
  for (const fr of fromRoutes) {
    for (let i = 0; i < fr.route.stops.length; i++) {
      if (i === fr.idx) continue;
      const midEntry = fr.route.stops[i];
      if (!midEntry.stop) continue;
      const midId = midEntry.stop._id.toString();
      if (midId === fromId || midId === toId) continue;

      const midRoutes = routeIndex.get(midId) || [];
      for (const mr of midRoutes) {
        const mrId = mr.route._id.toString();
        if (mrId === fr.route._id.toString()) continue;
        if (!toRouteMap.has(mrId)) continue;
        const toIdx = toRouteMap.get(mrId);
        if (toIdx === mr.idx) continue;

        const leg1 = buildRouteLeg(fr.route, fr.idx, i);
        const leg2 = buildRouteLeg(mr.route, mr.idx, toIdx);
        const isCombined = leg1.mode !== leg2.mode;
        const cat = isCombined ? 'combined' : leg1.mode;
        const totalMin = leg1.durationMinutes + leg2.durationMinutes + 5;
        transferCandidates.push({
          cat,
          legs: [leg1, leg2],
          totalMin,
          fare: leg1.fareInr + leg2.fareInr,
        });
      }
    }
  }

  // Keep best single-transfer routes (combined + bus + metro)
  transferCandidates.sort((a, b) => a.totalMin - b.totalMin || a.fare - b.fare);
  let combinedCount = 0;
  let sameModeTransferCount = 0;
  for (const cand of transferCandidates) {
    if (cand.cat === 'combined' && combinedCount < 4) {
      addOption('combined', cand.legs);
      combinedCount++;
    } else if (cand.cat !== 'combined' && sameModeTransferCount < 3) {
      addOption(cand.cat, cand.legs);
      sameModeTransferCount++;
    }
    if (combinedCount >= 4 && sameModeTransferCount >= 3) break;
  }

  // 3. Walk + transit if no direct route or to provide a useful combined walk+metro option
  const walkToMetroCandidates = [];
  for (const tr of toRoutes) {
    if (tr.route.mode !== 'metro') continue;
    for (let i = 0; i < tr.route.stops.length; i++) {
      if (i === tr.idx) continue;
      const boardingStop = tr.route.stops[i].stop;
      if (!boardingStop) continue;
      const walkDist = haversineKm(fromStop.lat, fromStop.lng, boardingStop.lat, boardingStop.lng);
      if (walkDist > 0.15 && walkDist <= 2.2) {
        const wLeg = buildWalkLeg(fromStop, boardingStop);
        const mLeg = buildRouteLeg(tr.route, i, tr.idx);
        walkToMetroCandidates.push({
          legs: [wLeg, mLeg],
          totalMin: wLeg.durationMinutes + mLeg.durationMinutes,
        });
      }
    }
  }
  walkToMetroCandidates.sort((a, b) => a.totalMin - b.totalMin);
  if (walkToMetroCandidates.length > 0 && options.filter((o) => o.category === 'metro').length === 0) {
    addOption('combined', walkToMetroCandidates[0].legs);
  }

  // 4. Transit + short walk at destination if we still have few options
  if (options.length < 3) {
    const transitWalkDest = [];
    for (const fr of fromRoutes) {
      for (let i = 0; i < fr.route.stops.length; i++) {
        if (i === fr.idx) continue;
        const dropStop = fr.route.stops[i].stop;
        if (!dropStop) continue;
        const walkDist = haversineKm(dropStop.lat, dropStop.lng, toStop.lat, toStop.lng);
        if (walkDist > 0.15 && walkDist <= 2.5) {
          const tLeg = buildRouteLeg(fr.route, fr.idx, i);
          const wLeg = buildWalkLeg(dropStop, toStop);
          transitWalkDest.push({
            legs: [tLeg, wLeg],
            totalMin: tLeg.durationMinutes + wLeg.durationMinutes,
          });
        }
      }
    }
    transitWalkDest.sort((a, b) => a.totalMin - b.totalMin);
    if (transitWalkDest.length > 0) {
      addOption('combined', transitWalkDest[0].legs);
    }
  }

  // 5. Always include pure walking option (clearly labelled even if long)
  const walkLeg = buildWalkLeg(fromStop, toStop);
  addOption('walk', [walkLeg]);

  // Sort according to user preference
  if (sort === 'cheapest') {
    options.sort((a, b) => {
      // Keep walking last if it's > 3 km and there are paid transit options
      const aLongWalk = a.category === 'walk' && a.distanceKm > 3 ? 1 : 0;
      const bLongWalk = b.category === 'walk' && b.distanceKm > 3 ? 1 : 0;
      if (aLongWalk !== bLongWalk) return aLongWalk - bLongWalk;
      return a.fareInr - b.fareInr || a.durationMinutes - b.durationMinutes;
    });
  } else if (sort === 'fewest_transfers') {
    options.sort((a, b) => {
      const aLongWalk = a.category === 'walk' && a.distanceKm > 3 ? 1 : 0;
      const bLongWalk = b.category === 'walk' && b.distanceKm > 3 ? 1 : 0;
      if (aLongWalk !== bLongWalk) return aLongWalk - bLongWalk;
      return a.transfers - b.transfers || a.durationMinutes - b.durationMinutes;
    });
  } else {
    // fastest (default)
    options.sort((a, b) => a.durationMinutes - b.durationMinutes || a.fareInr - b.fareInr);
  }

  return options.map((opt, idx) => ({
    ...opt,
    id: `opt_${idx + 1}`,
    recommended: idx === 0,
  }));
}

module.exports = { planJourneys, computeFare };
