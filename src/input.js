// Player input from touch and keyboard, merged into one object the game reads.

// input.steer - -1 full left to +1 full right, 0 straight; anything between from the touch slider
// input.brake - true while Brake is held
// input.drift - true while Drift is held
// input.item  - true while the Item button is held (the race uses the item on the press)
import { STEER_REACH } from './config.js';

export const input = { steer: 0, brake: false, drift: false, item: false };

const keys = new Set(); // keyboard keys currently down, by KeyboardEvent.code
const touch = { steer: 0, brake: false, drift: false, item: false }; // same shape as input, from touch only

function refresh() {
  const has = (...codes) => codes.some((c) => keys.has(c));
  const keySteer = (has('ArrowRight', 'KeyD') ? 1 : 0) - (has('ArrowLeft', 'KeyA') ? 1 : 0);
  input.steer = keySteer || touch.steer;
  input.brake = has('ArrowDown', 'KeyS') || touch.brake;
  input.drift = has('Space') || touch.drift;
  input.item = has('KeyE', 'ShiftLeft', 'ShiftRight') || touch.item;
}

addEventListener('keydown', (e) => { keys.add(e.code); refresh(); });
addEventListener('keyup', (e) => { keys.delete(e.code); refresh(); });
addEventListener('blur', () => { keys.clear(); refresh(); });

// Steering slider: touch anywhere on the left half of the screen and slide the thumb left or right.
// The slider jumps to where the thumb lands, so there is nothing to aim for, and steering is
// proportional: a small slide is a gentle turn, STEER_REACH pixels or more is full lock.
const pad = document.getElementById('steer');
const slider = document.getElementById('slider'), knob = document.getElementById('knob');
let anchor = 0; // screen x where the thumb went down (px)
let thumb = null; // id of the pointer that is steering, or null
const setSteer = (e) => {
  touch.steer = Math.max(-1, Math.min(1, (e.clientX - anchor) / STEER_REACH));
  knob.style.transform = `translateX(${touch.steer * STEER_REACH}px)`;
  refresh();
};
pad.addEventListener('pointerdown', (e) => {
  try { pad.setPointerCapture(e.pointerId); } catch { /* some browsers refuse; steering still works while the thumb stays on the pad */ }
  thumb = e.pointerId;
  anchor = e.clientX;
  slider.style.left = `${e.clientX}px`; // centre the slider under the thumb
  slider.style.top = `${e.clientY}px`;
  slider.classList.add('held');
  setSteer(e);
});
pad.addEventListener('pointermove', (e) => { if (e.pointerId === thumb) setSteer(e); });
for (const type of ['pointerup', 'pointercancel']) {
  pad.addEventListener(type, (e) => {
    if (e.pointerId !== thumb) return;
    thumb = null;
    touch.steer = 0;
    knob.style.transform = '';
    slider.style.left = slider.style.top = ''; // back to its resting place
    slider.classList.remove('held');
    refresh();
  });
}

// Hold buttons: the element with this id sets touch[name] while pressed.
for (const name of ['drift', 'brake', 'item']) {
  const el = document.getElementById(name);
  const set = (down) => (e) => {
    if (down) el.setPointerCapture(e.pointerId);
    touch[name] = down;
    el.classList.toggle('held', down);
    refresh();
  };
  el.addEventListener('pointerdown', set(true));
  el.addEventListener('pointerup', set(false));
  el.addEventListener('pointercancel', set(false));
}

// Stop long-press menus and double-tap zoom from interrupting play.
addEventListener('contextmenu', (e) => e.preventDefault());
