// The story at the top of the page. Everything in the scene is a function of how far you've scrolled,
// so it plays forwards and backwards and never gets out of step.
{
  const calm = matchMedia('(prefers-reduced-motion: reduce)');
  const narrow = matchMedia('(max-width: 760px)');
  const el = (id) => document.getElementById(id);
  const story = el('story'), view = el('view'), stage = el('stage');
  const chapters = [...view.querySelectorAll('[data-chapter]')];
  const LAST = chapters.length - 1;

  const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
  const mix = (a, b, t) => a + (b - a) * t;
  const ease = (t) => t * t * t * (t * (6 * t - 15) + 10);
  let pos = 0, goal = 0, running = false, at = -1;
  const span = (from, to) => clamp((pos - from) / (to - from));

  // The camera. Each stop frames a box of the scene (centre, width, height) inside a share of the screen.
  const WIDE = [
    [800, 730, 1480, 520, .5, .73, .9, .5],
    [800, 500, 1440, 940, .67, .53, .66, .88],
    [745, 490, 780, 940, .7, .53, .5, .84],
    [800, 500, 1440, 940, .33, .53, .66, .88],
    [910, 245, 420, 470, .7, .52, .4, .76],
    [800, 500, 1440, 940, .67, .53, .66, .88],
  ];
  const NARROW = [
    [800, 730, 1480, 520, .5, .52, .94, .34],
    [800, 500, 1500, 960, .5, .36, .96, .5],
    [745, 490, 780, 940, .5, .35, .9, .5],
    [800, 500, 1500, 960, .5, .36, .96, .5],
    [910, 245, 420, 470, .5, .33, .78, .46],
    [800, 500, 1500, 960, .5, .36, .96, .5],
  ];
  const frame = ([cx, cy, fw, fh, ax, ay, sw, sh]) => {
    const w = view.clientWidth, h = view.clientHeight, k = Math.min(w * sw / fw, h * sh / fh);
    return { k, x: w * ax - cx * k, y: h * ay - cy * k };
  };

  // Build the keyboard, and remember where each key is.
  const kb = el('s-kb'), keys = [];
  for (const row of ROWS) {
    const line = document.createElement('div');
    line.className = 'row';
    for (const [code, label, width] of row) {
      const key = document.createElement('span');
      key.className = code.startsWith('Meta') ? 'key cmd' : 'key';
      key.textContent = label;
      if (width) key.style.setProperty('--w', width);
      line.append(key);
      keys.push({ code, key });
    }
    kb.append(line);
  }
  const measure = () => {
    for (const k of keys) {
      k.x = kb.offsetLeft + k.key.offsetLeft + k.key.offsetWidth / 2;
      k.y = kb.offsetTop + k.key.offsetTop + k.key.offsetHeight / 2;
    }
  };
  const cmd = keys.filter((k) => k.code.startsWith('Meta'));

  // Crumbs, always in the same places.
  const crumbs = [[214, 548, 7], [352, 640, 5], [470, 610, 8], [561, 795, 6], [668, 702, 5], [742, 566, 7], [835, 880, 6], [918, 640, 8], [1004, 720, 5], [1090, 560, 6], [1162, 812, 8], [1255, 655, 5], [1330, 742, 7], [1410, 590, 6], [296, 868, 6], [1040, 884, 5]]
    .map(([x, y, r]) => {
      const dot = document.createElement('i');
      Object.assign(dot.style, { left: x + 'px', top: y + 'px', width: r + 'px', height: r * .8 + 'px' });
      el('s-crumbs').append(dot);
      return { x, dot };
    });

  const NONSENSE = 'l;.,mkjnhbgvfcdx sza qwertf gh';
  const AFTER = 'All clean.';
  const REST = [1470, 985], REACH = [470, 700];
  const cloth = el('s-cloth'), cursor = el('s-cursor'), fill = el('s-fill');

  function scene() {
    const locked = pos >= 2.25 && pos < 4.8;
    view.toggleAttribute('data-locked', locked);

    // The two windows aren't there in the opening shot.
    const there = span(.3, .8);
    el('s-note').style.opacity = el('s-app').style.opacity = there;

    // The cloth: a short wipe that types, back to rest, then the proper clean once it's locked.
    const one = span(.5, 1.2), two = span(2.45, 3.4);
    let cx, cy, tilt;
    if (pos < 1.3) {
      const t = ease(one);
      cx = mix(REST[0], REACH[0], t); cy = mix(REST[1], REACH[1], t) + 60 * Math.sin(t * Math.PI * 3); tilt = mix(9, -4, t);
    } else if (pos < 2.45) {
      const t = ease(span(1.3, 1.8));
      cx = mix(REACH[0], REST[0], t); cy = mix(REACH[1], REST[1], t); tilt = mix(-4, 9, t);
    } else if (pos < 3.4) {
      cx = mix(REST[0], 190, two); cy = mix(REST[1], 720, clamp(two * 6)) + 150 * Math.sin(two * Math.PI * 5); tilt = 6 * Math.sin(two * Math.PI * 5);
    } else {
      const t = ease(span(3.4, 3.85));
      cx = mix(190, REST[0], t); cy = mix(720, REST[1], t); tilt = mix(0, 9, t);
    }
    cloth.style.transform = `translate(${cx}px,${cy}px) rotate(${tilt}deg)`;

    // Keys go down under the cloth, and the two ⌘ keys while they're held.
    const held = (pos > 1.62 && pos < 2.4) || (pos > 4.4 && pos < 4.9);
    const wiping = (one > 0 && pos < 1.8) || (two > 0 && pos < 3.85);
    for (const k of keys) {
      const under = wiping && Math.abs(k.x - cx) < 150 && Math.abs(k.y - cy) < 105;
      k.key.classList.toggle('down', under || (held && k.code.startsWith('Meta')));
    }
    el('s-cap-l').classList.toggle('down', held);
    el('s-cap-r').classList.toggle('down', held);

    // The ring fills as the keys are held, and empties when they're held again.
    const level = pos < 2.25 ? span(1.75, 2.25) : pos < 4.5 ? 1 : 1 - span(4.5, 4.8);
    fill.style.strokeDashoffset = 1 - level;

    // What ends up in the note: nonsense, deleted again, and nothing at all while locked.
    const typed = pos < 1.3 ? NONSENSE.slice(0, Math.round(ease(one) * NONSENSE.length))
      : pos < 1.85 ? NONSENSE.slice(0, Math.round((1 - span(1.35, 1.8)) * NONSENSE.length))
        : AFTER.slice(0, Math.round(span(4.82, 4.98) * AFTER.length));
    el('s-typed').textContent = typed;

    // The app window.
    const caught = Math.round(two * 128), left = 120 - Math.round(span(2.25, 4.5) * 18);
    el('s-title').textContent = locked ? 'Keyboard locked' : 'Ready when you are';
    el('s-count').textContent = locked ? `${caught} key presses caught  ·  unlocks in ${Math.floor(left / 60)}:${String(left % 60).padStart(2, '0')}` : 'Unlock automatically after 2 minutes';
    for (const c of crumbs) c.dot.classList.toggle('gone', pos >= 2.45 && (c.x > cx - 40 || pos >= 3.4));

    // The pointer glides to Unlock, to show that it can.
    const glide = ease(span(3.7, 4.2));
    cursor.style.opacity = Math.min(span(3.6, 3.75), 1 - span(4.42, 4.55));
    cursor.style.transform = `translate(${mix(1230, 910, glide)}px,${mix(640, 398, glide) - 60 * Math.sin(glide * Math.PI)}px)`;
    el('s-unlock').classList.toggle('hot', pos > 4.15 && pos < 4.45);
  }

  function camera() {
    const stops = (narrow.matches ? NARROW : WIDE).map(frame);
    const i = Math.min(LAST - 1, Math.floor(pos)), t = ease(clamp((pos - i - .22) / .56));   // hold at each stop, travel between them
    const a = stops[i], b = stops[i + 1], k = a.k * (b.k / a.k) ** t, u = Math.abs(b.k - a.k) < 1e-4 ? t : (k - a.k) / (b.k - a.k);
    stage.style.transform = `translate(${mix(a.x, b.x, u)}px,${mix(a.y, b.y, u)}px) scale(${k})`;
    scene();
    const n = Math.round(pos);
    if (n !== at) { at = n; view.dataset.at = n; for (const c of chapters) c.classList.toggle('on', +c.dataset.chapter === n); }
  }

  function step() {     // follow the scroll with a little weight, and stop when settled
    pos += (goal - pos) * .14;
    if (Math.abs(goal - pos) < .0008) { pos = goal; running = false; } else requestAnimationFrame(step);
    camera();
  }
  function scrolled() {
    const r = story.getBoundingClientRect();
    view.classList.toggle('left-behind', r.bottom < innerHeight * .85);
    goal = clamp(-r.top / (r.height - innerHeight)) * LAST;
    if (calm.matches) { pos = Math.round(goal); return camera(); }
    if (!running && goal !== pos) { running = true; requestAnimationFrame(step); }
  }

  measure();
  addEventListener('scroll', scrolled, { passive: true });
  addEventListener('resize', () => { measure(); scrolled(); camera(); });
  scrolled();
  pos = goal;
  camera();
}
