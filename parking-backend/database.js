const Database = require('better-sqlite3');
const path = require('path');

const db = new Database(path.join(__dirname, 'parking.db'));

// Enable WAL mode for better concurrency
db.pragma('journal_mode = WAL');
db.pragma('foreign_keys = ON');

function initDb() {
  db.exec(`
    CREATE TABLE IF NOT EXISTS locations (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL UNIQUE,
      created_at TEXT DEFAULT (datetime('now'))
    );

    CREATE TABLE IF NOT EXISTS employees (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      employee_code TEXT NOT NULL UNIQUE,
      name TEXT NOT NULL,
      email TEXT NOT NULL UNIQUE,
      password_hash TEXT NOT NULL,
      location_id INTEGER NOT NULL REFERENCES locations(id),
      vehicle_id TEXT,
      status TEXT NOT NULL DEFAULT 'pending' CHECK(status IN ('pending', 'active')),
      created_at TEXT DEFAULT (datetime('now')),
      updated_at TEXT DEFAULT (datetime('now'))
    );

    CREATE TABLE IF NOT EXISTS admins (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      employee_id INTEGER NOT NULL UNIQUE REFERENCES employees(id),
      location_id INTEGER NOT NULL REFERENCES locations(id),
      created_at TEXT DEFAULT (datetime('now'))
    );

    CREATE TABLE IF NOT EXISTS super_admins (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      username TEXT NOT NULL UNIQUE,
      password_hash TEXT NOT NULL,
      created_at TEXT DEFAULT (datetime('now'))
    );

    CREATE TABLE IF NOT EXISTS service_helpers (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      phone_number TEXT NOT NULL UNIQUE,
      name TEXT NOT NULL,
      location_id INTEGER NOT NULL REFERENCES locations(id),
      created_at TEXT DEFAULT (datetime('now'))
    );

    CREATE TABLE IF NOT EXISTS floors (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      location_id INTEGER NOT NULL REFERENCES locations(id),
      floor_number TEXT NOT NULL,
      created_at TEXT DEFAULT (datetime('now')),
      UNIQUE(location_id, floor_number)
    );

    CREATE TABLE IF NOT EXISTS slots (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      floor_id INTEGER NOT NULL REFERENCES floors(id),
      slot_code TEXT NOT NULL,
      state TEXT NOT NULL DEFAULT 'free' CHECK(state IN ('free', 'checked_in', 'unregistered_parking')),
      created_at TEXT DEFAULT (datetime('now')),
      updated_at TEXT DEFAULT (datetime('now')),
      UNIQUE(floor_id, slot_code)
    );

    CREATE TABLE IF NOT EXISTS check_ins (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      slot_id INTEGER NOT NULL REFERENCES slots(id),
      employee_id INTEGER NOT NULL REFERENCES employees(id),
      date TEXT NOT NULL,
      checked_in_at TEXT DEFAULT (datetime('now')),
      is_active INTEGER NOT NULL DEFAULT 1
    );

    CREATE TABLE IF NOT EXISTS unregistered_parkings (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      slot_id INTEGER NOT NULL UNIQUE REFERENCES slots(id),
      vehicle_number TEXT NOT NULL,
      marked_by INTEGER NOT NULL REFERENCES service_helpers(id),
      date TEXT NOT NULL,
      marked_at TEXT DEFAULT (datetime('now')),
      updated_at TEXT DEFAULT (datetime('now'))
    );

    CREATE INDEX IF NOT EXISTS idx_checkins_slot_date ON check_ins(slot_id, date, is_active);
    CREATE INDEX IF NOT EXISTS idx_checkins_employee_date ON check_ins(employee_id, date, is_active);
    CREATE INDEX IF NOT EXISTS idx_slots_floor_state ON slots(floor_id, state);
    CREATE INDEX IF NOT EXISTS idx_unreg_slot_date ON unregistered_parkings(slot_id, date);
  `);

  // Seed a default super admin (username: superadmin, password: Admin@123)
  const bcrypt = require('bcryptjs');
  const existing = db.prepare('SELECT id FROM super_admins WHERE username = ?').get('superadmin');
  if (!existing) {
    const hash = bcrypt.hashSync('Admin@123', 10);
    db.prepare('INSERT INTO super_admins (username, password_hash) VALUES (?, ?)').run('superadmin', hash);
    console.log('  ✓ Default super admin created: username=superadmin password=Admin@123');
  }
}

module.exports = { db, initDb };
