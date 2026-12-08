// Game server: serves the built game from dist/ and runs multiplayer rooms over WebSockets.
// Run with: npm start   (PORT environment variable sets the port, default 3000)
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { extname, join, resolve, sep } from 'node:path';
import { WebSocketServer } from 'ws';
import * as C from './src/config.js';
import { buildTrack } from './src/track.js';
import { createRace, stepRace, fillWithBots, useItem, snapshot, PHYSICS_FIELDS } from './src/race.js';

const PORT = process.env.PORT || 3000; // port to listen on
const DIST = resolve('dist'); // folder holding the built game
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.glb': 'model/gltf-binary', '.png': 'image/png' }; // content type by file extension
const MAX_ROOMS = 500; // refuse new rooms beyond this, so a flood of requests cannot exhaust memory
const MAX_MESSAGE_BYTES = 2048; // largest message accepted from a phone
const TICK_RATE = 60; // race simulation steps per second
const IDLE = { steer: 0, brake: false, drift: false, item: false }; // the server has no local player

const tracks = Object.fromEntries(Object.keys(C.TRACKS).map((id) => [id, buildTrack(C.TRACKS[id])])); // built once, shared by all rooms
// rooms: code -> { code, clients, race, trackId, humansDoneAt }
//   clients      - sockets in the room, in join order; clients[0] is the host
//   race         - the running race (see race.js), or null in the lobby
//   trackId      - track of the running race
//   humansDoneAt - race time when the last human finished, or null
const rooms = new Map();

// ---- Static files ----
const http = createServer(async (req, res) => {
  try {
    const path = decodeURIComponent(new URL(req.url, 'http://localhost').pathname);
    const file = resolve(join(DIST, path === '/' ? 'index.html' : path));
    if (file !== DIST && !file.startsWith(DIST + sep)) throw new Error('outside dist'); // blocks ../ paths
    const body = await readFile(file);
    res.writeHead(200, { 'content-type': TYPES[extname(file)] ?? 'application/octet-stream' }).end(body);
  } catch {
    res.writeHead(404).end('Not found');
  }
});

// ---- Rooms ----
const send = (client, message) => { if (client.readyState === 1) client.send(JSON.stringify(message)); };

// Tells everyone in a room who is in it. Each phone also learns its own position in the list.
function announce(room) {
  const players = room.clients.map((c) => ({ name: c.player.name, cat: c.player.cat, kart: c.player.kart }));
  room.clients.forEach((c, i) => send(c, { t: 'room', code: room.code, players, you: i, racing: room.race != null }));
}

// Cleans up what a phone says about its player; never trusts it as-is.
function cleanPlayer(m) {
  const name = String(m.name ?? '').replace(/[^\p{L}\p{N} _-]/gu, '').trim().slice(0, C.NAME_MAX) || 'Cat';
  const cat = C.CATS.some((c) => c.id === m.cat) ? m.cat : C.CATS[0].id;
  const kart = C.KARTS.some((k) => k.id === m.kart) ? m.kart : C.KARTS[0].id;
  return { name, cat, kart };
}

function joinRoom(client, room, m) {
  leaveRoom(client);
  client.player = cleanPlayer(m);
  client.room = room;
  client.seat = -1; // index of this player's kart in the race, or -1 while not racing
  room.clients.push(client);
  announce(room);
}

function leaveRoom(client) {
  const room = client.room;
  if (!room) return;
  client.room = null;
  room.clients.splice(room.clients.indexOf(client), 1);
  const kart = room.race?.karts[client.seat];
  if (kart) Object.assign(kart, { bot: true, remote: false, lane: 0 }); // a bot takes over the kart
  if (room.clients.length === 0) rooms.delete(room.code);
  else announce(room);
}

function startRace(room, trackId) {
  room.trackId = trackId in tracks ? trackId : 'kitchen';
  const humans = room.clients.slice(0, C.MAX_PLAYERS);
  const drivers = fillWithBots(humans.map((c) => ({ ...c.player, bot: false, remote: true, skill: 1 })));
  room.race = createRace(tracks[room.trackId], drivers, -1);
  room.humansDoneAt = null;
  room.clients.forEach((c) => { c.seat = humans.indexOf(c); });
  for (const c of humans) send(c, { t: 'start', track: room.trackId, drivers, you: c.seat });
  announce(room);
}

