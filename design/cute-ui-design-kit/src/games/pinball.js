// 花园弹珠台（play_pinball）· 萌系田园机台 v2 素材生成器
// Every generator returns an SVG string drawn in @1x logical pixels (480×400 window).
// Geometry is copied from the game code and must never move:
//   s5_pinball_layout.gd  (physics constants: walls, slings, pivots, bumpers, lamps, bridge)
//   s5_pinball_cabinet.gd (cabinet rects, gauge, drain, count window, hint plate)
//   s5_pinball_view.gd    (overlay text anchors, plunger travel, lamp radii)
//   s5_arcade_view.gd     (deck keys and toolbar rects), s5_app.gd (resize grip)
// Browser: window.Pinball (needs window.Art). Node: require('./pinball.js').
(function (root) {
  const A = root.Art || require('../art.js');
  const { C, uid, svg, rr, lin, rad } = A;
  const r2 = v => Math.round(v * 100) / 100;

  // ------------------------------------------------------------------ geometry (verbatim)
  const L = {
    RADIUS: 5.8, SHOOTER: [359, 322], PIVOTS: [[157, 306], [289, 306]], FLIPPER_LENGTH: 55, REST: .32, RAISED: -.54,
    FLOWERS: [[184, 139], [263, 145], [222, 191]], FLOWER_RADIUS: 15,
    SEEDS: [[121, 110], [156, 101], [293, 101], [325, 123]],
    CROPS: [[196, 77], [222, 73], [248, 77]], WIND: [222, 118], WATER: [135, 157], CAVE: [290, 205],
    BRIDGE: [[120, 211], [116, 186], [119, 157], [133, 128], [157, 108], [187, 97], [222, 94], [257, 97], [282, 108], [299, 120], [307, 133]],
    WALLS: [
      [[101, 250], [101, 101], [121, 72], [164, 58], [274, 58], [317, 64], [344, 79], [359, 102]],
      [[344, 79], [343, 110], [343, 250], [289, 306]],
      [[101, 250], [157, 306]],
      [[374, 92], [374, 340]],
      [[343, 250], [343, 340]],
      [[108, 274], [148, 321], [177, 347]],
      [[336, 274], [297, 321], [268, 347]],
    ],
    WALL_THICKNESS: 2.6,
    SLINGS: [
      [[121, 222], [154, 271], [115, 252], [121, 222]],
      [[323, 225], [292, 271], [330, 252], [323, 225]],
    ],
  };
  const CAB = {
    FIELD: [94, 55, 284, 289], BED: [82, 44, 302, 308], DECK: [4, 352, 472, 44], DECK_TRAY: [8, 355, 464, 33],
    KEY_TRAY: [306, 356, 132, 31], GRIP_PAD: [442, 358, 26, 26], LANE: [345, 98, 27, 250],
    BACKGLASS: [9, 4, 462, 44], NAME_PLATE: [11, 7, 166, 36], SCORE_WINDOW: [184, 6, 142, 38],
    BALLS_WINDOW: [332, 7, 66, 36], MULT_WINDOW: [406, 7, 64, 36],
    LEFT_PANEL: [9, 56, 70, 290], RIGHT_PANEL: [386, 56, 86, 290], CROP_SHELF: [169, 59, 104, 29],
    COUNT_WINDOW: [391, 88, 76, 32], GUIDE: [390, 232, 78, 62], GAUGE: [364.2, 248, 6, 64],
    DRAIN: [198, 328, 48, 22], CLICK: [90, 54, 300, 294],
  };
  // Buttons (s5_arcade_view.gd: row y 358, height 26; toolbar right edge 432, 36 wide, gap 6)
  const KEYS = {
    left: [12, 358, 84, 26], right: [101, 358, 84, 26], charge: [190, 358, 98, 26],
    minimize: [312, 358, 36, 26], sound: [354, 358, 36, 26], exit: [396, 358, 36, 26],
  };
  // New art-only placements (not in code yet)
  const ART = {
    BADGE_SLOT: [30, 25],                 // sprout badge centre inside NAME_PLATE
    MEDAL: [44, 112],                     // mission medal centre (view: icon_p)
    CHEER: [408, 299, 42, 42],            // companion frame on the right panel
    ARROWS: [[359, 238], [359, 222], [359, 206]], // lane arrow lamps (bottom to top)
    BRIDGE_BOX: [109, 87, 206, 132],
    SLING_BOX: [[110, 218], [287, 221]],
    GATE: [88, 106],                      // one-way gate on WALLS[1] where the launch path crosses
  };

  // ------------------------------------------------------------------ palette
  const OUT = '#5b3d27', INK = C.ink;
  const HONEY = ['#f7d8a2', '#e9bb7b', '#d29a5c'];
  const LAWN_A = '#c6e2a0', LAWN_B = '#b9d892', HEDGE = '#97c472', HEDGE_D = '#7fb05c', HEDGE_L = '#b3d98c', GREEN_LINE = '#5a7f40';
  const SOIL = ['#f0cc9c', '#deae79', '#c99463'];
  const WATER = ['#d2f0f4', '#a3d9e4', '#7fc2d3'];
  const ENAMEL = ['#6f9f7a', '#4a7b5a', '#36604a'];
  const BRASS = ['#fbe9b4', '#e1bd66', '#a8822f'];

  // ------------------------------------------------------------------ helpers
  const P = p => `${r2(p[0])} ${r2(p[1])}`;
  const pathOf = pts => 'M' + pts.map(P).join('L');
  const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
  const smooth = (e0, e1, x) => { const t = clamp((x - e0) / (e1 - e0), 0, 1); return t * t * (3 - 2 * t); };
  function rng(seed) { let s = seed; return () => (s = (s * 9301 + 49297) % 233280) / 233280; }
  // Rounded polyline: straight segments joined by tiny quadratic corners (deviation < .5 px).
  function roundedPath(pts, cut = 3) {
    let d = `M${P(pts[0])}`;
    for (let i = 1; i < pts.length - 1; i++) {
      const [a, b, c] = [pts[i - 1], pts[i], pts[i + 1]];
      const l1 = Math.hypot(b[0] - a[0], b[1] - a[1]), l2 = Math.hypot(c[0] - b[0], c[1] - b[1]);
      const k1 = Math.min(cut, l1 / 2), k2 = Math.min(cut, l2 / 2);
      const p1 = [b[0] - (b[0] - a[0]) / l1 * k1, b[1] - (b[1] - a[1]) / l1 * k1];
      const p2 = [b[0] + (c[0] - b[0]) / l2 * k2, b[1] + (c[1] - b[1]) / l2 * k2];
      d += `L${P(p1)}Q${P(b)} ${P(p2)}`;
    }
    return d + `L${P(pts[pts.length - 1])}`;
  }
  // Catmull-Rom spline through points -> cubic path
  function spline(pts, t = .5) {
    let d = `M${P(pts[0])}`;
    for (let i = 0; i < pts.length - 1; i++) {
      const p0 = pts[i - 1] || pts[i], p1 = pts[i], p2 = pts[i + 1], p3 = pts[i + 2] || p2;
      const c1 = [p1[0] + (p2[0] - p0[0]) * t / 3, p1[1] + (p2[1] - p0[1]) * t / 3];
      const c2 = [p2[0] - (p3[0] - p1[0]) * t / 3, p2[1] - (p3[1] - p1[1]) * t / 3];
      d += `C${P(c1)} ${P(c2)} ${P(p2)}`;
    }
    return d;
  }
  function measure(pts) {
    const cum = [0];
    for (let i = 1; i < pts.length; i++) cum.push(cum[i - 1] + Math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]));
    return cum;
  }
  function at(pts, cum, s) {
    s = clamp(s, 0, cum[cum.length - 1]);
    let i = 1;
    while (i < cum.length - 1 && cum[i] < s) i++;
    const t = (s - cum[i - 1]) / (cum[i] - cum[i - 1] || 1);
    const a = pts[i - 1], b = pts[i];
    const dx = b[0] - a[0], dy = b[1] - a[1], len = Math.hypot(dx, dy) || 1;
    return { x: a[0] + dx * t, y: a[1] + dy * t, ux: dx / len, uy: dy / len };
  }
  function sub(pts, cum, s0, s1) {
    const out = [];
    const p0 = at(pts, cum, s0); out.push([p0.x, p0.y]);
    for (let i = 1; i < pts.length - 1; i++) if (cum[i] > s0 && cum[i] < s1) out.push(pts[i]);
    const p1 = at(pts, cum, s1); out.push([p1.x, p1.y]);
    return out;
  }
  // bridge_point(t) from s5_pinball_layout.gd (uniform per segment, not arc length)
  function bridgePoint(t) {
    const B = L.BRIDGE, along = clamp(t, 0, 1) * (B.length - 1), seg = Math.min(Math.floor(along), B.length - 2), k = along - seg;
    return [B[seg][0] + (B[seg + 1][0] - B[seg][0]) * k, B[seg][1] + (B[seg + 1][1] - B[seg][1]) * k];
  }
  function tip(side, angle) {
    const dx = Math.cos(angle) * (side === 0 ? 1 : -1), dy = Math.sin(angle), p = L.PIVOTS[side];
    return [p[0] + dx * L.FLIPPER_LENGTH, p[1] + dy * L.FLIPPER_LENGTH];
  }
  function polar(cx, cy, n, rf, a0 = -Math.PI / 2) {
    const pts = [];
    for (let i = 0; i < n; i++) { const a = a0 + i * Math.PI * 2 / n; const r = rf(a, i); pts.push([cx + Math.cos(a) * r, cy + Math.sin(a) * r]); }
    return 'M' + pts.map(P).join('L') + 'Z';
  }
  const stroke = (d, col, w, extra = '') => `<path d="${d}" fill="none" stroke="${col}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round" ${extra}/>`;
  const dotsRule = (x1, y1, x2, y2, col = '#c6a67c', a = .9, gap = 3.6, w = 1.5) =>
    `<path d="M${x1} ${y1}L${x2} ${y2}" stroke="${col}" stroke-opacity="${a}" stroke-width="${w}" stroke-linecap="round" stroke-dasharray="0 ${gap}"/>`;
  const pad = (w, h, p, body) => svg(w + p[0] + p[2], h + p[1] + p[3], `<g transform="translate(${p[0]} ${p[1]})">${body}</g>`);

  // jelly-candy fill for a rounded shape: outline, gradient body, cream inner line, gloss
  function brassDefs(id) { return lin(id, [[0, BRASS[0]], [.45, BRASS[1]], [1, BRASS[2]]]); }
  function enamelDefs(id) { return rad(id, [[0, ENAMEL[0]], [.55, ENAMEL[1]], [1, ENAMEL[2]]], .32, .18, .95); }

  // Enamel window with a brass rim (arcade-only material). x,y,w,h is the exact code rect.
  function enamelWindow(x, y, w, h, r = 8, o = {}) {
    const gb = uid('eb'), ge = uid('ee'), cl = uid('ec'), bl = uid('ebl');
    let s = `<defs>${brassDefs(gb)}${enamelDefs(ge)}<clipPath id="${cl}"><path d="${rr(x + 3, y + 3, w - 6, h - 6, r - 2.5)}"/></clipPath>${A.blurFilter(bl, 1.1)}</defs>`;
    s += `<path d="${rr(x + .3, y + 1.8, w - .6, h - .3, r)}" fill="${C.woodDeep}" opacity=".32"/>`;
    s += `<path d="${rr(x, y, w, h, r)}" fill="${C.woodDeep}"/>`;
    s += `<path d="${rr(x + 1, y + 1, w - 2, h - 2, r - 1)}" fill="url(#${gb})"/>`;
    s += `<path d="${rr(x + 1.6, y + 1.5, w - 3.2, h - 3.4, r - 1.5)}" fill="none" stroke="#fff6d2" stroke-opacity=".55" stroke-width=".7"/>`;
    s += `<path d="${rr(x + 3, y + 3, w - 6, h - 6, r - 2.5)}" fill="url(#${ge})" stroke="${C.woodDeep}" stroke-opacity=".55" stroke-width=".8"/>`;
    // recessed face: shade under the top rim, soft light along the bottom
    s += `<g clip-path="url(#${cl})"><path d="${rr(x + 3, y + 3, w - 6, h - 6, r - 2.5)}" fill="none" stroke="#14281c" stroke-opacity=".45" stroke-width="3.4" filter="url(#${bl})" transform="translate(.6 1.4)"/>` +
      `<path d="M${x + 6} ${y + h - 4.2}H${x + w - 6}" stroke="#bfe0c4" stroke-opacity=".22" stroke-width="1.2" stroke-linecap="round"/>` +
      (o.gloss === false ? '' : `<rect x="${x + 6}" y="${y + 4.6}" width="${r2(Math.min(46, w * .36))}" height="2.6" rx="1.3" fill="#fff" opacity=".2"/><circle cx="${x + 6.6}" cy="${y + 8.6}" r=".9" fill="#fff" opacity=".45"/>`) + `</g>`;
    if (o.rivets !== false) for (const [rx, ry] of [[x + 3.4, y + 3.4], [x + w - 3.4, y + 3.4], [x + 3.4, y + h - 3.4], [x + w - 3.4, y + h - 3.4]]) s += A.rivet(rx, ry, 1.5);
    return `<g>${s}</g>`;
  }

  // Cream journal paper (side panels, nameplate face)
  function paperRect(x, y, w, h, r, o = {}) {
    const gp = uid('pp'), dt = uid('pd'), gr = uid('pg'), cl = uid('pc');
    let s = `<defs>${lin(gp, [[0, '#fffdf6'], [.55, '#fff8ea'], [1, '#fbefda']])}${A.dotsPattern(dt, o.dot ?? 10, .62, '#c9a070', .3)}${A.grainFilter(gr, { alpha: .1, seed: o.seed ?? 5 })}<clipPath id="${cl}"><path d="${rr(x, y, w, h, r)}"/></clipPath></defs>`;
    s += `<path d="${rr(x, y, w, h, r)}" fill="url(#${gp})"/>`;
    if (o.dots !== false) s += `<path d="${rr(x, y, w, h, r)}" fill="url(#${dt})"/>`;
    s += `<path d="${rr(x, y, w, h, r)}" fill="#000" filter="url(#${gr})"/>`;
    s += `<g clip-path="url(#${cl})"><path d="M${x} ${y + h - 1.5}H${x + w}" stroke="#d6ba92" stroke-opacity=".3" stroke-width="4"/></g>`;
    s += `<path d="${rr(x + 1.9, y + 1.9, w - 3.8, h - 3.8, Math.max(1, r - 1.9))}" fill="none" stroke="#fff" stroke-opacity=".78" stroke-width="1.3"/>`;
    s += `<path d="${rr(x, y, w, h, r)}" fill="none" stroke="${o.line || '#c6a67c'}" stroke-width="${o.sw ?? 1.5}"/>`;
    return `<g>${s}</g>`;
  }
  // Recessed cream well (lists, hint box)
  function well(x, y, w, h, r, o = {}) {
    const g = uid('wg'), cl = uid('wc'), bl = uid('wb');
    let s = `<defs>${lin(g, [[0, '#f0dfc0'], [.45, '#f5e8d1'], [1, '#f9efde']])}<clipPath id="${cl}"><path d="${rr(x, y, w, h, r)}"/></clipPath>${A.blurFilter(bl, 1.3)}</defs>`;
    s += `<path d="${rr(x, y, w, h, r)}" fill="url(#${g})"/>`;
    s += `<g clip-path="url(#${cl})"><path d="${rr(x, y, w, h, r)}" fill="none" stroke="#8a6440" stroke-opacity=".22" stroke-width="3.2" filter="url(#${bl})" transform="translate(.4 1.3)"/></g>`;
    s += `<path d="${rr(x, y, w, h, r)}" fill="none" stroke="#dcc29c" stroke-width="1.1"/>`;
    s += `<path d="M${x + r * .7} ${y + h + .9}H${x + w - r * .7}" stroke="#fff" stroke-opacity=".8" stroke-width="1" stroke-linecap="round"/>`;
    if (o.stitch) s += `<path d="${rr(x + 3, y + 3, w - 6, h - 6, Math.max(1, r - 3))}" fill="none" stroke="#c9a679" stroke-opacity=".5" stroke-width=".9" stroke-dasharray="2.6 2"/>`;
    return `<g>${s}</g>`;
  }

  // ================================================================== STAGE A · shell & HUD

  // PIN-UI-01 · cabinet shell 480×400, transparent over FIELD
  function shell() {
    const gb = uid('sb'), fw = uid('sw'), gf = uid('sf'), gd = uid('sd'), gt = uid('st'), gk = uid('sk'), gh = uid('sh');
    const cw = uid('scw'), bl = uid('sbl'), bl2 = uid('sbl2'), fw2 = uid('sw2'), fw3 = uid('sw3');
    const body = rr(3, 3, 474, 394, 16), win = rr(94, 55, 284, 289, 8);
    const frame = rr(84, 47, 300, 304, 12);
    let s = `<defs>
      ${lin(gb, [[0, '#f6d7a3'], [.5, '#ebbd7e'], [1, '#d9a467']])}
      ${A.woodFilter(fw, { seed: 11, alpha: .24, fx: .007, fy: .32 })}${A.woodFilter(fw2, { seed: 4, alpha: .2, fx: .01, fy: .3 })}${A.woodFilter(fw3, { seed: 7, alpha: .22, fx: .008, fy: .34 })}
      ${lin(gf, [[0, '#fde6bb'], [.5, '#f2c98f'], [1, '#e0ae70']])}
      ${lin(gh, [[0, '#f2c98c'], [1, '#ddaa69']])}
      ${lin(gd, [[0, '#f0c88d'], [.55, '#e2b071'], [1, '#cf975a']])}
      ${lin(gt, [[0, '#a66f3d'], [.35, '#b67e47'], [1, '#c8925a']])}
      ${lin(gk, [[0, '#f8ebce'], [1, '#ecd8b2']])}
      <clipPath id="${cw}"><path d="${win}"/></clipPath>
      ${A.blurFilter(bl, 2.2)}${A.blurFilter(bl2, .8)}
    </defs>`;
    // body
    s += `<path d="${body} ${win}" fill-rule="evenodd" fill="url(#${gb})"/>`;
    s += `<path d="${body} ${win}" fill-rule="evenodd" fill="#000" filter="url(#${fw})"/>`;
    s += `<path d="${rr(5.6, 5.6, 468.8, 388.8, 13.6)}" fill="none" stroke="#fff3d6" stroke-opacity=".55" stroke-width="1.3"/>`;
    s += `<path d="${body}" fill="none" stroke="${OUT}" stroke-width="2.4"/>`;
    // header rail behind the backglass windows
    s += `<path d="${rr(7.5, 4.6, 465, 46.6, 11)}" fill="url(#${gh})"/><path d="${rr(7.5, 4.6, 465, 46.6, 11)}" fill="#000" filter="url(#${fw2})"/>`;
    s += `<path d="${rr(7.5, 4.6, 465, 46.6, 11)}" fill="none" stroke="${OUT}" stroke-opacity=".55" stroke-width="1.2"/>`;
    s += `<path d="M14 52.2H466" stroke="#fff3d6" stroke-opacity=".6" stroke-width="1"/>`;
    // window grooves (the backglass strip covers their insides)
    const groove = (x, y, w, h, r) => `<path d="${rr(x - 1.3, y - 1.1, w + 2.6, h + 2.6, r + 1.2)}" fill="#7a4a24" fill-opacity=".5"/><path d="${rr(x - 1.3, y - 1.1, w + 2.6, h + 2.6, r + 1.2)}" fill="none" stroke="#fff3d6" stroke-opacity=".5" stroke-width=".8" transform="translate(.3 .9)"/>`;
    for (const [x, y, w, h, r] of [[11, 7, 166, 36, 9], [184, 6, 142, 38, 8], [332, 7, 66, 36, 8], [406, 7, 64, 36, 8]]) s += groove(x, y, w, h, r);
    // side panel slots
    for (const [x, y, w, h] of [CAB.LEFT_PANEL, CAB.RIGHT_PANEL]) {
      s += `<path d="${rr(x - 1.6, y - 1.6, w + 3.2, h + 3.4, 11.5)}" fill="#7a4a24" fill-opacity=".42"/>`;
      s += `<path d="${rr(x - 1.6, y - 1.6, w + 3.2, h + 3.4, 11.5)}" fill="none" stroke="#fff3d6" stroke-opacity=".55" stroke-width=".9" transform="translate(.4 1)"/>`;
    }
    // field frame (bed): raised honey molding around the window (its drop shadow never enters the window)
    const outW = uid('sow');
    s += `<defs><clipPath id="${outW}"><path d="M0 0H480V400H0Z ${win}" clip-rule="evenodd"/></clipPath></defs>`;
    s += `<g clip-path="url(#${outW})"><path d="${frame} ${win}" fill-rule="evenodd" fill="${OUT}" opacity=".35" transform="translate(.8 2.2)" filter="url(#${bl2})"/></g>`;
    s += `<path d="${frame} ${win}" fill-rule="evenodd" fill="url(#${gf})"/>`;
    s += `<path d="${frame} ${win}" fill-rule="evenodd" fill="#000" filter="url(#${fw3})"/>`;
    s += `<path d="${rr(85.7, 48.7, 296.6, 300.6, 10.5)}" fill="none" stroke="#fff6de" stroke-opacity=".8" stroke-width="1.2"/>`;
    s += `<path d="${frame}" fill="none" stroke="${OUT}" stroke-width="1.7"/>`;
    // window lip and the soft inner shadow it casts on the field
    s += `<g clip-path="url(#${cw})"><path d="${win}" fill="none" stroke="#3b2414" stroke-opacity=".42" stroke-width="9" filter="url(#${bl})" transform="translate(1.6 2.4)"/></g>`;
    s += `<path d="${rr(93.2, 54.2, 285.6, 290.6, 8.6)}" fill="none" stroke="#fff2c8" stroke-opacity=".9" stroke-width="1"/>`;
    s += `<path d="${win}" fill="none" stroke="${OUT}" stroke-width="1.8"/>`;
    // drain notch continues the field drain under the frame (field drain rect 198,328,48,22)
    s += `<path d="M195.6 343V347.6Q195.6 351 199 351H245Q248.4 351 248.4 347.6V343Z" fill="#edc489" stroke="${OUT}" stroke-width="1.3"/>`;
    s += `<path d="M198 342.6V346.4Q198 349.2 200.8 349.2H243.2Q246 349.2 246 346.4V342.6Z" fill="#24160d"/>`;
    // deck rail
    s += `<path d="M8 350.6H472" stroke="#3b2414" stroke-opacity=".3" stroke-width="1.6"/>`;
    s += `<path d="${rr(4.6, 352, 470.8, 43.4, 11)}" fill="url(#${gd})"/><path d="${rr(4.6, 352, 470.8, 43.4, 11)}" fill="#000" filter="url(#${fw2})"/>`;
    s += `<path d="${rr(6, 353.4, 468, 40.6, 9.6)}" fill="none" stroke="#fff3d6" stroke-opacity=".6" stroke-width="1.1"/>`;
    s += `<path d="${rr(4.6, 352, 470.8, 43.4, 11)}" fill="none" stroke="${OUT}" stroke-width="1.5"/>`;
    // deck tray (recess for every key)
    const [tx, ty, tw, th] = CAB.DECK_TRAY;
    const ct = uid('sct');
    s += `<defs><clipPath id="${ct}"><path d="${rr(tx, ty, tw, th, 9)}"/></clipPath></defs>`;
    s += `<path d="${rr(tx, ty, tw, th, 9)}" fill="url(#${gt})"/>`;
    s += `<g clip-path="url(#${ct})"><path d="${rr(tx, ty, tw, th, 9)}" fill="none" stroke="#3b2414" stroke-opacity=".5" stroke-width="4" filter="url(#${bl2})" transform="translate(.5 1.6)"/></g>`;
    s += `<path d="${rr(tx, ty, tw, th, 9)}" fill="none" stroke="${OUT}" stroke-opacity=".8" stroke-width="1.1"/>`;
    s += `<path d="M${tx + 9} ${ty + th + 1.2}H${tx + tw - 9}" stroke="#fff3d6" stroke-opacity=".7" stroke-width="1" stroke-linecap="round"/>`;
    // tool key plate (KEY_TRAY)
    const [kx, ky, kw, kh] = CAB.KEY_TRAY;
    s += `<path d="${rr(kx, ky + .8, kw, kh, 8)}" fill="${C.woodDeep}" opacity=".4"/>`;
    s += `<path d="${rr(kx, ky, kw, kh, 8)}" fill="url(#${gk})" stroke="${OUT}" stroke-width="1.1"/>`;
    s += `<path d="${rr(kx + 2.4, ky + 2.4, kw - 4.8, kh - 4.8, 6)}" fill="none" stroke="#c9a679" stroke-opacity=".75" stroke-width=".9" stroke-dasharray="2.6 2"/>`;
    // grip pad recess (GRIP_PAD) – kept free for the resize grip, 10 px from the exit key
    const [gx, gy, gw, gh2] = CAB.GRIP_PAD;
    s += `<path d="${rr(gx - .6, gy - .6, gw + 1.2, gh2 + 1.2, 6.6)}" fill="#6d4220" opacity=".75"/>`;
    s += `<path d="${rr(gx - .6, gy - .6, gw + 1.2, gh2 + 1.2, 6.6)}" fill="none" stroke="#fff3d6" stroke-opacity=".5" stroke-width=".8" transform="translate(.3 .9)"/>`;
    // flower rivets
    for (const [x, y, r] of [[22, 52.6, 2.3], [66, 52.6, 2.3], [400, 52.6, 2.3], [458, 52.6, 2.3], [89.3, 51.6, 2.4], [89.3, 346.6, 2.4], [16, 391.2, 2.3], [464, 391.2, 2.3]]) s += A.rivet(x, y, r, { flower: true });
    // tiny painted sprigs on the frame's bottom corners
    s += A.leaf(380.6, 349.6, 5.6, -128, { fill: C.leafLight, sw: .7, vein: false });
    return svg(480, 400, s);
  }

  // PIN-UI-02 · backglass strip 462×44 at BACKGLASS (9,4): nameplate + three enamel windows
  function backglass() {
    const ox = 9, oy = 4;
    const gb = uid('nb'), cl = uid('nc'), bl = uid('nbl');
    const [nx, ny, nw, nh] = [CAB.NAME_PLATE[0] - ox, CAB.NAME_PLATE[1] - oy, CAB.NAME_PLATE[2], CAB.NAME_PLATE[3]];
    let s = `<defs>${brassDefs(gb)}${A.blurFilter(bl, .9)}</defs>`;
    // nameplate: brass-rimmed cream plate with a stitched edge and a round badge slot
    s += `<path d="${rr(nx + .3, ny + 1.8, nw - .6, nh - .3, 9)}" fill="${C.woodDeep}" opacity=".32"/>`;
    s += `<path d="${rr(nx, ny, nw, nh, 9)}" fill="${C.woodDeep}"/>`;
    s += `<path d="${rr(nx + 1, ny + 1, nw - 2, nh - 2, 8)}" fill="url(#${gb})"/>`;
    s += paperRect(nx + 2.8, ny + 2.8, nw - 5.6, nh - 5.6, 6.4, { dot: 8, sw: .8, line: '#a8822f', seed: 9 });
    s += `<path d="${rr(nx + 5.2, ny + 5.2, nw - 10.4, nh - 10.4, 4.4)}" fill="none" stroke="#c9a679" stroke-opacity=".7" stroke-width=".8" stroke-dasharray="2.4 1.9"/>`;
    const [bx, by] = [ART.BADGE_SLOT[0] - ox, ART.BADGE_SLOT[1] - oy];
    s += `<defs><clipPath id="${cl}"><circle cx="${bx}" cy="${by}" r="12.7"/></clipPath></defs>`;
    s += `<circle cx="${bx}" cy="${by}" r="12.7" fill="#ead8b4"/><g clip-path="url(#${cl})"><circle cx="${bx}" cy="${by}" r="12.7" fill="none" stroke="#7a5534" stroke-opacity=".4" stroke-width="3" filter="url(#${bl})" transform="translate(.3 1.2)"/></g>`;
    s += `<circle cx="${bx}" cy="${by}" r="12.7" fill="none" stroke="#b89363" stroke-width=".9"/>`;
    for (const [x, y] of [[nx + 3.4, ny + 3.4], [nx + nw - 3.4, ny + 3.4], [nx + 3.4, ny + nh - 3.4], [nx + nw - 3.4, ny + nh - 3.4]]) s += A.rivet(x, y, 1.5);
    // score / balls / multiplier
    const win = (rect, r) => enamelWindow(rect[0] - ox, rect[1] - oy, rect[2], rect[3], r);
    s += win(CAB.SCORE_WINDOW, 9) + win(CAB.BALLS_WINDOW, 8) + win(CAB.MULT_WINDOW, 8);
    // balls window: a groove with five sockets (view draws balls at x 342.6 + 11.2 i, y 36, r 3.5)
    const gg = uid('bg');
    s += `<defs>${lin(gg, [[0, '#1f3a29'], [1, '#2e5340']])}</defs>`;
    s += `<path d="${rr(337 - ox, 30 - oy, 56, 12, 6)}" fill="url(#${gg})" stroke="#16291d" stroke-opacity=".6" stroke-width=".7"/>`;
    s += `<path d="M${341 - ox} ${42.6 - oy}H${389 - ox}" stroke="#bfe0c4" stroke-opacity=".3" stroke-width=".8" stroke-linecap="round"/>`;
    for (let i = 0; i < 5; i++) {
      const x = 342.6 + i * 11.2 - ox, y = 36 - oy;
      s += `<circle cx="${r2(x)}" cy="${y}" r="4.3" fill="#132419"/><circle cx="${r2(x)}" cy="${y}" r="4.3" fill="none" stroke="#e1bd66" stroke-opacity=".55" stroke-width=".7"/>`;
      s += `<path d="M${r2(x - 2.6)} ${y + 2.2}Q${r2(x)} ${y + 3.6} ${r2(x + 2.6)} ${y + 2.2}" fill="none" stroke="#bfe0c4" stroke-opacity=".35" stroke-width=".7" stroke-linecap="round"/>`;
    }
    // multiplier lamp socket (view lights it at 415,39 when ×>1)
    s += `<circle cx="${415 - ox}" cy="${39 - oy}" r="3.7" fill="url(#${gb})" stroke="${C.woodDeep}" stroke-width=".7"/><circle cx="${415 - ox}" cy="${39 - oy}" r="2.3" fill="#1d3627"/><circle cx="${414.3 - ox}" cy="${38.3 - oy}" r=".7" fill="#fff" opacity=".55"/>`;
    return svg(462, 44, s);
  }

  // Sprout badge 24×24 for the nameplate slot
  function badgeSprout() {
    const g = uid('bdg');
    let s = `<defs>${rad(g, [[0, '#e8f6cf'], [.55, '#b3d98a'], [1, '#86b45f']], .38, .3, .75)}</defs>`;
    s += `<circle cx="12.4" cy="13" r="10.7" fill="${INK}" opacity=".18"/>`;
    s += `<circle cx="12" cy="12" r="10.6" fill="url(#${g})" stroke="${OUT}" stroke-width="1.3"/>`;
    s += `<circle cx="12" cy="12" r="9.2" fill="none" stroke="#fff" stroke-opacity=".55" stroke-width=".9"/>`;
    s += A.sprout(11.6, 18.2, 1.05, { fill: '#fffbea', fill2: '#f4f9e2', stem: '#fffbea', line: '#4f6b39', sw: 1.15 });
    s += `<ellipse cx="7.6" cy="6.8" rx="3.4" ry="1.7" transform="rotate(-35 7.6 6.8)" fill="#fff" opacity=".7"/>`;
    s += A.sparkle(18.6, 6.2, 2.2, '#fff');
    return svg(24, 24, s);
  }

  // PIN-UI-03 · side panels
  function panelLeft() {
    const w = 70, h = 290, ox = 9, oy = 56;
    let s = paperRect(.8, .8, w - 1.6, h - 1.6, 10, { seed: 3 });
    s += A.sprout(59, 25.4, .78);
    // medal mat behind the 52×52 medal (centre 44,112)
    const [mx, my] = [ART.MEDAL[0] - ox, ART.MEDAL[1] - oy];
    s += `<circle cx="${mx}" cy="${my + .6}" r="27.4" fill="#f1e2c5" opacity=".75"/>`;
    s += `<circle cx="${mx}" cy="${my + .6}" r="25.9" fill="none" stroke="#c9a679" stroke-opacity=".75" stroke-width=".9" stroke-dasharray="2.6 2"/>`;
    // divider at view y 212, then the mission list well (rows at 226 + i·18.6)
    s += dotsRule(8, 212 - oy, 62, 212 - oy);
    s += well(3, 219.5 - oy, 64, 121, 7);
    for (let i = 1; i < 6; i++) { const y = r2(232 + (2 * i - 1) * 9.3 - oy); s += dotsRule(9, y, 61, y, '#d3b98f', .75, 3, 1.1); }
    return svg(w, h, s);
  }
  function panelRight() {
    const w = 86, h = 290, ox = 386, oy = 56;
    let s = paperRect(.8, .8, w - 1.6, h - 1.6, 10, { seed: 6 });
    s += A.clover(73, 21, 4.4);
    const [cx, cy, cw, ch] = CAB.COUNT_WINDOW;
    s += enamelWindow(cx - ox, cy - oy, cw, ch, 7, { rivets: false });
    s += dotsRule(9, 146 - oy, 77, 146 - oy, '#d3b98f', .8, 3, 1.1);
    // status lamp socket (view draws the lamp at 399,181)
    s += `<circle cx="${399 - ox}" cy="${181 - oy}" r="5" fill="#f1e2c5" stroke="#c6a67c" stroke-width="1"/><circle cx="${399 - ox}" cy="${181 - oy}" r="5" fill="none" stroke="#fff" stroke-opacity=".7" stroke-width=".7" transform="translate(.2 .8)"/>`;
    s += dotsRule(8, 196 - oy, 78, 196 - oy);
    // little section ornament
    s += `<path d="M24 ${214 - oy}H36M50 ${214 - oy}H62" stroke="#d3b98f" stroke-width="1.1" stroke-linecap="round"/>` + A.flower(43, 214 - oy, 3.6, { petal: '#ffe1d8', center: C.coin, sw: .7 });
    const [gx, gy, gw, gh] = CAB.GUIDE;
    s += well(gx - ox, gy - oy, gw, gh, 9, { stitch: true });
    // companion backdrop under the cheer frame (frame 42×42 at 408,299)
    const [fx, fy, fw] = ART.CHEER, fcx = fx + fw / 2 - ox, fcy = fy + fw / 2 - oy, gm = uid('mt');
    s += `<defs>${rad(gm, [[0, '#f6fbef'], [.7, '#e3f1d4'], [1, '#d2e8bf']], .4, .35, .7)}</defs>`;
    s += `<ellipse cx="${fcx + 1}" cy="${fcy + 18.6}" rx="15" ry="2.4" fill="${INK}" opacity=".12"/>`;
    s += `<circle cx="${fcx}" cy="${fcy}" r="17.8" fill="url(#${gm})"/>`;
    return svg(w, h, s);
  }
  // 42×42 round companion cheer frame (portrait goes underneath, centre stays open)
  function cheerFrame() {
    const g = uid('cf'), c = 21;
    let s = `<defs>${lin(g, [[0, '#fbe0b0'], [.5, '#efc287'], [1, '#d9a465']])}</defs>`;
    s += `<path d="M${c} ${c - 19.6}a19.6 19.6 0 1 1 -.01 0ZM${c} ${c - 15.6}a15.6 15.6 0 1 0 .01 0Z" fill-rule="evenodd" fill="url(#${g})" stroke="${OUT}" stroke-width="1.4"/>`;
    s += `<circle cx="${c}" cy="${c}" r="17.6" fill="none" stroke="#fff6de" stroke-opacity=".75" stroke-width="1"/>`;
    s += `<path d="M${c - 13} ${c - 12.2}A17.6 17.6 0 0 1 ${c + 2} ${c - 17.4}" fill="none" stroke="#fff" stroke-opacity=".7" stroke-width="1.5" stroke-linecap="round"/>`;
    s += A.leaf(31.2, 8.2, 7, -10, { fill: C.leafLight, sw: .8 }) + A.leaf(31.4, 8.4, 6.4, -95, { fill: C.leafMid, sw: .8 });
    s += A.flower(31.4, 8.6, 5.2, { petal: '#ffd9cf', center: C.coin, sw: .85 });
    s += A.sparkle(5.6, 33.6, 3.4, C.butter, { stroke: OUT, sw: .7 }) + A.sparkle(10.6, 39, 1.7, '#fff');
    return svg(42, 42, s);
  }

  // PIN-UI-04 · mission medals 52×52 (centre 26,25)
  const MEDALS = ['sow', 'water', 'bloom', 'harvest', 'windmill', 'bridge'];
  function medalGlyph(kind) {
    const cream = '#fff8e6', ln = '#4e7a3b';
    const shape = (d, extra = '') => `<path d="${d}" fill="${cream}" stroke="${ln}" stroke-width="1" stroke-linejoin="round" ${extra}/>`;
    switch (kind) {
      case 'sow': return `<g transform="rotate(-28)">${shape('M0 -10.4C6 -6.6 6.2 5.4 0 10.4C-6.2 5.4 -6 -6.6 0 -10.4Z')}<path d="M0 -6.4Q1.4 0 0 6.4" fill="none" stroke="${ln}" stroke-width="1.1" stroke-linecap="round"/></g>` +
        `<g transform="translate(8.6 6.6) rotate(24)">${shape('M0 -3.6C2.1 -2.2 2.2 1.9 0 3.6C-2.2 1.9 -2.1 -2.2 0 -3.6Z')}</g><g transform="translate(-8.8 7.6) rotate(-50)">${shape('M0 -2.9C1.7 -1.8 1.8 1.5 0 2.9C-1.8 1.5 -1.7 -1.8 0 -2.9Z')}</g>`;
      case 'water': return shape('M0 -11.4C3.8 -5.6 8 -1.2 8 3.8A8 8 0 0 1 -8 3.8C-8 -1.2 -3.8 -5.6 0 -11.4Z') +
        `<path d="M-4.2 3.2Q-4.4 6.4 -1.2 7.6" fill="none" stroke="${ln}" stroke-opacity=".55" stroke-width="1.1" stroke-linecap="round"/><ellipse cx="-3" cy="-1.6" rx="1.5" ry="2.6" transform="rotate(25 -3 -1.6)" fill="${ln}" opacity=".18"/>`;
      case 'bloom': {
        let p = '';
        for (let i = 0; i < 5; i++) { const a = (-90 + i * 72) * Math.PI / 180; p += `<circle cx="${r2(Math.cos(a) * 5.9)}" cy="${r2(Math.sin(a) * 5.9 + .6)}" r="4.6"/>`; }
        return `<g fill="${ln}" stroke="${ln}" stroke-width="2">${p}</g><g fill="${cream}">${p}</g><circle cx="0" cy=".6" r="3.4" fill="#f6d77f" stroke="${ln}" stroke-width="1"/><circle cx="-.9" cy="-.4" r=".9" fill="#fff"/>`;
      }
      case 'harvest': return `<g transform="translate(0 2.6)">` +
        shape('M-1.2 -8.6Q-6.4 -14.6 -7 -9.4Q-6.4 -6.8 -1.4 -7.2Z') + shape('M1.2 -8.6Q6.4 -14.6 7 -9.4Q6.4 -6.8 1.4 -7.2Z') + shape('M0 -8Q-1.8 -15.4 0 -15.6Q1.8 -15.4 0 -8Z') +
        shape('M-7 -1.2C-7 -6.4 7 -6.4 7 -1.2C7 4.2 2.6 7.4 0 10.6C-2.6 7.4 -7 4.2 -7 -1.2Z') +
        `<path d="M-3.4 -1Q-2.6 -3.2 -.4 -3.8" fill="none" stroke="${ln}" stroke-opacity=".45" stroke-width="1" stroke-linecap="round"/><path d="M-2 3.6H-.2M1.2 5.4H2.6" stroke="${ln}" stroke-opacity=".5" stroke-width=".9" stroke-linecap="round"/></g>`;
      case 'windmill': {
        let b = '';
        for (let i = 0; i < 4; i++) b += `<path d="M0 0L-1.6 -9.6Q3.4 -10.8 5.4 -6.4Z" transform="rotate(${i * 90 + 12} 0 -2)" fill="${cream}" stroke="${ln}" stroke-width="1" stroke-linejoin="round"/>`;
        return `<path d="M.4 -1L1.6 10.8" stroke="${ln}" stroke-width="3.2" stroke-linecap="round"/><path d="M.4 -1L1.6 10.8" stroke="${cream}" stroke-width="1.6" stroke-linecap="round"/>` +
          `<g transform="translate(0 -2)">${b.replace(/rotate\((\d+) 0 -2\)/g, 'rotate($1)')}</g><circle cx="0" cy="-2" r="2.1" fill="#f6d77f" stroke="${ln}" stroke-width=".9"/>`;
      }
      default: return `<path d="M-11 4.6Q0 -8.4 11 4.6" fill="none" stroke="${ln}" stroke-width="5.4" stroke-linecap="round"/><path d="M-11 4.6Q0 -8.4 11 4.6" fill="none" stroke="${cream}" stroke-width="3.4" stroke-linecap="round"/>` +
        `<path d="M-7.6 -.6V-4.4M0 -2.4V-7.4M7.6 -.6V-4.4" stroke="${ln}" stroke-width="2.6" stroke-linecap="round"/><path d="M-7.6 -.6V-4.4M0 -2.4V-7.4M7.6 -.6V-4.4" stroke="${cream}" stroke-width="1.1" stroke-linecap="round"/>` +
        `<path d="M-10.2 -2.4Q0 -13 10.2 -2.4" fill="none" stroke="${ln}" stroke-width="2.4" stroke-linecap="round"/><path d="M-10.2 -2.4Q0 -13 10.2 -2.4" fill="none" stroke="${cream}" stroke-width=".9" stroke-linecap="round"/>` +
        `<path d="M-8.6 9.4Q-6.4 8 -4.2 9.4T0 9.4T4.2 9.4T8.6 9.4" fill="none" stroke="${cream}" stroke-opacity=".8" stroke-width="1.2" stroke-linecap="round"/>`;
    }
  }
  function medal(kind) {
    const cx = 26, cy = 25, gb = uid('mb'), ge = uid('me'), cl = uid('mc'), bl = uid('mbl');
    let s = `<defs>${lin(gb, [[0, '#fdeeb9'], [.45, '#e5c26c'], [1, '#ad8633']])}${rad(ge, [[0, '#a9d184'], [.55, '#79a85a'], [1, '#5e8a44']], .36, .28, .8)}<clipPath id="${cl}"><circle cx="${cx}" cy="${cy}" r="18.2"/></clipPath>${A.blurFilter(bl, 1)}</defs>`;
    s += `<circle cx="${cx + .8}" cy="${cy + 2.2}" r="23.2" fill="${INK}" opacity=".2" filter="url(#${bl})"/>`;
    s += `<path d="${polar(cx, cy, 168, a => 22.2 + .95 * Math.cos(a * 14))}" fill="url(#${gb})" stroke="${OUT}" stroke-width="1.4" stroke-linejoin="round"/>`;
    s += `<circle cx="${cx}" cy="${cy}" r="20.1" fill="none" stroke="#fff4c8" stroke-opacity=".7" stroke-width="1"/>`;
    s += `<circle cx="${cx}" cy="${cy}" r="18.2" fill="url(#${ge})" stroke="#4f6b39" stroke-width="1.1"/>`;
    s += `<g clip-path="url(#${cl})"><circle cx="${cx}" cy="${cy}" r="18.2" fill="none" stroke="#2f4a22" stroke-opacity=".35" stroke-width="3" filter="url(#${bl})" transform="translate(.4 1.4)"/></g>`;
    s += `<g transform="translate(${cx} ${cy + .4})"><g transform="translate(0 1)" opacity=".35">${medalGlyph(kind).replace(/fill="#fff8e6"/g, 'fill="#2f4a22"').replace(/stroke="#fff8e6"/g, 'stroke="#2f4a22"')}</g>${medalGlyph(kind)}</g>`;
    s += `<path d="M${cx - 13.6} ${cy - 6.8}A15.4 15.4 0 0 1 ${cx - 4} ${cy - 15}" fill="none" stroke="#fff" stroke-opacity=".5" stroke-width="2" stroke-linecap="round"/>`;
    s += `<circle cx="${cx - 14.6}" cy="${cy - 2.8}" r=".9" fill="#fff" opacity=".7"/>`;
    return svg(52, 52, s);
  }

  // PIN-UI-05 · deck keys (9-slice). kind: ivory | gold | tool ; state: normal | hover | pressed | disabled
  const KEY_PAD = [2, 1, 2, 3];
  const KEY_COL = {
    ivory: { normal: [['#fffefa', '#fbf3e3', '#f2e4c8'], '#d9c29b', OUT], hover: [['#ffffff', '#fff9ee', '#f8ecd5'], '#e0caa4', OUT], pressed: [['#f6eddb', '#f0e2c6', '#e8d6b4'], '#cdb48c', OUT], disabled: [['#f2ece1', '#ece4d5', '#e4dac7'], '#d3c6ad', '#a08b70'] },
    gold: { normal: [['#fff4cf', '#fbdc8c', '#efc05c'], '#c9953f', OUT], hover: [['#fff9df', '#fde39f', '#f5cb6c'], '#d3a14a', OUT], pressed: [['#f9e5aa', '#f3cd70', '#e3b04c'], '#b98835', OUT], disabled: [['#f4ebd3', '#ede0be', '#e3d3aa'], '#d0bf97', '#a08b70'] },
  };
  function key(kind, state) {
    const tool = kind === 'tool', w = tool ? 36 : 40, h = 26, r = tool ? 11.5 : 8;
    const [face, lipC, line] = KEY_COL[tool ? 'ivory' : kind][state];
    const top = state === 'pressed' ? 2 : 0, g = uid('kg'), bl = uid('kbl');
    let s = `<defs>${lin(g, [[0, face[0]], [.5, face[1]], [1, face[2]]])}${A.blurFilter(bl, 1)}</defs>`;
    s += `<path d="${rr(.6, 2.6, w - 1.2, h - 1.4, r)}" fill="${INK}" opacity="${state === 'pressed' ? .1 : .16}" filter="url(#${bl})"/>`;
    s += `<path d="${rr(.75, .75 + top, w - 1.5, h - 1.5 - top, r)}" fill="${lipC}" stroke="${line}" stroke-width="1.5"/>`;
    s += `<path d="${rr(.75, .75 + top, w - 1.5, 21.5, r)}" fill="url(#${g})" stroke="${line}" stroke-width="1.5"/>`;
    s += `<path d="${rr(2.2, 2.2 + top, w - 4.4, 18.6, Math.max(1, r - 1.5))}" fill="none" stroke="#fff" stroke-opacity="${state === 'disabled' ? .4 : .7}" stroke-width="1"/>`;
    if (state !== 'disabled') {
      s += `<rect x="${tool ? 7 : 5.2}" y="${2.7 + top}" width="${w - (tool ? 14 : 10.4)}" height="3.6" rx="1.8" fill="#fff" opacity="${state === 'pressed' ? .35 : .6}"/>`;
      s += `<circle cx="${tool ? 6.2 : 4.6}" cy="${5.6 + top}" r="1" fill="#fff" opacity=".9"/>`;
    }
    return pad(w, h, KEY_PAD, s);
  }
  // Resize grip 26×26 (wood pad, three brass ridges on the code's diagonal lines)
  function grip(state) {
    const g = uid('gp'), dn = state === 'pressed' ? .8 : 0;
    const tone = state === 'hover' ? ['#fde7bd', '#ecbf82'] : state === 'pressed' ? ['#e6b77a', '#cf985b'] : ['#f6d8a3', '#dfab6c'];
    let s = `<defs>${lin(g, [[0, tone[0]], [1, tone[1]]])}</defs>`;
    s += `<path d="${rr(1, 1 + dn, 24, 24 - dn, 6)}" fill="url(#${g})" stroke="${OUT}" stroke-width="1.3"/>`;
    s += `<path d="${rr(2.4, 2.4 + dn, 21.2, 21.2 - dn, 4.8)}" fill="none" stroke="#fff6de" stroke-opacity=".7" stroke-width=".9"/>`;
    const ridge = state === 'hover' ? '#ffe6b6' : '#f6dc93';
    for (const d of [0, 6, 12]) {
      const a = [5.4 + d, 20.6 + dn], b = [20.6, 5.4 + d + dn];
      s += `<path d="M${P(a)}L${P(b)}" stroke="#6e4527" stroke-width="2.6" stroke-linecap="round"/><path d="M${P([a[0] - .4, a[1] - .4])}L${P([b[0] - .4, b[1] - .4])}" stroke="${ridge}" stroke-width="1" stroke-linecap="round"/>`;
    }
    s += A.rivet(6.6, 6.6 + dn, 2.2, { flower: true });
    return svg(26, 26, s);
  }

  // ================================================================== STAGE B · playfield

  const LAWN = [[101, 250], [101, 101], [121, 72], [164, 58], [274, 58], [317, 64], [344, 79], [343, 110], [343, 250], [289, 306], [297, 321], [268, 347], [177, 347], [148, 321], [157, 306]];
  const LANE_POLY = [[344, 79], [359, 102], [374, 92], [374, 346], [343, 346], [343, 110]];
  const BED = { cx: 222, cy: 166, rx: 67, ry: 55 };
  const POND = { cx: 129, cy: 170, rx: 18.5, ry: 13.5 };
  const MOUND = { cx: 294, cy: 203, r: 19 };
  const STREAM = [[95, 53], [100, 72], [104.5, 92], [106.6, 110], [109.4, 128], [114.6, 144], [122.5, 158]];

  function bush(x, y, r, o = {}) {
    const n = o.n || 5, parts = [];
    const rn = rng(Math.round(x * 7 + y * 13));
    for (let i = 0; i < n; i++) {
      const a = -Math.PI / 2 + (i - (n - 1) / 2) * (Math.PI / (n + .5)) + (rn() - .5) * .3;
      parts.push([x + Math.cos(a) * r * .55, y + Math.sin(a) * r * .38 + r * .1, r * (.48 + rn() * .14)]);
    }
    parts.push([x, y + r * .25, r * .62]);
    const circles = parts.map(([cx, cy, cr]) => `<circle cx="${r2(cx)}" cy="${r2(cy)}" r="${r2(cr)}"/>`).join('');
    let s = `<g fill="${GREEN_LINE}" stroke="${GREEN_LINE}" stroke-width="2.2">${circles}</g><g fill="${o.fill || HEDGE_D}">${circles}</g>`;
    s += `<g fill="${o.light || HEDGE_L}" opacity=".85">${parts.map(([cx, cy, cr]) => `<circle cx="${r2(cx - cr * .18)}" cy="${r2(cy - cr * .22)}" r="${r2(cr * .62)}"/>`).join('')}</g>`;
    if (o.flowers !== false) {
      const cols = o.colors || ['#fffaf0', '#ffd6cf', '#fdeba8'];
      for (let i = 0; i < (o.flowers || 2); i++) {
        const [cx, cy, cr] = parts[(i * 2 + 1) % parts.length];
        s += A.flower(cx + (rn() - .5) * cr * .6, cy - cr * .25, Math.max(1.6, r * .2), { petal: cols[i % cols.length], center: C.coin, sw: .45 });
      }
    }
    return `<g>${s}</g>`;
  }
  function pebble(x, y, rx, ry, rot = 0, tone = 0, warm = false) {
    const fills = warm ? ['#ecd7b2', '#e2c79f', '#e9d0a8', '#dcc199'] : ['#f8f0de', '#ece4d2', '#f3e2c6', '#e7ddc9'];
    return `<g transform="rotate(${r2(rot)} ${r2(x)} ${r2(y)})"><ellipse cx="${r2(x + .5)}" cy="${r2(y + 1)}" rx="${rx}" ry="${ry}" fill="${INK}" opacity=".16"/><ellipse cx="${r2(x)}" cy="${r2(y)}" rx="${rx}" ry="${ry}" fill="${fills[tone % 4]}" stroke="#9a7b5a" stroke-width=".9"/><ellipse cx="${r2(x - rx * .28)}" cy="${r2(y - ry * .34)}" rx="${r2(rx * .34)}" ry="${r2(ry * .26)}" fill="#fff" opacity=".75"/></g>`;
  }
  function fence(pts, o = {}) {
    const d = roundedPath(pts, 1.4);
    let s = stroke(d, '#3b2414', 6.4, `stroke-opacity=".22" transform="translate(1.1 1.9)" filter="url(#${o.blur})"`);
    s += stroke(d, OUT, 6.2);
    s += stroke(d, '#eec48a', 3.7);
    s += stroke(d, '#cf9658', 1.2, 'transform="translate(.45 .75)" stroke-opacity=".8"');
    s += stroke(d, '#fff5dd', 1.1, 'transform="translate(-.35 -.65)" stroke-opacity=".95"');
    return s;
  }
  function post(x, y, r = 3.5, flower = false) {
    if (flower) return `<circle cx="${x + .6}" cy="${y + 1.2}" r="${r + .6}" fill="#3b2414" opacity=".2"/>` + A.flower(x, y, r + 1.2, { petal: '#fffaf0', center: C.coin, sw: .8 });
    return `<circle cx="${x + .6}" cy="${y + 1.1}" r="${r}" fill="#3b2414" opacity=".2"/><circle cx="${x}" cy="${y}" r="${r}" fill="#f7dcae" stroke="${OUT}" stroke-width="1.1"/><circle cx="${x}" cy="${y}" r="${r2(r * .5)}" fill="#e8b878" opacity=".7"/><circle cx="${r2(x - r * .34)}" cy="${r2(y - r * .36)}" r="${r2(r * .3)}" fill="#fff" opacity=".85"/>`;
  }

  // PIN-ART-01 · playfield base 284×289 (opaque) at FIELD (94,55)
  function field() {
    const id = k => uid('pf' + k);
    const lawnStripes = id('ls'), lawnClip = id('lc'), laneClip = id('lnc'), bl = id('bl'), bl2 = id('bl2'), bl3 = id('bl3'), gr = id('gr');
    const gSoil = id('so'), gWater = id('wa'), gMound = id('mo'), gLane = id('la'), gLaneSh = id('lsh'), gDrain = id('dr'), lanePat = id('lp');
    const lawnD = pathOf(LAWN) + 'Z', laneD = pathOf(LANE_POLY) + 'Z';
    let d = `<defs>
      <pattern id="${lawnStripes}" width="284" height="36" patternUnits="userSpaceOnUse" x="94" y="58"><rect width="284" height="36" fill="${LAWN_A}"/><rect y="18" width="284" height="18" fill="${LAWN_B}"/></pattern>
      <clipPath id="${lawnClip}"><path d="${lawnD}"/></clipPath><clipPath id="${laneClip}"><path d="${laneD}"/></clipPath>
      ${A.blurFilter(bl, .7)}${A.blurFilter(bl2, 2.2)}${A.blurFilter(bl3, 1.3)}${A.grainFilter(gr, { alpha: .08, seed: 12, tone: [.25, .35, .12] })}
      ${rad(gSoil, [[0, SOIL[0]], [.65, SOIL[1]], [1, SOIL[2]]], .42, .36, .7)}
      ${rad(gWater, [[0, WATER[0]], [.6, WATER[1]], [1, WATER[2]]], .4, .35, .75)}
      ${rad(gMound, [[0, '#dff1bf'], [.6, '#bfe09a'], [1, '#9fca78']], .38, .3, .8)}
      ${lin(gLane, [[0, '#d9a46a', .55], [.3, '#fff2d6', .0], [.7, '#fff2d6', .0], [1, '#b98049', .55]], 0, 0, 1, 0)}
      ${lin(gLaneSh, [[0, '#000', 0], [1, '#5a3418', .28]])}
      ${lin(gDrain, [[0, '#4a2e1c'], [.6, '#2f1d12'], [1, '#24160d']])}
      <pattern id="${lanePat}" width="31" height="12" patternUnits="userSpaceOnUse" x="343" y="104"><rect width="31" height="12" fill="#f3d6a4"/><rect y="6" width="31" height="6" fill="#efcf9a"/><path d="M0 11.5H31" stroke="#c4904f" stroke-opacity=".85" stroke-width="1"/><circle cx="5" cy="6" r=".75" fill="#a8743f" opacity=".7"/><circle cx="26" cy="6" r=".75" fill="#a8743f" opacity=".7"/></pattern>
    </defs>`;
    let s = '';
    // 1 · garden border outside the walls
    s += `<rect x="94" y="55" width="284" height="289" fill="${HEDGE}"/>`;
    {
      const rn = rng(31);
      for (let i = 0; i < 90; i++) {
        const x = 94 + rn() * 284, y = 55 + rn() * 289, r = 1.6 + rn() * 2.6;
        s += `<ellipse cx="${r2(x)}" cy="${r2(y)}" rx="${r2(r)}" ry="${r2(r * .7)}" fill="${rn() > .5 ? HEDGE_L : HEDGE_D}" opacity=".45"/>`;
      }
    }
    // 2 · mown lawn inside the walls
    s += `<path d="${lawnD}" fill="url(#${lawnStripes})"/>`;
    s += `<g clip-path="url(#${lawnClip})">`;
    s += `<path d="${lawnD}" fill="none" stroke="#86b062" stroke-opacity=".55" stroke-width="16" filter="url(#${bl2})"/>`;
    s += `<ellipse cx="200" cy="140" rx="120" ry="90" fill="#f4ffd8" opacity=".16" filter="url(#${bl2})"/>`;
    {
      const rn = rng(77);
      for (let i = 0; i < 70; i++) {
        const x = 104 + rn() * 236, y = 64 + rn() * 280;
        s += `<path d="M${r2(x - 1.2)} ${r2(y)}l1.2 -2.4l1.2 2.4" fill="none" stroke="#8fba67" stroke-opacity=".55" stroke-width=".8" stroke-linecap="round" stroke-linejoin="round"/>`;
      }
    }
    s += `<path d="${lawnD}" fill="#000" filter="url(#${gr})"/>`;
    // 3 · stream and pond (left), under the bridge
    const streamD = spline(STREAM);
    s += stroke(streamD, '#8cb873', 11.5);
    s += stroke(streamD, '#5d8792', 8.4);
    s += stroke(streamD, WATER[1], 6.2);
    s += stroke(streamD, '#fff', 1.1, 'stroke-opacity=".7" stroke-dasharray="2.6 6.4"');
    s += `<ellipse cx="${POND.cx + 1}" cy="${POND.cy + 1.4}" rx="${POND.rx + 3.4}" ry="${POND.ry + 3.2}" fill="#8cb873"/>`;
    s += `<ellipse cx="${POND.cx}" cy="${POND.cy}" rx="${POND.rx + 1.2}" ry="${POND.ry + 1.2}" fill="#5d8792"/>`;
    s += `<ellipse cx="${POND.cx}" cy="${POND.cy}" rx="${POND.rx}" ry="${POND.ry}" fill="url(#${gWater})"/>`;
    s += stroke(streamD, WATER[1], 6.2, `clip-path="url(#${lawnClip})" stroke-dasharray="0 52 40"`);
    s += `<ellipse cx="${POND.cx - 6}" cy="${POND.cy - 5}" rx="6.4" ry="1.8" fill="#fff" opacity=".6"/>`;
    s += `<path d="M${POND.cx + 1} ${POND.cy + 6}q4 -1.6 8 0M${POND.cx - 9} ${POND.cy + 2}q3 -1.2 6 0" fill="none" stroke="#fff" stroke-opacity=".55" stroke-width=".9" stroke-linecap="round"/>`;
    // ripples where the water wheel dips in
    s += `<ellipse cx="${L.WATER[0]}" cy="${L.WATER[1] + 9}" rx="15.5" ry="4.6" fill="none" stroke="#fff" stroke-opacity=".45" stroke-width=".9"/>`;
    // lily pad
    s += `<path d="M141 179.6a4.2 3.4 0 1 0 4.1 -1.2L141 179.6Z" fill="#9fcf73" stroke="${GREEN_LINE}" stroke-width=".8"/>` + A.flower(140.6, 178.4, 2, { petal: '#ffd6cf', center: C.coin, sw: .4 });
    // 4 · round stone flower bed
    s += `<ellipse cx="${BED.cx + 2.4}" cy="${BED.cy + 3.6}" rx="${BED.rx + 4}" ry="${BED.ry + 4}" fill="#4a7a35" opacity=".2" filter="url(#${bl3})"/>`;
    s += `<ellipse cx="${BED.cx}" cy="${BED.cy}" rx="${BED.rx}" ry="${BED.ry}" fill="url(#${gSoil})"/>`;
    for (const [k, a] of [[.82, .45], [.62, .4], [.42, .35]]) {
      s += `<path d="M${r2(BED.cx - BED.rx * k)} ${r2(BED.cy + 2)}A${r2(BED.rx * k)} ${r2(BED.ry * k)} 0 0 1 ${r2(BED.cx + BED.rx * k)} ${r2(BED.cy + 2)}" fill="none" stroke="#c48d5a" stroke-opacity="${a}" stroke-width="1"/>`;
      s += `<path d="M${r2(BED.cx - BED.rx * k)} ${r2(BED.cy + 1)}A${r2(BED.rx * k)} ${r2(BED.ry * k)} 0 0 1 ${r2(BED.cx + BED.rx * k)} ${r2(BED.cy + 1)}" fill="none" stroke="#fbe3bf" stroke-opacity="${a * .8}" stroke-width=".8"/>`;
    }
    // soil sprouts and tiny blossoms (low contrast, clear of the bumpers)
    for (const [x, y, sc] of [[205, 166, .6], [241, 168, .6], [196, 203, .55], [250, 200, .55], [174, 172, .5], [272, 176, .5]]) s += A.sprout(x, y, sc, { sw: 1.1 });
    for (const [x, y, c] of [[222, 152, '#ffd6cf'], [186, 188, '#fffaf0'], [258, 186, '#e8dbf7'], [222, 216, '#fdeba8']]) s += A.flower(x, y, 2.2, { petal: c, center: C.coin, sw: .45 });
    // stone ring
    {
      const n = 34, rn = rng(5);
      for (let i = 0; i < n; i++) {
        const a = i / n * Math.PI * 2, x = BED.cx + Math.cos(a) * BED.rx, y = BED.cy + Math.sin(a) * BED.ry;
        const tang = Math.atan2(Math.cos(a) * BED.ry, -Math.sin(a) * BED.rx) * 180 / Math.PI;
        s += pebble(x, y, r2(5.4 + rn() * 1.2), r2(3.7 + rn() * .6), tang, i);
      }
    }
    // windmill post shadow + base under the rotor
    s += `<ellipse cx="${L.WIND[0] + 3}" cy="${L.WIND[1] + 5}" rx="15" ry="13" fill="#4a7a35" opacity=".2" filter="url(#${bl3})"/>`;
    s += `<circle cx="${L.WIND[0]}" cy="${L.WIND[1]}" r="5" fill="#e8b878" stroke="${OUT}" stroke-width="1"/>`;
    // 5 · burrow mound (right)
    {
      const m = MOUND, rn = rng(9);
      const d2 = polar(m.cx, m.cy, 72, (a) => m.r + Math.sin(a * 5 + 1) * 1.1 + (Math.sin(a) > 0 ? 1.5 : 0));
      s += `<path d="${d2}" fill="#4a7a35" opacity=".22" transform="translate(1.6 2.6)" filter="url(#${bl})"/>`;
      s += `<path d="${d2}" fill="url(#${gMound})" stroke="#6f9a4f" stroke-width="1.2"/>`;
      s += `<path d="M${m.cx - 12} ${m.cy - 11}Q${m.cx - 4} ${m.cy - 17} ${m.cx + 6} ${m.cy - 15}" fill="none" stroke="#fff" stroke-opacity=".55" stroke-width="1.6" stroke-linecap="round"/>`;
      s += A.grassTuft(m.cx + 15, m.cy + 15, .7) + A.grassTuft(m.cx - 16, m.cy + 13, .65) + A.grassTuft(m.cx + 13, m.cy - 12, .55);
      s += A.flower(m.cx + 13.5, m.cy + 4, 2.2, { petal: '#fffaf0', center: C.coin, sw: .45 }) + A.flower(m.cx - 14.5, m.cy - 6, 2, { petal: '#ffd6cf', center: C.coin, sw: .45 });
      void rn;
    }
    // 6 · stepping stones from the bed to the drain, and the little court around the drain
    [[223, 233, 6.6, 4.6, -8], [216.5, 248.5, 6, 4.3, 10], [224.5, 264, 6.6, 4.6, -6], [217.5, 279.5, 6, 4.2, 8], [223.5, 295, 6.2, 4.3, -4]].forEach(([x, y, rx, ry, rot], i) => { s += pebble(x, y, rx, ry, rot, i); });
    for (let i = 0; i < 7; i++) {
      const a = Math.PI + (i + .5) / 7 * Math.PI, x = 222 + Math.cos(a) * 34, y = 333 + Math.sin(a) * 17;
      s += pebble(x, y, 5, 3.4, a * 180 / Math.PI + 90, i + 1);
    }
    s += A.grassTuft(232, 241, .55) + A.grassTuft(211, 272, .5) + A.grassTuft(233, 289, .5);
    // lawn trinkets: clovers and blossoms in quiet corners
    s += A.clover(323, 178, 3.4) + A.clover(112, 232, 3) + A.clover(318, 92, 2.8) + A.clover(281, 250, 2.8);
    for (const [x, y, c] of [[330, 206, '#ffd6cf'], [127, 200, '#fffaf0'], [161, 236, '#fdeba8'], [286, 228, '#e8dbf7'], [140, 86, '#fffaf0'], [300, 80, '#ffd6cf']]) s += A.flower(x, y, 2.3, { petal: c, center: C.coin, sw: .45 });
    s += `</g>`;
    // 7 · crop trellis + planter box (CROP_SHELF 169,59,104,29)
    {
      const tc = uid('tc');
      s += `<defs><clipPath id="${tc}"><path d="${rr(171, 61.5, 100, 19, 3)}"/></clipPath></defs>`;
      s += `<path d="${rr(171, 61.5, 100, 19, 3)}" fill="#a3c987" opacity=".55"/>`;
      let lat = '';
      for (let x = 160; x < 290; x += 8) lat += `M${x} 58L${x + 26} 84M${x + 26} 58L${x} 84`;
      s += `<g clip-path="url(#${tc})"><path d="${lat}" stroke="#9c6b3e" stroke-width="2.6"/><path d="${lat}" stroke="#f6dfb4" stroke-width="1.3"/></g>`;
      s += `<path d="${rr(171, 61.5, 100, 19, 3)}" fill="none" stroke="${OUT}" stroke-width="1.2"/>`;
      s += `<path d="M172 63.6H270" stroke="#f6dfb4" stroke-width="1.8"/><path d="M172 63.6H270" stroke="${OUT}" stroke-opacity=".5" stroke-width=".6" transform="translate(0 1.2)"/>`;
      // vine with leaves and blossoms along the top bar
      s += stroke('M172 64.6C186 60.6 192 68.6 206 64.6S228 60.6 240 64.6S262 68.6 270 63.6', '#6f9a4f', 1.1);
      for (const [x, y, a] of [[180, 63, -40], [192, 66, 30], [212, 63, -30], [236, 64, 35], [256, 66, -25], [265, 64, 30]]) s += A.leaf(x, y, 4.6, a, { fill: C.leafLight, sw: .6, vein: false });
      for (const [x, y, c] of [[186, 63.6, '#ffd6cf'], [209, 66, '#fffaf0'], [232, 63, '#fdeba8'], [262, 64.6, '#e8dbf7']]) s += A.flower(x, y, 2.3, { petal: c, center: C.coin, sw: .45 });
      // planter box with soil (radishes stand in it: their bottoms sit at crop.y + 8)
      s += `<path d="${rr(169.5, 79.5, 103, 9.6, 3)}" fill="#3b2414" opacity=".25" transform="translate(.8 1.6)"/>`;
      s += `<path d="${rr(169.5, 79.5, 103, 9.6, 3)}" fill="#eec48a" stroke="${OUT}" stroke-width="1.2"/>`;
      s += `<path d="${rr(172, 81.2, 98, 5.8, 2)}" fill="#a5744b"/><path d="M174 82.4H268" stroke="#7a5030" stroke-opacity=".5" stroke-width=".8"/>`;
      const rn = rng(19); for (let i = 0; i < 16; i++) s += `<circle cx="${r2(174 + rn() * 94)}" cy="${r2(83.2 + rn() * 3)}" r=".55" fill="#d39b67"/>`;
      s += `<path d="M171.4 88H271" stroke="#c99257" stroke-width=".8" stroke-opacity=".8"/>`;
    }
    // 8 · launch lane: crosswise boardwalk, gauge, plunger well
    s += `<path d="${laneD}" fill="url(#${lanePat})"/>`;
    s += `<path d="${laneD}" fill="url(#${gLane})"/>`;
    s += `<g clip-path="url(#${laneClip})"><rect x="343" y="300" width="31" height="46" fill="url(#${gLaneSh})"/>` +
      `<ellipse cx="359" cy="338" rx="10" ry="9" fill="#5a3418" opacity=".18" filter="url(#${bl})"/>` +
      `<path d="M359 102L374 92" stroke="#3b2414" stroke-opacity=".25" stroke-width="5" filter="url(#${bl3})"/></g>`;
    {
      const [gx, gy, gw, gh] = CAB.GAUGE;
      s += `<path d="${rr(gx - .7, gy - .7, gw + 1.4, gh + 1.4, 2.4)}" fill="${OUT}"/>`;
      s += `<path d="${rr(gx, gy, gw, gh, 1.8)}" fill="#fff8e6"/>`;
      s += `<path d="M${r2(gx + .8)} ${gy + 1}V${gy + gh - 1}" stroke="#d6ba92" stroke-width=".8"/>`;
      for (let i = 0; i < 7; i++) {
        const y = r2(gy + 2.2 + i * 9.6);
        s += `<path d="M${r2(gx + 1)} ${y}H${r2(gx + (i % 3 ? 2.8 : 4.2))}" stroke="#8b6b4a" stroke-width=".8" stroke-linecap="round"/>`;
      }
      // precision band 0.55–0.71 (pointer y = 308 − 56·charge)
      const top = 308 - 56 * .71, bot = 308 - 56 * .55;
      s += `<rect x="${r2(gx + 3.2)}" y="${r2(top)}" width="1.9" height="${r2(bot - top)}" rx=".9" fill="#86b45f"/>`;
      s += `<path d="M${r2(gx + 2.9)} ${r2(top - 1.1)}H${r2(gx + 5.2)}M${r2(gx + 2.9)} ${r2(bot + 1.1)}H${r2(gx + 5.2)}" stroke="#5a7f40" stroke-width=".9" stroke-linecap="round"/>`;
    }
    // 9 · drain mouth (DRAIN 198,328,48,22; the shell paints the part below y 344)
    s += `<path d="${rr(195.6, 325.6, 52.8, 30, 10.5)}" fill="#3b2414" opacity=".22" transform="translate(.8 1.4)"/>`;
    s += `<path d="${rr(195.6, 325.6, 52.8, 30, 10.5)}" fill="#edc489" stroke="${OUT}" stroke-width="1.3"/>`;
    s += `<path d="M199 327.4H245" stroke="#fff5dd" stroke-width="1" stroke-linecap="round"/>`;
    s += `<path d="${rr(198, 328, 48, 26, 8)}" fill="url(#${gDrain})"/>`;
    s += `<path d="M202 331.6H242" stroke="#000" stroke-opacity=".3" stroke-width="2.4" stroke-linecap="round"/>`;
    s += A.grassTuft(193, 330, .55) + A.grassTuft(251, 330, .55);
    // 10 · garden border: bushes, veggie patches and blossoms outside the walls
    let deco = '';
    for (const [x, y, r] of [[97, 66, 9], [112, 58, 7], [136, 56, 5.5], [95, 88, 6], [292, 56, 5.5], [322, 59, 7], [349, 62, 9], [368, 70, 8], [366, 87, 6.4], [354, 84, 5]]) deco += bush(x, y, r);
    for (const [x, y, r] of [[97, 296, 7], [99, 337, 9], [125, 341, 7], [158, 341, 6], [349, 338, 7], [370, 337, 0], [316, 342, 7], [289, 343, 6]]) if (r) deco += bush(x, y, r);
    // veggie patches in the bottom corners
    for (const [x, y, rot] of [[121, 316, 48], [323, 316, -48]]) {
      deco += `<ellipse cx="${x}" cy="${y}" rx="15" ry="6.4" transform="rotate(${rot} ${x} ${y})" fill="#c9915e" stroke="#8a5d36" stroke-width="1"/>`;
      deco += `<ellipse cx="${x}" cy="${y}" rx="12.6" ry="4" transform="rotate(${rot} ${x} ${y})" fill="none" stroke="#e0ae79" stroke-width=".8" stroke-dasharray="2 2.4"/>`;
      const dx = Math.cos(rot * Math.PI / 180) * 7.5, dy = Math.sin(rot * Math.PI / 180) * 7.5;
      for (const k of [-1, 0, 1]) deco += A.sprout(x + dx * k, y + dy * k + 2, .5, { sw: 1.1 });
    }
    // narrow inlane strips get a few blossoms
    for (const [x, y, c] of [[112, 262, '#fffaf0'], [131, 284, '#ffd6cf'], [332, 262, '#fdeba8'], [313, 284, '#fffaf0'], [97, 180, '#ffd6cf'], [97, 230, '#fffaf0'], [376, 150, '#fdeba8'], [376, 260, '#ffd6cf']]) deco += A.flower(x, y, 2, { petal: c, center: C.coin, sw: .4 });
    s += deco;
    // 11 · low wooden fences exactly on WALLS (collision half-thickness 2.6 + outline)
    for (const w of L.WALLS) s += fence(w, { blur: bl });
    // one-way gate on WALLS[1] where the launch path crosses into the field
    {
      const [y0, y1] = ART.GATE, x0 = 344 - (y0 - 79) / 31, x1 = 344 - (y1 - 79) / 31;
      s += stroke(`M${r2(x0)} ${y0}L${r2(x1)} ${y1}`, OUT, 6.4);
      s += stroke(`M${r2(x0)} ${y0}L${r2(x1)} ${y1}`, '#fff3cf', 4);
      s += stroke(`M${r2(x0)} ${y0 + 3}L${r2(x1)} ${y1 - 3}`, '#e8b878', 1, 'stroke-dasharray="1.6 2.2"');
      s += `<circle cx="${r2(x0)}" cy="${y0}" r="2.3" fill="#d9a04d" stroke="${OUT}" stroke-width=".9"/><circle cx="${r2(x1)}" cy="${y1}" r="2.3" fill="#d9a04d" stroke="${OUT}" stroke-width=".9"/>`;
    }
    // posts
    const posts = [[101, 250], [101, 101], [157, 306], [343, 250], [344, 79], [359, 102], [374, 92], [374, 340], [343, 340], [108, 274], [148, 321], [336, 274], [297, 321], [289, 306], [101, 140], [101, 178], [101, 215], [343, 140], [343, 180], [343, 215], [374, 130], [374, 170], [374, 210], [374, 250], [374, 295], [343, 295], [200, 58], [238, 58], [129, 278], [315, 278]];
    for (const [x, y] of posts) s += post(x, y, 3.3);
    for (const [x, y] of [[121, 72], [164, 58], [274, 58], [317, 64]]) s += post(x, y, 3.3, true);
    const body = `<g transform="translate(-94 -55)">${s}</g>`;
    return svg(284, 289, d + body);
  }

  // PIN-ART-02 · flower bumpers 34×34 (centre 17,17, collision r 15)
  const BUMPERS = {
    apricot: { petal: ['#ffe3d4', '#f9b99b', '#ea8c6a'], core: ['#fff3c2', '#f8d26a'], dot: '#c9783f' },
    wisteria: { petal: ['#f4ebfd', '#d6c2f1', '#a98bd8'], core: ['#fff6cf', '#f7dc85'], dot: '#a0702f' },
    marigold: { petal: ['#fff0b8', '#fbcb5c', '#ee9a35'], core: ['#ffd9a0', '#f08a4b'], dot: '#a5502a' },
  };
  function bumper(kind, hit) {
    const c = 17, col = BUMPERS[kind], gp = uid('bp'), gc = uid('bc'), gr = uid('br'), bl = uid('bbl'), gl = uid('bgl');
    let s = `<defs>${rad(gp, [[0, hit ? '#fffaf0' : col.petal[0]], [.55, hit ? col.petal[0] : col.petal[1]], [1, hit ? col.petal[1] : col.petal[2]]], .5, .5, .55)}` +
      `${rad(gc, [[0, '#fffef6'], [.5, col.core[0]], [1, col.core[1]]], .4, .35, .7)}${lin(gr, [[0, '#fffdf6'], [1, hit ? '#fff1b8' : '#f1e3c6']])}${A.blurFilter(bl, .9)}` +
      `${rad(gl, [[0, '#fffbe0', .95], [.6, '#ffe89a', .55], [1, '#ffe89a', 0]])}</defs>`;
    s += `<circle cx="${c + .9}" cy="${c + 1.5}" r="15.4" fill="${INK}" opacity=".24" filter="url(#${bl})"/>`;
    // cream rubber ring at the collision radius
    s += `<circle cx="${c}" cy="${c}" r="15" fill="url(#${gr})" stroke="${OUT}" stroke-width="1.5"/>`;
    s += `<circle cx="${c}" cy="${c}" r="13.6" fill="none" stroke="#fff" stroke-opacity=".8" stroke-width=".9"/>`;
    s += `<circle cx="${c}" cy="${c}" r="12.1" fill="${hit ? '#fff3c4' : '#eadcc0'}" stroke="${OUT}" stroke-opacity=".55" stroke-width=".8"/>`;
    if (hit) s += `<circle cx="${c}" cy="${c}" r="12" fill="url(#${gl})"/>`;
    // petals
    const n = 8, pr = hit ? 4.3 : 3.8, pd = hit ? 7.3 : 6.7;
    let petals = '';
    for (let i = 0; i < n; i++) {
      const a = (i / n) * Math.PI * 2 - Math.PI / 2 + (hit ? .2 : 0);
      petals += `<ellipse cx="${r2(c + Math.cos(a) * pd)}" cy="${r2(c + Math.sin(a) * pd)}" rx="${pr}" ry="${r2(pr * .78)}" transform="rotate(${r2(a * 180 / Math.PI)} ${r2(c + Math.cos(a) * pd)} ${r2(c + Math.sin(a) * pd)})"/>`;
    }
    s += `<g fill="${OUT}" stroke="${OUT}" stroke-width="1.8">${petals}</g><g fill="url(#${gp})">${petals}</g>`;
    for (let i = 0; i < n; i++) {
      const a = (i / n) * Math.PI * 2 - Math.PI / 2 + (hit ? .2 : 0);
      s += `<path d="M${r2(c + Math.cos(a) * 4.6)} ${r2(c + Math.sin(a) * 4.6)}L${r2(c + Math.cos(a) * (pd + 1.4))} ${r2(c + Math.sin(a) * (pd + 1.4))}" stroke="#fff" stroke-opacity=".55" stroke-width=".8" stroke-linecap="round"/>`;
    }
    // centre
    s += `<circle cx="${c}" cy="${c}" r="${hit ? 4.6 : 4.2}" fill="url(#${gc})" stroke="${OUT}" stroke-width="1"/>`;
    for (let i = 0; i < 5; i++) { const a = i / 5 * Math.PI * 2 + .3; s += `<circle cx="${r2(c + Math.cos(a) * 2)}" cy="${r2(c + Math.sin(a) * 2)}" r=".55" fill="${col.dot}" opacity=".75"/>`; }
    s += `<circle cx="${c - 1.3}" cy="${c - 1.5}" r="1.2" fill="#fff" opacity=".9"/>`;
    // ring gloss
    s += `<path d="M${c - 12.4} ${c - 5}A13.6 13.6 0 0 1 ${c - 3.6} ${c - 13.2}" fill="none" stroke="#fff" stroke-width="1.6" stroke-linecap="round" opacity=".9"/>`;
    if (hit) s += A.sparkle(c + 10.6, c - 10.4, 3.2, '#fff', { stroke: OUT, sw: .55 }) + A.sparkle(c - 11.2, c + 9.6, 2.2, C.butter) + A.sparkle(c + 11.6, c + 9.2, 1.6, '#fff');
    return svg(34, 34, s);
  }

  // PIN-ART-03 · seed lamp 16×16 (centre 8,8) and glow 28×28
  function seedLamp(on) {
    const g = uid('sl'), gw = uid('sw');
    let s = `<defs>${rad(g, on ? [[0, '#ffffff'], [.4, '#fff1b0'], [1, '#f6c04d']] : [[0, '#fffdf6'], [.6, '#f1e7d2'], [1, '#d9c8a6']], .38, .32, .75)}${lin(gw, [[0, '#f7d8a2'], [1, '#cf9658']])}</defs>`;
    s += `<circle cx="8.5" cy="9" r="7.3" fill="${INK}" opacity=".2"/>`;
    s += `<circle cx="8" cy="8" r="7.2" fill="url(#${gw})" stroke="${OUT}" stroke-width="1.1"/>`;
    s += `<circle cx="8" cy="8" r="5.1" fill="url(#${g})" stroke="${OUT}" stroke-opacity=".7" stroke-width=".8"/>`;
    if (on) s += `<path d="M8 11.4V8.4" stroke="#6f9a4f" stroke-width="1.1" stroke-linecap="round"/>` + A.leaf(8, 8.6, 3.6, -150, { fill: '#9fcf73', line: '#5a7f40', sw: .5, vein: false }) + A.leaf(8, 8.6, 3.8, -30, { fill: '#b6dd8a', line: '#5a7f40', sw: .5, vein: false });
    else s += `<path d="M8 5.4C9.8 6.6 10 9.6 8 10.9C6 9.6 6.2 6.6 8 5.4Z" fill="#c9a477" stroke="#9a7b5a" stroke-width=".6"/><path d="M8 6.8V9.6" stroke="#a8875e" stroke-width=".5"/>`;
    s += `<ellipse cx="6.3" cy="5.7" rx="1.8" ry="1" transform="rotate(-35 6.3 5.7)" fill="#fff" opacity=".85"/>`;
    return svg(16, 16, s);
  }
  function seedGlow() {
    const g = uid('sg');
    return svg(28, 28, `<defs>${rad(g, [[0, '#fff6c8', .9], [.45, '#ffe08a', .55], [1, '#ffd36d', 0]])}</defs><circle cx="14" cy="14" r="14" fill="url(#${g})"/>`);
  }

  // PIN-ART-04 · radish target 16×24, anchor (8,16) = crop point; down = knocked over in the soil
  function radishShape(down) {
    const gb = uid('rb');
    let s = `<defs>${lin(gb, [[0, '#ea6470'], [.5, '#f28f98'], [.82, '#fbd0d3'], [1, '#fff4f1']])}</defs>`;
    // round bulb (red top, white tip), thin root tail, tall upright leaves
    const leaves = A.leaf(0, -5, 7.4, -116, { fill: '#a6d47a', line: OUT, sw: .8, vein: false }) + A.leaf(0, -5, 7.2, -64, { fill: '#b8de8e', line: OUT, sw: .8, vein: false }) + A.leaf(0, -5, 9, -90, { fill: '#8cc463', line: OUT, sw: .8 });
    const bulb = `<path d="M0 -5.5C3.5 -5.5 5.7 -3.1 5.7 0C5.7 3 3.2 5 0 6.2C-3.2 5 -5.7 3 -5.7 0C-5.7 -3.1 -3.5 -5.5 0 -5.5Z" fill="url(#${gb})" stroke="${OUT}" stroke-width="1.1" stroke-linejoin="round"/>` +
      `<path d="M0 6.1Q.5 8.2 1.9 9" fill="none" stroke="${OUT}" stroke-width="1" stroke-linecap="round"/>` +
      `<path d="M3.9 1.4Q3.1 3.8 .4 4.8" fill="none" stroke="#fff" stroke-opacity=".7" stroke-width=".8" stroke-linecap="round"/>` +
      `<ellipse cx="-2.5" cy="-2.6" rx="1.8" ry="1.05" transform="rotate(-35 -2.5 -2.6)" fill="#fff" opacity=".9"/>`;
    if (!down) {
      s += `<ellipse cx="8.6" cy="22.4" rx="4.8" ry="1.3" fill="${INK}" opacity=".16"/>`;
      s += `<g transform="translate(8 15.4)">${leaves}${bulb}</g>`;
    } else {
      // knocked over: lying on its side in the soil, a little lower (code slides it 6 px)
      s += `<ellipse cx="8" cy="22.2" rx="7.4" ry="1.7" fill="${INK}" opacity=".18"/>`;
      s += `<g transform="translate(9.5 18.4) rotate(-64) scale(.74)">${leaves}${bulb}</g>`;
      s += `<path d="M1.6 22.6Q8 20.6 14.6 22.6" fill="none" stroke="#a5744b" stroke-width="1.1" stroke-linecap="round" opacity=".7"/>`;
      s += A.sparkle(13.6, 12.4, 1.8, '#fff', { stroke: OUT, sw: .4 });
    }
    return s;
  }
  function radish(down) { return svg(16, 24, radishShape(down)); }

  // PIN-ART-05 · windmill rotor 36×36 and water wheel 30×30 (exact centre, rotated by code)
  function windmill() {
    const c = 18, cols = [['#fde0c8', '#f6b68f'], ['#e4f3d8', '#a9d38a'], ['#fff3c7', '#f6d06a'], ['#efe4fb', '#c4a9e8']];
    let s = '';
    for (let i = 0; i < 4; i++) {
      const rot = i * 90 + 12;
      s += `<g transform="rotate(${rot} ${c} ${c})">` +
        `<path d="M${c} ${c}L${c - 2.4} ${c - 15.8}Q${c + 4.2} ${c - 17.6} ${c + 7.4} ${c - 10.4}Z" fill="${cols[i][0]}" stroke="${OUT}" stroke-width="1.15" stroke-linejoin="round"/>` +
        `<path d="M${c} ${c}L${c + 7.4} ${c - 10.4}L${c + 2.2} ${c - 9.2}Z" fill="${cols[i][1]}" stroke="${OUT}" stroke-width=".9" stroke-linejoin="round"/>` +
        `<path d="M${c - .6} ${c - 4}L${c - 1.6} ${c - 13.6}" stroke="#fff" stroke-opacity=".7" stroke-width=".9" stroke-linecap="round"/></g>`;
    }
    s += A.rivet(c, c, 3.6, { flower: true });
    return svg(36, 36, s);
  }
  function waterwheel() {
    const c = 15, g = uid('ww');
    let s = `<defs>${lin(g, [[0, '#f7d8a2'], [1, '#d29a5c']])}</defs>`;
    for (let i = 0; i < 8; i++) {
      s += `<g transform="rotate(${i * 45} ${c} ${c})"><path d="${rr(c - 2.2, c - 14.2, 4.4, 6.4, 1.4)}" fill="url(#${g})" stroke="${OUT}" stroke-width="1"/><path d="M${c - 1.1} ${c - 13}V${c - 9.4}" stroke="#fff3d6" stroke-opacity=".8" stroke-width=".7" stroke-linecap="round"/></g>`;
    }
    s += `<circle cx="${c}" cy="${c}" r="9.4" fill="none" stroke="${OUT}" stroke-width="3.6"/><circle cx="${c}" cy="${c}" r="9.4" fill="none" stroke="#e9bb7b" stroke-width="1.9"/>`;
    for (let i = 0; i < 4; i++) s += `<path d="M${c} ${c}L${c} ${c - 8.6}" transform="rotate(${i * 90 + 45} ${c} ${c})" stroke="${OUT}" stroke-width="2.6" stroke-linecap="round"/><path d="M${c} ${c}L${c} ${c - 8.6}" transform="rotate(${i * 90 + 45} ${c} ${c})" stroke="#f2cf96" stroke-width="1.2" stroke-linecap="round"/>`;
    s += `<circle cx="${c}" cy="${c}" r="9.4" fill="none" stroke="#fff3d6" stroke-opacity=".55" stroke-width=".6"/>`;
    s += A.rivet(c, c, 3.4, { flower: true });
    return svg(30, 30, s);
  }

  // PIN-ART-06 · burrow 32×28, hole centre (16,16) = CAVE
  function burrow(swallow) {
    const c = [16, 16], gh = uid('bh'), gl = uid('bgl');
    let s = `<defs>${rad(gh, [[0, '#24160d'], [.7, '#3a2416'], [1, '#5a3a24']], .5, .62, .6)}${rad(gl, [[0, '#fff3b8', .9], [1, '#fff3b8', 0]])}</defs>`;
    s += `<ellipse cx="${c[0] + .8}" cy="${c[1] + 1.4}" rx="10.6" ry="8.8" fill="${INK}" opacity=".22"/>`;
    s += `<ellipse cx="${c[0]}" cy="${c[1] + .6}" rx="10.4" ry="8.6" fill="#b98455" stroke="${OUT}" stroke-width="1.1"/>`;
    s += `<ellipse cx="${c[0]}" cy="${c[1]}" rx="8.6" ry="7" fill="url(#${gh})"/>`;
    s += `<path d="M${c[0] - 6.6} ${c[1] + 3.6}Q${c[0]} ${c[1] + 7.6} ${c[0] + 6.6} ${c[1] + 3.6}" fill="none" stroke="#c8935f" stroke-width="1.2" stroke-linecap="round" opacity=".8"/>`;
    // stone arch over the hole
    const stones = [[-11.8, 2.6, 3.6, 2.8, 70], [-10.6, -4.2, 3.8, 3, 40], [-5.6, -9, 4, 3, 15], [.4, -10.4, 4.2, 3.1, 0], [6.4, -8.8, 4, 3, -18], [10.8, -4, 3.8, 3, -42], [11.8, 2.8, 3.6, 2.8, -70]];
    stones.forEach(([dx, dy, rx, ry, rot], i) => { s += pebble(c[0] + dx, c[1] + dy, rx, ry, rot, i, true); });
    s += A.grassTuft(c[0] - 12.6, c[1] + 10.4, .45) + A.grassTuft(c[0] + 12.8, c[1] + 10.6, .45);
    if (swallow) {
      s += `<ellipse cx="${c[0]}" cy="${c[1] + .4}" rx="7.6" ry="6" fill="url(#${gl})" opacity=".35"/>`;
      for (const sx of [-1, 1]) s += `<ellipse cx="${c[0] + sx * 3}" cy="${c[1] + .6}" rx="1.9" ry="2.3" fill="#fff8e0"/><ellipse cx="${c[0] + sx * 3 + .2}" cy="${c[1] + 1}" rx="1.1" ry="1.5" fill="#3a2416"/><circle cx="${c[0] + sx * 3 + .7}" cy="${c[1] + .1}" r=".5" fill="#fff"/>`;
      s += `<ellipse cx="${c[0] - 5.6}" cy="${c[1] + 3.6}" rx="1.4" ry=".8" fill="${C.blush}" opacity=".7"/><ellipse cx="${c[0] + 5.6}" cy="${c[1] + 3.6}" rx="1.4" ry=".8" fill="${C.blush}" opacity=".7"/>`;
      s += A.sparkle(c[0] + 12.4, c[1] - 11.2, 2.4, C.butter, { stroke: OUT, sw: .5 }) + A.sparkle(c[0] - 13, c[1] - 9.6, 1.7, '#fff');
    }
    return svg(32, 28, s);
  }

  // PIN-ART-07 · bridge 206×132 at (109,87). layer: under (ramp feet, drawn below free balls)
  //   or over (raised arch + its shadow, drawn above free balls and below the riding ball).
  const BR = (() => {
    const pts = L.BRIDGE, cum = measure(pts), len = cum[cum.length - 1];
    return { pts, cum, len, S1: 16, S2: 13, rise: 32 };
  })();
  const bridgeH = s => Math.min(smooth(0, BR.rise, s), smooth(BR.len, BR.len - BR.rise * .9, s));
  function deckBand(points, o = {}) {
    const d = roundedPath(points, 3), cap = o.cap || 'butt';
    const st = (col, w, extra = '') => `<path d="${d}" fill="none" stroke="${col}" stroke-width="${w}" stroke-linecap="${cap}" stroke-linejoin="round" ${extra}/>`;
    let s = st(OUT, 15.2) + st('#f3d29b', 12.6);
    s += st('#c99257', 11.2, 'stroke-dasharray="1 3.4" stroke-opacity=".85"');
    s += st('#fff7e0', 4.4, 'stroke-opacity=".28"');
    return s;
  }
  function offsetLine(s0, s1, off, step = 1) {
    const out = [];
    for (let s = s0; s <= s1 + 1e-6; s += step) { const p = at(BR.pts, BR.cum, s); out.push([p.x - p.uy * off, p.y + p.ux * off]); }
    return out;
  }
  // Sockets for the 12 code-drawn bridge lights at bridge_point(i / 11); the two on the ramp
  // feet belong to the under layer, so a free ball rolling onto the ramp is never covered.
  function lightSockets(feet) {
    const B = L.BRIDGE, { cum, len, S1, S2 } = BR;
    let s = '';
    for (let i = 0; i < 12; i++) {
      const along = i / 11 * (B.length - 1), seg = Math.min(Math.floor(along), B.length - 2);
      const arc = cum[seg] + (along - seg) * (cum[seg + 1] - cum[seg]);
      if ((arc < S1 || arc > len - S2) !== feet) continue;
      const [x, y] = bridgePoint(i / 11);
      s += `<circle cx="${r2(x)}" cy="${r2(y)}" r="2.3" fill="#c99257" stroke="${OUT}" stroke-opacity=".6" stroke-width=".6"/><circle cx="${r2(x)}" cy="${r2(y)}" r="1.5" fill="#8a5a2e"/>`;
    }
    return s;
  }
  function bridge(layer) {
    const [bx, by] = ART.BRIDGE_BOX, bl = uid('bbl'), gs = uid('bgs');
    let s = `<defs>${A.blurFilter(bl, 1)}${lin(gs, [[0, '#b98049'], [1, '#9a6534']])}</defs>`;
    const { pts, cum, len, S1, S2 } = BR;
    if (layer === 'under') {
      for (const [a, b] of [[0, S1 + .6], [len - S2 - .6, len]]) {
        s += `<path d="${roundedPath(sub(pts, cum, a, b), 3)}" fill="none" stroke="${INK}" stroke-opacity=".18" stroke-width="15" stroke-linecap="butt" transform="translate(.8 1.4)" filter="url(#${bl})"/>`;
        s += deckBand(sub(pts, cum, a, b));
        for (const side of [-1, 1]) s += stroke(pathOf(offsetLine(a + (a ? 0 : 3), b - (a ? 3 : 0), side * 5.9)), '#a8723f', 1.4, 'stroke-linecap="butt"');
      }
      // flared ramp lips at the mouth (BRIDGE_MOUTH 120,211) and the exit (307,133)
      for (const [end, prev] of [[pts[0], pts[1]], [pts[pts.length - 1], pts[pts.length - 2]]]) {
        const dx = end[0] - prev[0], dy = end[1] - prev[1], l = Math.hypot(dx, dy), ux = dx / l, uy = dy / l, nx = -uy, ny = ux;
        const c0 = [end[0] + ux * 1.4, end[1] + uy * 1.4];
        const a = [c0[0] + nx * 10, c0[1] + ny * 10], b = [c0[0] - nx * 10, c0[1] - ny * 10];
        s += stroke(`M${P(a)}L${P(b)}`, INK, 6.4, `stroke-opacity=".2" transform="translate(.8 1.4)"`);
        s += stroke(`M${P(a)}L${P(b)}`, OUT, 6.2) + stroke(`M${P(a)}L${P(b)}`, '#fbe3b8', 3.8);
        s += stroke(`M${P([a[0] - ux * .5, a[1] - uy * .5])}L${P([b[0] - ux * .5, b[1] - uy * .5])}`, '#fff', .9, 'stroke-opacity=".9"');
        for (const q of [a, b]) s += pebble(q[0] + ux * 1.2 + (q === a ? nx : -nx) * 2.6, q[1] + uy * 1.2 + (q === a ? ny : -ny) * 2.6, 2.8, 2.2, 0, q === a ? 0 : 2);
      }
      s += lightSockets(true);
    } else {
      const a = S1, b = len - S2;
      // ground shadow of the raised arch (darkens a free ball passing underneath)
      const sh = [];
      for (let k = a; k <= b + 1e-6; k += 1) { const p = at(pts, cum, k), h = bridgeH(k); sh.push([p.x + 3 * h, p.y + 7.6 * h]); }
      s += `<path d="${pathOf(sh)}" fill="none" stroke="${INK}" stroke-opacity=".22" stroke-width="13" stroke-linecap="round" stroke-linejoin="round" filter="url(#${bl})"/>`;
      // side face (deck thickness) grows with height
      const side = [];
      for (let k = a; k <= b + 1e-6; k += 1) { const p = at(pts, cum, k), h = bridgeH(k); side.push([p.x, p.y + 2.8 * h]); }
      s += `<path d="${pathOf(side)}" fill="none" stroke="${OUT}" stroke-width="15.2" stroke-linejoin="round"/><path d="${pathOf(side)}" fill="none" stroke="url(#${gs})" stroke-width="12.4" stroke-linejoin="round"/>`;
      // deck
      s += deckBand(sub(pts, cum, a, b));
      // rails with posts
      for (const sd of [-1, 1]) {
        s += stroke(pathOf(offsetLine(a, b, sd * 5.9)), '#a8723f', 1.4, 'stroke-linecap="butt"');
        s += stroke(pathOf(offsetLine(a, b, sd * 6.5)), '#fff3d6', .6, 'stroke-opacity=".7" stroke-linecap="butt"');
      }
      for (let k = a + 8, i = 0; k < b - 4; k += 21, i++) {
        const p = at(pts, cum, k);
        for (const sd of [-1, 1]) {
          const q = [p.x - p.uy * sd * 6.1, p.y + p.ux * sd * 6.1];
          s += `<circle cx="${r2(q[0] + .4)}" cy="${r2(q[1] + .8)}" r="2" fill="${INK}" opacity=".25"/><circle cx="${r2(q[0])}" cy="${r2(q[1])}" r="1.9" fill="${(i + (sd > 0)) % 2 ? '#ffd9cf' : '#fffaf0'}" stroke="${OUT}" stroke-width=".8"/><circle cx="${r2(q[0] - .5)}" cy="${r2(q[1] - .5)}" r=".55" fill="#fff"/>`;
        }
      }
      s += lightSockets(false);
      // bracket that carries SEEDS[1] (156,101): that lamp is drawn after this layer
      const [lx, ly] = L.SEEDS[1];
      s += `<path d="M${lx - 2.4} ${ly + 5.8}L${lx + 2.6} ${ly + 9.4}" stroke="${OUT}" stroke-width="4.6" stroke-linecap="round"/><path d="M${lx - 2.4} ${ly + 5.8}L${lx + 2.6} ${ly + 9.4}" stroke="#e9bb7b" stroke-width="2.4" stroke-linecap="round"/>`;
      s += `<circle cx="${lx + .6}" cy="${ly + 1.2}" r="9" fill="${INK}" opacity=".2" filter="url(#${bl})"/><circle cx="${lx}" cy="${ly}" r="8.8" fill="#f3d29b" stroke="${OUT}" stroke-width="1.2"/><circle cx="${lx}" cy="${ly}" r="7.6" fill="none" stroke="#fff3d6" stroke-opacity=".8" stroke-width=".8"/>`;
    }
    return svg(206, 132, `<g transform="translate(${-bx} ${-by})">${s}</g>`);
  }

  // PIN-ART-08 · leaf slingshots 48×58; side 0 / 1 are drawn from their own triangles (not mirrored)
  function sling(side, hit) {
    const [px, py] = ART.SLING_BOX[side], tri = L.SLINGS[side].slice(0, 3).map(p => [p[0] - px, p[1] - py]);
    const [a, b, c] = tri, g = uid('sgl'), bl = uid('sgb'), cl = uid('sgc');
    const triD = pathOf(tri) + 'Z';
    let s = `<defs>${lin(g, hit ? [[0, '#e6f7c8'], [.5, '#c4e79a'], [1, '#9fd06f']] : [[0, '#b4dc86'], [.5, '#92c565'], [1, '#6fa34a']], side ? 1 : 0, 0, side ? 0 : 1, 1)}${A.blurFilter(bl, .8)}<clipPath id="${cl}"><path d="${triD}"/></clipPath></defs>`;
    s += `<path d="${triD}" fill="${INK}" opacity=".22" stroke="${INK}" stroke-opacity=".22" stroke-width="5.2" stroke-linejoin="round" transform="translate(1.2 1.8)" filter="url(#${bl})"/>`;
    s += `<path d="${triD}" fill="${OUT}" stroke="${OUT}" stroke-width="6.2" stroke-linejoin="round"/>`;
    s += `<path d="${triD}" fill="url(#${g})" stroke="#d9efbb" stroke-opacity=".9" stroke-width="2.4" stroke-linejoin="round"/>`;
    // leaf veins: midrib from the outer corner toward the rubber edge
    const mid = [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2], m0 = [c[0] + (mid[0] - c[0]) * .12, c[1] + (mid[1] - c[1]) * .12], m1 = [c[0] + (mid[0] - c[0]) * .78, c[1] + (mid[1] - c[1]) * .78];
    let v = `M${P(m0)}L${P(m1)}`;
    for (const t of [.3, .5, .68]) {
      const q = [m0[0] + (m1[0] - m0[0]) * t, m0[1] + (m1[1] - m0[1]) * t];
      v += `M${P(q)}L${P([q[0] + (a[0] - q[0]) * .42, q[1] + (a[1] - q[1]) * .42])}M${P(q)}L${P([q[0] + (b[0] - q[0]) * .32, q[1] + (b[1] - q[1]) * .32])}`;
    }
    s += `<g clip-path="url(#${cl})">${stroke(v, '#4f7a37', 1, 'stroke-opacity=".55"')}${stroke(v, '#fff', .5, 'stroke-opacity=".5" transform="translate(-.4 -.4)"')}</g>`;
    // cream rubber band on the kicking edge (a→b)
    const band = `M${P(a)}L${P(b)}`;
    s += stroke(band, OUT, hit ? 6.8 : 6.2) + stroke(band, hit ? '#fff1b0' : '#fff8e8', hit ? 4.4 : 3.8);
    s += stroke(band, hit ? '#ffffff' : '#ffffff', 1.1, `stroke-opacity="${hit ? 1 : .85}" transform="translate(${side ? .6 : -.6} -.6)"`);
    for (const q of [a, b]) s += `<circle cx="${r2(q[0])}" cy="${r2(q[1])}" r="2.4" fill="#e9bb7b" stroke="${OUT}" stroke-width=".9"/><circle cx="${r2(q[0] - .5)}" cy="${r2(q[1] - .6)}" r=".6" fill="#fff"/>`;
    if (hit) {
      const nx = (b[1] - a[1]), ny = -(b[0] - a[0]), nl = Math.hypot(nx, ny), sgn = side ? -1 : 1;
      const m = [(a[0] + b[0]) / 2 + nx / nl * 5 * sgn, (a[1] + b[1]) / 2 + ny / nl * 5 * sgn];
      s += A.sparkle(m[0], m[1] - 6, 3, '#fff', { stroke: OUT, sw: .5 }) + A.sparkle(m[0] - 2 * sgn, m[1] + 9, 2, C.butter);
    }
    return svg(48, 58, s);
  }

  // PIN-ART-09 · carrot flipper 72×24, pivot (10,12), tip centre (65,12); right flipper = flip_h
  function flipper() {
    const g = uid('fc'), p = [10, 12], t = [65, 12], r0 = 6.6, r1 = 5.2;
    const top = [], bot = [];
    for (let i = 0; i <= 16; i++) { const k = i / 16, x = p[0] + (t[0] - p[0]) * k, r = r0 + (r1 - r0) * k; top.push([x, p[1] - r]); bot.push([x, p[1] + r]); }
    const d = `M${P(top[0])}` + top.slice(1).map(q => `L${P(q)}`).join('') + `A${r1} ${r1} 0 0 1 ${P(bot[16])}` + bot.slice(0, 16).reverse().map(q => `L${P(q)}`).join('') + `A${r0} ${r0} 0 0 1 ${P(top[0])}Z`;
    let s = `<defs>${lin(g, [[0, '#ffd2a3'], [.45, '#f6a463'], [1, '#e07f42']])}</defs>`;
    for (const [ex, ey, len, ang, f] of [[7, 10.6, 8.4, -142, '#9fcf73'], [7, 12, 8.6, 180, '#8cc463'], [7, 13.4, 8.4, 142, '#b6dd8a']]) s += A.leaf(ex, ey, len, ang, { fill: f, line: OUT, sw: .9 });
    s += `<path d="${d}" fill="url(#${g})" stroke="${OUT}" stroke-width="1.3" stroke-linejoin="round"/>`;
    s += `<path d="M14 7.6H58" stroke="#fff" stroke-opacity=".7" stroke-width="2" stroke-linecap="round"/>`;
    for (const x of [24, 34, 44, 53]) s += `<path d="M${x} ${r2(p[1] + 1.4)}q1.4 1.6 3 1.4" fill="none" stroke="#c4612d" stroke-opacity=".55" stroke-width=".9" stroke-linecap="round"/>`;
    s += `<path d="M18 16.4H56" stroke="#c4612d" stroke-opacity=".25" stroke-width="1.2" stroke-linecap="round"/>`;
    s += A.rivet(p[0], p[1], 3.4, { flower: true });
    return svg(72, 24, s);
  }

  // PIN-ART-10 · pearl ball 12×12 + shadow, plunger frames, lane arrow lamps
  function ball() { return svg(12, 12, A.ball(6, 6, 5.25, { light: '#ffffff', base: '#f2edf3', dark: '#bdb3cc' }, { shadow: false, sw: 1, line: '#6b5038', glossA: .95 })); }
  function ballShadow() {
    const g = uid('bs');
    return svg(14, 10, `<defs>${rad(g, [[0, '#1d2421', .55], [.6, '#1d2421', .3], [1, '#1d2421', 0]])}</defs><ellipse cx="7" cy="5" rx="7" ry="5" fill="url(#${g})"/>`);
  }
  function plunger(k) {
    const charge = [0, 1 / 3, 2 / 3, 1][k], ky = 7 + 8 * charge, g = uid('pk'), gs = uid('ps');
    let s = `<defs>${lin(g, [[0, '#fbe0b0'], [1, '#dba566']])}${lin(gs, [[0, '#f7d8a2'], [1, '#c98d52']])}</defs>`;
    // seat
    s += `<path d="${rr(1.6, 23.4, 14.8, 4.2, 2)}" fill="url(#${gs})" stroke="${OUT}" stroke-width="1"/>`;
    // spring coils between the knob and the seat
    const y0 = ky + 3.2, y1 = 23.6, n = 4;
    for (let i = n - 1; i >= 0; i--) {
      const y = y1 - (y1 - y0) * (i + .5) / n;
      s += `<ellipse cx="9" cy="${r2(y)}" rx="${r2(5.4 - charge * .5)}" ry="1.5" fill="none" stroke="${OUT}" stroke-width="2.4"/><ellipse cx="9" cy="${r2(y)}" rx="${r2(5.4 - charge * .5)}" ry="1.5" fill="none" stroke="#bfe3ea" stroke-width="1.1"/>`;
    }
    // knob
    s += `<circle cx="9.4" cy="${r2(ky + 1)}" r="6.4" fill="${INK}" opacity=".2"/>`;
    s += `<circle cx="9" cy="${r2(ky)}" r="6.2" fill="url(#${g})" stroke="${OUT}" stroke-width="1.2"/>`;
    s += `<circle cx="9" cy="${r2(ky)}" r="4.8" fill="none" stroke="#fff6de" stroke-opacity=".8" stroke-width=".8"/>`;
    s += A.flower(9, ky, 3.2, { petal: '#ffd9cf', center: C.coin, sw: .7 });
    return svg(18, 28, s);
  }
  function laneArrow(on) {
    const g = uid('la'), d = 'M6 1.2Q6.6 1.2 7.1 2L11 8.2Q11.4 9.1 10.4 9.1H1.6Q.6 9.1 1 8.2L4.9 2Q5.4 1.2 6 1.2Z';
    let s = `<defs>${lin(g, on ? [[0, '#fffbe0'], [.5, '#ffe27a'], [1, '#f5b843']] : [[0, '#fffaf0'], [1, '#e3d3b4']])}</defs>`;
    if (on) s += `<path d="${d}" fill="#ffe9a0" opacity=".55" transform="translate(6 5.5) scale(1.12) translate(-6 -5.2)"/>`;
    s += `<path d="${d}" fill="url(#${g})" stroke="${OUT}" stroke-width="1" stroke-linejoin="round"/>`;
    s += `<path d="M4.6 6.6L6 4.4" stroke="#fff" stroke-opacity=".9" stroke-width=".9" stroke-linecap="round"/>`;
    return svg(12, 10, s);
  }

  // ================================================================== export list
  // layer = Godot draw order, bottom to top:
  //   1 field · 2 shell · 3 floor sprites · 4 devices + flippers + plunger · 5 free balls
  //   6 bridge top (+ SEEDS[1] lamp, code bridge lights) · 7 balls riding the bridge
  //   8 HUD plates · 9 HUD details and controls · then the engine's own text
  const ASSETS = [];
  const add = (name, w, h, fn, data) => ASSETS.push({ name, w, h, svg: fn, data: data || {} });
  const MISSION_CN = ['播种', '灌溉', '开花', '丰收', '风车挑战', '轨道挑战'];
  // Stage A
  add('pin_cabinet_shell', 480, 400, shell, { id: 'PIN-UI-01', group: 'shell', place: '0,0', layer: '2', scales: '1,2,2.5', note: '机柜外壳：蜂蜜木、顶光倒角、花形铆钉、顶部仪表槽、两侧面板槽、底部按键台。FIELD(94,55,284,289) 圆角 8 的窗口透明，窗口内缘一圈半透明内阴影；底边 198–246 处接着台面的出球口。' });
  add('pin_backglass', 462, 44, backglass, { id: 'PIN-UI-02', group: 'backglass', place: '9,4', layer: '8', note: '一整条：奶油铭牌（左侧圆槽放嫩芽徽章）+ 得分 / 本局 / 倍率三个珐琅窗。本局窗已画 5 个球座 (342.6+11.2i, 36)；倍率窗已画灯座 (415,39)。' });
  add('pin_badge_sprout', 24, 24, badgeSprout, { id: 'PIN-UI-02', group: 'backglass', place: '18,13', anchor: '12,12', at: '30,25', layer: '9', note: '铭牌圆槽里的嫩芽徽章。' });
  add('pin_panel_left', 70, 290, panelLeft, { id: 'PIN-UI-03', group: 'panel', place: '9,56', layer: '8', note: '左面板「当前任务」：奖章底垫 (44,112)、y=212 分隔点线、任务列表凹槽（行 y=226+18.6i）。' });
  add('pin_panel_right', 86, 290, panelRight, { id: 'PIN-UI-03', group: 'panel', place: '386,56', layer: '8', note: '右面板「本局进度」：完成计数珐琅窗 (391,88,76,32)、y=146 / 196 分隔点线、状态灯座 (399,181)、提示凹槽 (390,232,78,62)、伙伴底圆 (429,320)。' });
  add('pin_cheer_frame', 42, 42, cheerFrame, { id: 'PIN-UI-03', group: 'panel', place: '408,299', anchor: '21,21', at: '429,320', layer: '9', note: '伙伴助威圆框，中心镂空（内半径 15.6）。伙伴头像（≤ 32×32）画在面板之上、本框之下。' });
  MEDALS.forEach((m, i) => add(`pin_medal_${m}`, 52, 52, () => medal(m), { id: 'PIN-UI-04', group: 'medal', mission: String(i), place: '18,87', anchor: '26,25', at: '44,112', layer: '9', note: `任务 ${i}「${MISSION_CN[i]}」奖章：绿珐琅 + 黄铜花边 + 奶油图形。` }));
  const keyMeta = (use, note, tool) => st => ({ id: 'PIN-UI-05', group: 'key', state: st, pad: '2,1,2,3', slice: tool ? '15,12,15,17' : '12,10,12,15', content: st === 'pressed' ? (tool ? '4,2,4,1' : '6,2,6,1') : (tool ? '4,0,4,3' : '6,0,6,3'), stretch: 'stretch', layer: '9', use, note });
  const ivory = keyMeta('左挡 A (12,358,84,26) · 右挡 D (101,358,84,26)', '象牙键帽，九宫格。pressed 时键面下沉 2 px、底唇变薄。');
  const gold = keyMeta('按住蓄力 (190,358,98,26)', '麦金蓄力键，九宫格；disabled 用于不能发球时。');
  const tool = keyMeta('最小化 (312,358) · 音量 (354,358) · 退出 (396,358)，均 36×26', '圆头功能键，与主键同材质；图标仍用游戏公共图标。', true);
  for (const st of ['normal', 'hover', 'pressed', 'disabled']) add(`pin_key_ivory_${st}`, 44, 30, () => key('ivory', st), ivory(st));
  for (const st of ['normal', 'hover', 'pressed', 'disabled']) add(`pin_key_gold_${st}`, 44, 30, () => key('gold', st), gold(st));
  for (const st of ['normal', 'hover', 'pressed', 'disabled']) add(`pin_key_tool_${st}`, 40, 30, () => key('tool', st), tool(st));
  for (const st of ['normal', 'hover', 'pressed']) add(`pin_grip_${st}`, 26, 26, () => grip(st), { id: 'PIN-UI-05', group: 'grip', state: st, place: '442,358', layer: '9', note: '右下角缩放手柄 GRIP_PAD (442,358,26,26)；与退出键相距 10 px。' });
  // Stage B
  add('pin_field', 284, 289, field, { id: 'PIN-ART-01', group: 'field', place: '94,55', layer: '1', scales: '1,2,2.5', note: '台面底图（不透明，无活动部件）。矮木栅栏的中心线压在 WALLS 上，栏宽 6.2（碰撞半厚 2.6）；发射道刻度 GAUGE (364.2,248,6,64) 与绿色精准带 268.2–277.2 按代码数值画。' });
  ['apricot', 'wisteria', 'marigold'].forEach((k, i) => [0, 1].forEach(f => add(`pin_bumper_${k}_${f}`, 34, 34, () => bumper(k, f === 1), { id: 'PIN-ART-02', group: 'bumper', frame: String(f), frames: '0 待机 · 1 命中开花', anchor: '17,17', at: L.FLOWERS[i].join(','), layer: '4', note: `FLOWERS[${i}] ${['杏桃花', '紫藤花', '金盏花'][i]}弹跳器；奶油橡胶圈外缘半径 15 = 碰撞半径。` })));
  [0, 1].forEach(f => add(`pin_seed_lamp_${f}`, 16, 16, () => seedLamp(f === 1), { id: 'PIN-ART-03', group: 'lamp', frame: String(f), frames: '0 灭 · 1 亮', anchor: '8,8', at: L.SEEDS.map(p => p.join(',')).join(' '), layer: '3 (SEEDS[1] 为 6)', note: '种灯。SEEDS[1] (156,101) 挂在木桥栏杆托架上，须画在 pin_bridge_over 之后；其余三盏在层 3。' }));
  add('pin_seed_glow', 28, 28, seedGlow, { id: 'PIN-ART-03', group: 'lamp', anchor: '14,14', at: L.SEEDS.map(p => p.join(',')).join(' '), layer: '同所属种灯，先画光晕再画灯', note: '亮灯光晕，只在亮灯时画，可用 add 混合。' });
  [0, 1].forEach(f => add(`pin_radish_${f}`, 16, 24, () => radish(f === 1), { id: 'PIN-ART-04', group: 'crop', frame: String(f), frames: '0 挂着 · 1 被打倒', anchor: '8,16', at: L.CROPS.map(p => p.join(',')).join(' '), layer: '3', note: '萝卜菜靶，锚点 (8,16) = 萝卜球心 = CROPS 点。代码倒下时下滑 6 px 并隐藏；如需过渡可先显示帧 1。' }));
  add('pin_windmill', 36, 36, windmill, { id: 'PIN-ART-05', group: 'rotor', anchor: '18,18', at: L.WIND.join(','), layer: '4', note: '风车叶轮，四片叶 90° 对称，正中心旋转（代码 wind_angle）；叶尖半径 17。' });
  add('pin_waterwheel', 30, 30, waterwheel, { id: 'PIN-ART-05', group: 'rotor', anchor: '15,15', at: L.WATER.join(','), layer: '4', note: '水车，八桨 45° 对称，正中心旋转（代码 water_angle）；桨尖半径 14.2（碰撞 12）。' });
  [0, 1].forEach(f => add(`pin_burrow_${f}`, 32, 28, () => burrow(f === 1), { id: 'PIN-ART-06', group: 'cave', frame: String(f), frames: '0 待机 · 1 吞球（洞里探出眼睛）', anchor: '16,16', at: L.CAVE.join(','), layer: '3', note: '兔子洞，洞口中心 = CAVE (290,205)。' }));
  add('pin_bridge_under', 206, 132, () => bridge('under'), { id: 'PIN-ART-07', group: 'bridge', place: ART.BRIDGE_BOX.slice(0, 2).join(','), layer: '3', note: '木拱桥贴地的两端坡道、入口 / 出口唇板（BRIDGE_MOUTH 120,211 · 出口 307,133）和两端的 2 个桥灯座（i=0、11），画在自由球之下。' });
  add('pin_bridge_over', 206, 132, () => bridge('over'), { id: 'PIN-ART-07', group: 'bridge', place: ART.BRIDGE_BOX.slice(0, 2).join(','), layer: '6', note: '架空桥身、桥影（会压暗桥下经过的球）、栏杆花钉、中间 10 个桥灯座 bridge_point(i/11)（i=1…10）、SEEDS[1] 托架。画在自由球之上、桥上球之下。' });
  [[0, 'left'], [1, 'right']].forEach(([side, nm]) => [0, 1].forEach(f => {
    const t = L.SLINGS[side].slice(0, 3), cx = (t[0][0] + t[1][0] + t[2][0]) / 3, cy = (t[0][1] + t[1][1] + t[2][1]) / 3, [px, py] = ART.SLING_BOX[side];
    add(`pin_sling_${nm}_${f}`, 48, 58, () => sling(side, f === 1), { id: 'PIN-ART-08', group: 'sling', frame: String(f), frames: '0 待机 · 1 弹击', place: `${px},${py}`, anchor: `${r2(cx - px)},${r2(cy - py)}`, at: `${r2(cx)},${r2(cy)}`, layer: '4', note: `叶片弹弓，奶油橡胶带压在踢击边 SLINGS[${side}][0]→[1]。右侧三角不是左侧的精确镜像（差 1–3 px），所以单独绘制，不要 flip。` });
  }));
  add('pin_flipper', 72, 24, flipper, { id: 'PIN-ART-09', group: 'flipper', pivot: '10,12', at: L.PIVOTS.map(p => p.join(',')).join(' '), layer: '4', note: '胡萝卜挡板，杆身半径 6.6→5.2，尖端圆心 (65,12)。左：offset=(-10,-12)、rotation=angle；右：flip_h=true、offset=(-62,-12)、rotation=-angle。' });
  add('pin_ball', 12, 12, ball, { id: 'PIN-ART-10', group: 'ball', anchor: '6,6', layer: '5 / 7', note: '珍珠弹珠，外缘半径 5.8 = RADIUS。' });
  add('pin_ball_shadow', 14, 10, ballShadow, { id: 'PIN-ART-10', group: 'ball', anchor: '7,5', layer: '5 / 7（在球之前画）', note: '弹珠影子：地面球放在球心 + (1.6,2.8)，桥上球放在 + (3,8.4)。' });
  for (let k = 0; k < 4; k++) add(`pin_plunger_${k}`, 18, 28, () => plunger(k), { id: 'PIN-ART-10', group: 'plunger', frame: String(k), frames: '0 / 33 / 66 / 100% 蓄力', anchor: '9,0', place: '350,322', at: L.SHOOTER.join(','), layer: '4', note: '发射杆：按钮中心 y = 322 + 7 + 8·charge（与 view.plunger() 一致），底座 y 345–350 压在机柜下框上。' });
  [0, 1].forEach(f => add(`pin_lane_arrow_${f}`, 12, 10, () => laneArrow(f === 1), { id: 'PIN-ART-10', group: 'lane', frame: String(f), frames: '0 灭 · 1 亮', anchor: '6,5', at: ART.ARROWS.map(p => p.join(',')).join(' '), layer: '3', note: '发射道三枚箭头灯（新增装饰），蓄力 ≥ 0.25 / 0.5 / 0.75 时由下往上点亮。' }));

  const api = { L, CAB, KEYS, ART, ASSETS, tip, bridgePoint, shell, backglass, badgeSprout, panelLeft, panelRight, cheerFrame, medal, MEDALS, key, grip, field, bumper, seedLamp, seedGlow, radish, windmill, waterwheel, burrow, bridge, sling, flipper, ball, ballShadow, plunger, laneArrow };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.Pinball = api;
})(typeof window !== 'undefined' ? window : globalThis);
