const express = require('express');
const bcrypt = require('bcryptjs');
const { db } = require('../database');
const { authenticate, createToken } = require('../middleware/auth');

const router = express.Router();
const auth = authenticate('super_admin');

// POST /api/super-admin/login
router.post('/login', (req, res) => {
  const { username, password } = req.body;
  if (!username || !password) return res.status(400).json({ error: 'username and password are required' });

  const sa = db.prepare('SELECT * FROM super_admins WHERE username = ?').get(username);
  if (!sa) return res.status(401).json({ error: 'Invalid credentials' });

  const valid = bcrypt.compareSync(password, sa.password_hash);
  if (!valid) return res.status(401).json({ error: 'Invalid credentials' });

  const token = createToken({ id: sa.id, role: 'super_admin', username: sa.username });
  res.json({ token, role: 'super_admin', username: sa.username });
});

// GET /api/super-admin/locations — List all locations (public, needed for registration form)
router.get('/locations', (req, res) => {
  const locations = db.prepare('SELECT id, name, created_at FROM locations ORDER BY name').all();
  res.json(locations);
});

// POST /api/super-admin/locations — Create a location
router.post('/locations', auth, (req, res) => {
  const { name } = req.body;
  if (!name) return res.status(400).json({ error: 'name is required' });

  const existing = db.prepare('SELECT id FROM locations WHERE name = ?').get(name);
  if (existing) return res.status(409).json({ error: 'Location already exists' });

  const result = db.prepare('INSERT INTO locations (name) VALUES (?)').run(name);
  res.status(201).json({ id: result.lastInsertRowid, name });
});

// GET /api/super-admin/employees — List all employees (optionally filter by location)
router.get('/employees', auth, (req, res) => {
  const { location_id } = req.query;
  let query = `
    SELECT e.id, e.employee_code, e.name, e.email, e.status, e.vehicle_id,
           l.name as location_name, e.location_id,
           CASE WHEN a.id IS NOT NULL THEN 1 ELSE 0 END as is_admin
    FROM employees e
    JOIN locations l ON l.id = e.location_id
    LEFT JOIN admins a ON a.employee_id = e.id
  `;
  const params = [];
  if (location_id) {
    query += ' WHERE e.location_id = ?';
    params.push(location_id);
  }
  query += ' ORDER BY l.name, e.name';

  const employees = db.prepare(query).all(...params);
  res.json(employees);
});

// POST /api/super-admin/employees/:id/make-admin — Assign employee as admin for a location
router.post('/employees/:id/make-admin', auth, (req, res) => {
  const { location_id } = req.body;
  if (!location_id) return res.status(400).json({ error: 'location_id is required' });

  const employee = db.prepare('SELECT * FROM employees WHERE id = ? AND status = ?').get(req.params.id, 'active');
  if (!employee) return res.status(404).json({ error: 'Active employee not found' });

  const location = db.prepare('SELECT id FROM locations WHERE id = ?').get(location_id);
  if (!location) return res.status(400).json({ error: 'Invalid location_id' });

  const existing = db.prepare('SELECT id FROM admins WHERE employee_id = ?').get(req.params.id);
  if (existing) {
    // Update their admin location
    db.prepare('UPDATE admins SET location_id = ? WHERE employee_id = ?').run(location_id, req.params.id);
    return res.json({ message: `${employee.name} is now admin for this location` });
  }

  db.prepare('INSERT INTO admins (employee_id, location_id) VALUES (?, ?)').run(req.params.id, location_id);
  res.status(201).json({ message: `${employee.name} has been made admin for this location` });
});

// DELETE /api/super-admin/employees/:id/remove-admin — Remove admin role
router.delete('/employees/:id/remove-admin', auth, (req, res) => {
  const result = db.prepare('DELETE FROM admins WHERE employee_id = ?').run(req.params.id);
  if (result.changes === 0) return res.status(404).json({ error: 'This employee is not an admin' });
  res.json({ message: 'Admin role removed' });
});

module.exports = router;
