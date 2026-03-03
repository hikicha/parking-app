# How to Run the Parking App Locally

---

## STEP 1 — Install Node.js (backend engine)

1. Go to **https://nodejs.org**
2. Click the big green **"LTS"** button to download
3. Open the downloaded `.pkg` file and click through the installer
4. Open **Terminal** (press Cmd+Space, type Terminal, press Enter)
5. Type: `node --version` and press Enter
6. You should see something like `v20.x.x` ✓

---

## STEP 2 — Start the backend server

1. Open **Terminal**
2. Copy and paste this command, then press Enter:
   ```
   cd /Users/ramkisitaraman/Documents/code/parking/parking-backend && npm install
   ```
3. Wait for it to finish (downloads packages, ~30 seconds)
4. Then run:
   ```
   node server.js
   ```
5. You should see:
   ```
   🚀 Parking backend running at http://localhost:3000
   ```
6. **Leave this Terminal window open** — the server must keep running

---

## STEP 3 — Seed sample test data

Open a **new** Terminal window and run:
```
curl -X POST http://localhost:3000/api/dev/seed
```

This creates:
- Location: **HQ Office**
- Floor **1** with slots **A1 to A5**
- Employee: email `alice@company.com` password `Password@1`
- Admin: email `bob@company.com` password `Password@1`
- Super Admin: username `superadmin` password `Admin@123`
- Service Helper: phone `9999999999` OTP `123456`

---

## STEP 4 — Install Bruno (API testing app)

1. Go to **https://www.usebruno.com**
2. Download for Mac → drag to Applications
3. Open Bruno
4. Create a new collection called "Parking"
5. Add requests to test each API endpoint (see API section below)

---

## STEP 5 — Test APIs with Bruno

### Login as Employee
- Method: `POST`
- URL: `http://localhost:3000/api/auth/login`
- Body (JSON):
  ```json
  { "email": "alice@company.com", "password": "Password@1" }
  ```

### Login as Admin
- Same URL, use `bob@company.com`

### Service Helper OTP
- Request OTP: `POST http://localhost:3000/api/auth/otp/request`
  ```json
  { "phone_number": "9999999999" }
  ```
- Verify: `POST http://localhost:3000/api/auth/otp/verify`
  ```json
  { "phone_number": "9999999999", "otp": "123456" }
  ```

### Check database status
- `GET http://localhost:3000/api/dev/status`

### Trigger midnight reset (clear all check-ins)
- `POST http://localhost:3000/api/dev/reset`

---

## STEP 6 — Run the Flutter app (later)

Install in this order:
1. **Android Studio**: https://developer.android.com/studio
   - During setup, create a Virtual Device (emulator)
2. **Flutter SDK**: https://flutter.dev/docs/get-started/install/macos
3. Open Terminal in the `parking-app` folder:
   ```
   cd /Users/ramkisitaraman/Documents/code/parking/parking-app
   flutter pub get
   flutter run
   ```
4. The app will launch in the Android emulator

> **Note:** The emulator uses `http://10.0.2.2:3000` to reach your Mac's localhost.
> This is already configured in the app code.

---

## Quick Reference: All Credentials

| Role | Login | Credentials |
|---|---|---|
| Employee | Email + Password | alice@company.com / Password@1 |
| Admin | Email + Password | bob@company.com / Password@1 |
| Super Admin | Username + Password | superadmin / Admin@123 |
| Service Helper | Phone + OTP | 9999999999 / 123456 |

---

## What happens when email would be sent?
You'll see it printed in the Terminal window where the server is running.
Example:
```
📧 [EMAIL STUB]
  To: alice@company.com
  Subject: Parking App - Registration Approved
  Body: Hi Alice, your registration has been approved...
```
