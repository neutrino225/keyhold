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

  // The camera. Each stop is a box of the scene (centre, width, height). The box is fitted into whatever room
  // the words for that chapter leave free, so the two can't end up on top of each other at any window size.
  const FRAMES = [[800, 720, 1120, 490], [800, 495, 1180, 930], [745, 490, 780, 940], [800, 495, 1180, 930], [910, 245, 420, 470], [800, 495, 1180, 930]];
  const lens = el('lens'), nav = document.querySelector('.nav');
  // Where the words sit inside the view, from layout alone, so an entrance animation in progress can't skew it.
  const within = (nodes) => {
    const o = { l: 1e9, t: 1e9, r: -1e9, b: -1e9 };
    for (const n of nodes) {
      let x = 0, y = 0;
      for (let e = n; e && e !== view; e = e.offsetParent) { x += e.offsetLeft; y += e.offsetTop; }
      o.l = Math.min(o.l, x); o.t = Math.min(o.t, y); o.r = Math.max(o.r, x + n.offsetWidth); o.b = Math.max(o.b, y + n.offsetHeight);
    }
    return o;
  };
  let stops = [], fade = 40, shown = {};
  function measure() {
    document.documentElement.style.setProperty('--nav', nav.offsetTop + nav.offsetHeight + 'px');
    const w = view.clientWidth, h = view.clientHeight, pad = Math.max(16, Math.min(w, h) * .035), gap = Math.max(26, w * .034), top = nav.offsetHeight + pad * .6;
    fade = gap * .8;
    const all = { l: -fade, r: w + fade, t: -fade, b: h + fade };     // where the scene may show; the edge beside the words fades out
    stops = chapters.map((c, i) => {
      let room, show = { ...all };
      if (i === 0) {
        const h1 = within([c.querySelector('h1')]), side = within([c.querySelector('.side')]);
        if (narrow.matches) room = { l: pad, r: w - pad, t: h1.b + pad, b: side.t - pad }; else room = { l: pad, r: w - pad, t: Math.max(h1.b, side.b) + gap * .4, b: h - pad * 1.4 };
      } else {
        const words = within([c]);
        if (narrow.matches) { room = { l: pad, r: w - pad, t: top, b: words.t - gap }; show.b = words.t - gap; }
        else if (c.classList.contains('right')) { room = { l: pad, r: words.l - gap, t: top, b: h - pad }; show.r = words.l - gap; }
        else { room = { l: words.r + gap, r: w - pad, t: top, b: h - pad }; show.l = words.r + gap; }
      }
      const [cx, cy, fw, fh] = FRAMES[i], k = Math.min(Math.max(40, room.r - room.l) / fw, Math.max(40, room.b - room.t) / fh, 1.5);
      return { k, x: (room.l + room.r) / 2 - cx * k, y: (room.t + room.b) / 2 - cy * k, show };
    });
  }

  // Build the keyboard, and remember where each key is.
  const kb = el('s-kb'), keys = [];
  keys.push(...buildKeyboard(kb));
  const place = () => {
    for (const k of keys) {
      k.x = kb.offsetLeft + k.key.offsetLeft + k.key.offsetWidth / 2;
      k.y = kb.offsetTop + k.key.offsetTop + k.key.offsetHeight / 2;
    }
  };
  const cmd = keys.filter((k) => k.code.startsWith('Meta'));

  // Crumbs, always in the same places.
  const crumbs = [[773, 806, 12], [504, 614, 13], [1122, 615, 9], [767, 675, 10], [402, 795, 15], [959, 541, 13], [715, 751, 15], [1066, 835, 15], [471, 839, 9], [1161, 790, 9], [370, 538, 10], [1210, 643, 13], [340, 757, 11], [841, 639, 15], [611, 775, 9], [980, 662, 12], [874, 562, 15], [570, 681, 10], [720, 575, 11], [1177, 870, 9], [889, 842, 10], [650, 527, 12], [562, 881, 9], [1008, 806, 10], [1059, 913, 10], [429, 722, 12], [527, 520, 11], [1216, 530, 10]]
    .map(([x, y, r]) => {
      const dot = document.createElement('i');
      Object.assign(dot.style, { left: x + 'px', top: y + 'px', width: r + 'px', height: r * .8 + 'px' });
      el('s-crumbs').append(dot);
      return { x, dot };
    });

  const NONSENSE = 'l;.,mkjnhbgvfcdx sza qwertf gh';
  const AFTER = 'All clean.';
  const REST = [1310, 995], REACH = [600, 700];
  const cloth = el('s-cloth'), cursor = el('s-cursor'), fill = el('s-fill');

  function scene() {
    const locked = pos >= 2.25 && pos < 4.8;
    view.toggleAttribute('data-locked', locked);

    // The two windows aren't there in the opening shot.
    const there = span(.3, .8);
    el('s-note').style.opacity = el('s-app').style.opacity = there;

    // The cloth: a short wipe that types, back to rest, then the proper clean once it's locked.
    const one = span(.5, 1.2), two = span(2.7, 3.3);
    let cx, cy, tilt;
    if (pos < 1.3) {
      const t = ease(one);
      cx = mix(REST[0], REACH[0], t); cy = mix(REST[1], REACH[1], t) + 60 * Math.sin(t * Math.PI * 3); tilt = mix(9, -4, t);
    } else if (pos < 2.7) {
      const t = ease(span(1.3, 1.8));
      cx = mix(REACH[0], REST[0], t); cy = mix(REACH[1], REST[1], t); tilt = mix(-4, 9, t);
    } else if (pos < 3.3) {
      cx = mix(REST[0], 290, two); cy = mix(REST[1], 720, clamp(two * 6)) + 150 * Math.sin(two * Math.PI * 4); tilt = 6 * Math.sin(two * Math.PI * 4);
    } else {
      const t = ease(span(3.3, 3.7));
      cx = mix(290, REST[0], t); cy = mix(720, REST[1], t); tilt = mix(0, 9, t);
    }
    cloth.style.transform = `translate(${cx}px,${cy}px) rotate(${tilt}deg)`;

    // Keys go down under the cloth, and the two ⌘ keys while they're held.
    const held = (pos > 1.62 && pos < 2.4) || (pos > 4.4 && pos < 4.9);
    const wiping = (one > 0 && pos < 1.8) || (two > 0 && pos < 3.85);
    for (const k of keys) {
      const under = wiping && Math.abs(k.x - cx) < 150 && Math.abs(k.y - cy) < 105;
      k.key.classList.toggle('pressed', under || (held && k.code.startsWith('Meta')));
    }
    el('s-cap-l').classList.toggle('pressed', held);
    el('s-cap-r').classList.toggle('pressed', held);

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
    el('s-count').textContent = locked ? `${caught} keys caught  ·  unlocks in ${Math.floor(left / 60)}:${String(left % 60).padStart(2, '0')}` : 'Unlock automatically after 2 minutes';
    for (const c of crumbs) c.dot.classList.toggle('gone', pos >= 2.7 && (c.x > cx + 20 || pos >= 3.3));

    // The pointer glides to Unlock, to show that it can.
    const glide = ease(span(3.7, 4.2));
    cursor.style.opacity = Math.min(span(3.6, 3.75), 1 - span(4.42, 4.55));
    cursor.style.transform = `translate(${mix(1230, 910, glide)}px,${mix(640, 398, glide) - 60 * Math.sin(glide * Math.PI)}px)`;
    el('s-unlock').classList.toggle('hot', pos > 4.15 && pos < 4.45);
  }

  function camera() {
    const i = Math.min(LAST - 1, Math.floor(pos)), t = ease(clamp((pos - i - .22) / .56));   // hold at each stop, travel between them
    const a = stops[i], b = stops[i + 1], k = a.k * (b.k / a.k) ** t, u = Math.abs(b.k - a.k) < 1e-4 ? t : (k - a.k) / (b.k - a.k);
    stage.style.transform = `translate(${mix(a.x, b.x, u)}px,${mix(a.y, b.y, u)}px) scale(${k})`;
    // The soft edge beside the words holds until they have gone; only then does the whole scene show.
    const near = Math.round(pos), up = 1 - clamp((Math.abs(pos - near) - .24) / .1), w = view.clientWidth, h = view.clientHeight;
    const open = { l: -fade, r: w + fade, t: -fade, b: h + fade }, m = (side) => mix(open[side], stops[near].show[side], up);
    shown = { l: m('l'), r: m('r'), t: m('t'), b: m('b'), fade };
    lens.style.maskImage = lens.style.webkitMaskImage = `linear-gradient(90deg,#0000 ${m('l') - fade}px,#000 ${m('l')}px,#000 ${m('r')}px,#0000 ${m('r') + fade}px),linear-gradient(#0000 ${m('t') - fade}px,#000 ${m('t')}px,#000 ${m('b')}px,#0000 ${m('b') + fade}px)`;
    scene();
    // Words are only up while the camera is still, and are gone before it moves.
    chapters.forEach((c, n) => {
      const o = 1 - clamp((Math.abs(pos - n) - .13) / .1);
      c.style.opacity = o; c.classList.toggle('on', o > .02);
    });
    const n = Math.round(pos);
    if (n !== at) { at = n; view.dataset.at = n; }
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
  const settle = () => { place(); measure(); scrolled(); camera(); };
  window.storyAt = (p) => { pos = goal = p; camera(); return shown; };     // for checking a moment of the story by hand

  addEventListener('scroll', scrolled, { passive: true });
  addEventListener('resize', settle);
  addEventListener('load', settle);
  document.fonts?.ready.then(settle);
  place(); measure();
  scrolled();
  pos = goal;
  camera();
}
