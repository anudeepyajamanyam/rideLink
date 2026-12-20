// Lightweight WebSocket + Redis Pub/Sub live-location relay for Alongside.
// Keeps live GPS completely OUT of Firestore (zero per-write Firestore cost).
// Deploy on 1 small VPS (e.g. Oracle Always Free ARM or Rs 400/mo Indian VPS).
import { WebSocketServer } from 'ws';
import { createClient } from 'redis';

const wss = new WebSocketServer({ port: process.env.PORT || 8080 });
const pub = createClient({ url: process.env.REDIS_URL || 'redis://localhost:6379' });
const sub = pub.duplicate();

await pub.connect();
await sub.connect();

const rooms = new Map(); // rideId -> Set<ws>

await sub.pSubscribe('ride:*', (message, channel) => {
  const rideId = channel.split(':')[1];
  const clients = rooms.get(rideId);
  if (!clients) return;
  for (const ws of clients) {
    if (ws.readyState === 1) ws.send(message);
  }
});

wss.on('connection', (ws, req) => {
  const url = new URL(req.url, 'http://localhost');
  const rideId = url.searchParams.get('rideId') || 'default';
  if (!rooms.has(rideId)) rooms.set(rideId, new Set());
  rooms.get(rideId).add(ws);

  ws.on('message', async (raw) => {
    await pub.publish(`ride:${rideId}`, raw.toString());
  });

  ws.on('close', () => {
    rooms.get(rideId)?.delete(ws);
  });
});
