// 守住萝卜田 · 萝卜小院（挂机小院 480×300）场景美术 · 萌芽版 v2
// Geometry is a 1:1 port of game/scripts/garden_guard/s6_garden_scene.gd so the painted island,
// soil skirt, shadow and footpath land on exactly the same polygons the engine uses.
// Browser: window.Garden (needs art.js first). Node: require('./garden.js').
(function (root) {
  const A = root.Art || (typeof require !== 'undefined' ? require('../art.js') : null);
  const C = A.C;
  const r2 = v => Math.round(v * 100) / 100;

  // ------------------------------------------------------------------ geometry (s6_garden_scene.gd)
  const CANVAS = [480, 300];
  const CENTER = [240, 176];
  const SOIL_DEPTH = 15;
  const ANCHORS = [[26, 166], [28, 122], [58, 94], [100, 80], [144, 86], [188, 70], [238, 62], [288, 66],
    [334, 60], [386, 66], [428, 78], [456, 102], [462, 142], [458, 184], [442, 222], [406, 250],
    [356, 264], [296, 270], [228, 272], [160, 270], [96, 260], [48, 238], [26, 204]];
  const PATH = [[90, 104], [124, 126], [150, 154], [150, 198], [152, 232], [172, 252], [216, 262], [268, 260], [314, 250], [348, 236]];
  const PATH_HALF = [5.5, 6.5, 8.0, 8.5, 9.0, 9.0, 8.5, 8.0, 7.0, 6.5];
  const PATH_PEBBLES = [[146, 132, 8.0, .3], [163, 190, 7.5, 1.4], [174, 248, 8.5, 2.4], [230, 254, 7.5, .9], [296, 244, 8.0, 2.0], [340, 226, 8.0, .2]];
  const PLOT_SLOTS = [[34, 132, 112, 56], [172, 132, 112, 56], [34, 200, 112, 56], [172, 200, 112, 56]];
  const REST_MAT = [346, 202, 92, 44];
  const COMPANION_FOOT = [392, 238];
  const SIGN_BOARD = [18, 14, 101, 34];
  const SIGN_FEET = [[38, 126], [95, 106]];
  // Fixed window regions from outline_with_overlays() (x0, y0, w, h), inclusive on both x ends.
  const REGIONS = [[14, 10, 109, 42], [22, 46, 84, 26], [35, 42, 10, 70], [90, 42, 10, 60], [304, 21, 109, 116], [399, 4, 76, 43]];
  // build_decor(): alias suffix -> [foot x, foot y, width, flip]
  const SHORE_TUFTS = [[62, 268, 26], [126, 272, 24], [196, 274, 22], [246, 270, 26], [288, 262, 24], [396, 268, 22], [438, 252, 22], [30, 130, 20],
    [104, 86, 18], [158, 82, 16], [214, 70, 15], [268, 70, 16], [318, 66, 14], [368, 68, 16], [416, 80, 15]];

  const add = (p, q) => [p[0] + q[0], p[1] + q[1]];
  const sub = (p, q) => [p[0] - q[0], p[1] - q[1]];
  const mul = (p, k) => [p[0] * k, p[1] * k];
  const norm = p => { const l = Math.hypot(p[0], p[1]) || 1; return [p[0] / l, p[1] / l]; };

  function smoothOutline(points = ANCHORS, per = 7) {
    const out = [], n = points.length;
    for (let i = 0; i < n; i++) {
      const p0 = points[(i - 1 + n) % n], p1 = points[i], p2 = points[(i + 1) % n], p3 = points[(i + 2) % n];
      for (let s = 0; s < per; s++) {
        const t = s / per, t2 = t * t, t3 = t2 * t;
        out.push([0, 1].map(k => .5 * ((2 * p1[k]) + (-p0[k] + p2[k]) * t + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t2 + (-p0[k] + 3 * p1[k] - 3 * p2[k] + p3[k]) * t3)));
      }
    }
    return out;
  }
  function offsetOutline(points, drop, squeeze) {
    return points.map(p => [CENTER[0] + (p[0] - CENTER[0]) * squeeze, CENTER[1] + (p[1] - CENTER[1]) * squeeze + drop]);
  }
  // Vector2.cubic_interpolate(b, pre_a, post_b, t)
  function cubic(a, b, pre, post, t) {
    return [0, 1].map(k => .5 * ((a[k] * 2) + (-pre[k] + b[k]) * t + (2 * pre[k] - 5 * a[k] + 4 * b[k] - post[k]) * t * t + (-pre[k] + 3 * a[k] - 3 * b[k] + post[k]) * t * t * t));
  }
  function smoothOpenPath() {
    const pts = [];
    for (let i = 0; i < PATH.length - 1; i++) {
      const a = PATH[i], b = PATH[i + 1], before = PATH[Math.max(0, i - 1)], after = PATH[Math.min(PATH.length - 1, i + 2)];
      for (let j = 0; j < 5; j++) pts.push(cubic(a, b, before, after, j / 5));
    }
    pts.push(PATH[PATH.length - 1]);
    return pts;
  }
  function pathWidths(centers) {
    return centers.map((_, i) => {
      const seg = Math.min(Math.floor(i / 5), PATH_HALF.length - 2);
      return PATH_HALF[seg] + (PATH_HALF[seg + 1] - PATH_HALF[seg]) * ((i - seg * 5) / 5);
    });
  }
  function ribbon(centers, halves) {
    const left = [], right = [], n = centers.length;
    for (let i = 0; i < n; i++) {
      const prev = centers[Math.max(0, i - 1)], next = centers[Math.min(n - 1, i + 1)];
      const d = norm(sub(next, prev)), nn = [-d[1], d[0]];
      left.push(add(centers[i], mul(nn, halves[i])));
      right.push(sub(centers[i], mul(nn, halves[i])));
    }
    const poly = left.slice();
    const end = centers[n - 1], endDir = norm(sub(centers[n - 1], centers[n - 2]));
    for (let i = 1; i < 5; i++) {
      const a = Math.PI * i / 5;
      poly.push(add(add(end, mul(sub(left[n - 1], end), Math.cos(a))), mul(endDir, halves[n - 1] * Math.sin(a))));
    }
    for (let i = n - 1; i >= 0; i--) poly.push(right[i]);
    const st = centers[0], stDir = norm(sub(centers[1], centers[0]));
    for (let i = 1; i < 5; i++) {
      const a = Math.PI * i / 5;
      poly.push(sub(add(st, mul(sub(right[0], st), Math.cos(a))), mul(stDir, halves[0] * Math.sin(a))));
    }
    return poly;
  }
  function convexHull(points) {
    const p = points.map(q => q.slice()).sort((a, b) => a[0] - b[0] || a[1] - b[1]);
    const cross = (o, a, b) => (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]);
    const lower = [], upper = [];
    for (const q of p) { while (lower.length >= 2 && cross(lower[lower.length - 2], lower[lower.length - 1], q) <= 0) lower.pop(); lower.push(q); }
    for (let i = p.length - 1; i >= 0; i--) { const q = p[i]; while (upper.length >= 2 && cross(upper[upper.length - 2], upper[upper.length - 1], q) <= 0) upper.pop(); upper.push(q); }
    return lower.slice(0, -1).concat(upper.slice(0, -1));
  }
  // prepare_hit_outline() + outline_with_overlays(): the shaped window, one span per logical column 0..475.
  function windowSpans(overlays = []) {
    const island = smoothOutline(ANCHORS, 7);
    const pts = island.concat(offsetOutline(island, 24, .982), [[0, 231], [0, 258], [24, 271], [449, 269], [475, 238], [475, 148]]);
    const hull = convexHull(pts);
    hull.push(hull[0]);
    const spans = [];
    for (let x = 0; x < 476; x++) {
      let top = CANVAS[1], bottom = 0;
      for (let i = 0; i < hull.length - 1; i++) {
        const a = hull[i], b = hull[i + 1];
        if (x < Math.min(a[0], b[0]) || x > Math.max(a[0], b[0])) continue;
        if (Math.abs(a[0] - b[0]) < 1e-6) { top = Math.min(top, a[1], b[1]); bottom = Math.max(bottom, a[1], b[1]); } else {
          const y = a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0]);
          top = Math.min(top, y); bottom = Math.max(bottom, y);
        }
      }
      for (const r of REGIONS.concat(overlays)) if (x >= r[0] && x <= r[0] + r[2]) top = Math.min(top, r[1]);
      spans.push([x, Math.max(0, Math.min(top, CANVAS[1])), Math.max(0, Math.min(bottom, CANVAS[1]))]);
    }
    return { hull, spans };
  }
  function windowPolygon(overlays) {
    const { spans } = windowSpans(overlays);
    return spans.map(s => [s[0], s[1]]).concat(spans.slice().reverse().map(s => [s[0], s[2]]));
  }

  const ISLAND = smoothOutline(ANCHORS, 7);
  const SOIL = offsetOutline(ISLAND, SOIL_DEPTH, .988);
  const SHADOW = offsetOutline(ISLAND, 22, .982);
  const PATH_C = smoothOpenPath();
  const PATH_W = pathWidths(PATH_C);
  const PATH_POLY = ribbon(PATH_C, PATH_W);

  const poly = pts => 'M' + pts.map(p => `${r2(p[0])} ${r2(p[1])}`).join('L') + 'Z';
  const line = pts => 'M' + pts.map(p => `${r2(p[0])} ${r2(p[1])}`).join('L');

  // Union of grass top and soil skirt (both star-shaped around CENTER): farthest hit per ray.
  function rayHit(polygon, o, d) {
    let best = 0;
    for (let i = 0; i < polygon.length; i++) {
      const p = polygon[i], q = polygon[(i + 1) % polygon.length];
      const ex = q[0] - p[0], ey = q[1] - p[1], den = d[0] * ey - d[1] * ex;
      if (Math.abs(den) < 1e-9) continue;
      const wx = p[0] - o[0], wy = p[1] - o[1];
      const t = (wx * ey - wy * ex) / den, u = (wx * d[1] - wy * d[0]) / den;
      if (t > 0 && u >= 0 && u <= 1) best = Math.max(best, t);
    }
    return best;
  }
  function unionOutline(polys, rays = 1440) {
    const out = [];
    for (let i = 0; i < rays; i++) {
      const a = i / rays * Math.PI * 2, d = [Math.cos(a), Math.sin(a)];
      const t = Math.max(...polys.map(p => rayHit(p, CENTER, d)));
      out.push([CENTER[0] + d[0] * t, CENTER[1] + d[1] * t]);
    }
    return out;
  }
  function inPoly(pt, polygon) {
    let inside = false;
    for (let i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
      const a = polygon[i], b = polygon[j];
      if ((a[1] > pt[1]) !== (b[1] > pt[1]) && pt[0] < (b[0] - a[0]) * (pt[1] - a[1]) / (b[1] - a[1]) + a[0]) inside = !inside;
    }
    return inside;
  }
  function segDist(p, a, b) {
    const ex = b[0] - a[0], ey = b[1] - a[1], l2 = ex * ex + ey * ey || 1;
    const t = Math.max(0, Math.min(1, ((p[0] - a[0]) * ex + (p[1] - a[1]) * ey) / l2));
    return Math.hypot(p[0] - a[0] - ex * t, p[1] - a[1] - ey * t);
  }
  function edgeDist(p, polygon, closed = true) {
    let d = Infinity;
    const n = polygon.length;
    for (let i = 0; i < (closed ? n : n - 1); i++) d = Math.min(d, segDist(p, polygon[i], polygon[(i + 1) % n]));
    return d;
  }
  // Signed clearance from the footpath edge (negative = on the path).
  function pathClear(p) {
    let d = Infinity;
    for (let i = 0; i < PATH_C.length; i++) d = Math.min(d, Math.hypot(p[0] - PATH_C[i][0], p[1] - PATH_C[i][1]) - PATH_W[i]);
    return d;
  }
  const UNION = unionOutline([ISLAND, SOIL]);
  const HULL = windowSpans().hull;

  const geo = { CANVAS, CENTER, SOIL_DEPTH, ANCHORS, PATH, PATH_HALF, PATH_PEBBLES, PLOT_SLOTS, REST_MAT, COMPANION_FOOT, SIGN_BOARD, SIGN_FEET, REGIONS, SHORE_TUFTS,
    smoothOutline, offsetOutline, smoothOpenPath, pathWidths, ribbon, convexHull, windowSpans, windowPolygon, unionOutline, inPoly, edgeDist, pathClear,
    ISLAND, SOIL, SHADOW, UNION, HULL, PATH_C, PATH_W, PATH_POLY, poly, line };

  // ------------------------------------------------------------------ helpers
  function rng(seed) {
    let a = seed >>> 0;
    return () => { a = (a + 0x6D2B79F5) >>> 0; let t = a; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
  }
  const lerp = (a, b, t) => a + (b - a) * t;
  const lerpP = (p, q, t) => [lerp(p[0], q[0], t), lerp(p[1], q[1], t)];
  // A layer of the soil skirt at depth d (0 = grass edge, 15 = skirt bottom), gently waved.
  function stratum(d, amp = 0, freq = .07, phase = 0) {
    const sq = 1 - .012 * d / SOIL_DEPTH;
    return offsetOutline(ISLAND, d, sq).map(p => [p[0], p[1] + amp * Math.sin(p[0] * freq + phase) + amp * .5 * Math.sin(p[0] * freq * 2.7 + phase * 1.9)]);
  }
  // Bottom part of the island outline (where the soil shows), as indices into ISLAND.
  const FRONT = ISLAND.map((p, i) => i).filter(i => SOIL[i][1] - ISLAND[i][1] > 0 && !inPoly(SOIL[i], ISLAND));

  // Ground palettes per theme (THEME_SCENERY[0]).
  const GROUND = {
    meadow: {
      grass: ['#dcefa8', '#bfdd8a', '#a3cc72', '#8dbd62'], shade: '#6f9f4c', lip: '#55803b', rim: '#f8fcdc', fringe: '#84b65b',
      tickLight: '#effad0', tickDark: '#72a44e', patch: '#e8f5b8', patchDark: '#8fbf66', clover: '#c0e295',
      soil: ['#deb07c', '#c99460', '#ad7745', '#8f5c33'], soilDeep: '#6e4527', flowers: [C.cream, '#fbd3cf', C.lilacLight, C.cream, C.butter],
    },
    wetland: {
      grass: ['#d4efc4', '#afdba5', '#8fc792', '#78b588'], shade: '#5c9775', lip: '#477c5d', rim: '#f2fbe8', fringe: '#73ad83',
      tickLight: '#e8f8dc', tickDark: '#5f9b79', patch: '#e0f4d4', patchDark: '#7cb58a', clover: '#bfe5b6',
      soil: ['#d2ab86', '#b58c66', '#977252', '#7a5a40'], soilDeep: '#5c412c', flowers: [C.cream, C.lilacLight, '#cfe6f2', C.cream, C.lilacLight],
    },
    wheat: {
      grass: ['#f4ecb2', '#e3dd92', '#cfcd78', '#bbbe68'], shade: '#9da64f', lip: '#7f8a3a', rim: '#fffbe2', fringe: '#b2b862',
      tickLight: '#fdf5cf', tickDark: '#b09d4c', patch: '#fbf3c6', patchDark: '#c2be6a', clover: '#d6e08e',
      soil: ['#e6b781', '#d09b5f', '#b57e46', '#956135'], soilDeep: '#744a29', flowers: [C.cream, C.butter, '#f8c9a0', C.cream, '#fbd3cf'],
    },
  };

  // Places to keep decorations off: props (with the v2 aspect ratios), rest mat, sign feet.
  const KEEP_OUT = [
    [302, 120, 112, 18], [390, 146, 50, 46], [96, 82, 22, 18], [320, 220, 22, 14], [284, 120, 32, 32], [24, 166, 24, 22],
    [228, 248, 44, 22], [56, 248, 36, 20], [296, 232, 46, 30], [318, 246, 36, 26], [0, 214, 50, 44],
    [344, 198, 96, 50], [28, 116, 20, 14], [86, 96, 18, 14],
  ];
  const freeSpot = (p, pad = 0) => !KEEP_OUT.some(r => p[0] > r[0] - pad && p[0] < r[0] + r[2] + pad && p[1] > r[1] - pad && p[1] < r[1] + r[3] + pad);
  const inSlot = (p, pad = 0) => PLOT_SLOTS.some(r => p[0] > r[0] + pad && p[0] < r[0] + r[2] - pad && p[1] > r[1] + pad && p[1] < r[1] + r[3] - pad);

  // ------------------------------------------------------------------ island
  // Small painted grass marks: two or three curved blades in a little fan.
  function tick(x, y, s, col, a, rot) {
    const b = (dx, h, lean) => `M${r2(x + dx * s)} ${r2(y)}q${r2(lean * .4 * s)} ${r2(-h * .55 * s)} ${r2(lean * s)} ${r2(-h * s)}`;
    return `<path d="${b(-1.3, 3.2, -1.4)}${b(0, 4.2, .2)}${b(1.3, 3, 1.5)}" fill="none" stroke="${col}" stroke-width="${r2(.85 * s)}" stroke-linecap="round" opacity="${a}"${rot ? ` transform="rotate(${r2(rot)} ${r2(x)} ${r2(y)})"` : ''}/>`;
  }

  function islandDefs(id, g) {
    const U = poly(UNION), I = poly(ISLAND);
    return `<clipPath id="${id}hull"><path d="${poly(HULL)}"/></clipPath>` +
      `<clipPath id="${id}sil"><path d="${U}"/></clipPath>` +
      `<clipPath id="${id}isl"><path d="${I}"/></clipPath>` +
      `<clipPath id="${id}path"><path d="${poly(PATH_POLY)}"/></clipPath>` +
      `<filter id="${id}b1" x="-10%" y="-10%" width="120%" height="120%"><feGaussianBlur stdDeviation=".9"/></filter>` +
      `<filter id="${id}b2" x="-10%" y="-10%" width="120%" height="120%"><feGaussianBlur stdDeviation="2.2"/></filter>` +
      `<filter id="${id}b4" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="5"/></filter>` +
      `<filter id="${id}b8" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="9"/></filter>` +
      A.grainFilter(`${id}grain`, { freq: .75, alpha: .13, seed: 11 }) +
      A.grainFilter(`${id}sgrain`, { freq: 1.1, alpha: .22, seed: 7, tone: [.3, .17, .08] }) +
      A.rad(`${id}grass`, [[0, g.grass[0]], [.42, g.grass[1]], [.78, g.grass[2]], [1, g.grass[3]]], .3, .16, .95) +
      A.lin(`${id}pathfill`, [[0, '#fbf0d4'], [.55, '#f1ddb2'], [1, '#e3c793']], 0, 0, 1, 1) +
      A.lin(`${id}soilside`, [[0, '#fff3dc', .32], [.35, '#fff3dc', 0], [.7, C.ink, 0], [1, C.ink, .22]], 0, 0, 1, 0) +
      A.lin(`${id}rimfade`, [[0, '#fff', 1], [.38, '#fff', .9], [.62, '#fff', 0]], 0, 0, 0, 1) +
      `<mask id="${id}rimmask" maskContentUnits="userSpaceOnUse"><rect width="480" height="300" fill="url(#${id}rimfade)"/></mask>`;
  }

  const band = i => SOIL[i][1] - ISLAND[i][1];
  function islandSoil(id, g, rnd) {
    let s = '';
    // stacked strata: deepest first, each upper layer covers all but a wavy band of the one below
    const layers = [[SOIL_DEPTH, g.soil[3], 0], [10.6, g.soil[2], .8], [6.2, g.soil[1], .9], [2.8, g.soil[0], .5]];
    for (const [d, col, amp] of layers) s += `<path d="${poly(d === SOIL_DEPTH ? SOIL : stratum(d, amp, .06, d))}" fill="${col}"/>`;
    s += `<path d="${poly(SOIL)}" fill="#000" filter="url(#${id}sgrain)"/>`;
    // strata seams (darker, broken) and crumb highlights (lighter) on top of each band
    s += `<path d="${line(stratum(10.6, .8, .06, 10.6))}" fill="none" stroke="${g.soilDeep}" stroke-width="1" stroke-opacity=".38" stroke-dasharray="18 6 30 5 12 7" stroke-linecap="round"/>`;
    s += `<path d="${line(stratum(6.2, .9, .06, 6.2))}" fill="none" stroke="${g.soilDeep}" stroke-width=".9" stroke-opacity=".3" stroke-dasharray="26 8 14 6" stroke-linecap="round"/>`;
    s += `<path d="${line(stratum(7.4, .9, .06, 6.2))}" fill="none" stroke="#fff3d8" stroke-width=".9" stroke-opacity=".32" stroke-dasharray="10 9 20 7" stroke-linecap="round"/>`;
    s += `<path d="${line(stratum(3.9, .5, .06, 2.8))}" fill="none" stroke="#fff6e2" stroke-width="1" stroke-opacity=".45" stroke-dasharray="14 6 8 9 22 5" stroke-linecap="round"/>`;
    // side light (top-left sun) and the rounded bottom of the clod
    s += `<path d="${poly(UNION)}" fill="url(#${id}soilside)"/>`;
    s += `<path d="${poly(UNION)} ${poly(offsetOutline(UNION, -3.6, 1))}" fill-rule="evenodd" fill="${g.soilDeep}" opacity=".5" filter="url(#${id}b1)"/>`;
    // shadow under the grass overhang
    s += `<path d="${poly(stratum(2.2))}" fill="${g.soilDeep}" opacity=".45" filter="url(#${id}b1)"/>`;
    // embedded pebbles and crumbs
    const front = FRONT.filter(i => ISLAND[i][0] > 36 && ISLAND[i][0] < 450 && band(i) > 9);
    const used = [];
    for (let k = 0; k < 90 && used.length < 11; k++) {
      const i = front[Math.floor(rnd() * front.length)], t = .42 + rnd() * .36;
      const p = lerpP(ISLAND[i], SOIL[i], t);
      if (used.some(q => Math.abs(q[0] - p[0]) < 24 + rnd() * 14)) continue;
      used.push(p);
      const rx = 1.5 + rnd() * 1.9, ry = rx * (.6 + rnd() * .16);
      s += A.pebble(p[0], p[1], rx, ry, { light: '#f1e6d2', base: rnd() < .5 ? '#c9b393' : '#d4b48e', line: '#6b4a2e', sw: .75 });
    }
    for (let k = 0; k < 70; k++) {
      const i = front[Math.floor(rnd() * front.length)], t = .25 + rnd() * .7;
      const p = lerpP(ISLAND[i], SOIL[i], t);
      s += A.dot(p[0], p[1], .4 + rnd() * .45, rnd() < .55 ? '#fff1d6' : g.soilDeep, .3 + rnd() * .3);
    }
    // little pale roots curling out of the topsoil
    for (let k = 0; k < 7; k++) {
      const i = front[Math.floor((k + .25 + rnd() * .5) / 7 * front.length)];
      const p = lerpP(ISLAND[i], SOIL[i], .3), dir = k % 2 ? 1 : -1, L = band(i) * .42;
      s += `<path d="M${r2(p[0])} ${r2(p[1])}c${r2(dir * 1.2)} ${r2(L * .4)} ${r2(dir * 2.8)} ${r2(L * .55)} ${r2(dir * 2.4)} ${r2(L)}c${r2(-dir * .3)} ${r2(L * .3)} ${r2(-dir * 1.6)} ${r2(L * .2)} ${r2(-dir * 1.2)} ${r2(-L * .12)}" fill="none" stroke="#f6dfb8" stroke-width=".95" stroke-linecap="round" opacity=".85"/>`;
      s += `<path d="M${r2(p[0] + dir * 1.6)} ${r2(p[1] + L * .45)}l${r2(dir * 1.8)} ${r2(.9)}" stroke="#f6dfb8" stroke-width=".7" stroke-linecap="round" opacity=".7"/>`;
    }
    return s;
  }
  // Plump grass fringe hanging over the soil: scallops whose outline merges with the lip line.
  function fringe(g, rnd) {
    const pts = [];
    let last = null;
    for (const i of FRONT) {
      if (band(i) < 8.5) continue;
      const p = ISLAND[i];
      if (last && Math.hypot(p[0] - last[0], p[1] - last[1]) < 6.4 + rnd() * 2.6) continue;
      last = p;
      pts.push([p[0], p[1], 2.3 + rnd() * 1.4]);
    }
    const circles = pts.map(([x, y, r]) => `<ellipse cx="${r2(x)}" cy="${r2(y + r * .2)}" rx="${r2(r * 1.15)}" ry="${r2(r)}"/>`).join('');
    return {
      under: `<g fill="none" stroke="${g.lip}" stroke-width="2.4">${circles}</g><path d="${poly(ISLAND)}" fill="none" stroke="${g.lip}" stroke-width="3" stroke-linejoin="round"/>`,
      fill: `<g fill="${g.fringe}">${circles}</g>` + pts.map(([x, y, r]) => `<path d="M${r2(x - r * .55)} ${r2(y + r * .62)}q${r2(r * .5)} ${r2(r * .38)} ${r2(r * 1.05)} ${r2(-r * .05)}" fill="none" stroke="${g.shade}" stroke-width=".8" stroke-linecap="round" opacity=".7"/>`).join(''),
    };
  }

  function islandGrass(id, g, rnd, theme) {
    const I = poly(ISLAND);
    let s = `<path d="${I}" fill="url(#${id}grass)"/>`;
    // soft painted patches (light top-left, deeper bottom-right)
    const patches = [[120, 148, 46, 20, g.patch, .55], [256, 108, 60, 18, g.patch, .5], [300, 200, 44, 18, g.patchDark, .35], [96, 232, 38, 14, g.patchDark, .3],
      [200, 182, 30, 12, g.patch, .35], [410, 130, 26, 30, g.patch, .35], [70, 120, 26, 16, g.patch, .45], [380, 238, 30, 10, g.patchDark, .3]];
    s += `<g clip-path="url(#${id}isl)">`;
    for (const [x, y, rx, ry, col, a] of patches) s += `<ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}" fill="${col}" opacity="${a}" filter="url(#${id}b8)"/>`;
    // rounded front: deeper green toward the lip, light rim on the crest
    s += `<path d="${I} ${poly(ISLAND.map(p => [p[0], p[1] - 12]))}" fill-rule="evenodd" fill="${g.shade}" opacity=".5" filter="url(#${id}b4)"/>`;
    s += `<path d="${I} ${poly(ISLAND.map(p => [p[0], p[1] - 4]))}" fill-rule="evenodd" fill="${g.shade}" opacity=".55" filter="url(#${id}b1)"/>`;
    s += `<g mask="url(#${id}rimmask)"><path d="${I} ${poly(offsetOutline(ISLAND, 4.2, .996))}" fill-rule="evenodd" fill="${g.rim}" opacity=".85" filter="url(#${id}b1)"/></g>`;
    s += `<path d="${I}" fill="#000" filter="url(#${id}grain)" opacity=".55"/>`;
    // dappled light
    for (let k = 0; k < 26; k++) {
      const p = [40 + rnd() * 330, 76 + rnd() * 120];
      if (!inPoly(p, ISLAND)) continue;
      s += `<ellipse cx="${r2(p[0])}" cy="${r2(p[1])}" rx="${r2(4 + rnd() * 7)}" ry="${r2(2.5 + rnd() * 3)}" fill="${g.patch}" opacity=".4" filter="url(#${id}b1)"/>`;
    }
    // painted blade marks on a jittered grid, lighter up top, deeper toward the front
    const cell = 17;
    for (let gy = 66; gy < 270; gy += cell * .8) {
      for (let gx = 26; gx < 462; gx += cell) {
        const p = [gx + rnd() * cell, gy + rnd() * cell * .8];
        if (!inPoly(p, ISLAND) || edgeDist(p, ISLAND) < 7 || pathClear(p) < 2.5) continue;
        if (inSlot(p, 6) && rnd() < .7) continue;
        if (rnd() < .3) continue;
        const light = rnd() < (p[1] < 140 ? .66 : p[1] < 200 ? .5 : .32);
        s += tick(p[0], p[1], 1.05 + rnd() * .5, light ? g.tickLight : g.tickDark, light ? .95 : .62, (rnd() - .5) * 26);
      }
    }
    // specks
    for (let k = 0; k < 160; k++) {
      const p = [24 + rnd() * 436, 64 + rnd() * 206];
      if (!inPoly(p, ISLAND) || edgeDist(p, ISLAND) < 4 || pathClear(p) < 1) continue;
      s += A.dot(p[0], p[1], .5 + rnd() * .5, rnd() < .55 ? g.tickLight : g.tickDark, .6);
    }
    s += `</g>`;
    return s;
  }

  // Clovers and tiny flowers, kept off the path, props, beds and mat.
  function islandBlooms(g, rnd, theme) {
    let s = '';
    const spots = [];
    const ok = (p, pad) => inPoly(p, ISLAND) && edgeDist(p, ISLAND) > 9 && pathClear(p) > 4 && freeSpot(p, pad) && !inSlot(p, -4) && spots.every(q => Math.hypot(q[0] - p[0], q[1] - p[1]) > 15);
    let n = 0;
    for (let k = 0; k < 4000 && n < 10; k++) {
      const p = [30 + rnd() * 420, 70 + rnd() * 196];
      if (!ok(p, 6)) continue;
      spots.push(p); n++;
      s += A.clover(p[0], p[1], 3.2, { fill: g.clover, line: g.lip });
      if (rnd() < .7) s += A.clover(p[0] + 5, p[1] + 2.6, 2.5, { fill: g.grass[1], line: g.lip });
    }
    n = 0;
    for (let k = 0; k < 6000 && n < 15; k++) {
      const p = [30 + rnd() * 420, 70 + rnd() * 196];
      if (!ok(p, 4)) continue;
      spots.push(p); n++;
      const col = g.flowers[n % g.flowers.length];
      s += A.flower(p[0], p[1], 2.7 + rnd() * .5, { petal: col, center: C.coin, line: C.line, sw: .55 });
      if (rnd() < .4) s += A.flower(p[0] + 4.6, p[1] + 2.4, 2, { petal: g.flowers[(n + 2) % g.flowers.length], center: C.coin, line: C.line, sw: .5 });
    }
    return s;
  }

  // Footpath with a worn shoulder, a sunken inner edge and six stepping stones.
  function footpath(id, rnd, withShoulder = true) {
    const P = poly(PATH_POLY);
    let s = '';
    if (withShoulder) s += `<path d="${line(PATH_C)}" fill="none" stroke="#5a4a22" stroke-opacity=".16" stroke-width="20" stroke-linecap="round" stroke-linejoin="round" filter="url(#${id}b2)"/>`;
    s += `<path d="${P}" fill="url(#${id}pathfill)" stroke="#b48d5e" stroke-width="1.3" stroke-linejoin="round"/>`;
    s += `<g clip-path="url(#${id}path)">`;
    s += `<path d="${P}" fill="#000" filter="url(#${id}grain)"/>`;
    s += `<path d="${P} ${poly(PATH_POLY.map(p => [p[0] + 1.6, p[1] + 2]))}" fill-rule="evenodd" fill="#b8925f" opacity=".55" filter="url(#${id}b1)"/>`;
    s += `<path d="${P} ${poly(PATH_POLY.map(p => [p[0] - 1.4, p[1] - 1.6]))}" fill-rule="evenodd" fill="#fffaf0" opacity=".7" filter="url(#${id}b1)"/>`;
    for (let k = 0; k < 70; k++) {
      const i = Math.floor(rnd() * PATH_C.length), a = rnd() * Math.PI * 2, rr = rnd() * PATH_W[i] * .8;
      s += A.dot(PATH_C[i][0] + Math.cos(a) * rr, PATH_C[i][1] + Math.sin(a) * rr, .45 + rnd() * .4, rnd() < .5 ? '#c7a77a' : '#fffaf0', .7);
    }
    s += `</g>`;
    for (const [x, y, w, ang] of PATH_PEBBLES) {
      const rx = w * .52, ry = w * .36, rot = Math.sin(ang) * 14;
      s += `<g transform="rotate(${r2(rot)} ${x} ${y})"><ellipse cx="${x + .4}" cy="${y + 1.6}" rx="${r2(rx + .4)}" ry="${r2(ry)}" fill="#8a6a45" opacity=".3"/>` +
        `<ellipse cx="${x}" cy="${y + 1}" rx="${r2(rx)}" ry="${r2(ry)}" fill="#b4a588" stroke="#7d6549" stroke-width=".9"/>` +
        A.pebble(x, y - .3, rx - .2, ry - .3, { light: '#fdfaf2', base: '#ddd2bd', line: '#8f7a5c', sw: .6 }) + `</g>`;
    }
    return s;
  }

  // Full pre-composed island: shadow + soil skirt + grass + path (+ ground extras per theme).
  function island(theme = 'meadow', o = {}) {
    const g = GROUND[theme], id = A.uid('is' + theme[0]);
    const rnd = rng(o.seed ?? 20251207);
    let s = `<defs>${islandDefs(id, g)}</defs><g clip-path="url(#${id}hull)">`;
    // soft under-shadow on the code's shadow polygon
    s += `<path d="${poly(SHADOW)}" fill="${C.ink}" opacity=".2" filter="url(#${id}b2)"/>`;
    s += `<g clip-path="url(#${id}sil)">`;
    s += islandSoil(id, g, rng(77));
    const fr = fringe(g, rng(3));
    s += fr.under + fr.fill;
    s += islandGrass(id, g, rnd, theme);
    s += groundExtras(id, theme, rng(5));
    s += islandBlooms(g, rng(31), theme);
    s += footpath(id, rng(9));
    // sticker outline, kept inside the silhouette so the shaped window never cuts it
    s += `<path d="${poly(UNION)}" fill="none" stroke="${C.line}" stroke-width="5" stroke-linejoin="round"/>`;
    s += `</g></g>`;
    return s;
  }
  function puddle(x, y, rx, ry, rnd) {
    const gid = A.uid('pd');
    let s = `<defs>${A.rad(gid, [[0, '#eaf6f7'], [.55, '#bfdde3'], [1, '#93bfc9']], .42, .35, .7)}</defs>`;
    s += `<ellipse cx="${x}" cy="${y + 1}" rx="${rx + 1.5}" ry="${ry + 1.2}" fill="#4f7f66" opacity=".22"/>`;
    s += `<ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}" fill="url(#${gid})" stroke="#4f7d84" stroke-width="1.3"/>`;
    s += `<path d="M${r2(x - rx * .62)} ${r2(y - ry * .2)}q${r2(rx * .3)} ${r2(-ry * .5)} ${r2(rx * .7)} ${r2(-ry * .55)}" fill="none" stroke="#fff" stroke-width="1.2" stroke-linecap="round" opacity=".85"/>`;
    s += `<path d="M${r2(x + rx * .15)} ${r2(y + ry * .45)}h${r2(rx * .4)}" stroke="#fff" stroke-width=".9" stroke-linecap="round" opacity=".6"/>`;
    // lily pad with a tiny bloom
    const lx = x + rx * .38, ly = y + ry * .05, lr = Math.min(4.2, ry * .75);
    s += `<path d="M${r2(lx)} ${r2(ly)}L${r2(lx + lr * .95)} ${r2(ly - lr * .45)}A${lr} ${r2(lr * .72)} 0 1 1 ${r2(lx + lr * .98)} ${r2(ly + lr * .12)}Z" fill="#9fcf7f" stroke="#4f7d4a" stroke-width=".9" stroke-linejoin="round"/>`;
    s += A.flower(lx - lr * .25, ly - lr * .2, 1.7, { petal: '#fbd3cf', center: C.coin, sw: .45 });
    // reeds at the back edge
    const reeds = (bx, by, k) => {
      let r = '';
      for (let i = 0; i < 3; i++) {
        const dx = (i - 1) * 2.2 * k, h = (8 + i * 2 - (i === 2 ? 3 : 0)) * k, lean = (i - 1) * 1.4;
        r += `<path d="M${r2(bx + dx)} ${r2(by)}q${r2(lean * .4)} ${r2(-h * .6)} ${r2(lean)} ${r2(-h)}" fill="none" stroke="#4f7d4a" stroke-width="2.2" stroke-linecap="round"/><path d="M${r2(bx + dx)} ${r2(by)}q${r2(lean * .4)} ${r2(-h * .6)} ${r2(lean)} ${r2(-h)}" fill="none" stroke="#8fc472" stroke-width="1" stroke-linecap="round"/>`;
        if (i !== 1) r += `<rect x="${r2(bx + dx + lean - 1.2)}" y="${r2(by - h - 1.4)}" width="2.4" height="4.6" rx="1.2" fill="#b98a57" stroke="${C.line}" stroke-width=".7" transform="rotate(${r2(lean * 4)} ${r2(bx + dx + lean)} ${r2(by - h)})"/>`;
      }
      return r;
    };
    s += reeds(x - rx * .72, y - ry * .35, .9) + reeds(x + rx * .86, y + ry * .1, .75);
    return s;
  }
  function wheatSprig(x, y, h, lean) {
    let s = `<path d="M${x} ${y}q${r2(lean * .4)} ${r2(-h * .6)} ${r2(lean)} ${r2(-h)}" fill="none" stroke="#8a7a36" stroke-width="2" stroke-linecap="round"/><path d="M${x} ${y}q${r2(lean * .4)} ${r2(-h * .6)} ${r2(lean)} ${r2(-h)}" fill="none" stroke="#e8cf7c" stroke-width=".9" stroke-linecap="round"/>`;
    for (let i = 0; i < 3; i++) {
      const t = .62 + i * .14, px = x + lean * t * t, py = y - h * t;
      s += `<ellipse cx="${r2(px - 1.2)}" cy="${r2(py)}" rx="1.1" ry="1.9" transform="rotate(-28 ${r2(px - 1.2)} ${r2(py)})" fill="#f2d27c" stroke="#8a6a24" stroke-width=".55"/>`;
      s += `<ellipse cx="${r2(px + 1.2)}" cy="${r2(py)}" rx="1.1" ry="1.9" transform="rotate(28 ${r2(px + 1.2)} ${r2(py)})" fill="#f2d27c" stroke="#8a6a24" stroke-width=".55"/>`;
    }
    s += `<ellipse cx="${r2(x + lean)}" cy="${r2(y - h - 1.4)}" rx="1" ry="1.9" fill="#f6dc8e" stroke="#8a6a24" stroke-width=".55"/>`;
    return s;
  }
  function groundExtras(id, theme, rnd) {
    let s = '';
    if (theme === 'wetland') {
      s += puddle(238, 104, 22, 8, rnd) + puddle(322, 194, 15, 6, rnd);
      // a few reed clumps on their own
      for (const [x, y, k] of [[178, 96, .8], [446, 128, .75], [64, 116, .7]]) {
        for (let i = 0; i < 3; i++) {
          const dx = (i - 1) * 2.2 * k, h = (9 + (i === 1 ? 3 : 0)) * k, lean = (i - 1) * 1.6;
          s += `<path d="M${r2(x + dx)} ${y}q${r2(lean * .4)} ${r2(-h * .6)} ${r2(lean)} ${r2(-h)}" fill="none" stroke="#4f7d4a" stroke-width="2.2" stroke-linecap="round"/><path d="M${r2(x + dx)} ${y}q${r2(lean * .4)} ${r2(-h * .6)} ${r2(lean)} ${r2(-h)}" fill="none" stroke="#8fc472" stroke-width="1" stroke-linecap="round"/>`;
          if (i !== 1) s += `<rect x="${r2(x + dx + lean - 1.2)}" y="${r2(y - h - 1.4)}" width="2.4" height="4.6" rx="1.2" fill="#b98a57" stroke="${C.line}" stroke-width=".7" transform="rotate(${r2(lean * 4)} ${r2(x + dx + lean)} ${r2(y - h)})"/>`;
        }
      }
      // damp darker hollows
      s += `<g clip-path="url(#${id}isl)"><ellipse cx="120" cy="196" rx="30" ry="6" fill="#5c9775" opacity=".18" filter="url(#${id}b2)"/><ellipse cx="420" cy="126" rx="14" ry="20" fill="#5c9775" opacity=".16" filter="url(#${id}b2)"/></g>`;
    }
    if (theme === 'wheat') {
      const spots = [[176, 96, 8, 1.6], [183, 98, 7, -1.2], [262, 118, 7.5, 1], [440, 160, 7, -1.4], [446, 163, 6, 1.2], [166, 214, 7, 1.4], [306, 206, 8, -1], [312, 209, 6.5, 1.5], [64, 118, 6.5, 1]];
      for (const [x, y, h, l] of spots) s += wheatSprig(x, y, h, l);
      // straw stubble strokes
      for (let k = 0; k < 120; k++) {
        const p = [30 + rnd() * 420, 70 + rnd() * 196];
        if (!inPoly(p, ISLAND) || edgeDist(p, ISLAND) < 6 || pathClear(p) < 2) continue;
        s += `<path d="M${r2(p[0])} ${r2(p[1])}l${r2((rnd() - .5) * 1.6)} ${r2(-2.2 - rnd() * 1.6)}" stroke="${rnd() < .5 ? '#fff3c4' : '#c9ab5a'}" stroke-width=".85" stroke-linecap="round" opacity=".75"/>`;
      }
    }
    return s;
  }

  function islandPathOnly() {
    const id = A.uid('ip');
    return `<defs>${islandDefs(id, GROUND.meadow)}</defs>` + footpath(id, rng(9), true);
  }

  // ------------------------------------------------------------------ sign (board + posts + charm hooks)
  // One sprite placed at SIGN_SPRITE (canvas px). Drawn in canvas coordinates and shifted into the sprite.
  const SIGN_SPRITE = [14, 10, 110, 122];
  const CHARM_HOOKS = [0, 1, 2].map(i => [24 + i * 29 + 9.2, 50]);
  function radishBuddy(x, y, s = 1) {
    // body centre (x, y); s = 1 is a ~15 px bulb
    const id = A.uid('rd');
    let o = `<defs>${A.rad(id, [[0, '#ffd9d2'], [.45, '#f19a8f'], [1, '#d9675f']], .38, .32, .75)}</defs>`;
    o += A.leaf(x - .4 * s, y - 6.6 * s, 8.4 * s, -122, { fill: C.leafLight, sw: 1.1 * s });
    o += A.leaf(x + .4 * s, y - 6.6 * s, 9 * s, -58, { fill: C.leafMid, sw: 1.1 * s });
    o += A.leaf(x, y - 6.8 * s, 6.4 * s, -90, { fill: '#b9dc8e', sw: 1 * s });
    o += `<path d="M${r2(x)} ${r2(y - 7.3 * s)}C${r2(x + 5.6 * s)} ${r2(y - 7.4 * s)} ${r2(x + 7.6 * s)} ${r2(y - 2.6 * s)} ${r2(x + 7.2 * s)} ${r2(y + 1 * s)}C${r2(x + 6.6 * s)} ${r2(y + 5 * s)} ${r2(x + 2.6 * s)} ${r2(y + 6.4 * s)} ${r2(x + .6 * s)} ${r2(y + 9.6 * s)}Q${r2(x)} ${r2(y + 10.6 * s)} ${r2(x - .6 * s)} ${r2(y + 9.6 * s)}C${r2(x - 2.6 * s)} ${r2(y + 6.4 * s)} ${r2(x - 6.6 * s)} ${r2(y + 5 * s)} ${r2(x - 7.2 * s)} ${r2(y + 1 * s)}C${r2(x - 7.6 * s)} ${r2(y - 2.6 * s)} ${r2(x - 5.6 * s)} ${r2(y - 7.4 * s)} ${r2(x)} ${r2(y - 7.3 * s)}Z" fill="url(#${id})" stroke="${C.line}" stroke-width="${r2(1.4 * s)}" stroke-linejoin="round"/>`;
    o += `<ellipse cx="${r2(x - 3.4 * s)}" cy="${r2(y - 3.6 * s)}" rx="${r2(2 * s)}" ry="${r2(1.2 * s)}" transform="rotate(-35 ${r2(x - 3.4 * s)} ${r2(y - 3.6 * s)})" fill="#fff" opacity=".8"/>`;
    o += A.face(x, y + .4 * s, .62 * s, 'smile', { spread: 4 });
    return o;
  }
  function signPost(x, top, foot) {
    const id = A.uid('sp');
    return `<defs>${A.lin(id, [[0, '#f0c995'], [.45, '#d9a467'], [1, '#b07443']], 0, 0, 1, 0)}</defs>` +
      `<ellipse cx="${x + 1.2}" cy="${foot - .2}" rx="7.6" ry="2.6" fill="${C.ink}" opacity=".22"/>` +
      `<path d="M${x - 3.3} ${top}V${foot - 2.2}Q${x - 3.3} ${foot + .8} ${x} ${foot + .8}Q${x + 3.3} ${foot + .8} ${x + 3.3} ${foot - 2.2}V${top}Z" fill="url(#${id})" stroke="${C.line}" stroke-width="1.6" stroke-linejoin="round"/>` +
      `<path d="M${x - 1.6} ${top + 4}V${foot - 6}" stroke="#fff3d6" stroke-width="1" stroke-linecap="round" opacity=".55"/>` +
      `<path d="M${x + 1} ${top + 18}q.9 3 0 6M${x + .6} ${foot - 26}q-.8 2.6 0 5" fill="none" stroke="${C.woodEdge}" stroke-width=".8" stroke-linecap="round" opacity=".5"/>`;
  }
  function sign(hover = false) {
    const [bx, by, bw, bh] = SIGN_BOARD;
    const g = A.uid('sg'), f = A.uid('sf'), glow = A.uid('sgl');
    const tone = hover ? ['#fff1d2', '#f7d9a8', '#e9bb80'] : ['#f8dfae', '#efc68e', '#ddaa6c'];
    const face = A.rr(bx + .5, by, bw - 1, bh - 2, 9);
    let s = `<defs>${A.lin(g, [[0, tone[0]], [.55, tone[1]], [1, tone[2]]])}${A.woodFilter(f, { seed: 8, alpha: .2, fx: .02, fy: .34 })}<filter id="${glow}" x="-20%" y="-30%" width="140%" height="160%"><feGaussianBlur stdDeviation=".85"/></filter></defs>`;
    // posts behind the board, with a tuft and clover at the feet
    for (const [x, y] of SIGN_FEET) s += signPost(x, by + bh - 8, y);
    s += A.grassTuft(SIGN_FEET[0][0] - 2.5, SIGN_FEET[0][1] + 1.4, .62, { color: C.leafMid, color2: C.leafLight, line: C.leafDark });
    s += A.grassTuft(SIGN_FEET[1][0] + 2.8, SIGN_FEET[1][1] + 1.2, .55, { color: C.leafMid, color2: C.leafLight, line: C.leafDark });
    s += A.clover(SIGN_FEET[0][0] + 5.4, SIGN_FEET[0][1] + .2, 2.4, { fill: '#c0e295', line: C.leafDark });
    // charm hooks (little brass rings under the board)
    for (const [hx, hy] of CHARM_HOOKS) {
      s += `<rect x="${r2(hx - 2.6)}" y="${by + bh - 3.2}" width="5.2" height="3" rx="1.2" fill="${C.brass}" stroke="${C.woodDeep}" stroke-width=".8"/>`;
      s += `<circle cx="${r2(hx)}" cy="${hy - .4}" r="2" fill="none" stroke="${C.woodDeep}" stroke-width="2.3"/><circle cx="${r2(hx)}" cy="${hy - .4}" r="2" fill="none" stroke="${C.brassLight}" stroke-width="1"/>`;
    }
    // board: hover glow, bottom lip, face, grain, cream inner line, outline
    if (hover) s += `<path d="${A.rr(bx - .6, by - .6, bw + 1.2, bh + 1.2, 10)}" fill="none" stroke="${C.butter}" stroke-width="3" opacity=".95" filter="url(#${glow})"/>`;
    s += `<path d="${A.rr(bx + .5, by + 3, bw - 1, bh - 2, 9)}" fill="#b8804c" stroke="${C.line}" stroke-width="2"/>`;
    s += `<path d="${face}" fill="url(#${g})"/><path d="${face}" fill="#000" filter="url(#${f})"/>`;
    s += `<path d="${A.rr(bx + 2.6, by + 2.2, bw - 5.2, bh - 6.4, 7)}" fill="none" stroke="#fff6df" stroke-width="1.4" opacity=".75"/>`;
    s += `<path d="M${bx + 10} ${by + 3.6}H${bx + bw - 12}" stroke="#fff" stroke-width="1.6" stroke-linecap="round" opacity=".5"/>`;
    // a knot and two grain swirls kept outside the engine's label box (x 35..107)
    s += `<ellipse cx="${bx + 95.5}" cy="${by + 16}" rx="2.2" ry="1.4" fill="none" stroke="${C.woodEdge}" stroke-width=".8" opacity=".45"/>`;
    s += `<path d="M${bx + 90.5} ${by + 12.5}q5 -1.6 9.6 .6M${bx + 90.5} ${by + 19.6}q5 1.6 9.6 -.6" fill="none" stroke="${C.woodEdge}" stroke-width=".7" stroke-linecap="round" opacity=".35"/>`;
    s += `<path d="${face}" fill="none" stroke="${C.line}" stroke-width="2"/>`;
    // flower nails on the right, radish buddy on the left
    s += A.rivet(bx + bw - 8, by + 7.4, 2.7, { flower: true }) + A.rivet(bx + bw - 8, by + bh - 9.2, 2.7, { flower: true });
    s += radishBuddy(bx + 9.4, by + 17.4, .98);
    if (hover) s += A.sparkle(bx + 3.4, by + 4.8, 3, C.butter, { stroke: '#b98a2c', sw: .7 }) + A.sparkle(bx + bw - 2.4, by + bh - 2, 2.4, '#fff', { stroke: '#b98a2c', sw: .6 });
    const [sx, sy] = SIGN_SPRITE;
    return `<g transform="translate(${-sx} ${-sy})">${s}</g>`;
  }

  // ------------------------------------------------------------------ plot bed (scene_plot, 112×56)
  // Crop foot sits at (56, 37); empty-bed furrows from code land at y 23.5 / 30.2 / 37.
  const BED = { frame: [3, 5, 106, 46, 13], soil: [10, 10.5, 92, 30, 8.5] };
  function bedShape(pad = 0) { const [x, y, w, h, r] = BED.frame; return A.rr(x - pad, y - pad, w + pad * 2, h + pad * 2, r + pad); }
  function plotBed() {
    const [fx, fy, fw, fh] = BED.frame, [sx, sy, sw_, sh, sr] = BED.soil;
    const top = A.uid('bt'), front = A.uid('bf'), soil = A.uid('bs'), wf = A.uid('bw'), sg = A.uid('bg'), clip = A.uid('bc'), blur = A.uid('bb');
    let s = `<defs>${A.lin(top, [[0, '#f7d9a6'], [1, '#e7b679']])}${A.lin(front, [[0, '#dca66a'], [1, '#b47a48']])}` +
      `${A.lin(soil, [[0, '#5c3a22'], [.35, '#7a4f31'], [1, '#8d5f3c']])}${A.woodFilter(wf, { seed: 3, alpha: .22, fx: .03, fy: .4 })}` +
      `${A.grainFilter(sg, { freq: 1.3, alpha: .3, seed: 5, tone: [.22, .12, .05] })}<clipPath id="${clip}"><path d="${A.rr(sx, sy, sw_, sh, sr)}"/></clipPath>` +
      `<filter id="${blur}" x="-10%" y="-30%" width="120%" height="160%"><feGaussianBlur stdDeviation=".9"/></filter></defs>`;
    // frame: front face (with lip), then the top rim
    s += `<path d="${bedShape()}" fill="url(#${front})" stroke="${C.line}" stroke-width="2"/>`;
    s += `<path d="${A.rr(fx, fy, fw, fh - 9, 12)}" fill="url(#${top})"/>`;
    s += `<path d="${A.rr(fx, fy, fw, fh, 13)}" fill="#000" filter="url(#${wf})" opacity=".8"/>`;
    // plank seams on the front face
    for (const x of [26, 47, 68, 89]) s += `<path d="M${x} ${fy + fh - 8.6}V${fy + fh - 1.4}" stroke="${C.woodEdge}" stroke-width="1" stroke-linecap="round" opacity=".55"/>`;
    s += `<path d="M${fx + 7} ${fy + fh - 9}H${fx + fw - 7}" stroke="${C.woodEdge}" stroke-width="1.1" stroke-linecap="round" opacity=".5"/>`;
    s += `<path d="M${fx + 9} ${fy + fh - 7.6}H${fx + fw - 9}" stroke="#fff3d6" stroke-width=".9" stroke-linecap="round" opacity=".45"/>`;
    // cream inner light on the rim
    s += `<path d="${A.rr(fx + 2, fy + 2, fw - 4, fh - 12, 11)}" fill="none" stroke="#fff6df" stroke-width="1.3" opacity=".7"/>`;
    // soil bed
    s += `<path d="${A.rr(sx, sy, sw_, sh, sr)}" fill="url(#${soil})"/>`;
    s += `<g clip-path="url(#${clip})">`;
    s += `<rect x="${sx}" y="${sy}" width="${sw_}" height="${sh}" fill="#000" filter="url(#${sg})"/>`;
    // soft furrows: ridge (light top) + trough (dark), troughs on the code's furrow lines
    for (const [ty, k] of [[23.5, 1], [30.2, 1.05], [37, 1.1]]) {
      s += `<path d="M${sx - 2} ${r2(ty - 3.4)}Q${56} ${r2(ty - 6.2 * k)} ${sx + sw_ + 2} ${r2(ty - 3.6)}L${sx + sw_ + 2} ${r2(ty + .4)}Q56 ${r2(ty - 1.4)} ${sx - 2} ${r2(ty + .2)}Z" fill="#9a6a44" opacity=".75"/>`;
      s += `<path d="M${sx + 4} ${r2(ty - 4.2)}Q56 ${r2(ty - 6.6 * k)} ${sx + sw_ - 4} ${r2(ty - 4.3)}" fill="none" stroke="#c4936a" stroke-width=".9" stroke-linecap="round" opacity=".6"/>`;
      s += `<path d="M${sx} ${r2(ty + .3)}Q56 ${r2(ty - 1.2)} ${sx + sw_} ${r2(ty + .2)}" fill="none" stroke="#3f2714" stroke-width="1.4" stroke-linecap="round" opacity=".35" filter="url(#${blur})"/>`;
    }
    const rnd = rng(42);
    for (let k = 0; k < 64; k++) s += A.dot(sx + 2 + rnd() * (sw_ - 4), sy + 2 + rnd() * (sh - 4), .5 + rnd() * .55, rnd() < .5 ? '#d1a378' : '#3f2714', .55);
    // shadow from the back rim, light on the front lip
    s += `<path d="M${sx} ${sy + 3}Q56 ${sy - 1.4} ${sx + sw_} ${sy + 3}V${sy}H${sx}Z" fill="#2e1b0c" opacity=".35"/>`;
    s += `<rect x="${sx}" y="${sy}" width="${sw_}" height="4.2" fill="#2e1b0c" opacity=".28" filter="url(#${blur})"/>`;
    s += `</g>`;
    s += `<path d="${A.rr(sx, sy, sw_, sh, sr)}" fill="none" stroke="${C.line}" stroke-width="1.3" opacity=".85"/>`;
    s += `<path d="M${sx + 6} ${sy + sh + 1.3}H${sx + sw_ - 6}" stroke="#fff4dc" stroke-width="1" stroke-linecap="round" opacity=".6"/>`;
    s += `<path d="${bedShape()}" fill="none" stroke="${C.line}" stroke-width="2"/>`;
    // flower nails and tiny corner leaves
    s += A.rivet(fx + 6.4, fy + fh - 4.6, 2.2, { flower: true }) + A.rivet(fx + fw - 6.4, fy + fh - 4.6, 2.2, { flower: true });
    s += A.leaf(fx + 7.6, fy + 3.4, 6.4, -150, { fill: C.leafLight, sw: .9 }) + A.leaf(fx + 7.6, fy + 3.4, 6.6, -100, { fill: C.leafMid, sw: .9 });
    s += A.leaf(fx + fw - 6, fy + fh - 15, 5.8, -18, { fill: C.leafLight, sw: .9 }) + A.leaf(fx + fw - 6.2, fy + fh - 14.6, 5.2, 32, { fill: C.leafMid, sw: .9 });
    return s;
  }
  function plotRipeGlow() {
    const id = A.uid('rg'), bl = A.uid('rb');
    const [sx, sy, sw_, sh, sr] = BED.soil;
    return `<defs>${A.rad(id, [[0, '#fff3c4', .5], [.5, '#fdebb0', .26], [1, '#fdebb0', 0]], .5, .45, .6)}<filter id="${bl}" x="-20%" y="-40%" width="140%" height="180%"><feGaussianBlur stdDeviation="1.4"/></filter></defs>` +
      `<ellipse cx="56" cy="26" rx="54" ry="24" fill="url(#${id})"/>` +
      `<path d="${A.rr(sx, sy, sw_, sh, sr)}" fill="none" stroke="#ffe7a0" stroke-width="2.2" opacity=".75" filter="url(#${bl})"/>` +
      A.sparkle(13, 12, 3.6, C.butter, { stroke: '#b98a2c', sw: .8 }) + A.sparkle(99, 34, 3, '#fff6d8', { stroke: '#b98a2c', sw: .7 }) + A.sparkle(20, 41, 2.2, '#fff', { stroke: '#b98a2c', sw: .6 }) +
      A.dot(92, 15, 1.1, '#fff6d8') + A.dot(30, 8, .9, '#fff6d8');
  }
  function plotHover() {
    const bl = A.uid('hb');
    return `<defs><filter id="${bl}" x="-10%" y="-20%" width="120%" height="140%"><feGaussianBlur stdDeviation=".5"/></filter></defs>` +
      `<path d="${bedShape(.8)}" fill="none" stroke="${C.butter}" stroke-width="1.7" filter="url(#${bl})"/>` +
      `<path d="${bedShape(.8)}" fill="none" stroke="#fff8dc" stroke-width="1.1"/>`;
  }

  // ------------------------------------------------------------------ pet cushion (92×44, neutral: the engine tints it)
  function cushion() {
    // square floor cushion seen from the front-above: puffed edges, pinched corners, a tassel on
    // every corner; plain cream so the engine's modulate tints it
    const top = A.uid('ct'), side = A.uid('cs'), dip = A.uid('cd');
    const face = 'M15.6 10.6Q46 3.2 76.4 10.6Q85.8 19.6 84.6 30.6Q46 39 7.4 30.6Q6.2 19.6 15.6 10.6Z';
    const corners = [[15.6, 10.6, -142, 5], [76.4, 10.6, -38, 5], [84.6, 32.8, 50, 6.2], [7.4, 32.8, 130, 6.2]];
    let s = `<defs>${A.rad(top, [[0, '#ffffff'], [.6, '#fdf8ee'], [1, '#efe2ca']], .36, .3, .8)}${A.lin(side, [[0, '#ecdec5'], [1, '#d6c19e']])}${A.rad(dip, [[0, '#d3bd97', .42], [1, '#d3bd97', 0]])}</defs>`;
    // tassels sit under the cushion's outline
    const tassel = (x, y, a, len) => {
      const t = a * Math.PI / 180, ux = Math.cos(t), uy = Math.sin(t), px = -uy, py = ux;
      const k = [x + ux * 1.6, y + uy * 1.6], e = [x + ux * len, y + uy * len];
      const d = `M${r2(k[0] + px * .9)} ${r2(k[1] + py * .9)}L${r2(e[0] + px * 1.9)} ${r2(e[1] + py * 1.9)}Q${r2(e[0] + ux * 1.6)} ${r2(e[1] + uy * 1.6)} ${r2(e[0] - px * 1.9)} ${r2(e[1] - py * 1.9)}L${r2(k[0] - px * .9)} ${r2(k[1] - py * .9)}Z`;
      return `<path d="${d}" fill="${C.blush}" stroke="${C.line}" stroke-width="1" stroke-linejoin="round"/>` +
        `<path d="M${r2(k[0] + ux * 1.4)} ${r2(k[1] + uy * 1.4)}L${r2(e[0] - ux * .4)} ${r2(e[1] - uy * .4)}" stroke="#fff" stroke-width=".6" stroke-linecap="round" opacity=".7"/>` +
        `<circle cx="${r2(k[0])}" cy="${r2(k[1])}" r="1.5" fill="#f3d7cf" stroke="${C.line}" stroke-width=".9"/>`;
    };
    for (const [x, y, a, len] of corners) s += tassel(x, y, a, len);
    // one sticker outline around face + side band, then the side and the face
    s += `<g fill="${C.line}" stroke="${C.line}" stroke-width="4" stroke-linejoin="round"><path d="${face}"/><path d="${face}" transform="translate(0 4.4)"/></g>`;
    s += `<path d="${face}" transform="translate(0 4.4)" fill="url(#${side})"/>`;
    s += `<path d="${face}" fill="url(#${top})"/>`;
    // piping seam along the front edge, light along the back edge
    s += `<path d="M7.4 30.6Q46 39 84.6 30.6" fill="none" stroke="#c4aa82" stroke-width="2.2" stroke-linecap="round"/><path d="M7.4 30.6Q46 39 84.6 30.6" fill="none" stroke="#fbf3e4" stroke-width="1" stroke-linecap="round"/>`;
    s += `<path d="M17.6 12.4Q46 5.6 74.4 12.4" fill="none" stroke="#fff" stroke-width="1.3" stroke-linecap="round" opacity=".9"/>`;
    // soft dip where the companion sits
    s += `<ellipse cx="46" cy="21.4" rx="23" ry="7.2" fill="url(#${dip})"/>`;
    // tufting buttons with creases; the side pair stays visible beside the companion
    for (const [x, y, k] of [[19.4, 20.6, 1], [72.6, 20.6, 1], [46, 13.2, .85], [46, 28.2, .85]]) {
      for (const a of [25, 155, 205, 335]) { const t = a * Math.PI / 180; s += `<path d="M${r2(x + Math.cos(t) * 2.3 * k)} ${r2(y + Math.sin(t) * 1.3 * k)}L${r2(x + Math.cos(t) * 5.4 * k)} ${r2(y + Math.sin(t) * 2.5 * k)}" stroke="#cbb38c" stroke-width=".9" stroke-linecap="round" opacity=".85"/>`; }
      s += `<circle cx="${x}" cy="${y}" r="${1.7 * k}" fill="#eadbc0" stroke="#b49a74" stroke-width=".8"/><circle cx="${r2(x - .5)}" cy="${r2(y - .5)}" r=".55" fill="#fff"/>`;
    }
    s += A.gloss(11.4, 17, 9, 2.6, .85, -62) + A.gloss(25, 9.8, 11, 2.4, .7, -10);
    s += A.heart(76.8, 28.2, 4.6, C.blush, { stroke: C.radishDark, sw: .8 });
    return s;
  }




  // ------------------------------------------------------------------ props
  // Lobed "cloud" foliage: one sticker outline around the union, a light crescent on the
  // top-left of every lobe and a soft shade on its bottom-right, so the clumps read as plump.
  const LEAVES = {
    leaf: { light: '#d3ebab', base: '#a5cf76', dark: '#77a653', deep: '#5d8c43', mark: '#eef8d2' },
    fresh: { light: '#e0f2b6', base: '#b5da84', dark: '#86b55c', deep: '#6a9a49', mark: '#f4fbdc' },
    teal: { light: '#c7e6b6', base: '#8fc390', dark: '#64a07a', deep: '#4c8466', mark: '#e6f6dc' },
    deep: { light: '#bcdca0', base: '#86b66a', dark: '#5f9152', deep: '#4a7742', mark: '#e3f2cf' },
  };
  function foliage(lobes, t, o = {}) {
    const sw = o.sw ?? 2, clip = A.uid('fc'), gid = A.uid('fg');
    const xs = lobes.map(l => l[0] - l[2]), xe = lobes.map(l => l[0] + l[2]), ys = lobes.map(l => l[1] - l[2]), ye = lobes.map(l => l[1] + l[2]);
    const bx = Math.min(...xs), by = Math.min(...ys), bw = Math.max(...xe) - bx, bh = Math.max(...ye) - by;
    const circ = (l, dx = 0, dy = 0, k = 1) => `<circle cx="${r2(l[0] + dx)}" cy="${r2(l[1] + dy)}" r="${r2(l[2] * k)}"/>`;
    const shapes = lobes.map(l => circ(l)).join('');
    let s = `<defs><clipPath id="${clip}">${shapes}</clipPath><linearGradient id="${gid}" gradientUnits="userSpaceOnUse" x1="${r2(bx)}" y1="${r2(by)}" x2="${r2(bx + bw * .35)}" y2="${r2(by + bh)}"><stop offset="0" stop-color="${t.light}"/><stop offset=".45" stop-color="${t.base}"/><stop offset="1" stop-color="${t.dark}"/></linearGradient></defs>`;
    s += `<g fill="${C.line}" stroke="${C.line}" stroke-width="${sw * 2}" stroke-linejoin="round">${shapes}</g>`;
    s += `<g fill="url(#${gid})">${shapes}</g><g clip-path="url(#${clip})">`;
    // per-lobe crescents (each clipped to its own lobe): shade bottom-right, light top-left
    const ring = (cx, cy, r) => `M${r2(cx - r)} ${r2(cy)}a${r2(r)} ${r2(r)} 0 1 0 ${r2(2 * r)} 0a${r2(r)} ${r2(r)} 0 1 0 ${r2(-2 * r)} 0Z`;
    const lclip = lobes.map(l => { const id = A.uid('lc'); s += `<defs><clipPath id="${id}">${circ(l)}</clipPath></defs>`; return id; });
    const midY = by + bh * (o.lightCut ?? .62);
    lobes.forEach((l, i) => {
      const r = l[2];
      if (l[3] === 0) return;
      s += `<path clip-path="url(#${lclip[i]})" d="${ring(l[0], l[1], r + 2)} ${ring(l[0] - r * .06, l[1] - r * .14, r * 1.03)}" fill="${t.dark}" fill-rule="evenodd" opacity="${o.shade ?? .34}"/>`;
    });
    lobes.forEach((l, i) => {
      const r = l[2];
      if (l[1] > midY || l[3] === 0) return;
      s += `<path clip-path="url(#${lclip[i]})" d="${ring(l[0], l[1], r + 2)} ${ring(l[0] + r * .13, l[1] + r * .16, r * .99)}" fill="${t.light}" fill-rule="evenodd" opacity="${o.light ?? .8}"/>`;
    });
    // bottom shade of the whole clump
    s += `<ellipse cx="${r2(bx + bw * .55)}" cy="${r2(by + bh * 1.02)}" rx="${r2(bw * .62)}" ry="${r2(bh * .28)}" fill="${t.deep}" opacity=".42"/>`;
    // leaf marks
    const rnd = rng(o.seed ?? 7);
    for (let k = 0; k < (o.marks ?? 10); k++) {
      const l = lobes[k % lobes.length], a = rnd() * Math.PI * 2, d = rnd() * l[2] * .6;
      const x = l[0] + Math.cos(a) * d, y = l[1] + Math.sin(a) * d * .8, up = y < by + bh * .5;
      s += `<path d="M${r2(x - 1.6)} ${r2(y)}q1.6 1.6 3.2 0" fill="none" stroke="${up ? t.mark : t.deep}" stroke-width="${o.markW ?? 1}" stroke-linecap="round" opacity="${up ? .9 : .5}"/>`;
    }
    s += `</g>`;
    return s;
  }
  function trunk(x, base, top, wBase, wTop, o = {}) {
    const id = A.uid('tk'), lean = o.lean ?? 0, flare = o.flare ?? 4;
    const d = `M${r2(x - wBase / 2 - flare)} ${base}Q${r2(x - wBase / 2)} ${r2(base - 2)} ${r2(x - wBase / 2 + .4)} ${r2(base - 7)}L${r2(x - wTop / 2 + lean)} ${top}H${r2(x + wTop / 2 + lean)}L${r2(x + wBase / 2 - .4)} ${r2(base - 7)}Q${r2(x + wBase / 2)} ${r2(base - 2)} ${r2(x + wBase / 2 + flare)} ${base}Z`;
    return `<defs>${A.lin(id, [[0, '#d9a066'], [.45, '#b77a47'], [1, '#8b5a33']], 0, 0, 1, 0)}</defs>` +
      `<path d="${d}" fill="url(#${id})" stroke="${C.line}" stroke-width="${o.sw ?? 2}" stroke-linejoin="round"/>` +
      `<path d="M${r2(x - wBase / 2 + 2.2)} ${r2(base - 5)}L${r2(x - wTop / 2 + 2 + lean)} ${r2(top + 4)}" stroke="#f3cf9c" stroke-width="1.2" stroke-linecap="round" opacity=".7"/>` +
      `<path d="M${r2(x + 1.5 + lean * .5)} ${r2((base + top) / 2 + 3)}q1.4 -3 0 -6" fill="none" stroke="${C.woodDeep}" stroke-width="1" stroke-linecap="round" opacity=".45"/>`;
  }
  const fruit = (x, y, r = 4.2) => A.ball(x, y, r, { light: '#ffd6cc', base: '#ef8a7c', dark: '#c95a50' }, { shadow: false, sw: 1.3 }) + A.leaf(x + .6, y - r + .4, 3.6, -58, { fill: C.leafLight, sw: .7, vein: false });

  const PROPS = {
    tree_fruit: [112, 112, () => {
      let s = trunk(56, 110, 62, 14, 10);
      let c = foliage([[56, 46, 30], [27, 52, 19], [85, 52, 19], [34, 30, 18], [78, 30, 18], [56, 19, 17], [44, 60, 16], [69, 60, 16]], LEAVES.leaf, { sw: 2.4, seed: 3, marks: 16 });
      for (const [x, y, r] of [[36, 37, 4.3], [72, 26, 4.1], [58, 52, 4.6], [86, 48, 4.2], [26, 56, 4], [50, 23, 3.8], [72, 62, 4], [44, 64, 3.6]]) c += fruit(x, y, r);
      return s + `<g transform="translate(0 3)">${c}</g>`;
    }],
    tree_round: [112, 112, () => {
      let s = trunk(56, 110, 70, 13, 9);
      const lobes = [[56, 49, 36, 0]];
      for (let i = 0; i < 9; i++) { const a = (i / 9 - .25) * Math.PI * 2; lobes.push([56 + Math.cos(a) * 31, 48 + Math.sin(a) * 26, 17]); }
      s += foliage(lobes, LEAVES.fresh, { sw: 2.4, seed: 5, marks: 16, light: .75, lightCut: .55 });
      for (const [x, y] of [[40, 33], [70, 27], [80, 52], [50, 58], [30, 52], [62, 43]]) s += A.flower(x, y, 3, { petal: '#fde4dc', center: C.coin, sw: .6 });
      return s;
    }],
    tree_tall: [103, 112, () => {
      let s = trunk(51.5, 110, 84, 11, 8, { flare: 3 });
      const lobes = [[51.5, 60, 22, 0], [51.5, 36, 17, 0], [36, 74, 13], [67, 74, 13], [51.5, 79, 14], [36.5, 52, 12], [66.5, 52, 12], [40, 31, 10], [63, 31, 10], [51.5, 17, 12]];
      s += foliage(lobes, LEAVES.teal, { sw: 2.4, seed: 9, marks: 14, shade: .4, lightCut: .7 });
      return s;
    }],
    tree_old: [112, 112, () => {
      const id = A.uid('to');
      let s = `<defs>${A.lin(id, [[0, '#c99566'], [.5, '#a46d43'], [1, '#7a4c2c']], 0, 0, 1, 0)}</defs>`;
      // gnarled trunk with two roots and a hollow
      s += `<path d="M34 110Q42 108 45 101Q47 90 44 80Q40 72 33 66L41 63Q49 70 53 74Q57 66 66 62L72 67Q64 74 63 84Q62 96 67 104Q72 109 80 110Z" fill="url(#${id})" stroke="${C.line}" stroke-width="2.2" stroke-linejoin="round"/>`;
      s += `<path d="M47 100Q49 88 46 80M58 102Q56 92 59 84" fill="none" stroke="#e7bb88" stroke-width="1.2" stroke-linecap="round" opacity=".6"/>`;
      s += `<ellipse cx="55" cy="92" rx="3.6" ry="5" fill="#4f3018" stroke="${C.line}" stroke-width="1.2"/><path d="M52.6 89.6q2.4 -2.2 4.8 0" fill="none" stroke="#d9a066" stroke-width=".9" opacity=".8"/>`;
      let c = foliage([[30, 50, 22], [56, 40, 28], [84, 50, 22], [42, 26, 17], [72, 26, 17], [56, 14, 12], [18, 58, 12], [96, 58, 12]], LEAVES.deep, { sw: 2.4, seed: 11, marks: 14 });
      for (const [x, y, a] of [[24, 44, -20], [88, 40, 30], [64, 22, 10], [40, 60, -40]]) c += A.leaf(x, y, 5, a, { fill: '#f0c36d', sw: .8 });
      s += `<g transform="translate(0 3)">${c}</g>`;
      s += A.sprout(80, 109, .7);
      return s;
    }],
    bush_round: [52, 40, () => foliage([[26, 22, 15], [13, 28, 10.5], [39, 28, 10.5], [18, 17, 9.5], [34, 16, 10], [26, 31, 10]], LEAVES.leaf, { sw: 2, seed: 2, marks: 8 }) + A.flower(16, 22, 2.2, { petal: C.cream, sw: .5 })],
    bush_flower: [46, 36, () => {
      let s = foliage([[23, 20, 13.5], [12, 25, 9.5], [34, 25, 9.5], [16, 14, 8.5], [31, 14, 9], [23, 28, 9]], LEAVES.fresh, { sw: 2, seed: 4, marks: 6 });
      for (const [x, y, c] of [[14, 15, '#fbd3cf'], [26, 10, C.cream], [34, 20, '#fbd3cf'], [20, 24, C.lilacLight], [31, 29, C.cream], [9, 26, C.cream]]) s += A.flower(x, y, 3, { petal: c, sw: .6 });
      return s;
    }],
    bush_dark: [46, 36, () => {
      let s = foliage([[23, 20, 13.5], [12, 25, 9.5], [34, 25, 9.5], [16, 14, 8.5], [31, 14, 9], [23, 28, 9]], LEAVES.teal, { sw: 2, seed: 6, marks: 6, shade: .45 });
      for (const [x, y] of [[15, 18], [17.6, 20.2], [29, 13], [31.4, 15.4], [33, 26], [22, 27], [24.4, 29]]) s += A.ball(x, y, 1.9, { light: '#efe4fb', base: C.lilac, dark: C.lilacDark }, { shadow: false, sw: .8 });
      return s;
    }],
    fern: [40, 32, () => {
      // five arching fronds from one crown; leaflets shrink toward a curled tip
      const frond = (ang, len, bend, fill) => {
        const P = k => { const a = (ang + bend * k * k) * Math.PI / 180; return [20 + Math.sin(a) * len * k, 29.4 - Math.cos(a) * len * k * (1 - .25 * k * Math.abs(Math.sin(ang * Math.PI / 180)))]; };
        let leaves = '', mid = 'M20 29.4';
        for (let i = 1; i <= 12; i++) { const p = P(i / 12); mid += `L${r2(p[0])} ${r2(p[1])}`; }
        for (let i = 3; i <= 9; i++) {
          const k = i / 10, p = P(k), q = P(k + .04), dir = Math.atan2(q[1] - p[1], q[0] - p[0]) * 180 / Math.PI, sz = 4.6 * (1 - k) + 1.4;
          leaves += `<ellipse cx="${r2(p[0])}" cy="${r2(p[1])}" rx="${r2(sz)}" ry="${r2(sz * .42)}" transform="rotate(${r2(dir - 55)} ${r2(p[0])} ${r2(p[1])}) translate(${r2(sz * .8)} 0)"/>`;
          leaves += `<ellipse cx="${r2(p[0])}" cy="${r2(p[1])}" rx="${r2(sz)}" ry="${r2(sz * .42)}" transform="rotate(${r2(dir + 55)} ${r2(p[0])} ${r2(p[1])}) translate(${r2(sz * .8)} 0)"/>`;
        }
        const tip = P(1);
        leaves += `<circle cx="${r2(tip[0])}" cy="${r2(tip[1])}" r="1.5"/>`;
        return `<g fill="${C.line}" stroke="${C.line}" stroke-width="2" stroke-linejoin="round">${leaves}</g><path d="${mid}" fill="none" stroke="${C.line}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>` +
          `<g fill="${fill}">${leaves}</g><path d="${mid}" fill="none" stroke="${LEAVES.leaf.deep}" stroke-width=".9" stroke-linecap="round" stroke-linejoin="round"/>`;
      };
      return frond(-68, 15, -16, LEAVES.leaf.dark) + frond(68, 15, 16, LEAVES.leaf.dark) + frond(-34, 21, -13, LEAVES.leaf.base) + frond(34, 21, 13, LEAVES.leaf.base) + frond(-4, 27, -10, '#b5da84');
    }],
    prop_fence: [58, 44, () => {
      const id = A.uid('fn');
      let s = `<defs>${A.lin(id, [[0, '#f5d6a5'], [1, '#dcab72']])}</defs>`;
      const picket = (x, h) => `<path d="M${x - 4.6} 42V${44 - h + 4.6}Q${x - 4.6} ${44 - h} ${x} ${44 - h - 1.2}Q${x + 4.6} ${44 - h} ${x + 4.6} ${44 - h + 4.6}V42Z" fill="url(#${id})" stroke="${C.line}" stroke-width="1.8" stroke-linejoin="round"/><path d="M${x - 2.4} ${44 - h + 5}V39" stroke="#fff3d6" stroke-width="1" stroke-linecap="round" opacity=".7"/>`;
      const rail = y => `<rect x="3" y="${y}" width="52" height="5.2" rx="2.6" fill="url(#${id})" stroke="${C.line}" stroke-width="1.8"/><path d="M6 ${y + 1.6}H52" stroke="#fff3d6" stroke-width=".9" stroke-linecap="round" opacity=".65"/>`;
      s += picket(10, 36) + picket(29, 40) + picket(48, 35);
      s += rail(14) + rail(28);
      s += A.rivet(10, 16.6, 1.3) + A.rivet(29, 16.6, 1.3) + A.rivet(48, 16.6, 1.3) + A.rivet(10, 30.6, 1.3) + A.rivet(29, 30.6, 1.3) + A.rivet(48, 30.6, 1.3);
      // a little vine with a bloom on the middle picket
      s += `<path d="M24 42Q20 34 26 30Q31 26 27 20" fill="none" stroke="${LEAVES.leaf.deep}" stroke-width="1.3" stroke-linecap="round"/>`;
      s += A.leaf(25, 34, 5, -160, { fill: C.leafLight, sw: .8 }) + A.leaf(28, 26, 5, -20, { fill: C.leafMid, sw: .8 }) + A.flower(27, 19.6, 2.8, { petal: '#fbd3cf', sw: .6 });
      s += A.grassTuft(10, 43, .7) + A.grassTuft(47, 43, .6);
      return s;
    }],
    prop_stump: [58, 40, () => {
      const id = A.uid('st'), tp = A.uid('stt');
      let s = `<defs>${A.lin(id, [[0, '#cf9a62'], [.5, '#a96d3e'], [1, '#80502c']], 0, 0, 1, 0)}${A.rad(tp, [[0, '#fbe6c2'], [.7, '#efc995'], [1, '#d9a467']], .45, .4, .6)}</defs>`;
      s += `<path d="M8 38Q14 36 15 31V16H43V31Q44 36 50 38Q40 39.6 29 39.4Q18 39.6 8 38Z" fill="url(#${id})" stroke="${C.line}" stroke-width="2" stroke-linejoin="round"/>`;
      s += `<path d="M21 20V35M29 21V37M37 20V34" stroke="${C.woodDeep}" stroke-width="1" stroke-linecap="round" opacity=".4"/>`;
      s += `<ellipse cx="29" cy="16" rx="14" ry="6.2" fill="url(#${tp})" stroke="${C.line}" stroke-width="2"/>`;
      s += `<ellipse cx="29" cy="16" rx="9.4" ry="4" fill="none" stroke="#c48e5a" stroke-width=".9"/><ellipse cx="29" cy="16" rx="5" ry="2.1" fill="none" stroke="#c48e5a" stroke-width=".9"/><circle cx="29" cy="16" r=".9" fill="#b07443"/>`;
      s += `<path d="M18 13.4q4 -2.6 9 -2.8" fill="none" stroke="#fff" stroke-width="1.1" stroke-linecap="round" opacity=".75"/>`;
      s += A.sprout(39, 15, .85) + A.grassTuft(10, 39, .6) + A.clover(50, 35, 2.4, { fill: '#c0e295', line: C.leafDark });
      return s;
    }],
    prop_haystack: [58, 46, () => {
      const id = A.uid('hy');
      let s = `<defs>${A.rad(id, [[0, '#fff0b8'], [.5, '#f1d27c'], [1, '#d4a74c']], .38, .3, .8)}</defs>`;
      const dome = 'M5 43Q4 30 10 21Q18 6 29 5Q40 6 48 21Q54 30 53 43Q41 45.4 29 45.2Q17 45.4 5 43Z';
      s += `<path d="${dome}" fill="url(#${id})" stroke="${C.line}" stroke-width="2" stroke-linejoin="round"/>`;
      const rnd = rng(13);
      for (let k = 0; k < 26; k++) {
        const x = 9 + rnd() * 40, y = 12 + rnd() * 28;
        s += `<path d="M${r2(x)} ${r2(y)}q${r2(1 + rnd())} ${r2(3 + rnd() * 2)} ${r2(.4 + rnd() * 1.4)} ${r2(6 + rnd() * 2)}" fill="none" stroke="${rnd() < .5 ? '#fff6cf' : '#c4943c'}" stroke-width=".9" stroke-linecap="round" opacity=".8"/>`;
      }
      s += `<path d="M7.6 30Q29 36 50.4 30" fill="none" stroke="${C.line}" stroke-width="4.2" stroke-linecap="round"/><path d="M7.6 30Q29 36 50.4 30" fill="none" stroke="#c2704a" stroke-width="2.4" stroke-linecap="round"/><path d="M9 29.6Q29 35 49 29.6" fill="none" stroke="#f3b08c" stroke-width=".8" stroke-linecap="round" opacity=".8"/>`;
      s += `<path d="M16 14Q22 8 29 7.6" fill="none" stroke="#fff" stroke-width="1.6" stroke-linecap="round" opacity=".75"/>`;
      for (const [x, a] of [[6, -40], [11, -60], [47, 50], [52, 70]]) s += `<path d="M${x} 44l${r2(Math.cos(a * Math.PI / 180) * 5)} ${r2(Math.sin(a * Math.PI / 180) * 4)}" stroke="#d4a74c" stroke-width="1.3" stroke-linecap="round"/>`;
      return s;
    }],
    prop_boulder: [58, 40, () => {
      const id = A.uid('bd'), id2 = A.uid('bd');
      let s = `<defs>${A.rad(id, [[0, '#f6f1e6'], [.55, '#d5cbb8'], [1, '#a99d88']], .35, .3, .8)}${A.rad(id2, [[0, '#f2ece0'], [1, '#b3a791']], .35, .3, .8)}</defs>`;
      s += `<path d="M7 38Q3 24 13 15Q22 6 33 9Q45 11 48 24Q50 34 45 38Q26 40.4 7 38Z" fill="url(#${id})" stroke="${C.line}" stroke-width="2" stroke-linejoin="round"/>`;
      s += `<path d="M41 38Q41 29 47 27Q54 26 55 32Q56 36 54 38.4Q47 39.4 41 38Z" fill="url(#${id2})" stroke="${C.line}" stroke-width="1.8" stroke-linejoin="round"/>`;
      // moss cap and a crack
      s += `<path d="M14 15.6Q22 6.4 33 9.2Q41 10.6 44.6 17Q38 15 33 17.4Q27 14 21 17.6Q17 16 14 15.6Z" fill="${LEAVES.leaf.base}" stroke="${C.line}" stroke-width="1.4" stroke-linejoin="round"/>`;
      s += `<path d="M18 13.6Q24 9.6 30 9.6" fill="none" stroke="${LEAVES.leaf.light}" stroke-width="1.4" stroke-linecap="round"/>`;
      s += `<path d="M30 25l3 4-1 4" fill="none" stroke="#8a7a62" stroke-width="1" stroke-linecap="round" stroke-linejoin="round"/>`;
      s += A.gloss(12, 20, 8, 3, .75, -50) + A.dot(46.6, 30.4, 1, '#fff', .8);
      s += A.clover(6, 37, 2.2, { fill: '#c0e295', line: C.leafDark }) + A.grassTuft(39, 39.4, .55);
      return s;
    }],
    prop_barrel: [58, 48, () => {
      const id = A.uid('br'), lid = A.uid('bl');
      let s = `<defs>${A.lin(id, [[0, '#9a6236'], [.22, '#d9a467'], [.5, '#e9bb80'], [.8, '#c38650'], [1, '#93592f']], 0, 0, 1, 0)}${A.lin(lid, [[0, '#f6d9a8'], [1, '#d6a066']])}</defs>`;
      const body = 'M10 10Q7 26 10 42Q20 46.6 30 46.6Q40 46.6 50 42Q53 26 50 10Z';
      s += `<path d="${body}" fill="url(#${id})" stroke="${C.line}" stroke-width="2" stroke-linejoin="round"/>`;
      for (const x of [18, 25, 32, 39, 45]) s += `<path d="M${x} 12Q${x + (x - 30) * .06} 28 ${x} 44" fill="none" stroke="${C.woodDeep}" stroke-width=".9" opacity=".35"/>`;
      for (const y of [17, 36]) s += `<path d="M8.6 ${y}Q30 ${y + 4} 51.4 ${y}" fill="none" stroke="${C.line}" stroke-width="4.2" stroke-linecap="round"/><path d="M8.6 ${y}Q30 ${y + 4} 51.4 ${y}" fill="none" stroke="#c3cbc6" stroke-width="2.2" stroke-linecap="round"/><path d="M10 ${y - .6}Q30 ${y + 3} 50 ${y - .6}" fill="none" stroke="#fff" stroke-width=".7" stroke-linecap="round" opacity=".8"/>`;
      s += `<ellipse cx="30" cy="10" rx="20.4" ry="5.6" fill="url(#${lid})" stroke="${C.line}" stroke-width="2"/>`;
      s += `<path d="M16 9Q24 5.8 32 6" fill="none" stroke="#fff" stroke-width="1.2" stroke-linecap="round" opacity=".7"/>`;
      s += `<path d="M24 10.6H36" stroke="${C.woodEdge}" stroke-width="2.4" stroke-linecap="round"/><path d="M24 10.2H36" stroke="#e9bb80" stroke-width="1" stroke-linecap="round"/>`;
      s += A.gloss(13, 20, 3, 12, .45);
      s += A.leaf(51, 44, 6, -40, { fill: C.leafLight, sw: .8 }) + A.leaf(52, 44, 5, -95, { fill: C.leafMid, sw: .8 });
      return s;
    }],
    prop_bucket: [34, 30, () => {
      const id = A.uid('bk');
      let s = `<defs>${A.lin(id, [[0, '#a96d3e'], [.3, '#e0ad73'], [.6, '#efc995'], [1, '#b98250']], 0, 0, 1, 0)}</defs>`;
      s += `<path d="M7 12.6Q8 5 17 4.6Q26 5 27 12.6" fill="none" stroke="${C.line}" stroke-width="2.6" stroke-linecap="round"/><path d="M7 12.6Q8 5 17 4.6Q26 5 27 12.6" fill="none" stroke="#c3cbc6" stroke-width="1.2" stroke-linecap="round"/>`;
      s += `<path d="M6 12L8.4 27.6Q17 29.6 25.6 27.6L28 12Z" fill="url(#${id})" stroke="${C.line}" stroke-width="1.8" stroke-linejoin="round"/>`;
      s += `<path d="M6.8 17.4Q17 19.4 27.2 17.4M7.7 24Q17 25.8 26.3 24" fill="none" stroke="${C.line}" stroke-width="2.6"/><path d="M6.8 17.4Q17 19.4 27.2 17.4M7.7 24Q17 25.8 26.3 24" fill="none" stroke="#c3cbc6" stroke-width="1.2"/>`;
      s += `<ellipse cx="17" cy="12" rx="11" ry="3.4" fill="#e5c08a" stroke="${C.line}" stroke-width="1.6"/><ellipse cx="17" cy="12.4" rx="8.6" ry="2.2" fill="#a9d3dc"/><path d="M12.6 12q2 -1 4.4 -.8" stroke="#fff" stroke-width=".8" stroke-linecap="round"/>`;
      s += A.rivet(6.6, 12.4, 1.1) + A.rivet(27.4, 12.4, 1.1);
      return s;
    }],
    prop_crate: [34, 28, () => {
      const id = A.uid('cr');
      let s = `<defs>${A.lin(id, [[0, '#f4d29d'], [1, '#d59f63']])}</defs>`;
      // radishes peeking out
      for (const [x, y, a] of [[11, 11.4, -12], [19, 10.2, 6], [26, 11.8, 16]]) {
        s += A.leaf(x, y - 3.2, 5.4, -100 + a, { fill: C.leafMid, sw: .8 }) + A.leaf(x, y - 3.2, 4.8, -60 + a, { fill: C.leafLight, sw: .8 });
        s += A.ball(x, y, 3.6, { light: '#ffd9d2', base: '#f19a8f', dark: '#d9675f' }, { shadow: false, sw: 1.1 });
      }
      s += `<rect x="3" y="12" width="28" height="15" rx="2.6" fill="url(#${id})" stroke="${C.line}" stroke-width="1.8"/>`;
      s += `<path d="M4 19.6H30" stroke="${C.woodEdge}" stroke-width="1" opacity=".55"/><path d="M5 14H29M5 21.4H29" stroke="#fff3d6" stroke-width=".9" stroke-linecap="round" opacity=".7"/>`;
      s += `<path d="M5 25.4L29 13.6" stroke="${C.line}" stroke-width="3.2" stroke-linecap="round"/><path d="M5 25.4L29 13.6" stroke="#e2b47c" stroke-width="1.6" stroke-linecap="round"/>`;
      s += A.rivet(5.6, 14.4, .9) + A.rivet(28.4, 14.4, .9) + A.rivet(5.6, 24.6, .9) + A.rivet(28.4, 24.6, .9);
      return s;
    }],
    prop_stones: [30, 20, () => {
      const st = (x, y, rx, ry, tone) => { const id = A.uid('sn'); return `<defs>${A.rad(id, [[0, '#fbf7ee'], [.6, tone], [1, '#a99d88']], .35, .3, .8)}</defs><ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}" fill="url(#${id})" stroke="${C.line}" stroke-width="1.5"/>` + A.gloss(x - rx * .62, y - ry * .62, rx * .6, ry * .32, .75, -18); };
      return st(19.4, 12.6, 8.6, 6.2, '#d8cfbd') + st(8.6, 14.4, 6.4, 4.4, '#e2d6c0') + st(24.4, 16, 3.9, 2.8, '#d3c8b2') + A.grassTuft(13.6, 19.6, .42);
    }],
    prop_branch: [34, 20, () => {
      let s = `<path d="M3 15Q12 12 20 13Q26 13.6 31 10" fill="none" stroke="${C.line}" stroke-width="4.4" stroke-linecap="round"/><path d="M13 12.6Q15 7.4 19.6 5.6" fill="none" stroke="${C.line}" stroke-width="3.4" stroke-linecap="round"/>`;
      s += `<path d="M3 15Q12 12 20 13Q26 13.6 31 10" fill="none" stroke="#b77a47" stroke-width="2.2" stroke-linecap="round"/><path d="M13 12.6Q15 7.4 19.6 5.6" fill="none" stroke="#c48b55" stroke-width="1.4" stroke-linecap="round"/>`;
      s += `<path d="M4.6 14.2Q12 11.6 19 12.2" fill="none" stroke="#ecc28e" stroke-width=".8" stroke-linecap="round" opacity=".8"/>`;
      s += A.leaf(19.6, 5.6, 7, -30, { fill: C.leafLight, sw: .9 }) + A.leaf(19.4, 5.8, 6.4, 40, { fill: C.leafMid, sw: .9 }) + A.leaf(29, 10.6, 5.6, -70, { fill: '#f0c36d', sw: .8 });
      s += `<circle cx="3.4" cy="15" r="1.7" fill="#e9c08c" stroke="${C.line}" stroke-width="1"/>`;
      return s;
    }],
    flower_patch: [38, 26, () => {
      let s = '';
      for (const [x, y, a, l] of [[8, 25, -60, 8], [14, 25, -110, 7], [24, 25, -70, 8], [30, 25, -120, 7], [19, 25, -90, 6]]) s += A.leaf(x, y, l, a, { fill: a < -90 ? C.leafLight : C.leafMid, sw: .9 });
      const stems = [[9, 11, '#fbd3cf', 3.6], [19, 7, C.cream, 4], [29, 11, C.lilacLight, 3.6], [14, 16, C.butter, 3], [25, 17, '#fbd3cf', 3]];
      for (const [x, y] of stems) s += `<path d="M${x} 25Q${x + (19 - x) * .2} ${(25 + y) / 2} ${x} ${y + 2}" fill="none" stroke="${C.line}" stroke-width="2.2" stroke-linecap="round"/><path d="M${x} 25Q${x + (19 - x) * .2} ${(25 + y) / 2} ${x} ${y + 2}" fill="none" stroke="${C.leafMid}" stroke-width="1" stroke-linecap="round"/>`;
      for (const [x, y, c, r] of stems) s += A.flower(x, y, r, { petal: c, sw: .65 });
      s += A.dot(5, 18, 1.2, C.butter) + A.dot(33.4, 19, 1, '#fff');
      return s;
    }],
    grass_tuft: [26, 18, () => {
      const blade = (x, h, lean, col, w = 2.4) => `<path d="M${r2(x - w)} 17.4Q${r2(x + lean * .3)} ${r2(17.4 - h * .6)} ${r2(x + lean)} ${r2(17.4 - h)}Q${r2(x + lean * .25 + .9)} ${r2(17.4 - h * .45)} ${r2(x + w)} 17.4Z" fill="${col}" stroke="${C.leafDark}" stroke-width="1.1" stroke-linejoin="round"/>`;
      return blade(6, 9, -4, C.leafMid) + blade(20, 10, 4, C.leafMid) + blade(10, 13.6, -1.6, '#b5da84') + blade(16, 15, 1.4, C.leafLight) + blade(13, 11, .2, '#c7e59c', 2) +
        `<path d="M14.6 13Q15.6 8 16.6 4" fill="none" stroke="#fff" stroke-width=".8" stroke-linecap="round" opacity=".6"/>`;
    }],
  };
  function prop(name) { const p = PROPS[name]; return p[2](); }

  // ------------------------------------------------------------------ HUD skins
  // Everything stays within 4 px of the control rect: the shaped window only keeps rect.grow(4).
  const CHIP = { w: 64, h: 25, pad: [3, 4, 3, 4], corner: [16, 12, 14, 12], content: [10, 3, 10, 3] };
  const CHIP_TONES = {
    leaf: {
      normal: { g: ['#fffefa', '#fdf6e6', '#f6e8cc'], edge: '#c9a578', lip: '#d8bb92' },
      hover: { g: ['#fbfef2', '#f0f7df', '#dfecc4'], edge: '#93b46a', lip: '#a8c97f' },
      pressed: { g: ['#f7f0e0', '#f3e7cf', '#efe0c4'], edge: '#c9a578', lip: '#d8bb92' },
    },
    rose: {
      normal: { g: ['#fffcfa', '#fff1ed', '#fbe0da'], edge: '#d9a092', lip: '#e9bdb2' },
      hover: { g: ['#ffffff', '#fff5f2', '#fde7e2'], edge: '#cf8576', lip: '#e2a99c' },
      pressed: { g: ['#fbefec', '#f9e5e0', '#f5dad3'], edge: '#d9a092', lip: '#e9bdb2' },
    },
  };
  function chip(kind = 'leaf', state = 'normal') {
    const { w, h, pad } = CHIP, [pl, pt] = pad, t = CHIP_TONES[kind][state], gid = A.uid('cg'), bl = A.uid('cb');
    const pressed = state === 'pressed', dy = pressed ? 1.5 : 0, r = h / 2;
    let s = `<defs>${A.lin(gid, [[0, t.g[0]], [.5, t.g[1]], [1, t.g[2]]])}<filter id="${bl}" x="-10%" y="-30%" width="120%" height="160%"><feGaussianBlur stdDeviation=".8"/></filter></defs>`;
    s += `<path d="${A.rr(pl + .5, pt + 2.6, w - 1, h, r)}" fill="${C.ink}" opacity="${pressed ? .08 : .14}" filter="url(#${bl})"/>`;
    s += `<path d="${A.rr(pl, pt + 2.2, w, h, r)}" fill="${t.lip}"/>`;
    s += `<path d="${A.rr(pl + .75, pt + .75 + dy, w - 1.5, h - 1.5, r - .75)}" fill="url(#${gid})" stroke="${t.edge}" stroke-width="1.5"/>`;
    if (pressed) s += `<path d="M${pl + 6} ${pt + 3.2 + dy}H${pl + w - 6}" stroke="${C.ink}" stroke-width="1.6" stroke-linecap="round" opacity=".07"/>`;
    else s += `<path d="${A.rr(pl + 7, pt + 2.4, w - 14, 3.6, 1.8)}" fill="#fff" opacity=".6"/>`;
    s += `<path d="${A.rr(pl + 2, pt + 2 + dy, w - 4, h - 4, r - 2)}" fill="none" stroke="#fff" stroke-width=".9" opacity=".75"/>`;
    // tab: a tiny sprout (production) or heart (visitor) pinned on the top-left corner
    if (kind === 'leaf') {
      s += A.leaf(pl + 8.6, pt + 2.8 + dy, 4.8, -132, { fill: state === 'hover' ? '#c3e39b' : C.leafLight, sw: .9, vein: false }) + A.leaf(pl + 8.6, pt + 2.8 + dy, 5.2, -58, { fill: state === 'hover' ? '#a5d07a' : C.leafMid, sw: .9, vein: false });
      s += `<circle cx="${pl + 8.6}" cy="${pt + 3 + dy}" r="1.2" fill="${C.leafDark}"/>`;
    } else {
      s += A.heart(pl + 9, pt + 1.4 + dy, 6.6, state === 'hover' ? '#f4a59a' : C.blush, { stroke: C.radishDark, sw: .9 });
    }
    if (state === 'hover') s += A.sparkle(pl + w - 6.4, pt + 3.4, 2.6, C.butter, { stroke: '#b98a2c', sw: .6 });
    return s;
  }
  const RBTN = { d: 34, pad: [3, 3, 3, 5] };
  function roundButton(state = 'normal') {
    const { d, pad } = RBTN, [pl, pt] = pad, cx = pl + d / 2, cy = pt + d / 2, R = d / 2;
    const tone = { normal: [['#fffefb', '#fbf2e2', '#f3e5cc'], '#cfae84', '#cfae84'], hover: [['#ffffff', '#fff6e6', '#f8ecd6'], '#b07443', '#c79c6c'], pressed: [['#f8efe0', '#f5ead6', '#f3e5cc'], '#cfae84', '#cfae84'] }[state];
    const gid = A.uid('rbg'), bl = A.uid('rbb'), clip = A.uid('rbc');
    const pressed = state === 'pressed', dy = pressed ? 2 : 0;
    let s = `<defs>${A.lin(gid, [[0, tone[0][0]], [.55, tone[0][1]], [1, tone[0][2]]])}<filter id="${bl}" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation=".8"/></filter><clipPath id="${clip}"><circle cx="${cx}" cy="${cy + dy}" r="${R - 1}"/></clipPath></defs>`;
    s += `<circle cx="${cx + .3}" cy="${cy + 3.4}" r="${R - .4}" fill="${C.ink}" opacity="${pressed ? .08 : .14}" filter="url(#${bl})"/>`;
    s += `<circle cx="${cx}" cy="${cy + (pressed ? 1 : 3)}" r="${R}" fill="${tone[2]}"/>`;
    if (state === 'hover') s += `<circle cx="${cx}" cy="${cy + .6}" r="${R + .9}" fill="none" stroke="${C.butter}" stroke-width="1.7" opacity=".95"/>`;
    s += `<circle cx="${cx}" cy="${cy + dy}" r="${R - 1}" fill="url(#${gid})" stroke="${tone[1]}" stroke-width="2"/>`;
    s += `<g clip-path="url(#${clip})"><circle cx="${cx}" cy="${cy + dy - 3}" r="${R}" fill="none" stroke="#d6ba92" stroke-width="3" opacity="${pressed ? 0 : .35}"/>${pressed ? `<circle cx="${cx}" cy="${cy + dy + 2.4}" r="${R}" fill="none" stroke="${C.ink}" stroke-width="3" opacity=".08"/>` : ''}</g>`;
    s += `<circle cx="${cx}" cy="${cy + dy}" r="${R - 3.2}" fill="none" stroke="#fff" stroke-width=".9" opacity=".7"/>`;
    s += `<ellipse cx="${cx - 7}" cy="${cy + dy - 9}" rx="5.8" ry="3.2" transform="rotate(-28 ${cx - 7} ${cy + dy - 9})" fill="#fff" opacity="${pressed ? .4 : .7}"/>` + A.dot(cx + 1.6, cy + dy - 12, 1.1, '#fff', .9);
    // courtyard accent: two little leaves on the upper-right rim
    s += A.leaf(cx + 10.8, cy + dy - 12.2, 5.8, -40, { fill: state === 'hover' ? '#c3e39b' : C.leafLight, sw: .85, vein: false }) + A.leaf(cx + 10.8, cy + dy - 12.2, 5.2, 18, { fill: C.leafMid, sw: .85, vein: false });
    return s;
  }

  // ------------------------------------------------------------------ manifest (Node only)
  // node src/games/garden.js manifest 07-art/garden   (reads png/manifest.raw.json from render.js)
  function buildManifest(dir) {
    const fs = require('fs'), path = require('path');
    const rawFile = path.join(dir, 'png', 'manifest.raw.json');
    const raw = JSON.parse(fs.readFileSync(rawFile, 'utf8'));
    const nums = v => v ? String(v).split(',').map(Number) : null;
    const xy = v => { const a = nums(v); return a && { x: a[0], y: a[1] }; };
    const ltrb = v => { const a = nums(v); return a && { left: a[0], top: a[1], right: a[2], bottom: a[3] }; };
    const uses = v => v && v.split(';').map(u => u.trim()).filter(Boolean).map(u => {
      const m = u.match(/^(-?[\d.]+),(-?[\d.]+) w([\d.]+)( flip)?$/);
      return m ? { foot: { x: +m[1], y: +m[2] }, width: +m[3], flip: !!m[4] } : { note: u };
    });
    const out = {
      about: '萝卜小院（挂机小院窗口 480×300）场景美术。文件在 png/@1x、@2x（UI 皮肤另有 @3x）。下列坐标与边距均为 @1x 逻辑像素。',
      canvas: { w: CANVAS[0], h: CANVAS[1] },
      geometry: 's6_garden_scene.gd：smooth_outline(anchors(), 7)、_offset_outline(15, .988) 土坡、_offset_outline(22, .982) 投影、smooth_open_path() 小路、PATH_HALF 半宽；窗口形状 = convex_hull(轮廓 + 24px 投影 + 6 个补点) 并上 REGIONS。',
      godot: {
        scene: '整岛底图与覆盖层：在 GardenScene._draw() 里 draw_texture_rect(tex, Rect2(place, size), false)。',
        sprite: '精灵：TextureRect，position = place，size = size_1x，expand_mode = EXPAND_IGNORE_SIZE。',
        prop: '道具：沿用 prop(alias, foot, width)，图片底边中点就是脚点，高度 = width × aspect。',
        ui: 'UI 皮肤：StyleBoxTexture，texture_margin = slice，expand_margin = pad，content_margin = content；无 slice 的整张拉伸。',
      },
      items: {},
    };
    for (const [name, m] of Object.entries(raw)) {
      const it = { file: `${name}.png`, kind: m.kind, size_1x: { w: m.w, h: m.h }, scales: m.kind === 'ui' ? [1, 2, 3] : [1, 2] };
      if (m.place) it.place = m.place.includes('PLOT') ? m.place : xy(m.place);
      if (m.foot) it.foot = xy(m.foot);
      if (m.kind === 'prop') it.aspect = Math.round(m.h / m.w * 1000) / 1000;
      if (m.uses) it.uses = uses(m.uses);
      if (m.label) { const a = nums(m.label); it.label_rect = { x: a[0], y: a[1], w: a[2], h: a[3] }; }
      if (m.hooks) it.charm_hooks = m.hooks.split(' ').map(p => xy(p));
      if (name === 'plot_bed') it.crop_foot = { x: 56, y: 37 };
      if (m.kind === 'ui') {
        const v = nums(m.visible);
        Object.assign(it, { visible_1x: { w: v[0], h: v[1] }, pad: ltrb(m.pad), slice: ltrb(m.slice), content: ltrb(m.content), stretch: m.stretch || 'fixed' });
      }
      if (m.alias) it.alias = m.alias;
      if (m.replaces) it.replaces = m.replaces;
      it.note = m.note;
      out.items[name] = it;
    }
    fs.writeFileSync(path.join(dir, 'manifest.json'), JSON.stringify(out, null, 2));
    fs.unlinkSync(rawFile);
    return Object.keys(out.items).length;
  }

  const api = { geo, GROUND, island, islandPathOnly, rng, sign, SIGN_SPRITE, CHARM_HOOKS, radishBuddy, plotBed, plotRipeGlow, plotHover, cushion, BED, PROPS, prop, foliage, LEAVES, chip, CHIP, roundButton, RBTN, buildManifest };
  if (typeof module !== 'undefined' && module.exports) {
    module.exports = api;
    if (require.main === module && process.argv[2] === 'manifest') console.log('items', buildManifest(process.argv[3]));
  } else root.Garden = api;
})(typeof window !== 'undefined' ? window : globalThis);
