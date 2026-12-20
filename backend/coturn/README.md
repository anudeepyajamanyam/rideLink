# coturn TURN Server Setup

Indian mobile carriers use strict symmetric NAT/CGNAT. Without a TURN server, peer-to-peer WebRTC voice will fail between many 4G/5G phones.

## Quick Deploy (Small VPS / Oracle Always Free)

1. Open firewall ports:
   - `3478/tcp` and `3478/udp` (STUN/TURN)
   - `5349/tcp` (TURNS over TLS, optional)
   - `49152-49250/udp` (relay media ports)
2. Edit `turnserver.conf` with your VPS public IP and a strong username/password.
3. Run:
   ```bash
   docker compose up -d
   ```
4. Set these values in your local `.env` (gitignored):
   ```env
   TURN_SERVER_URL=turn:YOUR_PUBLIC_IP:3478
   TURN_USERNAME=alongside
   TURN_CREDENTIAL=YOUR_STRONG_PASSWORD
   ```
5. Verify with https://webrtc.github.io/samples/src/content/peerconnection/trickle-ice/.
