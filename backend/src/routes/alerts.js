const express = require('express');
const Alert = require('../models/Alert');

const router = express.Router();

// GET /api/alerts?mode=all|bus|metro&includeInactive=false
router.get('/', async (req, res, next) => {
  try {
    const { mode, includeInactive } = req.query;
    const filter = includeInactive === 'true' ? {} : { active: true };
    if (mode && ['bus', 'metro'].includes(mode)) {
      filter.$or = [{ mode }, { mode: 'all' }];
    }

    const docs = await Alert.find(filter).sort({ active: -1, createdAt: -1 }).lean();
    res.json({
      alerts: docs.map((a) => ({
        id: a._id.toString(),
        title: a.title,
        message: a.message,
        severity: a.severity,
        mode: a.mode,
        routeCode: a.routeCode,
        delayMinutes: a.delayMinutes,
        active: a.active,
        isSampleData: a.isSampleData,
        createdAt: a.createdAt,
        updatedAt: a.updatedAt,
      })),
    });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
