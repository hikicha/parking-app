// LOCAL TESTING ONLY — This file should be removed before production deployment
const express = require('express');
const { db } = require('../database');

const router = express.Router();

// POST /api/dev/reset — Simulates the midnight check-in reset
router.post('/reset', (req, res) => {
  const today = new Date().toISOString().split('T')[0];

  db.transaction(() => {
    // Deactivate all active check-ins for today
    db.prepare(`UPDATE check_ins SET is_active = 0 WHERE date = ? AND is_active = 1`).run(today);
    // Reset checked_in slots back to free
    db.prepare(`UPDATE slots SET state = 'free', updated_at = datetime('now') WHERE state = 'checked_in'`).run();
  })();

  console.log(`\n🕛 [DEV RESET] All check-ins cleared for ${today}\n`);
  res.json({ message: `Midnight reset done. All check-ins for ${today} cleared.` });
});

// GET /api/dev/status — Quick overview of the database for debugging
router.get('/status', (req, res) => {
  const locations = db.prepare('SELECT COUNT(*) as count FROM locations').get();
  const employees = db.prepare('SELECT COUNT(*) as count FROM employees').get();
  const slots = db.prepare('SELECT COUNT(*) as count FROM slots').get();
  const freeSlots = db.prepare("SELECT COUNT(*) as count FROM slots WHERE state = 'free'").get();
  const checkedIn = db.prepare("SELECT COUNT(*) as count FROM slots WHERE state = 'checked_in'").get();
  const unregistered = db.prepare("SELECT COUNT(*) as count FROM slots WHERE state = 'unregistered_parking'").get();
  const activeCheckins = db.prepare('SELECT COUNT(*) as count FROM check_ins WHERE is_active = 1').get();

  res.json({
    locations: locations.count,
    employees: employees.count,
    slots: { total: slots.count, free: freeSlots.count, checked_in: checkedIn.count, unregistered_parking: unregistered.count },
    active_checkins: activeCheckins.count
  });
});

// POST /api/dev/seed — Seed sample data for quick testing
router.post('/seed', (req, res) => {
  const bcrypt = require('bcryptjs');

  db.transaction(() => {
    // Create a sample location
    let location = db.prepare("SELECT id FROM locations WHERE name = 'HQ Office'").get();
    if (!location) {
      const r = db.prepare("INSERT INTO locations (name) VALUES ('HQ Office')").run();
      location = { id: r.lastInsertRowid };
    }

    // Create a sample employee
    let emp = db.prepare("SELECT id FROM employees WHERE employee_code = 'EMP001'").get();
    if (!emp) {
      const hash = bcrypt.hashSync('Password@1', 10);
      const r = db.prepare(`
        INSERT INTO employees (employee_code, name, email, password_hash, location_id, status)
        VALUES ('EMP001', 'Alice Employee', 'alice@company.com', ?, ?, 'active')
      `).run(hash, location.id);
      emp = { id: r.lastInsertRowid };
    }

    // Create a sample admin employee
    let adminEmp = db.prepare("SELECT id FROM employees WHERE employee_code = 'ADM001'").get();
    if (!adminEmp) {
      const hash = bcrypt.hashSync('Password@1', 10);
      const r = db.prepare(`
        INSERT INTO employees (employee_code, name, email, password_hash, location_id, status)
        VALUES ('ADM001', 'Bob Admin', 'bob@company.com', ?, ?, 'active')
      `).run(hash, location.id);
      adminEmp = { id: r.lastInsertRowid };
      db.prepare('INSERT OR IGNORE INTO admins (employee_id, location_id) VALUES (?, ?)').run(adminEmp.id, location.id);
    }

    // Create floors
    let floor1 = db.prepare('SELECT id FROM floors WHERE location_id = ? AND floor_number = ?').get(location.id, '1');
    if (!floor1) {
      const r = db.prepare('INSERT INTO floors (location_id, floor_number) VALUES (?, ?)').run(location.id, '1');
      floor1 = { id: r.lastInsertRowid };
    }

    // Create slots A1-A5
    ['A1','A2','A3','A4','A5'].forEach(code => {
      db.prepare('INSERT OR IGNORE INTO slots (floor_id, slot_code) VALUES (?, ?)').run(floor1.id, code);
    });

    // Create a service helper
    db.prepare(`INSERT OR IGNORE INTO service_helpers (phone_number, name, location_id) VALUES (?, ?, ?)`).run('9999999999', 'Charlie Helper', location.id);
  })();

  console.log('\n🌱 [SEED] Sample data created\n');
  res.json({
    message: 'Sample data seeded successfully',
    credentials: {
      employee: { email: 'alice@company.com', password: 'Password@1' },
      admin: { email: 'bob@company.com', password: 'Password@1' },
      super_admin: { username: 'superadmin', password: 'Admin@123' },
      service_helper: { phone_number: '9999999999', otp: '123456' }
    },
    location: 'HQ Office',
    floor: '1',
    slots: ['A1', 'A2', 'A3', 'A4', 'A5']
  });
});

module.exports = router;
