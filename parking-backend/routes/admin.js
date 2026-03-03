const express = require('express');
const { db } = require('../database');
const { authenticate } = require('../middleware/auth');
const { sendEmail } = require('./auth');

const router = express.Router();
const auth = authenticate('admin');

// GET /api/admin/registrations — List pending registrations at admin's location
router.get('/registrations', auth, (req, res) => {
  const pending = db.prepare(`
    SELECT e.id, e.employee_code, e.name, e.email, e.vehicle_id, e.created_at
    FROM employees e
    WHERE e.location_id = ? AND e.status = 'pending'
    ORDER BY e.created_at ASC
  `).all(req.user.location_id);
  res.json(pending);
});

// POST /api/admin/registrations/:id/approve — Approve an employee registration
router.post('/registrations/:id/approve', auth, (req, res) => {
  const employee = db.prepare(`
    SELECT * FROM employees WHERE id = ? AND location_id = ? AND status = 'pending'
  `).get(req.params.id, req.user.location_id);

  if (!employee) return res.status(404).json({ error: 'Pending registration not found' });

  db.prepare(`
    UPDATE employees SET status = 'active', updated_at = datetime('now') WHERE id = ?
  `).run(employee.id);

  sendEmail(
    employee.email,
    'Parking App - Registration Approved',
    `Hi ${employee.name}, your registration has been approved. You can now log in to the parking app.`
  );

  res.json({ message: `${employee.name} approved successfully` });
});

// GET /api/admin/floors — List floors at admin's location
router.get('/floors', auth, (req, res) => {
  const floors = db.prepare(`
    SELECT id, floor_number FROM floors WHERE location_id = ? ORDER BY floor_number
  `).all(req.user.location_id);
  res.json(floors);
});

// POST /api/admin/floors — Add a new floor
router.post('/floors', auth, (req, res) => {
  const { floor_number } = req.body;
  if (!floor_number) return res.status(400).json({ error: 'floor_number is required' });

  const existing = db.prepare(`
    SELECT id FROM floors WHERE location_id = ? AND floor_number = ?
  `).get(req.user.location_id, floor_number);
  if (existing) return res.status(409).json({ error: 'Floor already exists' });

  const result = db.prepare(`
    INSERT INTO floors (location_id, floor_number) VALUES (?, ?)
  `).run(req.user.location_id, floor_number);

  res.status(201).json({ id: result.lastInsertRowid, floor_number });
});

// GET /api/admin/floors/:id/slots — View all slots on a floor
router.get('/floors/:id/slots', auth, (req, res) => {
  const floor = db.prepare('SELECT * FROM floors WHERE id = ?').get(req.params.id);
  if (!floor) return res.status(404).json({ error: 'Floor not found' });
  if (floor.location_id !== req.user.location_id) return res.status(403).json({ error: 'Access denied' });

  const slots = db.prepare(`
    SELECT id, slot_code, state, updated_at FROM slots WHERE floor_id = ? ORDER BY slot_code
  `).all(req.params.id);
  res.json(slots);
});

// POST /api/admin/floors/:id/slots — Add a new slot
router.post('/floors/:id/slots', auth, (req, res) => {
  const { slot_code } = req.body;
  if (!slot_code) return res.status(400).json({ error: 'slot_code is required' });

  const floor = db.prepare('SELECT * FROM floors WHERE id = ?').get(req.params.id);
  if (!floor) return res.status(404).json({ error: 'Floor not found' });
  if (floor.location_id !== req.user.location_id) return res.status(403).json({ error: 'Access denied' });

  const existing = db.prepare('SELECT id FROM slots WHERE floor_id = ? AND slot_code = ?').get(req.params.id, slot_code);
  if (existing) return res.status(409).json({ error: 'Slot already exists on this floor' });

  const result = db.prepare(`
    INSERT INTO slots (floor_id, slot_code, state) VALUES (?, ?, 'free')
  `).run(req.params.id, slot_code);

  // Notify all employees at this location
  const employees = db.prepare(`SELECT email, name FROM employees WHERE location_id = ? AND status = 'active'`).all(req.user.location_id);
  employees.forEach(emp => {
    sendEmail(
      emp.email,
      'Parking App - New Slot Added',
      `Hi ${emp.name}, a new parking slot has been added: Floor ${floor.floor_number}, Slot ${slot_code}.`
    );
  });

  res.status(201).json({ id: result.lastInsertRowid, slot_code, state: 'free' });
});

