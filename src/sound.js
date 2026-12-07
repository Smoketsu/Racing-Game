// All sound is synthesised with the Web Audio API, so there are no audio files to download.

let ctx = null; // the audio context; created on the first tap, as browsers require
let master = null; // volume control everything plays through
let engine = null; // oscillator for the engine purr
let engineGain = null; // loudness of the purr
let muted = false; // whether the player has turned sound off

// Call from a tap or key press. Safe to call more than once.
export function startSound() {
  if (ctx) return ctx.resume();
  try {
    ctx = new AudioContext();
  } catch {
    return; // no audio on this device; the game plays silently
  }
  master = ctx.createGain();
  master.gain.value = muted ? 0 : 1;
  master.connect(ctx.destination);
  // Engine purr: a low sawtooth, muffled by a filter, with a fast wobble in loudness.
  engine = ctx.createOscillator();
  engine.type = 'sawtooth';
  const muffle = ctx.createBiquadFilter(); // removes the harsh top end
  muffle.type = 'lowpass';
  muffle.frequency.value = 500;
  engineGain = ctx.createGain();
  engineGain.gain.value = 0;
  const wobble = ctx.createOscillator(); // 24 times a second, the rhythm of a purr
  wobble.frequency.value = 24;
  const wobbleDepth = ctx.createGain(); // how strongly the wobble changes the loudness
  wobbleDepth.gain.value = 0.015;
  wobble.connect(wobbleDepth).connect(engineGain.gain);
  engine.connect(muffle).connect(engineGain).connect(master);
  engine.start();
  wobble.start();
}

// Sets the purr from the kart's pace: 0 = stopped, 1 = top speed, above 1 = boosting. Pass -1 for silence.
export function setEngine(pace) {
  if (!ctx) return;
  engine.frequency.setTargetAtTime(45 + Math.max(0, pace) * 90, ctx.currentTime, 0.1);
  engineGain.gain.setTargetAtTime(pace < 0 ? 0 : 0.03 + pace * 0.02, ctx.currentTime, 0.1);
}

// Plays one note.
//   from, to - start and end pitch (Hz); the note slides between them
//   seconds  - length
//   type     - waveform: 'square', 'sawtooth', 'triangle' or 'sine'
//   delay    - seconds to wait before it starts
function note(from, to, seconds, type = 'square', delay = 0) {
  if (!ctx) return;
  const start = ctx.currentTime + delay;
  const osc = ctx.createOscillator();
  const gain = ctx.createGain();
  osc.type = type;
  osc.frequency.setValueAtTime(from, start);
  osc.frequency.exponentialRampToValueAtTime(to, start + seconds);
  gain.gain.setValueAtTime(0.07, start);
  gain.gain.exponentialRampToValueAtTime(0.001, start + seconds);
  osc.connect(gain).connect(master);
  osc.start(start);
  osc.stop(start + seconds);
}

// The game's sound effects.
export const sfx = {
  count: () => note(440, 440, 0.15), // countdown 3, 2, 1
  go: () => note(880, 880, 0.45),
  boost: () => note(250, 900, 0.35, 'sawtooth'),
  hit: () => note(600, 70, 0.45), // spun out
  pickup: () => { note(660, 660, 0.08, 'triangle'); note(990, 990, 0.14, 'triangle', 0.08); }, // got an item
  use: () => note(520, 780, 0.12, 'triangle'), // used an item
  jump: () => note(300, 600, 0.2, 'sine'),
  finish: () => [523, 659, 784, 1047].forEach((f, i) => note(f, f, 0.2, 'triangle', i * 0.12)),
};

// Turns all sound off or on. Returns true if now muted.
export function toggleMute() {
  muted = !muted;
  if (master) master.gain.value = muted ? 0 : 1;
  return muted;
}
