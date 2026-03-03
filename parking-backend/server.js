const express = require('express');
const cors = require('cors');
const { initDb } = require('./database');

const app = express();
const PORT = 3000;

// Middleware
app.use(cors());
app.use(express.json());

// Initialize database and tables
console.log('Initializing database...');
initDb();
console.log('Database ready.\n');

// Routes
app.use('/api/auth', require('./routes/auth'));
app.use('/api', require('./routes/employee'));
app.use('/api/admin', require('./routes/admin'));
app.use('/api/sh', require('./routes/service_helper'));
app.use('/api/super-admin', require('./routes/super_admin'));
app.use('/api/dev', require('./routes/dev'));

// Health check
app.get('/health', (req, res) => res.json({ status: 'ok', time: new Date().toISOString() }));

// 404 handler
app.use((req, res) => res.status(404).json({ error: `Route ${req.method} ${req.path} not found` }));

// Global error handler
app.use((err, req, res, next) => {
  console.error('Unhandled error:', err);
  res.status(500).json({ error: 'Internal server error' });
});

app.listen(PORT, () => {
  console.log(`\n🚀 Parking backend running at http://localhost:${PORT}`);
  console.log(`\nUseful endpoints to get started:`);
  console.log(`  POST http://localhost:${PORT}/api/dev/seed    → Create sample data`);
  console.log(`  GET  http://localhost:${PORT}/api/dev/status  → See database overview`);
  console.log(`  POST http://localhost:${PORT}/api/dev/reset   → Clear all check-ins\n`);
});
