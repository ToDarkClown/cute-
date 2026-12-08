// 守住萝卜田 · 萌系田园插画助手（小院手账 · 萌芽版 v2）
// Shared SVG primitives so every module draws faces, gloss, outlines, wood and
// decorations the same way. Browser: window.Art. Node: require('./art.js').
// Every function returns an SVG string. Coordinates are @1x logical pixels; render
// at device scale 2/3 for @2x/@3x. Ids must be unique per document: use Art.uid().
(function (root) {
  const C = {
    ink: '#4a3221', line: '#5b3d27', lineSoft: '#7a573a', white: '#ffffff',
    cream: '#fffcf4', paper: '#fff8e9', paperWarm: '#fbf1dd', paperDeep: '#f3e6cd', paperDark: '#e9d7b6',
    rule: '#e0cbaa', ruleStrong: '#c6a67c',
    leafSoft: '#edf3de', leafPale: '#cfe3b3', leafLight: '#a8c97f', leafMid: '#8db466', leaf: '#6f8f4f', leafDark: '#4f6b39', leafDeep: '#3c5329',
    mint: '#cde6c0', mintSoft: '#eaf4e2',
    clayLight: '#eaa27c', clay: '#d0805a', clayDark: '#a55a37', claySoft: '#f8e5d8',
    peach: '#f8c9a0', peachSoft: '#fde9d6',
    wheat: '#e9c27a', gold: '#d4a94c', goldDark: '#8f6c22', coin: '#ffd36d', butter: '#fdebb0', butterSoft: '#fff6d8',
    skySoft: '#e4f0f1', skyLight: '#b8d8e0', sky: '#8fb6bf', skyDark: '#5d8792', skyDeep: '#3f6670',
    blush: '#f29b8f', roseSoft: '#fde4dc', rose: '#e58a7f', radish: '#d9675f', radishDark: '#a8453f',
    lilacSoft: '#f1eaf8', lilacLight: '#d6c3ec', lilac: '#b49ad6', lilacDark: '#7e62a6',
    wood1: '#f0c995', wood2: '#d9a467', wood3: '#b07443', woodEdge: '#6e4527', woodDeep: '#4f3018',
    enamel: '#2f4a3a', enamelDeep: '#22362b', enamelLight: '#4a6c57', brass: '#d1aa52', brassLight: '#f0d690', brassDark: '#8a6a24',
    shadow: 'rgba(74,50,33,.20)',
  };
  let n = 0;
  const uid = (p = 'a') => `${p}${++n}`;
  const r2 = v => Math.round(v * 100) / 100;

  // ---------------------------------------------------------------- basics
  function svg(w, h, body, attrs = '') {
    return `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" ${attrs}>${body}</svg>`;
  }
  function rr(x, y, w, h, r) {
    const k = Math.max(0, Math.min(r, w / 2, h / 2));
    return `M${r2(x + k)} ${r2(y)}H${r2(x + w - k)}A${k} ${k} 0 0 1 ${r2(x + w)} ${r2(y + k)}V${r2(y + h - k)}A${k} ${k} 0 0 1 ${r2(x + w - k)} ${r2(y + h)}H${r2(x + k)}A${k} ${k} 0 0 1 ${r2(x)} ${r2(y + h - k)}V${r2(y + k)}A${k} ${k} 0 0 1 ${r2(x + k)} ${r2(y)}Z`;
  }
  function lin(id, stops, x1 = 0, y1 = 0, x2 = 0, y2 = 1) {
    return `<linearGradient id="${id}" x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}">${stops.map(([o, c, a]) => `<stop offset="${o}" stop-color="${c}"${a != null ? ` stop-opacity="${a}"` : ''}/>`).join('')}</linearGradient>`;
  }
  function rad(id, stops, cx = .5, cy = .5, r = .5, fx, fy) {
    return `<radialGradient id="${id}" cx="${cx}" cy="${cy}" r="${r}"${fx != null ? ` fx="${fx}" fy="${fy}"` : ''}>${stops.map(([o, c, a]) => `<stop offset="${o}" stop-color="${c}"${a != null ? ` stop-opacity="${a}"` : ''}/>`).join('')}</radialGradient>`;
  }

  // Paper grain clipped to whatever shape uses the filter.
  function grainFilter(id, o = {}) {
    const f = o.freq ?? .9, a = o.alpha ?? .2, s = o.seed ?? 3, t = o.tone ?? [.42, .3, .18];
    return `<filter id="${id}" x="0" y="0" width="100%" height="100%" color-interpolation-filters="sRGB"><feTurbulence type="fractalNoise" baseFrequency="${f}" numOctaves="3" seed="${s}"/><feColorMatrix values="0 0 0 0 ${t[0]}  0 0 0 0 ${t[1]}  0 0 0 0 ${t[2]}  ${a * 2.2} 0 0 0 ${-a * .9}"/><feComposite in2="SourceAlpha" operator="in"/></filter>`;
  }
  // Long soft wood fibres.
  function woodFilter(id, o = {}) {
    const a = o.alpha ?? .32, s = o.seed ?? 5, fx = o.fx ?? .012, fy = o.fy ?? .28;
    return `<filter id="${id}" x="0" y="0" width="100%" height="100%" color-interpolation-filters="sRGB"><feTurbulence type="fractalNoise" baseFrequency="${fx} ${fy}" numOctaves="3" seed="${s}"/><feColorMatrix values="0 0 0 0 .33  0 0 0 0 .19  0 0 0 0 .08  ${a * 2.6} 0 0 0 ${-a * 1.15}"/><feComposite in2="SourceAlpha" operator="in"/></filter>`;
  }
  // Soft blur used for glows and contact shadows.
  function blurFilter(id, sd = 2) {
    return `<filter id="${id}" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="${sd}"/></filter>`;
  }

  // ---------------------------------------------------------------- tiny decorations
  function sparkle(x, y, r, fill = '#fff', o = {}) {
    const k = .2 * r;
    const d = `M${r2(x)} ${r2(y - r)}Q${r2(x + k)} ${r2(y - k)} ${r2(x + r)} ${r2(y)}Q${r2(x + k)} ${r2(y + k)} ${r2(x)} ${r2(y + r)}Q${r2(x - k)} ${r2(y + k)} ${r2(x - r)} ${r2(y)}Q${r2(x - k)} ${r2(y - k)} ${r2(x)} ${r2(y - r)}Z`;
    return `<path d="${d}" fill="${fill}"${o.stroke ? ` stroke="${o.stroke}" stroke-width="${o.sw || 1}" stroke-linejoin="round"` : ''}${o.opacity != null ? ` opacity="${o.opacity}"` : ''}/>`;
  }
  function heart(x, y, s, fill = C.rose, o = {}) {
    // centred on (x, y), s = width
    const w = s / 2, h = s * .9;
    const d = `M${r2(x)} ${r2(y + h * .5)}C${r2(x - w * 1.15)} ${r2(y - h * .05)} ${r2(x - w * .9)} ${r2(y - h * .62)} ${r2(x)} ${r2(y - h * .22)}C${r2(x + w * .9)} ${r2(y - h * .62)} ${r2(x + w * 1.15)} ${r2(y - h * .05)} ${r2(x)} ${r2(y + h * .5)}Z`;
    return `<path d="${d}" fill="${fill}"${o.stroke ? ` stroke="${o.stroke}" stroke-width="${o.sw || 1.2}" stroke-linejoin="round"` : ''}/>` +
      (o.gloss === false ? '' : `<ellipse cx="${r2(x - w * .42)}" cy="${r2(y - h * .18)}" rx="${r2(w * .2)}" ry="${r2(h * .12)}" transform="rotate(-35 ${r2(x - w * .42)} ${r2(y - h * .18)})" fill="#fff" opacity=".7"/>`);
  }
  function flower(x, y, r, o = {}) {
    const petals = o.petals || 5, petal = o.petal || C.cream, center = o.center || C.coin, line = o.line ?? C.line, sw = o.sw ?? Math.max(.8, r * .16);
    const pr = r * .48, d = r * .52, rot = o.rot || -90;
    let shapes = '';
    for (let i = 0; i < petals; i++) {
      const a = (rot + i * 360 / petals) * Math.PI / 180;
      shapes += `<circle cx="${r2(x + Math.cos(a) * d)}" cy="${r2(y + Math.sin(a) * d)}" r="${r2(pr)}"/>`;
    }
    const outline = line ? `<g fill="${line}" stroke="${line}" stroke-width="${r2(sw * 2)}">${shapes}</g>` : '';
    return `<g>${outline}<g fill="${petal}">${shapes}</g><circle cx="${r2(x)}" cy="${r2(y)}" r="${r2(r * .34)}" fill="${center}"${line ? ` stroke="${line}" stroke-width="${r2(sw * .8)}"` : ''}/><circle cx="${r2(x - r * .1)}" cy="${r2(y - r * .12)}" r="${r2(r * .1)}" fill="#fff" opacity=".8"/></g>`;
  }
  function leaf(x, y, len, angle = 0, o = {}) {
    const fill = o.fill || C.leafLight, line = o.line ?? C.line, sw = o.sw ?? Math.max(.8, len * .09), w = o.width ?? .42;
    const d = `M0 0Q${r2(len * .42)} ${r2(-len * w)} ${r2(len)} 0Q${r2(len * .42)} ${r2(len * w)} 0 0Z`;
    return `<g transform="translate(${r2(x)} ${r2(y)}) rotate(${angle})"><path d="${d}" fill="${fill}"${line ? ` stroke="${line}" stroke-width="${r2(sw)}" stroke-linejoin="round"` : ''}/>` +
      (o.vein === false ? '' : `<path d="M${r2(len * .12)} 0Q${r2(len * .45)} ${r2(-len * .04)} ${r2(len * .72)} 0" fill="none" stroke="${o.vein || 'rgba(255,255,255,.55)'}" stroke-width="${r2(Math.max(.6, sw * .7))}" stroke-linecap="round"/>`) + `</g>`;
  }
  function sprout(x, y, s = 1, o = {}) {
    // stem base at (x, y), grows up; s = 1 is ~14 px tall
    const line = o.line ?? C.line, sw = (o.sw ?? 1.3) * s;
    return `<g><path d="M${x} ${y}q${r2(-.4 * s)} ${r2(-5 * s)} ${r2(.2 * s)} ${r2(-8.5 * s)}" fill="none" stroke="${line}" stroke-width="${r2(sw * 1.9)}" stroke-linecap="round"/><path d="M${x} ${y}q${r2(-.4 * s)} ${r2(-5 * s)} ${r2(.2 * s)} ${r2(-8.5 * s)}" fill="none" stroke="${o.stem || C.leafMid}" stroke-width="${r2(sw * .9)}" stroke-linecap="round"/>` +
      leaf(x + .2 * s, y - 8 * s, 7.5 * s, -150, { fill: o.fill || C.leafLight, line, sw: sw * .85 }) + leaf(x + .2 * s, y - 8 * s, 8 * s, -28, { fill: o.fill2 || C.leafMid, line, sw: sw * .85 }) + `</g>`;
  }
  function clover(x, y, r, o = {}) {
    const fill = o.fill || C.leafLight, line = o.line ?? C.line;
    let h = '';
    for (const a of [-90, 30, 150]) {
      const t = a * Math.PI / 180;
      h += heart(x + Math.cos(t) * r * .55, y + Math.sin(t) * r * .55, r * 1.05, fill, { stroke: line, sw: Math.max(.7, r * .14), gloss: false }).replace('<path', `<path transform="rotate(${a + 90} ${r2(x + Math.cos(t) * r * .55)} ${r2(y + Math.sin(t) * r * .55)})"`);
    }
    return `<g>${h}</g>`;
  }
  function gloss(x, y, w, h, a = .6, rot = 0) {
    return `<rect x="${r2(x)}" y="${r2(y)}" width="${r2(w)}" height="${r2(h)}" rx="${r2(h / 2)}" fill="#fff" opacity="${a}"${rot ? ` transform="rotate(${rot} ${r2(x + w / 2)} ${r2(y + h / 2)})"` : ''}/>`;
  }
  function dot(x, y, r, fill = '#fff', a = 1) { return `<circle cx="${r2(x)}" cy="${r2(y)}" r="${r2(r)}" fill="${fill}"${a !== 1 ? ` opacity="${a}"` : ''}/>`; }
  function contactShadow(cx, cy, rx, ry, a = .18) {
    return `<ellipse cx="${r2(cx)}" cy="${r2(cy)}" rx="${r2(rx)}" ry="${r2(ry)}" fill="${C.ink}" opacity="${a}"/>`;
  }

  // Cute face. s = 1 suits a ~22 px head; mood: smile | happy | sleep | wow | wink | worry
  function face(x, y, s = 1, mood = 'smile', o = {}) {
    const ink = o.ink || C.ink, ex = (o.spread ?? 4.4) * s, sw = r2(1.15 * s);
    let eyes = '';
    if (mood === 'happy') eyes = `<path d="M${r2(x - ex - 1.7 * s)} ${r2(y + .7 * s)}q${r2(1.7 * s)} ${r2(-2.4 * s)} ${r2(3.4 * s)} 0M${r2(x + ex - 1.7 * s)} ${r2(y + .7 * s)}q${r2(1.7 * s)} ${r2(-2.4 * s)} ${r2(3.4 * s)} 0" fill="none" stroke="${ink}" stroke-width="${sw}" stroke-linecap="round"/>`;
    else if (mood === 'sleep') eyes = `<path d="M${r2(x - ex - 1.7 * s)} ${r2(y - .3 * s)}q${r2(1.7 * s)} ${r2(2 * s)} ${r2(3.4 * s)} 0M${r2(x + ex - 1.7 * s)} ${r2(y - .3 * s)}q${r2(1.7 * s)} ${r2(2 * s)} ${r2(3.4 * s)} 0" fill="none" stroke="${ink}" stroke-width="${sw}" stroke-linecap="round"/>`;
    else if (mood === 'wink') eyes = `<ellipse cx="${r2(x - ex)}" cy="${r2(y)}" rx="${r2(1.25 * s)}" ry="${r2(1.55 * s)}" fill="${ink}"/><circle cx="${r2(x - ex + .45 * s)}" cy="${r2(y - .6 * s)}" r="${r2(.5 * s)}" fill="#fff"/><path d="M${r2(x + ex - 1.7 * s)} ${r2(y + .5 * s)}q${r2(1.7 * s)} ${r2(-2.2 * s)} ${r2(3.4 * s)} 0" fill="none" stroke="${ink}" stroke-width="${sw}" stroke-linecap="round"/>`;
    else {
      const ry = mood === 'wow' ? 1.9 : 1.6;
      for (const sx of [-1, 1]) eyes += `<ellipse cx="${r2(x + sx * ex)}" cy="${r2(y)}" rx="${r2(1.3 * s)}" ry="${r2(ry * s)}" fill="${ink}"/><circle cx="${r2(x + sx * ex + .45 * s)}" cy="${r2(y - .65 * s)}" r="${r2(.52 * s)}" fill="#fff"/>`;
    }
    let mouth;
    if (mood === 'wow') mouth = `<ellipse cx="${r2(x)}" cy="${r2(y + 3 * s)}" rx="${r2(1.2 * s)}" ry="${r2(1.4 * s)}" fill="${o.mouthFill || '#b9574d'}" stroke="${ink}" stroke-width="${r2(.8 * s)}"/>`;
    else if (mood === 'worry') mouth = `<path d="M${r2(x - 1.6 * s)} ${r2(y + 3.4 * s)}q${r2(1.6 * s)} ${r2(-1.4 * s)} ${r2(3.2 * s)} 0" fill="none" stroke="${ink}" stroke-width="${sw}" stroke-linecap="round"/>`;
    else mouth = `<path d="M${r2(x - 1.9 * s)} ${r2(y + 2.3 * s)}q${r2(.95 * s)} ${r2(1.2 * s)} ${r2(1.9 * s)} 0q${r2(.95 * s)} ${r2(1.2 * s)} ${r2(1.9 * s)} 0" fill="none" stroke="${ink}" stroke-width="${r2(1 * s)}" stroke-linecap="round" stroke-linejoin="round"/>`;
    const blush = o.blush === false ? '' : `<ellipse cx="${r2(x - ex - 2.1 * s)}" cy="${r2(y + 2.5 * s)}" rx="${r2(2 * s)}" ry="${r2(1.2 * s)}" fill="${o.blushColor || C.blush}" opacity="${o.blushAlpha ?? .6}"/><ellipse cx="${r2(x + ex + 2.1 * s)}" cy="${r2(y + 2.5 * s)}" rx="${r2(2 * s)}" ry="${r2(1.2 * s)}" fill="${o.blushColor || C.blush}" opacity="${o.blushAlpha ?? .6}"/>`;
    return `<g>${blush}${eyes}${o.mouth === false ? '' : mouth}</g>`;
  }

  // ---------------------------------------------------------------- objects
  // Glossy candy ball (marbles, bubbles, pinball, seeds). col = {light, base, dark}
  function ball(cx, cy, r, col, o = {}) {
    const id = uid('ball'), line = o.line ?? C.line, sw = o.sw ?? Math.max(1, r * .11);
    const clear = o.clear; // bubble-like: lighter centre, see-through rim
    const defs = clear
      ? rad(id, [[0, col.light, .85], [.62, col.base, .78], [1, col.dark, .95]], .45, .42, .62, .36, .3)
      : rad(id, [[0, col.light], [.58, col.base], [1, col.dark]], .42, .4, .68, .34, .28);
    let s = `<defs>${defs}</defs>`;
    if (o.shadow !== false) s += contactShadow(cx + r * .08, cy + r * .92, r * .78, r * .2, .16);
    s += `<circle cx="${r2(cx)}" cy="${r2(cy)}" r="${r2(r)}" fill="url(#${id})"${line ? ` stroke="${line}" stroke-width="${r2(sw)}"` : ''}/>`;
    // inner bottom-right rim light (bounce)
    s += `<path d="M${r2(cx + r * .62)} ${r2(cy + r * .1)}A${r2(r * .66)} ${r2(r * .66)} 0 0 1 ${r2(cx + r * .05)} ${r2(cy + r * .66)}" fill="none" stroke="#fff" stroke-width="${r2(Math.max(.8, r * .1))}" stroke-linecap="round" opacity="${clear ? .55 : .32}"/>`;
    if (o.symbol) s += o.symbol;
    s += `<ellipse cx="${r2(cx - r * .34)}" cy="${r2(cy - r * .4)}" rx="${r2(r * .34)}" ry="${r2(r * .2)}" transform="rotate(-38 ${r2(cx - r * .34)} ${r2(cy - r * .4)})" fill="#fff" opacity="${o.glossA ?? .82}"/>`;
    s += dot(cx + r * .04, cy - r * .62, Math.max(.6, r * .08), '#fff', .9);
    return `<g>${s}</g>`;
  }

  function rivet(x, y, r, o = {}) {
    const id = uid('rv');
    if (o.flower) {
      return `<g><defs>${rad(id, [[0, C.brassLight], [.6, C.brass], [1, C.brassDark]], .4, .35, .7)}</defs>` +
        flower(x, y, r, { petal: `url(#${id})`, center: C.brassLight, line: C.woodDeep, sw: Math.max(.6, r * .18) }) + `</g>`;
    }
    return `<g><defs>${rad(id, [[0, '#fff6d6'], [.45, C.brass], [1, C.brassDark]], .38, .34, .7)}</defs><circle cx="${r2(x)}" cy="${r2(y)}" r="${r2(r)}" fill="url(#${id})" stroke="${C.woodDeep}" stroke-width="${r2(Math.max(.6, r * .22))}"/><circle cx="${r2(x - r * .3)}" cy="${r2(y - r * .32)}" r="${r2(r * .28)}" fill="#fff" opacity=".85"/></g>`;
  }

  function bulb(x, y, r, on = true, color = C.butter) {
    const id = uid('bl');
    if (!on) return `<g><circle cx="${x}" cy="${y}" r="${r}" fill="#d9c9a6" stroke="${C.line}" stroke-width="${r2(Math.max(.7, r * .22))}"/><circle cx="${r2(x - r * .3)}" cy="${r2(y - r * .3)}" r="${r2(r * .28)}" fill="#fff" opacity=".6"/></g>`;
    return `<g><defs>${rad(id, [[0, '#fff', 1], [.4, color, .9], [1, color, 0]])}</defs><circle cx="${x}" cy="${y}" r="${r2(r * 2.3)}" fill="url(#${id})" opacity=".7"/><circle cx="${x}" cy="${y}" r="${r}" fill="${color}" stroke="${C.line}" stroke-width="${r2(Math.max(.7, r * .22))}"/><circle cx="${r2(x - r * .3)}" cy="${r2(y - r * .3)}" r="${r2(r * .32)}" fill="#fff"/></g>`;
  }

  // Wooden plank / board with grain, top light, bottom lip and outline.
  function woodBoard(x, y, w, h, r, o = {}) {
    const g = uid('wg'), f = uid('wf');
    const t = o.tone || [C.wood1, C.wood2, C.wood3];
    const line = o.line || C.woodEdge, sw = o.sw ?? 2, lip = o.lip ?? Math.max(2, h * .07);
    let s = `<defs>${lin(g, [[0, t[0]], [.6, t[1]], [1, t[2]]])}${woodFilter(f, { seed: o.seed ?? 4, alpha: o.grain ?? .3 })}</defs>`;
    if (o.drop !== false) s += `<path d="${rr(x, y + lip, w, h, r)}" fill="${line}" opacity=".45"/>`;
    s += `<path d="${rr(x, y, w, h, r)}" fill="url(#${g})"/>`;
    s += `<path d="${rr(x, y, w, h, r)}" fill="#000" filter="url(#${f})"/>`;
    s += `<path d="${rr(x + sw, y + sw, w - sw * 2, h - sw * 2, Math.max(0, r - sw))}" fill="none" stroke="#fff3d6" stroke-opacity=".5" stroke-width="${r2(sw * .8)}"/>`;
    s += `<path d="${rr(x, y, w, h, r)}" fill="none" stroke="${line}" stroke-width="${sw}"/>`;
    return `<g>${s}</g>`;
  }

  // Patterns
  function dotsPattern(id, period, rr_, color, alpha = 1, offset = true) {
    const p = period, d = rr_;
    return `<pattern id="${id}" width="${p}" height="${p}" patternUnits="userSpaceOnUse"><circle cx="${p / 4}" cy="${p / 4}" r="${d}" fill="${color}" opacity="${alpha}"/>${offset ? `<circle cx="${p * 3 / 4}" cy="${p * 3 / 4}" r="${d}" fill="${color}" opacity="${alpha}"/>` : ''}</pattern>`;
  }
  function ginghamPattern(id, size, color, base = '#fff', alpha = .35) {
    const h = size / 2;
    return `<pattern id="${id}" width="${size}" height="${size}" patternUnits="userSpaceOnUse"><rect width="${size}" height="${size}" fill="${base}"/><rect width="${h}" height="${size}" fill="${color}" opacity="${alpha}"/><rect width="${size}" height="${h}" fill="${color}" opacity="${alpha}"/></pattern>`;
  }
  function stripesPattern(id, w, c1, c2, angle = 0) {
    return `<pattern id="${id}" width="${w * 2}" height="${w * 2}" patternUnits="userSpaceOnUse" patternTransform="rotate(${angle})"><rect width="${w * 2}" height="${w * 2}" fill="${c1}"/><rect width="${w}" height="${w * 2}" fill="${c2}"/></pattern>`;
  }

  // Awning with vertical stripes and a scalloped hem. Returns the full group.
  function awning(x, y, w, h, o = {}) {
    const c1 = o.c1 || C.cream, c2 = o.c2 || C.leafLight, n = o.n || Math.max(3, Math.round(w / 26)), line = o.line || C.line;
    const sw = w / n, sr = sw / 2, hem = h - sr * .2;
    const p = uid('aw');
    let path = `M${x} ${y}H${x + w}V${y + hem}`;
    for (let i = n - 1; i >= 0; i--) path += `A${r2(sr)} ${r2(sr * .9)} 0 0 1 ${r2(x + i * sw)} ${r2(y + hem)}`;
    path += 'Z';
    let stripes = '';
    for (let i = 0; i < n; i++) stripes += `<rect x="${r2(x + i * sw)}" y="${y}" width="${r2(sw / 2)}" height="${r2(h + sr)}" fill="${c2}"/>`;
    return `<g><defs><clipPath id="${p}"><path d="${path}"/></clipPath></defs>` +
      `<path d="${path}" transform="translate(0 ${r2(o.lip ?? 2.5)})" fill="${line}" opacity=".35"/>` +
      `<path d="${path}" fill="${c1}"/><g clip-path="url(#${p})">${stripes}<rect x="${x}" y="${y}" width="${w}" height="${r2(h * .35)}" fill="#fff" opacity=".18"/><rect x="${x}" y="${r2(y + h * .72)}" width="${w}" height="${r2(h)}" fill="${C.ink}" opacity=".07"/></g>` +
      `<path d="${path}" fill="none" stroke="${line}" stroke-width="${o.sw ?? 1.8}" stroke-linejoin="round"/></g>`;
  }

  // Bunting string with little flags between two points; colours cycle.
  function bunting(x1, y1, x2, y2, count, o = {}) {
    const cols = o.colors || [C.clayLight, C.butter, C.leafLight, C.skyLight, C.rose, C.lilacLight];
    const sag = o.sag ?? 10, fw = o.flagW ?? 12, fh = o.flagH ?? 14, line = o.line || C.line;
    const mx = (x1 + x2) / 2, my = (y1 + y2) / 2 + sag * 2;
    const q = t => [(1 - t) * (1 - t) * x1 + 2 * (1 - t) * t * mx + t * t * x2, (1 - t) * (1 - t) * y1 + 2 * (1 - t) * t * my + t * t * y2];
    let s = `<path d="M${x1} ${y1}Q${mx} ${my} ${x2} ${y2}" fill="none" stroke="${line}" stroke-width="${o.sw ?? 1.3}" stroke-linecap="round"/>`;
    for (let i = 0; i < count; i++) {
      const t = (i + .5) / count, [px, py] = q(t), c = cols[i % cols.length];
      const shape = o.round ? `M${r2(px - fw / 2)} ${r2(py)}H${r2(px + fw / 2)}V${r2(py + fh * .55)}A${r2(fw / 2)} ${r2(fw / 2)} 0 0 1 ${r2(px - fw / 2)} ${r2(py + fh * .55)}Z`
        : `M${r2(px - fw / 2)} ${r2(py)}H${r2(px + fw / 2)}L${r2(px + 1)} ${r2(py + fh)}Q${r2(px)} ${r2(py + fh + 1.2)} ${r2(px - 1)} ${r2(py + fh)}Z`;
      s += `<path d="${shape}" fill="${c}" stroke="${line}" stroke-width="${o.flagSw ?? 1.1}" stroke-linejoin="round"/>`;
      if (o.dots !== false) s += dot(px, py + fh * .35, Math.max(.8, fw * .09), '#fff', .75);
    }
    return `<g>${s}</g>`;
  }

  function cloud(x, y, s = 1, o = {}) {
    const fill = o.fill || '#fffdf7', line = o.line ?? C.skyDark, sw = (o.sw ?? 1.6);
    const parts = [[0, 0, 10], [12, -6, 12], [25, -1, 10], [33, 4, 7], [-9, 4, 7]].map(([dx, dy, r]) => `<circle cx="${r2(x + dx * s)}" cy="${r2(y + dy * s)}" r="${r2(r * s)}"/>`).join('') +
      `<rect x="${r2(x - 14 * s)}" y="${r2(y + 2 * s)}" width="${r2(52 * s)}" height="${r2(9 * s)}" rx="${r2(4.5 * s)}"/>`;
    return `<g>${line ? `<g fill="${line}" stroke="${line}" stroke-width="${r2(sw * 2)}" stroke-linejoin="round" opacity="${o.lineAlpha ?? .55}">${parts}</g>` : ''}<g fill="${fill}">${parts}</g><rect x="${r2(x - 12 * s)}" y="${r2(y + 6.5 * s)}" width="${r2(48 * s)}" height="${r2(4 * s)}" rx="${r2(2 * s)}" fill="${o.shade || C.skySoft}"/>${gloss(x - 4 * s, y - 6 * s, 9 * s, 3 * s, .8, -15)}</g>`;
  }

  function grassTuft(x, y, s = 1, o = {}) {
    const c = o.color || C.leafMid, c2 = o.color2 || C.leafLight, line = o.line ?? C.leafDark;
    const blade = (dx, h, lean, col) => `<path d="M${r2(x + dx * s - 2 * s)} ${y}Q${r2(x + dx * s + lean * .3 * s)} ${r2(y - h * .6 * s)} ${r2(x + dx * s + lean * s)} ${r2(y - h * s)}Q${r2(x + dx * s + lean * .2 * s + 1 * s)} ${r2(y - h * .45 * s)} ${r2(x + dx * s + 2 * s)} ${y}Z" fill="${col}" stroke="${line}" stroke-width="${r2(.9 * s)}" stroke-linejoin="round"/>`;
    return `<g>${blade(-4, 8, -4, c)}${blade(4, 7.5, 4, c)}${blade(0, 11, .5, c2)}</g>`;
  }

  function pebble(x, y, rx, ry, o = {}) {
    const id = uid('pb');
    return `<g><defs>${rad(id, [[0, o.light || '#f6efe2'], [1, o.base || '#cdbfa6']], .4, .35, .75)}</defs><ellipse cx="${r2(x)}" cy="${r2(y)}" rx="${r2(rx)}" ry="${r2(ry)}" fill="url(#${id})" stroke="${o.line || '#8a7356'}" stroke-width="${r2(o.sw ?? Math.max(.7, ry * .25))}"/><ellipse cx="${r2(x - rx * .3)}" cy="${r2(y - ry * .35)}" rx="${r2(rx * .32)}" ry="${r2(ry * .2)}" fill="#fff" opacity=".7"/></g>`;
  }

  // The round "dango bunny" mascot used across the kit.
  function bunny(cx, cy, size, color = '#f6d9b8', mood = 'smile') {
    const k = size / 64;
    const T = (x, y) => `${r2(cx + (x - 32) * k)} ${r2(cy + (y - 32) * k)}`;
    const inner = `<g transform="translate(${r2(cx - 32 * k)} ${r2(cy - 32 * k)}) scale(${r2(k)})">
      <ellipse cx="32" cy="58" rx="18" ry="3.5" fill="rgba(74,50,33,.18)"/>
      <ellipse cx="23" cy="15" rx="5.5" ry="12" transform="rotate(-14 23 15)" fill="${color}" stroke="${C.line}" stroke-width="2.2"/>
      <ellipse cx="41" cy="15" rx="5.5" ry="12" transform="rotate(14 41 15)" fill="${color}" stroke="${C.line}" stroke-width="2.2"/>
      <ellipse cx="23" cy="16" rx="2.4" ry="7.5" transform="rotate(-14 23 16)" fill="${C.blush}" opacity=".45"/>
      <ellipse cx="41" cy="16" rx="2.4" ry="7.5" transform="rotate(14 41 16)" fill="${C.blush}" opacity=".45"/>
      <path d="M10 42c0-11 9.5-18 22-18s22 7 22 18c0 9-8 14-22 14S10 51 10 42z" fill="${color}" stroke="${C.line}" stroke-width="2.2"/>
      <path d="M16 36c2-5 7-8 13-8.5" fill="none" stroke="#fff" stroke-width="2.5" stroke-linecap="round" opacity=".65"/>
      ${face(32, 40, 1.5, mood)}
    </g>`;
    void T;
    return inner;
  }

  // Ribbon banner with folded, notched tails. Any width; the middle is a plain band so it
  // can be 9-sliced horizontally. tone = { base, light, dark }.
  function ribbon(x, y, w, h, o = {}) {
    const base = o.base || C.leafMid, light = o.light || C.leafLight, dark = o.dark || C.leafDark, line = o.line || C.line, sw = o.sw ?? 1.8;
    const tail = o.tail ?? Math.round(h * .7);
    const bx0 = x + tail * .62, bx1 = x + w - tail * .62, by = y + h * .04, bh = h * .7;
    const ty = y + h * .3, th = h * .62, fold = Math.max(5, h * .2);
    const g = uid('rb');
    const tailL = `M${r2(x)} ${r2(ty)}H${r2(bx0 + fold)}V${r2(ty + th)}H${r2(x)}L${r2(x + tail * .34)} ${r2(ty + th / 2)}Z`;
    const tailR = `M${r2(x + w)} ${r2(ty)}H${r2(bx1 - fold)}V${r2(ty + th)}H${r2(x + w)}L${r2(x + w - tail * .34)} ${r2(ty + th / 2)}Z`;
    const foldL = `M${r2(bx0)} ${r2(by + bh)}H${r2(bx0 + fold)}V${r2(ty + th)}Z`;
    const foldR = `M${r2(bx1)} ${r2(by + bh)}H${r2(bx1 - fold)}V${r2(ty + th)}Z`;
    let s = `<defs>${lin(g, [[0, light], [.55, base], [1, dark]])}</defs>`;
    s += `<g transform="translate(0 ${o.lip ?? 2})" opacity=".3" fill="${line}"><path d="${tailL}"/><path d="${tailR}"/><path d="${rr(bx0, by, bx1 - bx0, bh, 3)}"/></g>`;
    s += `<path d="${tailL}" fill="${dark}" stroke="${line}" stroke-width="${sw}" stroke-linejoin="round"/><path d="${tailR}" fill="${dark}" stroke="${line}" stroke-width="${sw}" stroke-linejoin="round"/>`;
    s += `<path d="${foldL}" fill="${line}" opacity=".75"/><path d="${foldR}" fill="${line}" opacity=".75"/>`;
    s += `<path d="${rr(bx0, by, bx1 - bx0, bh, 3)}" fill="url(#${g})" stroke="${line}" stroke-width="${sw}" stroke-linejoin="round"/>`;
    s += `<rect x="${r2(bx0 + 3)}" y="${r2(by + 2.6)}" width="${r2(bx1 - bx0 - 6)}" height="${r2(Math.max(1.5, bh * .14))}" rx="1" fill="#fff" opacity=".42"/>`;
    if (o.stitch !== false) s += `<path d="M${r2(bx0 + 3)} ${r2(by + bh - 3.4)}H${r2(bx1 - 3)}" stroke="#fff" stroke-opacity=".38" stroke-width="1" stroke-dasharray="3 2.5"/>`;
    return `<g>${s}</g>`;
  }

  // Simple rounded-corner shape with "outline under fill" for compound shapes.
  function outlined(shapes, fill, line = C.line, sw = 2) {
    return `<g><g fill="${line}" stroke="${line}" stroke-width="${sw * 2}" stroke-linejoin="round">${shapes}</g><g fill="${fill}">${shapes}</g></g>`;
  }

  const api = { C, uid, svg, rr, lin, rad, grainFilter, woodFilter, blurFilter, sparkle, heart, flower, leaf, sprout, clover, gloss, dot, contactShadow, face, ball, rivet, bulb, woodBoard, dotsPattern, ginghamPattern, stripesPattern, awning, bunting, cloud, grassTuft, pebble, bunny, outlined, ribbon };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.Art = api;
})(typeof window !== 'undefined' ? window : globalThis);
