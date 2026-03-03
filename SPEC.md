# Parking Slot Reservation App — Product Specification

## Overview
A mobile application for managing office parking slot reservations and administration across multiple office locations.

---

## User Roles

| Role | Auth Method |
|---|---|
| Employee | Employee ID + Password (assumed) |
| Admin | Employee ID + Password (assumed) |
| Service Helper | Phone Number + OTP |
| Super Admin | User ID + Password |

---

## 1. Employee

### Registration (One-time)
- Employee registers with: **Employee ID, Name, Home Office (location), Vehicle ID (optional)**
- System validates Employee ID and Name for basic checks and duplicates
- Registration requires **Admin approval** before any app access is granted
- While pending approval, employee sees a holding screen:
  > *"Admin is working to approve your request. If you see a delay, request to connect with them."*
- No other features are visible until approved
- Upon approval, employee receives an **email notification**
- Employee must **close and reopen** the app to transition from holding screen to home screen

### Profile
- Employee can **update their Vehicle ID** after registration
- Vehicle ID is informational only — not required for check-in

### Check-in (Daily)
- Employee opens the app and selects a **floor**
- Sees a list of all slots on that floor (available + occupied)
- Can only tap/select **available (free) slots**
- Check-in is a **single tap** — no confirmation step
- System maps the selected slot to the employee's ID in the background
- **Conflict handling:** If two employees tap the same slot simultaneously, the first request wins. The second employee sees: *"Slot already booked"*
- Employee can **uncheck their own slot** at any time — the slot becomes immediately available to others (no reason required)
- An employee **cannot check into more than one slot** at a time
- All check-ins are **automatically reset at 11:59pm daily**
- Checkout flow to be developed in a future phase

### Location Scope
- Employee can only see and check into slots at their **registered Home Office location**

### Slot Visibility
| Slot State | Visible to Employee | Bookable |
|---|---|---|
| Free | Yes | Yes |
| Checked In | Yes | No |
| Unregistered Parking | No | No |

---

## 2. Admin *(scoped to assigned location)*

### Registration Approval
- Admin views a list of pending employee registrations
- Admin approves a registration → employee receives an **email notification**
- Admin only sees registrations from their assigned location

### Slot Management
- **Add Slot:** Admin adds a new slot with Floor and Slot ID
  - All employees at the location receive an **email** listing the new slot details
  - Slot list updates for employees only when they **reopen the app**
- **View Slots:** Admin can view all existing slots at their location
- **Delete Slot:** Admin selects an existing slot and deletes it
  - If the slot has an **active check-in**, the employee is notified (email/in-app) that the slot is removed and they should not use it from the next day. Their current day check-in remains valid.
  - All employees at the location receive an **email** specifying the floor and slot ID deleted
  - Slot list updates for employees only when they **reopen the app**

### Service Helper Management
- Admin adds a new Service Helper by entering their **phone number** and **name**
- This creates a new Service Helper account (not a promotion of an existing employee)
- Multiple Service Helpers can exist per location

### Unregistered Parking Records
- Admin can view a **date-filtered list** of slots marked as Unregistered Parking
- View includes: slot (floor + slot ID), vehicle number entered, date
- This view is **read-only** — purely informational
- Admin can **unmark** an Unregistered Parking slot
  - The slot immediately becomes **Free** and visible/bookable by employees
  - No history is retained after unmarking — record is wiped clean
  - Admin takes any real-world action (e.g., tow, warning) offline

---

## 3. Service Helper *(scoped to assigned location)*

### Authentication
- Logs in with **phone number + OTP** every session
- Session **times out after 2 hours**
- Must re-authenticate on every new session (no persistent login)

### Daily Duty
- Physically inspects the parking lot
- Identifies slots that are **not checked in** but have a vehicle physically parked in them
- In the app, marks those slots as **"Unregistered Parking"** and enters the **vehicle number**
- Can **edit or undo** any entry within the same session
- **Conflict handling:** If two Service Helpers mark the same slot simultaneously, the **last write wins** (unlike employee check-in where first wins)
- Marked slots are immediately hidden from employees and become un-bookable

---

## 4. Super Admin

### Authentication
- Logs in with **User ID + Password**
- Account managed outside the app (backend/config level)

### Capabilities
- Can designate any employee as **Admin for a specific location**
- Super Admin has cross-location visibility (implied)

---

## Slot State Machine

```
         [Free]
           |
    Employee checks in
           |
           v
      [Checked In] ──── Employee unchecks ────> [Free]
           |
    Admin deletes slot
           |
           v
      [Deleted] (removed from system, employee notified)

         [Free]
           |
    Service Helper marks
           |
           v
  [Unregistered Parking] ──── Admin unmarks ────> [Free]
```

---

## Notifications Summary

| Event | Notification Type | Recipients |
|---|---|---|
| Registration approved | Email | The registered employee |
| New slot added | Email | All employees at location |
| Slot deleted | Email | All employees at location + checked-in employee (if any) |
| Active check-in slot deleted | Email/In-app | The checked-in employee |

---

## Daily Reset
- Every night at **11:59pm**, all active check-ins are automatically cleared
- All slots revert to **Free** state (except Unregistered Parking slots — these persist until Admin unmarks)

---

## Data Model (Conceptual)

### Employee
- Employee ID (unique)
- Name
- Home Office (Location)
- Vehicle ID (optional)
- Status: Pending | Active

### Location
- Location ID
- Name

### Slot
- Slot ID
- Floor
- Location ID
- State: Free | CheckedIn | UnregisteredParking

### CheckIn
- Slot ID
- Employee ID
- Timestamp
- Date

### UnregisteredParking
- Slot ID
- Vehicle Number
- Marked By (Service Helper ID)
- Date
- Timestamp

### Admin
- Employee ID (FK)
- Location ID

### ServiceHelper
- Phone Number
- Name
- Location ID

### SuperAdmin
- User ID
- Password

---

## Open Items / Future Phases
- Checkout flow (explicit check-out before midnight)
- Push notifications (currently only email)
- Real-time slot updates without app reopen
- Admin actions on unregistered parking (warn, block vehicle numbers)
- Super Admin dashboard and cross-location reporting
