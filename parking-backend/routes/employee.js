const express = require('express');
const { db } = require('../database');
const { authenticate } = require('../middleware/auth');

const router = express.Router();
const auth = authenticate('employee', 'admin');

// GET /api/me — Get own profile
router.get('/me', auth, (req, res) => {
  const employee = db.prepare(`
    SELECT e.id, e.employee_code, e.name, e.email, e.vehicle_id, e.status,
           l.name as location_name, e.location_id
    FROM employees e
    JOIN locations l ON l.id = e.location_id
    WHERE e.id = ?
  `).get(req.user.id);

  if (!employee) return res.status(404).json({ error: 'Employee not found' });
  res.json(employee);
});

// PUT /api/me/vehicle — Update vehicle ID
router.put('/me/vehicle', auth, (req, res) => {
  const { vehicle_id } = req.body;
  db.prepare(`
    UPDATE employees SET vehicle_id = ?, updated_at = datetime('now') WHERE id = ?
  `).run(vehicle_id || null, req.user.id);
  res.json({ message: 'Vehicle ID updated' });
});

// GET /api/me/parking-status — Active check-in + last 3 distinct recently used free slots
router.get('/me/parking-status', auth, (req, res) => {
  const today = new Date().toISOString().split('T')[0];

  const active = db.prepare(`
    SELECT s.id as slot_id, s.slot_code, f.id as floor_id, f.floor_number
    FROM check_ins ci
    JOIN slots s ON s.id = ci.slot_id
    JOIN floors f ON f.id = s.floor_id
    WHERE ci.employee_id = ? AND ci.date = ? AND ci.is_active = 1
    LIMIT 1
  `).get(req.user.id, today);

  const recent = db.prepare(`
    SELECT s.id as slot_id, s.slot_code, f.id as floor_id, f.floor_number,
           MAX(ci.date) as last_used
    FROM check_ins ci
    JOIN slots s ON s.id = ci.slot_id
    JOIN floors f ON f.id = s.floor_id
    WHERE ci.employee_id = ?
      AND s.state = 'free'
    GROUP BY s.id
    ORDER BY last_used DESC
    LIMIT 3
  `).all(req.user.id);

  res.json({ active_checkin: active || null, recent_slots: recent });
});

// GET /api/floors — List floors at my location
router.get('/floors', auth, (req, res) => {
  const floors = db.prepare(`
    SELECT id, floor_number FROM floors WHERE location_id = ? ORDER BY floor_number
  `).all(req.user.location_id);
  res.json(floors);
});

// GET /api/floors/:id/slots — List all slots on a floor (employee view)
router.get('/floors/:id/slots', auth, (req, res) => {
  const floor = db.prepare('SELECT * FROM floors WHERE id = ?').get(req.params.id);
  if (!floor) return res.status(404).json({ error: 'Floor not found' });

  // Verify floor belongs to employee's location
  if (floor.location_id !== req.user.location_id) {
    return res.status(403).json({ error: 'Floor does not belong to your location' });
  }

  // Employee cannot see unregistered_parking slots — they appear as unavailable
  const slots = db.prepare(`
    SELECT
      s.id,
      s.slot_code,
      CASE
        WHEN s.state = 'unregistered_parking' THEN 'unavailable'
        ELSE s.state
      END as state,
      ci.employee_id as checked_in_by_me
    FROM slots s
    LEFT JOIN check_ins ci
      ON ci.slot_id = s.id
      AND ci.date = date('now')
      AND ci.is_active = 1
      AND ci.employee_id = ?
    WHERE s.floor_id = ?
    ORDER BY s.slot_code
  `).all(req.user.id, req.params.id);

  res.json(slots);
});

// POST /api/slots/:id/checkin — Check into a slot (atomic)
router.post('/slots/:id/checkin', auth, (req, res) => {
  const slotId = Number(req.params.id);
  const today = new Date().toISOString().split('T')[0];

  // Run in a transaction to guarantee atomicity
  const doCheckin = db.transaction(() => {
    // Check if employee already has an active check-in today
    const existing = db.prepare(`
      SELECT id FROM check_ins
      WHERE employee_id = ? AND date = ? AND is_active = 1
    `).get(req.user.id, today);

    if (existing) {
      return { status: 409, error: 'You already have an active check-in today. Please uncheck first.' };
    }

    // Lock and read the slot state
    const slot = db.prepare(`
      SELECT s.*, f.location_id FROM slots s
      JOIN floors f ON f.id = s.floor_id
      WHERE s.id = ?
    `).get(slotId);

    if (!slot) return { status: 404, error: 'Slot not found' };
    if (slot.location_id !== req.user.location_id) return { status: 403, error: 'Slot not in your location' };
    if (slot.state !== 'free') return { status: 409, error: 'Slot already booked' };

    // Mark slot as checked_in
    db.prepare(`UPDATE slots SET state = 'checked_in', updated_at = datetime('now') WHERE id = ?`).run(slotId);

    // Record the check-in
    db.prepare(`
      INSERT INTO check_ins (slot_id, employee_id, date) VALUES (?, ?, ?)
    `).run(slotId, req.user.id, today);

    return { status: 200, message: 'Checked in successfully' };
  });

  const result = doCheckin();
  res.status(result.status).json(result.error ? { error: result.error } : { message: result.message });
});

// DELETE /api/slots/:id/checkin — Uncheck from a slot
router.delete('/slots/:id/checkin', auth, (req, res) => {
  const slotId = Number(req.params.id);
  const today = new Date().toISOString().split('T')[0];

  const doUncheck = db.transaction(() => {
    const checkin = db.prepare(`
      SELECT id FROM check_ins
      WHERE slot_id = ? AND employee_id = ? AND date = ? AND is_active = 1
    `).get(slotId, req.user.id, today);

    if (!checkin) {
      return { status: 404, error: 'No active check-in found for this slot' };
    }

    db.prepare(`UPDATE check_ins SET is_active = 0 WHERE id = ?`).run(checkin.id);
    db.prepare(`UPDATE slots SET state = 'free', updated_at = datetime('now') WHERE id = ?`).run(slotId);

    return { status: 200, message: 'Slot released successfully' };
  });

  const result = doUncheck();
  res.status(result.status).json(result.error ? { error: result.error } : { message: result.message });
});

module.exports = router;
