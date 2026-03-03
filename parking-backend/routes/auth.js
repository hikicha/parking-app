const express = require('express');
const bcrypt = require('bcryptjs');
const { db } = require('../database');
const { createToken } = require('../middleware/auth');

const router = express.Router();

// Stub: in production this sends a real email via AWS SES
function sendEmail(to, subject, body) {
  console.log('\n📧 [EMAIL STUB]');
  console.log(`  To: ${to}`);
  console.log(`  Subject: ${subject}`);
  console.log(`  Body: ${body}\n`);
}

// POST /api/auth/register — Employee self-registration
router.post('/register', (req, res) => {
  const { employee_code, name, email, password, location_id, vehicle_id } = req.body;

  if (!employee_code || !name || !email || !password || !location_id) {
    return res.status(400).json({ error: 'employee_code, name, email, password, location_id are required' });
  }

  const location = db.prepare('SELECT id FROM locations WHERE id = ?').get(location_id);
  if (!location) return res.status(400).json({ error: 'Invalid location_id' });

  const existingCode = db.prepare('SELECT id FROM employees WHERE employee_code = ?').get(employee_code);
  if (existingCode) return res.status(409).json({ error: 'Employee code already registered' });

  const existingEmail = db.prepare('SELECT id FROM employees WHERE email = ?').get(email);
  if (existingEmail) return res.status(409).json({ error: 'Email already registered' });

  const hash = bcrypt.hashSync(password, 10);

  const result = db.prepare(`
    INSERT INTO employees (employee_code, name, email, password_hash, location_id, vehicle_id, status)
    VALUES (?, ?, ?, ?, ?, ?, 'pending')
  `).run(employee_code, name, email, hash, location_id, vehicle_id || null);

  res.status(201).json({
    message: 'Registration submitted. Awaiting admin approval.',
    employee_id: result.lastInsertRowid
  });
});

// POST /api/auth/login — Employee / Admin login
router.post('/login', (req, res) => {
  const { email, password } = req.body;
  if (!email || !password) return res.status(400).json({ error: 'email and password are required' });

  const employee = db.prepare('SELECT * FROM employees WHERE email = ?').get(email);
  if (!employee) return res.status(401).json({ error: 'Invalid credentials' });

  const valid = bcrypt.compareSync(password, employee.password_hash);
  if (!valid) return res.status(401).json({ error: 'Invalid credentials' });

  if (employee.status === 'pending') {
    return res.status(403).json({
      error: 'pending',
      message: 'Admin is working to approve your request. If you see a delay, request to connect with them.'
    });
  }

  // Check if this employee is also an admin
  const admin = db.prepare('SELECT * FROM admins WHERE employee_id = ?').get(employee.id);
  const role = admin ? 'admin' : 'employee';

  const token = createToken({
    id: employee.id,
    role,
    location_id: employee.location_id,
    name: employee.name
  });

  res.json({
    token,
    role,
    name: employee.name,
    location_id: employee.location_id
  });
});

// POST /api/auth/otp/request — Service Helper requests OTP
router.post('/otp/request', (req, res) => {
  const { phone_number } = req.body;
  if (!phone_number) return res.status(400).json({ error: 'phone_number is required' });

  const helper = db.prepare('SELECT id FROM service_helpers WHERE phone_number = ?').get(phone_number);
  if (!helper) return res.status(404).json({ error: 'No service helper found with this phone number' });

  // STUB: In production, send real OTP via AWS SNS
  console.log(`\n📱 [OTP STUB] OTP for ${phone_number}: 123456\n`);

  res.json({ message: 'OTP sent. Use 123456 for local testing.' });
});

// POST /api/auth/otp/verify — Service Helper verifies OTP
router.post('/otp/verify', (req, res) => {
  const { phone_number, otp } = req.body;
  if (!phone_number || !otp) return res.status(400).json({ error: 'phone_number and otp are required' });

  if (otp !== '123456') return res.status(401).json({ error: 'Invalid OTP' });

  const helper = db.prepare('SELECT * FROM service_helpers WHERE phone_number = ?').get(phone_number);
  if (!helper) return res.status(404).json({ error: 'Service helper not found' });

  // Token expires in 2 hours
  const token = createToken({
    id: helper.id,
    role: 'service_helper',
    location_id: helper.location_id,
    name: helper.name
  }, '2h');

  res.json({ token, role: 'service_helper', name: helper.name });
});

module.exports = router;
module.exports.sendEmail = sendEmail;
