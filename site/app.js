// The demo: hold both ⌘ keys (or the ring) for two seconds to lock, and again to unlock.
// A web page can't switch a keyboard off, so while "locked" it swallows what it can and counts it.
const HOLD = 2000;
const AUTO = 120;

// A MacBook's keyboard: [code, legend, width in keys, { top: second legend, c: how the legend sits }].
const ROWS = [
  [['Escape','esc',1.5,{c:'word l'}],['F1','F1',1,{c:'fkey'}],['F2','F2',1,{c:'fkey'}],['F3','F3',1,{c:'fkey'}],['F4','F4',1,{c:'fkey'}],['F5','F5',1,{c:'fkey'}],['F6','F6',1,{c:'fkey'}],['F7','F7',1,{c:'fkey'}],['F8','F8',1,{c:'fkey'}],['F9','F9',1,{c:'fkey'}],['F10','F10',1,{c:'fkey'}],['F11','F11',1,{c:'fkey'}],['F12','F12',1,{c:'fkey'}],['TouchID','',1,{c:'touch'}]],
  [['Backquote','`',1,{top:'~',c:'two'}],['Digit1','1',1,{top:'!',c:'two'}],['Digit2','2',1,{top:'@',c:'two'}],['Digit3','3',1,{top:'#',c:'two'}],['Digit4','4',1,{top:'$',c:'two'}],['Digit5','5',1,{top:'%',c:'two'}],['Digit6','6',1,{top:'^',c:'two'}],['Digit7','7',1,{top:'&',c:'two'}],['Digit8','8',1,{top:'*',c:'two'}],['Digit9','9',1,{top:'(',c:'two'}],['Digit0','0',1,{top:')',c:'two'}],['Minus','-',1,{top:'_',c:'two'}],['Equal','=',1,{top:'+',c:'two'}],['Backspace','delete',1.5,{c:'word r'}]],
  [['Tab','tab',1.5,{c:'word l'}],['KeyQ','Q'],['KeyW','W'],['KeyE','E'],['KeyR','R'],['KeyT','T'],['KeyY','Y'],['KeyU','U'],['KeyI','I'],['KeyO','O'],['KeyP','P'],['BracketLeft','[',1,{top:'{',c:'two'}],['BracketRight',']',1,{top:'}',c:'two'}],['Backslash','\\',1,{top:'|',c:'two'}]],
  [['CapsLock','caps lock',1.8,{c:'word l'}],['KeyA','A'],['KeyS','S'],['KeyD','D'],['KeyF','F'],['KeyG','G'],['KeyH','H'],['KeyJ','J'],['KeyK','K'],['KeyL','L'],['Semicolon',';',1,{top:':',c:'two'}],['Quote','\'',1,{top:'"',c:'two'}],['Enter','return',1.8,{c:'word r'}]],
  [['ShiftLeft','shift',2.35,{c:'word l'}],['KeyZ','Z'],['KeyX','X'],['KeyC','C'],['KeyV','V'],['KeyB','B'],['KeyN','N'],['KeyM','M'],['Comma',',',1,{top:'<',c:'two'}],['Period','.',1,{top:'>',c:'two'}],['Slash','/',1,{top:'?',c:'two'}],['ShiftRight','shift',2.35,{c:'word r'}]],
  [['Fn','fn',1,{c:'word l'}],['ControlLeft','control',1,{top:'⌃',c:'word r'}],['AltLeft','option',1,{top:'⌥',c:'word r'}],['MetaLeft','command',1.25,{top:'⌘',c:'word r cmd'}],['Space','',5.3],['MetaRight','command',1.25,{top:'⌘',c:'word l cmd'}],['AltRight','option',1,{top:'⌥',c:'word l'}],['Arrows']],
];
const ARROWS = [['ArrowLeft', '◀'], ['ArrowUp', '▲'], ['ArrowDown', '▼'], ['ArrowRight', '▶']];

function buildKeyboard(board) {
  const made = [];
  const cap = (code, legend, width, { top, c } = {}) => {
    const key = document.createElement('span');
    key.className = 'key' + (c ? ' ' + c : '');
    if (top) key.append(Object.assign(document.createElement('i'), { textContent: top }));
    key.append(Object.assign(document.createElement('b'), { textContent: legend }));
    if (width) key.style.setProperty('--w', width);
    made.push({ code, key });
    return key;
  };
  for (const row of ROWS) {
    const line = document.createElement('div');
    line.className = 'row';
    for (const [code, ...rest] of row) {
      if (code !== 'Arrows') { line.append(cap(code, ...rest)); continue; }
      const cluster = document.createElement('span');
      cluster.className = 'arrows';
      for (const [arrow, legend] of ARROWS) cluster.append(cap(arrow, legend, 0, { c: 'arrow ' + arrow.slice(5).toLowerCase() }));
      line.append(cluster);
    }
    board.append(line);
  }
  return made;
}

const $ = (id) => document.getElementById(id);
const win = $('window'), hold = $('hold'), fill = $('fill'), title = $('title'), say = $('say');
const count = $('count'), unlock = $('unlock'), board = $('board'), under = $('under');
const keys = {};

for (const { code, key } of buildKeyboard(board)) keys[code] = key;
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
    caps[code].classList.toggle('pressed', on);
    keys[code].classList.toggle('pressed', on);
  }
  fill.style.strokeDashoffset = locked ? level : 1 - level;
}

function words() {
  if (locked) {
    title.textContent = 'Keyboard locked';
    say.textContent = 'Hold both ⌘ keys again to unlock.';
    const time = Math.floor(left / 60) + ':' + String(left % 60).padStart(2, '0');
    count.textContent = `${caught} key ${caught === 1 ? 'press' : 'presses'} caught  ·  unlocks in ${time}`;
    under.textContent = 'Go on, mash it. Nothing gets through.';
  } else {
    title.textContent = 'Ready when you are';
    say.textContent = 'Hold both ⌘ keys for two seconds, or press and hold the ring.';
    count.textContent = caught ? `That was ${caught} key ${caught === 1 ? 'press' : 'presses'} that went nowhere.` : 'Unlock automatically after 2 minutes';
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
  if (key) key.classList.add('pressed');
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
    for (const code in keys) if (!(code in down)) keys[code].classList.remove('pressed');
    release();
    run();
    return;
  }
  keys[event.code]?.classList.remove('pressed');
});

addEventListener('blur', () => {
  down.MetaLeft = down.MetaRight = false;
  pointer = false;
  for (const code in keys) keys[code].classList.remove('pressed');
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
