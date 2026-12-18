// 连珠小径（play_marble）美术源：机框、HUD、横幅、危险光晕、草地底图、轨道条、洞口、发射器、珠子与特效。
// 全部是 @1x 逻辑像素的 SVG 字符串；坐标对应 s5_marble_view.gd / s5_marble.gd / s5_marble_levels.gd /
// s5_arcade_view.gd（setup_marble）与 s5_companion_view.gd（add_arcade_toolbar）。
// 浏览器里挂在 window.MarbleArt，依赖 src/art.js（window.Art）。
(function (root) {
  const A = root.Art, C = A.C;
  const r2 = v => Math.round(v * 100) / 100;
  const deg = Math.PI / 180;
  const T = (x, y) => `${x},${y}`;

  // ------------------------------------------------------------ geometry (from the game)
  const G = {
    FIELD: [13, 56, 454, 283], FIELD_R: 12, BODY: [2, 2, 476, 396], BODY_R: 16,
    SAFE: [30, 74, 420, 218], PIVOT: [240, 306], CRADLE: [46, 7], SEAT: 38, MUZZLE: 54, BEAD: 31, PITCH: 30,
    // cabinet controls (s5_arcade_view.setup_marble, FOOTER_Y = 355; toolbar right edge 438)
    BTN_SWAP: [12, 355, 92, 29], BTN_FIRE: [111, 355, 113, 29], TOOLBAR: [318, 355, 120, 29], GRIP: [446, 370, 24, 22],
    // redesigned HUD (visible rects)
    PLAQUE: [16, 5, 158, 44], NOTICE: [179, 5, 160, 44], SCORE: [344, 5, 120, 44], PROGRESS: [228, 355, 86, 29],
    BANNER: [110, 98, 260, 56],
  };

  // ------------------------------------------------------------ palettes
  // honey-walnut, one notch warmer than the bubble cabinet so the arcade family still matches
  const W = { hi: '#fcebcb', l1: '#f4d8a6', l2: '#eac48d', l3: '#ddae75', l4: '#ca9761', edge: '#9a6a3e', deep: '#7c5432', grain: '#8f6038' };
  // six chain colours in game order (s5_marble_view.COLORS): 0 red, 1 blue, 2 green, 3 yellow, 4 purple, 5 orange
  const MARBLES = [
    { key: 'red', light: '#ffcbbf', base: '#ee8473', dark: '#bb5148', sym: 'ring', cn: '珊瑚红' },
    { key: 'blue', light: '#d7edfb', base: '#72addc', dark: '#3f6e9d', sym: 'diamond', cn: '海玻璃蓝' },
    { key: 'green', light: '#e3f4c4', base: '#8fc46c', dark: '#52853e', sym: 'trefoil', cn: '叶绿' },
    { key: 'yellow', light: '#fff7d3', base: '#f3cf5f', dark: '#bf9329', sym: 'star', cn: '奶油黄' },
    { key: 'purple', light: '#f1e6ff', base: '#b593df', dark: '#785aa9', sym: 'crescent', cn: '丁香紫' },
    { key: 'orange', light: '#ffe4c6', base: '#f4a35d', dark: '#c26b2e', sym: 'dots', cn: '杏橙' },
  ];
  const SPECIALS = ['bomb', 'freeze', 'retro']; // Rules.SPECIAL_BOMB = 1, SPECIAL_FREEZE = 2, SPECIAL_RETRO = 3

  // ------------------------------------------------------------ helpers
  function hex(c) { c = c.replace('#', ''); return [0, 2, 4].map(i => parseInt(c.substr(i, 2), 16)); }
  function mix(a, b, t) { const p = hex(a), q = hex(b); return '#' + p.map((v, i) => Math.round(v + (q[i] - v) * t).toString(16).padStart(2, '0')).join(''); }
  function rand(seed) {
    let a = seed >>> 0;
    return () => { a = (a + 0x6D2B79F5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
  }
  const pick = (R, list) => list[Math.floor(R() * list.length) % list.length];
  const lerp = (a, b, t) => a + (b - a) * t;

  // cream paper card with sticker outline, inner cream line and a warm bottom lip
  function card(x, y, w, h, r, o = {}) {
    const g = A.uid('cd'), f = A.uid('cg');
    const line = o.line || C.line, lip = o.lip ?? 2.4;
    let s = `<defs>${A.lin(g, [[0, o.top || '#fffbf2'], [1, o.bot || '#f7e9cf']])}${A.grainFilter(f, { alpha: .12, seed: o.seed ?? 7 })}</defs>`;
    if (lip) s += `<path d="${A.rr(x, y + lip, w, h, r)}" fill="${o.lipColor || '#8f6438'}" opacity="${o.lipA ?? .5}"/>`;
    s += `<path d="${A.rr(x, y, w, h, r)}" fill="url(#${g})"/>`;
    s += `<path d="${A.rr(x, y, w, h, r)}" fill="#000" filter="url(#${f})"/>`;
    if (o.body) s += o.body;
    if (o.inner !== false) s += `<path d="${A.rr(x + 2.7, y + 2.7, w - 5.4, h - 5.4, Math.max(1, r - 2.7))}" fill="none" stroke="#fffdf7" stroke-opacity=".85" stroke-width="1.5"/>`;
    s += `<path d="${A.rr(x + .9, y + .9, w - 1.8, h - 1.8, Math.max(1, r - .9))}" fill="none" stroke="${line}" stroke-width="${o.sw ?? 1.8}"/>`;
    return s;
  }
  // recessed well cut into wood or paper: soft inner shadow top-left, light lip bottom
  function well(x, y, w, h, r, o = {}) {
    const c = A.uid('wc'), f = A.uid('wb'), g = A.uid('wg');
    let s = `<defs><clipPath id="${c}"><path d="${A.rr(x, y, w, h, r)}"/></clipPath>${A.blurFilter(f, o.blur ?? 1.4)}${A.lin(g, [[0, o.top || '#efdcba', o.topA], [1, o.bot || '#f9efdc', o.botA]])}</defs>`;
    s += `<path d="${A.rr(x - .8, y - .4, w + 1.6, h + 2, r + .8)}${A.rr(x, y, w, h, r)}" fill-rule="evenodd" fill="#fff6e2" opacity="${o.lipA ?? .55}"/>`; // light lip of the surrounding surface
    s += `<path d="${A.rr(x, y, w, h, r)}" fill="url(#${g})"/>`;
    if (o.inside) s += `<g clip-path="url(#${c})">${o.inside}</g>`;
    s += `<g clip-path="url(#${c})"><path d="M${x - 30} ${y - 30}H${x + w + 30}V${y + h + 30}H${x - 30}Z${A.rr(x, y, w, h, r)}" fill-rule="evenodd" fill="${o.shade || '#6e4a2a'}" opacity="${o.shadeA ?? .4}" filter="url(#${f})" transform="translate(.8 1.8)"/></g>`;
    s += `<path d="${A.rr(x + .5, y + .5, w - 1, h - 1, Math.max(.5, r - .5))}" fill="none" stroke="${o.line || '#a97d50'}" stroke-opacity="${o.lineA ?? .85}" stroke-width="1.1"/>`;
    return s;
  }
  function woodPlank(clipId, x, y, w, h, vertical, seed, stops, alpha = .2) {
    const g = A.uid('wp'), f = A.uid('wf');
    const grad = `<linearGradient id="${g}" x1="0" y1="0" x2="${vertical ? 1 : 0}" y2="${vertical ? 0 : 1}">${stops.map(([o, c]) => `<stop offset="${o}" stop-color="${c}"/>`).join('')}</linearGradient>`;
    const filt = vertical ? A.woodFilter(f, { seed, alpha, fx: .3, fy: .011 }) : A.woodFilter(f, { seed, alpha });
    return `<defs>${grad}${filt}</defs><g clip-path="url(#${clipId})"><rect x="${x}" y="${y}" width="${w}" height="${h}" fill="url(#${g})"/><rect x="${x}" y="${y}" width="${w}" height="${h}" fill="#000" filter="url(#${f})"/></g>`;
  }
  // engraved shapes: light lower-right lip under a dark fill (carved into light wood)
  function engrave(shapes, o = {}) {
    return `<g fill="#fff4da" fill-opacity="${o.lipA ?? .75}" stroke="#fff4da" stroke-opacity="${o.lipA ?? .75}" stroke-linejoin="round" stroke-linecap="round" transform="translate(.7 .9)">${shapes}</g>` +
      `<g fill="${o.dark || '#b98a55'}" fill-opacity="${o.darkA ?? .6}" stroke="${o.dark || '#b98a55'}" stroke-opacity="${o.darkA ?? .6}" stroke-linejoin="round" stroke-linecap="round">${shapes}</g>`;
  }
  const leafD = (len, wid) => `M0 0Q${r2(len * .42)} ${r2(-len * wid)} ${r2(len)} 0Q${r2(len * .42)} ${r2(len * wid)} 0 0Z`;
  // circle ring path (annulus) for fills with evenodd
  const ringD = (x, y, R, r) => `M${r2(x - R)} ${r2(y)}a${R} ${R} 0 1 0 ${r2(2 * R)} 0a${R} ${R} 0 1 0 ${r2(-2 * R)} 0ZM${r2(x - r)} ${r2(y)}a${r} ${r} 0 1 1 ${r2(2 * r)} 0a${r} ${r} 0 1 1 ${r2(-2 * r)} 0Z`;
  const circleD = (x, y, R) => `M${r2(x - R)} ${r2(y)}a${R} ${R} 0 1 0 ${r2(2 * R)} 0a${R} ${R} 0 1 0 ${r2(-2 * R)} 0Z`;

  // ------------------------------------------------------------ MAR-UI-01 cabinet frame 480x400
  // carved vine along the bottom rail (engraved, ends well before the grip pad)
  function carvedVine(x0, x1, y) {
    const R = rand(77);
    let stem = '', d = `M${x0} ${y}`;
    for (let x = x0 + 4; x <= x1; x += 4) d += `L${x} ${r2(y + 1.5 * Math.sin((x - x0) / 15))}`;
    stem = `<path d="${d}" fill="none" stroke-width="1.6"/>`;
    let leaves = '';
    let i = 0;
    for (let x = x0 + 12; x < x1 - 6; x += 21, i++) {
      const yy = y + 1.5 * Math.sin((x - x0) / 15), up = i % 2 === 0;
      const len = 7 + R() * 1.6;
      leaves += `<path d="${leafD(len, .38)}" transform="translate(${r2(x)} ${r2(yy)}) rotate(${up ? -42 : 42})" stroke-width=".5"/>`;
      if (i % 3 === 1) leaves += `<circle cx="${r2(x + 9)}" cy="${r2(yy + (up ? 3.6 : -3.6))}" r="1.5" stroke-width=".4"/>`;
    }
    return engrave(stem + leaves);
  }
  function cabinet() {
    const bodyD = A.rr(2, 2, 476, 396, 16), winD = A.rr(13, 56, 454, 283, 12);
    const solid = A.uid('cs'), head = A.uid('ch'), rail = A.uid('cr'), stile = A.uid('ct'), hole = A.uid('co');
    const bl3 = A.uid('cb'), bl1 = A.uid('cb'), blh = A.uid('cb'), bevel = A.uid('cv'), hl = A.uid('cl'), brass = A.uid('cz'), gp = A.uid('cg');
    let s = `<defs>
      <clipPath id="${solid}"><path d="${bodyD}${winD}" clip-rule="evenodd"/></clipPath>
      <clipPath id="${head}"><rect x="0" y="0" width="480" height="53"/></clipPath>
      <clipPath id="${rail}"><rect x="0" y="342" width="480" height="58"/></clipPath>
      <clipPath id="${stile}"><path d="M0 53H14V342H0ZM466 53H480V342H466Z"/></clipPath>
      <clipPath id="${hole}"><path d="${winD}"/></clipPath>
      ${A.blurFilter(bl3, 3.4)}${A.blurFilter(bl1, 1)}${A.blurFilter(blh, 1.1)}
      <linearGradient id="${bevel}" gradientUnits="userSpaceOnUse" x1="13" y1="56" x2="300" y2="430"><stop offset="0" stop-color="#7a5130" stop-opacity=".22"/><stop offset=".45" stop-color="#fff" stop-opacity="0"/><stop offset="1" stop-color="#fff" stop-opacity=".25"/></linearGradient>
      ${A.lin(hl, [[0, '#fff', .45], [1, '#fff', 0]])}
      ${A.lin(brass, [[0, C.brassLight], [.5, C.brass], [1, C.brassDark]])}
      ${A.lin(gp, [[0, W.l3], [1, W.l2]])}
    </defs>`;
    // wood: header plank + bottom rail (horizontal grain) + two stiles (vertical grain)
    s += `<g clip-path="url(#${solid})">`;
    s += woodPlank(head, 0, 0, 480, 53, false, 11, [[0, W.hi], [.5, W.l1], [1, W.l2]]);
    s += woodPlank(rail, 0, 342, 480, 58, false, 23, [[0, W.l1], [.55, W.l2], [1, W.l3]]);
    s += woodPlank(stile, 0, 53, 14, 289, true, 37, [[0, W.l1], [.6, W.l2], [1, W.l3]]);
    s += `<g clip-path="url(#${stile})">${woodPlank(stile, 466, 53, 14, 289, true, 41, [[0, W.l3], [.4, W.l2], [1, W.l1]])}</g>`;
    s += `<rect x="0" y="2" width="480" height="16" fill="url(#${hl})"/>`;
    s += `<rect x="0" y="382" width="480" height="18" fill="${W.deep}" opacity=".07"/>`;
    // carved vine on the bottom rail (stops 16 px before the grip pad)
    s += carvedVine(22, 430, 386.5);
    // resize grip pad: plain recess, the window draws the three strokes on top
    s += `<path d="${A.rr(446, 370, 24, 22, 6)}" fill="url(#${gp})"/>`;
    s += well(446, 370, 24, 22, 6, { top: W.l3, bot: W.l2, shadeA: .32, line: '#a97d50', lineA: .6, lipA: .35 });
    // shallow carved channel for the three header pieces, and a pocket for the bottom progress well
    const pocket = { top: '#9a6a3e', topA: .24, bot: '#9a6a3e', botA: .1, shadeA: .3, line: '#a97d50', lineA: .55, lipA: .5, blur: 1.2 };
    s += well(14.2, 3.6, 451.6, 48.4, 12.5, pocket);
    s += well(225.6, G.PROGRESS[1] - 2.4, 90.8, 33.8, 11, pocket);
    s += `</g>`;
    // raised honey bead around the window (outside part only)
    s += `<g clip-path="url(#${solid})">`;
    s += `<path d="${winD}" fill="none" stroke="${W.edge}" stroke-opacity=".7" stroke-width="13"/>`;
    s += `<path d="${winD}" fill="none" stroke="${W.hi}" stroke-width="10.6"/>`;
    s += `<path d="${winD}" fill="none" stroke="url(#${bevel})" stroke-width="10.6"/>`;
    s += `<path d="${A.rr(7.6, 50.6, 464.8, 293.8, 17.2)}" fill="none" stroke="#fff" stroke-opacity=".65" stroke-width="1"/>`;
    // thin brass line hugging the window
    s += `<path d="${A.rr(10.9, 53.9, 458.2, 287.2, 14.1)}" fill="none" stroke="url(#${brass})" stroke-width="1.7"/>`;
    s += `<path d="${A.rr(10.9, 53.4, 458.2, 287.2, 14.1)}" fill="none" stroke="#fff6d6" stroke-opacity=".55" stroke-width=".5"/>`;
    s += `</g>`;
    // inside the window: soft inner shadow top/left, faint light rim bottom/right (alpha only)
    s += `<g clip-path="url(#${hole})">`;
    s += `<path d="M-60 -60H540V460H-60Z${winD}" fill-rule="evenodd" fill="#3a2716" opacity=".42" filter="url(#${bl3})" transform="translate(1.8 3)"/>`;
    s += `<path d="M-60 -60H540V460H-60Z${winD}" fill-rule="evenodd" fill="#fffaf0" opacity=".35" filter="url(#${bl1})" transform="translate(-1.2 -1.4)"/>`;
    s += `</g>`;
    // window sticker outline
    s += `<path d="${winD}" fill="none" stroke="${C.line}" stroke-width="2" stroke-linejoin="round"/>`;
    // body outline + cream inner line
    s += `<path d="${A.rr(3, 3, 474, 394, 15)}" fill="none" stroke="${C.line}" stroke-width="2"/>`;
    s += `<path d="${A.rr(5.4, 5.4, 469.2, 389.2, 12.6)}" fill="none" stroke="#fff7e2" stroke-opacity=".75" stroke-width="1.4"/>`;
    // flower nails in three corners (the fourth corner belongs to the resize grip)
    s += A.rivet(8.9, 11.6, 3, { flower: true }) + A.rivet(471.1, 11.6, 3, { flower: true }) + A.rivet(10.2, 389, 3.3, { flower: true });
    return A.svg(480, 400, s);
  }

  // ------------------------------------------------------------ MAR-UI-02 header pieces
  function tape(x, y, w, h, rot, kind = 'leaf') {
    const id = A.uid('tp');
    const pat = kind === 'leaf' ? A.ginghamPattern(id, 5, C.leafLight, '#eef4df', .45) : `<pattern id="${id}" width="5" height="5" patternUnits="userSpaceOnUse"><rect width="5" height="5" fill="#f9d8d0"/><circle cx="2.5" cy="2.5" r="1" fill="#fffaf4"/></pattern>`;
    const n = 4, step = h / n;
    let d = `M${x} ${y}H${x + w}`;
    for (let i = 0; i < n; i++) d += `L${r2(x + w - 1.6 * ((i % 2) ? 0 : 1))} ${r2(y + step * (i + .5))}L${x + w} ${r2(y + step * (i + 1))}`;
    d += `H${x}`;
    for (let i = n - 1; i >= 0; i--) d += `L${r2(x + 1.6 * ((i % 2) ? 0 : 1))} ${r2(y + step * (i + .5))}L${x} ${r2(y + step * i)}`;
    d += 'Z';
    const cx = x + w / 2, cy = y + h / 2;
    return `<g transform="rotate(${rot} ${cx} ${cy})"><defs>${pat}</defs><path d="${d}" fill="url(#${id})" opacity=".94" stroke="#8a6a4a" stroke-opacity=".3" stroke-width=".6"/><rect x="${x + 1.5}" y="${y + 1}" width="${w - 3}" height="${r2(h * .24)}" fill="#fff" opacity=".45"/></g>`;
  }
  // level plaque: cream paper card, gingham washi tape on the top-right corner, clover sticker bottom-right
  function hudPlaque() { // visible (16,5) 158x44, pad 2,2,2,4
    const ox = 2, oy = 2, w = 158, h = 44;
    const dots = A.uid('pd');
    let body = `<defs>${A.dotsPattern(dots, 10, .75, '#c9a070', .32)}</defs><path d="${A.rr(ox + 3, oy + 3, w - 6, h - 6, 9)}" fill="url(#${dots})"/>`;
    let s = card(ox, oy, w, h, 11, { seed: 3, lip: 2.4, body });
    s += tape(ox + 128, oy - 3.5, 30, 10, 32, 'leaf');
    s += A.clover(ox + 145.5, oy + 32.5, 5.2, { fill: C.leafLight });
    s += `<path d="M${ox + 145.5} ${oy + 33.5}q1.4 3.5 3.6 5" fill="none" stroke="${C.line}" stroke-width="1.1" stroke-linecap="round"/>`;
    s += A.sparkle(ox + 133.5, oy + 37, 2.4, C.butter, { stroke: '#c99a52', sw: .55 });
    return A.svg(w + 4, h + 6, s);
  }
  // notice well: recessed slot for the guide / feedback label; loud = warm peach for warnings and feedback
  function hudNotice(loud) { // visible (179,5) 160x44, pad 2,2,2,2
    const ox = 2, oy = 2, w = 160, h = 44;
    const dots = A.uid('nd'), glow = A.uid('ng');
    const inside = `<defs>${A.dotsPattern(dots, 9, .7, loud ? '#d98f72' : '#c9a070', loud ? .28 : .3)}${A.rad(glow, [[0, loud ? '#fff3e8' : '#fffaf0', loud ? .8 : .7], [1, '#fff', 0]], .5, .55, .6)}</defs>` +
      `<rect x="${ox}" y="${oy}" width="${w}" height="${h}" fill="url(#${dots})"/><rect x="${ox}" y="${oy}" width="${w}" height="${h}" fill="url(#${glow})"/>`;
    let s = well(ox, oy, w, h, 12, loud
      ? { top: '#f9d5c0', bot: '#fff0e4', shade: '#9c4a2c', shadeA: .34, line: '#c8775a', inside }
      : { top: '#eedbb8', bot: '#fbf2e0', shadeA: .38, inside });
    if (loud) {
      s += A.sparkle(ox + 10, oy + 9.5, 2.6, '#fff3d6', { stroke: '#d98f72', sw: .5 }) + A.sparkle(ox + w - 9, oy + h - 9, 2.2, '#fff3d6', { stroke: '#d98f72', sw: .5 });
    }
    return A.svg(w + 4, h + 4, s);
  }
  function coinFace(cx, cy, r) {
    const g = A.uid('cf');
    let s = `<defs>${A.rad(g, [[0, '#fff3c2'], [.55, '#f6cf63'], [1, '#d29d36']], .38, .32, .75)}</defs>`;
    s += `<circle cx="${cx}" cy="${r2(cy + r * .16)}" r="${r}" fill="#a77622"/>`;
    s += `<circle cx="${cx}" cy="${cy}" r="${r}" fill="url(#${g})" stroke="${C.line}" stroke-width="${r2(Math.max(1, r * .13))}"/>`;
    s += `<circle cx="${cx}" cy="${cy}" r="${r2(r * .68)}" fill="none" stroke="#c18a2c" stroke-opacity=".55" stroke-width="${r2(r * .1)}"/>`;
    // embossed five-petal flower (no text)
    const k = r / 9;
    let petals = '';
    for (let i = 0; i < 5; i++) {
      const a = (-90 + i * 72) * deg;
      petals += `<circle cx="${r2(Math.cos(a) * 2.7)}" cy="${r2(Math.sin(a) * 2.7)}" r="1.85"/>`;
    }
    s += `<g transform="translate(${cx} ${cy}) scale(${r2(k)})"><g fill="#fff6d2" opacity=".8" transform="translate(.45 .55)">${petals}</g><g fill="#c18a2c" fill-opacity=".72">${petals}</g>` +
      `<circle r="1.35" fill="#fff3c2"/><circle r="1.35" fill="none" stroke="#c18a2c" stroke-opacity=".6" stroke-width=".6"/></g>`;
    s += `<ellipse cx="${r2(cx - r * .34)}" cy="${r2(cy - r * .38)}" rx="${r2(r * .3)}" ry="${r2(r * .17)}" transform="rotate(-35 ${r2(cx - r * .34)} ${r2(cy - r * .38)})" fill="#fff" opacity=".8"/>`;
    return s;
  }
  // score window: milk-enamel plate with a brass rim, four brass rivets and a coin cup on the left
  function hudScore() { // visible (344,5) 120x44, pad 2,2,2,4
    const ox = 2, oy = 2, w = 120, h = 44;
    const rim = A.uid('sr'), face = A.uid('sf'), sheen = A.uid('ss'), cup = A.uid('sc');
    let s = `<defs>${A.lin(rim, [[0, '#f6dc96'], [.5, C.brass], [1, '#9a7428']])}${A.lin(face, [[0, '#fffdf3'], [1, '#f8ecc9']])}
      <linearGradient id="${sheen}" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".0"/><stop offset=".42" stop-color="#fff" stop-opacity=".0"/><stop offset=".5" stop-color="#fff" stop-opacity=".55"/><stop offset=".6" stop-color="#fff" stop-opacity=".0"/></linearGradient>
      ${A.rad(cup, [[0, '#d9bf8f'], [1, '#ecdcb9']], .45, .35, .7)}</defs>`;
    s += `<path d="${A.rr(ox, oy + 2.4, w, h, 11)}" fill="#7a5520" opacity=".45"/>`;
    s += `<path d="${A.rr(ox, oy, w, h, 11)}" fill="url(#${rim})" stroke="${C.line}" stroke-width="1.8"/>`;
    s += `<path d="${A.rr(ox + 1.6, oy + 1.6, w - 3.2, h - 3.2, 9.6)}" fill="none" stroke="#fff4cf" stroke-opacity=".7" stroke-width="1"/>`;
    s += `<path d="${A.rr(ox + 4, oy + 4, w - 8, h - 8, 7.5)}" fill="url(#${face})" stroke="#8a6a24" stroke-width="1.2"/>`;
    s += `<path d="${A.rr(ox + 4, oy + 4, w - 8, h - 8, 7.5)}" fill="url(#${sheen})" opacity=".8"/>`;
    s += `<path d="M${ox + 12} ${oy + 6.6}H${ox + w - 12}" stroke="#fff" stroke-opacity=".9" stroke-width="1" stroke-linecap="round"/>`;
    // coin cup (centre local 18,24 = screen 360,27)
    const cx = ox + 16, cy = oy + 22;
    s += `<circle cx="${cx}" cy="${cy}" r="12.2" fill="url(#${cup})" stroke="#a7834a" stroke-width="1"/>`;
    s += `<path d="M${cx - 10.4} ${cy - 2}A10.6 10.6 0 0 1 ${cx + 6} ${cy - 9}" fill="none" stroke="#7a5520" stroke-opacity=".35" stroke-width="2.2" stroke-linecap="round"/>`;
    s += coinFace(cx, cy - .3, 8.3);
    s += A.sparkle(cx + 9.5, cy - 9.5, 2.6, '#fffbe6', { stroke: '#c99a52', sw: .5 });
    // brass rivets
    // brass rivets kept clear of the score text (which is right-aligned to the content edge)
    for (const [x, y] of [[ox + 7.4, oy + 7.4], [ox + w - 7.4, oy + 7.4], [ox + 7.4, oy + h - 7.4]]) s += A.rivet(x, y, 1.7);
    return A.svg(w + 4, h + 6, s);
  }

  // ------------------------------------------------------------ MAR-UI-03 bottom bar pieces
  function hudProgress() { // visible (228,342) 86x29, pad 2,2,2,2
    const ox = 2, oy = 2, w = 86, h = 29;
    let s = well(ox, oy, w, h, 9, { top: '#ecd7b1', bot: '#faf0dc', shadeA: .4 });
    // faint seat rail for the wave pips
    s += `<path d="M${ox + 7} ${oy + 21.8}H${ox + 53}" stroke="#c9a070" stroke-opacity=".45" stroke-width="1" stroke-dasharray="1.5 2.5" stroke-linecap="round"/>`;
    return A.svg(w + 4, h + 4, s);
  }
  function wavePip(kind) { // 12x12, centre (6,6)
    let s = '';
    if (kind === 'done') {
      s += A.ball(6, 6, 4.1, { light: '#fff2c4', base: '#f0c65a', dark: '#bf9029' }, { shadow: false, sw: 1 });
    } else if (kind === 'now') {
      s += `<circle cx="6" cy="6" r="5.6" fill="#fffaf0" stroke="#a8c97f" stroke-width="1"/>`;
      s += A.ball(6, 6, 3.7, { light: '#e3f4c4', base: '#93c46d', dark: '#5a8a42' }, { shadow: false, sw: .9 });
    } else {
      s += `<circle cx="6" cy="6" r="3.7" fill="#e3cfab" stroke="#b08a5c" stroke-width=".9"/><path d="M3.4 5.2A3 3 0 0 1 8.2 3.9" fill="none" stroke="#8a6440" stroke-opacity=".45" stroke-width="1.2" stroke-linecap="round"/>`;
    }
    return A.svg(12, 12, s);
  }
  function countIcon() { // 18x12: three little chain beads = marbles left
    const cols = [MARBLES[0], MARBLES[1], MARBLES[3]];
    let s = '';
    [4.6, 9, 13.4].forEach((x, i) => { s += A.ball(x, 6.2, 3.7, cols[i], { shadow: false, sw: .9, glossA: .8 }); });
    return A.svg(18, 12, s);
  }

  // ------------------------------------------------------------ MAR-UI-04 banner 260x56
  const BANNERS = {
    leaf: { light: '#d3eaae', base: '#a2c977', dark: '#6f9a4c' },
    wheat: { light: '#fde8ad', base: '#efc46a', dark: '#c4963c' },
    rose: { light: '#fbcdc3', base: '#ee978a', dark: '#c8675e' },
    sky: { light: '#d8eff4', base: '#9fcad5', dark: '#6a9aa6' },
    lilac: { light: '#efe4fc', base: '#c3a8e6', dark: '#8d70bb' },
  };
  function banner(kind) {
    const t = BANNERS[kind];
    const g = A.uid('bn');
    const bx0 = 30, bx1 = 230, by = 8, bh = 34; // band
    const ty = 19, th = 29, tail = 34;
    const tailL = `M2 ${ty}H${bx0 + 9}V${ty + th}H2L${2 + tail * .32} ${r2(ty + th / 2)}Z`;
    const tailR = `M258 ${ty}H${bx1 - 9}V${ty + th}H258L${r2(258 - tail * .32)} ${r2(ty + th / 2)}Z`;
    const foldL = `M${bx0} ${by + bh}H${bx0 + 9}V${ty + th}Z`, foldR = `M${bx1} ${by + bh}H${bx1 - 9}V${ty + th}Z`;
    let s = `<defs>${A.lin(g, [[0, t.light], [.55, t.base], [1, t.dark]])}</defs>`;
    s += `<g transform="translate(0 2.6)" opacity=".28" fill="${C.line}"><path d="${tailL}"/><path d="${tailR}"/><path d="${A.rr(bx0, by, bx1 - bx0, bh, 5)}"/></g>`;
    s += `<path d="${tailL}" fill="${t.dark}" stroke="${C.line}" stroke-width="1.8" stroke-linejoin="round"/><path d="${tailR}" fill="${t.dark}" stroke="${C.line}" stroke-width="1.8" stroke-linejoin="round"/>`;
    s += `<path d="M7 ${ty + 4}H${bx0 + 4}M7 ${ty + th - 4}H${bx0 + 4}M253 ${ty + 4}H${bx1 - 4}M253 ${ty + th - 4}H${bx1 - 4}" stroke="#fff" stroke-opacity=".3" stroke-width="1" stroke-dasharray="2.5 2"/>`;
    s += `<path d="${foldL}" fill="${C.line}" opacity=".7"/><path d="${foldR}" fill="${C.line}" opacity=".7"/>`;
    s += `<path d="${A.rr(bx0, by, bx1 - bx0, bh, 5)}" fill="url(#${g})" stroke="${C.line}" stroke-width="1.8" stroke-linejoin="round"/>`;
    s += `<rect x="${bx0 + 4}" y="${by + 3}" width="${bx1 - bx0 - 8}" height="5" rx="2.5" fill="#fff" opacity=".42"/>`;
    s += `<path d="M${bx0 + 4} ${by + bh - 3.6}H${bx1 - 4}" stroke="#fff" stroke-opacity=".35" stroke-width="1" stroke-dasharray="3 2.5"/>`;
    s += A.sparkle(bx0 + 9, by + 10, 3.2, '#fffbe6', { stroke: C.line, sw: .7 }) + A.sparkle(bx1 - 9, by + 10, 3.2, '#fffbe6', { stroke: C.line, sw: .7 });
    s += A.dot(bx0 + 14.5, by + 6.5, .9, '#fff', .9) + A.dot(bx1 - 14.5, by + 6.5, .9, '#fff', .9);
    return A.svg(260, 56, s);
  }

  // ------------------------------------------------------------ MAR-UI-05 danger edge glow 454x283
  function dangerGlow() {
    const c = A.uid('dc'), b = A.uid('db'), b2 = A.uid('db');
    const d = A.rr(0, 0, 454, 283, 12);
    let s = `<defs><clipPath id="${c}"><path d="${d}"/></clipPath>${A.blurFilter(b, 11)}${A.blurFilter(b2, 4)}</defs><g clip-path="url(#${c})">`;
    s += `<path d="${d}" fill="none" stroke="#ef8a52" stroke-opacity=".55" stroke-width="44" filter="url(#${b})"/>`;
    s += `<path d="${d}" fill="none" stroke="#e96f4f" stroke-opacity=".35" stroke-width="14" filter="url(#${b2})"/>`;
    s += `<path d="${A.rr(2.5, 2.5, 449, 278, 10)}" fill="none" stroke="#ffd59a" stroke-opacity=".5" stroke-width="2" filter="url(#${b2})"/>`;
    s += `</g>`;
    return A.svg(454, 283, s);
  }

  // ------------------------------------------------------------ MAR-ART-01 meadow ground 454x283
  const THEMES = {
    spring: {
      seed: 1201, stops: [[0, '#d6e9ad'], [.55, '#c0da93'], [1, '#aacb80']], light: '#fdf8d6', lightA: .55, shade: '#5f8a42', shadeA: .26,
      patch: ['#e4f2bf', '#a3c67a'], blade: ['#78a453', '#f4fadf'], clover: ['#b4d78a', '#9dc673'], cloverLine: '#628c47',
      flowers: ['#fffdf4', '#fde2da', '#fdeeb8', '#efe4fa'], flowerLine: '#9a7a58', pebble: { light: '#f8f2e6', base: '#d3c8b0', line: '#9d8a6d' },
      tuft: ['#93bf69', '#b6d98c', '#5f8a42'], counts: { blades: 1150, clover: 14, flower: 46, pebble: 14, tuft: 18, leaf: 0, moss: 0, dapple: 0, firefly: 0, sprout: 5 },
    },
    moss: {
      seed: 2402, stops: [[0, '#c9dcae'], [.55, '#b2cc98'], [1, '#9cba86']], light: '#f4f8d8', lightA: .4, shade: '#466e45', shadeA: .3,
      patch: ['#d9e9bf', '#8fb27c'], blade: ['#6a955a', '#eef6dc'], clover: ['#a6cc8a', '#8fbb76'], cloverLine: '#557f4c',
      flowers: ['#efe4fa', '#fffdf4', '#e7dcf6'], flowerLine: '#86708c', pebble: { light: '#f1efe6', base: '#c6c4b2', line: '#8c8a74' },
      tuft: ['#86b06a', '#a9cd8b', '#4f7a47'], counts: { blades: 1000, clover: 8, flower: 18, pebble: 26, tuft: 14, leaf: 16, moss: 18, dapple: 9, firefly: 0, sprout: 7 },
    },
    dusk: {
      seed: 3603, stops: [[0, '#e6ddb0'], [.55, '#d4d29c'], [1, '#c1c48d']], light: '#ffe2bd', lightA: .62, shade: '#7a6a88', shadeA: .26,
      patch: ['#f3e6c0', '#b8bb86'], blade: ['#8f9e5e', '#fff4d6'], clover: ['#bcd38f', '#a8c47c'], cloverLine: '#6f8a4c',
      flowers: ['#fbd3cc', '#e9dbf8', '#fff0bf', '#fffdf4', '#f8c9a0'], flowerLine: '#9a7666', pebble: { light: '#fbf1e2', base: '#d9c8ae', line: '#a08a70' },
      tuft: ['#a3b86f', '#c6d696', '#6f8a4c'], counts: { blades: 1100, clover: 9, flower: 64, pebble: 12, tuft: 14, leaf: 0, moss: 0, dapple: 0, firefly: 9, sprout: 4 },
    },
  };
  // placement weight: sparse in the open centre, denser toward edges and corners
  // rounded-rectangle distance from the centre (0 centre .. 1 edge), corners weigh a little more
  function edgeSpot(R, W, H, bias = 1) {
    for (let i = 0; i < 120; i++) {
      const x = 5 + R() * (W - 10), y = 5 + R() * (H - 10);
      const dx = Math.abs(x - W / 2) / (W / 2), dy = Math.abs(y - H / 2) / (H / 2);
      const e = (dx ** 4 + dy ** 4) ** .25, corner = Math.sqrt(dx * dy);
      const p = (Math.max(.012, Math.min(1, (e - .58) / .3)) * (.62 + .38 * corner)) ** bias;
      if (R() < p) return [x, y];
    }
    const side = Math.floor(R() * 4), u = R();
    return [[5 + u * (W - 10), 8], [5 + u * (W - 10), H - 8], [8, 5 + u * (H - 10)], [W - 8, 5 + u * (H - 10)]][side];
  }
  function mossCushion(x, y, s, t, R) {
    let blobs = '';
    const n = 4 + Math.floor(R() * 3);
    for (let i = 0; i < n; i++) {
      const a = i / n * Math.PI * 2 + R(), d = s * (.35 + R() * .35);
      blobs += `<circle cx="${r2(x + Math.cos(a) * d)}" cy="${r2(y + Math.sin(a) * d * .8)}" r="${r2(s * (.42 + R() * .2))}"/>`;
    }
    blobs += `<circle cx="${x}" cy="${y}" r="${r2(s * .55)}"/>`;
    return `<g><g fill="${t.cloverLine}" stroke="${t.cloverLine}" stroke-width="1.3" opacity=".55">${blobs}</g><g fill="${t.tuft[0]}">${blobs}</g>` +
      `<g fill="${t.tuft[1]}" transform="translate(${r2(-s * .12)} ${r2(-s * .16)}) scale(1)" opacity=".7">${blobs.replace(/r="([\d.]+)"/g, (m, v) => `r="${r2(v * .55)}"`)}</g></g>`;
  }
  function meadow(theme) {
    const t = THEMES[theme], W0 = 454, H0 = 283, R = rand(t.seed);
    const base = A.uid('mb'), lt = A.uid('ml'), vg = A.uid('mv'), pb = A.uid('mp'), gr = A.uid('mg'), sh = A.uid('ms'), lav = A.uid('ma');
    let s = `<defs><linearGradient id="${base}" x1="0" y1="0" x2=".35" y2="1">${t.stops.map(([o, c]) => `<stop offset="${o}" stop-color="${c}"/>`).join('')}</linearGradient>
      ${A.rad(lt, [[0, t.light, t.lightA], [1, t.light, 0]], .24, .2, .62)}
      ${A.rad(vg, [[0, t.shade, 0], [.62, t.shade, 0], [1, t.shade, t.shadeA]], .5, .46, .72)}
      ${A.rad(lav, [[0, t.shade, .2], [1, t.shade, 0]], .88, .92, .55)}
      ${A.blurFilter(pb, 14)}${A.blurFilter(sh, 1.2)}${A.grainFilter(gr, { alpha: .07, seed: t.seed % 97, freq: .8 })}</defs>`;
    s += `<rect width="${W0}" height="${H0}" fill="url(#${base})"/>`;
    // soft colour patches
    let patches = '';
    for (let i = 0; i < 12; i++) {
      const x = R() * W0, y = R() * H0, rx = 30 + R() * 60, ry = rx * (.45 + R() * .3);
      patches += `<ellipse cx="${r2(x)}" cy="${r2(y)}" rx="${r2(rx)}" ry="${r2(ry)}" fill="${t.patch[i % 2]}" opacity="${r2(.28 + R() * .2)}"/>`;
    }
    s += `<g filter="url(#${pb})">${patches}</g>`;
    s += `<rect width="${W0}" height="${H0}" fill="url(#${lt})"/>`;
    if (theme === 'dusk') s += `<rect width="${W0}" height="${H0}" fill="url(#${lav})"/>`;
    // dappled light (moss woodland)
    let dap = '';
    for (let i = 0; i < t.counts.dapple; i++) {
      const [x, y] = edgeSpot(R, W0, H0, .5);
      dap += `<ellipse cx="${r2(x)}" cy="${r2(y)}" rx="${r2(10 + R() * 16)}" ry="${r2(7 + R() * 9)}" fill="#fbf6cf" opacity="${r2(.22 + R() * .14)}"/>`;
    }
    if (dap) s += `<g filter="url(#${pb})">${dap}</g>`;
    // grass texture: short blades, dark and light
    let dark = '', light = '';
    for (let i = 0; i < t.counts.blades; i++) {
      const x = R() * W0, y = R() * H0, h = 2.2 + R() * 3.2, lean = (R() - .5) * 3;
      const p = `<path d="M${r2(x)} ${r2(y)}q${r2(lean * .4)} ${r2(-h * .55)} ${r2(lean)} ${r2(-h)}" stroke-opacity="${r2(.16 + R() * .22)}"/>`;
      if (R() < .68) dark += p; else light += p;
    }
    s += `<g fill="none" stroke="${t.blade[0]}" stroke-width="1" stroke-linecap="round">${dark}</g><g fill="none" stroke="${t.blade[1]}" stroke-width="1" stroke-linecap="round">${light}</g>`;
    s += `<rect width="${W0}" height="${H0}" fill="#000" filter="url(#${gr})"/>`;
    // ground details, all flat and small so a runtime track can pass over them
    let deco = '';
    for (let i = 0; i < t.counts.moss; i++) {
      const [x, y] = edgeSpot(R, W0, H0, 1.1);
      deco += `<g filter="url(#${sh})" opacity=".3"><ellipse cx="${r2(x + 1)}" cy="${r2(y + 3)}" rx="7" ry="3" fill="${t.shade}"/></g>` + mossCushion(x, y, 4 + R() * 4, t, R);
    }
    for (let i = 0; i < t.counts.pebble; i++) {
      const [x, y] = edgeSpot(R, W0, H0, 1);
      const rx = 2 + R() * 2.4;
      deco += A.pebble(x, y, rx, rx * (.62 + R() * .18), { light: t.pebble.light, base: t.pebble.base, line: t.pebble.line, sw: .7 });
    }
    for (let i = 0; i < t.counts.leaf; i++) {
      const [x, y] = edgeSpot(R, W0, H0, 1);
      deco += A.leaf(x, y, 6 + R() * 4, R() * 360, { fill: pick(R, ['#e9c27a', '#eab08a', '#d9c48a', '#c9d79a']), line: '#9a7a58', sw: .7, vein: 'rgba(255,255,255,.5)' });
    }
    for (let i = 0; i < t.counts.clover; i++) {
      const [cx, cy] = edgeSpot(R, W0, H0, 1.2);
      const n = 3 + Math.floor(R() * 3);
      for (let k = 0; k < n; k++) {
        const a = R() * Math.PI * 2, d = R() * 9;
        deco += A.clover(cx + Math.cos(a) * d, cy + Math.sin(a) * d * .7, 2.8 + R() * 1.6, { fill: t.clover[k % 2], line: t.cloverLine });
      }
    }
    for (let i = 0; i < t.counts.tuft; i++) {
      const [x, y] = edgeSpot(R, W0, H0, 1.2);
      deco += A.grassTuft(x, y, .55 + R() * .3, { color: t.tuft[0], color2: t.tuft[1], line: t.tuft[2] });
    }
    for (let i = 0; i < t.counts.sprout; i++) {
      const [x, y] = edgeSpot(R, W0, H0, 1.3);
      deco += A.sprout(x, y, .6 + R() * .2, {});
    }
    for (let i = 0; i < t.counts.flower; i++) {
      const [x, y] = edgeSpot(R, W0, H0, 1);
      deco += A.flower(x, y, 2.3 + R() * 1.3, { petal: pick(R, t.flowers), center: C.coin, line: t.flowerLine, sw: .55, rot: R() * 70 - 90 });
    }
    if (t.counts.firefly) {
      const ff = A.uid('mf');
      deco += `<defs>${A.rad(ff, [[0, '#fff8d6', .95], [.32, '#ffe7a3', .6], [1, '#ffd98a', 0]])}</defs>`;
      for (let i = 0; i < t.counts.firefly; i++) {
        const [x, y] = edgeSpot(R, W0, H0, 1);
        deco += `<circle cx="${r2(x)}" cy="${r2(y)}" r="${r2(4.6 + R() * 1.6)}" fill="url(#${ff})"/><circle cx="${r2(x)}" cy="${r2(y)}" r="1.05" fill="#fffbe8"/>`;
        if (R() < .5) deco += A.sparkle(x + 4, y - 3.6, 1.7, '#fffbe6', { opacity: .9 });
      }
    }
    s += deco;
    s += `<rect width="${W0}" height="${H0}" fill="url(#${vg})"/>`;
    return A.svg(W0, H0, s);
  }

  // ------------------------------------------------------------ MAR-ART-02 track strip 128x48 (seamless in x)
  function trackStrip() {
    const W0 = 128, H0 = 48, R = rand(4242);
    const groove = A.uid('tg'), shoulder = A.uid('ts'), fade = A.uid('tf'), mask = A.uid('tm'), bl = A.uid('tb'), sp = A.uid('tp');
    // wrap: draw each feature at x - 128, x, x + 128
    const wrap = fn => [-W0, 0, W0].map(o => fn(o)).join('');
    let s = `<defs>
      <linearGradient id="${groove}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#c9a674"/><stop offset=".16" stop-color="#dcc292"/><stop offset=".5" stop-color="#ead6aa"/><stop offset=".84" stop-color="#dcc292"/><stop offset="1" stop-color="#c9a674"/></linearGradient>
      <linearGradient id="${shoulder}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#9cc477"/><stop offset=".22" stop-color="#a9cd83"/><stop offset=".5" stop-color="#8fbb6c"/><stop offset=".78" stop-color="#a9cd83"/><stop offset="1" stop-color="#9cc477"/></linearGradient>
      <linearGradient id="${fade}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0"/><stop offset=".09" stop-color="#fff" stop-opacity=".85"/><stop offset=".14" stop-color="#fff" stop-opacity="1"/><stop offset=".86" stop-color="#fff" stop-opacity="1"/><stop offset=".91" stop-color="#fff" stop-opacity=".85"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
      <mask id="${mask}" maskUnits="userSpaceOnUse" x="0" y="0" width="${W0}" height="${H0}"><rect width="${W0}" height="${H0}" fill="url(#${fade})"/></mask>
      ${A.blurFilter(bl, .9)}
      <filter id="${sp}" x="0" y="0" width="100%" height="100%" color-interpolation-filters="sRGB"><feTurbulence type="fractalNoise" baseFrequency=".9" numOctaves="2" seed="7" stitchTiles="stitch"/><feColorMatrix values="0 0 0 0 .45  0 0 0 0 .33  0 0 0 0 .2  1.1 0 0 0 -.42"/><feComposite in2="SourceAlpha" operator="in"/></filter>
    </defs><g mask="url(#${mask})">`;
    // mossy shoulders (full height under everything)
    s += `<rect x="0" y="2.5" width="${W0}" height="43" fill="url(#${shoulder})"/>`;
    // moss texture dots on the shoulders
    let mossDots = '';
    for (let i = 0; i < 70; i++) {
      const x = R() * W0, top = R() < .5, y = top ? 3.5 + R() * 6 : 38.5 + R() * 6, r = .7 + R() * 1.1;
      const col = R() < .55 ? '#c3df9c' : '#7fa95c';
      mossDots += wrap(o => `<circle cx="${r2(x + o)}" cy="${r2(y)}" r="${r2(r)}" fill="${col}" opacity="${r2(.45 + R() * .3)}"/>`);
    }
    s += mossDots;
    // grass blades along both outer edges (pointing outward)
    let blades = '';
    for (let i = 0; i < 34; i++) {
      const x = R() * W0, top = i % 2 === 0, h = 2.6 + R() * 2.6, lean = (R() - .5) * 2.6, col = R() < .5 ? '#86b45f' : '#a9cf80';
      const y0 = top ? 4.2 : 43.8, dir = top ? -1 : 1;
      blades += wrap(o => `<path d="M${r2(x + o - 1)} ${y0}Q${r2(x + o + lean * .3)} ${r2(y0 + dir * h * .6)} ${r2(x + o + lean)} ${r2(y0 + dir * h)}Q${r2(x + o + lean * .2 + .6)} ${r2(y0 + dir * h * .4)} ${r2(x + o + 1)} ${y0}Z" fill="${col}" stroke="#5f8a42" stroke-width=".5" stroke-opacity=".6"/>`);
    }
    s += blades;
    // sunken clay groove (y 10..38) with occlusion lines on both walls
    s += `<rect x="0" y="10" width="${W0}" height="28" fill="url(#${groove})"/>`;
    s += `<rect x="0" y="10" width="${W0}" height="28" fill="#000" filter="url(#${sp})" opacity=".55"/>`;
    s += `<rect x="0" y="22" width="${W0}" height="4" fill="#fff6dc" opacity=".22"/>`;
    s += `<path d="M0 10.6H${W0}M0 37.4H${W0}" stroke="#8a6440" stroke-opacity=".55" stroke-width="1.3"/>`;
    s += `<g filter="url(#${bl})"><path d="M0 12.6H${W0}M0 35.4H${W0}" stroke="#7a5532" stroke-opacity=".3" stroke-width="2.4"/></g>`;
    // tiny flat stones bedded in the clay
    let grains = '';
    for (let i = 0; i < 9; i++) {
      const x = (i + .3 + R() * .5) * (W0 / 9), y = 14.5 + R() * 19, rx = .9 + R() * 1.3;
      grains += wrap(o => `<ellipse cx="${r2(x + o)}" cy="${r2(y)}" rx="${r2(rx)}" ry="${r2(rx * .72)}" fill="#f6ecd6" stroke="#a88a62" stroke-width=".45" opacity=".9"/>`);
    }
    for (let i = 0; i < 26; i++) {
      const x = R() * W0, y = 12.5 + R() * 23;
      grains += wrap(o => `<circle cx="${r2(x + o)}" cy="${r2(y)}" r="${r2(.35 + R() * .35)}" fill="${R() < .5 ? '#b8956a' : '#fff4dc'}" opacity=".7"/>`);
    }
    s += grains;
    // edging stones on both walls: 8 per side per tile, alternating sizes
    let stones = '';
    const stone = (x, y, rx, ry, seed) => {
      const id = A.uid('st');
      return `<defs>${A.rad(id, [[0, '#f8f0e0'], [.6, '#e3d5bb'], [1, '#c5b08e']], .5, .42, .62)}</defs>` +
        wrap(o => `<ellipse cx="${r2(x + o)}" cy="${r2(y + .9)}" rx="${r2(rx)}" ry="${r2(ry)}" fill="#6e5a3c" opacity=".25"/><ellipse cx="${r2(x + o)}" cy="${r2(y)}" rx="${r2(rx)}" ry="${r2(ry)}" fill="url(#${id})" stroke="#8d7a5c" stroke-width=".8"/><ellipse cx="${r2(x + o - rx * .15)}" cy="${r2(y - ry * .3)}" rx="${r2(rx * .45)}" ry="${r2(ry * .28)}" fill="#fff" opacity=".55"/>`);
    };
    for (const [yy, off] of [[8.4, 0], [39.6, 8]]) {
      for (let i = 0; i < 8; i++) {
        const x = off + i * 16 + (R() - .5) * 3, rx = 3.6 + R() * 1.2, ry = 2.5 + R() * .6;
        stones += stone(x, yy + (R() - .5) * .8, rx, ry);
      }
    }
    s += stones;
    // moss tufts tucked between the stones
    let tufts = '';
    for (const yy of [8.6, 39.4]) {
      for (let i = 0; i < 8; i++) {
        const x = (yy < 20 ? 8 : 0) + i * 16 + (R() - .5) * 2;
        tufts += wrap(o => `<circle cx="${r2(x + o)}" cy="${yy}" r="1.9" fill="#a9cf80" stroke="#6f9a4c" stroke-width=".5"/><circle cx="${r2(x + o - .5)}" cy="${r2(yy - .6)}" r=".8" fill="#d9eeb8"/>`);
      }
    }
    s += tufts;
    s += `</g>`;
    return A.svg(W0, H0, s);
  }

  // ------------------------------------------------------------ MAR-ART-03 start burrow 52x52 (fixed orientation, never rotates)
  // soil mound with a grassy cap and a round dark hole in the middle; the chain can leave the hole in any direction
  function startBurrow() {
    const hx = 26, hy = 27; // hole centre = anchor = point_at(0) - tangent(0) * 10
    const mx = 26, my = 26.5, Rx = 21.4, Ry = 20.2;
    const soil = A.uid('bs'), hole = A.uid('bh'), sh = A.uid('bb'), cap = A.uid('bc');
    let s = `<defs>${A.rad(soil, [[0, '#f3dcae'], [.55, '#ddb983'], [1, '#c3966a']], .36, .3, .8)}
      ${A.rad(hole, [[0, '#21140b'], [.62, '#33210f'], [1, '#573a21']], .5, .64, .66)}
      ${A.lin(cap, [[0, '#c3e09c'], [1, C.leafLight]])}${A.blurFilter(sh, 2)}</defs>`;
    s += `<ellipse cx="${mx + 1}" cy="${my + 4}" rx="22.5" ry="18.5" fill="${C.ink}" opacity=".22" filter="url(#${sh})"/>`;
    // scalloped soil heap (arcs between points bulge outward)
    const N = 13, pts = [];
    for (let i = 0; i < N; i++) {
      const a = (-90 + i * 360 / N) * deg, k = 1 + (i % 2 ? -.025 : .02);
      pts.push([mx + Math.cos(a) * Rx * k, my + Math.sin(a) * Ry * k]);
    }
    let d = `M${r2(pts[0][0])} ${r2(pts[0][1])}`;
    for (let i = 1; i <= N; i++) {
      const p = pts[i % N], q = pts[i - 1], ch = Math.hypot(p[0] - q[0], p[1] - q[1]);
      d += `A${r2(ch * .62)} ${r2(ch * .62)} 0 0 1 ${r2(p[0])} ${r2(p[1])}`;
    }
    s += `<path d="${d}Z" fill="${C.line}" opacity=".3" transform="translate(0 1.4)"/>`;
    s += `<path d="${d}Z" fill="url(#${soil})" stroke="${C.line}" stroke-width="1.6" stroke-linejoin="round"/>`;
    // crumbs on the heap and a lighter lip around the hole
    for (const [x, y, r] of [[11, 33, 1.1], [15.5, 40.5, .9], [36.5, 41.2, 1.2], [42.5, 33, .9], [9, 26.5, .8], [30.5, 43.6, .7]]) {
      s += `<ellipse cx="${x}" cy="${y}" rx="${r2(r * 1.3)}" ry="${r}" fill="#b4885a" opacity=".55"/><ellipse cx="${r2(x - .3)}" cy="${r2(y - .35)}" rx="${r2(r * .6)}" ry="${r2(r * .4)}" fill="#fff3da" opacity=".6"/>`;
    }
    s += `<ellipse cx="${hx}" cy="${hy}" rx="15.2" ry="13.9" fill="#ecd2a2" stroke="#b08250" stroke-opacity=".55" stroke-width=".9"/>`;
    s += `<path d="M${hx - 13.6} ${hy + 4.5}A15 13.6 0 0 0 ${hx + 12.4} ${hy + 7.4}" fill="none" stroke="#fff6e0" stroke-opacity=".8" stroke-width="1.2" stroke-linecap="round"/>`;
    // the hole, with the far (upper) inner wall catching a little light
    s += `<ellipse cx="${hx}" cy="${hy}" rx="12" ry="11" fill="url(#${hole})" stroke="${C.line}" stroke-width="1.5"/>`;
    s += `<path d="M${hx - 10.2} ${hy - 4}A11 9.4 0 0 1 ${hx + 10.2} ${hy - 4}" fill="none" stroke="#7a5232" stroke-opacity=".75" stroke-width="2"/>`;
    s += `<ellipse cx="${hx}" cy="${hy + 4.2}" rx="6.5" ry="3.4" fill="#000" opacity=".22"/>`;
    // grassy cap over the top of the heap
    const capD = `M${r2(mx - Rx * .975)} ${r2(my - 5)}A${Rx - .4} ${Ry - .4} 0 0 1 ${r2(mx + Rx * .975)} ${r2(my - 5)}` +
      `Q${mx + 19} ${my - 1.2} ${mx + 16.5} ${my - 2.6}Q${mx + 15.6} ${my - 8.4} ${mx + 10.4} ${my - 10.4}Q${mx + 8.2} ${my - 13.6} ${mx + 4} ${my - 13.2}` +
      `Q${mx} ${my - 15.2} ${mx - 4} ${my - 13.2}Q${mx - 8.2} ${my - 13.6} ${mx - 10.4} ${my - 10.4}Q${mx - 15.6} ${my - 8.4} ${mx - 16.5} ${my - 2.6}Q${mx - 19} ${my - 1.2} ${r2(mx - Rx * .975)} ${r2(my - 5)}Z`;
    s += `<path d="${capD}" fill="url(#${cap})" stroke="${C.line}" stroke-width="1.3" stroke-linejoin="round"/>`;
    s += `<path d="M${mx - 16.6} ${my - 8.6}A18.6 17.6 0 0 1 ${mx - 5} ${my - 17.6}" fill="none" stroke="#f3fae4" stroke-opacity=".85" stroke-width="1.3" stroke-linecap="round"/>`;
    for (const [x, y] of [[mx - 12, my - 12.2], [mx + 7.5, my - 15.6], [mx + 15.2, my - 8.2]]) s += `<circle cx="${x}" cy="${y}" r=".95" fill="#e8f5d2"/>`;
    // two little vines hanging over the rim
    for (const [x, y, len, side] of [[hx - 5.6, hy - 12.6, 5.6, -1], [hx + 5.2, hy - 12.8, 4.4, 1]]) {
      s += `<path d="M${x} ${y}q${side * .8} ${r2(len * .5)} ${r2(side * .3)} ${len}" fill="none" stroke="#5f8a42" stroke-width="1.2" stroke-linecap="round"/>`;
      s += A.leaf(x + side * .3, y + len, 4, 90 + side * 25, { fill: C.leafLight, sw: .8 });
    }
    s += A.flower(mx - 12.5, my - 11.5, 3.3, { petal: '#fde2da', center: C.coin, sw: .8 });
    s += A.sprout(mx + 12.6, my - 13.6, .62, {});
    s += A.flower(mx - 16.4, my + 9.8, 2.8, { petal: '#fffdf4', center: C.coin, sw: .75 });
    s += A.clover(mx + 16.6, my + 10.6, 3, { fill: C.leafLight });
    s += A.sparkle(mx + 19.2, my - 17.4, 2.2, '#fffbe6', { stroke: '#c99a52', sw: .5 });
    return A.svg(52, 52, s);
  }

  // ------------------------------------------------------------ MAR-ART-04 end hole 56x56 (0 calm, 1 danger)
  function endHole(danger) {
    const cx = 28, cy = 25; // hollow centre = anchor
    const side = A.uid('es'), top = A.uid('et'), hole = A.uid('eh'), glow = A.uid('eg'), sh = A.uid('ex'), halo = A.uid('ea');
    let s = `<defs>${A.lin(side, [[0, '#c99764'], [.5, '#a8743f'], [1, '#7f5330']], 0, 0, 1, 0)}
      ${A.rad(top, [[0, '#f8dfb0'], [.7, '#f0cf98'], [1, '#e2b97c']], .45, .4, .6)}
      ${danger ? A.rad(hole, [[0, '#ffe39a'], [.45, '#f6a65c'], [.85, '#c9603e'], [1, '#8a3c28']], .5, .62, .6) : A.rad(hole, [[0, '#1f140c'], [.6, '#2e1e12'], [1, '#55381f']], .5, .62, .62)}
      ${A.rad(glow, [[0, '#ffb873', .0], [.55, '#ffb873', .0], [.75, '#ffa463', .5], [1, '#ff9a5a', 0]], .5, .5, .5)}
      ${A.blurFilter(sh, 1.6)}${A.blurFilter(halo, 2.2)}</defs>`;
    if (danger) s += `<ellipse cx="${cx}" cy="${cy + 4}" rx="28" ry="26" fill="url(#${glow})" filter="url(#${halo})"/>`;
    s += `<ellipse cx="${cx + 1}" cy="${cy + 19}" rx="23" ry="6.5" fill="${C.ink}" opacity=".24" filter="url(#${sh})"/>`;
    // stump side (bark) with grooves
    const sideD = `M4 ${cy}A24 18.5 0 0 0 52 ${cy}V${cy + 8}A24 18.5 0 0 1 4 ${cy + 8}Z`;
    s += `<path d="${sideD}" fill="url(#${side})" stroke="${C.line}" stroke-width="2" stroke-linejoin="round"/>`;
    let grooves = '';
    for (const x of [9, 15, 22, 29, 36, 43, 48]) {
      const yb = cy + 18.5 * Math.sqrt(Math.max(0, 1 - ((x - cx) / 24) ** 2));
      grooves += `<path d="M${x} ${r2(yb + 1.5)}q${x < cx ? -.6 : .6} 3.4 0 ${r2(6.2)}" fill="none" stroke="#6e4527" stroke-opacity=".55" stroke-width="1.1" stroke-linecap="round"/>`;
    }
    s += grooves;
    // cut top with growth rings
    s += `<ellipse cx="${cx}" cy="${cy}" rx="24" ry="18.5" fill="url(#${top})" stroke="${C.line}" stroke-width="2"/>`;
    s += `<ellipse cx="${cx}" cy="${cy}" rx="21.4" ry="16.2" fill="none" stroke="#c98f55" stroke-width="2.2"/>`;
    s += `<ellipse cx="${cx}" cy="${cy}" rx="18.6" ry="13.9" fill="none" stroke="#dcae74" stroke-opacity=".7" stroke-width=".9"/>`;
    s += `<path d="M${cx - 17} ${cy - 7}A20 15 0 0 1 ${cx + 2} ${cy - 15.2}" fill="none" stroke="#fffaf0" stroke-opacity=".75" stroke-width="1.3" stroke-linecap="round"/>`;
    // the hollow
    s += `<ellipse cx="${cx}" cy="${cy + .5}" rx="14.6" ry="11.6" fill="url(#${hole})" stroke="${C.line}" stroke-width="1.7"/>`;
    if (!danger) {
      s += `<path d="M${cx - 12} ${cy - 3.5}A14 10.5 0 0 1 ${cx + 12} ${cy - 3.5}" fill="none" stroke="#7a5232" stroke-opacity=".7" stroke-width="2"/>`;
      s += `<ellipse cx="${cx}" cy="${cy + 4}" rx="8" ry="4" fill="#000" opacity=".2"/>`;
    } else {
      s += `<path d="M${cx - 12} ${cy - 3.5}A14 10.5 0 0 1 ${cx + 12} ${cy - 3.5}" fill="none" stroke="#8a3c28" stroke-opacity=".55" stroke-width="2"/>`;
      // peeking eyes and blush (hero object)
      for (const sx of [-1, 1]) {
        const ex = cx + sx * 4.8, ey = cy + 1.6;
        s += `<ellipse cx="${ex}" cy="${ey}" rx="2.3" ry="3" fill="${C.ink}"/><circle cx="${r2(ex + .8)}" cy="${r2(ey - 1.2)}" r="1" fill="#fff"/><circle cx="${r2(ex - .6)}" cy="${r2(ey + 1.1)}" r=".45" fill="#fff" opacity=".8"/>`;
        s += `<ellipse cx="${r2(cx + sx * 9.2)}" cy="${cy + 5.4}" rx="2.2" ry="1.2" fill="${C.blush}" opacity=".85"/>`;
      }
      s += A.sparkle(cx + 13, cy - 13, 2.6, '#fff3c4', { stroke: '#d98a52', sw: .5 }) + A.sparkle(cx - 15, cy - 9, 1.8, '#fff3c4');
    }
    // moss on the rim, a sprout and a flower
    s += `<path d="M${cx - 22.5} ${cy - 3}Q${cx - 21} ${cy - 14} ${cx - 9} ${cy - 17.6}Q${cx - 5} ${cy - 15.4} ${cx - 9} ${cy - 13.4}Q${cx - 16} ${cy - 11} ${cx - 17.5} ${cy - 3.6}Q${cx - 20} ${cy - 1.4} ${cx - 22.5} ${cy - 3}Z" fill="${C.leafLight}" stroke="${C.line}" stroke-width="1.2" stroke-linejoin="round"/>`;
    s += `<circle cx="${cx - 17}" cy="${cy - 11}" r="1.1" fill="#e4f3c8"/><circle cx="${cx - 12.5}" cy="${cy - 14.6}" r=".9" fill="#e4f3c8"/>`;
    s += A.sprout(cx + 17, cy - 9.5, .72, {});
    s += A.flower(cx + 19.5, cy + 10, 3.4, { petal: '#fde2da', center: C.coin, sw: .8 });
    s += A.clover(cx - 19, cy + 16.5, 3.6, { fill: C.leafLight });
    return A.svg(56, 56, s);
  }

  // ------------------------------------------------------------ MAR-ART-05 launcher
  // base 64x64, pivot (32,30) = launcher(); radish pot with a face and a leaf tuft, never rotates
  function launcherBase(mood = 'smile') {
    const px = 32, py = 30;
    const body = A.uid('lb'), topg = A.uid('lt'), sock = A.uid('lk'), sh = A.uid('ls');
    let s = `<defs>${A.lin(body, [[0, '#f8c0b2'], [.45, '#ec8f80'], [1, '#c9655a']], 0, 0, 1, 0)}
      ${A.rad(topg, [[0, '#fffdf6'], [.7, '#fbf0dc'], [1, '#efdcbc']], .4, .35, .7)}
      ${A.rad(sock, [[0, '#4a3020'], [1, '#7a5636']], .5, .4, .6)}${A.blurFilter(sh, 1.6)}</defs>`;
    s += `<ellipse cx="${px + 1}" cy="${py + 28.5}" rx="25" ry="4.6" fill="${C.ink}" opacity=".24" filter="url(#${sh})"/>`;
    // radish leaves fanning out behind the pot
    s += A.leaf(px - 10, py + 1, 19, -148, { fill: C.leafMid, sw: 1.5 });
    s += A.leaf(px + 10, py + 1, 19, -32, { fill: C.leafMid, sw: 1.5 });
    s += A.leaf(px - 5, py - 1, 17, -116, { fill: C.leafLight, sw: 1.5 });
    s += A.leaf(px + 5, py - 1, 17, -64, { fill: C.leafLight, sw: 1.5 });
    // pot body
    const bodyD = `M${px - 25} ${py + 5}C${px - 25.5} ${py + 15} ${px - 22} ${py + 26} ${px} ${py + 26.5}C${px + 22} ${py + 26} ${px + 25.5} ${py + 15} ${px + 25} ${py + 5}Z`;
    s += `<path d="${bodyD}" fill="${C.line}" opacity=".35" transform="translate(0 1.6)"/>`;
    s += `<path d="${bodyD}" fill="url(#${body})" stroke="${C.line}" stroke-width="2" stroke-linejoin="round"/>`;
    s += `<path d="M${px - 21} ${py + 10}C${px - 21} ${py + 15} ${px - 19} ${py + 19} ${px - 16} ${py + 21.5}" fill="none" stroke="#fff" stroke-opacity=".6" stroke-width="2.2" stroke-linecap="round"/>`;
    // tiny root hairs at the bottom
    s += `<path d="M${px - 4} ${py + 26.3}q-1.2 2.6 -3.4 3.4M${px + 5} ${py + 26.2}q1 2.4 3 3" fill="none" stroke="${C.line}" stroke-width="1.1" stroke-linecap="round"/>`;
    // cream top (radish flesh) with the socket the barrel turns in
    s += `<ellipse cx="${px}" cy="${py + 5}" rx="25" ry="9" fill="url(#${topg})" stroke="${C.line}" stroke-width="2"/>`;
    s += `<ellipse cx="${px}" cy="${py + 5}" rx="22.4" ry="7" fill="none" stroke="#f2b9ab" stroke-opacity=".7" stroke-width="1.2"/>`;
    s += `<ellipse cx="${px}" cy="${py + 1.6}" rx="12.4" ry="5.4" fill="url(#${sock})" stroke="${C.line}" stroke-width="1.3"/>`;
    s += `<path d="M${px - 9} ${py + 3.4}A11 4.6 0 0 0 ${px + 9} ${py + 3.4}" fill="none" stroke="#fff" stroke-opacity=".35" stroke-width="1"/>`;
    // face
    s += A.face(px, py + 16.5, 1.18, mood);
    return A.svg(64, 64, s);
  }
  // barrel 52x76, pivot (26,60); local -y is the aim direction (rotation = aim angle + PI/2)
  function launcherBarrel() {
    const px = 26, py = 60;
    const tube = A.uid('bt'), tf = A.uid('bf'), tc = A.uid('bc'), bore = A.uid('bo'), band = A.uid('bb'), cap = A.uid('bp');
    const tubeD = `M${px - 11.5} ${py + 2}L${px - 15} ${py - 40}H${px + 15}L${px + 11.5} ${py + 2}A11.5 11.5 0 0 1 ${px - 11.5} ${py + 2}Z`;
    let s = `<defs><linearGradient id="${tube}" x1="0" x2="1"><stop offset="0" stop-color="${W.l4}"/><stop offset=".3" stop-color="#fdf0d6"/><stop offset=".55" stop-color="${W.l2}"/><stop offset="1" stop-color="${W.edge}"/></linearGradient>
      ${A.woodFilter(tf, { seed: 13, alpha: .22, fx: .3, fy: .02 })}<clipPath id="${tc}"><path d="${tubeD}"/></clipPath>
      ${A.rad(bore, [[0, '#5a3a22'], [.75, '#4a2e1b'], [1, '#3a2414']])}${A.lin(band, [[0, '#f9b6a8'], [.5, '#ec8f80'], [1, '#c9655a']], 0, 0, 1, 0)}
      ${A.rad(cap, [[0, '#fffaf0'], [.6, '#f6e2bd'], [1, '#e0bd85']], .4, .35, .7)}</defs>`;
    // soft cast shadow so the tube floats a little above the pot
    s += `<path d="${tubeD}" fill="${C.ink}" opacity=".18" transform="translate(1.6 2.4)"/>`;
    s += `<path d="${tubeD}" fill="url(#${tube})"/><g clip-path="url(#${tc})"><rect x="0" y="0" width="52" height="76" fill="#000" filter="url(#${tf})"/>` +
      `<rect x="${px - 15}" y="${py - 31}" width="30" height="6" fill="url(#${band})"/><path d="M${px - 15} ${py - 29.6}H${px + 15}" stroke="#fff" stroke-opacity=".55" stroke-width="1"/>` +
      `<rect x="${px - 15}" y="${py - 9}" width="30" height="4.5" fill="${C.leafMid}"/><path d="M${px - 15} ${py - 8}H${px + 15}" stroke="#fff" stroke-opacity=".5" stroke-width=".9"/></g>`;
    s += `<path d="M${px - 15} ${py - 31}H${px + 15}M${px - 15} ${py - 25}H${px + 15}M${px - 15} ${py - 9}H${px + 15}M${px - 15} ${py - 4.5}H${px + 15}" stroke="${C.line}" stroke-opacity=".7" stroke-width="1"/>`;
    s += `<path d="M${px - 8.4} ${py - 2}L${px - 10.6} ${py - 22}" stroke="#fff" stroke-opacity=".55" stroke-width="2" stroke-linecap="round"/>`;
    s += `<path d="${tubeD}" fill="none" stroke="${C.line}" stroke-width="2" stroke-linejoin="round"/>`;
    // bore: where the loaded marble sits (seat = 38 px along the aim)
    s += `<circle cx="${px}" cy="${py - 38}" r="15.2" fill="url(#${bore})" stroke="${C.line}" stroke-width="1.4"/>`;
    // trunnion cap with a tiny sprout
    s += `<circle cx="${px}" cy="${py}" r="8.6" fill="url(#${cap})" stroke="${C.line}" stroke-width="1.7"/>`;
    s += A.leaf(px, py + .4, 7.4, -145, { fill: C.leafLight, sw: 1.1 }) + A.leaf(px, py + .4, 7.8, -35, { fill: C.leafMid, sw: 1.1 });
    s += `<circle cx="${px}" cy="${py + .6}" r="1.5" fill="${C.leafMid}" stroke="${C.line}" stroke-width=".8"/>`;
    return A.svg(52, 76, s);
  }
  // muzzle ring 52x76, same pivot; drawn after the loaded marble
  function launcherMuzzle() {
    const px = 26, py = 60, cy = py - 38;
    const g = A.uid('mz');
    let s = `<defs>${A.lin(g, [[0, '#fff6e2'], [.5, '#f2d6a6'], [1, '#d8ab70']])}</defs>`;
    s += `<path d="${ringD(px, cy, 19.6, 15.7)}" fill-rule="evenodd" fill="${C.line}" opacity=".25" transform="translate(.8 1.6)"/>`;
    s += `<path d="${ringD(px, cy, 19.4, 15.9)}" fill-rule="evenodd" fill="url(#${g})" stroke="${C.line}" stroke-width="1.7"/>`;
    s += `<path d="M${r2(px - 17.7 * Math.cos(30 * deg))} ${r2(cy - 17.7 * Math.sin(30 * deg))}A17.7 17.7 0 0 1 ${r2(px + 17.7 * Math.cos(60 * deg))} ${r2(cy - 17.7 * Math.sin(60 * deg))}" fill="none" stroke="#fff" stroke-opacity=".85" stroke-width="1.3" stroke-linecap="round"/>`;
    for (const sx of [-1, 1]) s += A.rivet(px + sx * 17.6, cy + 1.5, 1.9, { flower: true });
    return A.svg(52, 76, s);
  }
  // next-marble cup 52x28, anchor (32,8) = launcher() + CRADLE(46,7); next marble centre = anchor + (0,2)
  function cupBack() {
    const sx = 32, sy = 8;
    const arm = A.uid('ca'), bowl = A.uid('cb'), sh = A.uid('cs');
    let s = `<defs>${A.lin(arm, [[0, W.hi], [.5, W.l2], [1, W.l4]])}${A.lin(bowl, [[0, '#d7ecef', .9], [1, '#f4fbfb', .75]])}${A.blurFilter(sh, 1.2)}</defs>`;
    s += `<ellipse cx="${sx + 1}" cy="${sy + 16.5}" rx="14" ry="3.4" fill="${C.ink}" opacity=".2" filter="url(#${sh})"/>`;
    // wooden arm bolted to the pot's right shoulder
    s += `<path d="M3 ${sy + 5.5}Q10 ${sy + 3} ${sx - 13} ${sy + 6}L${sx - 12} ${sy + 11}Q10 ${sy + 9.5} 4 ${sy + 11.5}Z" fill="url(#${arm})" stroke="${C.line}" stroke-width="1.5" stroke-linejoin="round"/>`;
    s += A.rivet(7.5, sy + 8.4, 1.8);
    s += A.leaf(14, sy + 5.2, 6.4, -70, { fill: C.leafLight, sw: 1 });
    // glass bowl, back half (the marble sits in front of it)
    s += `<ellipse cx="${sx}" cy="${sy + 7}" rx="15" ry="8.2" fill="url(#${bowl})" stroke="${C.line}" stroke-width="1.5"/>`;
    s += `<ellipse cx="${sx}" cy="${sy + 5.4}" rx="12.6" ry="5.4" fill="#5b7f86" opacity=".16"/>`;
    return A.svg(52, 28, s);
  }
  function cupFront() {
    const sx = 32, sy = 8;
    const glass = A.uid('cg');
    let s = `<defs>${A.lin(glass, [[0, '#eef9fb', .3], [1, '#cfe7ec', .62]])}</defs>`;
    const front = `M${sx - 15} ${sy + 7}A15 8.2 0 0 0 ${sx + 15} ${sy + 7}Q${sx + 14} ${sy + 10.2} ${sx} ${sy + 10.6}Q${sx - 14} ${sy + 10.2} ${sx - 15} ${sy + 7}Z`;
    s += `<path d="${front}" fill="url(#${glass})"/>`;
    s += `<path d="M${sx - 15} ${sy + 7}A15 8.2 0 0 0 ${sx + 15} ${sy + 7}" fill="none" stroke="${C.line}" stroke-width="1.6"/>`;
    s += `<path d="M${sx - 14.6} ${sy + 7.3}Q${sx} ${sy + 11.4} ${sx + 14.6} ${sy + 7.3}" fill="none" stroke="#fff" stroke-opacity=".9" stroke-width="1.1" stroke-linecap="round"/>`;
    s += `<path d="M${sx - 10} ${sy + 11.6}Q${sx - 7} ${sy + 13.8} ${sx - 2.5} ${sy + 14.2}" fill="none" stroke="#fff" stroke-opacity=".85" stroke-width="1.5" stroke-linecap="round"/>`;
    s += A.sparkle(sx + 10.5, sy + 11.2, 1.8, '#fff', { opacity: .95 });
    return A.svg(52, 28, s);
  }
  // little paper tag behind the engine's 「下一颗」 (9 px) label
  function nextTag() { // 36x16 at cradle + (23,-11)
    let s = `<path d="M5.6 1.4H33.4Q35 1.4 35 3V12.4Q35 14 33.4 14H5.6L1.2 7.7Z" fill="${C.line}" opacity=".3" transform="translate(0 1.2)"/>`;
    s += `<path d="M5.6 1.4H33.4Q35 1.4 35 3V12.4Q35 14 33.4 14H5.6L1.2 7.7Z" fill="#fffaf0" stroke="${C.line}" stroke-width="1.2" stroke-linejoin="round"/>`;
    s += `<circle cx="5.4" cy="7.7" r="1.25" fill="#e0cbaa" stroke="${C.line}" stroke-width=".6"/>`;
    s += `<path d="M8 3.6H32.6" stroke="#fff" stroke-width=".9" stroke-linecap="round"/>`;
    return A.svg(36, 16, s);
  }

  // ------------------------------------------------------------ MAR-ART-06 marbles 32x32 (rolling surface) + fixed gloss
  function symbol(kind, x, y, fill, edge) {
    if (kind === 'ring') {
      return `<circle cx="${x}" cy="${y}" r="4.5" fill="none" stroke="${edge}" stroke-opacity=".55" stroke-width="4.9"/><circle cx="${x}" cy="${y}" r="4.5" fill="none" stroke="${fill}" stroke-width="2.7"/>`;
    }
    let shape = '';
    if (kind === 'diamond') shape = `<path d="M${x} ${y - 6.4}L${x + 5.3} ${y}L${x} ${y + 6.4}L${x - 5.3} ${y}Z"/>`;
    if (kind === 'trefoil') {
      for (const a of [-90, 30, 150]) shape += `<circle cx="${r2(x + Math.cos(a * deg) * 3.2)}" cy="${r2(y + Math.sin(a * deg) * 3.2)}" r="2.85"/>`;
      shape += `<circle cx="${x}" cy="${y}" r="1.8"/>`;
    }
    if (kind === 'star') {
      const r = 6.6, k = .27 * r;
      shape = `<path d="M${x} ${r2(y - r)}Q${r2(x + k)} ${r2(y - k)} ${r2(x + r)} ${y}Q${r2(x + k)} ${r2(y + k)} ${x} ${r2(y + r)}Q${r2(x - k)} ${r2(y + k)} ${r2(x - r)} ${y}Q${r2(x - k)} ${r2(y - k)} ${x} ${r2(y - r)}Z"/>`;
    }
    if (kind === 'crescent') {
      // outer circle r 6 at (x-.6, y); bite r 4.9 at (x+2.5, y-1.7)
      const [ox, oy, R, bx, by, b] = [x - .7, y + .2, 6, x + 2.4, y - 1.8, 4.8];
      const dx = bx - ox, dy = by - oy, d = Math.hypot(dx, dy), a = (R * R - b * b + d * d) / (2 * d), h = Math.sqrt(R * R - a * a);
      const mx = ox + a * dx / d, my = oy + a * dy / d;
      const p1 = [mx + h * dy / d, my - h * dx / d], p2 = [mx - h * dy / d, my + h * dx / d];
      shape = `<path d="M${r2(p1[0])} ${r2(p1[1])}A${R} ${R} 0 1 1 ${r2(p2[0])} ${r2(p2[1])}A${b} ${b} 0 0 0 ${r2(p1[0])} ${r2(p1[1])}Z"/>`;
    }
    if (kind === 'dots') for (const a of [-90, 30, 150]) shape += `<circle cx="${r2(x + Math.cos(a * deg) * 3.9)}" cy="${r2(y + Math.sin(a * deg) * 3.9)}" r="2.35"/>`;
    return `<g fill="${edge}" stroke="${edge}" stroke-width="2" stroke-linejoin="round" opacity=".55">${shape}</g><g fill="${fill}">${shape}</g>`;
  }
  // radially symmetric surface: safe to rotate with the roll
  function marbleSurface(i, x = 16, y = 16) {
    const m = MARBLES[i], id = A.uid('ms');
    const core = mix(m.light, m.base, .5);
    let s = `<defs>${A.rad(id, [[0, core], [.5, m.base], [.84, m.base], [1, m.dark]])}</defs>`;
    s += `<circle cx="${x}" cy="${y}" r="14.7" fill="url(#${id})" stroke="${C.line}" stroke-width="1.6"/>`;
    s += symbol(m.sym, x, y, '#fffaf0', m.dark);
    return s;
  }
  function marble(i) { return A.svg(32, 32, marbleSurface(i)); }
  // fixed light sheet: bottom-right shade, top-left glow, bounce rim, jelly gloss; never rotates
  function glossLayer(x = 16, y = 16) {
    const clip = A.uid('gc'), sh = A.uid('gs'), lt = A.uid('gl');
    const R = 14.7;
    let s = `<defs><clipPath id="${clip}"><circle cx="${x}" cy="${y}" r="${R - .4}"/></clipPath>
      ${A.rad(sh, [[0, C.ink, 0], [.58, C.ink, 0], [1, C.ink, .36]], .36, .32, .78)}
      ${A.rad(lt, [[0, '#fff', .5], [1, '#fff', 0]], .32, .28, .48)}</defs>`;
    s += `<g clip-path="url(#${clip})"><rect x="${x - R}" y="${y - R}" width="${2 * R}" height="${2 * R}" fill="url(#${sh})"/><rect x="${x - R}" y="${y - R}" width="${2 * R}" height="${2 * R}" fill="url(#${lt})"/></g>`;
    s += `<path d="M${r2(x + R * .66)} ${r2(y + R * .12)}A${r2(R * .68)} ${r2(R * .68)} 0 0 1 ${r2(x + R * .06)} ${r2(y + R * .68)}" fill="none" stroke="#fff" stroke-width="1.5" stroke-linecap="round" opacity=".4"/>`;
    s += `<ellipse cx="${r2(x - R * .35)}" cy="${r2(y - R * .41)}" rx="${r2(R * .35)}" ry="${r2(R * .2)}" transform="rotate(-38 ${r2(x - R * .35)} ${r2(y - R * .41)})" fill="#fff" opacity=".85"/>`;
    s += A.dot(x + R * .05, y - R * .63, 1.2, '#fff', .92);
    return s;
  }
  function marbleGloss() { return A.svg(32, 32, glossLayer()); }

  // ------------------------------------------------------------ MAR-ART-07 special overlays 32x32 (over the colour surface, under the gloss)
  function specialLayer(kind, x = 16, y = 16) {
    const badge = A.uid('sb');
    let s = `<defs>${A.rad(badge, [[0, '#fffdf6'], [1, '#f6ead2']], .4, .35, .7)}</defs>`;
    if (kind === 'freeze') {
      // frosty crust on the rim
      s += `<circle cx="${x}" cy="${y}" r="13.2" fill="none" stroke="#f2fbff" stroke-opacity=".55" stroke-width="2.6" stroke-dasharray="7 3 3 4"/>`;
      s += A.sparkle(x - 10.2, y + 7.6, 2.3, '#ffffff') + A.sparkle(x + 10.6, y - 7, 2, '#ffffff') + A.sparkle(x + 8.6, y + 10, 1.6, '#ffffff');
    }
    if (kind === 'retro') {
      s += `<circle cx="${x}" cy="${y}" r="12.6" fill="none" stroke="#fffaf0" stroke-opacity=".6" stroke-width="1.3" stroke-dasharray="2.2 3.2"/>`;
    }
    if (kind === 'bomb') {
      s += `<circle cx="${x}" cy="${y}" r="12.6" fill="none" stroke="#fff3d6" stroke-opacity=".55" stroke-width="1.3" stroke-dasharray="1 2.6" stroke-linecap="round"/>`;
    }
    s += `<circle cx="${x}" cy="${y + .6}" r="8.8" fill="${C.line}" opacity=".3"/>`;
    s += `<circle cx="${x}" cy="${y}" r="8.6" fill="url(#${badge})" stroke="${C.line}" stroke-width="1.3"/>`;
    if (kind === 'bomb') {
      const bb = A.uid('bm');
      s += `<defs>${A.rad(bb, [[0, '#8b6a52'], [.6, '#5b3d27'], [1, '#3e2a1c']], .38, .34, .7)}</defs>`;
      s += `<path d="M${x + 1.6} ${y - 3.6}q1.8 -2.2 3.6 -2.6" fill="none" stroke="#8a6440" stroke-width="1.3" stroke-linecap="round"/>`;
      s += `<rect x="${x + .1}" y="${y - 4.6}" width="3" height="2.4" rx=".7" transform="rotate(35 ${x + 1.6} ${y - 3.4})" fill="#c9a24a" stroke="${C.line}" stroke-width=".7"/>`;
      s += `<circle cx="${x - .7}" cy="${y + 1.2}" r="4.6" fill="url(#${bb})" stroke="${C.line}" stroke-width=".9"/>`;
      s += `<ellipse cx="${x - 2.3}" cy="${y - .5}" rx="1.4" ry=".8" transform="rotate(-35 ${x - 2.3} ${y - .5})" fill="#fff" opacity=".75"/>`;
      s += A.sparkle(x + 5.8, y - 6.6, 3.2, C.butter, { stroke: '#d98a52', sw: .6 }) + A.dot(x + 5.8, y - 6.6, .8, '#fff');
    }
    if (kind === 'freeze') {
      let arms = '';
      for (let k = 0; k < 6; k++) {
        const a = k * 60 * deg, ex = x + Math.cos(a) * 5.6, ey = y + Math.sin(a) * 5.6;
        const bx = x + Math.cos(a) * 3.6, by = y + Math.sin(a) * 3.6;
        arms += `M${x} ${y}L${r2(ex)} ${r2(ey)}`;
        for (const sgn of [-1, 1]) arms += `M${r2(bx)} ${r2(by)}L${r2(bx + Math.cos(a + sgn * 50 * deg) * 2)} ${r2(by + Math.sin(a + sgn * 50 * deg) * 2)}`;
      }
      s += `<path d="${arms}" fill="none" stroke="#5d8fa8" stroke-width="1.5" stroke-linecap="round"/>`;
      s += `<circle cx="${x}" cy="${y}" r="1.3" fill="#d7f0fb" stroke="#5d8fa8" stroke-width=".8"/>`;
    }
    if (kind === 'retro') {
      // snail-shell spiral winding outward counter-clockwise, arrow head at the outer end
      const N = 48, span = 1.5 * Math.PI * 2, r0 = .7, r1 = 5.5, a0 = 30 * deg, pts = [];
      for (let i = 0; i <= N; i++) {
        const t = i / N, a = a0 - t * span, r = r0 + (r1 - r0) * t;
        pts.push([x + Math.cos(a) * r, y + Math.sin(a) * r]);
      }
      const [ex, ey] = pts[N], [qx, qy] = pts[N - 3];
      let tx = ex - qx, ty = ey - qy;
      const tl = Math.hypot(tx, ty); tx /= tl; ty /= tl;
      s += `<path d="M${pts.slice(0, N - 2).map(p => `${r2(p[0])} ${r2(p[1])}`).join('L')}" fill="none" stroke="#3f8a72" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>`;
      const bx = ex - tx * .6, by = ey - ty * .6;
      s += `<path d="M${r2(bx + tx * 2.6)} ${r2(by + ty * 2.6)}L${r2(bx - ty * 2.3 - tx * .9)} ${r2(by + tx * 2.3 - ty * .9)}L${r2(bx + ty * 2.3 - tx * .9)} ${r2(by - tx * 2.3 - ty * .9)}Z" fill="#3f8a72" stroke="#3f8a72" stroke-width=".7" stroke-linejoin="round"/>`;
    }
    return s;
  }
  function special(kind) { return A.svg(32, 32, specialLayer(kind)); }

  // ------------------------------------------------------------ MAR-ART-08 effects (white, tint with modulate)
  function fxPop(f) { // 40x40, 4 frames
    const c = 20;
    let s = '';
    const R = [5, 10.5, 14.5, 17.5][f], a = [1, .95, .7, .38][f];
    if (f === 0) {
      const g = A.uid('fp');
      s += `<defs>${A.rad(g, [[0, '#fff', 1], [.5, '#fff', .75], [1, '#fff', 0]])}</defs><circle cx="${c}" cy="${c}" r="11" fill="url(#${g})"/>`;
      s += A.sparkle(c, c, 7.5, '#fff');
    } else {
      s += `<circle cx="${c}" cy="${c}" r="${R - 2}" fill="none" stroke="#fff" stroke-opacity="${r2(a * .55)}" stroke-width="${[0, 2, 1.4, .9][f]}"/>`;
    }
    for (let k = 0; k < 6; k++) {
      const ang = (k * 60 - 90 + f * 8) * deg, rr = R + (f ? 0 : 3);
      const size = [2.8, 4, 3.2, 2][f] * (k % 2 ? .75 : 1);
      s += A.sparkle(c + Math.cos(ang) * rr, c + Math.sin(ang) * rr, size, '#fff', { opacity: a });
      if (f >= 1) s += A.dot(c + Math.cos(ang + 30 * deg) * (rr * .78), c + Math.sin(ang + 30 * deg) * (rr * .78), [0, 1.3, 1, .8][f], '#fff', a * .9);
    }
    return A.svg(40, 40, s);
  }
  function fxBlast(f) { // 80x80, 4 frames: puffy shock ring for the bomb marble
    const c = 40, R = [13, 24, 32, 37][f], a = [1, .9, .62, .32][f];
    let s = '';
    const g = A.uid('fb');
    if (f === 0) s += `<defs>${A.rad(g, [[0, '#fff', 1], [.6, '#fff', .8], [1, '#fff', 0]])}</defs><circle cx="${c}" cy="${c}" r="20" fill="url(#${g})"/>`;
    // puff ring: overlapping circles along the radius
    const n = 12, pr = [6.5, 7.5, 6, 4.2][f];
    let puffs = '';
    for (let k = 0; k < n; k++) {
      const ang = (k / n * 360 + f * 7) * deg;
      puffs += `<circle cx="${r2(c + Math.cos(ang) * R)}" cy="${r2(c + Math.sin(ang) * R)}" r="${r2(pr * (k % 2 ? .82 : 1))}"/>`;
    }
    s += `<g fill="#fff" opacity="${a}">${puffs}</g>`;
    s += `<g fill="#e9eef2" opacity="${r2(a * .7)}" transform="translate(${r2(c * .06)} ${r2(c * .06)}) scale(.94)">${puffs}</g>`;
    if (f < 3) s += `<circle cx="${c}" cy="${c}" r="${R - pr - 1}" fill="none" stroke="#fff" stroke-opacity="${r2(a * .6)}" stroke-width="1.6"/>`;
    for (let k = 0; k < 4; k++) {
      const ang = (k * 90 + 45 + f * 10) * deg, rr = R + pr + 4;
      if (f > 0) s += A.sparkle(c + Math.cos(ang) * rr, c + Math.sin(ang) * rr, [0, 4.5, 3.6, 2.4][f], '#fff', { opacity: a });
    }
    return A.svg(80, 80, s);
  }
  function fxFrost(f) { // 48x48, 2 frames: forming / full snowflake
    const c = 24, R = f ? 19 : 11, sw = f ? 2.4 : 1.8;
    let arms = '';
    for (let k = 0; k < 6; k++) {
      const a = (k * 60 - 90) * deg;
      arms += `M${c} ${c}L${r2(c + Math.cos(a) * R)} ${r2(c + Math.sin(a) * R)}`;
      for (const t of f ? [.45, .72] : [.6]) {
        const bx = c + Math.cos(a) * R * t, by = c + Math.sin(a) * R * t, bl = R * (f ? .24 : .3);
        for (const sg of [-1, 1]) arms += `M${r2(bx)} ${r2(by)}L${r2(bx + Math.cos(a + sg * 45 * deg) * bl)} ${r2(by + Math.sin(a + sg * 45 * deg) * bl)}`;
      }
    }
    let s = `<path d="${arms}" fill="none" stroke="#d7e3ea" stroke-width="${sw + 1.6}" stroke-linecap="round" stroke-linejoin="round" opacity=".7"/>`;
    s += `<path d="${arms}" fill="none" stroke="#fff" stroke-width="${sw}" stroke-linecap="round" stroke-linejoin="round"/>`;
    s += `<path d="M${c} ${c - 4.6}L${c + 4} ${c - 2.3}V${c + 2.3}L${c} ${c + 4.6}L${c - 4} ${c + 2.3}V${c - 2.3}Z" fill="#fff" stroke="#d7e3ea" stroke-width="1"/>`;
    if (f) for (let k = 0; k < 6; k++) { const a = (k * 60 - 60) * deg; s += A.sparkle(c + Math.cos(a) * 21, c + Math.sin(a) * 21, 2.2, '#fff'); }
    else s += A.sparkle(c + 13, c - 11, 2.4, '#fff') + A.sparkle(c - 12, c + 12, 2, '#fff');
    return A.svg(48, 48, s);
  }

  // ------------------------------------------------------------ catalogue (drives the export page and the manifest)
  function assets() {
    const out = [];
    const add = (name, w, h, svg, data) => out.push({ name, w, h, svg, data: data || {} });
    add('cabinet_frame', 480, 400, cabinet(), { id: 'MAR-UI-01', place: T(0, 0), layer: 'frame', note: '整窗机框。窗口 FIELD(13,56,454,283) r12 全透明（只有内阴影的半透明边），画在场地、珠子、发射器、特效之上，HUD 底板与文字之下。顶部有一条浅凹槽放三块 HUD 底板，底栏中间 (228,355,86,29) 有进度凹槽；右下角 GRIP(446,370,24,22) 是素面凹槽，留给缩放手柄。' });
    add('hud_plaque', 162, 50, hudPlaque(), { id: 'MAR-UI-02', visible: '158,44', pad: '2,2,2,4', slice: '16,16,34,16', content: '10,4,24,4', stretch: 'stretch', place: T(16, 5), note: '关卡名牌：第一行标题「连珠小径」，第二行「第 X 关 · 地图名」。右上和纸胶带、右下三叶草都在切边内。' });
    add('hud_notice', 164, 48, hudNotice(false), { id: 'MAR-UI-02', visible: '160,44', pad: '2,2,2,2', slice: '16,16,16,16', content: '6,4,6,4', stretch: 'stretch', place: T(179, 5), note: '提示凹槽：ArcadeGuide 两行提示 / 反馈。' });
    add('hud_notice_loud', 164, 48, hudNotice(true), { id: 'MAR-UI-02', visible: '160,44', pad: '2,2,2,2', slice: '16,16,16,16', content: '6,4,6,4', stretch: 'stretch', place: T(179, 5), note: '提示凹槽高亮态（feedback / 危险提示 loud=true 时）。' });
    add('hud_score', 124, 50, hudScore(), { id: 'MAR-UI-02', visible: '120,44', pad: '2,2,2,4', slice: '34,16,16,16', content: '34,3,8,3', stretch: 'stretch', place: T(344, 5), coin: T(360, 27), note: '奶白珐琅计分窗：左侧金币杯中心 (360,27) 作为飞金币目标；分数与「最高 N 关」由引擎画。' });
    add('hud_progress', 90, 33, hudProgress(), { id: 'MAR-UI-03', visible: '86,29', pad: '2,2,2,2', slice: '12,12,12,12', content: '6,3,5,3', stretch: 'stretch', place: T(228, 355), note: '底栏中间进度凹槽：波次圆点 + 剩余珠数。' });
    for (const k of ['done', 'now', 'todo']) add(`wave_pip_${k}`, 12, 12, wavePip(k), { id: 'MAR-UI-03', anchor: T(6, 6), place: 'center (252 + 10.5*i - 5.25*(n-1), 369.5)', note: { done: '已清空的波次。', now: '当前波次。', todo: '未到的波次。' }[k] });
    add('hud_count_icon', 18, 12, countIcon(), { id: 'MAR-UI-03', anchor: T(9, 6), place: 'center (283,369.5)', note: '剩余珠数图标（三颗小珠）。数字由引擎画在右侧。' });
    for (const k of Object.keys(BANNERS)) add(`banner_${k}`, 260, 56, banner(k), { id: 'MAR-UI-04', slice: '46,0,46,0', stretch: 'stretch', place: T(110, 98), text: T(240, 130), note: { leaf: '关卡 / 波次开始（level、stage）。', wheat: '波次清空 / 通关（clear）。', rose: '危险（warn）。', sky: '冰封（freeze）。', lilac: '回溯（retro）。' }[k] });
    add('danger_glow', 454, 283, dangerGlow(), { id: 'MAR-UI-05', place: T(13, 56), note: '危险暖光晕，透明中心。alpha = smoothstep(0.72,1,danger) × (0.75 + 0.25 × 呼吸)。' });
    for (const k of Object.keys(THEMES)) add(`meadow_${k}`, 454, 283, meadow(k), { id: 'MAR-ART-01', place: T(13, 56), note: { spring: '春日草坪：s_curve、wave 模板。', moss: '苔藓林地：moss_loop、spiral 模板。', dusk: '黄昏花坡：double_arc 模板。' }[k] });
    add('track_strip', 128, 48, trackStrip(), { id: 'MAR-ART-02', tile: 'x', width: '48', note: '轨道条，横向无缝（周期 128）。Line2D width 48，texture_mode TILE，texture_repeat ENABLED。' });
    add('start_burrow', 52, 52, startBurrow(), { id: 'MAR-ART-03', anchor: T(26, 27), place: 'point_at(0) - tangent(0) * 10', note: '起点土洞：洞口中心 = anchor，固定朝向不旋转（光向保持左上），珠子从洞里往任意方向出来。' });
    for (const f of [0, 1]) add(`end_hole_${f}`, 56, 56, endHole(f === 1), { id: 'MAR-ART-04', anchor: T(28, 25), frames: '2', place: 'point_at(length) + tangent(length) * 6', note: f ? '危险帧：洞里暖光 + 一对偷看的眼睛。' : '平静帧。' });
    add('launcher_base', 64, 64, launcherBase(), { id: 'MAR-ART-05', pivot: T(32, 30), place: 'launcher()', note: '萝卜墩底座，不旋转。pivot = launcher()，关卡里 x 在 214..266 之间。' });
    add('launcher_barrel', 52, 76, launcherBarrel(), { id: 'MAR-ART-05', pivot: T(26, 60), place: 'launcher() - direction * recoil_offset()', rotate: 'aim_angle + PI/2', note: '炮管，枪口朝上为 0°。座位（BEAD_SEAT 38）在 pivot 上方 38 px，底下的深色凹位就是装弹位。' });
    add('launcher_muzzle', 52, 76, launcherMuzzle(), { id: 'MAR-ART-05', pivot: T(26, 60), place: 'same transform as launcher_barrel', rotate: 'aim_angle + PI/2', note: '枪口圈，画在装填珠之后（BARREL_MOUTH 38）。' });
    add('launcher_cup_back', 52, 28, cupBack(), { id: 'MAR-ART-05', anchor: T(32, 8), place: 'cradle_point() = launcher() + CRADLE(46,7)', note: '下一颗的玻璃杯后半 + 木支架，画在下一颗珠子之前。' });
    add('launcher_cup_front', 52, 28, cupFront(), { id: 'MAR-ART-05', anchor: T(32, 8), place: 'cradle_point() = launcher() + CRADLE(46,7)', note: '玻璃杯前沿，画在下一颗珠子之后。' });
    add('launcher_next_tag', 36, 16, nextTag(), { id: 'MAR-ART-05', anchor: T(5, 11), place: 'cradle_point() + (28,0)', text: 'cradle_point() + (28,0) 9 px 基线', note: '「下一颗」小纸签底。' });
    MARBLES.forEach((m, i) => add(`marble_${m.key}`, 32, 32, marble(i), { id: 'MAR-ART-06', color: String(i), anchor: T(16, 16), rotate: 'roll', note: `${m.cn}（COLORS[${i}]）+ 色弱符号「${{ ring: '圆环', diamond: '菱形', trefoil: '三叶', star: '四角星', crescent: '月牙', dots: '三点' }[m.sym]}」。会随滚动旋转。` }));
    add('marble_gloss', 32, 32, marbleGloss(), { id: 'MAR-ART-06', anchor: T(16, 16), note: '固定高光层：每颗珠子最后叠一次，不旋转。' });
    SPECIALS.forEach((k, i) => add(`marble_${k}`, 32, 32, special(k), { id: 'MAR-ART-07', special: String(i + 1), anchor: T(16, 16), note: { bomb: '爆裂（SPECIAL_BOMB=1）', freeze: '冰封（SPECIAL_FREEZE=2）', retro: '回溯（SPECIAL_RETRO=3）' }[k] + '：叠在该珠颜色底之上、高光之下，不旋转。' }));
    for (let f = 0; f < 4; f++) add(`fx_pop_${f}`, 40, 40, fxPop(f), { id: 'MAR-ART-08', anchor: T(20, 20), frames: '4', fps: '24', note: '消除闪光，白色，modulate 成珠子颜色。' });
    for (let f = 0; f < 4; f++) add(`fx_blast_${f}`, 80, 80, fxBlast(f), { id: 'MAR-ART-08', anchor: T(40, 40), frames: '4', fps: '20', note: '爆裂冲击环，白色，modulate 奶油黄 / 杏橙。' });
    for (let f = 0; f < 2; f++) add(`fx_frost_${f}`, 48, 48, fxFrost(f), { id: 'MAR-ART-08', anchor: T(24, 24), frames: '2', fps: '10', note: '冰封雪花，白色，modulate 淡蓝。' });
    return out;
  }

  root.MarbleArt = { G, W, MARBLES, SPECIALS, THEMES, BANNERS, mix, rand, cabinet, hudPlaque, hudNotice, hudScore, hudProgress, wavePip, countIcon, banner, dangerGlow, meadow, trackStrip, startBurrow, endHole, launcherBase, launcherBarrel, launcherMuzzle, cupBack, cupFront, nextTag, marble, marbleSurface, marbleGloss, glossLayer, special, specialLayer, fxPop, fxBlast, fxFrost, assets };
})(typeof window !== 'undefined' ? window : globalThis);