// DELETE /api/admin/slots/:id — Delete a slot
router.delete('/slots/:id', auth, (req, res) => {
  const slot = db.prepare(`
    SELECT s.*, f.floor_number, f.location_id FROM slots s
    JOIN floors f ON f.id = s.floor_id
    WHERE s.id = ?
  `).get(req.params.id);

  if (!slot) return res.status(404).json({ error: 'Slot not found' });
  if (slot.location_id !== req.user.location_id) return res.status(403).json({ error: 'Access denied' });

  const today = new Date().toISOString().split('T')[0];

  const doDelete = db.transaction(() => {
    // If slot has active check-in, notify that employee
    if (slot.state === 'checked_in') {
      const checkin = db.prepare(`
        SELECT ci.*, e.email, e.name FROM check_ins ci
        JOIN employees e ON e.id = ci.employee_id
        WHERE ci.slot_id = ? AND ci.date = ? AND ci.is_active = 1
      `).get(slot.id, today);

      if (checkin) {
        sendEmail(
          checkin.email,
          'Parking App - Your Slot Has Been Removed',
          `Hi ${checkin.name}, slot Floor ${slot.floor_number} - ${slot.slot_code} has been removed by the admin. Your check-in today is still valid, but please do not use this slot from tomorrow.`
        );
        // Deactivate the check-in
        db.prepare('UPDATE check_ins SET is_active = 0 WHERE id = ?').run(checkin.id);
      }
    }

    // Remove any unregistered parking record
    db.prepare('DELETE FROM unregistered_parkings WHERE slot_id = ?').run(slot.id);
    // Remove all check-in history
    db.prepare('DELETE FROM check_ins WHERE slot_id = ?').run(slot.id);
    // Delete the slot
    db.prepare('DELETE FROM slots WHERE id = ?').run(slot.id);
  });

  doDelete();

  // Notify all active employees
  const employees = db.prepare(`SELECT email, name FROM employees WHERE location_id = ? AND status = 'active'`).all(req.user.location_id);
  employees.forEach(emp => {
    sendEmail(
      emp.email,
      'Parking App - Slot Removed',
      `Hi ${emp.name}, parking slot Floor ${slot.floor_number} - ${slot.slot_code} has been permanently removed.`
    );
  });

  res.json({ message: `Slot ${slot.slot_code} on Floor ${slot.floor_number} deleted successfully` });
});

// POST /api/admin/free-all — Free all slots across all floors at this location
router.post('/free-all', auth, (req, res) => {
  const floors = db.prepare('SELECT id FROM floors WHERE location_id = ?').all(req.user.location_id);
  if (floors.length === 0) return res.json({ message: 'No slots to free' });

  const floorIds = floors.map(f => f.id);
  const placeholders = floorIds.map(() => '?').join(',');

  db.transaction(() => {
    db.prepare(`UPDATE check_ins SET is_active = 0
      WHERE slot_id IN (SELECT id FROM slots WHERE floor_id IN (${placeholders})) AND is_active = 1
    `).run(...floorIds);

    db.prepare(`DELETE FROM unregistered_parkings
      WHERE slot_id IN (SELECT id FROM slots WHERE floor_id IN (${placeholders}))
    `).run(...floorIds);

    db.prepare(`UPDATE slots SET state = 'free', updated_at = datetime('now')
      WHERE floor_id IN (${placeholders})
    `).run(...floorIds);
  })();

  res.json({ message: 'All slots freed successfully' });
});