// ---- Messages from phones ----
const handlers = {
  create(client, m) {
    if (rooms.size >= MAX_ROOMS) return send(client, { t: 'error', text: 'The server is full. Try again later.' });
    let code;
    do code = Array.from({ length: 4 }, () => C.ROOM_CODE_LETTERS[Math.floor(Math.random() * C.ROOM_CODE_LETTERS.length)]).join('');
    while (rooms.has(code));
    const room = { code, clients: [], race: null, trackId: 'kitchen', humansDoneAt: null };
    rooms.set(code, room);
    joinRoom(client, room, m);
  },
  join(client, m) {
    const room = rooms.get(String(m.code ?? '').toUpperCase());
    if (!room) return send(client, { t: 'error', text: 'No room with that code.' });
    if (room.clients.length >= C.MAX_PLAYERS) return send(client, { t: 'error', text: 'That room is full.' });
    joinRoom(client, room, m);
  },
  leave(client) { leaveRoom(client); },
  start(client, m) {
    const room = client.room;
    if (room && room.clients[0] === client) startRace(room, String(m.track)); // only the host starts races
  },
  state(client, m) {
    const kart = client.room?.race?.karts[client.seat];
    if (!kart || kart.bot || typeof m.k !== 'object' || m.k === null) return;
    if (!PHYSICS_FIELDS.every((f) => Number.isFinite(m.k[f]))) return; // reject anything that is not a plain number
    const n = client.room.race.track.samples.length;
    if (!Number.isInteger(m.k.trackIndex) || m.k.trackIndex < 0 || m.k.trackIndex >= n) return;
    if (!Number.isInteger(m.k.branch) || m.k.branch < -1 || m.k.branch >= client.room.race.track.branches.length) return;
    // shortcut: positions are trusted as sent, so a modified phone could cheat; fine for friend rooms, validate movement if rooms go public.
    for (const f of PHYSICS_FIELDS) kart[f] = m.k[f];
  },
  item(client) {
    const race = client.room?.race;
    const kart = race?.karts[client.seat];
    if (kart && !kart.bot && race.phase === 'racing' && kart.finishTime == null) useItem(race, kart);
  },
};

const wss = new WebSocketServer({ server: http, path: '/ws', maxPayload: MAX_MESSAGE_BYTES });
wss.on('connection', (client) => {
  client.room = null;
  client.on('message', (data) => {
    let m;
    try { m = JSON.parse(data); } catch { return; }
    if (m && typeof m === 'object' && Object.hasOwn(handlers, m.t)) handlers[m.t](client, m);
  });
  client.on('close', () => leaveRoom(client));
  client.on('error', () => leaveRoom(client));
});

// ---- Race loop ----
let last = performance.now(); // time of the previous tick (ms)
let tick = 0; // tick counter, to send snapshots every few ticks
setInterval(() => {
  const now = performance.now();
  const dt = Math.min((now - last) / 1000, C.MAX_FRAME_TIME); // seconds since last tick, capped
  last = now;
  tick++;
  for (const room of rooms.values()) {
    const race = room.race;
    if (!race) continue;
    stepRace(race, IDLE, dt);

    // Deliver item effects that change a phone's own kart physics.
    for (const c of room.clients) {
      const kart = race.karts[c.seat];
      if (kart?.nudges.length) { send(c, { t: 'n', n: kart.nudges }); kart.nudges = []; }
    }
    if (tick % Math.round(TICK_RATE / C.NET_SNAPSHOT_RATE) === 0) {
      const message = JSON.stringify({ t: 's', ...snapshot(race) });
      for (const c of room.clients) if (c.seat >= 0 && c.readyState === 1) c.send(message);
    }

    // End the race once everyone has finished, or a while after the last human has.
    const humans = race.karts.filter((k) => !k.bot);
    if (room.humansDoneAt == null && humans.every((k) => k.finishTime != null)) room.humansDoneAt = race.time;
    const allDone = race.karts.every((k) => k.finishTime != null);
    if (allDone || (room.humansDoneAt != null && race.time - room.humansDoneAt > C.FINISH_GRACE)) {
      for (const c of room.clients) if (c.seat >= 0 && c.readyState === 1) c.send(JSON.stringify({ t: 's', ...snapshot(race) })); // final standings
      room.race = null;
      announce(room);
    }
  }
}, 1000 / TICK_RATE);

http.listen(PORT, () => console.log(`Nardy Racing server on http://localhost:${PORT}`));
