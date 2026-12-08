// 田园泡泡龙（play_bubble）美术源：机柜、池塘、泡泡、发射器、花藤、警戒线、特效与界面皮肤。
// 全部是 @1x 逻辑像素的 SVG 字符串；坐标常量逐条对应 s5_bubble_cabinet.gd / s5_bubble_grid.gd / s5_bubble_view.gd。
// 浏览器里挂在 window.BubbleArt，依赖 src/art.js（window.Art）。
(function (root) {
  const A = root.Art, C = A.C;
  const r2 = v => Math.round(v * 100) / 100;
  const deg = Math.PI / 180;

  // ------------------------------------------------------------ geometry (from the game)
  const G = {
    BODY: [2, 2, 476, 396], BODY_R: 17, HEADER_B: 46, RECESS: [38, 52, 404, 262], RECESS_R: 12, BASE_TOP: 314,
    POCKET: [204, 306, 72, 60], POCKET_R: 12, PIVOT: [240, 329], PEDESTAL: [222, 341, 36, 25],
    GAUGE: [12, 322, 178, 68], SLOT: [292, 322, 146, 68], CUP: [322, 356], CUP_R: 19, NEXT_HIT: [296, 326, 138, 60],
    PLATE: [204, 372, 72, 16], GRIP: [444, 366, 26, 26], TOOLBAR: [308, 9, 162, 26],
    PITCH: 36, RADIUS: 18, LEFT: 60, RIGHT: 420, CEILING: 74, ROW_H: 31.17691454, DANGER_ROW: 7,
  };
  G.DANGER_Y = G.CEILING + G.DANGER_ROW * G.ROW_H; // 292.24

  // ------------------------------------------------------------ palettes
  const W = { hi: '#fdf3dc', l1: '#f7e4bf', l2: '#efd3a3', l3: '#e2bd88', l4: '#d0a56e', edge: '#a77d4c', deep: '#8c6c46', grain: '#9a6d3f' };
  const P = { top: '#dcefee', mid: '#d3e8e1', low: '#c5dfd2', shore: '#bad8cb', ink: '#3e6b63' };
  // six colours in game order: 0 red, 1 green, 2 sky blue, 3 lilac, 4 warm yellow, 5 orange
  const BUB = [
    { light: '#ffdcd8', base: '#ee8189', dark: '#bf5560', name: 'red' },
    { light: '#eaf7cf', base: '#a0d078', dark: '#62964a', name: 'green' },
    { light: '#ddf2fb', base: '#82c5e8', dark: '#4a8cb4', name: 'blue' },
    { light: '#f3e9ff', base: '#bc9fe8', dark: '#8062b4', name: 'lilac' },
    { light: '#fff7d2', base: '#f6d266', dark: '#c79a2f', name: 'yellow' },
    { light: '#ffe6c9', base: '#f4a25b', dark: '#c26e33', name: 'orange' },
  ];
  const SYM = ['radish', 'leaf', 'droplet', 'star', 'flower', 'fruit'];

  // ------------------------------------------------------------ shared bits
  function card(x, y, w, h, r, o = {}) {
    const g = A.uid('cd'), f = A.uid('cg');
    const line = o.line || C.line, lip = o.lip ?? 2.5;
    let s = `<defs>${A.lin(g, [[0, o.top || '#fffbf2'], [1, o.bot || '#f8ebd2']])}${A.grainFilter(f, { alpha: .13, seed: o.seed ?? 7 })}</defs>`;
    if (lip) s += `<path d="${A.rr(x, y + lip, w, h, r)}" fill="${o.lipColor || '#a9804f'}" opacity="${o.lipA ?? .5}"/>`;
    s += `<path d="${A.rr(x, y, w, h, r)}" fill="url(#${g})"/>`;
    s += `<path d="${A.rr(x, y, w, h, r)}" fill="#000" filter="url(#${f})"/>`;
    if (o.inner !== false) s += `<path d="${A.rr(x + 2.7, y + 2.7, w - 5.4, h - 5.4, Math.max(1, r - 2.7))}" fill="none" stroke="#fffdf7" stroke-opacity=".85" stroke-width="1.5"/>`;
    s += `<path d="${A.rr(x + .9, y + .9, w - 1.8, h - 1.8, Math.max(1, r - .9))}" fill="none" stroke="${line}" stroke-width="${o.sw ?? 1.8}"/>`;
    return s;
  }
  // recessed socket / groove on paper
  function well(x, y, w, h, r, o = {}) {
    const c = A.uid('wc'), f = A.uid('wb');
    let s = `<defs><clipPath id="${c}"><path d="${A.rr(x, y, w, h, r)}"/></clipPath>${A.blurFilter(f, o.blur ?? 1)}</defs>`;
    s += `<path d="${A.rr(x, y, w, h, r)}" fill="${o.fill || '#eedfc2'}"/>`;
    s += `<g clip-path="url(#${c})"><path d="M${x - 20} ${y - 20}H${x + w + 20}V${y + h + 20}H${x - 20}Z${A.rr(x, y, w, h, r)}" fill-rule="evenodd" fill="${o.shade || '#7a5532'}" opacity="${o.shadeA ?? .32}" filter="url(#${f})" transform="translate(.6 1.3)"/></g>`;
    s += `<path d="${A.rr(x + .5, y + .5, w - 1, h - 1, Math.max(.5, r - .5))}" fill="none" stroke="${o.line || '#c5a578'}" stroke-width="1"/>`;
    s += `<path d="M${r2(x + r)} ${r2(y + h + .6)}H${r2(x + w - r)}" stroke="#fff" stroke-opacity=".8" stroke-width="1" stroke-linecap="round"/>`;
    return s;
  }
  function woodPlank(clipId, x, y, w, h, vertical, seed, stops) {
    const g = A.uid('wp'), f = A.uid('wf');
    const grad = vertical
      ? `<linearGradient id="${g}" x1="0" y1="0" x2="1" y2="0">${stops.map(([o, c]) => `<stop offset="${o}" stop-color="${c}"/>`).join('')}</linearGradient>`
      : `<linearGradient id="${g}" x1="0" y1="0" x2="0" y2="1">${stops.map(([o, c]) => `<stop offset="${o}" stop-color="${c}"/>`).join('')}</linearGradient>`;
    const filt = vertical ? A.woodFilter(f, { seed, alpha: .2, fx: .3, fy: .011 }) : A.woodFilter(f, { seed, alpha: .2 });
    return `<defs>${grad}${filt}</defs><g clip-path="url(#${clipId})"><rect x="${x}" y="${y}" width="${w}" height="${h}" fill="url(#${g})"/><rect x="${x}" y="${y}" width="${w}" height="${h}" fill="#000" filter="url(#${f})"/></g>`;
  }
  // carved leaf sprig: stem + leaves + bud, engraved into light wood (dark fill, light lower-right lip)
  function carving(x, y, s, rot, flip) {
    const leafD = (len, wid) => `M0 0Q${r2(len * .42)} ${r2(-len * wid)} ${len} 0Q${r2(len * .42)} ${r2(len * wid)} 0 0Z`;
    const parts = (dx, dy) => {
      let p = `<path d="M${dx} ${dy}q-2 -10 1.5 -19q3 -8 1 -17" fill="none" stroke-width="2.2" stroke-linecap="round"/>`;
      const leaves = [[1.2, -6, 11, -150, .36], [-.3, -13, 10.5, -30, .36], [2.4, -21, 9.5, -150, .36], [2.6, -28, 8.5, -38, .38]];
      for (const [lx, ly, len, ang, wid] of leaves) p += `<path d="${leafD(len, wid)}" transform="translate(${dx + lx} ${dy + ly}) rotate(${ang})"/>`;
      p += `<circle cx="${dx + 2.4}" cy="${dy - 37.5}" r="3.1"/>`;
      return p;
    };
    const tf = `translate(${x} ${y}) rotate(${rot}) scale(${flip ? -s : s} ${s})`;
    return `<g transform="${tf}">` +
      `<g fill="#fff6df" stroke="#fff6df" stroke-opacity=".7" fill-opacity=".7" stroke-linejoin="round">${parts(.7, .9)}</g>` +
      `<g fill="#c9995f" fill-opacity=".55" stroke="#a87a48" stroke-opacity=".55" stroke-linejoin="round">${parts(0, 0)}</g>` +
      `</g>`;
  }

  // ------------------------------------------------------------ BUB-UI-01 cabinet 480x400
  const WIN_D = 'M50 52H430A12 12 0 0 1 442 64V302A12 12 0 0 1 430 314H281A5 5 0 0 0 276 319V354A12 12 0 0 1 264 366H216A12 12 0 0 1 204 354V319A5 5 0 0 0 199 314H50A12 12 0 0 1 38 302V64A12 12 0 0 1 50 52Z';
  function cabinet() {
    const bodyD = A.rr(2, 2, 476, 396, 17);
    const solid = A.uid('cs'), head = A.uid('ch'), stile = A.uid('ct'), frame = A.uid('cf'), hole = A.uid('co'), pocket = A.uid('cp');
    const bl3 = A.uid('cb'), bl1 = A.uid('cb'), bevel = A.uid('cv'), pw = A.uid('cw'), hl = A.uid('cl'), grip = A.uid('cg');
    let s = `<defs>
      <clipPath id="${solid}"><path d="${bodyD}${WIN_D}" clip-rule="evenodd"/></clipPath>
      <clipPath id="${head}"><rect x="0" y="0" width="480" height="46"/></clipPath>
      <clipPath id="${stile}"><path d="M0 46H38V314H0ZM442 46H480V314H442Z"/></clipPath>
      <clipPath id="${frame}"><path d="M0 46H480V400H0Z"/></clipPath>
      <clipPath id="${hole}"><path d="${WIN_D}"/></clipPath>
      <clipPath id="${pocket}"><rect x="150" y="314" width="180" height="60"/></clipPath>
      ${A.blurFilter(bl3, 3.2)}${A.blurFilter(bl1, 1)}
      <linearGradient id="${bevel}" gradientUnits="userSpaceOnUse" x1="38" y1="52" x2="300" y2="420"><stop offset="0" stop-color="#fff" stop-opacity="0"/><stop offset=".55" stop-color="#fff" stop-opacity="0"/><stop offset="1" stop-color="#7a5532" stop-opacity=".28"/></linearGradient>
      ${A.lin(pw, [[0, P.shore], [1, '#a8cbbb']])}
      ${A.lin(hl, [[0, '#fff', .42], [1, '#fff', 0]])}
      ${A.lin(grip, [[0, '#d4ae76'], [1, '#e2c08e']])}
    </defs>`;
    // wood body: frame (horizontal grain) + header plank + stiles (vertical grain), all clipped to the solid body
    s += `<g clip-path="url(#${solid})">`;
    s += woodPlank(frame, 0, 46, 480, 354, false, 23, [[0, W.l1], [.5, W.l2], [1, W.l3]]);
    s += woodPlank(head, 0, 0, 480, 46, false, 11, [[0, W.hi], [.55, W.l1], [1, W.l2]]);
    s += woodPlank(stile, 0, 46, 38, 268, true, 37, [[0, W.l1], [.55, W.l2], [1, W.l3]]);
    s += `<g clip-path="url(#${stile})">${woodPlank(stile, 442, 46, 38, 268, true, 41, [[0, W.l3], [.45, W.l2], [1, W.l1]])}</g>`;
    // header top light + bottom-rail lower shade
    s += `<rect x="0" y="2" width="480" height="14" fill="url(#${hl})"/>`;
    s += `<rect x="0" y="380" width="480" height="20" fill="${W.deep}" opacity=".08"/>`;
    // seams: header / frame, stiles / bottom rail
    s += `<path d="M2 45.4H478" stroke="#fff" stroke-opacity=".55" stroke-width="1"/><path d="M2 46.6H478" stroke="${W.edge}" stroke-opacity=".7" stroke-width="1.2"/>`;
    s += `<path d="M2 313.4H38M442 313.4H478" stroke="#fff" stroke-opacity=".5" stroke-width="1"/><path d="M2 314.6H38M442 314.6H478" stroke="${W.edge}" stroke-opacity=".6" stroke-width="1.2"/>`;
    s += `<path d="M37.4 47V313M442.6 47V313" stroke="${W.edge}" stroke-opacity=".25" stroke-width="1"/>`;
    // carved leaf sprigs in the four frame corners (on the stiles)
    s += carving(18, 108, .95, 0, false) + carving(462, 108, .95, 0, true);
    s += carving(18, 258, .95, 180, true) + carving(462, 258, .95, 180, false);
    // resize grip pad (kept plain: the grip strokes are drawn by the window)
    s += `<path d="${A.rr(444, 366, 26, 26, 6)}" fill="url(#${grip})"/>`;
    s += well(444, 366, 26, 26, 6, { fill: 'none', shadeA: .3, line: '#b48a58' });
    s += `</g>`;
    // window bevel (raised honey bead around window + pocket), drawn only on the solid part
    s += `<g clip-path="url(#${solid})">`;
    s += `<path d="${WIN_D}" fill="none" stroke="${W.edge}" stroke-opacity=".75" stroke-width="12"/>`;
    s += `<path d="${WIN_D}" fill="none" stroke="${W.hi}" stroke-width="9.6"/>`;
    s += `<path d="${WIN_D}" fill="none" stroke="url(#${bevel})" stroke-width="9.6"/>`;
    s += `<path d="${WIN_D}" fill="none" stroke="#fff" stroke-opacity=".7" stroke-width="1.2" transform="translate(-1 -1)"/>`;
    s += `</g>`;
    // pocket interior: the pond's shore water continues down into the launcher pocket
    s += `<g clip-path="url(#${hole})"><g clip-path="url(#${pocket})"><rect x="150" y="314" width="180" height="60" fill="url(#${pw})"/>` +
      `<ellipse cx="240" cy="352" rx="30" ry="9" fill="#ffffff" opacity=".10"/></g>`;
    // inner shadow on the top/left inside edges (transparent area keeps alpha), light rim bottom/right
    s += `<path d="M-60 -60H540V460H-60Z${WIN_D}" fill-rule="evenodd" fill="#3a2716" opacity=".42" filter="url(#${bl3})" transform="translate(2 3.2)"/>`;
    s += `<path d="M-60 -60H540V460H-60Z${WIN_D}" fill-rule="evenodd" fill="#fffaf0" opacity=".5" filter="url(#${bl1})" transform="translate(-1.4 -1.6)"/>`;
    s += `</g>`;
    // window sticker outline
    s += `<path d="${WIN_D}" fill="none" stroke="${C.line}" stroke-width="2.2" stroke-linejoin="round"/>`;
    // body outline: warm brown edge + cream inner line
    s += `<path d="${A.rr(3, 3, 474, 394, 16)}" fill="none" stroke="${C.line}" stroke-width="2"/>`;
    s += `<path d="${A.rr(5.4, 5.4, 469.2, 389.2, 13.6)}" fill="none" stroke="#fff7e2" stroke-opacity=".75" stroke-width="1.4"/>`;
    return A.svg(480, 400, s);
  }

  // ------------------------------------------------------------ BUB-ART-01 pond 404x262 (opaque)
  function lilyPad(cx, cy, rx, ry, notch, o = {}) {
    const g = A.uid('lp');
    const pt = a => `${r2(cx + rx * Math.cos(a * deg))} ${r2(cy + ry * Math.sin(a * deg))}`;
    const d = `M${cx} ${cy}L${pt(notch + 13)}A${rx} ${ry} 0 1 1 ${pt(notch - 13)}Z`;
    let s = `<defs>${A.rad(g, [[0, o.light || '#c6e29f'], [.7, o.base || '#a3c97c'], [1, o.dark || '#86b061']], .4, .35, .75)}</defs>`;
    s += `<ellipse cx="${cx + 1.5}" cy="${cy + ry * .55}" rx="${rx * 1.02}" ry="${ry * .9}" fill="${P.ink}" opacity=".14"/>`;
    s += `<path d="${d}" fill="url(#${g})" stroke="#5f8645" stroke-width="1.3" stroke-linejoin="round"/>`;
    let veins = '';
    for (const a of [notch + 60, notch + 120, notch + 180, notch + 240, notch + 300]) veins += `M${cx} ${cy}L${r2(cx + rx * .78 * Math.cos(a * deg))} ${r2(cy + ry * .78 * Math.sin(a * deg))}`;
    s += `<path d="${veins}" stroke="#eef6dc" stroke-opacity=".6" stroke-width=".9" stroke-linecap="round"/>`;
    s += `<ellipse cx="${r2(cx - rx * .35)}" cy="${r2(cy - ry * .4)}" rx="${r2(rx * .28)}" ry="${r2(ry * .2)}" fill="#fff" opacity=".35"/>`;
    return `<g>${s}</g>`;
  }
  function lotus(cx, cy, s = 1) {
    const petal = (a, len, fill) => A.leaf(cx, cy, len * s, a, { fill, line: '#b4736c', sw: .9 * s, width: .38, vein: false });
    let o = '';
    for (const a of [-160, -20]) o += petal(a, 7.4, '#f7cfcb');
    for (const a of [-130, -50]) o += petal(a, 8, '#fbdcd8');
    o += petal(-90, 8.4, '#fde9e6');
    o += `<ellipse cx="${cx}" cy="${cy + .6 * s}" rx="${3.4 * s}" ry="${1.7 * s}" fill="#f3c25c" stroke="#b4736c" stroke-width="${.8 * s}"/>`;
    return `<g>${o}</g>`;
  }
  function reed(x, y, h, lean, o = {}) {
    const w = o.w || 3.2;
    const d = `M${x - w} ${y}Q${r2(x + lean * .3)} ${r2(y - h * .55)} ${r2(x + lean)} ${r2(y - h)}Q${r2(x + lean * .25 + w * .4)} ${r2(y - h * .5)} ${x + w} ${y}Z`;
    return `<path d="${d}" fill="${o.fill || '#a6c983'}" stroke="#5f8645" stroke-width="1.1" stroke-linejoin="round"/>`;
  }
  function cattail(x, y, h, lean) {
    const tx = x + lean, ty = y - h;
    return `<path d="M${x} ${y}Q${r2(x + lean * .4)} ${r2(y - h * .6)} ${tx} ${ty}" fill="none" stroke="#5f8645" stroke-width="2.6" stroke-linecap="round"/>` +
      `<path d="M${x} ${y}Q${r2(x + lean * .4)} ${r2(y - h * .6)} ${tx} ${ty}" fill="none" stroke="#9cc07a" stroke-width="1.2" stroke-linecap="round"/>` +
      `<rect x="${r2(tx - 2.9)}" y="${r2(ty + 2)}" width="5.8" height="13" rx="2.9" transform="rotate(${r2(lean * .9)} ${tx} ${ty + 8})" fill="#b98657" stroke="${C.line}" stroke-width="1.1"/>` +
      `<rect x="${r2(tx - 1.6)}" y="${r2(ty + 4)}" width="1.5" height="6" rx=".75" transform="rotate(${r2(lean * .9)} ${tx} ${ty + 8})" fill="#fff" opacity=".45"/>`;
  }
  function pond() {
    const w = 404, h = 262;
    const g = A.uid('pg'), lt = A.uid('pl'), vl = A.uid('pv'), vr = A.uid('pr'), vt = A.uid('pt'), sb = A.uid('ps'), bl = A.uid('pb'), gr = A.uid('pn');
    let s = `<defs>${A.lin(g, [[0, P.top], [.45, P.mid], [.84, P.low], [1, P.shore]])}
      ${A.rad(lt, [[0, '#ffffff', .62], [.55, '#ffffff', .16], [1, '#ffffff', 0]], .2, .08, .62)}
      <linearGradient id="${vl}" x1="0" x2="1"><stop offset="0" stop-color="${P.ink}" stop-opacity=".17"/><stop offset="1" stop-color="${P.ink}" stop-opacity="0"/></linearGradient>
      <linearGradient id="${vr}" x1="1" x2="0"><stop offset="0" stop-color="${P.ink}" stop-opacity=".17"/><stop offset="1" stop-color="${P.ink}" stop-opacity="0"/></linearGradient>
      <linearGradient id="${vt}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${P.ink}" stop-opacity=".12"/><stop offset="1" stop-color="${P.ink}" stop-opacity="0"/></linearGradient>
      ${A.blurFilter(sb, 7)}${A.blurFilter(bl, 1.2)}${A.grainFilter(gr, { alpha: .06, freq: .7, tone: [.24, .36, .34] })}
    </defs>`;
    s += `<rect width="${w}" height="${h}" fill="url(#${g})"/>`;
    s += `<rect width="${w}" height="${h}" fill="url(#${lt})"/>`;
    // soft light shafts from the top-left
    s += `<g filter="url(#${sb})" fill="#fff" opacity=".2"><path d="M40 -10L92 -10L232 262L170 262Z"/><path d="M128 -10L150 -10L300 262L270 262Z"/></g>`;
    // vignette on the sides and top, bottom centre left untouched so it meets the launcher pocket
    s += `<rect x="0" y="0" width="64" height="${h}" fill="url(#${vl})"/><rect x="${w - 64}" y="0" width="64" height="${h}" fill="url(#${vr})"/>`;
    s += `<rect x="0" y="0" width="${w}" height="26" fill="url(#${vt})"/>`;
    // faint ripples in the middle
    const ripple = (x, y, rx, ry, a) => `<ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}" fill="none" stroke="#fff" stroke-opacity="${a}" stroke-width="1.1"/><ellipse cx="${x}" cy="${y}" rx="${r2(rx * .55)}" ry="${r2(ry * .55)}" fill="none" stroke="#fff" stroke-opacity="${r2(a * .8)}" stroke-width="1"/>`;
    s += ripple(96, 150, 24, 6.5, .34) + ripple(300, 118, 20, 5.5, .3) + ripple(214, 196, 16, 4.4, .26) + ripple(338, 196, 12, 3.4, .24);
    // tiny rising air bubbles near the reeds
    for (const [x, y, r] of [[30, 150, 1.6], [36, 132, 1.1], [27, 118, .9], [374, 160, 1.5], [368, 142, 1], [377, 128, .8]]) s += `<circle cx="${x}" cy="${y}" r="${r}" fill="#fff" fill-opacity=".35" stroke="#fff" stroke-opacity=".7" stroke-width=".7"/>`;
    // reeds and cattails at both edges (behind the pads)
    let reeds = '';
    reeds += reed(8, 262, 70, -4) + reed(16, 262, 92, 4, { fill: '#b6d394' }) + cattail(25, 262, 100, 3) + reed(30, 262, 60, 8) + reed(2, 262, 50, -2, { fill: '#9cc078' });
    reeds += reed(396, 262, 74, 4) + reed(388, 262, 96, -4, { fill: '#b6d394' }) + cattail(378, 262, 88, -4) + reed(372, 262, 58, -8) + reed(402, 262, 46, 2, { fill: '#9cc078' });
    s += `<g>${reeds}</g>`;
    // lily pads, lotus and duckweed near the bottom edge (centre kept clear for the launcher)
    s += lilyPad(52, 236, 27, 9.5, -20) + lilyPad(104, 252, 18, 6.5, 200) + lilyPad(148, 260, 13, 4.6, -40);
    s += lilyPad(350, 244, 25, 9, 200) + lilyPad(303, 256, 16, 5.6, -30) + lilyPad(392, 226, 14, 5, 160);
    s += lotus(58, 230, 1.05) + lotus(343, 238, .82);
    s += `<g fill="#9cc078" stroke="#6f9452" stroke-width=".6">${[[82, 240], [86, 243], [79, 245], [130, 248], [126, 251], [278, 250], [283, 247], [274, 253]].map(([x, y]) => `<ellipse cx="${x}" cy="${y}" rx="1.9" ry="1.2"/>`).join('')}</g>`;
    // gentle grain so the water is not flat
    s += `<rect width="${w}" height="${h}" fill="#000" filter="url(#${gr})"/>`;
    return A.svg(w, h, s);
  }

  // ------------------------------------------------------------ BUB-ART-02 bubbles 36x36 + symbols 12x12
  function glass(cx, cy, r, col, o = {}) {
    const cl = A.uid('gc'), bl = A.uid('gb');
    let inner = `<defs><clipPath id="${cl}"><circle cx="${cx}" cy="${cy}" r="${r - 1}"/></clipPath>${A.blurFilter(bl, r * .09)}</defs>`;
    inner += `<g clip-path="url(#${cl})">` +
      `<ellipse cx="${r2(cx + r * .06)}" cy="${r2(cy + r * .62)}" rx="${r2(r * .62)}" ry="${r2(r * .34)}" fill="${col.light}" opacity=".62" filter="url(#${bl})"/>` +
      `<circle cx="${cx}" cy="${cy}" r="${r2(r - 2.1)}" fill="none" stroke="${col.light}" stroke-opacity=".55" stroke-width="1.3"/>` +
      `</g>`;
    if (o.inside) inner += o.inside;
    let s = A.ball(cx, cy, r, col, { clear: true, shadow: false, sw: o.sw ?? 2, glossA: .9, symbol: inner });
    s += A.dot(cx + r * .5, cy + r * .3, Math.max(.7, r * .07), '#fff', .75);
    return s;
  }
  function bubble(i) { return A.svg(36, 36, glass(18, 18, 17, BUB[i])); }

  function symbolShape(k) {
    const S = '#fffcf4', L = C.line;
    const st = `fill="${S}" stroke="${L}" stroke-width="1.15" stroke-linejoin="round" stroke-linecap="round"`;
    switch (k) {
      case 0: // radish
        return `<path d="M4.4 4.6Q3.2 2.4 3.6 1.2Q5.4 1.6 6 3.8M7.6 4.6Q8.8 2.4 8.4 1.2Q6.6 1.6 6 3.8" ${st}/>` +
          `<path d="M6 4Q9.8 4 9.8 7Q9.8 9.2 6 11.2Q2.2 9.2 2.2 7Q2.2 4 6 4Z" ${st}/>`;
      case 1: // leaf
        return `<path d="M2 10.2Q1.4 4.6 5.2 2.6Q8 1.2 10.4 1.6Q10.8 4.2 9.4 6.8Q7.2 10.6 2 10.2Z" ${st}/><path d="M2.6 9.6Q5.6 6.6 8.6 3.6" fill="none" stroke="${L}" stroke-width=".9" stroke-linecap="round"/>`;
      case 2: // droplet
        return `<path d="M6 1.1Q9.6 5.2 9.6 7.4A3.6 3.6 0 0 1 2.4 7.4Q2.4 5.2 6 1.1Z" ${st}/><path d="M4.4 7.6Q4.5 9 5.8 9.5" fill="none" stroke="${L}" stroke-width=".8" stroke-linecap="round" opacity=".7"/>`;
      case 3: { // star
        let d = '';
        for (let i = 0; i < 10; i++) {
          const a = (-90 + i * 36) * deg, rr = i % 2 ? 2.35 : 5;
          d += (i ? 'L' : 'M') + r2(6 + rr * Math.cos(a)) + ' ' + r2(6.4 + rr * Math.sin(a));
        }
        return `<path d="${d}Z" ${st}/>`;
      }
      case 4: { // flower
        let p = '';
        for (let i = 0; i < 5; i++) { const a = (-90 + i * 72) * deg; p += `<circle cx="${r2(6 + 2.75 * Math.cos(a))}" cy="${r2(6.1 + 2.75 * Math.sin(a))}" r="2.05"/>`; }
        return `<g fill="${L}" stroke="${L}" stroke-width="2.3">${p}</g><g fill="${S}">${p}</g><circle cx="6" cy="6.1" r="1.45" fill="${L}"/>`;
      }
      default: // fruit (round orange with a leaf)
        return `<path d="M6 3.6Q6.2 2.2 7.2 1.3" fill="none" stroke="${L}" stroke-width="1.15" stroke-linecap="round"/><path d="M6.6 2.9Q8.6 1 10.6 2.2Q9 4 6.6 2.9Z" ${st}/>` +
          `<circle cx="6" cy="7.2" r="4.1" ${st}/><circle cx="4.6" cy="6" r=".8" fill="${L}" opacity=".5"/>`;
    }
  }
  function symbol(k) { return A.svg(12, 12, symbolShape(k)); }

  // ------------------------------------------------------------ BUB-ART-03 specials 36x36
  function coinFace(cx, cy, r) {
    const g = A.uid('cn'), e = A.uid('ce');
    let s = `<defs>${A.rad(g, [[0, '#fff3c2'], [.5, '#f8cf5e'], [1, '#d59a35']], .38, .32, .75)}${A.lin(e, [[0, '#e2a842'], [1, '#a86e22']])}</defs>`;
    s += `<circle cx="${cx}" cy="${cy + r * .14}" r="${r}" fill="#9b6a24"/>`;
    s += `<circle cx="${cx}" cy="${cy}" r="${r}" fill="url(#${e})" stroke="${C.line}" stroke-width="${r2(Math.max(1, r * .14))}"/>`;
    s += `<circle cx="${cx}" cy="${cy - r * .05}" r="${r2(r * .76)}" fill="url(#${g})"/>`;
    // embossed leaf sprout
    const k = r / 8;
    s += `<g transform="translate(${cx} ${cy}) scale(${r2(k)})" stroke-linecap="round" stroke-linejoin="round">` +
      `<path d="M0 3.6V-.6" stroke="#b0781f" stroke-width="1.5" fill="none"/>` +
      `<path d="M0 -.4Q-4.2 -.6 -4.4 -3.8Q-1.2 -4.2 0 -.4Z" fill="#e8b142" stroke="#b0781f" stroke-width="1.1"/>` +
      `<path d="M0 -.6Q3.8 -1.4 4.2 -4.8Q.8 -5 0 -.6Z" fill="#e8b142" stroke="#b0781f" stroke-width="1.1"/>` +
      `<path d="M-1.4 4.2H1.4" stroke="#b0781f" stroke-width="1.3"/></g>`;
    s += `<ellipse cx="${r2(cx - r * .36)}" cy="${r2(cy - r * .4)}" rx="${r2(r * .26)}" ry="${r2(r * .15)}" transform="rotate(-38 ${r2(cx - r * .36)} ${r2(cy - r * .4)})" fill="#fff" opacity=".9"/>`;
    return `<g>${s}</g>`;
  }
  function bomb() {
    const col = { light: '#b5b0c6', base: '#6d6881', dark: '#433f56' };
    const cx = 18, cy = 18.6, r = 16.2;
    let s = glass(cx, cy, r, col, { inside: `<circle cx="${cx + 2}" cy="${cy + 3}" r="3.2" fill="#fff" opacity=".1"/>` });
    // copper cap on the upper right + fuse + spark
    const cg = A.uid('cu');
    s += `<defs>${A.lin(cg, [[0, '#f7c49b'], [.5, '#d98a5b'], [1, '#9c5532']], 0, 0, 1, 0)}</defs>`;
    s += `<g transform="rotate(42 28.4 7.4)"><rect x="23.6" y="4" width="9.6" height="6.8" rx="2.2" fill="url(#${cg})" stroke="${C.line}" stroke-width="1.6"/>` +
      `<path d="M25.4 6.2H31.4" stroke="#fff" stroke-opacity=".6" stroke-width="1.1" stroke-linecap="round"/>` +
      `<path d="M23.9 8.9H32.9" stroke="#7d3f22" stroke-opacity=".45" stroke-width="1"/></g>`;
    s += `<path d="M30.6 4.4Q31.6 1.8 33.6 2.2" fill="none" stroke="${C.line}" stroke-width="2.4" stroke-linecap="round"/><path d="M30.6 4.4Q31.6 1.8 33.6 2.2" fill="none" stroke="#efd9b0" stroke-width="1" stroke-linecap="round"/>`;
    s += A.sparkle(33.9, 2.4, 2.6, C.butter, { stroke: '#d08b3c', sw: .7 }) + A.dot(33.9, 2.4, .7, '#fff');
    return A.svg(36, 36, s);
  }
  function rainbow() {
    const cx = 18, cy = 18, r = 17;
    const cl = A.uid('rw'), bl = A.uid('rb'), pearl = A.uid('rp'), sheen = A.uid('rs');
    const hues = ['#f6b3bd', '#f9cfa0', '#f6e49a', '#bfe2ad', '#b3d8ef', '#d3bdf1'];
    let wedges = '';
    for (let i = 0; i < 6; i++) {
      const a0 = (-90 + i * 60 - 4) * deg, a1 = (-90 + (i + 1) * 60 + 4) * deg, R = r + 2;
      wedges += `<path d="M${cx} ${cy}L${r2(cx + R * Math.cos(a0))} ${r2(cy + R * Math.sin(a0))}A${R} ${R} 0 0 1 ${r2(cx + R * Math.cos(a1))} ${r2(cy + R * Math.sin(a1))}Z" fill="${hues[i]}"/>`;
    }
    let s = `<defs><clipPath id="${cl}"><circle cx="${cx}" cy="${cy}" r="${r}"/></clipPath>${A.blurFilter(bl, 1.6)}
      ${A.rad(pearl, [[0, '#fffdf8', .96], [.34, '#fffaf3', .72], [.62, '#fff8f0', .12], [1, '#fff', 0]], .42, .4, .62)}
      ${A.rad(sheen, [[0, '#ffffff', 0], [.78, '#ffffff', 0], [.93, '#f4ecff', .5], [1, '#e9dcf5', .8]], .5, .5, .5)}</defs>`;
    s += `<circle cx="${cx}" cy="${cy}" r="${r}" fill="#f3eef6"/>`;
    s += `<g clip-path="url(#${cl})"><g filter="url(#${bl})" opacity=".92">${wedges}</g>` +
      `<circle cx="${cx}" cy="${cy}" r="${r}" fill="url(#${pearl})"/><circle cx="${cx}" cy="${cy}" r="${r}" fill="url(#${sheen})"/>` +
      `<path d="M${cx + r * .62} ${cy + r * .1}A${r * .66} ${r * .66} 0 0 1 ${cx + r * .05} ${cy + r * .66}" fill="none" stroke="#fff" stroke-width="1.6" stroke-linecap="round" opacity=".7"/></g>`;
    s += A.sparkle(cx + .3, cy + .6, 6.2, '#fffdf4', { stroke: '#b99a78', sw: .9 });
    s += A.sparkle(cx + 7.4, cy - 6.8, 2.2, '#fff', {});
    s += `<circle cx="${cx}" cy="${cy}" r="${r}" fill="none" stroke="${C.line}" stroke-width="2"/>`;
    s += `<ellipse cx="${r2(cx - r * .34)}" cy="${r2(cy - r * .4)}" rx="${r2(r * .34)}" ry="${r2(r * .2)}" transform="rotate(-38 ${r2(cx - r * .34)} ${r2(cy - r * .4)})" fill="#fff" opacity=".92"/>`;
    s += A.dot(cx + r * .04, cy - r * .62, 1.3, '#fff', .9);
    return A.svg(36, 36, s);
  }
  function coinBubble() {
    const col = { light: '#fff3c8', base: '#f2ca66', dark: '#c4923a' };
    const cx = 18, cy = 18, r = 17;
    const cl = A.uid('cb'), bl = A.uid('cl');
    let s = A.ball(cx, cy, r, col, { clear: true, shadow: false, sw: 2, glossA: 0, symbol: `<defs><clipPath id="${cl}"><circle cx="${cx}" cy="${cy}" r="${r - 1}"/></clipPath>${A.blurFilter(bl, 1.5)}</defs><g clip-path="url(#${cl})"><ellipse cx="${cx + 1}" cy="${cy + 10.5}" rx="11" ry="6" fill="#fffbe8" opacity=".55" filter="url(#${bl})"/></g>` + coinFace(cx, cy + .8, 8.6) });
    s += `<ellipse cx="${r2(cx - r * .34)}" cy="${r2(cy - r * .4)}" rx="${r2(r * .34)}" ry="${r2(r * .2)}" transform="rotate(-38 ${r2(cx - r * .34)} ${r2(cy - r * .4)})" fill="#fff" opacity=".72"/>`;
    s += A.sparkle(29.2, 8.4, 2.6, '#fff', {});
    return A.svg(36, 36, s);
  }
  // coin overlay for a normal-colour bubble that carries the gold flag (colour stays readable around it)
  function coinMark() {
    const cx = 18, cy = 18, r = 17;
    let s = coinFace(cx, cy + .6, 8.2);
    s += `<path d="M${r2(cx - 9.6)} ${r2(cy - 4)}A11 11 0 0 1 ${r2(cx - 2)} ${r2(cy - 11)}" fill="none" stroke="#fff" stroke-width="2.2" stroke-linecap="round" opacity=".55"/>`;
    s += A.sparkle(28.6, 9, 2.4, '#fffbe6', { stroke: '#c99a3a', sw: .6 });
    return A.svg(36, 36, s);
  }

  // ------------------------------------------------------------ BUB-ART-04 launcher
  // base 64x40 at (208,324): pivot (240,329) = local (32,5); cradle hugs the loaded bubble (r 14)
  function launcherBase(mood = 'smile') {
    const px = 32, py = 5;
    const bg = A.uid('lb'), bf = A.uid('lf'), cg = A.uid('lc'), hg = A.uid('lh'), bc = A.uid('lk');
    let s = `<defs>${A.lin(bg, [[0, W.hi], [.45, W.l1], [1, W.l3]])}${A.woodFilter(bf, { seed: 9, alpha: .22 })}
      ${A.lin(cg, [[0, '#fffaf0'], [1, '#efd7ad']])}${A.lin(hg, [[0, '#9b7046'], [1, '#c99e68']])}
      <clipPath id="${bc}"><path d="M9 14Q9 10 13 10H51Q55 10 55 14L58.4 30.6Q59.4 37 53 37H11Q4.6 37 5.6 30.6Z"/></clipPath></defs>`;
    const body = 'M9 14Q9 10 13 10H51Q55 10 55 14L58.4 30.6Q59.4 37 53 37H11Q4.6 37 5.6 30.6Z';
    s += A.contactShadow(32.5, 37.6, 27, 2.4, .2);
    // leaf tuft on the left shoulder, clover bud on the right shoulder (behind the body)
    s += A.leaf(11, 16, 12.5, -146, { fill: C.leafLight, sw: 1.4 }) + A.leaf(11.5, 15, 13, -112, { fill: C.leafMid, sw: 1.4 }) + A.leaf(12, 15.5, 9, -80, { fill: '#bddb94', sw: 1.3 });
    // body
    s += `<path d="${body}" fill="${C.line}" transform="translate(0 1.6)" opacity=".35"/>`;
    s += `<path d="${body}" fill="url(#${bg})"/><g clip-path="url(#${bc})"><rect x="0" y="8" width="64" height="32" fill="#000" filter="url(#${bf})"/>` +
      `<rect x="0" y="31.4" width="64" height="8" fill="${W.l4}" opacity=".55"/><path d="M4 31.4H60" stroke="#fff" stroke-opacity=".55" stroke-width="1"/></g>`;
    s += `<path d="M11.4 14.6Q11.4 12.4 13.6 12.4H50.4" fill="none" stroke="#fffdf4" stroke-opacity=".85" stroke-width="1.5" stroke-linecap="round"/>`;
    s += `<path d="${body}" fill="none" stroke="${C.line}" stroke-width="2" stroke-linejoin="round"/>`;
    // flower nails on the trim band
    s += A.rivet(11.5, 33.6, 2.3, { flower: true }) + A.rivet(52.5, 33.6, 2.3, { flower: true });
    // cradle: hollow + cream ring around the lower half of the loaded bubble
    s += `<path d="M${px - 14.8} ${py}A14.8 14.8 0 0 0 ${px + 14.8} ${py}Z" fill="url(#${hg})"/>`;
    s += `<path d="M${px - 13} ${py + 1.5}A13 13 0 0 0 ${px + 13} ${py + 1.5}" fill="none" stroke="#5b3d27" stroke-opacity=".3" stroke-width="2"/>`;
    const ringD = `M${r2(px + 16.5 * Math.cos(182 * deg))} ${r2(py - 16.5 * Math.sin(2 * deg))}A16.5 16.5 0 0 0 ${r2(px + 16.5 * Math.cos(-2 * deg))} ${r2(py - 16.5 * Math.sin(2 * deg))}`;
    s += `<path d="${ringD}" fill="none" stroke="${C.line}" stroke-width="7.4" stroke-linecap="round"/>`;
    s += `<path d="${ringD}" fill="none" stroke="url(#${cg})" stroke-width="3.8" stroke-linecap="round"/>`;
    s += `<path d="M${px - 15.2} ${py + 3.6}A15.6 15.6 0 0 0 ${px - 4} ${py + 15.6}" fill="none" stroke="#fff" stroke-opacity=".85" stroke-width="1.1" stroke-linecap="round"/>`;
    // flower on the right shoulder
    s += A.flower(55.4, 12.2, 5, { petal: '#fde4dc', center: C.coin, sw: 1 });
    // tiny face
    s += A.face(32, 28.2, 1, mood);
    return A.svg(64, 40, s);
  }
  // barrel 24x48, pivot at bottom centre (12,48) = PIVOT; local -y is the aim direction
  function launcherBarrel() {
    const tg = A.uid('bt'), tf = A.uid('bf'), mg = A.uid('bm'), lg = A.uid('bl'), tc = A.uid('bc');
    const tube = 'M4.6 8H19.4L20.6 41.5Q20.6 46.4 15.6 46.4H8.4Q3.4 46.4 3.4 41.5Z';
    let s = `<defs><linearGradient id="${tg}" x1="0" x2="1"><stop offset="0" stop-color="#fdf1d6"/><stop offset=".38" stop-color="${W.l2}"/><stop offset="1" stop-color="${W.l4}"/></linearGradient>
      ${A.woodFilter(tf, { seed: 13, alpha: .2, fx: .3, fy: .02 })}<clipPath id="${tc}"><path d="${tube}"/></clipPath>
      ${A.lin(mg, [[0, '#fffaf0'], [1, '#efd6aa']])}${A.lin(lg, [[0, '#c4e09e'], [.55, '#9fc673'], [1, '#7da457']])}</defs>`;
    s += `<path d="${tube}" fill="url(#${tg})"/><g clip-path="url(#${tc})"><rect x="0" y="6" width="24" height="42" fill="#000" filter="url(#${tf})"/></g>`;
    s += `<rect x="6.3" y="11" width="2.3" height="27" rx="1.15" fill="#fff" opacity=".6"/>`;
    s += `<path d="${tube}" fill="none" stroke="${C.line}" stroke-width="2" stroke-linejoin="round"/>`;
    // leaf collar with a little leaf
    s += `<path d="M3.9 20.4H20.1L20.3 25.6H3.7Z" fill="url(#${lg})" stroke="${C.line}" stroke-width="1.5" stroke-linejoin="round"/>`;
    s += `<path d="M5 21.8H18.6" stroke="#fff" stroke-opacity=".55" stroke-width="1" stroke-linecap="round"/>`;
    s += A.leaf(18.6, 21.2, 7.4, -62, { fill: C.leafLight, sw: 1.15 });
    // muzzle ring
    s += `<rect x="1.6" y="1.8" width="20.8" height="8.4" rx="4.2" fill="url(#${mg})" stroke="${C.line}" stroke-width="1.8"/>`;
    s += `<ellipse cx="12" cy="6" rx="6.6" ry="2" fill="#8c6440"/><ellipse cx="12" cy="6.6" rx="5" ry="1.1" fill="#5b3d27" opacity=".45"/>`;
    s += `<path d="M4.4 4.2Q6 3.3 8.4 3.3" fill="none" stroke="#fff" stroke-width="1.1" stroke-linecap="round" opacity=".9"/>`;
    return A.svg(24, 48, s);
  }

  // ------------------------------------------------------------ BUB-ART-05 vine beam + danger line
  function vine() {
    const w = 128, yAt = x => 6.6 + 1.7 * Math.sin(2 * Math.PI * x / 64);
    let pts = [];
    for (let x = -12; x <= 140; x += 2) pts.push(`${x} ${r2(yAt(x))}`);
    const stem = 'M' + pts.join('L');
    const sh = A.uid('vs');
    let s = `<defs>${A.blurFilter(sh, 1.1)}</defs>`;
    let deco = '', under = '';
    for (const base of [-128, 0, 128]) {
      for (let k = 0; k < 4; k++) {
        const x = base + 8 + k * 32, y = yAt(x);
        if (k % 2 === 0) { deco += A.leaf(x, y + .4, 9.6, 34, { fill: C.leafLight, sw: 1.2 }); under += `<ellipse cx="${x + 5}" cy="${r2(y + 6.5)}" rx="4" ry="1.6"/>`; }
        else deco += A.leaf(x, y - .4, 8.6, -32, { fill: C.leafMid, sw: 1.2 });
      }
      for (let k = 0; k < 2; k++) {
        const x = base + 24 + k * 64, y = yAt(x);
        if (k === 0) deco += A.flower(x, y - .6, 3.6, { petal: '#fde4dc', center: C.coin, sw: .8 });
        else deco += `<path d="M${x} ${r2(y)}q.6 3.4 -.4 5.6" fill="none" stroke="${C.line}" stroke-width="1.8" stroke-linecap="round"/><path d="M${x} ${r2(y)}q.6 3.4 -.4 5.6" fill="none" stroke="${C.leafMid}" stroke-width=".8" stroke-linecap="round"/>` +
          `<ellipse cx="${x - .5}" cy="${r2(y + 7.6)}" rx="2.3" ry="2.7" fill="#f8cbc4" stroke="${C.line}" stroke-width="1"/><circle cx="${x - 1.1}" cy="${r2(y + 6.8)}" r=".7" fill="#fff"/>`;
      }
    }
    s += `<g fill="#2f5a55" opacity=".16" filter="url(#${sh})"><path d="${stem}" fill="none" stroke="#2f5a55" stroke-width="3.4" transform="translate(0 3)"/>${under}</g>`;
    s += `<path d="${stem}" fill="none" stroke="${C.line}" stroke-width="3.8" stroke-linecap="round"/>`;
    s += `<path d="${stem}" fill="none" stroke="#8db466" stroke-width="2"/><path d="${stem}" fill="none" stroke="#c4e09e" stroke-width=".7" transform="translate(0 -.5)"/>`;
    s += deco;
    const vc = A.uid('vc');
    return A.svg(w, 18, `<defs><clipPath id="${vc}"><rect width="128" height="18"/></clipPath></defs><g clip-path="url(#${vc})">${s}</g>`);
  }
  function dangerLine(warn) {
    const fill = warn ? '#d9675f' : '#b8976a';
    let d = '';
    for (let i = 0; i < 8; i++) d += `M${3.5 + i * 16} 3H${12.5 + i * 16}`;
    return A.svg(128, 6, `<path d="${d}" stroke="#fffaf0" stroke-opacity=".92" stroke-width="4.4" stroke-linecap="round"/><path d="${d}" stroke="${fill}" stroke-width="2.4" stroke-linecap="round"/>`);
  }
  function dangerFlag(right, warn) {
    const fg = A.uid('df');
    let s = `<defs>${A.lin(fg, warn ? [[0, '#f2a19a'], [1, '#d4635c']] : [[0, '#f6c3b9'], [1, '#e28e84']])}</defs>`;
    s += A.contactShadow(6.4, 17.4, 3.6, 1, .2);
    s += `<rect x="4.8" y="3" width="2.6" height="14.6" rx="1.3" fill="${W.l3}" stroke="${C.line}" stroke-width="1.2"/>`;
    s += `<path d="M7.2 2.6Q10.4 3 13.2 5.4Q10.4 7.6 7.2 8.4Z" fill="url(#${fg})" stroke="${C.line}" stroke-width="1.2" stroke-linejoin="round"/>`;
    s += A.dot(9.2, 4.6, .8, '#fff', .8) + `<circle cx="6.1" cy="2.6" r="1.6" fill="${C.butter}" stroke="${C.line}" stroke-width="1"/>`;
    return A.svg(14, 18, right ? `<g transform="translate(14 0) scale(-1 1)">${s}</g>` : s);
  }

  // ------------------------------------------------------------ BUB-ART-06 pop fx 40x40 x4 (white, tint in engine)
  function pop(f) {
    const cx = 20, cy = 20;
    const drop = (a, dist, size, op) => {
      const x = cx + dist * Math.cos(a * deg), y = cy + dist * Math.sin(a * deg);
      return `<path d="M0 ${-size}Q${size * .9} ${-size * .1} 0 ${size * 1.25}Q${-size * .9} ${-size * .1} 0 ${-size}Z" transform="translate(${r2(x)} ${r2(y)}) rotate(${a - 90})" fill="#fff" opacity="${op}"/>`;
    };
    const star = (a, dist, rr, op) => A.sparkle(cx + dist * Math.cos(a * deg), cy + dist * Math.sin(a * deg), rr, '#fff', { opacity: op });
    let s = '';
    if (f === 0) {
      s += `<circle cx="${cx}" cy="${cy}" r="7.5" fill="#fff" opacity=".9"/><circle cx="${cx}" cy="${cy}" r="10" fill="none" stroke="#fff" stroke-width="2.6" opacity=".95"/>`;
      for (const a of [-60, 30, 120, 210]) s += drop(a, 12.6, 1.6, .95);
    } else if (f === 1) {
      s += `<circle cx="${cx}" cy="${cy}" r="4.5" fill="#fff" opacity=".45"/><circle cx="${cx}" cy="${cy}" r="13" fill="none" stroke="#fff" stroke-width="2.1" opacity=".85"/>`;
      for (const a of [-80, -20, 40, 100, 160, 220]) s += drop(a, 14.6, 2.3, .95);
      s += star(-50, 9, 3.4, .95) + star(140, 9.5, 2.8, .9);
    } else if (f === 2) {
      s += `<circle cx="${cx}" cy="${cy}" r="15.6" fill="none" stroke="#fff" stroke-width="1.4" stroke-dasharray="7 4.2" opacity=".6"/>`;
      for (const a of [-70, -10, 50, 110, 170, 230]) s += drop(a, 17.2, 1.9, .8);
      s += star(-40, 12.4, 2.9, .85) + star(80, 13, 2.4, .8) + star(190, 12, 2.6, .8);
    } else {
      for (const a of [-60, 0, 60, 120, 180, 240]) s += `<circle cx="${r2(cx + 18 * Math.cos(a * deg))}" cy="${r2(cy + 18 * Math.sin(a * deg))}" r="1.2" fill="#fff" opacity=".5"/>`;
      s += star(-30, 15, 2.2, .6) + star(150, 15.4, 1.9, .55);
    }
    return A.svg(40, 40, s);
  }

  // ------------------------------------------------------------ BUB-UI-02 bottom panels
  // gauge tray 178x68 at (12,322); image pads 2,2,2,4
  function gaugePanel() {
    const ox = 2, oy = 2;
    let s = card(ox, oy, 178, 68, 12, { seed: 3 });
    // divider between the two rows (cabinet draws it at y 357)
    s += `<path d="M${ox + 9} ${oy + 35}H${ox + 169}" stroke="#c6a67c" stroke-opacity=".7" stroke-width="1.2" stroke-dasharray="1.5 3.5" stroke-linecap="round"/>`;
    // five bead sockets (下压) at x 52 + i*19, y 334, 15x11
    for (let i = 0; i < 5; i++) s += well(ox + 40 + i * 19, oy + 12, 15, 11, 5.5);
    // energy groove (能量) at (52,365,93,11) and lamp socket at (155,370)
    s += well(ox + 40, oy + 43, 93, 11, 5.5);
    s += `<circle cx="${ox + 143}" cy="${oy + 48}" r="6.2" fill="#eedfc2" stroke="#c5a578" stroke-width="1"/><path d="M${ox + 138.6} ${oy + 46}A5 5 0 0 1 ${ox + 145} ${oy + 43.4}" fill="none" stroke="#7a5532" stroke-opacity=".25" stroke-width="1.4" stroke-linecap="round"/>`;
    // clover tucked at the top-left corner (clear of the 下压 label)
    s += A.clover(ox + 5.2, oy + 5.6, 4.2, { fill: C.leafLight });
    return A.svg(182, 74, s);
  }
  // next-bubble tray 146x68 at (292,322); cup centre (322,356) r 19; hint chip behind 点击 / X 换色
  function slotPanel() {
    const ox = 2, oy = 2, cx = ox + 30, cy = oy + 34;
    const rg = A.uid('sr'), hg = A.uid('sh'), cc = A.uid('sc'), cb = A.uid('sb');
    let s = card(ox, oy, 146, 68, 12, { seed: 5 });
    s += `<defs>${A.lin(rg, [[0, W.hi], [.6, W.l2], [1, W.l4]])}${A.rad(hg, [[0, '#d7b580'], [.7, '#bf9560'], [1, '#a77d4c']], .45, .62, .6)}
      <clipPath id="${cc}"><circle cx="${cx}" cy="${cy}" r="19"/></clipPath>${A.blurFilter(cb, 1.6)}</defs>`;
    // hint chip
    s += `<path d="${A.rr(ox + 53, oy + 37.5, 88, 15, 7.5)}" fill="#f4e7cf" opacity=".9"/><path d="${A.rr(ox + 53.5, oy + 38, 87, 14, 7)}" fill="none" stroke="#d9bf96" stroke-width="1" stroke-dasharray="2 2.4"/>`;
    // cup: wooden rim + recessed hollow
    s += A.contactShadow(cx + 1, cy + 2.4, 23, 21, .16);
    s += `<circle cx="${cx}" cy="${cy}" r="22.4" fill="url(#${rg})" stroke="${C.line}" stroke-width="1.8"/>`;
    s += `<circle cx="${cx}" cy="${cy}" r="20.4" fill="none" stroke="#fffdf4" stroke-opacity=".7" stroke-width="1.2"/>`;
    s += `<circle cx="${cx}" cy="${cy}" r="19" fill="url(#${hg})"/>`;
    s += `<g clip-path="url(#${cc})"><circle cx="${cx}" cy="${cy}" r="21" fill="none" stroke="#5b3d27" stroke-opacity=".45" stroke-width="6" filter="url(#${cb})" transform="translate(1 1.8)"/></g>`;
    s += `<circle cx="${cx}" cy="${cy}" r="19" fill="none" stroke="#7a5532" stroke-width="1.1"/>`;
    s += `<path d="M${cx - 12.5} ${cy + 13.8}A18.4 18.4 0 0 0 ${cx + 14.6} ${cy + 11}" fill="none" stroke="#fff" stroke-opacity=".35" stroke-width="1.2" stroke-linecap="round"/>`;
    // a clover tucked at the top-right corner of the tray
    s += A.clover(ox + 140, oy + 6.5, 4.6, { fill: C.leafLight });
    return A.svg(150, 74, s);
  }
  function cupHover() {
    const c = 24;
    const gl = A.uid('ch');
    let s = `<defs>${A.rad(gl, [[0, C.butter, 0], [.72, C.butter, 0], [.84, C.butter, .7], [1, C.butter, 0]])}</defs>`;
    s += `<circle cx="${c}" cy="${c}" r="24" fill="url(#${gl})"/>`;
    s += `<circle cx="${c}" cy="${c}" r="20.6" fill="none" stroke="#fff6dc" stroke-width="2.2"/><circle cx="${c}" cy="${c}" r="22.6" fill="none" stroke="#d6a95a" stroke-opacity=".8" stroke-width="1.2"/>`;
    s += A.sparkle(c + 17, c - 16.5, 3.6, C.butter, { stroke: '#c99a52', sw: .7 }) + A.sparkle(c - 18, c + 15, 2.4, '#fff', {});
    return A.svg(48, 48, s);
  }
  function bead(kind) { // 15x11 jelly bean at pad 2,2,2,3
    const t = kind === 'warn' ? { l: '#f6b49a', b: '#e07e5e', d: '#b85a3e', e: '#9c4a2e' } : { l: '#cfe8a6', b: '#9fc673', d: '#7aa253', e: '#5a7f40' };
    const g = A.uid('bd');
    let s = `<defs>${A.lin(g, [[0, t.l], [.55, t.b], [1, t.d]])}</defs>`;
    s += `<rect x="2" y="3.2" width="15" height="11" rx="5.5" fill="${t.e}" opacity=".45"/>`;
    s += `<rect x="2.6" y="2.6" width="13.8" height="9.8" rx="4.9" fill="url(#${g})" stroke="${C.line}" stroke-width="1.3"/>`;
    s += `<rect x="5" y="4.3" width="7" height="2" rx="1" fill="#fff" opacity=".75"/>` + A.dot(13.4, 5.2, .7, '#fff', .9);
    return A.svg(19, 16, s);
  }
  function energyFill(ready) { // 9-slice bar, visible 24x7 (stretch to the filled width)
    const t = ready ? { l: '#ecd9f8', b: '#b996dc', d: '#8f6bb8' } : { l: '#dfcdec', b: '#a98bc6', d: '#7e62a3' };
    const g = A.uid('ef');
    return A.svg(24, 7, `<defs>${A.lin(g, [[0, t.l], [.55, t.b], [1, t.d]])}</defs><rect x=".5" y=".5" width="23" height="6" rx="3" fill="url(#${g})" stroke="${C.line}" stroke-opacity=".7" stroke-width="1"/><rect x="3" y="1.6" width="18" height="1.3" rx=".65" fill="#fff" opacity="${ready ? .8 : .6}"/>`);
  }
  function lamp(on) {
    if (!on) return A.svg(16, 16, `<circle cx="8" cy="8" r="4.4" fill="#d7c6a4" stroke="${C.line}" stroke-width="1.1"/><circle cx="6.8" cy="6.7" r="1.3" fill="#fff" opacity=".7"/>`);
    const g = A.uid('lg'), b = A.uid('lb');
    return A.svg(16, 16, `<defs>${A.rad(g, [[0, '#fff', 1], [.4, '#d9b8ec', .8], [1, '#d9b8ec', 0]])}${A.rad(b, [[0, '#f6ecff'], [.6, '#c39be0'], [1, '#8f62b0']], .38, .34, .7)}</defs>` +
      `<circle cx="8" cy="8" r="8" fill="url(#${g})" opacity=".85"/><circle cx="8" cy="8" r="4.4" fill="url(#${b})" stroke="${C.line}" stroke-width="1.1"/><circle cx="6.7" cy="6.6" r="1.4" fill="#fff"/>`);
  }
  function plate(kind) { // status plate 72x16 at (204,372); pad 2,1,2,3
    const t = kind === 'warn' ? { top: '#fde6d8', bot: '#f5d0bb', line: '#b56b48' } : kind === 'ready' ? { top: '#f7eefb', bot: '#eadcf3', line: '#9b74b8' } : { top: '#fffaf0', bot: '#f1e3c6', line: W.deep };
    let s = card(2, 1, 72, 16, 6, { top: t.top, bot: t.bot, line: t.line, sw: 1.4, lip: 1.8, inner: false });
    s += `<path d="M8.5 3.4H67.5" stroke="#fff" stroke-opacity=".75" stroke-width="1" stroke-linecap="round"/>`;
    for (const x of [8, 68]) s += `<circle cx="${x}" cy="9" r="1.7" fill="${W.l4}" stroke="${t.line}" stroke-width=".8"/><circle cx="${x - .45}" cy="8.5" r=".6" fill="#fff" opacity=".8"/>`;
    return A.svg(76, 20, s);
  }

  // ------------------------------------------------------------ BUB-UI-03 header pieces
  function titleTag() { // visible (6,5) 108x38; pad 2,2,2,4; sprout sits in the free lower-right corner
    const ox = 2, oy = 2;
    let s = card(ox, oy, 108, 38, 11, { seed: 2, lip: 2.2 });
    s += A.sprout(ox + 96, oy + 34, .82, {});
    s += A.sparkle(ox + 84.5, oy + 27.5, 2.4, C.butter, { stroke: '#c99a52', sw: .6 });
    return A.svg(112, 44, s);
  }
  function scoreBoard() { // visible (122,3) 180x44; pad 2,2,2,3; goal groove at screen (125..299, 40.5..44.5)
    const ox = 2, oy = 2;
    let s = card(ox, oy, 180, 44, 12, { seed: 4, lip: 1.8, top: '#fffcf5', bot: '#f8edd8' });
    s += well(ox + 3, oy + 37.5, 174, 4, 2, { fill: '#ead6b0', shadeA: .28, blur: .6 });
    s += `<path d="M${ox + 14} ${oy + 4.2}H${ox + 166}" stroke="#fff" stroke-opacity=".8" stroke-width="1" stroke-linecap="round"/>`;
    return A.svg(184, 49, s);
  }
  function coinIcon() { return A.svg(16, 16, coinFace(8, 7.6, 6.6)); }

  // ------------------------------------------------------------ catalogue
  const T = (x, y) => `${x},${y}`;
  function assets() {
    const out = [];
    const add = (name, w, h, svg, data) => out.push({ name, w, h, svg, data: data || {} });
    add('bub_cabinet', 480, 400, cabinet(), { id: 'BUB-UI-01', place: T(0, 0), layer: 'cabinet', shell: '1', note: '整窗木框。台面窗口 RECESS(38,52,404,262) r12 全透明，发射口袋内已画好水面。' });
    add('bub_pond', 404, 262, pond(), { id: 'BUB-ART-01', place: T(38, 52), layer: 'behind_cabinet', note: '不透明池塘底图，画在机框后面。' });
    add('bub_vine_beam', 128, 18, vine(), { id: 'BUB-ART-05', place: T(38, 52), stretch: 'tile', tile: 'x', layer: 'behind_cabinet', note: '顶部花藤，横向平铺 404 宽（周期 128）。' });
    for (let i = 0; i < 6; i++) add(`bub_ball_${i}_${BUB[i].name}`, 36, 36, bubble(i), { id: 'BUB-ART-02', color: String(i), anchor: T(18, 18), note: '普通泡泡，按 Grid.RADIUS=18 出图；发射位按 14/18、储珠杯按 13/18 缩放。' });
    for (let i = 0; i < 6; i++) add(`bub_sym_${i}_${SYM[i]}`, 12, 12, symbol(i), { id: 'BUB-ART-02', color: String(i), anchor: T(6, 6), note: '色弱符号，叠在泡泡中心。' });
    add('bub_ball_bomb', 36, 36, bomb(), { id: 'BUB-ART-03', color: '6', anchor: T(18, 18), note: '炸弹泡泡（Rules.BOMB=6），铜帽和引信已画在内。' });
    add('bub_ball_rainbow', 36, 36, rainbow(), { id: 'BUB-ART-03', color: '7', anchor: T(18, 18), note: '彩虹万能泡泡（Rules.RAINBOW=7），珍珠底。' });
    add('bub_ball_coin', 36, 36, coinBubble(), { id: 'BUB-ART-03', color: '8', anchor: T(18, 18), note: '金币泡泡整颗版（Rules.GOLD=8 一族）。' });
    add('bub_mark_coin', 36, 36, coinMark(), { id: 'BUB-ART-03', anchor: T(18, 18), note: '带 gold 标记的普通泡泡：叠在彩色泡泡上，颜色仍可辨认。' });
    for (const m of ['smile', 'happy', 'worry']) add(`bub_launcher_base${m === 'smile' ? '' : '_' + m}`, 64, 40, launcherBase(m), { id: 'BUB-ART-04', place: T(208, 324), pivot: T(32, 5), note: '发射器底座，不旋转；托环中心 = PIVOT(240,329)。' });
    add('bub_launcher_barrel', 24, 48, launcherBarrel(), { id: 'BUB-ART-04', pivot: T(12, 48), place: T(228, 281), note: '炮管，绕 pivot 旋转，pivot 对齐 (240,329)；rotation = direction.angle() + PI/2。' });
    add('bub_danger_line', 128, 6, dangerLine(false), { id: 'BUB-ART-05', place: T(43, 289), stretch: 'tile', tile: 'x', note: '警戒线，平铺 394 宽，中心线 y = 292.24。' });
    add('bub_danger_line_warn', 128, 6, dangerLine(true), { id: 'BUB-ART-05', place: T(43, 289), stretch: 'tile', tile: 'x', note: '警戒线（剩 1 次 / 结束闪烁）。' });
    add('bub_danger_flag_l', 14, 18, dangerFlag(false, false), { id: 'BUB-ART-05', place: T(37, 276), note: '警戒线左端小旗。' });
    add('bub_danger_flag_r', 14, 18, dangerFlag(true, false), { id: 'BUB-ART-05', place: T(429, 276), note: '警戒线右端小旗。' });
    for (let f = 0; f < 4; f++) add(`bub_pop_${f}`, 40, 40, pop(f), { id: 'BUB-ART-06', anchor: T(20, 20), frames: '4', fps: '24', note: '消除特效白色帧，modulate 成泡泡颜色。' });
    add('bub_gauge_panel', 182, 74, gaugePanel(), { id: 'BUB-UI-02', visible: '178,68', pad: '2,2,2,4', place: T(12, 322), note: '左侧仪表托盘：5 个下压凹槽 + 能量槽 + 就绪灯座已画在内。' });
    add('bub_bead_on', 19, 16, bead('on'), { id: 'BUB-UI-02', visible: '15,11', pad: '2,2,2,3', place: T(52, 334), step: '19,0', note: '下压计数豆（已用）。第 i 颗放在 (52+19i, 334)。' });
    add('bub_bead_warn', 19, 16, bead('warn'), { id: 'BUB-UI-02', visible: '15,11', pad: '2,2,2,3', place: T(52, 334), step: '19,0', note: '下压计数豆（剩 1 次警告）。' });
    add('bub_energy_fill', 24, 7, energyFill(false), { id: 'BUB-UI-02', visible: '24,7', pad: '0,0,0,0', slice: '4,0,4,0', stretch: 'stretch', place: T(54, 367), note: '能量填充，横向九宫格，宽 = 89 × 能量比例。' });
    add('bub_energy_fill_ready', 24, 7, energyFill(true), { id: 'BUB-UI-02', visible: '24,7', pad: '0,0,0,0', slice: '4,0,4,0', stretch: 'stretch', place: T(54, 367), note: '能量满（就绪）。' });
    add('bub_lamp_off', 16, 16, lamp(false), { id: 'BUB-UI-02', anchor: T(8, 8), place: T(147, 362), note: '就绪灯（未满），中心 (155,370)。' });
    add('bub_lamp_on', 16, 16, lamp(true), { id: 'BUB-UI-02', anchor: T(8, 8), place: T(147, 362), note: '就绪灯（满）。' });
    add('bub_slot_panel', 150, 74, slotPanel(), { id: 'BUB-UI-02', visible: '146,68', pad: '2,2,2,4', place: T(292, 322), note: '右侧储珠托盘：储珠杯 r19（中心 322,356）+ 换色提示底。' });
    add('bub_slot_cup_hover', 48, 48, cupHover(), { id: 'BUB-UI-02', anchor: T(24, 24), place: T(298, 332), note: '悬停 NEXT_HIT 时叠在储珠杯上。' });
    for (const k of ['normal', 'warn', 'ready']) add(`bub_plate${k === 'normal' ? '' : '_' + k}`, 76, 20, plate(k), { id: 'BUB-UI-02', visible: '72,16', pad: '2,1,2,3', slice: '10,6,10,8', content: '10,1,10,1', stretch: 'stretch', place: T(204, 372), note: '状态铭牌（准备发射 / 即将下压 / 就绪）。' });
    add('bub_title_tag', 112, 44, titleTag(), { id: 'BUB-UI-03', visible: '108,38', pad: '2,2,2,4', place: T(6, 5), note: '顶栏左侧名牌：标题与关卡文字由引擎画。' });
    add('bub_score_board', 184, 49, scoreBoard(), { id: 'BUB-UI-03', visible: '180,44', pad: '2,2,2,3', slice: '16,16,16,14', content: '4,2,4,6', stretch: 'stretch', place: T(122, 3), note: '顶栏中间分数牌，底部凹槽装金币进度条。' });
    add('bub_coin_icon', 16, 16, coinIcon(), { id: 'BUB-UI-03', anchor: T(8, 8), note: '金币图标（预计金币、飞金币）。' });
    return out;
  }

  root.BubbleArt = { G, W, P, BUB, SYM, cabinet, pond, bubble, symbol, bomb, rainbow, coinBubble, coinMark, launcherBase, launcherBarrel, vine, dangerLine, dangerFlag, pop, gaugePanel, slotPanel, cupHover, bead, energyFill, lamp, plate, titleTag, scoreBoard, coinIcon, card, well, assets };
})(typeof window !== 'undefined' ? window : globalThis);
