// All sound is synthesised with the Web Audio API, so there are no audio files to download.

let ctx = null; // the audio context; created on the first tap, as browsers require
let master = null; // volume control everything plays through
let engine = null; // oscillator for the engine purr
let engineGain = null; // loudness of the purr
let screechGain = null; // loudness of the drift screech
let musicGain = null; // loudness of the music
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
  // Tyre screech for drifting: hissing noise through a narrow filter, silent until setScreech turns it up.
  const hiss = ctx.createBufferSource();
  const samples = ctx.createBuffer(1, ctx.sampleRate, ctx.sampleRate); // one second of noise, looped
  const data = samples.getChannelData(0);
  for (let i = 0; i < data.length; i++) data[i] = Math.random() * 2 - 1;
  hiss.buffer = samples;
  hiss.loop = true;
  const squeal = ctx.createBiquadFilter();
  squeal.type = 'bandpass';
  squeal.frequency.value = 1800;
  squeal.Q.value = 6;
  screechGain = ctx.createGain();
  screechGain.gain.value = 0;
  hiss.connect(squeal).connect(screechGain).connect(master);
  hiss.start();
  // Music goes through its own volume, quieter than the effects.
  musicGain = ctx.createGain();
  musicGain.gain.value = 0.5;
  musicGain.connect(master);
}

// Turns the drift screech up (0-1) or off (0).
export function setScreech(amount) {
  if (ctx) screechGain.gain.setTargetAtTime(amount * 0.05, ctx.currentTime, 0.05);
}

// ---- Music ----
// A short looping tune played by two voices: a bouncy lead and a bass, written as notes of a scale.
// Each track gets its own key and speed, so the same tune sounds different from room to room.
const SCALE = [0, 2, 4, 7, 9]; // a major pentatonic scale, as semitones above the key note: nothing in it clashes
// The tune, one entry per half beat: a step of the scale (0 = key note, 5 = an octave up), or null for a rest.
const LEAD = [0, null, 2, 3, 4, null, 3, 2, 0, null, 2, 4, 5, 4, 3, null, 2, null, 3, 4, 5, null, 4, 3, 2, 3, 2, 0, 1, null, 0, null];
const BASS = [0, null, 0, null, 3, null, 3, null, 0, null, 0, null, 4, null, 4, null, 2, null, 2, null, 3, null, 3, null, 0, null, 3, null, 4, null, 4, null];
let musicTimer = null; // the interval that keeps the next notes queued, or null when no music is playing
let musicStep = 0; // which half beat of the tune is queued next
let musicTime = 0; // the audio-clock time that half beat starts at

// Starts the music for a track, replacing any that is playing. Call with no arguments to stop it.
//   key   - the key note's pitch (Hz)
//   tempo - beats per minute
export function playMusic(key, tempo) {
  clearInterval(musicTimer);
  musicTimer = null;
  if (!ctx || !key) return;
  const half = 30 / tempo; // seconds per half beat
  const pitch = (step, octave) => key * octave * 2 ** ((SCALE[step % 5] + 12 * Math.floor(step / 5)) / 12);
  musicStep = 0;
  musicTime = ctx.currentTime + 0.1;
  // Every tenth of a second, queue any notes that start within the next 0.3 seconds.
  musicTimer = setInterval(() => {
    while (musicTime < ctx.currentTime + 0.3) {
      const i = musicStep % LEAD.length;
      if (LEAD[i] != null) tone(pitch(LEAD[i], 2), half * 0.9, 'square', musicTime, 0.045);
      if (BASS[i] != null) tone(pitch(BASS[i], 0.5), half * 1.6, 'triangle', musicTime, 0.09);
      if (i % 4 === 2) tone(pitch(0, 8), 0.03, 'square', musicTime, 0.02); // a tick on the off-beat, like a hi-hat
      musicStep++;
      musicTime += half;
    }
  }, 100);
}

// Plays one steady note of the music at an exact time.
function tone(frequency, seconds, type, start, volume) {
  const osc = ctx.createOscillator(), gain = ctx.createGain();
  osc.type = type;
  osc.frequency.value = frequency;
  gain.gain.setValueAtTime(volume, start);
  gain.gain.exponentialRampToValueAtTime(0.001, start + seconds);
  osc.connect(gain).connect(musicGain);
  osc.start(start);
  osc.stop(start + seconds);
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
  meow: () => { note(650, 1050, 0.12, 'triangle', 0.15); note(1050, 520, 0.3, 'triangle', 0.27); }, // an indignant mew when spun out
  land: () => note(140, 60, 0.18, 'sine'), // thump on landing a jump
  fall: () => note(500, 90, 0.5, 'sawtooth'), // fell into a gap
  launch: () => { note(200, 1200, 0.4, 'sawtooth'); note(300, 1500, 0.3, 'square', 0.05); }, // a skyway's spring pad
  lap: () => { note(784, 784, 0.1, 'triangle'); note(1047, 1047, 0.18, 'triangle', 0.1); }, // crossed the line
  finalLap: () => [659, 784, 659, 784, 1047].forEach((f, i) => note(f, f, 0.12, 'square', i * 0.1)),
};

// Turns all sound off or on. Returns true if now muted.
export function toggleMute() {
  muted = !muted;
  if (master) master.gain.value = muted ? 0 : 1;
  return muted;
}
