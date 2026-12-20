# Alongside Privacy & DPDP Act Alignment

Alongside is built around **data minimization** and **explicit user consent**, aligned with India's Digital Personal Data Protection (DPDP) Act.

## 1. Explicit Consent
Before enabling any sensitive capability, Alongside presents a plain-language explanation and requests only the required permission:
- **Location**: Used only while an active ride is running to show your position to riders in the same room.
- **Microphone & Bluetooth**: Used only when you join a voice channel or press Hold-to-Talk.
- **Notifications & Foreground Service**: Keeps GPS and intercom alive when the screen is off in your pocket or tank bag.
- **Battery Optimization Exemption**: Optional; prevents Android from killing background crash detection and GPS tracking.

## 2. Data Collected & Retention
| Data | Where Stored | Who Can See It | Retention |
| :--- | :--- | :--- | :--- |
| **Live GPS coordinates** | WebSocket/Redis ephemeral memory (NOT Firestore) | Only active members of your current ride room (or an explicit temporary Trip-Share link) | Discarded when the ride ends or you leave |
| **Emergency Card** (blood group, allergies, contacts) | Local device storage only | Nobody by default; shared **only** when SOS is triggered and `shareOnSos` consent is enabled | Until edited or deleted by user |
| **Ride metadata & expenses** | Cloud Firestore (or local demo memory) | Only authenticated members of that `rideId` | Until ride deletion or account deletion |
| **Safety reports** | Minimal moderation record (`reporterUid`, `reportedUid`, `reason`, `timestamp`) | Moderation review only | 90 days |

## 3. Privacy Controls
- No public rider profiles by default.
- Location is never broadcast outside an active ride room.
- Leave any ride silently at any time.
- In-app **Delete My Account & Data** clears local storage, Emergency Card, and Firebase user/member records.
