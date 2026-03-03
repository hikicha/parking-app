const express = require('express');
const { db } = require('../database');
const { authenticate } = require('../middleware/auth');

const router = express.Router();
const auth = authenticate('service_helper');

// GET /api/sh/floors — List floors at service helper's location
router.get('/floors', auth, (req, res) => {
  const floors = db.prepare(`
    SELECT id, floor_number FROM floors WHERE location_id = ? ORDER BY floor_number
  `).all(req.user.location_id);
  res.json(floors);
});

// GET /api/sh/floors/:id/slots — List slots on a floor (service helper view)
// Shows all slots except checked-in ones (those are legitimately occupied)
router.get('/floors/:id/slots', auth, (req, res) => {
  const floor = db.prepare('SELECT * FROM floors WHERE id = ?').get(req.params.id);
  if (!floor) return res.status(404).json({ error: 'Floor not found' });
  if (floor.location_id !== req.user.location_id) return res.status(403).json({ error: 'Access denied' });

  const slots = db.prepare(`
    SELECT
      s.id, s.slot_code, s.state,
      up.vehicle_number as flagged_vehicle,
      up.id as flag_id
    FROM slots s
    LEFT JOIN unregistered_parkings up ON up.slot_id = s.id
    WHERE s.floor_id = ?
    ORDER BY s.slot_code
  `).all(req.params.id);

  res.json(slots);
});

// POST /api/sh/slots/:id/flag — Mark slot as unregistered parking
router.post('/slots/:id/flag', auth, (req, res) => {
  const { vehicle_number } = req.body;
  if (!vehicle_number) return res.status(400).json({ error: 'vehicle_number is required' });

  const slotId = Number(req.params.id);
  const today = new Date().toISOString().split('T')[0];

  const slot = db.prepare(`
    SELECT s.*, f.location_id FROM slots s
    JOIN floors f ON f.id = s.floor_id
    WHERE s.id = ?
  `).get(slotId);

  if (!slot) return res.status(404).json({ error: 'Slot not found' });
  if (slot.location_id !== req.user.location_id) return res.status(403).json({ error: 'Access denied' });
  if (slot.state === 'checked_in') return res.status(409).json({ error: 'Slot is already legitimately checked in' });

  const doFlag = db.transaction(() => {
    // Remove any previous unregistered_parking record for this slot (last write wins)
    db.prepare('DELETE FROM unregistered_parkings WHERE slot_id = ?').run(slotId);

    db.prepare(`
      INSERT INTO unregistered_parkings (slot_id, vehicle_number, marked_by, date)
      VALUES (?, ?, ?, ?)
    `).run(slotId, vehicle_number, req.user.id, today);

    db.prepare(`UPDATE slots SET state = 'unregistered_parking', updated_at = datetime('now') WHERE id = ?`).run(slotId);
  });

  doFlag();
  res.status(201).json({ message: 'Slot flagged as unregistered parking', vehicle_number });
});

// PUT /api/sh/slots/:id/flag — Edit vehicle number on a flagged slot
router.put('/slots/:id/flag', auth, (req, res) => {
  const { vehicle_number } = req.body;
  if (!vehicle_number) return res.status(400).json({ error: 'vehicle_number is required' });

  const slotId = Number(req.params.id);

  const record = db.prepare(`
    SELECT up.*, f.location_id FROM unregistered_parkings up
    JOIN slots s ON s.id = up.slot_id
    JOIN floors f ON f.id = s.floor_id
    WHERE up.slot_id = ?
  `).get(slotId);

  if (!record) return res.status(404).json({ error: 'No flag found for this slot' });
  if (record.location_id !== req.user.location_id) return res.status(403).json({ error: 'Access denied' });

  db.prepare(`
    UPDATE unregistered_parkings
    SET vehicle_number = ?, updated_at = datetime('now')
    WHERE slot_id = ?
  `).run(vehicle_number, slotId);

  res.json({ message: 'Vehicle number updated', vehicle_number });
});

// DELETE /api/sh/slots/:id/flag — Undo flag (slot goes back to free)
router.delete('/slots/:id/flag', auth, (req, res) => {
  const slotId = Number(req.params.id);

  const record = db.prepare(`
    SELECT up.*, f.location_id FROM unregistered_parkings up
    JOIN slots s ON s.id = up.slot_id
    JOIN floors f ON f.id = s.floor_id
    WHERE up.slot_id = ?
  `).get(slotId);

  if (!record) return res.status(404).json({ error: 'No flag found for this slot' });
  if (record.location_id !== req.user.location_id) return res.status(403).json({ error: 'Access denied' });

  db.transaction(() => {
    db.prepare('DELETE FROM unregistered_parkings WHERE slot_id = ?').run(slotId);
    db.prepare(`UPDATE slots SET state = 'free', updated_at = datetime('now') WHERE id = ?`).run(slotId);
  })();

  res.json({ message: 'Flag removed. Slot is now free.' });
});

module.exports = router;
