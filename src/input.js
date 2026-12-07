// Player input from touch and keyboard, merged into one object the game reads.

// input.steer - -1 left, 0 straight, +1 right
// input.brake - true while Brake is held
// input.drift - true while Drift is held
// input.item  - true while the Item button is held (the race uses the item on the press)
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

// Steering pad: the left half of the screen. Its left part steers left, its
// right part steers right, and the thumb can slide between them.
const pad = document.getElementById('steer');
const setSteer = (e) => {
  const r = pad.getBoundingClientRect();
  touch.steer = e.clientX < r.left + r.width / 2 ? -1 : 1;
  refresh();
};
pad.addEventListener('pointerdown', (e) => { pad.setPointerCapture(e.pointerId); setSteer(e); });
pad.addEventListener('pointermove', (e) => { if (pad.hasPointerCapture(e.pointerId)) setSteer(e); });
for (const type of ['pointerup', 'pointercancel']) {
  pad.addEventListener(type, () => { touch.steer = 0; refresh(); });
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
