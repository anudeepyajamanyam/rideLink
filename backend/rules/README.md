# Security Rules

- **Firestore rules:** `firestore.rules` at repository root (default-deny; rides, members, pins, expenses).
- **RTDB live-location rules:** `backend/rules/database.rules.json` (default-deny; each authenticated rider can only write their own `live_locations/$rideId/$uid` node).

Deploy with Firebase CLI:
```bash
firebase deploy --only firestore:rules,database
```
