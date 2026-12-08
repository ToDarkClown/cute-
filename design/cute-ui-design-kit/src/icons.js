// 守住萝卜田 icon set · 萌芽版 v2: 24-unit grid, plump rounded shapes, 2px round warm-brown (#5b3d27) outline,
// pastel accent fills, one white "jelly" highlight on the top-left of the main shape, a few tiny faces and sparkles.
// ICONS[name] = [accentColour, innerSvg]. Markers inside innerSvg are resolved by svg():
//   class="acc"     accent fill               mono: currentColor at fill-opacity .22
//   f="#rrggbb"     second fill colour        mono: currentColor at fill-opacity .22
//   class="ink"     solid outline colour      mono: currentColor
//   class="cream"   cream fill                mono: no fill
//   class="hl" / class="hd" / class="blush"   white highlight capsule / dot, cheek blush: colour only, dropped in mono
// Flat fills and strokes only (no filters, masks, gradients or text) so Godot's SVG importer renders them as drawn.
// Browser: <i data-i="coin"></i> (add data-mono for a single-colour icon that follows currentColor).
// Node: require('./icons.js').svg('coin', { size: 24 }).
(function (root) {
  const INK = '#5b3d27', CREAM = '#fffcf4', BLUSH = '#f29b8f';
  const LEAF = '#a8c97f', LEAF2 = '#93b46a', MINT = '#cde6c0', BUTTER = '#fdebb0', COIN = '#ffd36d', PEACH = '#f8c9a0',
    ROSE = '#e58a7f', SKY = '#b8d8e0', SKY2 = '#8fb6bf', LILAC = '#d6c3ec', CLAY = '#eaa27c';

  const r2 = v => Math.round(v * 100) / 100;
  const pt = (x, y) => r2(x) + ' ' + r2(y);
  const rad = d => d * Math.PI / 180;

  // Polygon with rounded corners. pts = [[x, y, cornerRadius?], ...]
  function soft(pts, k0 = 1.2) {
    const n = pts.length;
    let d = '';
    for (let i = 0; i < n; i++) {
      const [x, y, k = k0] = pts[i], [px, py] = pts[(i + n - 1) % n], [nx, ny] = pts[(i + 1) % n];
      const l1 = Math.hypot(px - x, py - y), l2 = Math.hypot(nx - x, ny - y);
      const k1 = Math.min(k, l1 / 2), k2 = Math.min(k, l2 / 2);
      d += (i ? 'L' : 'M') + pt(x + (px - x) * k1 / l1, y + (py - y) * k1 / l1) + 'Q' + pt(x, y) + ' ' + pt(x + (nx - x) * k2 / l2, y + (ny - y) * k2 / l2);
    }
    return d + 'Z';
  }
  function gearPts(cx, cy, ro, ri, n, ao, ai, ko, ki) {
    const pts = [];
    for (let i = 0; i < n; i++) {
      const a = i * 360 / n - 90;
      [[a - ai, ri, ki], [a - ao, ro, ko], [a + ao, ro, ko], [a + ai, ri, ki]]
        .forEach(([d, r, k]) => pts.push([cx + r * Math.cos(rad(d)), cy + r * Math.sin(rad(d)), k]));
    }
    return pts;
  }
  function starPts(cx, cy, R, r, n, kR, kr) {
    const pts = [];
    for (let i = 0; i < n * 2; i++) {
      const o = i % 2 === 0, a = rad(i * 180 / n - 90);
      pts.push([cx + (o ? R : r) * Math.cos(a), cy + (o ? R : r) * Math.sin(a), o ? kR : kr]);
    }
    return pts;
  }
  // Four-point sparkle with soft concave sides.
  function twinkle(x, y, r, k = .28) {
    const q = k * r;
    return `M${pt(x, y - r)}Q${pt(x + q, y - q)} ${pt(x + r, y)}Q${pt(x + q, y + q)} ${pt(x, y + r)}Q${pt(x - q, y + q)} ${pt(x - r, y)}Q${pt(x - q, y - q)} ${pt(x, y - r)}Z`;
  }
  function rr(x, y, w, h, r) {
    return `M${pt(x + r, y)}H${r2(x + w - r)}A${r} ${r} 0 0 1 ${pt(x + w, y + r)}V${r2(y + h - r)}A${r} ${r} 0 0 1 ${pt(x + w - r, y + h)}H${r2(x + r)}A${r} ${r} 0 0 1 ${pt(x, y + h - r)}V${r2(y + r)}A${r} ${r} 0 0 1 ${pt(x + r, y)}Z`;
  }
  // Pill from (x1, y1) to (x2, y2), w wide (handles, guards).
  function capsule(x1, y1, x2, y2, w) {
    const L = Math.hypot(x2 - x1, y2 - y1), nx = -(y2 - y1) / L * w / 2, ny = (x2 - x1) / L * w / 2, h = r2(w / 2);
    return `M${pt(x1 + nx, y1 + ny)}L${pt(x2 + nx, y2 + ny)}A${h} ${h} 0 0 0 ${pt(x2 - nx, y2 - ny)}L${pt(x1 - nx, y1 - ny)}A${h} ${h} 0 0 0 ${pt(x1 + nx, y1 + ny)}Z`;
  }

  // Jelly highlight: a white capsule hugging the top-left of the main shape, about 2.4 units inside its outline,
  // plus (on round shapes) a tiny white dot further along the same curve.
  const hl = d => `<path class="hl" d="${d}"/>`;
  const hd = (x, y, r = .8) => `<circle class="hd" cx="${r2(x)}" cy="${r2(y)}" r="${r}"/>`;
  function arcHL(cx, cy, r, a1, a2, dotA) {
    const p = a => pt(cx + r * Math.cos(rad(a)), cy + r * Math.sin(rad(a)));
    return hl(`M${p(a1)}A${r2(r)} ${r2(r)} 0 0 1 ${p(a2)}`) + (dotA == null ? '' : hd(cx + r * Math.cos(rad(dotA)), cy + r * Math.sin(rad(dotA)), .75));
  }
  // For a rounded box whose top-left corner is (x, y).
  const cornerHL = (x, y, len = 2) => hl(`M${pt(x + 2.4, y + 2.4 + len)}Q${pt(x + 2.4, y + 2.4)} ${pt(x + 2.4 + len, y + 2.4)}`);
  const dot = (x, y, r = 1.2) => `<circle class="ink" cx="${x}" cy="${y}" r="${r}"/>`;
  // Tiny face for the few "character" icons: two eyes, cheek blush, optional ω mouth.
  function face(x, y, s = 1, mouth = true) {
    let f = '';
    for (const k of [-1, 1]) f += `<ellipse class="blush" cx="${r2(x + k * 3.6 * s)}" cy="${r2(y + 1.5 * s)}" rx="${r2(1.2 * s)}" ry="${r2(.8 * s)}"/>`;
    for (const k of [-1, 1]) f += `<ellipse class="ink" cx="${r2(x + k * 2.2 * s)}" cy="${r2(y)}" rx="${r2(.95 * s)}" ry="${r2(1.15 * s)}"/>`;
    if (mouth) f += `<path d="M${pt(x - 1.1 * s, y + 1.1 * s)}q${r2(.55 * s)} ${r2(.7 * s)} ${r2(1.1 * s)} 0q${r2(.55 * s)} ${r2(.7 * s)} ${r2(1.1 * s)} 0" stroke-width="${r2(s)}"/>`;
    return f;
  }
  const spark = (x, y, r) => `<path f="${BUTTER}" stroke-width="1.3" d="${twinkle(x, y, r, .3)}"/>`;

  const SPEAKER = `<path class="acc" d="${soft([[3, 9.3, 1.4], [7.2, 9.3, .6], [11.8, 5.2, 1.2], [11.8, 18.8, 1.2], [7.2, 14.7, .6], [3, 14.7, 1.4]])}"/>${hl('M8.5 11.6L9.8 10.4')}`;
  const TOAST = 'M6.2 11.6a4.4 4.4 0 0 1 1.6-7.6h8.4a4.4 4.4 0 0 1 1.6 7.6v7a2 2 0 0 1-2 2H8.2a2 2 0 0 1-2-2z';
  const LOCK = `<path class="acc" d="${rr(4.4, 10, 15.2, 11, 3.4)}"/>${dot(12, 14.6, 1.5)}<path d="M12 15.4v2.4"/>${cornerHL(4.4, 10, 1.6)}`;

  const ICONS = {
    settings: [SKY, `<path class="acc" d="${soft(gearPts(12, 12, 9.8, 7.3, 8, 9, 16, .9, .7))}"/><circle class="cream" cx="12" cy="12" r="2.6"/>${arcHL(12, 12, 4.95, 195, 250)}`],
    sound: [COIN, SPEAKER + '<path d="M15.4 9.3a3.8 3.8 0 0 1 0 5.4M18.2 6.6a7.6 7.6 0 0 1 0 10.8"/>'],
    mute: [BLUSH, SPEAKER + '<path d="M15.6 9.6l4.8 4.8M20.4 9.6l-4.8 4.8"/>'],
    music: [CLAY, `<path d="M9.2 17.2V6.8l9.8-2.4v10.6"/><circle class="acc" cx="6.6" cy="17.2" r="2.8"/><circle class="acc" cx="16.4" cy="15" r="2.8"/>${hd(5.7, 16.3, .7)}${hd(15.5, 14.1, .7)}`],
    window: [SKY2, `<path class="cream" d="${rr(2.6, 4, 18.8, 16, 3.6)}"/><path class="acc" d="M2.6 9.2V7.6A3.6 3.6 0 0 1 6.2 4h11.6a3.6 3.6 0 0 1 3.6 3.6v1.6z"/>${hl('M5.6 6.6h2.6')}`],
    textsize: [BUTTER, '<path d="M2.6 19.4L7.1 6.6q.8-2 1.6 0l4.5 12.8M4.6 14.6h6.6M15.2 19.4l2.4-6.4q.6-1.4 1.2 0l2.4 6.4M16.3 17.2h3.8"/>'],
    pin: [ROSE, `<path d="M12 13.8V21"/><path class="acc" d="${soft([[8, 3, 1.4], [16, 3, 1.4], [15, 8.2, .6], [18.4, 11.8, 1.1], [18.4, 13.8, 1.1], [5.6, 13.8, 1.1], [5.6, 11.8, 1.1], [9, 8.2, .6]])}"/>${hl('M10.9 5.2V7')}`],
    motion: [LEAF, `<path d="M2.8 8.4h5.6M2.2 12h4.6M2.8 15.6h5.6"/><circle class="acc" cx="15.2" cy="12" r="5.6"/>${arcHL(15.2, 12, 3.2, 195, 250)}`],
    help: [SKY2, `<circle class="acc" cx="12" cy="12" r="9.4"/><path d="M9.4 9.7a2.6 2.6 0 1 1 3.7 2.4c-.7.3-1.1.9-1.1 1.6v.5"/>${dot(12, 17.2, 1.3)}${arcHL(12, 12, 7, 198, 238)}`],
    book: [BUTTER, `<path class="acc" d="M12 6.6C9.9 5 6.9 4.4 3 4.8v13.8c3.7-.4 6.8.1 9 1.6 2.2-1.5 5.3-2 9-1.6V4.8c-3.9-.4-6.9.2-9 1.8z"/><path d="M12 6.6v13.4"/><path f="${ROSE}" d="M15.2 5.4v4.9l1.6-1.2 1.6 1.2V5"/>${hl('M5.4 7.6q2-.2 3.8.5')}`],
    map: [LEAF, `<path class="acc" d="${soft([[3, 6.4], [8.8, 4.2], [15.2, 6.4], [21, 4.2], [21, 17.8], [15.2, 20], [8.8, 17.8], [3, 20]], .6)}"/><path f="${MINT}" d="${soft([[8.8, 4.2], [15.2, 6.4], [15.2, 20], [8.8, 17.8]], .4)}"/>${hl('M5.4 8.8v2.6')}`],
    minimize: [SKY2, `<path class="acc" d="${rr(3, 4.4, 18, 15.2, 3.6)}"/><path d="M8.4 15.2h7.2"/>${cornerHL(3, 4.4)}`],
    exit: [CLAY, `<path class="acc" d="M13.6 3.4H6.6a2.2 2.2 0 0 0-2.2 2.2v12.8a2.2 2.2 0 0 0 2.2 2.2h7z"/><path d="M13.4 12h7.6M18 8.8l3.2 3.2-3.2 3.2"/>${dot(10.6, 12, 1.2)}${cornerHL(4.4, 3.4)}`],
    close: ['none', '<path d="M6.6 6.6l10.8 10.8M17.4 6.6L6.6 17.4"/>'],
    back: ['none', '<path d="M15 5l-7 7 7 7"/>'],
    next: ['none', '<path d="M9 5l7 7-7 7"/>'],
    keyboard: [BUTTER, `<path class="acc" d="${rr(2.4, 5.4, 19.2, 13.2, 3.4)}"/>${[7.6, 10.5, 13.5, 16.4].map(x => dot(x, 10.8, 1)).join('')}${dot(7.6, 14.6, 1)}${dot(16.4, 14.6, 1)}<path d="M10.4 14.6h3.2"/>${cornerHL(2.4, 5.4, 1.8)}`],
    coin: [COIN, `<circle class="acc" cx="12" cy="12" r="9.2"/><circle cx="12" cy="12" r="4.9" stroke-width="1.5" stroke-opacity=".45"/><path d="M12 9.8v4.4"/>${arcHL(12, 12, 6.8, 200, 245, 266)}`],
    food: [CLAY, `<path class="acc" d="${TOAST}"/><path f="${BUTTER}" stroke="none" transform="matrix(.72 0 0 .72 3.36 3.5)" d="${TOAST}"/>${face(12, 14, .9)}${arcHL(9.85, 9.43, 1.7, 195, 260)}`],
    seed: [CLAY, `<path class="acc" d="M12 3.2c4.2 3 6.2 7.2 6.2 10.6a6.2 6.2 0 0 1-12.4 0c0-3.4 2-7.6 6.2-10.6z"/>${face(12, 15.2, .95)}${hl('M9.2 11.8Q9.4 9.6 10.9 8')}`],
    water: [SKY2, `<path class="acc" d="M12 3.2s6.6 6.8 6.6 11.2a6.6 6.6 0 0 1-13.2 0C5.4 10 12 3.2 12 3.2z"/>${arcHL(12, 14.4, 4.2, 192, 240)}`],
    sickle: [SKY, `<path class="acc" d="M7 9.4C9.6 3.4 18.2 2.6 20.6 9.8 17.2 7.4 12.8 7.6 9.8 10.6z"/><path f="${CLAY}" d="${capsule(8.6, 10.2, 4.6, 20, 3.4)}"/>`],
    lock: [COIN, '<path d="M8 10.2V7.6a4 4 0 0 1 8 0v2.6"/>' + LOCK],
    unlock: [LEAF, '<path d="M8 10.2V7.6a4 4 0 0 1 7.7-1.6"/>' + LOCK],
    check: [LEAF, `<circle class="acc" cx="12" cy="12" r="9.4"/><path d="M7.6 12.4l3 3 5.8-6.2"/>${arcHL(12, 12, 7, 200, 242, 264)}`],
    star: [COIN, `<path class="acc" d="${soft(starPts(11.4, 13, 9.4, 4.9, 5, 1.7, .8))}"/>${hl('M7.1 11.7L8.9 11.4')}${spark(19.8, 4.4, 2.6)}`],
    heart: [BLUSH, `<path class="acc" d="M12 20.6C6.6 17.4 3 14 3 9.7A4.7 4.7 0 0 1 12 7.6a4.7 4.7 0 0 1 9 2.1c0 4.3-3.6 7.7-9 10.9z"/>${arcHL(7.7, 9.49, 2.3, 195, 255)}`],
    gift: [BLUSH, `<path class="acc" d="${rr(4.2, 10.4, 15.6, 10.4, 2.4)}"/><path f="${BUTTER}" d="${rr(3, 7, 18, 4, 1.8)}"/><path d="M12 7v13.8"/><path class="acc" d="M12 7C10.6 4 6.8 3.4 6.8 5.4S9.8 7 12 7zM12 7c1.4-3 5.2-3.6 5.2-1.6S14.2 7 12 7z"/>${hl('M6.6 14v2.6')}`],
    shop: [CLAY, `<path class="cream" d="M4.8 10.4v8.6a1.8 1.8 0 0 0 1.8 1.8h10.8a1.8 1.8 0 0 0 1.8-1.8v-8.6"/><path f="${PEACH}" d="M10 20.8v-4a2 2 0 0 1 4 0v4"/><path class="acc" d="M3 8V6a1.6 1.6 0 0 1 1.6-1.6H9V8a3 3 0 0 1-6 0z"/><path class="cream" d="M9 4.4h6V8a3 3 0 0 1-6 0z"/><path class="acc" d="M15 4.4h4.4A1.6 1.6 0 0 1 21 6v2a3 3 0 0 1-6 0z"/>${hl('M5.3 6.8v1.6')}`],
    trophy: [COIN, `<path d="M6.8 6.2H4.8a2.6 2.6 0 0 0 2.6 3.9M17.2 6.2h2a2.6 2.6 0 0 1-2.6 3.9M12 14.4v2.8"/><path class="acc" d="M6.6 4.2h10.8v4.8a5.4 5.4 0 0 1-10.8 0z"/><path class="acc" d="${rr(7.8, 17, 8.4, 3.8, 1.6)}"/>${hl('M9 6.6v2.4')}${spark(20.7, 3.2, 1.7)}`],
    clock: [SKY, `<circle class="acc" cx="12" cy="12.4" r="8.8"/><path d="M12 8.2v4.4l2.8 1.8"/>${arcHL(12, 12.4, 6.4, 200, 245, 266)}`],
    skill: [LILAC, `<path class="acc" d="${twinkle(10.8, 12.6, 8.6, .27)}"/><path class="acc" d="${twinkle(19, 4.6, 2.8, .3)}"/>${hd(9.3, 11.1, .85)}`],
    shield: [SKY2, `<path class="acc" d="M12 3.2c2.4 1.2 4.6 1.9 6.8 2.1.5 0 .8.4.8.9v5.2c0 4.8-3.2 8-7.6 9.5-4.4-1.5-7.6-4.7-7.6-9.5V6.2c0-.5.3-.9.8-.9 2.2-.2 4.4-.9 6.8-2.1z"/><path d="M8.8 12.2l2.2 2.2 4.4-4.6"/>${hl('M6.9 10.6V8.4')}`],
    play: [LEAF, `<path class="acc" d="${soft([[7.2, 4.4], [19.6, 12], [7.2, 19.6]], 2)}"/>${hl('M9.7 12.6V9.8')}`],
    pause: [COIN, `<path class="acc" d="${rr(5.2, 4.4, 5.2, 15.2, 2.6)}"/><path class="acc" d="${rr(13.6, 4.4, 5.2, 15.2, 2.6)}"/>${hl('M7.8 7.4v1.8')}${hl('M16.2 7.4v1.8')}`],
    reset: ['none', '<path d="M4.5 12a7.5 7.5 0 1 0 2.2-5.3"/><path d="M4.5 4.5v4.2h4.2"/>'],
    info: [SKY, `<circle class="acc" cx="12" cy="12" r="9.4"/><path d="M12 11v5.6"/>${dot(12, 7.8, 1.3)}${arcHL(12, 12, 7, 198, 240)}`],
    warning: [COIN, `<path class="acc" d="${soft([[12, 3.2], [21.6, 19.8], [2.4, 19.8]], 2.2)}"/><path d="M12 9.6v4.6"/>${dot(12, 17, 1.3)}${hl('M7.4 16L8.8 13.5')}`],
    radish: [BLUSH, `<path f="${LEAF}" d="M11.6 9.4C9.2 8.6 7.2 6 7.6 2.8c2.8.4 4.8 3.4 4 6.6z"/><path f="${LEAF2}" d="M12.4 9.4c2.4-.8 4.4-3.4 4-6.6-2.8.4-4.8 3.4-4 6.6z"/><path class="acc" d="M12 8.8c4.1 0 6.7 2.5 6.7 5.8 0 3.3-2.8 5.6-5.6 6.6L12 22.4l-1.1-1.2C8.1 20.2 5.3 17.9 5.3 14.6c0-3.3 2.6-5.8 6.7-5.8z"/>${face(12, 15.4, 1)}${hl('M8.8 13Q9.2 11.8 10.8 11.2')}`],
    paw: [BLUSH, `<path class="acc" d="M12 21C9.5 19.6 7.5 17.5 7.5 15A2.3 2.3 0 0 1 12 14.33 2.3 2.3 0 0 1 16.5 15c0 2.5-2 4.6-4.5 6z"/><circle class="acc" cx="4.4" cy="11.2" r="1.6"/><circle class="acc" cx="8.8" cy="6.8" r="1.9"/><circle class="acc" cx="15.2" cy="6.8" r="1.9"/><circle class="acc" cx="19.6" cy="11.2" r="1.6"/>${hd(9.5, 14.7, .65)}`],
    sprout: [LEAF, `<path d="M12 20.4v-8M7.6 20.4h8.8"/><path class="acc" d="M12 13.6C12 9.2 8.8 6.4 4.2 6.8c-.2 4.4 3 7 7.8 6.8z"/><path f="${LEAF2}" d="M12 11.6c0-4.2 3-6.8 7.8-6.8.2 4.2-2.8 6.8-7.8 6.8z"/>${hl('M6.8 9.2L8.4 10.6')}`],
    pot: [CLAY, `<path d="M12 9.8V6.6"/><path f="${LEAF}" d="M12 7.2C12 5 10.4 3.4 7.8 3.4c0 2.4 1.6 3.8 4.2 3.8zM12 6.8c0-2 1.4-3.4 3.8-3.4 0 2-1.4 3.4-3.8 3.4z"/><path class="acc" d="M5.6 11.8h12.8l-1.5 7.6a1.8 1.8 0 0 1-1.8 1.4H8.9a1.8 1.8 0 0 1-1.8-1.4z"/><path class="acc" d="${rr(4.2, 9.4, 15.6, 3.6, 1.6)}"/>${face(12, 15.6, .9)}${hd(6.6, 11.2, .6)}`],
    bowl: [PEACH, `<path d="M9 8.6c0-1.6 1.2-1.6 1.2-3.2M13.8 8.6c0-1.6 1.2-1.6 1.2-3.2M8.6 20.8h6.8"/><path class="acc" d="M3 11.4h18a9 7.2 0 0 1-18 0z"/>${hl('M5.6 13.4q.5 1.7 1.8 2.9')}`],
    house: [CLAY, `<path class="cream" d="M5.2 10.6v8.4a1.8 1.8 0 0 0 1.8 1.8h10a1.8 1.8 0 0 0 1.8-1.8v-8.4"/><path f="${PEACH}" d="M10 20.8v-3.8a2 2 0 0 1 4 0v3.8"/><path d="M16.6 6.6l.5-2.2"/><path f="${LEAF}" d="M17.1 4.4c.4-1.6 1.8-2.4 3.6-2.2-.3 1.6-1.9 2.6-3.6 2.2z"/><path class="acc" d="${soft([[2.2, 11.8, 1.2], [12, 2.8, 1.8], [21.8, 11.8, 1.2]])}"/>${hl('M9.2 8.6L11.2 6.8')}`],
    gamepad: [SKY2, `<path class="acc" d="M7.4 6.8h9.2a4.8 4.8 0 0 1 4.7 5.7l-.8 4.3a2.4 2.4 0 0 1-4.1 1.2l-1.8-2.2H9.4l-1.8 2.2a2.4 2.4 0 0 1-4.1-1.2l-.8-4.3A4.8 4.8 0 0 1 7.4 6.8z"/><path d="M8.2 10.6v3.6M6.4 12.4H10"/>${dot(15.8, 11, 1.1)}${dot(18, 13.2, 1.1)}${hl('M10.8 9.2h2.4')}`],
    card: [LILAC, `<path class="acc" d="${rr(4.8, 3, 14.4, 18, 2.8)}"/><path f="${COIN}" stroke-width="1.6" d="${soft(starPts(12, 12.6, 4.8, 2.5, 5, .7, .3))}"/>${cornerHL(4.8, 3, 1.8)}`],
    flag: [ROSE, `<path d="M5.4 21V4.8"/><path class="acc" d="M5.4 5.2c2.6-1.3 5-1.3 7.4 0s4.8 1.3 7.4 0v8.4c-2.6 1.3-5 1.3-7.4 0s-4.8-1.3-7.4 0z"/><circle f="${COIN}" cx="5.4" cy="3.4" r="1.4"/>${hl('M7.8 8q1.6-.7 3.2-.2')}`],
    bell: [COIN, `<circle f="${COIN}" cx="12" cy="19.6" r="1.8"/><path d="M12 4.4V3"/><path class="acc" d="M12 4.4c3.6 0 6 2.8 6 6.4v4.2c0 1 .6 1.8 1.7 2.5.5.3.3 1.1-.3 1.1H4.6c-.6 0-.8-.8-.3-1.1 1.1-.7 1.7-1.5 1.7-2.5v-4.2c0-3.6 2.4-6.4 6-6.4z"/>${hl('M8.4 13.4v-2.6q0-1.6 1.2-2.6')}`],
    speed: [SKY2, `<path class="acc" d="${soft([[2.8, 5.8], [11.6, 12], [2.8, 18.2]], 1.6)}"/><path class="acc" d="${soft([[11.8, 5.8], [20.6, 12], [11.8, 18.2]], 1.6)}"/>${hl('M5.2 12.4v-2.2')}${hl('M14.2 12.4v-2.2')}`],
    eye: [CREAM, `<path class="acc" d="M2.4 12S6 5.4 12 5.4 21.6 12 21.6 12 18 18.6 12 18.6 2.4 12 2.4 12z"/><circle f="${SKY2}" stroke-width="1.5" cx="12" cy="12" r="3.8"/>${dot(12, 12, 1.8)}${hd(10.7, 10.7, .8)}`],
    plus: ['none', '<path d="M12 5v14M5 12h14"/>'],
    minus: ['none', '<path d="M5 12h14"/>'],
    report: [BUTTER, `<path class="acc" d="${rr(4.6, 4.4, 14.8, 16.8, 2.8)}"/><path f="${CLAY}" d="${rr(8.6, 2.8, 6.8, 3.6, 1.4)}"/><path d="M8.4 11.8h7.2M8.4 15.2h7.2M8.4 18.4h4.2"/>${hl('M7 8.4v1.4')}`],
    tools: [SKY, `<path class="acc" d="M15.6 4.2a4.9 4.9 0 0 0-5.6 6.5l-5.4 5.4a2.35 2.35 0 0 0 3.3 3.3l5.4-5.4a4.9 4.9 0 0 0 6.5-5.6l-2.8 2.8-2.8-.8-.8-2.8z"/>${hl('M9.5 14.5L7.9 16.1')}`],
    moon: [COIN, `<path class="acc" d="M19.6 15A8.2 8.2 0 0 1 9 4.4a8.6 8.6 0 1 0 10.6 10.6z"/>${arcHL(11.32, 12.68, 6.2, 170, 212)}${spark(18.4, 5.4, 2.4)}`],
    chair: [CLAY, `<path d="M6.8 15.2v5.4M17.2 15.2v5.4"/><path class="acc" d="${rr(6.4, 3, 11.2, 9.4, 3.4)}"/><path f="${BLUSH}" d="${rr(4.4, 11.4, 15.2, 4, 2)}"/>${cornerHL(6.4, 3, 1.6)}`],
    shirt: [SKY2, `<path class="acc" d="M8.8 3.6L4.4 6a1.3 1.3 0 0 0-.5 1.7l1.4 2.8a1.3 1.3 0 0 0 1.8.5l.6-.3v8.8a1.6 1.6 0 0 0 1.6 1.6h5.4a1.6 1.6 0 0 0 1.6-1.6v-8.8l.6.3a1.3 1.3 0 0 0 1.8-.5l1.4-2.8a1.3 1.3 0 0 0-.5-1.7l-4.4-2.4c-.5 1.6-1.7 2.6-3.2 2.6S9.3 5.2 8.8 3.6z"/>${hl('M10.1 9v2.6')}`],
    wave: ['none', '<path d="M3 9.5c2-2 4-2 6 0s4 2 6 0 4-2 6 0M3 14.5c2-2 4-2 6 0s4 2 6 0 4-2 6 0"/>'],
    sword: [SKY, `<path class="acc" d="${soft([[20.4, 3.6, .9], [20.4, 7.4, .9], [11.2, 16.6, .5], [7.4, 12.8, .5], [16.6, 3.6, .9]])}"/><path d="M7.2 16.8l-3 3"/><path f="${COIN}" d="${capsule(5.2, 12.6, 11.4, 18.8, 2.8)}"/>${hl('M15.5 8L12.7 10.8')}`],
    fence: [PEACH, `<path class="acc" d="M2.8 7.8a2.3 2.3 0 0 1 4.6 0v11.7H2.8zM9.7 7.8a2.3 2.3 0 0 1 4.6 0v11.7H9.7zM16.6 7.8a2.3 2.3 0 0 1 4.6 0v11.7h-4.6z"/><path f="${CLAY}" d="${rr(2, 11.4, 20, 3.6, 1.8)}"/>`],
    camera: [SKY2, `<path class="acc" d="M4.6 7.6h2.6l1.5-2.3a1.6 1.6 0 0 1 1.3-.7h4a1.6 1.6 0 0 1 1.3.7l1.5 2.3h2.6a2.2 2.2 0 0 1 2.2 2.2v8.4a2.2 2.2 0 0 1-2.2 2.2H4.6a2.2 2.2 0 0 1-2.2-2.2V9.8a2.2 2.2 0 0 1 2.2-2.2z"/><circle class="cream" cx="12" cy="13.8" r="3.8"/>${cornerHL(2.4, 7.6, 1.4)}`],
    tray: [SKY, `<path class="acc" d="M3.4 13.6l2.5-7.6a2 2 0 0 1 1.9-1.4h8.4a2 2 0 0 1 1.9 1.4l2.5 7.6v4.8a2.2 2.2 0 0 1-2.2 2.2H5.6a2.2 2.2 0 0 1-2.2-2.2z"/><path d="M3.4 13.6h4.8l1.2 2.2h5.2l1.2-2.2h4.8"/>${hl('M8.4 7.4h2.4')}`],
    leaf: [LEAF, `<path class="acc" d="M4.6 19.4C4.6 10 10 4.4 19.6 4.4c0 9.6-5.6 15-15 15z"/><path d="M4.6 19.4c3.2-3.6 6.4-6.8 10.4-10.4"/>${hl('M9.2 11.1Q10 9.8 11.4 9')}`],
    satchel: [CLAY, `<path d="M8.6 9.8V7.6a3.4 3.4 0 0 1 6.8 0v2.2"/><path class="acc" d="M4.2 9.8h15.6l-1.1 9.7a1.8 1.8 0 0 1-1.8 1.5H7.1a1.8 1.8 0 0 1-1.8-1.5z"/><path d="M4.2 9.8c2.4 3 13.2 3 15.6 0"/><circle f="${COIN}" cx="12" cy="13.4" r="1.4"/>${hl('M7.4 14.6v2.6')}`],
    menu: ['none', '<path d="M4.6 7h14.8M4.6 12h14.8M4.6 17h14.8"/>'],
    sparkle: [COIN, `<path class="acc" d="${twinkle(12, 12, 9.4, .3)}"/>${hd(9.9, 9.9, .9)}`],
    target: [ROSE, `<circle class="acc" cx="12" cy="12" r="9.2"/><circle class="cream" cx="12" cy="12" r="4.8"/>${dot(12, 12, 1.6)}${arcHL(12, 12, 7, 200, 245)}`],
    swap: ['none', '<path d="M4.6 8.4h14.4l-3.4-3.4M19.4 15.6H5l3.4 3.4"/>'],
  };

  function svg(name, opts = {}) {
    const def = ICONS[name];
    if (!def) throw new Error('unknown icon ' + name);
    const [acc, body] = def;
    const mono = !!opts.mono, size = opts.size || 24, sw = opts.sw || 2;
    const stroke = mono ? 'currentColor' : INK, tint = 'fill="currentColor" fill-opacity=".22"';
    const inner = (mono ? body.replace(/<[^<>]*class="(?:hl|hd|blush)"[^<>]*\/>/g, '') : body)
      .replace(/class="acc"/g, mono ? tint : `fill="${acc}"`)
      .replace(/\bf="(#[0-9a-fA-F]{3,6})"/g, (m, c) => mono ? tint : `fill="${c}"`)
      .replace(/class="ink"/g, `fill="${stroke}" stroke="none"`)
      .replace(/class="cream"/g, mono ? 'fill="none"' : `fill="${CREAM}"`)
      .replace(/class="hl"/g, 'fill="none" stroke="#ffffff" stroke-width="1.7" opacity=".78"')
      .replace(/class="hd"/g, 'fill="#ffffff" stroke="none" opacity=".85"')
      .replace(/class="blush"/g, `fill="${BLUSH}" stroke="none" opacity=".6"`);
    const ns = opts.inline ? '' : ' xmlns="http://www.w3.org/2000/svg"';
    return `<svg${ns} viewBox="0 0 24 24" width="${size}" height="${size}" fill="none" stroke="${stroke}" stroke-width="${sw}" stroke-linecap="round" stroke-linejoin="round">${inner}</svg>`;
  }

  const api = { ICONS, svg, names: Object.keys(ICONS) };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else {
    root.Icons = api;
    const hydrate = () => document.querySelectorAll('i[data-i]').forEach(el => {
      el.outerHTML = svg(el.dataset.i, { inline: true, mono: el.hasAttribute('data-mono'), size: Number(el.dataset.size) || 24, sw: Number(el.dataset.sw) || 2 });
    });
    root.hydrateIcons = hydrate;
    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', hydrate); else hydrate();
  }
})(typeof window !== 'undefined' ? window : globalThis);
