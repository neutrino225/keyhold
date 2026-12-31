// The demo: hold both ⌘ keys (or the ring) for two seconds to lock, and again to unlock.
// A web page can't switch a keyboard off, so while "locked" it swallows what it can and counts it.
const HOLD = 2000;
const AUTO = 120;

const ROWS = [
  [['Backquote', '`'], ['Digit1', '1'], ['Digit2', '2'], ['Digit3', '3'], ['Digit4', '4'], ['Digit5', '5'], ['Digit6', '6'], ['Digit7', '7'], ['Digit8', '8'], ['Digit9', '9'], ['Digit0', '0'], ['Minus', '-'], ['Equal', '='], ['Backspace', 'delete', 1.5]],
  [['Tab', 'tab', 1.5], ['KeyQ', 'Q'], ['KeyW', 'W'], ['KeyE', 'E'], ['KeyR', 'R'], ['KeyT', 'T'], ['KeyY', 'Y'], ['KeyU', 'U'], ['KeyI', 'I'], ['KeyO', 'O'], ['KeyP', 'P'], ['BracketLeft', '['], ['BracketRight', ']'], ['Backslash', '\\']],
  [['CapsLock', 'caps', 1.75], ['KeyA', 'A'], ['KeyS', 'S'], ['KeyD', 'D'], ['KeyF', 'F'], ['KeyG', 'G'], ['KeyH', 'H'], ['KeyJ', 'J'], ['KeyK', 'K'], ['KeyL', 'L'], ['Semicolon', ';'], ['Quote', '\''], ['Enter', 'return', 1.75]],
  [['ShiftLeft', 'shift', 2.25], ['KeyZ', 'Z'], ['KeyX', 'X'], ['KeyC', 'C'], ['KeyV', 'V'], ['KeyB', 'B'], ['KeyN', 'N'], ['KeyM', 'M'], ['Comma', ','], ['Period', '.'], ['Slash', '/'], ['ShiftRight', 'shift', 2.25]],
  [['Fn', 'fn'], ['ControlLeft', '⌃'], ['AltLeft', '⌥'], ['MetaLeft', '⌘', 1.25], ['Space', '', 5], ['MetaRight', '⌘', 1.25], ['AltRight', '⌥'], ['ArrowLeft', '←', .75], ['ArrowUp', '↑', .75], ['ArrowDown', '↓', .75], ['ArrowRight', '→', .75]],
];

const $ = (id) => document.getElementById(id);
const win = $('window'), hold = $('hold'), fill = $('fill'), title = $('title'), say = $('say');
const count = $('count'), unlock = $('unlock'), board = $('board'), under = $('under');
const keys = {};

for (const row of ROWS) {
  const line = document.createElement('div');
  line.className = 'row';
  for (const [code, label, width] of row) {
    const key = document.createElement('span');
    key.className = code.startsWith('Meta') ? 'key cmd' : 'key';
    key.textContent = label;
    if (width) key.style.setProperty('--w', width);
    keys[code] = key;
    line.append(key);
  }
  board.append(line);
}
const caps = { MetaLeft: document.querySelector('[data-cap=MetaLeft]'), MetaRight: document.querySelector('[data-cap=MetaRight]') };

let locked = false;
let caught = 0;
let left = AUTO;
let ticker = 0;
const down = { MetaLeft: false, MetaRight: false };
let pointer = false;   // the ring is being pressed, which stands in for both keys
let auto = false;      // the ring was activated from the keyboard, so it fills by itself
let armed = true;      // both keys must come up before another hold can start
let began = 0;
let level = 0;
let frame = 0;

const holding = () => armed && (pointer || auto || (down.MetaLeft && down.MetaRight));

function paint() {
  for (const code of ['MetaLeft', 'MetaRight']) {
    const on = down[code] || pointer || auto;
    caps[code].classList.toggle('down', on);
    keys[code].classList.toggle('down', on);
  }
  fill.style.strokeDashoffset = locked ? level : 1 - level;
}