// DELETE /api/admin/slots/:id/checkin — Admin force-releases a single checked-in slot
router.delete('/slots/:id/checkin', auth, (req, res) => {
  const slot = db.prepare(`
    SELECT s.*, f.location_id, f.floor_number FROM slots s
    JOIN floors f ON f.id = s.floor_id WHERE s.id = ?
  `).get(req.params.id);

  if (!slot) return res.status(404).json({ error: 'Slot not found' });
  if (slot.location_id !== req.user.location_id) return res.status(403).json({ error: 'Access denied' });
  if (slot.state !== 'checked_in') return res.status(400).json({ error: 'Slot is not checked in' });

  const today = new Date().toISOString().split('T')[0];
  db.transaction(() => {
    db.prepare(`UPDATE check_ins SET is_active = 0 WHERE slot_id = ? AND date = ? AND is_active = 1`).run(slot.id, today);
    db.prepare(`UPDATE slots SET state = 'free', updated_at = datetime('now') WHERE id = ?`).run(slot.id);
  })();

  res.json({ message: `Slot ${slot.slot_code} freed` });
});

// POST /api/admin/service-helpers — Add a new service helper
router.post('/service-helpers', auth, (req, res) => {
  const { phone_number, name } = req.body;
  if (!phone_number || !name) return res.status(400).json({ error: 'phone_number and name are required' });

  const existing = db.prepare('SELECT id FROM service_helpers WHERE phone_number = ?').get(phone_number);
  if (existing) return res.status(409).json({ error: 'Phone number already registered' });

  const result = db.prepare(`
    INSERT INTO service_helpers (phone_number, name, location_id) VALUES (?, ?, ?)
  `).run(phone_number, name, req.user.location_id);

  res.status(201).json({ id: result.lastInsertRowid, phone_number, name });
});

// GET /api/admin/service-helpers — List service helpers at admin's location
router.get('/service-helpers', auth, (req, res) => {
  const helpers = db.prepare(`
    SELECT id, phone_number, name, created_at FROM service_helpers WHERE location_id = ?
  `).all(req.user.location_id);
  res.json(helpers);
});

// GET /api/admin/unregistered-parking?date=YYYY-MM-DD — View unregistered parking records
router.get('/unregistered-parking', auth, (req, res) => {
  const date = req.query.date || new Date().toISOString().split('T')[0];

  const records = db.prepare(`
    SELECT
      up.id, up.vehicle_number, up.date, up.marked_at, up.updated_at,
      s.slot_code, f.floor_number,
      sh.name as marked_by_name
    FROM unregistered_parkings up
    JOIN slots s ON s.id = up.slot_id
    JOIN floors f ON f.id = s.floor_id
    JOIN service_helpers sh ON sh.id = up.marked_by
    WHERE f.location_id = ? AND up.date = ?
    ORDER BY up.marked_at DESC
  `).all(req.user.location_id, date);

  res.json(records);
});

// DELETE /api/admin/unregistered-parking/:id — Unmark a slot (makes it free)
router.delete('/unregistered-parking/:id', auth, (req, res) => {
  const record = db.prepare(`
    SELECT up.*, f.location_id FROM unregistered_parkings up
    JOIN slots s ON s.id = up.slot_id
    JOIN floors f ON f.id = s.floor_id
    WHERE up.id = ?
  `).get(req.params.id);

  if (!record) return res.status(404).json({ error: 'Record not found' });
  if (record.location_id !== req.user.location_id) return res.status(403).json({ error: 'Access denied' });

  db.transaction(() => {
    db.prepare('DELETE FROM unregistered_parkings WHERE id = ?').run(record.id);
    db.prepare(`UPDATE slots SET state = 'free', updated_at = datetime('now') WHERE id = ?`).run(record.slot_id);
  })();

  res.json({ message: 'Slot unmarked and is now free' });
});

module.exports = router;
