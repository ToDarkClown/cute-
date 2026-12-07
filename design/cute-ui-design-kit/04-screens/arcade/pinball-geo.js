// 花园弹珠台 geometry, copied verbatim from game/scripts/garden_guard/s5_pinball_layout.gd
// and the cabinet rects from s5_pinball_cabinet.gd. Logical canvas 480×400.
// Used by pinball.html, pinball-layers.html and ../../05-asset-specs/pinball-layout-guide.*
// The art must be painted around these numbers; none of them may move.
(function (root) {
  const L = {
    RADIUS: 5.8,
    SHOOTER: [359, 322],
    PIVOTS: [[157, 306], [289, 306]],
    FLIPPER_LENGTH: 55.0,
    FLIPPER_RADIUS: 6.0,
    REST: 0.32,
    RAISED: -0.54,
    FLOWERS: [[184, 139], [263, 145], [222, 191]],
    FLOWER_RADIUS: 15,
    SEEDS: [[121, 110], [156, 101], [293, 101], [325, 123]],
    CROPS: [[196, 77], [222, 73], [248, 77]],
    WIND: [222, 118],
    WATER: [135, 157],
    CAVE: [290, 205],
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
    SLINGS: [
      [[121, 222], [154, 271], [115, 252], [121, 222]],
      [[323, 225], [292, 271], [330, 252], [323, 225]],
    ],
  };
  const CAB = {
    BACKGLASS: [9, 4, 462, 44], NAME_PLATE: [11, 7, 166, 36], SCORE_WINDOW: [184, 6, 142, 38],
    BALLS_WINDOW: [332, 7, 66, 36], MULT_WINDOW: [406, 7, 64, 36],
    BED: [82, 44, 302, 308], FIELD: [94, 55, 284, 289], CROP_SHELF: [169, 59, 104, 29], LANE: [345, 98, 27, 250],
    LEFT_PANEL: [9, 56, 70, 290], RIGHT_PANEL: [386, 56, 86, 290],
    DECK: [4, 352, 472, 44], DECK_TRAY: [8, 355, 464, 33], KEY_TRAY: [306, 356, 132, 31], GRIP_PAD: [442, 358, 26, 26],
    CLICK: [90, 54, 300, 294],
  };

  // static func tip(side, angle): direction = from_angle(angle); x mirrored for the right flipper.
  function tip(side, angle) {
    const dx = Math.cos(angle) * (side === 0 ? 1 : -1), dy = Math.sin(angle);
    const p = L.PIVOTS[side];
    return [p[0] + dx * L.FLIPPER_LENGTH, p[1] + dy * L.FLIPPER_LENGTH];
  }
  // static func launch_point(t, power)
  function launchPoint(t, power) {
    if (t <= 0.74) { const k = t / 0.74; return [359, 322 + (106 - 322) * k]; }
    const bend = (t - 0.74) / 0.26;
    return [359 - 43 * bend * bend, 106 - 7 * Math.sin(Math.PI * bend) + (power - 0.6) * 19 * bend];
  }

  const f = n => +n.toFixed(2);
  const pts = a => a.map(p => f(p[0]) + ',' + f(p[1])).join(' ');
  const pathOf = a => 'M' + a.map(p => f(p[0]) + ' ' + f(p[1])).join('L');
  const INK = '#6e4527';

  // Capsule outline between pivot and tip with radius r (matches the collision capsule).
  function capsule(a, b, r) {
    const ang = Math.atan2(b[1] - a[1], b[0] - a[0]), nx = -Math.sin(ang) * r, ny = Math.cos(ang) * r;
    return `M${f(a[0] + nx)} ${f(a[1] + ny)}L${f(b[0] + nx)} ${f(b[1] + ny)}A${r} ${r} 0 0 0 ${f(b[0] - nx)} ${f(b[1] - ny)}L${f(a[0] - nx)} ${f(a[1] - ny)}A${r} ${r} 0 0 0 ${f(a[0] + nx)} ${f(a[1] + ny)}Z`;
  }

  // ---------- painted art (mockup of the target look) ----------
  function defs() {
    return `<defs>
      <filter id="pb-paint" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency=".045" numOctaves="2" seed="4"/><feDisplacementMap in="SourceGraphic" scale="3.2"/></filter>
      <filter id="pb-grain"><feTurbulence type="fractalNoise" baseFrequency=".9" numOctaves="2" seed="9"/><feColorMatrix values="0 0 0 0 .3  0 0 0 0 .22  0 0 0 0 .1  0 0 0 .55 -.12"/><feComposite in2="SourceGraphic" operator="in"/></filter>
      <filter id="pb-soft"><feGaussianBlur stdDeviation="1.6"/></filter>
      <filter id="pb-glow" x="-80%" y="-80%" width="260%" height="260%"><feGaussianBlur stdDeviation="3"/></filter>
      <linearGradient id="pb-lawn" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#c3d998"/><stop offset=".55" stop-color="#b2cd86"/><stop offset="1" stop-color="#a2c077"/></linearGradient>
      <linearGradient id="pb-hedge" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#86a560"/><stop offset="1" stop-color="#6a8a4b"/></linearGradient>
      <radialGradient id="pb-bed" cx=".45" cy=".4" r=".7"><stop offset="0" stop-color="#d7ab78"/><stop offset=".7" stop-color="#c2915c"/><stop offset="1" stop-color="#a87a49"/></radialGradient>
      <linearGradient id="pb-lane" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#b98a58"/><stop offset=".5" stop-color="#e1bb86"/><stop offset="1" stop-color="#b98a58"/></linearGradient>
      <linearGradient id="pb-carrot" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f4b27e"/><stop offset=".55" stop-color="#e48a58"/><stop offset="1" stop-color="#c96a3d"/></linearGradient>
      <radialGradient id="pb-ball" cx=".35" cy=".3" r=".75"><stop offset="0" stop-color="#ffffff"/><stop offset=".45" stop-color="#e4ecec"/><stop offset="1" stop-color="#8d9fa3"/></radialGradient>
      <radialGradient id="pb-lit" cx=".5" cy=".45" r=".6"><stop offset="0" stop-color="#fff6c9"/><stop offset=".6" stop-color="#ffd36d"/><stop offset="1" stop-color="#d9a73e"/></radialGradient>
      <radialGradient id="pb-unlit" cx=".45" cy=".35" r=".7"><stop offset="0" stop-color="#fffaf0"/><stop offset="1" stop-color="#e3d2b2"/></radialGradient>
      <radialGradient id="pb-cave" cx=".5" cy=".6" r=".6"><stop offset="0" stop-color="#2c1d14"/><stop offset=".7" stop-color="#4d3424"/><stop offset="1" stop-color="#6e4b33"/></radialGradient>
      <linearGradient id="pb-plank" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f0cf9c"/><stop offset="1" stop-color="#c99563"/></linearGradient>
      <linearGradient id="pb-sling" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#e8c08a"/><stop offset="1" stop-color="#c98a52"/></linearGradient>
      <clipPath id="pb-field"><rect x="94" y="55" width="284" height="289" rx="10"/></clipPath>
    </defs>`;
  }

  // Background bake: everything that never moves (P-PIN-01).
  function background() {
    const lawn = [...L.WALLS[0].slice(0, 7), [343, 110], [343, 250], [289, 306], [157, 306]];
    const laneArea = [[343, 110], [344, 79], [359, 102], [374, 92], [374, 344], [343, 344]];
    let s = '';
    s += `<rect x="94" y="55" width="284" height="289" fill="url(#pb-hedge)"/>`;
    // hedge texture: leafy dabs
    let seed = 7; const rnd = () => (seed = (seed * 9301 + 49297) % 233280) / 233280;
    for (let i = 0; i < 140; i++) {
      const x = 94 + rnd() * 284, y = 55 + rnd() * 289, r = 2 + rnd() * 3.5;
      s += `<ellipse cx="${f(x)}" cy="${f(y)}" rx="${f(r)}" ry="${f(r * .7)}" fill="${rnd() > .5 ? '#9ab874' : '#5f7d43'}" opacity=".5" transform="rotate(${f(rnd() * 180)} ${f(x)} ${f(y)})"/>`;
    }
    // little blossoms in the hedge
    for (let i = 0; i < 26; i++) {
      const x = 94 + rnd() * 284, y = 55 + rnd() * 289;
      s += `<circle cx="${f(x)}" cy="${f(y)}" r="1.3" fill="${['#fff3d6', '#f4c3b6', '#ffe08a'][i % 3]}"/>`;
    }
    // lawn (playable area) with painted edge
    s += `<polygon points="${pts(lawn)}" fill="url(#pb-lawn)" filter="url(#pb-paint)"/>`;
    s += `<polygon points="${pts(lawn)}" fill="#000" filter="url(#pb-grain)" opacity=".35"/>`;
    // mown stripes
    for (let y = 70; y < 300; y += 18) s += `<path d="M100 ${y}h245" stroke="#fff" stroke-width="7" opacity=".07"/>`;
    // round flower bed around the bumpers
    s += `<ellipse cx="223" cy="165" rx="70" ry="52" fill="url(#pb-bed)" filter="url(#pb-paint)"/>`;
    s += `<ellipse cx="223" cy="165" rx="70" ry="52" fill="none" stroke="#efe2c8" stroke-width="5" stroke-dasharray="7 4" opacity=".95" filter="url(#pb-paint)"/>`;
    for (let i = -2; i <= 2; i++) s += `<path d="M${170 + i * 4} ${150 + i * 9}q53 -10 106 0" stroke="#a5763f" stroke-width="2" fill="none" opacity=".35"/>`;
    // stream from the water wheel to the left inlane
    s += `<path d="M135 170c-8 18 -22 26 -24 46" stroke="#8fc3cf" stroke-width="7" fill="none" stroke-linecap="round" opacity=".85" filter="url(#pb-paint)"/>`;
    s += `<ellipse cx="128" cy="160" rx="18" ry="11" fill="#9fcfd8" filter="url(#pb-paint)"/>`;
    s += `<ellipse cx="124" cy="157" rx="9" ry="3.5" fill="#fff" opacity=".5"/>`;
    // hillside around the cave
    s += `<path d="M262 222c4 -26 18 -40 34 -40 14 0 26 12 28 30z" fill="#93b06a" filter="url(#pb-paint)"/>`;
    // stepping-stone path from the drain to the bed
    [[223, 290, 7], [214, 272, 6], [226, 256, 6.5], [218, 238, 6], [224, 222, 5.5]].forEach(([x, y, r]) => {
      s += `<ellipse cx="${x}" cy="${y}" rx="${r}" ry="${r * .7}" fill="#efe2c8" stroke="#cdb48b" stroke-width="1"/>`;
    });
    // apron below the flippers
    s += `<path d="M101 250L157 306L289 306L343 250L343 344L94 344L94 250Z" fill="#b8874f" opacity=".0"/>`;
    s += `<path d="M120 318c30 10 50 26 57 29L268 347c10 -6 30 -20 52 -28L330 344L112 344Z" fill="#a9794a" filter="url(#pb-paint)"/>`;
    s += `<path d="M177 347L268 347L262 336C240 328 206 328 184 336Z" fill="#7a5233"/>`;
    // vegetable rows outside the inlanes
    for (const [x0, y0, dir] of [[104, 286, 1], [338, 286, -1]]) {
      for (let i = 0; i < 3; i++) {
        const x = x0 + dir * (4 + i * 9), y = y0 + 16 + i * 10;
        s += `<ellipse cx="${x}" cy="${y}" rx="4" ry="2.4" fill="#8a5d36"/><path d="M${x} ${y - 1}l-2 -5M${x} ${y - 1}l2 -5" stroke="#6f9a4c" stroke-width="1.6" stroke-linecap="round"/>`;
      }
    }
    // shooter lane channel
    s += `<polygon points="${pts(laneArea)}" fill="url(#pb-lane)"/>`;
    for (let y = 120; y < 340; y += 12) s += `<path d="M345 ${y}h27" stroke="#9c6d40" stroke-width=".8" opacity=".5"/>`;
    // lane arrow inserts (decor)
    [[359, 250], [359, 230], [359, 210]].forEach(([x, y], i) => {
      s += `<path d="M${x - 5} ${y + 4}L${x} ${y - 4}L${x + 5} ${y + 4}Z" fill="${i === 0 ? '#ffd36d' : '#f3e6cd'}" stroke="${INK}" stroke-width=".8" opacity=".9"/>`;
    });
    // walls as wooden fences with a cream top highlight
    for (const w of L.WALLS) {
      s += `<path d="${pathOf(w)}" stroke="${INK}" stroke-width="4.2" fill="none" stroke-linecap="round" stroke-linejoin="round"/>`;
      s += `<path d="${pathOf(w)}" stroke="#e8c08a" stroke-width="1.6" fill="none" stroke-linecap="round" stroke-linejoin="round"/>`;
    }
    // crop shelf
    s += `<rect x="169" y="59" width="104" height="29" rx="6" fill="#c99563" stroke="${INK}" stroke-width="1.4"/>`;
    s += `<rect x="172" y="80" width="98" height="5" rx="2" fill="#a26f42"/>`;
    return `<g clip-path="url(#pb-field)">${s}</g>`;
  }

  function flower(cx, cy, petal, inner) {
    let s = `<circle cx="${cx}" cy="${cy}" r="15" fill="#fffaf0" stroke="${INK}" stroke-width="1.3"/>`;
    for (let i = 0; i < 6; i++) {
      const a = i * 60;
      s += `<ellipse cx="${cx}" cy="${cy - 7.5}" rx="5.2" ry="7" fill="${petal}" stroke="${INK}" stroke-width="1" transform="rotate(${a} ${cx} ${cy})"/>`;
    }
    s += `<circle cx="${cx}" cy="${cy}" r="5.2" fill="${inner}" stroke="${INK}" stroke-width="1"/><circle cx="${cx - 1.5}" cy="${cy - 1.7}" r="1.6" fill="#fff" opacity=".8"/>`;
    return s;
  }
  function radish(x, y, down) {
    if (down) return `<ellipse cx="${x}" cy="${y + 5}" rx="7" ry="2.5" fill="#8a5d36"/>`;
    return `<path d="M${x} ${y - 4}l-4 -7M${x} ${y - 4}l0 -8M${x} ${y - 4}l4 -7" stroke="#6f9a4c" stroke-width="2.4" stroke-linecap="round"/>
      <path d="M${x - 6} ${y - 2}c0 -4 12 -4 12 0c0 6 -4 10 -6 12c-2 -2 -6 -6 -6 -12z" fill="#e58a7f" stroke="${INK}" stroke-width="1.1"/>
      <path d="M${x - 3} ${y}c1 -1.5 2.5 -2 4 -2" stroke="#fff" stroke-width="1" opacity=".7" fill="none"/>`;
  }

  // Sprites that move or light up (separate textures in the game).
  function sprites(state = {}) {
    const lit = state.lit || [true, true, false, false];
    let s = '';
    // seed lamps
    L.SEEDS.forEach(([x, y], i) => {
      if (lit[i]) s += `<circle cx="${x}" cy="${y}" r="10" fill="#ffd36d" opacity=".55" filter="url(#pb-glow)"/>`;
      s += `<circle cx="${x}" cy="${y}" r="6.5" fill="url(#${lit[i] ? 'pb-lit' : 'pb-unlit'})" stroke="${INK}" stroke-width="1.1"/>`;
      s += `<path d="M${x} ${y - 3.3}c2 1.5 2.6 3.2 2.6 4.4a2.6 2.6 0 0 1-5.2 0c0-1.2.6-2.9 2.6-4.4z" fill="${lit[i] ? '#b7792e' : '#cdb48b'}"/>`;
    });
    // crop drop targets
    L.CROPS.forEach(([x, y], i) => { s += radish(x, y, (state.cropsDown || 0) > i); });
    // water wheel
    {
      const [x, y] = L.WATER;
      s += `<circle cx="${x}" cy="${y}" r="12" fill="#d9b382" stroke="${INK}" stroke-width="1.3"/>`;
      for (let i = 0; i < 8; i++) s += `<rect x="${x - 1.6}" y="${y - 13.5}" width="3.2" height="6" rx="1" fill="#a96d3e" stroke="${INK}" stroke-width=".7" transform="rotate(${i * 45 + 10} ${x} ${y})"/>`;
      s += `<circle cx="${x}" cy="${y}" r="7" fill="none" stroke="#a96d3e" stroke-width="1.4"/><circle cx="${x}" cy="${y}" r="2.4" fill="#c9a24a" stroke="${INK}" stroke-width=".8"/>`;
    }
    // windmill
    {
      const [x, y] = L.WIND;
      s += `<ellipse cx="${x + 2}" cy="${y + 3}" rx="15" ry="7" fill="#4f6b39" opacity=".22" filter="url(#pb-soft)"/>`;
      for (let i = 0; i < 4; i++) s += `<path d="M${x} ${y}L${x - 3.5} ${y - 15}Q${x} ${y - 17.5} ${x + 3.5} ${y - 15}Z" fill="#fffaf0" stroke="${INK}" stroke-width="1" transform="rotate(${i * 90 + 20} ${x} ${y})"/>`;
      for (let i = 0; i < 4; i++) s += `<path d="M${x} ${y - 4}L${x} ${y - 13}" stroke="#d98b62" stroke-width="1.2" transform="rotate(${i * 90 + 20} ${x} ${y})"/>`;
      s += `<circle cx="${x}" cy="${y}" r="3" fill="#c2704a" stroke="${INK}" stroke-width="1"/>`;
    }
    // cave
    {
      const [x, y] = L.CAVE;
      s += `<ellipse cx="${x}" cy="${y + 1}" rx="12.5" ry="9.5" fill="url(#pb-cave)" stroke="${INK}" stroke-width="1.2"/>`;
      [[-12, -2], [-9, -8], [-3, -11], [4, -11], [10, -7], [13, -1]].forEach(([dx, dy], i) => {
        s += `<ellipse cx="${x + dx}" cy="${y + dy}" rx="${i % 2 ? 3.6 : 3.1}" ry="2.7" fill="#d8c8a8" stroke="${INK}" stroke-width=".9"/>`;
      });
      s += `<circle cx="${x - 3}" cy="${y + 2}" r="1.1" fill="#ffd36d"/><circle cx="${x + 2.5}" cy="${y + 2}" r="1.1" fill="#ffd36d"/>`;
    }
    // flower bumpers: 杏桃花 / 紫藤花 / 金盏花
    const fl = [['#f4b9a3', '#f6dfa0'], ['#c3abe0', '#f7e4a8'], ['#f5c552', '#e0873f']];
    L.FLOWERS.forEach(([x, y], i) => {
      if (state.hit === i) s += `<circle cx="${x}" cy="${y}" r="21" fill="#fff6c9" opacity=".7" filter="url(#pb-glow)"/>`;
      s += flower(x, y, fl[i][0], fl[i][1]);
    });
    // slingshots: leaf pads with a cream rubber edge on the inner side
    L.SLINGS.forEach(tri => {
      s += `<polygon points="${pts(tri.slice(0, 3))}" fill="rgba(60,40,25,.3)" transform="translate(1.5 2.5)" filter="url(#pb-soft)"/>`;
      s += `<polygon points="${pts(tri.slice(0, 3))}" fill="url(#pb-sling)" stroke="${INK}" stroke-width="1.4" stroke-linejoin="round"/>`;
      s += `<path d="${pathOf([tri[0], tri[1]])}" stroke="#93b46a" stroke-width="3.6" stroke-linecap="round"/><path d="${pathOf([tri[0], tri[1]])}" stroke="#d7e8b8" stroke-width="1.2" stroke-linecap="round"/>`;
      const c = [(tri[0][0] + tri[1][0] + tri[2][0]) / 3, (tri[0][1] + tri[1][1] + tri[2][1]) / 3];
      s += `<path d="M${f(c[0])} ${f(c[1] + 6)}L${f(c[0])} ${f(c[1] - 8)}" stroke="#9c6d40" stroke-width="1" opacity=".8"/>`;
    });
    // bridge ramp (elevated, drawn over the floor pieces)
    s += `<path d="${pathOf(L.BRIDGE)}" stroke="rgba(77,50,30,.25)" stroke-width="14" fill="none" stroke-linecap="round" stroke-linejoin="round" transform="translate(2 3)" filter="url(#pb-soft)"/>`;
    s += `<path d="${pathOf(L.BRIDGE)}" stroke="${INK}" stroke-width="13" fill="none" stroke-linecap="round" stroke-linejoin="round"/>`;
    s += `<path d="${pathOf(L.BRIDGE)}" stroke="url(#pb-plank)" stroke-width="10.4" fill="none" stroke-linecap="round" stroke-linejoin="round"/>`;
    s += `<path d="${pathOf(L.BRIDGE)}" stroke="#9c6d40" stroke-width="10.4" fill="none" stroke-dasharray="1 5" opacity=".55"/>`;
    s += `<path d="${pathOf(L.BRIDGE)}" stroke="#fff3da" stroke-width="1.2" fill="none" opacity=".7" transform="translate(-1.5 -2)"/>`;
    // flippers (carrot paddles), at rest or raised
    [0, 1].forEach(side => {
      const up = (state.raised || [false, false])[side];
      const a = L.PIVOTS[side], b = tip(side, up ? L.RAISED : L.REST);
      s += `<path d="${capsule(a, b, L.FLIPPER_RADIUS)}" fill="url(#pb-carrot)" stroke="${INK}" stroke-width="1.4"/>`;
      s += `<path d="${capsule(a, [a[0] + (b[0] - a[0]) * .82, a[1] + (b[1] - a[1]) * .82], 1.4)}" fill="#fff" opacity=".35" transform="translate(0 -2.2)"/>`;
      s += `<path d="M${a[0]} ${a[1]}l-6 -7M${a[0]} ${a[1]}l0 -9M${a[0]} ${a[1]}l6 -7" stroke="#6f9a4c" stroke-width="2.6" stroke-linecap="round"/>`;
      s += `<circle cx="${a[0]}" cy="${a[1]}" r="2.8" fill="#c9a24a" stroke="${INK}" stroke-width="1"/>`;
    });
    // plunger
    {
      const [x, y] = L.SHOOTER;
      s += `<path d="M${x - 5} ${y + 8}l10 3l-10 3l10 3l-10 3" stroke="#8d9fa3" stroke-width="1.6" fill="none"/>`;
      s += `<rect x="${x - 8}" y="${y + 4}" width="16" height="5" rx="2" fill="#c2704a" stroke="${INK}" stroke-width="1"/>`;
    }
    // ball(s)
    for (const [x, y] of (state.balls || [])) {
      s += `<circle cx="${x + 1.5}" cy="${y + 2.5}" r="${L.RADIUS}" fill="rgba(60,40,25,.28)" filter="url(#pb-soft)"/>`;
      s += `<circle cx="${x}" cy="${y}" r="${L.RADIUS}" fill="url(#pb-ball)" stroke="#6b5038" stroke-width="1"/>`;
      s += `<circle cx="${x - 2}" cy="${y - 2.2}" r="1.6" fill="#fff"/>`;
    }
    return `<g clip-path="url(#pb-field)">${s}</g>`;
  }

  // Anchor marks for the sprite layer: art id + the point each texture is centred on.
  function anchors() {
    const items = [];
    L.FLOWERS.forEach((p, i) => items.push([p, 'P-PIN-0' + (3 + i)]));
    L.SEEDS.forEach((p, i) => items.push([p, i ? '' : 'P-PIN-06 ×4']));
    L.CROPS.forEach((p, i) => items.push([p, i === 1 ? 'P-PIN-07 ×3' : '']));
    items.push([L.WIND, 'P-PIN-08'], [L.WATER, 'P-PIN-09'], [L.CAVE, 'P-PIN-10'], [L.BRIDGE[6], 'P-PIN-11'],
      [L.PIVOTS[0], 'P-PIN-13 L'], [L.PIVOTS[1], 'P-PIN-13 R'], [L.SHOOTER, 'P-PIN-15'], [[252, 238], 'P-PIN-14']);
    L.SLINGS.forEach((t, i) => items.push([[f((t[0][0] + t[1][0] + t[2][0]) / 3), f((t[0][1] + t[1][1] + t[2][1]) / 3)], 'P-PIN-12 ' + (i ? 'R' : 'L')]));
    return items.map(([[x, y], id]) =>
      `<path d="M${x - 4} ${y}h8M${x} ${y - 4}v8" stroke="#d0573f" stroke-width=".9"/>` +
      (id ? `<text x="${x + 4}" y="${y - 4}" font-size="7" font-weight="700" fill="#d0573f" paint-order="stroke" stroke="#fff" stroke-width="2.4" font-family="Noto Sans SC, sans-serif">${id}</text>` : '')).join('');
  }

  // ---------- layout guide (collision only, labelled) ----------
  function guide() {
    const C = { wall: '#b4553c', sling: '#c2704a', flip: '#4f6b39', bump: '#5d8792', light: '#8f6c22', path: '#7a5ea8', cab: '#8b7457' };
    const lbl = (x, y, t, c, anchor = 'start') => `<text x="${x}" y="${y}" fill="${c}" font-size="6.2" font-weight="700" text-anchor="${anchor}" paint-order="stroke" stroke="#fffdf7" stroke-width="2.2">${t}</text>`;
    let s = `<rect width="480" height="400" fill="#fffdf7"/>`;
    for (let x = 0; x <= 480; x += 10) s += `<path d="M${x} 0V400" stroke="${x % 50 ? '#f1e7d4' : '#e0cbaa'}" stroke-width="${x % 50 ? .3 : .6}"/>`;
    for (let y = 0; y <= 400; y += 10) s += `<path d="M0 ${y}H480" stroke="${y % 50 ? '#f1e7d4' : '#e0cbaa'}" stroke-width="${y % 50 ? .3 : .6}"/>`;
    for (let x = 0; x <= 480; x += 50) s += `<text x="${x + 1}" y="7" font-size="5" fill="#b39f84">${x}</text>`;
    for (let y = 50; y <= 400; y += 50) s += `<text x="1" y="${y - 1}" font-size="5" fill="#b39f84">${y}</text>`;
    // cabinet rects
    for (const [k, r] of Object.entries(CAB)) {
      if (k === 'CLICK') continue;
      s += `<rect x="${r[0]}" y="${r[1]}" width="${r[2]}" height="${r[3]}" fill="none" stroke="${C.cab}" stroke-width=".6" stroke-dasharray="2 1.5"/>`;
    }
    const cabLabels = { BACKGLASS: [12, 51], NAME_PLATE: [14, 14], SCORE_WINDOW: [187, 13], BALLS_WINDOW: [334, 13], MULT_WINDOW: [408, 13], LEFT_PANEL: [11, 63], RIGHT_PANEL: [388, 63], DECK: [8, 398], KEY_TRAY: [308, 362], GRIP_PAD: [441, 356], CROP_SHELF: [171, 66], LANE: [347, 96], FIELD: [96, 62], BED: [84, 50] };
    for (const [k, [x, y]] of Object.entries(cabLabels)) s += `<text x="${x}" y="${y}" font-size="4.6" fill="${C.cab}">${k} ${CAB[k].join(',')}</text>`;
    s += `<rect x="90" y="54" width="300" height="294" fill="none" stroke="#d9675f" stroke-width=".8" stroke-dasharray="5 2"/>`;
    s += lbl(388, 53, 'CLICK Rect2(90,54,300,294)', '#d9675f', 'end');
    // walls
    L.WALLS.forEach((w, i) => {
      s += `<path d="${pathOf(w)}" stroke="${C.wall}" stroke-width="1.6" fill="none" stroke-linejoin="round"/>`;
      w.forEach(p => { s += `<circle cx="${p[0]}" cy="${p[1]}" r="1.3" fill="${C.wall}"/>`; });
    });
    const wl = [[103, 135, 'WALLS[0]'], [330, 180, 'WALLS[1]'], [100, 262, 'WALLS[2]'], [377, 200, 'WALLS[3]'], [329, 300, 'WALLS[4]'], [110, 300, 'WALLS[5]'], [318, 318, 'WALLS[6]']];
    wl.forEach(([x, y, t]) => { s += lbl(x, y, t, C.wall, t === 'WALLS[2]' ? 'end' : 'start'); });
    // slings
    L.SLINGS.forEach((t, i) => {
      s += `<polygon points="${pts(t.slice(0, 3))}" fill="${C.sling}" fill-opacity=".18" stroke="${C.sling}" stroke-width="1.2"/>`;
      s += lbl(i ? 300 : 124, 248, `SLINGS[${i}]`, C.sling);
    });
    // flippers
    [0, 1].forEach(side => {
      const a = L.PIVOTS[side], rest = tip(side, L.REST), up = tip(side, L.RAISED);
      s += `<path d="${capsule(a, up, L.FLIPPER_RADIUS)}" fill="${C.flip}" fill-opacity=".1" stroke="${C.flip}" stroke-width=".7" stroke-dasharray="2 1.5"/>`;
      s += `<path d="${capsule(a, rest, L.FLIPPER_RADIUS)}" fill="${C.flip}" fill-opacity=".22" stroke="${C.flip}" stroke-width="1.1"/>`;
      s += `<circle cx="${a[0]}" cy="${a[1]}" r="2" fill="${C.flip}"/>`;
      s += lbl(side ? a[0] + 4 : a[0] - 4, a[1] + 36, `PIVOTS[${side}] (${a.join(',')})`, C.flip, side ? 'start' : 'end');
      s += lbl(side ? rest[0] + 3 : rest[0] - 3, rest[1] + 9, `rest tip (${f(rest[0])},${f(rest[1])})`, C.flip, side ? 'start' : 'end');
      s += lbl(side ? up[0] + 3 : up[0] - 3, up[1] - 9, `raised (${f(up[0])},${f(up[1])})`, C.flip, side ? 'start' : 'end');
    });
    // bumpers
    const fnames = ['杏桃花', '紫藤花', '金盏花'];
    L.FLOWERS.forEach(([x, y], i) => {
      s += `<circle cx="${x}" cy="${y}" r="15" fill="${C.bump}" fill-opacity=".15" stroke="${C.bump}" stroke-width="1.2"/><circle cx="${x}" cy="${y}" r="1.4" fill="${C.bump}"/>`;
      s += lbl(x, y + 3, `FLOWERS[${i}] ${fnames[i]}`, C.bump, 'middle');
    });
    L.SEEDS.forEach(([x, y], i) => { s += `<circle cx="${x}" cy="${y}" r="6" fill="${C.light}" fill-opacity=".2" stroke="${C.light}" stroke-width="1"/>` + lbl(x, y - 8, `SEEDS[${i}]`, C.light, 'middle'); });
    L.CROPS.forEach(([x, y], i) => { s += `<rect x="${x - 6}" y="${y - 8}" width="12" height="14" rx="2" fill="${C.light}" fill-opacity=".2" stroke="${C.light}" stroke-width="1"/>` + (i === 2 ? lbl(x + 30, y + 3, 'CROPS[0..2]', C.light, 'start') : ''); });
    for (const [k, r, name] of [['WIND', 16, '风车'], ['WATER', 12, '水车'], ['CAVE', 12, '洞穴']]) {
      const [x, y] = L[k];
      s += `<circle cx="${x}" cy="${y}" r="${r}" fill="${C.path}" fill-opacity=".12" stroke="${C.path}" stroke-width="1" stroke-dasharray="2 1.2"/><circle cx="${x}" cy="${y}" r="1.4" fill="${C.path}"/>`;
      s += k === 'WIND' ? lbl(x + r + 3, y + 3, `${k} (${L[k].join(',')}) ${name}`, C.path, 'start') : lbl(x, y + r + 7, `${k} (${L[k].join(',')}) ${name}`, C.path, 'middle');
    }
    s += `<path d="${pathOf(L.BRIDGE)}" stroke="${C.path}" stroke-width="1.4" fill="none" stroke-dasharray="4 2"/>`;
    L.BRIDGE.forEach(p => { s += `<circle cx="${p[0]}" cy="${p[1]}" r="1.2" fill="${C.path}"/>`; });
    s += lbl(118, 220, 'BRIDGE_MOUTH', C.path, 'middle') + lbl(316, 140, 'BRIDGE_EXIT', C.path, 'start');
    // launch path
    const lp = []; for (let t = 0; t <= 1.0001; t += .05) lp.push(launchPoint(t, .6));
    s += `<path d="${pathOf(lp)}" stroke="#d9675f" stroke-width=".9" fill="none" stroke-dasharray="1.5 1.5"/>`;
    s += `<circle cx="${L.SHOOTER[0]}" cy="${L.SHOOTER[1]}" r="${L.RADIUS}" fill="#d9675f" fill-opacity=".25" stroke="#d9675f" stroke-width="1"/>`;
    s += lbl(378, 321, 'SHOOTER (359,322)', '#d9675f', 'start') + lbl(378, 329, 'ball r 5.8', '#d9675f', 'start');
    s += lbl(378, 106, 'launch_point(t, .6)', '#d9675f', 'start');
    // legend
    const lg = [['#b4553c', 'walls (segments, ball r 5.8)'], ['#c2704a', 'slings'], ['#4f6b39', 'flippers: capsule r 6, length 55, rest .32 rad / raised -.54 rad'], ['#5d8792', 'flower bumpers r 15'], ['#8f6c22', 'seed lamps / crop targets'], ['#7a5ea8', 'wind, water, cave, bridge'], ['#8b7457', 'cabinet rects (s5_pinball_cabinet.gd)']];
    s += `<rect x="12" y="300" width="0" height="0"/>`;
    return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 480 400" width="480" height="400" font-family="Noto Sans SC, Microsoft YaHei, sans-serif">${s}
      <g transform="translate(12 292)"><rect x="-3" y="-8" width="72" height="${lg.length * 7.4 + 5}" rx="3" fill="#fffdf7" stroke="#e0cbaa" stroke-width=".5"/>${lg.map(([c, t], i) => `<rect x="0" y="${i * 7.4 - 4.5}" width="5" height="4" fill="${c}"/><text x="7" y="${i * 7.4 - .8}" font-size="3.6" fill="#4a3221">${t}</text>`).join('')}</g></svg>`;
  }

  const api = { L, CAB, tip, launchPoint, defs, background, sprites, anchors, guide, capsule };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.PinballGeo = api;
})(typeof window !== 'undefined' ? window : globalThis);
