# Alongside — Oracle Cloud Free ARM Deploy & Google Play Store Guide

## 1. Deploy Open-Source Backend (Oracle Cloud Always Free ARM)

1. Create an **Ubuntu 22.04/24.04 ARM (`VM.Standard.A1.Flex`)** instance (up to 4 OCPUs / 24 GB RAM free).
2. Open ingress ports in Oracle Security List **and** `ufw`:
   - `80/tcp`, `443/tcp` (Caddy automatic HTTPS/WSS)
   - `3478/tcp`, `3478/udp` (coturn STUN/TURN)
   - `49152-49252/udp` (coturn media relay range)
3. Point DNS **A records** to your VM public IP:
   - `api.<your-domain>` → VM IP
   - `turn.<your-domain>` → VM IP
4. On the VM:
   ```bash
   git clone https://github.com/anudeepyajamanyam/rideLink.git alongside
   cd alongside/backend
   cp .env.example .env
   nano .env  # Fill strong random secrets (openssl rand -hex 32)
   docker compose up -d --build
   curl https://api.<your-domain>/health
   ```

## 2. Generate Play Store Upload Keystore (One-Time)

```powershell
keytool -genkey -v -keystore D:\keys\alongside-upload.jks `
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```
Back up `alongside-upload.jks` and passwords safely — **never commit them to Git**.

## 3. Build Signed Play Store App Bundle (`.aab`)

```powershell
$env:ALONGSIDE_KEYSTORE_PATH = "D:\keys\alongside-upload.jks"
$env:ALONGSIDE_KEYSTORE_PASSWORD = "<your-store-password>"
$env:ALONGSIDE_KEY_ALIAS = "upload"
$env:ALONGSIDE_KEY_PASSWORD = "<your-key-password>"

flutter build appbundle --release `
  --dart-define=APP_FLAVOR=prod `
  --dart-define=TOKEN_WORKER_URL=https://api.<your-domain> `
  --dart-define=LOCATION_WS_URL=wss://api.<your-domain>/v1/ws/rooms `
  --dart-define=TURN_SERVER_URL=turn:turn.<your-domain>:3478
```
Output: `build/app/outputs/bundle/release/app-release.aab` (upload directly to **Google Play Console → Internal Testing / Production**).

## 4. Play Console Compliance Checklist
- **`SEND_SMS` removed** from `AndroidManifest.xml` (uses `sms:` composer fallback only).
- **`RideForegroundService`** uses `android:foregroundServiceType="location"` only (no silent mic capture).
- **Data Safety:** Declare Location (precise, optional, in-app + background only during active trips), Audio (voice chat only while in a room), Email/Name (optional account), and Encrypted on-device storage for Medical Card & Garage docs.
- **Background Location (`ACCESS_BACKGROUND_LOCATION`):** Provide a short screen-recording video showing the in-app plain-language permission toggle before the OS prompt.