function words() {
  if (locked) {
    title.textContent = 'Keyboard locked';
    say.textContent = 'Clean away. Hold both ⌘ keys for two seconds to unlock, or click Unlock.';
    const time = Math.floor(left / 60) + ':' + String(left % 60).padStart(2, '0');
    count.textContent = `${caught} key ${caught === 1 ? 'press' : 'presses'} caught  ·  unlocks in ${time}`;
    under.textContent = 'Go on, mash it. Nothing gets through.';
  } else {
    title.textContent = caught ? 'Ready when you are' : 'Try it right here';
    say.textContent = 'Hold both ⌘ keys on your keyboard for two seconds. No keyboard? Press and hold the ring.';
    count.textContent = caught ? `That was ${caught} key ${caught === 1 ? 'press' : 'presses'} that went nowhere.` : 'This page only pretends. The app does it for real.';
    under.textContent = 'Type something. Every key you press shows up here.';
  }
  unlock.hidden = !locked;
}

function set(value) {
  locked = value;
  level = 0;
  armed = false;
  auto = false;
  win.toggleAttribute('data-locked', locked);
  document.getElementById('demo').toggleAttribute('data-locked', locked);
  clearInterval(ticker);
  if (locked) {
    caught = 0;
    left = AUTO;
    ticker = setInterval(() => { left -= 1; if (left <= 0) set(false); else words(); }, 1000);
  }
  if (!pointer && !down.MetaLeft && !down.MetaRight) armed = true;
  words();
  paint();
}

function step(now) {
  frame = 0;
  if (holding()) {
    if (!began) began = now - level * HOLD;
    level = Math.min(1, (now - began) / HOLD);
    if (level >= 1) { began = 0; set(!locked); return; }
  } else {
    began = 0;
    level = Math.max(0, level - 1 / 14);
  }
  paint();
  if (holding() || level > 0) frame = requestAnimationFrame(step);
}
const run = () => { paint(); if (!frame) frame = requestAnimationFrame(step); };
const release = () => { if (!pointer && !down.MetaLeft && !down.MetaRight) armed = true; };

addEventListener('keydown', (event) => {
  const key = keys[event.code];
  if (event.code in down) {
    down[event.code] = true;
    run();
    return;
  }
  if (key) key.classList.add('down');
  if (!locked || event.repeat) { if (locked) event.preventDefault(); return; }
  if (event.code === 'Escape') { set(false); return; }
  if (event.code === 'Tab' || event.metaKey || event.ctrlKey) return;
  if ((event.code === 'Enter' || event.code === 'Space') && event.target.closest?.('a, button')) return;
  event.preventDefault();
  caught += 1;
  words();
});

addEventListener('keyup', (event) => {
  if (event.code in down) {
    down[event.code] = false;
    // While ⌘ is held the browser never reports other keys coming back up, so clear them here.
    for (const code in keys) if (!(code in down)) keys[code].classList.remove('down');
    release();
    run();
    return;
  }
  keys[event.code]?.classList.remove('down');
});

addEventListener('blur', () => {
  down.MetaLeft = down.MetaRight = false;
  pointer = false;
  for (const code in keys) keys[code].classList.remove('down');
  release();
  run();
});

hold.addEventListener('pointerdown', (event) => {
  if (event.button) return;
  hold.setPointerCapture(event.pointerId);
  pointer = true;
  run();
});
for (const type of ['pointerup', 'pointercancel']) {
  hold.addEventListener(type, () => { pointer = false; release(); run(); });
}
hold.addEventListener('contextmenu', (event) => event.preventDefault());
// Activated with Return or Space: there is nothing to hold, so the ring fills on its own.
hold.addEventListener('click', (event) => { if (event.detail === 0 && armed) { auto = true; run(); } });
hold.addEventListener('keydown', (event) => { if (event.code === 'Space' || event.code === 'Enter') event.stopPropagation(); });
unlock.addEventListener('click', () => set(false));

words();
paint();
