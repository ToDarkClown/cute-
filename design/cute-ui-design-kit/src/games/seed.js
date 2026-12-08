// 丰收果园 / 接种子（play_pea）界面皮肤源：画框、顶部 HUD、底部状态条、丰收能量芽苞、横幅彩带。
// 只做外壳与 HUD；插画背景、篮子、种子等手绘素材保持原样。
// 全部是 @1x 逻辑像素的 SVG 字符串；坐标常量逐条对应 s5_seed_view.gd / s5_seed_paint.gd。
// 浏览器里挂在 window.SeedArt，依赖 src/art.js（window.Art）。
(function (root) {
  const A = root.Art, C = A.C;
  const r2 = v => Math.round(v * 100) / 100;
  const deg = Math.PI / 180;

  // ------------------------------------------------------------ geometry (from the game)
  const G = {
    WIN: [480, 400], FRAME_B: 7, FRAME_R: 16, OPEN_R: 10,
    STAGE: [10, 8, 132, 38], CARD_R: 12, TIMER: [240, 29], TIMER_R: 23, SCORE: [338, 8, 132, 38], SCORE_BAR: [392, 38.5, 66, 3],
    BAR: [12, 348, 456, 44], BAR_R: 16, CHIP: [24, 355, 34, 30], CHIP_R: 11,
    METER: { x0: 150, x1: 330, y: 374, cells: 9 },
    TOOLBAR: [348, 350, 120, 32], GRIP: [446, 370, 24, 22],
    BANNER: [240, 82], RIBBON: [140, 57, 200, 44],
  };
  const beadAt = i => {
    const t = i / (G.METER.cells - 1);
    return [G.METER.x0 + (G.METER.x1 - G.METER.x0) * t, G.METER.y + Math.sin(t * Math.PI * 2) * .9];
  };

  // ------------------------------------------------------------ palettes
  const W = { hi: '#fdecc9', l1: '#f4d6a3', l2: '#e8c086', l3: '#d9a86b', l4: '#c48f53', edge: '#9a6a3d' };
  const LEAFCAP = { light: '#d6e8b6', base: '#b0cf8b', dark: '#8db06a' };
  const RIB = {
    gold: { light: '#fff0c4', base: '#f6cf74', dark: '#dfa648', tail: '#e7b358', tailDark: '#c58b34', orn: 'sparkle' },
    leaf: { light: '#e2f1c6', base: '#b2d48b', dark: '#86ad62', tail: '#9cc177', tailDark: '#739a52', orn: 'flower' },
    rose: { light: '#ffe1d8', base: '#f3ab9b', dark: '#d9806f', tail: '#e6927f', tailDark: '#c26a59', orn: 'sparkle' },
  };

  // ------------------------------------------------------------ shared bits
  // cream paper card: lip shadow, grain, cream inner line, warm-brown outline
  function card(x, y, w, h, r, o = {}) {
    const g = A.uid('cd'), f = A.uid('cg');
    const lip = o.lip ?? 2.5;
    let s = `<defs>${A.lin(g, [[0, o.top || '#fffcf3'], [1, o.bot || '#f8ecd4']])}${A.grainFilter(f, { alpha: .12, seed: o.seed ?? 11 })}</defs>`;
    if (lip) s += `<path d="${A.rr(x, y + lip, w, h, r)}" fill="${o.lipColor || '#a9804f'}" opacity="${o.lipA ?? .45}"/>`;
    s += `<path d="${A.rr(x, y, w, h, r)}" fill="url(#${g})"/>`;
    s += `<path d="${A.rr(x, y, w, h, r)}" fill="#000" filter="url(#${f})"/>`;
    s += `<path d="${A.rr(x + 2.7, y + 2.7, w - 5.4, h - 5.4, Math.max(1, r - 2.7))}" fill="none" stroke="#fffdf7" stroke-opacity=".9" stroke-width="1.4"/>`;
    s += `<path d="${A.rr(x + .9, y + .9, w - 1.8, h - 1.8, Math.max(1, r - .9))}" fill="none" stroke="${C.line}" stroke-width="${o.sw ?? 1.8}"/>`;
    return s;
  }
  // recessed socket / groove on paper
  function well(x, y, w, h, r, o = {}) {
    const c = A.uid('wc'), f = A.uid('wb');
    let s = `<defs><clipPath id="${c}"><path d="${A.rr(x, y, w, h, r)}"/></clipPath>${A.blurFilter(f, o.blur ?? 1)}</defs>`;
    s += `<path d="${A.rr(x, y, w, h, r)}" fill="${o.fill || '#efe2c6'}"/>`;
    s += `<g clip-path="url(#${c})"><path d="M${x - 20} ${y - 20}H${x + w + 20}V${y + h + 20}H${x - 20}Z${A.rr(x, y, w, h, r)}" fill-rule="evenodd" fill="#7a5532" opacity="${o.shadeA ?? .3}" filter="url(#${f})" transform="translate(.6 1.3)"/></g>`;
    s += `<path d="${A.rr(x + .5, y + .5, w - 1, h - 1, Math.max(.5, r - .5))}" fill="none" stroke="${o.line || '#c8a97c'}" stroke-width="1"/>`;
    s += `<path d="M${r2(x + r)} ${r2(y + h + .6)}H${r2(x + w - r)}" stroke="#fff" stroke-opacity=".85" stroke-width="1" stroke-linecap="round"/>`;
    return s;
  }

  // ------------------------------------------------------------ SEED-UI-01 window frame
  // Thin honey-wood frame, 7 px band, inner opening r10, outer edge r16.
  // The square window corners are fully covered (wood + leaf-green photo corners), so the
  // painted backdrop never peeks out; the centre is transparent apart from a 4 px soft inner shadow.
  function capPath(px, py, ux, vy, L) {
    const k = 1.8, P = (a, b) => `${r2(px + ux * a)} ${r2(py + vy * b)}`;
    return `M${P(0, 0)}L${P(L - k, 0)}Q${P(L, 0)} ${P(L - k * .7, k * .7)}L${P(k * .7, L - k * .7)}Q${P(0, L)} ${P(0, L - k)}Z`;
  }
  function photoCorner(px, py, ux, vy, L, orn) {
    const g = A.uid('pc'), b = A.uid('pb');
    const d = capPath(px, py, ux, vy, L);
    let s = `<defs>${A.lin(g, [[0, LEAFCAP.light], [.55, LEAFCAP.base], [1, LEAFCAP.dark]], 0, 0, 1, 1)}${A.blurFilter(b, .7)}</defs>`;
    s += `<path d="${d}" fill="${C.ink}" opacity=".28" filter="url(#${b})" transform="translate(.7 1.1)"/>`;
    s += `<path d="${d}" fill="url(#${g})" stroke="${C.line}" stroke-width="1.3" stroke-linejoin="round"/>`;
    // cream inner line along the hypotenuse
    const a = L - 4.2, e = 1.3;
    s += `<path d="M${r2(px + ux * a)} ${r2(py + vy * e)}L${r2(px + ux * e)} ${r2(py + vy * a)}" stroke="#fffaf0" stroke-opacity=".8" stroke-width="1" stroke-linecap="round"/>`;
    const cx = px + ux * 5.3, cy = py + vy * 5.3;
    if (orn === 'leaf') {
      const ang = Math.atan2(-vy, -ux) / deg; // pointing into the window corner
      s += A.leaf(cx + ux * 1.6, cy + vy * 1.6, 5.4, ang, { fill: C.leafPale, sw: .7, vein: false });
    } else {
      s += A.flower(cx, cy, 3.9, { petal: orn === 'pink' ? '#ffd8d0' : '#fffaf0', center: C.coin, sw: .72 });
    }
    return s;
  }
  function frame() {
    const WW = 480, WH = 400, B = G.FRAME_B, RI = G.OPEN_R, RO = G.FRAME_R;
    const open = A.rr(B, B, WW - 2 * B, WH - 2 * B, RI);
    const band = A.uid('fb'), inside = A.uid('fi'), sh1 = A.uid('fs'), sh2 = A.uid('fs'), hl = A.uid('fh');
    let s = `<defs><clipPath id="${band}"><path d="M0 0H${WW}V${WH}H0Z${open}" clip-rule="evenodd"/></clipPath><clipPath id="${inside}"><path d="${open}"/></clipPath>` +
      `${A.blurFilter(sh1, 1.5)}${A.blurFilter(sh2, 3.6)}` +
      `<linearGradient id="${hl}" gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="${WW}" y2="${WH}"><stop offset="0" stop-color="#fff8e8" stop-opacity=".95"/><stop offset=".5" stop-color="#fff8e8" stop-opacity=".55"/><stop offset="1" stop-color="#fff8e8" stop-opacity=".18"/></linearGradient></defs>`;
    // four mitred pieces: grain runs along each side; top/left catch the light
    const lit = [[0, W.l2], [.22, W.hi], [.55, W.l1], [1, W.l3]];
    const shade = [[0, W.l3], [.3, W.l1], [.62, W.l2], [1, W.l4]];
    const pieces = [
      { pts: '0,0 480,0 280,200 200,200', axis: [0, 0, 0, B], stops: lit, v: false, seed: 3 },
      { pts: '0,0 200,200 0,400', axis: [0, 0, B, 0], stops: lit, v: true, seed: 7 },
      { pts: '0,400 480,400 280,200 200,200', axis: [0, WH - B, 0, WH], stops: shade, v: false, seed: 5 },
      { pts: '480,0 280,200 480,400', axis: [WW - B, 0, WW, 0], stops: shade, v: true, seed: 9 },
    ];
    s += `<g clip-path="url(#${band})">`;
    for (const p of pieces) {
      const g = A.uid('fg'), f = A.uid('ff');
      s += `<defs><linearGradient id="${g}" gradientUnits="userSpaceOnUse" x1="${p.axis[0]}" y1="${p.axis[1]}" x2="${p.axis[2]}" y2="${p.axis[3]}">${p.stops.map(([o, c]) => `<stop offset="${o}" stop-color="${c}"/>`).join('')}</linearGradient>` +
        `${p.v ? A.woodFilter(f, { seed: p.seed, alpha: .22, fx: .35, fy: .012 }) : A.woodFilter(f, { seed: p.seed, alpha: .22, fx: .012, fy: .35 })}</defs>`;
      s += `<polygon points="${p.pts}" fill="url(#${g})"/><polygon points="${p.pts}" fill="#000" filter="url(#${f})"/>`;
    }
    // mitre seams (mostly under the photo corners)
    for (const [x, y, dx, dy] of [[0, 0, 1, 1], [WW, 0, -1, 1], [0, WH, 1, -1], [WW, WH, -1, -1]]) {
      s += `<path d="M${x} ${y}l${dx * 11} ${dy * 11}" stroke="${W.edge}" stroke-opacity=".45" stroke-width=".9"/>`;
    }
    // bevel: light top-left highlight near the outer edge, darker lip near the opening
    s += `<path d="${A.rr(2.3, 2.3, WW - 4.6, WH - 4.6, RO - 2)}" fill="none" stroke="url(#${hl})" stroke-width="1.1"/>`;
    s += `<path d="${A.rr(B - 1.6, B - 1.6, WW - 2 * B + 3.2, WH - 2 * B + 3.2, RI + 1.6)}" fill="none" stroke="${W.edge}" stroke-opacity=".5" stroke-width="1"/>`;
    s += `</g>`;
    // soft inner shadow cast onto the painting (top-left light), 4 px deep
    s += `<g clip-path="url(#${inside})">` +
      `<path d="M-30 -30H${WW + 30}V${WH + 30}H-30Z${open}" fill-rule="evenodd" fill="${C.ink}" opacity=".16" filter="url(#${sh2})" transform="translate(1.6 2.2)"/>` +
      `<path d="M-30 -30H${WW + 30}V${WH + 30}H-30Z${open}" fill-rule="evenodd" fill="${C.ink}" opacity=".3" filter="url(#${sh1})" transform="translate(.8 1.2)"/></g>`;
    // outlines
    s += `<path d="${open}" fill="none" stroke="${C.line}" stroke-width="1.5"/>`;
    s += `<path d="${A.rr(.8, .8, WW - 1.6, WH - 1.6, RO)}" fill="none" stroke="${C.line}" stroke-width="1.6"/>`;
    // photo corners mask the four window corners; the bottom-right one stays small and plain for the resize grip
    s += photoCorner(0, 0, 1, 1, 18, 'cream');
    s += photoCorner(WW, 0, -1, 1, 18, 'pink');
    s += photoCorner(0, WH, 1, -1, 18, 'cream');
    s += photoCorner(WW, WH, -1, -1, 15, 'leaf');
    return A.svg(WW, WH, s);
  }

  // ------------------------------------------------------------ SEED-UI-02 top HUD
  // stage card: 132x38 at (10,8); image 136x44 (pad 2,2,2,4). Text and the four stage dots stay in code.
  function stageCard() {
    let s = card(2, 2, 132, 38, G.CARD_R, { seed: 13 });
    s += A.sprout(124, 36.6, .62, { sw: 1.15 });
    s += A.sparkle(113.6, 32.4, 2.2, '#fff4cf', { stroke: C.line, sw: .6 });
    return A.svg(136, 44, s);
  }
  // score card: 132x38 at (338,8); image 136x44. Groove for the goal bar Rect2(392,38.5,66,3).
  function scoreCard() {
    let s = card(2, 2, 132, 38, G.CARD_R, { seed: 17 });
    // card-local bar (54,30.5,66,3) -> image (56,32.5)
    s += well(55, 31.5, 68, 5, 2.5, { blur: .6, shadeA: .34, fill: '#e9dabb' });
    return A.svg(136, 44, s);
  }
  // round timer badge: disc r23 centred on (240,29); image 56x56, centre at (28,27).
  // Code keeps the progress arc (r 19.6, width 2.4) — it sits in the painted groove.
  function timerBadge(harvest) {
    const cx = 28, cy = 27, g = A.uid('tg'), f = A.uid('tf'), b = A.uid('tb');
    const fill = harvest ? [[0, '#fffbea'], [.62, '#fdf0c6'], [1, '#f2d48a']] : [[0, '#fffef9'], [.62, '#fdf5e4'], [1, '#f1e1c2']];
    let s = `<defs>${A.rad(g, fill, .42, .36, .7)}${A.grainFilter(f, { alpha: .1, seed: 19 })}${A.blurFilter(b, 1.2)}</defs>`;
    // little leaf tucked behind the disc, upper right
    s += A.leaf(43.6, 13.6, 9.6, -62, { fill: C.leafLight, sw: .9 });
    s += A.leaf(45, 14.6, 7.4, -16, { fill: C.leafMid, sw: .85 });
    s += `<circle cx="${cx}" cy="${cy + 2}" r="23" fill="${C.ink}" opacity=".22" filter="url(#${b})"/>`;
    s += `<circle cx="${cx}" cy="${cy}" r="22.6" fill="url(#${g})"/><circle cx="${cx}" cy="${cy}" r="22.6" fill="#000" filter="url(#${f})"/>`;
    // recessed ring track under the code's progress arc
    s += `<circle cx="${cx}" cy="${cy - .5}" r="19.6" fill="none" stroke="${harvest ? '#b88a3a' : '#b4946a'}" stroke-opacity=".42" stroke-width="3.6"/>`;
    s += `<circle cx="${cx}" cy="${cy + .35}" r="19.6" fill="none" stroke="${harvest ? '#f4dc9a' : '#efe2c6'}" stroke-width="2.6"/>`;
    s += `<ellipse cx="${cx - 12.4}" cy="${cy - 8.6}" rx="3.2" ry="1.5" transform="rotate(-52 ${cx - 12.4} ${cy - 8.6})" fill="#fff" opacity=".75"/>`;
    s += `<circle cx="${cx}" cy="${cy}" r="22.4" fill="none" stroke="${C.line}" stroke-width="1.8"/>`;
    if (harvest) {
      s += A.sparkle(7.4, 7.6, 3.2, '#fff4cf', { stroke: C.line, sw: .7 });
      s += A.sparkle(3.6, 15.4, 1.8, '#fff4cf', { stroke: C.line, sw: .55 });
    }
    return A.svg(56, 56, s);
  }

  // ------------------------------------------------------------ SEED-UI-03 bottom bar
  // bar 456x44 at (12,348); image 462x53 (pad 3,3,3,6). Chip socket, two dotted dividers and the
  // energy vine are painted; toolbar (x 348–468) and the grip corner stay plain paper.
  function bar() {
    const ox = 3, oy = 3, X = gx => r2(gx - G.BAR[0] + ox), Y = gy => r2(gy - G.BAR[1] + oy);
    let s = card(ox, oy, 456, 44, G.BAR_R, { lip: 3, lipA: .38, seed: 23 });
    s += well(X(22), Y(353), 38, 34, 12.5, { blur: 1, shadeA: .32 });
    for (const gx of [140, 340]) s += `<path d="M${X(gx)} ${Y(357)}V${Y(384)}" stroke="#cdb48a" stroke-width="1.2" stroke-linecap="round" stroke-dasharray=".1 3.4"/>`;
    // energy vine: same gentle wave as the code (amplitude .9, one period over 150→330)
    const { x0, x1, y } = G.METER;
    let d = '';
    for (let gx = x0 - 6; gx <= x1 + 4; gx += 2) {
      const t = (gx - x0) / (x1 - x0);
      d += `${d ? 'L' : 'M'}${X(gx)} ${Y(y + Math.sin(t * Math.PI * 2) * .9)}`;
    }
    s += `<path d="${d}" fill="none" stroke="${C.line}" stroke-opacity=".75" stroke-width="2.7" stroke-linecap="round" stroke-linejoin="round"/>`;
    s += `<path d="${d}" fill="none" stroke="${C.leafMid}" stroke-width="1.35" stroke-linecap="round" stroke-linejoin="round"/>`;
    // tendril curl past the last bud
    const [ex, ey] = [x1 + 4, y + Math.sin(((x1 + 4 - x0) / (x1 - x0)) * Math.PI * 2) * .9];
    s += `<path d="M${X(ex)} ${Y(ey)}q3.2 -.4 3.4 -3.2q.1 -2.4 -2 -2.3q-1.6 .2 -1.1 1.7" fill="none" stroke="${C.line}" stroke-opacity=".75" stroke-width="1.9" stroke-linecap="round"/>`;
    s += `<path d="M${X(ex)} ${Y(ey)}q3.2 -.4 3.4 -3.2q.1 -2.4 -2 -2.3q-1.6 .2 -1.1 1.7" fill="none" stroke="${C.leafMid}" stroke-width=".9" stroke-linecap="round"/>`;
    // tiny leaves between the buds, alternating up / down
    for (let i = 0; i < G.METER.cells - 1; i++) {
      const gx = x0 + (x1 - x0) * (i + .5) / (G.METER.cells - 1);
      const gy = y + Math.sin(((gx - x0) / (x1 - x0)) * Math.PI * 2) * .9;
      const up = i % 2 === 0;
      s += A.leaf(+X(gx) - 1.2, +Y(gy), 5.6, up ? -52 : 52, { fill: up ? C.leafLight : C.leafMid, sw: .7, vein: false });
    }
    return A.svg(462, 53, s);
  }
  // colour chip bezel: chip 34x30 r11 at (24,355); image 38x35 (pad 2,2,2,3). Transparent centre:
  // the code still fills the chip with red / green / gold and draws the seed icon on top.
  function chipFrame() {
    const x = 2, y = 2, w = 34, h = 30, r = G.CHIP_R, c = A.uid('cc');
    let s = `<defs><clipPath id="${c}"><path d="${A.rr(x, y, w, h, r)}"/></clipPath></defs>`;
    s += `<g clip-path="url(#${c})"><path d="M${x - 4} ${y + h - 5.5}Q${x + w / 2} ${y + h - 2.2} ${x + w + 4} ${y + h - 5.5}V${y + h + 4}H${x - 4}Z" fill="${C.ink}" opacity=".14"/></g>`;
    s += `<rect x="${x + 4.2}" y="${y + 2.8}" width="${w - 8.4}" height="7.2" rx="3.6" fill="#fff" opacity=".34"/>`;
    s += `<ellipse cx="${x + 7.4}" cy="${y + 6.2}" rx="2.2" ry="1.4" transform="rotate(-24 ${x + 7.4} ${y + 6.2})" fill="#fff" opacity=".85"/>`;
    s += `<path d="${A.rr(x + 2.3, y + 2.3, w - 4.6, h - 4.6, r - 2.3)}" fill="none" stroke="#fff" stroke-opacity=".5" stroke-width="1"/>`;
    s += `<path d="${A.rr(x + .8, y + .8, w - 1.6, h - 1.6, r - .8)}" fill="none" stroke="${C.line}" stroke-width="1.6"/>`;
    return A.svg(38, 35, s);
  }
  // harvest-energy buds on the vine: centres (150 + 22.5 i, 374 + .9 sin)
  function beadEmpty() {
    const c = A.uid('be'), b = A.uid('bb'), hole = 'M7 2.1A4.9 4.9 0 1 1 6.99 2.1Z';
    let s = `<defs><clipPath id="${c}"><path d="${hole}"/></clipPath>${A.blurFilter(b, .6)}</defs>`;
    s += `<path d="${hole}" fill="#f4e9d2"/>`;
    s += `<g clip-path="url(#${c})"><path d="M-6 -6H20V20H-6Z${hole}" fill-rule="evenodd" fill="#7a5532" opacity=".42" filter="url(#${b})" transform="translate(.5 1.1)"/></g>`;
    s += `<circle cx="7" cy="7" r="4.9" fill="none" stroke="#a98962" stroke-width="1.1"/>`;
    s += `<path d="M4.4 11.3Q7 12.7 9.6 11.3" fill="none" stroke="#fff" stroke-opacity=".85" stroke-width=".8" stroke-linecap="round"/>`;
    return A.svg(14, 14, s);
  }
  function beadFilled() {
    const g = A.uid('bf');
    let s = `<defs>${A.rad(g, [[0, '#fff3c0'], [.55, '#f2c75e'], [1, '#d39a35']], .38, .34, .72)}</defs>`;
    s += `<path d="M8 6q-.2 -1.5 .3 -2.6" fill="none" stroke="${C.line}" stroke-width="1.5" stroke-linecap="round"/>`;
    s += A.leaf(8.2, 3.7, 4.5, -158, { fill: C.leafLight, sw: .65, vein: false });
    s += A.leaf(8.2, 3.7, 4.7, -24, { fill: C.leafMid, sw: .65, vein: false });
    s += `<circle cx="8" cy="10" r="4.9" fill="url(#${g})" stroke="${C.line}" stroke-width="1.1"/>`;
    s += `<ellipse cx="6.3" cy="8.3" rx="1.5" ry="1" transform="rotate(-30 6.3 8.3)" fill="#fff" opacity=".9"/>`;
    return A.svg(16, 16, s);
  }
  function beadGlow() {
    const g = A.uid('bg');
    let s = `<defs>${A.rad(g, [[0, '#fff6c8', .95], [.45, '#ffe58f', .55], [1, '#ffe58f', 0]])}</defs>`;
    s += `<circle cx="13" cy="13" r="12.8" fill="url(#${g})"/>`;
    s += A.flower(13, 13.2, 6.2, { petal: '#fff4c2', center: '#f2b947', sw: .8 });
    s += A.sparkle(20.6, 5.6, 2.4, '#fffbe6', { stroke: C.line, sw: .55 });
    return A.svg(26, 26, s);
  }

  // ------------------------------------------------------------ SEED-UI-04 banner ribbon
  // 200x44, band (24..176, 4..32) holds one line of engine text centred at (100, 18);
  // ends are 40 px slices, the middle (stitches period 6) tiles or stretches.
  function ribbon(kind) {
    const t = RIB[kind], g = A.uid('rg'), b = A.uid('rb');
    const tailL = 'M3 12H33V35H3L10.5 23.5Z', tailR = 'M197 12H167V35H197L189.5 23.5Z';
    const foldL = 'M24 31.4H33V35Z', foldR = 'M176 31.4H167V35Z';
    const band = A.rr(24, 4, 152, 28, 7);
    let s = `<defs>${A.lin(g, [[0, t.light], [.5, t.base], [1, t.dark]])}${A.blurFilter(b, .8)}</defs>`;
    s += `<g fill="${C.ink}" opacity=".26" filter="url(#${b})" transform="translate(0 2.2)"><path d="${tailL}"/><path d="${tailR}"/><path d="${band}"/></g>`;
    s += `<path d="${tailL}" fill="${t.tail}" stroke="${C.line}" stroke-width="1.5" stroke-linejoin="round"/><path d="${tailR}" fill="${t.tail}" stroke="${C.line}" stroke-width="1.5" stroke-linejoin="round"/>`;
    s += `<path d="M5.5 14.4H31" stroke="#fff" stroke-opacity=".35" stroke-width="1" stroke-linecap="round"/><path d="M194.5 14.4H169" stroke="#fff" stroke-opacity=".35" stroke-width="1" stroke-linecap="round"/>`;
    s += `<path d="${foldL}" fill="${t.tailDark}" stroke="${C.line}" stroke-width="1.1" stroke-linejoin="round"/><path d="${foldR}" fill="${t.tailDark}" stroke="${C.line}" stroke-width="1.1" stroke-linejoin="round"/>`;
    s += `<path d="${band}" fill="url(#${g})" stroke="${C.line}" stroke-width="1.6" stroke-linejoin="round"/>`;
    s += `<rect x="28" y="6.6" width="144" height="3.2" rx="1.6" fill="#fff" opacity=".42"/>`;
    // stitches start at x = 28 so the 6 px period lines up with the 40 px slices
    s += `<path d="M28 11.2H172M28 28.2H172" stroke="#fffaf0" stroke-opacity=".62" stroke-width=".9" stroke-dasharray="3 3"/>`;
    if (t.orn === 'flower') {
      s += A.flower(33.5, 19.6, 4.4, { petal: '#fffaf0', center: C.coin, sw: .75 });
      s += A.flower(166.5, 19.6, 4.4, { petal: '#ffd8d0', center: C.coin, sw: .75 });
    } else {
      s += A.sparkle(33.6, 19.4, 4.2, '#fffbe8', { stroke: C.line, sw: .7 });
      s += A.sparkle(166.4, 19.4, 4.2, '#fffbe8', { stroke: C.line, sw: .7 });
    }
    return A.svg(200, 44, s);
  }

  // ------------------------------------------------------------ export catalogue
  const T = (a, b) => `${a},${b}`;
  function assets() {
    const out = [];
    const add = (name, w, h, svg, data) => out.push({ name, w, h, svg, data: data || {} });
    add('seed_frame', 480, 400, frame(), { id: 'SEED-UI-01', place: T(0, 0), layer: 'frame', shell: '1', note: '整窗画框：木条 7 px，内开口 (7,7,466,386) r10 全透明（只有 4 px 柔和内阴影），外缘 r16；四角由木料 + 叶绿相角完全盖住，右下相角缩小且不放装饰，给缩放手柄留位。' });
    add('seed_card_stage', 136, 44, stageCard(), { id: 'SEED-UI-02', place: T(10, 8), visible: T(132, 38), pad: '2,2,2,4', slice: '16,16,16,18', content: '11,6,10,4', note: '左上阶段卡（奶油纸）。文字「阶段 n / 4」、阶段名与 4 个进度点仍由代码画；右下角萌芽装饰在点和文字之外。' });
    add('seed_card_score', 136, 44, scoreCard(), { id: 'SEED-UI-02', place: T(338, 8), visible: T(132, 38), pad: '2,2,2,4', note: '右上得分卡：底部凹槽对准目标进度条 Rect2(392,38.5,66,3)。固定尺寸。' });
    add('seed_timer_badge', 56, 56, timerBadge(false), { id: 'SEED-UI-02', place: T(212, 2), anchor: T(28, 27), note: '中央计时圆章（r23，中心 240,29）。凹槽环对准代码画的进度弧 r19.6 / 宽 2.4；右上小叶。' });
    add('seed_timer_badge_harvest', 56, 56, timerBadge(true), { id: 'SEED-UI-02', place: T(212, 2), anchor: T(28, 27), note: '计时圆章（丰收中）：暖金底 + 两颗小星光。' });
    add('seed_bar', 462, 53, bar(), { id: 'SEED-UI-03', place: T(12, 348), visible: T(456, 44), pad: '3,3,3,6', note: '底部状态条：色块凹座 (22,353,38,34)、两条点线分隔（x 140 / 340）、丰收能量藤（150→330，y 374，正弦 0.9）。工具栏 x 348–468 与右下缩放角保持素面。固定尺寸。' });
    add('seed_chip_frame', 38, 35, chipFrame(), { id: 'SEED-UI-03', place: T(24, 355), visible: T(34, 30), pad: '2,2,2,3', note: '颜色色块外框（中心透明）：代码先填红 / 绿 / 金色块，再叠这张，最后画种子图标。' });
    add('seed_bead_empty', 14, 14, beadEmpty(), { id: 'SEED-UI-03', anchor: T(7, 7), place: T(143, 367), step: '22.5,0', note: '丰收能量芽苞（空）。第 i 颗中心 (150 + 22.5i, 374 + 0.9·sin(2πi/8))，共 ENERGY_CELLS = 9 颗。' });
    add('seed_bead_filled', 16, 16, beadFilled(), { id: 'SEED-UI-03', anchor: T(8, 10), note: '丰收能量芽苞（已满）：金色芽苞 + 两片小叶。半格时按 0.75 + 0.25·fill 缩放。' });
    add('seed_bead_glow', 26, 26, beadGlow(), { id: 'SEED-UI-03', anchor: T(13, 13), note: '能量满格时最后一颗（x 330）开花 + 柔光，可随 pulse 改透明度。' });
    for (const k of ['gold', 'leaf', 'rose']) {
      add(`seed_ribbon_${k}`, 200, 44, ribbon(k), { id: 'SEED-UI-04', place: T(140, 57), slice: '40,0,40,0', stretch: 'tile-x', content: '40,6,40,14', note: { gold: '横幅彩带（金）：丰收时刻 / 终局丰收 / 丰收收获。', leaf: '横幅彩带（叶绿）：阶段名 / 连击称号。', rose: '横幅彩带（玫瑰）：即将结束。' }[k] + '标题文字仍由代码画，中心 (240,75)；带身 (164..316, 61..89)。' });
    }
    return out;
  }

  root.SeedArt = { G, W, beadAt, frame, stageCard, scoreCard, timerBadge, bar, chipFrame, beadEmpty, beadFilled, beadGlow, ribbon, card, well, assets };
})(typeof window !== 'undefined' ? window : globalThis);
