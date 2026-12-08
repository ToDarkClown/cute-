// 田园弹球（弹球消砖 play_ball）美术源：机柜外壳、草坪场地、读数槽、强化槽、砖块、挡板、弹球、掉落胶囊、保护网、种子弹与碎屑。
// 全部是 @1x 逻辑像素的 SVG 字符串；几何常量逐条对应 breakout_rules.gd / breakout_view.gd / breakout_cabinet.gd。
// 浏览器里挂在 window.BreakoutArt，依赖 src/art.js（window.Art）。
(function (root) {
  const A = root.Art, C = A.C, L = C.line;
  const r2 = v => Math.round(v * 100) / 100;
  const rr = A.rr, uid = A.uid;

  // ------------------------------------------------------------ geometry (from the game)
  const G = {
    FIELD: [22, 69, 436, 268],          // breakout_rules.gd FIELD
    BRICK: [46, 18], CELL: [52, 25], ORIGIN: [58, 91], COLS: 8, ROWS: 7,
    PADDLE_Y: 310, PADDLE_H: 10, HALF: 38, HALF_EASY: 46, WIDE: 1.56, NET_Y: 327, RADIUS: 6,
    COIN_PLATE: [364, 11, 92, 38],
    // proposed HUD / bottom-row layout (see README)
    SCORE_SLOT: [150, 11, 112, 38], LIVES_SLOT: [268, 11, 88, 38],
    TRAY: [149, 344, 118, 36], POWER_BAR: [152, 347, 112, 30], POWER_CELL: [28, 15],
    SERVE: [14, 348, 94, 28], HELP: [112, 348, 28, 28], TOOLBAR: [276, 350, 162, 24], GRIP: [446, 370, 24, 22],
  };

  // ------------------------------------------------------------ palettes
  // Power tints follow breakout_catalog.gd POWERS[*][3]; light/dark are pastel ramps around them.
  const P = {
    triple: { light: '#e8fcfa', base: '#a3e6e5', dark: '#5bb2b0' },
    storm: { light: '#e6f4ff', base: '#8ec9ff', dark: '#5791cc' },
    fire: { light: '#ffe2b8', base: '#ff9565', dark: '#d65e3d' },
    blast: { light: '#ffeedb', base: '#ffb885', dark: '#d9854f' },
    wide: { light: '#f0f9de', base: '#b9dc80', dark: '#7ea551' },
    slow: { light: '#e4f7fc', base: '#95d8ec', dark: '#559fba' },
    magnet: { light: '#ffe8f2', base: '#f7aaca', dark: '#cf6e98' },
    net: { light: '#e4fbef', base: '#95e4bb', dark: '#52aa7e' },
    gold: { light: '#fff7cf', base: '#ffdc6e', dark: '#cc9a2e' },
    rapid: { light: '#fcebfe', base: '#edb0f7', dark: '#b575c7' },
  };
  const POWERS = ['triple', 'storm', 'fire', 'blast', 'wide', 'slow', 'magnet', 'net', 'gold', 'rapid'];
  // F fruit families: (row + col) % 3, same order as breakout_art.gd FRUIT_COLORS
  const FRUIT = [
    { light: '#ffd0bb', base: '#f2856a', dark: '#c75a44', name: 'clay' },     // 0 陶土橙（柿子）
    { light: '#fff0c0', base: '#f7c15b', dark: '#cf8e2c', name: 'apricot' },  // 1 杏黄
    { light: '#ffe4de', base: '#f6a397', dark: '#d0736a', name: 'peach' },    // 2 蜜桃粉
  ];
  const CREAM_BALL = { light: '#fffef8', base: '#f8e8c6', dark: '#d6b27c' };

  // ------------------------------------------------------------ helpers
  function lg(stops, x1 = 0, y1 = 0, x2 = 0, y2 = 1) { const id = uid('bk'); return { def: A.lin(id, stops, x1, y1, x2, y2), url: `url(#${id})` }; }
  function rg(stops, cx = .5, cy = .5, r = .5, fx, fy) { const id = uid('bk'); return { def: A.rad(id, stops, cx, cy, r, fx, fy), url: `url(#${id})` }; }
  function clip(d) { const id = uid('bc'); return { def: `<clipPath id="${id}"><path d="${d}"/></clipPath>`, url: `url(#${id})` }; }
  function blur(sd) { const id = uid('bb'); return { def: A.blurFilter(id, sd), url: `url(#${id})` }; }
  const ramp = c => [[0, c.light], [.55, c.base], [1, c.dark]];
  const path = (d, fill, o = {}) => `<path d="${d}" fill="${fill}"${o.stroke ? ` stroke="${o.stroke}" stroke-width="${o.sw ?? 1}" stroke-linejoin="round" stroke-linecap="round"` : ''}${o.opacity != null ? ` opacity="${o.opacity}"` : ''}${o.extra ? ' ' + o.extra : ''}/>`;
  const line = (d, stroke, sw = 1, op = 1, extra = '') => `<path d="${d}" fill="none" stroke="${stroke}" stroke-width="${sw}" stroke-linecap="round" stroke-linejoin="round"${op !== 1 ? ` opacity="${op}"` : ''}${extra ? ' ' + extra : ''}/>`;
  const svg = (w, h, body) => A.svg(w, h, body, 'style="display:block;overflow:visible"');
  // drop shadow of any shape: same path nudged down-right, warm ink
  const shadowOf = (d, dx = 1, dy = 2.4, a = .17) => `<path d="${d}" transform="translate(${dx} ${dy})" fill="${C.ink}" opacity="${a}"/>`;

  // small glossy ball used inside icons
  function mball(cx, cy, r, c, sw = 1) {
    const g = rg([[0, c.light], [.6, c.base], [1, c.dark]], .4, .36, .72);
    return `<defs>${g.def}</defs><circle cx="${cx}" cy="${cy}" r="${r}" fill="${g.url}" stroke="${L}" stroke-width="${sw}"/>` +
      `<circle cx="${r2(cx - r * .34)}" cy="${r2(cy - r * .36)}" r="${r2(Math.max(.45, r * .3))}" fill="#fff" opacity=".92"/>`;
  }
  function spiral(cx, cy, rmax, turns = 1.6, n = 28) {
    let d = '';
    for (let i = 0; i <= n; i++) {
      const t = i / n, a = t * turns * Math.PI * 2 + Math.PI * .9, r = .35 + rmax * t;
      d += `${i ? 'L' : 'M'}${r2(cx + Math.cos(a) * r)} ${r2(cy + Math.sin(a) * r)}`;
    }
    return d;
  }
  // seed (pointy top) — used by rapid icon, bullets and cannons
  function seedPath(cx, top, w = 4.2, h = 8.3) {
    const k = w / 4.2, j = h / 8.3;
    return `M${r2(cx)} ${r2(top)}C${r2(cx + 2.1 * k)} ${r2(top + 2.2 * j)} ${r2(cx + 2.4 * k)} ${r2(top + 4.8 * j)} ${r2(cx + 2 * k)} ${r2(top + 6.5 * j)}C${r2(cx + 1.7 * k)} ${r2(top + 7.8 * j)} ${r2(cx + 1 * k)} ${r2(top + 8.3 * j)} ${r2(cx)} ${r2(top + 8.3 * j)}C${r2(cx - 1 * k)} ${r2(top + 8.3 * j)} ${r2(cx - 1.7 * k)} ${r2(top + 7.8 * j)} ${r2(cx - 2 * k)} ${r2(top + 6.5 * j)}C${r2(cx - 2.4 * k)} ${r2(top + 4.8 * j)} ${r2(cx - 2.1 * k)} ${r2(top + 2.2 * j)} ${r2(cx)} ${r2(top)}Z`;
  }
  function seed(cx, top, c, o = {}) {
    const w = o.w ?? 4.2, h = o.h ?? 8.3, g = lg([[0, c.light], [.5, c.base], [1, c.dark]], 0, 0, 1, 0);
    return `<defs>${g.def}</defs>${path(seedPath(cx, top, w, h), g.url, { stroke: L, sw: o.sw ?? 1 })}` +
      line(`M${r2(cx - w * .08)} ${r2(top + h * .24)}Q${r2(cx - w * .16)} ${r2(top + h * .55)} ${r2(cx)} ${r2(top + h * .84)}`, '#fffaf0', o.stripe ?? .8, .85);
  }

  // ------------------------------------------------------------ power icons (14 x 14 box)
  const ICON = {
    triple: () => mball(7, 4.4, 2.9, P.triple) + mball(3.9, 9.7, 2.9, P.triple) + mball(10.1, 9.7, 2.9, P.triple),
    storm: () => {
      const cl = `<circle cx="4.3" cy="5.5" r="2.5"/><circle cx="7.3" cy="3.9" r="3.1"/><circle cx="10.2" cy="5.6" r="2.4"/><rect x="2" y="4.8" width="10.6" height="3.3" rx="1.65"/>`;
      const g = lg([[0, '#ffffff'], [1, '#cfe4fb']]);
      return `<defs>${g.def}</defs><g fill="${L}" stroke="${L}" stroke-width="2" stroke-linejoin="round">${cl}</g><g fill="${g.url}">${cl}</g>` +
        `<ellipse cx="6.1" cy="3.4" rx="1.4" ry=".75" fill="#fff"/>` +
        mball(3.6, 11.6, 1.8, P.storm, .9) + mball(7.2, 12.1, 1.8, P.storm, .9) + mball(10.8, 11.6, 1.8, P.storm, .9);
    },
    fire: () => {
      const g = lg([[0, '#ffb37c'], [.55, '#ff8f5e'], [1, '#e6603e']]);
      const outer = 'M7 1C8.4 3.3 11.8 5.2 11.8 8.7C11.8 11.4 9.6 13.1 7 13.1C4.4 13.1 2.2 11.4 2.2 8.7C2.2 6.6 3.4 5.3 4.6 4.2C4.8 5.6 5.3 6.5 6.1 6.9C5.7 4.8 6.1 2.8 7 1Z';
      const inner = 'M7.2 6.7C8.3 8 9.5 9.1 9.5 10.6C9.5 11.9 8.4 12.6 7.1 12.6C5.8 12.6 4.6 11.9 4.6 10.7C4.6 9.6 5.5 8.7 6.3 8.4C6.4 9.2 6.8 9.6 7.2 9.7C7 8.6 7 7.6 7.2 6.7Z';
      return `<defs>${g.def}</defs>${path(outer, g.url, { stroke: L, sw: 1 })}${path(inner, '#ffe27a')}` +
        line('M4.2 9.6Q4.1 7.7 5.2 6.6', '#fff', .9, .8);
    },
    blast: () => {
      const pts = [];
      for (let i = 0; i < 16; i++) {
        const a = (-90 + i * 22.5) * Math.PI / 180, r = i % 2 ? 3.4 : (i % 4 === 0 ? 6.3 : 5.4);
        pts.push(`${r2(7 + Math.cos(a) * r)} ${r2(7.1 + Math.sin(a) * r)}`);
      }
      const g = rg([[0, '#fff3c4'], [.45, '#ffc99a'], [1, '#ea8f58']], .45, .42, .62);
      return `<defs>${g.def}</defs>${path('M' + pts.join('L') + 'Z', g.url, { stroke: L, sw: 1 })}` +
        `<circle cx="7" cy="7.1" r="2.2" fill="#fff1a8" stroke="#e4894c" stroke-width=".6"/><circle cx="6.3" cy="6.4" r=".7" fill="#fff"/>`;
    },
    wide: () => {
      const g = lg([[0, P.wide.light], [.5, P.wide.base], [1, P.wide.dark]]);
      // a long paddle bar with chunky arrows pushing outwards
      return `<defs>${g.def}</defs>` +
        `<rect x="3.6" y="5.2" width="6.8" height="5" rx="2.5" fill="${g.url}" stroke="${L}" stroke-width="1"/>` +
        path('M.6 7.7L3.3 4.4V11Z', P.wide.dark, { stroke: L, sw: .9 }) + path('M13.4 7.7L10.7 4.4V11Z', P.wide.dark, { stroke: L, sw: .9 }) +
        `<rect x="4.8" y="6.1" width="3.2" height="1.1" rx=".55" fill="#fff" opacity=".9"/>` +
        line('M3.4 12.6H10.6', P.wide.dark, 1.1, .55);
    },
    slow: () => {
      const sh = rg([[0, P.slow.light], [.55, P.slow.base], [1, P.slow.dark]], .4, .35, .7);
      const body = 'M1.4 12.8C.8 12.8 .6 12 .9 11.3C1.3 10.2 2.2 9.3 3.4 9.2C4.4 9.1 5.1 9.8 5.4 10.6H12.2C13.2 10.6 13.6 11.6 13.2 12.3C12.9 12.7 12.4 12.8 11.9 12.8Z';
      return `<defs>${sh.def}</defs>` + line('M2.5 9.7L1.7 6.5M3.9 9.5L4.3 6.3', L, .9) +
        `<circle cx="1.65" cy="6.15" r=".9" fill="${L}"/><circle cx="4.35" cy="5.95" r=".9" fill="${L}"/>` +
        path(body, '#fff1c6', { stroke: L, sw: 1 }) +
        `<circle cx="8.7" cy="7.3" r="4.1" fill="${sh.url}" stroke="${L}" stroke-width="1"/>` + line(spiral(8.8, 7.4, 2.9, 1.55), P.slow.dark, .85) +
        `<circle cx="7.3" cy="5.4" r=".8" fill="#fff" opacity=".9"/>`;
    },
    magnet: () => {
      const g = lg([[0, P.magnet.light], [.45, P.magnet.base], [1, P.magnet.dark]], 0, 0, 1, 0);
      const u = 'M2.2 1.9H5.7V7.5C5.7 8.5 6.3 9.2 7 9.2C7.7 9.2 8.3 8.5 8.3 7.5V1.9H11.8V7.5C11.8 10.6 9.7 12.9 7 12.9C4.3 12.9 2.2 10.6 2.2 7.5Z';
      return `<defs>${g.def}</defs>${path(u, g.url, { stroke: L, sw: 1 })}` +
        `<rect x="2.2" y="1.9" width="3.5" height="2.7" fill="#f6f2ec" stroke="${L}" stroke-width="1"/><rect x="8.3" y="1.9" width="3.5" height="2.7" fill="#f6f2ec" stroke="${L}" stroke-width="1"/>` +
        line('M3.6 6.1V7.9Q3.7 10 5.2 11.1', '#fff', .9, .8);
    },
    net: () => {
      const d = 'M7 1.1C8.8 2.2 10.6 2.6 12.4 2.6V6.8C12.4 9.9 10.2 12.1 7 13.2C3.8 12.1 1.6 9.9 1.6 6.8V2.6C3.4 2.6 5.2 2.2 7 1.1Z';
      const g = lg([[0, P.net.light], [.55, P.net.base], [1, P.net.dark]]), cp = clip(d);
      let mesh = '';
      for (let k = -14; k < 28; k += 3.1) mesh += `M${r2(k)} 0L${r2(k + 14)} 14M${r2(k + 14)} 0L${r2(k)} 14`;
      return `<defs>${g.def}${cp.def}</defs>${path(d, g.url)}<path d="${mesh}" clip-path="${cp.url}" stroke="#fffdf2" stroke-width=".75" opacity=".85" fill="none"/>` +
        path(d, 'none', { stroke: L, sw: 1 });
    },
    gold: () => mball(6.6, 7.7, 5, P.gold, 1) + A.sparkle(11.3, 2.9, 2.6, '#fffbe6', { stroke: '#b98a28', sw: .6 }),
    rapid: () => seed(4.3, 1.2, P.rapid, { sw: .9 }) + seed(9.7, 1.2, P.rapid, { sw: .9 }) +
      line('M4.3 10.9V12.9M9.7 10.9V12.9', P.rapid.dark, 1.3, .75),
  };
  function iconBody(kind) { return `<g>${ICON[kind]()}</g>`; }
  function icon(kind, size = 14) {
    return `<svg xmlns="http://www.w3.org/2000/svg" width="${size}" height="${size}" viewBox="0 0 14 14" style="display:block;overflow:visible">${iconBody(kind)}</svg>`;
  }
  // icon placed into a parent SVG: centre (cx, cy), drawn at size px
  const iconAt = (kind, cx, cy, size) => `<g transform="translate(${r2(cx - size / 2)} ${r2(cy - size / 2)}) scale(${r2(size / 14)})">${iconBody(kind)}</g>`;

  // ------------------------------------------------------------ falling capsules (body 28 x 14 in a 32 x 20 canvas)
  function capsule(kind) {
    const c = P[kind], cx = 16, cy = 9;
    const pod = 'M2.6 9C2.6 5.4 5.6 2 10 2H22C26.4 2 29.4 5.4 29.4 9C29.4 12.6 26.4 16 22 16H10C5.6 16 2.6 12.6 2.6 9Z';
    const g = lg([[0, c.light], [.5, c.base], [1, c.dark]]);
    const seedG = rg([[0, '#ffffff'], [.7, '#fffaf0'], [1, '#f1e2c2']], .42, .38, .65);
    let s = `<defs>${g.def}${seedG.def}</defs>`;
    s += `<ellipse cx="16.6" cy="17.4" rx="11.5" ry="1.7" fill="${C.ink}" opacity=".16"/>`;
    // little calyx leaf at the left tip and a tendril curl at the right tip
    s += A.leaf(4.2, 6.2, 5, -150, { fill: C.leafLight, sw: .8, vein: false });
    s += line('M29.2 8.2Q31.2 7.6 30.9 5.6Q30.6 4.3 29.5 4.7', C.leafDark, .9);
    s += path(pod, g.url, { stroke: L, sw: 1.3 });
    // pod seams running out of the seed
    s += line('M5.4 9.4Q7.2 10.6 9.4 10.5M26.6 9.4Q24.8 10.6 22.6 10.5', c.dark, .9, .7);
    s += A.gloss(5.6, 3.9, 5.6, 2, .7, -12) + A.gloss(21.4, 3.7, 5.6, 2, .55, 8);
    // the seed window carrying the icon
    s += `<circle cx="${cx}" cy="${cy}" r="6.7" fill="${seedG.url}" stroke="${L}" stroke-width="1.1"/>`;
    s += iconAt(kind, cx, cy, 11.4);
    return svg(32, 20, s);
  }

  // ------------------------------------------------------------ bricks (body 46 x 18 at (3,3) in a 52 x 26 canvas)
  const BX = 3, BY = 3, BW = 46, BH = 18;

  function fruit(x, y, r, c, i) {
    let s = A.ball(x, y, r, c, { shadow: false, sw: 1.2, glossA: .85 });
    s += line(`M${r2(x + .2)} ${r2(y - r + .8)}Q${r2(x + .5)} ${r2(y - r - .8)} ${r2(x + 1.4)} ${r2(y - r - 1.4)}`, '#7a4f2b', 1.1);
    s += A.leaf(x + .9, y - r - .5, 4.3, i % 2 ? -160 : -22, { fill: i === 1 ? C.leafMid : C.leafLight, sw: .75, vein: false });
    return s;
  }
  function brickF(fam) {
    const c = FRUIT[fam];
    const basket = rr(3.6, 11, 44.8, 10.2, 4.2), rim = rr(3, 9.6, 46, 3.6, 1.8);
    const g = lg([[0, '#f3d69e'], [.5, '#e1af69'], [1, '#c78c47']]), rg_ = lg([[0, '#fbe6bb'], [1, '#e9bf7c']]);
    const cp = clip(basket);
    let s = `<defs>${g.def}${rg_.def}${cp.def}</defs>`;
    s += shadowOf(rr(3.4, 9.6, 45.6, 11.6, 4.4), 1, 2.4, .18);
    [[14.4, 8.2], [26, 7.2], [37.6, 8.2]].forEach(([x, y], i) => { s += fruit(x, y, 5.6, c, i); });
    s += path(basket, g.url);
    // wicker weave
    let weave = '';
    for (let row = 0; row < 3; row++) {
      const y0 = 12.6 + row * 2.9;
      for (let x = 5 + (row % 2) * 2.2; x < 48; x += 4.4) weave += `M${r2(x)} ${r2(y0)}v1.9`;
    }
    s += `<g clip-path="${cp.url}">` + line('M3 15.4H49M3 18.3H49', '#a9733a', .8, .55) + line(weave, '#fff1cf', 1.1, .55) + `</g>`;
    s += path(basket, 'none', { stroke: L, sw: 1.4 });
    s += path(rim, rg_.url, { stroke: L, sw: 1.2 });
    s += line('M6 10.7H46', '#fff', .9, .7);
    return s;
  }

  function brickW(hp) {
    const box = rr(BX, BY, BW, BH, 3.4), inner = rr(6, 6, 40, 12, 1.4);
    const panel = lg([[0, '#dca467'], [1, '#c38646']]), frame = lg([[0, '#f8d9a3'], [.55, '#e9b977'], [1, '#d19756']]);
    const wf = uid('bw');
    const brace = 'M6 15.2L42.6 6H46V8.8L9.4 18H6Z';
    const cp = clip(inner);
    let s = `<defs>${panel.def}${frame.def}${cp.def}${A.woodFilter(wf, { seed: 11, alpha: .26, fx: .05, fy: .5 })}</defs>`;
    s += shadowOf(box, 1, 2.4, .18);
    let body = path(box, panel.url);
    body += `<g clip-path="${cp.url}">` + line('M6 12H46', '#a66d37', .9, .55) + line('M6 12.8H46', '#f3cf96', .7, .5) + `</g>`;
    body += `<path d="${box}${inner}" fill-rule="evenodd" fill="${frame.url}"/>`;
    body += `<g clip-path="${cp.url}">${path(brace, frame.url, { stroke: '#a66d37', sw: .8 })}</g>`;
    body += `<path d="${box}" fill="#000" filter="url(#${wf})"/>`;
    body += path(inner, 'none', { stroke: '#a66d37', sw: .9 });
    body += line('M6.2 4.4H45.8', '#fff', 1, .55);
    for (const [x, y] of [[4.6, 4.6], [47.4, 4.6], [4.6, 19.4], [47.4, 19.4]]) body += `<circle cx="${x}" cy="${y}" r=".95" fill="#7a4f2b"/><circle cx="${x - .3}" cy="${y - .3}" r=".35" fill="#fff1d0"/>`;
    if (hp >= 2) return s + body + path(box, 'none', { stroke: L, sw: 1.4 });
    // cracked: a corner bitten off, a split plank and splinters
    const m = uid('bm'), notch = 'M41.8 1.5L51 1.5L51 9.8L47.6 7.2L45.6 8.4L44.6 5.6Z';
    s += `<defs><mask id="${m}"><rect width="52" height="26" fill="#fff"/><path d="${notch}" fill="#000"/></mask></defs>`;
    s += `<g mask="url(#${m})">${body}${path(box, 'none', { stroke: L, sw: 1.4 })}</g>`;
    s += line('M41.9 3L44.6 5.6L45.6 8.4L47.6 7.2L49 8.2', L, 1.2);
    s += line('M30.6 3L29.2 7.4L32 10.2L29.4 14.4L31.2 17.8L30 21', L, 1.3) + line('M31.5 3.4L30.2 7.4L33 10.2L30.4 14.4', '#fff0cf', .6, .8);
    s += line('M29.2 7.4L25.6 8.6M31.2 17.8L34.4 18.8M32 10.2L35.4 9.4', L, .8, .75);
    return s;
  }

  function brickS(hp) {
    // a little dry-stone wall: two courses of chunky cobbles in grey mortar
    const d = rr(BX, BY, BW, BH, 4.6), cp = clip(d), gr = uid('bs');
    const g = lg([[0, '#f4f0e8'], [.45, '#d9d1c2'], [1, '#b0a693']]);
    const stones = [[3, 3, 21.6, 9.3], [24.6, 3, 24.4, 9.3], [3, 12.3, 13.4, 8.7], [16.4, 12.3, 17.8, 8.7], [34.2, 12.3, 14.8, 8.7]];
    let body = `<defs>${g.def}${cp.def}${A.grainFilter(gr, { freq: .8, alpha: .14, seed: 9 })}</defs>`;
    body += path(d, '#9d927f');
    body += `<g clip-path="${cp.url}">`;
    for (const [x, y, w, h] of stones) {
      const sd = rr(x + .75, y + .75, w - 1.5, h - 1.5, 3.2);
      body += path(sd, g.url) + `<path d="${sd}" fill="#000" filter="url(#${gr})"/>`;
      body += `<ellipse cx="${r2(x + w * .36)}" cy="${r2(y + 2.6)}" rx="${r2(w * .26)}" ry="1.05" fill="#fff" opacity=".6"/>`;
      body += line(`M${r2(x + 2.2)} ${r2(y + h - 1.4)}H${r2(x + w - 2.2)}`, '#958a76', .8, .45);
    }
    for (const [x, y, r] of [[9.8, 8.4, .6], [30.2, 7.6, .7], [42.6, 9, .55], [8.4, 17.6, .6], [27.4, 16.8, .7], [43.6, 18.2, .55]]) body += `<circle cx="${x}" cy="${y}" r="${r}" fill="#978b77" opacity=".75"/>`;
    if (hp <= 1) body += `<rect width="52" height="26" fill="${L}" opacity=".08"/>`;
    body += `</g>`;
    body += path(d, 'none', { stroke: L, sw: 1.4 });
    // moss cap and a tiny sprout
    body += path('M3.6 7.6C3.6 4.6 5.8 3 8.8 2.9C11.6 2.8 14.4 3.1 15.8 4.3C14.8 5.5 13 5.2 12 6.2C10.8 7.4 9 6.7 7.8 7.7C6.4 8.8 4.2 9 3.6 7.6Z', C.leafLight, { stroke: C.leafDark, sw: .75 });
    body += `<circle cx="6.8" cy="5.1" r=".7" fill="#eef7df"/><circle cx="10.4" cy="4.5" r=".55" fill="#eef7df"/>`;
    body += A.sprout(43.4, 3.6, .42, { sw: 1.2 });
    let s = shadowOf(d, 1, 2.4, .18);
    if (hp >= 3) return s + body;
    let cracks = line('M30.4 3.4L29 6.6L31.2 8.4L30 11.2', L, 1.15) + line('M31.2 3.6L29.9 6.6L32 8.4', '#fffaf0', .6, .75);
    if (hp === 1) {
      const m = uid('bm'), chip = 'M1 15.4L5.4 16.2L7.6 19.4L7 23L1 23Z';
      s += `<defs><mask id="${m}"><rect width="52" height="26" fill="#fff"/><path d="${chip}" fill="#000"/></mask></defs>`;
      body = `<g mask="url(#${m})">${body}</g>` + line('M3.1 15.8L5.4 16.2L7.6 19.4L7.4 21.2', L, 1.2);
      cracks += line('M40.8 21L39.4 17.8L41.6 15.4L40.2 12.6', L, 1.15) + line('M39.4 17.8L36.8 18.6', L, .85, .8);
      cracks += line('M12.4 3.2L13.6 6.4L11.8 8.8L12.8 11.8', L, 1.05) + line('M24.8 12.6L23.4 15.6L25.4 17.6L24.2 20.8', L, 1.05);
      cracks += `<circle cx="22.6" cy="22.6" r=".8" fill="#b3a998" stroke="${L}" stroke-width=".5"/><circle cx="46.2" cy="22.4" r=".6" fill="#b3a998" stroke="${L}" stroke-width=".45"/>`;
    }
    return s + body + cracks;
  }

  function brickX() {
    const body = 'M10.6 5.1C16 3.5 25 3.3 32.6 4.5C39.6 5.6 45.2 8.1 47.8 11.3C49.1 12.9 48.6 14.9 46.8 14.6C44.4 14.1 41.5 16.1 37.5 18.4C31.7 21.6 20.7 22 13.5 20.6C8.1 19.6 5.2 16.8 5.2 13C5.2 9.2 7.5 6.1 10.6 5.1Z';
    const g = lg([[0, '#ffa58c'], [.5, '#ee6450'], [1, '#b8382f']]);
    const cg = lg([[0, '#c8e39d'], [1, '#7ea551']]);
    const glow = rg([[0, '#fff6c8', .95], [.5, '#ffd36d', .6], [1, '#ffb15c', 0]]);
    let s = `<defs>${g.def}${cg.def}${glow.def}</defs>`;
    s += shadowOf(body, 1, 2.4, .18);
    s += path(body, g.url, { stroke: L, sw: 1.4 });
    s += line('M13.4 7.4Q22 5.4 33.4 6.4', '#fff', 1.7, .6) + `<circle cx="38" cy="7.6" r=".9" fill="#fff" opacity=".7"/>`;
    // little flame motif printed on the tail
    s += path('M40.6 9.6C41.8 10.8 42.6 11.8 42.4 13.1C42.2 14.3 41.2 14.9 40.2 14.8C39.1 14.7 38.4 13.9 38.5 12.9C38.6 12.1 39.2 11.6 39.7 11.5C39.7 12.1 39.9 12.5 40.3 12.6C40.1 11.6 40.1 10.6 40.6 9.6Z', '#ffd36d', { stroke: '#c9483a', sw: .6 });
    // face
    s += A.face(23, 12.6, .66, 'wow', { spread: 4.2, blushAlpha: .75, blushColor: '#ffc0a8' });
    // calyx cap
    const lobes = [];
    for (let i = 0; i < 10; i++) {
      const a = (180 + i * 36) * Math.PI / 180, r = i % 2 ? 2.2 : 4.7;
      lobes.push(`${r2(8.8 + Math.cos(a) * r)} ${r2(11.6 + Math.sin(a) * r * .95)}`);
    }
    s += path('M' + lobes.join('L') + 'Z', cg.url, { stroke: L, sw: 1.05 });
    s += `<circle cx="8.8" cy="11.6" r="1.4" fill="#a8c97f" stroke="${L}" stroke-width=".7"/>`;
    // fuse and spark
    s += line('M7.8 9.4C6.6 7.6 5.6 6.2 4.6 4.4', '#7a4f2b', 1.6) + line('M7.8 9.4C6.6 7.6 5.6 6.2 4.6 4.4', '#f3d39c', .8, .9, 'stroke-dasharray=".7 1.1"');
    s += `<circle cx="4.1" cy="3.6" r="3.6" fill="${glow.url}"/>` + A.sparkle(4.1, 3.6, 2.7, '#fff3a6', { stroke: '#e4834a', sw: .6 });
    return s;
  }

  function brickG(hp) {
    const d = rr(BX, 3.4, BW, 17.6, 6.4), cp = clip(d);
    const g = lg([[0, '#fff3bd'], [.45, '#f9d46e'], [1, '#dba43b']]), band = lg([[0, '#f6b0a6'], [1, '#d6645c']], 0, 0, 1, 0);
    let body = `<defs>${g.def}${band.def}${cp.def}</defs>` + path(d, g.url);
    body += `<g clip-path="${cp.url}">`;
    for (const y of [6.6, 9.4, 12.2, 15, 17.8]) {
      body += line(`M2 ${y}Q14 ${r2(y - .7)} 26 ${y}Q38 ${r2(y + .7)} 50 ${y}`, '#c38a26', .8, .5);
      body += line(`M2 ${r2(y + 1.2)}Q14 ${r2(y + .5)} 26 ${r2(y + 1.2)}Q38 ${r2(y + 1.9)} 50 ${r2(y + 1.2)}`, '#fff8d8', .7, .6);
    }
    body += `<rect x="3" y="3.4" width="46" height="6" fill="#fff" opacity=".22"/>`;
    if (hp <= 1) body += path('M24.2 2L26.6 7.4L24.6 11.6L27 16.4L25.4 23H29.4L31 16.4L28.6 11.6L30.6 7.4L28.4 2Z', '#a8742a', { opacity: .9 });
    body += `</g>`;
    body += path(d, 'none', { stroke: L, sw: 1.4 });
    // twine bands (the right one slips on the cracked bale)
    const bandL = `<g>${path(rr(13.2, 3.2, 3.6, 18, 1), band.url, { stroke: L, sw: .9 })}${line('M14.4 4.6V19.6', '#fff', .7, .5)}</g>`;
    const bandR = `<g${hp <= 1 ? ' transform="rotate(9 37 12)"' : ''}>${path(rr(35.2, 3.2, 3.6, 18, 1), band.url, { stroke: L, sw: .9 })}${line('M36.4 4.6V19.6', '#fff', .7, .5)}</g>`;
    body += bandL + bandR;
    // wheat ears poking out of both ends
    const ear = (x, y, dir) => {
      let e = line(`M${x} ${y}l${r2(dir * 3.2)} ${-2.2}`, '#b98232', .9);
      for (let i = 0; i < 3; i++) {
        const ex = x + dir * (1.4 + i * 1.1), ey = y - 1 - i * .75;
        e += `<ellipse cx="${r2(ex)}" cy="${r2(ey)}" rx="1.1" ry=".7" transform="rotate(${dir * -34} ${r2(ex)} ${r2(ey)})" fill="#ffe08a" stroke="${L}" stroke-width=".55"/>`;
      }
      return e;
    };
    body += ear(3.6, 8.8, -1) + ear(48.4, 8.8, 1);
    if (hp >= 2) {
      body += A.sparkle(8.8, 7.8, 3.3, '#fffdf0', { stroke: '#c38a26', sw: .6 }) + A.sparkle(44.2, 16.2, 1.9, '#fff', { stroke: '#c38a26', sw: .5 });
    } else {
      body += line('M24.8 4.2L22.6 2.4M27.6 5.6L30.2 3.8M25.6 19.6L23 21.4M28.4 18L31.4 19.6', '#e8b64a', 1, .9);
      body += line('M25 12.2L23 12.8M29.4 9.8L31.6 10.6', L, .7, .7);
      body += A.sparkle(8.8, 7.8, 2.1, '#fffdf0', { stroke: '#c38a26', sw: .5 });
    }
    return shadowOf(d, 1, 2.4, .18) + body;
  }

  function brickL() {
    const d = rr(BX, BY, BW, BH, 8);
    const g = lg([[0, '#f7f0ff'], [.5, '#dcc8f5'], [1, '#b195dc']]);
    let s = `<defs>${g.def}</defs>` + shadowOf(d, 1, 2.4, .18);
    s += path(d, g.url, { stroke: L, sw: 1.4 });
    s += path(rr(4.7, 4.7, 42.6, 14.6, 6.4), 'none', { stroke: '#fff', sw: 1, opacity: .6 });
    s += A.gloss(9, 5.6, 12, 2.2, .7, -4);
    // the lucky flower with a happy face
    let petals = '';
    for (let i = 0; i < 5; i++) {
      const a = (-90 + i * 72) * Math.PI / 180;
      petals += `<circle cx="${r2(26 + Math.cos(a) * 4.9)}" cy="${r2(12.3 + Math.sin(a) * 4.9)}" r="3.5"/>`;
    }
    s += `<g fill="${L}" stroke="${L}" stroke-width="1.8">${petals}</g><g fill="#fffaf6">${petals}</g>`;
    s += `<circle cx="26" cy="12.4" r="3.6" fill="#ffe7a0" stroke="${L}" stroke-width=".8"/>`;
    s += A.face(26, 12.2, .6, 'happy', { spread: 3.5, blushAlpha: .8 });
    for (const [x, y, r] of [[10.6, 8.8, 3.2], [15, 16.4, 1.7], [41.6, 15.2, 3], [37.6, 7.2, 1.6]]) s += A.sparkle(x, y, r, '#fff6c2', { stroke: '#7e62a6', sw: .6 });
    return s;
  }

  function brickIron() {
    const d = rr(BX, BY, BW, BH, 4), cp = clip(d), wf = uid('bi'), edge = '#4a2e1a';
    const g = lg([[0, '#a6764c'], [.5, '#80532f'], [1, '#5f3a1f']]), iron = lg([[0, '#c7c2bb'], [.5, '#958f87'], [1, '#6a645e']], 0, 0, 1, 0);
    const brass = lg([[0, '#fff0b8'], [.5, '#e0b75a'], [1, '#a77f2b']]);
    let s = `<defs>${g.def}${iron.def}${brass.def}${cp.def}${A.woodFilter(wf, { seed: 21, alpha: .34, fx: .04, fy: .55 })}</defs>`;
    s += shadowOf(d, 1, 2.4, .2);
    s += path(d, g.url) + `<path d="${d}" fill="#000" filter="url(#${wf})"/>`;
    s += `<g clip-path="${cp.url}">` + line('M2 12H50', edge, .9, .55) + line('M2 12.9H50', '#d8a874', .7, .35);
    for (const x of [9.6, 38.6]) s += path(rr(x, 1, 3.8, 24, .6), iron.url, { stroke: edge, sw: .9 }) + line(`M${r2(x + 1.1)} 3V21`, '#fff', .7, .45);
    s += `</g>`;
    s += line('M6 4.5H46', '#f4d2a2', .9, .5);
    s += path(d, 'none', { stroke: edge, sw: 1.4 });
    for (const x of [11.5, 40.5]) for (const y of [6.4, 17.6]) s += A.rivet(x, y, 1.35);
    // a small brass padlock: clearly unbreakable
    s += path('M23.7 10.8V9.4A2.3 2.3 0 0 1 28.3 9.4V10.8', 'none', { stroke: '#5d5852', sw: 1.6 }) + line('M23.7 10.8V9.4A2.3 2.3 0 0 1 28.3 9.4V10.8', '#d9d4cc', .6, .8);
    s += path(rr(22.1, 10.4, 7.8, 6.6, 1.6), brass.url, { stroke: edge, sw: .9 });
    s += `<circle cx="26" cy="13.1" r=".85" fill="${edge}"/><rect x="25.6" y="13.3" width=".8" height="2" rx=".3" fill="${edge}"/>` + A.gloss(22.9, 11.1, 3, 1, .7);
    return s;
  }

  function brick(type, v) {
    let s;
    if (type === 'F') s = brickF(v || 0);
    else if (type === 'W') s = brickW(v || 2);
    else if (type === 'S') s = brickS(v || 3);
    else if (type === 'X') s = brickX();
    else if (type === 'G') s = brickG(v || 2);
    else if (type === 'L') s = brickL();
    else s = brickIron();
    return svg(52, 26, s);
  }

  // ------------------------------------------------------------ paddle (3-slice, canvas 78 x 26, body x 1..77, top y 8 = PADDLE_Y)
  function paddleBody(mode = 'normal', w = 78) {
    const bw = w - 2, x0 = 1, y0 = 8, h = 14, x1 = x0 + bw;
    const body = rr(x0, y0, bw, h, 7);
    const wood = lg([[0, '#fbe2b0'], [.35, '#eebf7c'], [.75, '#d99c58'], [1, '#bf8044']]);
    const capC = mode === 'magnet' ? { a: '#fff0f6', b: '#f7aaca', c: '#c9668f' } : mode === 'rapid' ? { a: '#fdf0ff', b: '#e6a8f2', c: '#a96bbb' } : { a: '#fff4c8', b: '#e6c068', c: '#a7802c' };
    const cap = lg([[0, capC.a], [.5, capC.b], [1, capC.c]]);
    const cp = clip(body), capClip = clip(`M${x0} 0H${x0 + 14}V26H${x0}ZM${x1 - 14} 0H${x1}V26H${x1 - 14}Z`);
    let s = `<defs>${wood.def}${cap.def}${cp.def}${capClip.def}</defs>`;
    if (mode === 'magnet') {
      const gl = lg([[0, '#f7aaca', 0], [.55, '#f7aaca', .45], [1, '#ffd2e4', .9]]), bl = blur(1.3);
      s += `<defs>${gl.def}${bl.def}</defs><path d="${rr(x0 + 2, 1.2, bw - 4, 11, 5.5)}" fill="${gl.url}" filter="${bl.url}"/>`;
    }
    s += `<path d="${rr(x0 + 1, y0 + 2.6, bw, h, 7)}" fill="${C.ink}" opacity=".2"/>`;
    s += path(body, wood.url);
    s += `<g clip-path="${cp.url}">`;
    // stretch-safe middle: only horizontal bands
    s += `<rect x="0" y="${y0 + 1.6}" width="${w}" height="2.2" fill="#fff" opacity=".45"/>`;
    s += line(`M0 ${y0 + 6.4}H${w}M0 ${y0 + 9.6}H${w}`, '#b9783f', .8, .45) + line(`M0 ${y0 + 7.2}H${w}`, '#ffe7bd', .6, .5);
    s += `<rect x="0" y="${y0 + 11.2}" width="${w}" height="3" fill="#8a5330" opacity=".22"/>`;
    // caps
    s += `<g clip-path="${capClip.url}"><rect x="0" y="0" width="${w}" height="26" fill="${cap.url}"/>` +
      `<rect x="0" y="${y0 + 1.5}" width="${w}" height="2.6" fill="#fff" opacity=".55"/><rect x="0" y="${y0 + 11}" width="${w}" height="3" fill="${capC.c}" opacity=".35"/></g>`;
    s += `</g>`;
    s += line(`M${x0 + 14} ${y0 + .6}V${y0 + h - .6}M${x1 - 14} ${y0 + .6}V${y0 + h - .6}`, L, 1, .85);
    s += line(`M${x0 + 15.1} ${y0 + 1.6}V${y0 + h - 2}M${x1 - 12.9} ${y0 + 1.6}V${y0 + h - 2}`, '#fff3d6', .7, .7);
    s += path(body, 'none', { stroke: L, sw: 1.5 });
    // cap rivets (flower nails on brass, plain dots on coloured caps)
    for (const cx of [x0 + 7.6, x1 - 7.6]) {
      if (mode === 'normal') s += A.rivet(cx, y0 + 7.2, 2.5, { flower: true });
      else s += `<circle cx="${cx}" cy="${y0 + 7.2}" r="2" fill="#fff8fb" stroke="${L}" stroke-width=".8"/><circle cx="${cx - .6}" cy="${y0 + 6.5}" r=".7" fill="#fff"/>`;
    }
    if (mode === 'rapid') s += cannonAt(x0 + 8, y0 + 1) + cannonAt(x1 - 8, y0 + 1);
    return s;
  }
  // a tiny seed cannon standing on a cap; (x, base) = muzzle axis and mount line
  function cannonAt(x, base) {
    const tube = lg([[0, '#fbe5ff'], [.45, '#e8b2f3'], [1, '#a96bbb']], 0, 0, 1, 0);
    return `<g><defs>${tube.def}</defs>` +
      path(rr(x - 2.5, base - 7.4, 5, 8, 1.6), tube.url, { stroke: L, sw: 1 }) +
      path(rr(x - 3.1, base - 8.4, 6.2, 2.4, 1.2), '#c58ad4', { stroke: L, sw: .9 }) +
      `<ellipse cx="${x}" cy="${r2(base - 8.6)}" rx="1.3" ry=".9" fill="#fff6dc" stroke="${L}" stroke-width=".6"/>` +
      line(`M${r2(x - 1.3)} ${r2(base - 5.6)}V${r2(base - .8)}`, '#fff', .8, .7) + `</g>`;
  }
  function paddle(mode = 'normal', w = 78) { return svg(w, 26, paddleBody(mode, w)); }
  function cannon() { return svg(8, 10, cannonAt(4, 9.2)); }
  function inlay(kind) {
    let s = '';
    if (kind === 'leaf') {
      const g = lg([[0, '#fff3d6'], [1, '#efd3a0']]);
      s += `<defs>${g.def}</defs>` + path(rr(1.4, 1.6, 17.2, 7.4, 3.7), g.url, { stroke: '#a8703c', sw: .9 });
      s += line('M6.4 7.2Q9.6 6 10 3.4', C.leafDark, .9);
      s += A.leaf(10, 5.4, 5.4, -168, { fill: C.leafLight, sw: .75 }) + A.leaf(10, 5.4, 5.6, -14, { fill: C.leafMid, sw: .75 });
    } else if (kind === 'magnet') {
      const g = lg([[0, '#fff2f7'], [1, '#f6cfe0']]);
      s += `<defs>${g.def}</defs>` + path(rr(1.4, 1.6, 17.2, 7.4, 3.7), g.url, { stroke: '#c9668f', sw: .9 });
      s += `<g transform="translate(6 .6) scale(.62)">${iconBody('magnet')}</g>`;
    } else if (kind === 'face') {
      const g = lg([[0, '#fff6e2'], [1, '#f2d9ab']]);
      s += `<defs>${g.def}</defs>` + path(rr(1.4, 1.6, 17.2, 7.4, 3.7), g.url, { stroke: '#a8703c', sw: .9 });
      s += A.face(10, 4.6, .62, 'happy', { spread: 3.6, blushAlpha: .75 });
    }
    return svg(20, 10, s);
  }

  // ------------------------------------------------------------ balls (ball r = 6 at (9,9) in an 18 x 18 canvas)
  function ball(kind = 'normal') {
    const cx = 9, cy = 9, r = 6;
    let s = '', col = CREAM_BALL, sym = '';
    if (kind === 'fire') {
      col = { light: '#fff1b0', base: '#ffa063', dark: '#d65a3a' };
      const gl = rg([[0, '#ffd27a', .7], [1, '#ff9565', 0]]);
      s += `<defs>${gl.def}</defs><circle cx="9" cy="9" r="8.6" fill="${gl.url}"/>`;
      s += path('M4.6 6.4C4 4.4 4.8 2.8 6.2 1.6C6.4 3 7 3.8 7.8 4.2C7.8 2.6 8.6 1.2 10 .4C10 2 10.8 3.2 11.8 3.8C12.4 3 12.6 2.2 12.6 1.4C14.2 2.8 14.6 4.6 13.6 6.4Z', '#ffcf6a', { stroke: '#d65a3a', sw: .8 });
    } else if (kind === 'blast') {
      col = { light: '#fff0dc', base: '#ffb885', dark: '#d77e45' };
      s += line('M1.4 9H3.2M14.8 9H16.6M9 1.4V3.2M3.6 3.6L4.8 4.8M14.4 3.6L13.2 4.8M3.6 14.4L4.8 13.2M14.4 14.4L13.2 13.2', '#ffcc5c', 1.3, .95);
      sym = A.sparkle(9.6, 9.8, 3.4, '#fff4b0', { stroke: '#d77e45', sw: .6 });
    } else if (kind === 'gold') {
      col = { light: '#fff8d0', base: '#ffd860', dark: '#c4902a' };
      sym = `<circle cx="9" cy="9" r="3.4" fill="none" stroke="#f9e7a6" stroke-width=".8" opacity=".9"/>`;
    } else if (kind === 'slow') {
      col = { light: '#ecf9fd', base: '#9cdaee', dark: '#5a9fba' };
      sym = line(spiral(9.4, 9.6, 3.4, 1.5), '#4f8fa8', .85, .9);
    } else {
      // cream wooden ball: two faint growth rings
      sym = line('M5.6 11.6Q9 14 12.6 11.2', '#d9b37c', .7, .6) + line('M6.8 13.2Q9.2 14.6 11.6 13', '#d9b37c', .6, .45);
    }
    s += `<circle cx="${cx + 1}" cy="${cy + 1.6}" r="${r}" fill="${C.ink}" opacity=".2"/>`;
    s += A.ball(cx, cy, r, col, { shadow: false, sw: 1.25, symbol: sym, glossA: .9 });
    if (kind === 'normal') s += line('M11.9 4.2Q12.4 3.2 13.2 2.8', C.leafDark, .8) + A.leaf(12.9, 3, 4.4, -28, { fill: C.leafLight, sw: .7, vein: false });
    if (kind === 'gold') s += A.sparkle(14.6, 3.4, 2.6, '#fffdf2', { stroke: '#c4902a', sw: .55 });
    return svg(18, 18, s);
  }

  // ------------------------------------------------------------ vine net (436 x 10, rope centre y 5 = NET_Y)
  function net(hits = 2) {
    const W = 436, frayed = hits < 2;
    const rope = frayed ? '#e7d6b0' : '#f4e1b4', ropeLine = frayed ? '#9b7a55' : L;
    const breaks = frayed ? [[118, 126], [252, 259], [351, 357]] : [];
    const ok = x => !breaks.some(([a, b]) => x > a - 3 && x < b + 3);
    let s = '';
    // soft cream halo so the net reads on the lawn
    s += `<rect x="0" y="1.2" width="${W}" height="7.6" rx="3.8" fill="#fffbe6" opacity="${frayed ? .16 : .3}"/>`;
    // diamond mesh behind the rope
    let meshA = '', meshB = '';
    for (let x = 0; x <= W; x += 7.2) {
      if (!ok(x) || !ok(x + 7.2)) continue;
      meshA += `M${r2(x)} 1L${r2(x + 3.6)} 9L${r2(x + 7.2)} 1`;
      meshB += `M${r2(x)} 9L${r2(x + 3.6)} 1L${r2(x + 7.2)} 9`;
    }
    s += line(meshA + meshB, '#6e4f33', 1.9, frayed ? .3 : .42) + line(meshA + meshB, frayed ? '#f3e6c8' : '#fffaea', .9, frayed ? .75 : 1);
    // rope segments between breaks
    const segs = [];
    let start = 1;
    for (const [a, b] of breaks) { segs.push([start, a]); start = b; }
    segs.push([start, W - 1]);
    for (const [a, b] of segs) {
      let d = '';
      for (let x = a; x <= b + .01; x += 2) d += `${x === a ? 'M' : 'L'}${r2(x)} ${r2(5 + Math.sin(x / 9) * .45)}`;
      s += line(d, ropeLine, frayed ? 3.6 : 4.6, 1) + line(d, rope, frayed ? 2 : 2.8, 1);
      let tw = '';
      for (let x = a + 2; x < b - 1; x += 3.6) tw += `M${r2(x - .9)} ${r2(3.7 + Math.sin(x / 9) * .45)}L${r2(x + .9)} ${r2(6.3 + Math.sin(x / 9) * .45)}`;
      s += line(tw, frayed ? '#b69a72' : '#c39a5c', .75, .95);
    }
    for (const [a, b] of breaks) {
      s += line(`M${a} 5l2.6 -2M${a} 5l2.8 .2M${a} 5l2.4 2`, '#a98c64', .8, .95);
      s += line(`M${b} 5l-2.6 -2M${b} 5l-2.8 .1M${b} 5l-2.4 1.9`, '#a98c64', .8, .95);
    }
    // leaves and tiny flowers along the vine
    let i = 0;
    for (let x = 12; x < W - 8; x += 21, i++) {
      if (!ok(x)) continue;
      const up = i % 2 === 0, y = 5 + Math.sin(x / 9) * .45;
      const fill = frayed ? (i % 3 === 0 ? '#d9c47f' : '#bccf8f') : (i % 3 === 0 ? C.leafMid : C.leafLight);
      if (frayed && i % 3 === 1) continue;
      s += A.leaf(x, y, frayed ? 4.8 : 6, up ? -34 : 34, { fill, sw: .8, line: frayed ? '#7a6a4a' : L, vein: false });
      if (!frayed && i % 4 === 2) s += A.flower(x + 7, y, 2.7, { petal: '#fffcf4', center: C.coin, sw: .5 });
    }
    // knots at both ends
    for (const x of [2.4, W - 2.4]) s += `<circle cx="${x}" cy="5" r="2.4" fill="${rope}" stroke="${ropeLine}" stroke-width="1"/>`;
    return svg(W, 10, s);
  }

  // ------------------------------------------------------------ seed bullet (6 x 12, tip at y 0.6 = bolt position)
  function bullet() {
    let s = line('M3 9.4V11.4', P.rapid.base, 1.6, .7) + `<circle cx="3" cy="11.6" r=".5" fill="${P.rapid.dark}" opacity=".5"/>`;
    s += seed(3, .6, P.rapid, { w: 4.6, h: 8.4, sw: .9, stripe: .75 });
    return svg(6, 12, s);
  }

  // ------------------------------------------------------------ debris (24 x 24, four frames, centre 12,12)
  function debris(f) {
    const t = [0, .34, .67, 1][f];
    let s = '';
    const chipCols = ['#e8b26c', C.leafLight, '#f3e4c4', '#e8b26c', '#d6cfc0', C.leafMid];
    if (f === 0) {
      s += `<circle cx="12" cy="12" r="6.4" fill="#fffaf0" stroke="#e5cfa8" stroke-width="1.2" opacity=".95"/>`;
      s += A.sparkle(12, 12, 7.4, '#fff1a8', { stroke: '#e4a94c', sw: .7 });
    } else {
      s += `<circle cx="12" cy="12" r="${r2(6.6 + t * 4.4)}" fill="none" stroke="#fff6e2" stroke-width="${r2(2.2 - t * 1.4)}" opacity="${r2(.85 - t * .5)}"/>`;
    }
    const n = 6;
    for (let i = 0; i < n; i++) {
      const a = (i / n) * Math.PI * 2 + .35, dist = 3.6 + t * 7, size = 2.8 - t * 1.4;
      const x = 12 + Math.cos(a) * dist, y = 12 + Math.sin(a) * dist + t * t * 2.6;
      const op = f === 3 ? .55 : 1;
      if (i % 3 === 1) s += A.leaf(x - size, y, size * 2, (a * 180 / Math.PI) + 40, { fill: chipCols[i], sw: .6, vein: false }).replace('<g ', `<g opacity="${op}" `);
      else s += `<rect x="${r2(x - size / 2)}" y="${r2(y - size * .35)}" width="${r2(size)}" height="${r2(size * .7)}" rx="${r2(size * .25)}" transform="rotate(${r2(a * 57 + 20)} ${r2(x)} ${r2(y)})" fill="${chipCols[i]}" stroke="${L}" stroke-width=".6" opacity="${op}"/>`;
    }
    if (f === 1 || f === 2) {
      s += A.sparkle(12 + 7 * t + 2, 12 - 8 * t - 1, 2.4 - t, '#fffbe0', { stroke: '#e4a94c', sw: .45 });
      s += A.sparkle(12 - 8 * t - 1, 12 + 5 * t, 1.8 - t * .6, '#fff', { stroke: '#e4a94c', sw: .4 });
    }
    if (f === 3) s += A.sparkle(19, 5, 1.4, '#fffbe0', { stroke: '#e4a94c', sw: .4, opacity: .7 });
    return svg(24, 24, s);
  }

  // ------------------------------------------------------------ HUD pieces
  function paperSlotBody(x, y, w, h, r = 10) {
    const d = rr(x, y, w, h, r), cp = clip(d);
    const g = lg([[0, '#f2e1c1'], [.3, '#fcf3e2'], [1, '#fffaf0']]), sh = lg([[0, C.ink, .2], [1, C.ink, 0]]);
    const dots = uid('bd');
    let s = `<defs>${g.def}${sh.def}${cp.def}${A.dotsPattern(dots, 8, .55, '#c9a070', .35)}</defs>`;
    s += path(rr(x - 1.6, y - 1.6, w + 3.2, h + 3.2, r + 1.6), '#7d4a26', { opacity: .42 });
    s += path(rr(x - 1.4, y + 1.2, w + 2.8, h + 1.6, r + 1.4), '#ffe6b8', { opacity: .55 });
    s += path(d, g.url);
    s += `<g clip-path="${cp.url}"><rect x="${x}" y="${y}" width="${w}" height="${h}" fill="url(#${dots})"/><rect x="${x}" y="${y}" width="${w}" height="5.5" fill="${sh.url}"/></g>`;
    s += path(d, 'none', { stroke: '#8f5f36', sw: 1.2 });
    return s;
  }
  function coinPlateBody(x, y, w, h) {
    const rim = lg([[0, '#fff0b8'], [.45, '#e0b85c'], [1, '#9c7426']]), en = rg([[0, '#5a8068'], [.55, '#36553f'], [1, '#243a2d']], .32, .18, .9);
    const inner = rr(x + 2.6, y + 2.6, w - 5.2, h - 5.2, 6.6), cp = clip(inner), sh = lg([[0, '#000', .32], [1, '#000', 0]]);
    let s = `<defs>${rim.def}${en.def}${cp.def}${sh.def}</defs>`;
    s += path(rr(x, y + 2, w, h, 9), C.woodEdge, { opacity: .45 });
    s += path(rr(x, y, w, h, 9), rim.url, { stroke: L, sw: 1.2 });
    s += path(inner, en.url, { stroke: '#7a5e22', sw: .9 });
    s += `<g clip-path="${cp.url}"><rect x="${x}" y="${y}" width="${w}" height="6" fill="${sh.url}"/>` +
      `<path d="M${x + 5} ${y + 5.2}Q${x + w * .35} ${y + 3.6} ${x + w * .62} ${y + 4.6}" fill="none" stroke="#fff" stroke-width="1.4" stroke-linecap="round" opacity=".16"/></g>`;
    s += line(`M${x + 9} ${y + 1.3}H${x + w - 9}`, '#fff', .8, .65);
    return s;
  }
  function trayBody(x, y) {
    const w = 118, h = 36, d = rr(x + 1, y + 1, w - 2, h - 2, 10), cp = clip(d);
    const g = lg([[0, '#ead5b1'], [.35, '#f4e5ca'], [1, '#f9eedb']]), sh = lg([[0, C.ink, .22], [1, C.ink, 0]]);
    let s = `<defs>${g.def}${cp.def}${sh.def}</defs>`;
    s += path(rr(x - .6, y - .6, w + 1.2, h + 1.2, 11.2), '#7d4a26', { opacity: .42 });
    s += path(rr(x - .4, y + 2.2, w + .8, h - 1.4, 11), '#ffe6b8', { opacity: .55 });
    s += path(d, g.url);
    s += `<g clip-path="${cp.url}"><rect x="${x}" y="${y}" width="${w}" height="6" fill="${sh.url}"/></g>`;
    for (let r = 0; r < 2; r++) for (let c = 0; c < 4; c++) {
      const sx = x + 3.5 + c * 28, sy = y + 3.5 + r * 15;
      s += path(rr(sx, sy, 26, 13, 4.2), '#e6d2ae', { opacity: .9 });
      s += path(rr(sx, sy + 1.2, 26, 11.8, 4), '#efdfc2');
      s += line(`M${sx + 3} ${sy + 13}H${sx + 23}`, '#fffaf0', .9, .9);
    }
    s += path(d, 'none', { stroke: '#8f5f36', sw: 1.2 });
    return s;
  }
  function trayChip() {
    const g = lg([[0, '#ffffff'], [.6, '#fffaf0'], [1, '#f6e8cc']]);
    let s = `<defs>${g.def}</defs>` + path(rr(.5, .5, 26, 13, 4.2), g.url, { stroke: '#c6a67c', sw: 1 });
    s += A.gloss(3, 1.7, 9, 1.5, .9);
    s += path(rr(14.8, 11.3, 10.6, 1.9, .95), '#ead8b6');
    return svg(27, 14, s);
  }
  function life(on) {
    let s = '';
    if (on) s += A.heart(6, 6.7, 10.6, '#ef8c80', { stroke: L, sw: 1 });
    else s += A.heart(6, 6.7, 10.6, '#ead9bb', { stroke: '#c6a67c', sw: 1, gloss: false }) + A.heart(6, 7.3, 6.4, '#e2cfac', { gloss: false });
    return svg(12, 12, s);
  }
  function coin() {
    const g = rg([[0, '#fff6c8'], [.55, '#ffd36d'], [1, '#c99a2e']], .4, .35, .72);
    return svg(12, 12, `<defs>${g.def}</defs><circle cx="6" cy="6.2" r="5" fill="${g.url}" stroke="${L}" stroke-width="1"/>` +
      `<circle cx="6" cy="6.2" r="3.1" fill="none" stroke="#c99a2e" stroke-width=".8" opacity=".85"/>` + A.clover(6, 6.4, 1.6, { fill: '#f3c64e', line: '#b38423' }) +
      `<ellipse cx="4.2" cy="4.1" rx="1.4" ry=".8" transform="rotate(-35 4.2 4.1)" fill="#fff" opacity=".85"/>`);
  }

  // ------------------------------------------------------------ vines & carvings on the frame
  function vineCarving(stem, leaves, flowers = []) {
    let s = line(stem, '#8a5530', 1.7, .8) + line(stem, '#f7d7a4', .7, .5, 'transform="translate(.5 .7)"');
    for (const [x, y, len, ang, alt] of leaves) s += A.leaf(x, y, len, ang, { fill: alt ? C.leafMid : C.leafLight, sw: .8 });
    for (const [x, y, r] of flowers) s += A.flower(x, y, r, { petal: '#fffcf4', center: C.coin, sw: .55 });
    return s;
  }
  const mirrorX = (s, w = 480) => `<g transform="translate(${w} 0) scale(-1 1)">${s}</g>`;

  // ------------------------------------------------------------ playfield (436 x 268, opaque)
  function playfield() {
    const W = 436, H = 268;
    const base = lg([[0, '#cbe3ad'], [.5, '#bcd99d'], [1, '#abcd8c']]);
    const light = rg([[0, '#fffbe8', .3], [.6, '#fffbe8', .07], [1, '#fffbe8', 0]], .5, .4, .62);
    const vig = rg([[0, '#000', 0], [.72, '#000', 0], [1, '#3c5329', .18]], .5, .5, .75);
    const bedG = lg([[0, '#9fc27e'], [1, '#b0d191']]);
    const gr = uid('bg');
    let s = `<defs>${base.def}${light.def}${vig.def}${bedG.def}${A.grainFilter(gr, { freq: .95, alpha: .1, seed: 13, tone: [.3, .38, .18] })}</defs>`;
    s += `<rect width="${W}" height="${H}" fill="${base.url}"/>`;
    // mowing stripes on the brick columns (52 px, aligned to ORIGIN.x - FIELD.x - 26 = 10)
    for (let c = -1; c <= 8; c++) if (c % 2 === 0) s += `<rect x="${10 + 52 * c}" y="0" width="52" height="${H}" fill="#fff" opacity=".1"/>`;
    // the planted bed where the bricks live (rows 0..6 = y 13..183) with a quilted stitch
    s += path(rr(6, 6, 424, 186, 14), bedG.url, { opacity: .42 });
    s += path(rr(6, 6, 424, 186, 14), 'none', { stroke: '#86ad63', sw: 1.2, opacity: .45 });
    s += path(rr(10, 10, 416, 178, 11), 'none', { stroke: '#fffbe6', sw: 1.2, opacity: .55, extra: 'stroke-dasharray="5 4"' });
    // faint clover emblem in the open lawn and a few tufts and clovers near the edges
    s += `<g opacity=".16">${A.clover(218, 224, 15, { fill: '#fffbe6', line: '#86ad63' })}</g>`;
    for (const [x, y, k] of [[20, 262, .9], [64, 266, .7], [372, 266, .7], [416, 262, .9], [140, 267, .6], [298, 267, .6]]) s += `<g opacity=".4">${A.grassTuft(x, y, k, { color: '#9cc27a', color2: '#b5d68f', line: '#7fa25a' })}</g>`;
    for (const [x, y, r] of [[30, 214, 4.6], [404, 206, 4.2], [96, 236, 3.4], [342, 240, 3.6]]) s += `<g opacity=".28">${A.clover(x, y, r, { fill: '#e8f5d2', line: '#7fa25a' })}</g>`;
    for (const [x, y] of [[54, 202], [388, 228], [170, 250], [262, 206]]) s += `<g opacity=".5">${A.flower(x, y, 2.2, { petal: '#fffcf4', center: '#ffe39b', line: '#9cbf78', sw: .4 })}</g>`;
    s += `<rect width="${W}" height="${H}" fill="${light.url}"/>`;
    s += `<rect width="${W}" height="${H}" fill="${vig.url}"/>`;
    s += `<rect width="${W}" height="${H}" fill="#000" filter="url(#${gr})"/>`;
    return svg(W, H, s);
  }

  // ------------------------------------------------------------ cabinet frame (480 x 400, window over FIELD)
  function frame() {
    const W = 480, H = 400;
    const out = rr(5, 5, 470, 388, 16), win = rr(22, 69, 436, 268, 6), bev = rr(18, 65, 444, 276, 9);
    const wood = lg([[0, '#ecbd85'], [.18, '#e2ad72'], [.6, '#d39b5f'], [1, '#c0864d']]);
    const bevG = lg([[0, '#8a5530'], [.5, '#9c6539'], [1, '#b67c45']]);
    const brass = lg([[0, '#fff1b8'], [.5, '#e0b85c'], [1, '#a37a2a']]);
    const sh = lg([[0, C.ink, .3], [1, C.ink, 0]]), shL = lg([[0, C.ink, .16], [1, C.ink, 0]], 0, 0, 1, 0);
    const wf = uid('fw'), wf2 = uid('fw'), winClip = clip(win), body = clip(rr(7.5, 7.5, 465, 383, 13.5));
    let s = `<defs>${wood.def}${bevG.def}${brass.def}${sh.def}${shL.def}${winClip.def}${body.def}` +
      A.woodFilter(wf, { seed: 7, alpha: .24, fx: .007, fy: .2 }) + A.woodFilter(wf2, { seed: 3, alpha: .2, fx: .02, fy: .35 }) + `</defs>`;
    // thickness under the cabinet
    s += `<path d="${rr(5, 8.5, 470, 388, 16)}${win}" fill-rule="evenodd" fill="#6e4527" opacity=".6"/>`;
    // body with the window cut out
    s += `<path d="${out}${win}" fill-rule="evenodd" fill="${wood.url}"/>`;
    s += `<path d="${out}${win}" fill-rule="evenodd" fill="#000" filter="url(#${wf})"/>`;
    // soft top light and a darker foot on the body
    s += `<g clip-path="${body.url}"><rect x="5" y="5" width="470" height="3.5" fill="#fff6e0" opacity=".35"/><rect x="5" y="384" width="470" height="12" fill="#8a5530" opacity=".18"/></g>`;
    // header / bottom plank seams (carved), stopping at the side rails
    s += line('M14 56.5H466', '#9c6539', 1, .5) + line('M14 57.4H466', '#ffe3b4', .8, .45);
    // the carved window wall + brass line + shadow on the lawn
    s += `<path d="${bev}${win}" fill-rule="evenodd" fill="${bevG.url}"/>`;
    s += `<path d="${bev}${win}" fill-rule="evenodd" fill="#000" filter="url(#${wf2})"/>`;
    s += path(bev, 'none', { stroke: '#7a4a26', sw: 1.1 });
    s += line('M27 341.6H453M462.6 74V332', '#ffe2b2', .9, .55);
    s += path(rr(21.2, 68.2, 437.6, 269.6, 6.8), 'none', { stroke: brass.url, sw: 1.6 });
    s += `<g clip-path="${winClip.url}"><rect x="22" y="69" width="436" height="8" fill="${sh.url}"/><rect x="22" y="69" width="5" height="268" fill="${shL.url}"/></g>`;
    // outline + cream sticker line
    s += path(out, 'none', { stroke: L, sw: 2.5 });
    s += path(rr(7.6, 7.6, 464.8, 382.8, 13.6), 'none', { stroke: '#fff3d6', sw: 1.5, opacity: .6 });
    // corner flower nails (top only: the bottom-right corner belongs to the resize grip)
    s += A.rivet(14.5, 14.5, 3, { flower: true }) + A.rivet(465.5, 14.5, 3, { flower: true });
    // vines carved into the top corners and up the lower side rails
    const tl = vineCarving('M11.6 108C10.6 94 12.6 82 11.6 72C11.2 65 14.6 60.6 22 60.2C33 59.6 44 61.6 56 60C62 59.2 66 58.6 70 59.4',
      [[11.4, 100, 5.4, 205, 0], [12, 88, 5.6, -24, 1], [11.6, 76, 5.2, 200, 0], [26, 60.4, 5.4, -150, 1], [37, 60.6, 5.6, -40, 0], [49, 60.8, 5.2, -150, 1], [60, 59.6, 5.4, -36, 0]],
      [[70.6, 59.2, 3.1]]);
    const bl = vineCarving('M11.6 333C12.4 324 10.8 314 11.8 302C12.4 296 11.6 292 11 288',
      [[11.8, 326, 5.2, -28, 1], [11.6, 314, 5.4, 204, 0], [12, 302, 5, -30, 0]], [[11, 287.4, 2.8]]);
    s += tl + mirrorX(tl) + bl + mirrorX(bl);
    // a sprout next to the title
    s += A.sprout(134, 32, .95, { sw: 1.25 });
    // header reading slots
    s += paperSlotBody(...G.SCORE_SLOT) + paperSlotBody(...G.LIVES_SLOT) + coinPlateBody(...G.COIN_PLATE);
    // bottom row: power tray and the resize-grip pad
    s += trayBody(G.TRAY[0], G.TRAY[1]);
    const pad = clip(rr(9.5, 9.5, 461, 379, 12));
    const padG = lg([[0, '#9f6838'], [1, '#b77c46']]);
    s += `<defs>${pad.def}${padG.def}</defs><g clip-path="${pad.url}">${path(rr(445, 367, 40, 40, 9), padG.url)}` +
      `${path(rr(445, 367, 40, 40, 9), 'none', { stroke: '#6e4527', sw: 1.1 })}${line('M447 368.6H470', C.ink, 1.4, .25)}</g>`;
    return svg(W, H, s);
  }

  // stand-alone HUD exports (same drawing as baked into the frame)
  const slotPaper = (w = 48, h = 38) => svg(w + 4, h + 4, paperSlotBody(2, 2, w, h));
  const coinPlate = () => svg(96, 42, coinPlateBody(2, 1, 92, 38));
  const tray = () => svg(120, 38, trayBody(1, 1));

  root.BreakoutArt = { G, P, POWERS, FRUIT, icon, capsule, brick, paddle, cannon, inlay, ball, net, bullet, debris, trayChip, life, coin, slotPaper, coinPlate, tray, playfield, frame };
})(typeof window !== 'undefined' ? window : globalThis);
