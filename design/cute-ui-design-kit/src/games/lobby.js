// 萝卜游乐园大厅 · 田园游园会（v2）素材生成器
// Every generator returns an SVG string drawn in @1x logical pixels. Parts that carry a
// pad draw the node rect at (pad.l, pad.t) inside a larger canvas, so shadows and glows
// never get clipped; the pad is the StyleBox expand margin in Godot.
// Browser: window.Lobby (needs window.Art). Node: require('./lobby.js').
(function (root) {
  const A = root.Art || require('../art.js');
  const { C, uid, svg, rr, lin } = A;
  const r2 = v => Math.round(v * 100) / 100;

  // canvas with a pad: [l, t, r, b]
  function padded(w, h, pad, body) {
    const [l, t, r, b] = pad;
    return svg(w + l + r, h + t + b, `<g transform="translate(${l} ${t})">${body}</g>`);
  }

  const WOOD = [C.wood1, C.wood2, C.wood3];
  const WOOD_HOVER = ['#f9ddb0', '#ebbd83', '#c99055'];
  const WOOD_PRESSED = ['#e2b47c', '#c98f55', '#a36a3a'];
  const PAGE = '#f2f0dc';          // lobby page colour behind cards
  const HOLE = '#e2e4c8';          // ticket notch / punched hole (page colour in shade)

  // ------------------------------------------------------------------ header
  // Hanging wooden sign, blank face (Godot draws 萝卜游乐园 + subtitle). 248 x 64.
  function sign(w = 248, h = 64) {
    const g = uid('sg'), f = uid('sf'), d = uid('sd'), fp = uid('fp');
    const bx = 2, by = 11, bw = w - 4, bh = h - 15, r = 13;
    const fx = 13, fy = 15, fw = w - 26, fh = bh - 8;
    let s = `<defs>${lin(g, [[0, WOOD[0]], [.55, WOOD[1]], [1, WOOD[2]]])}${A.woodFilter(f, { seed: 9, alpha: .3 })}${lin(fp, [[0, '#fffbf1'], [1, '#f6e8ca']])}${A.dotsPattern(d, 11, .9, '#c9a070', .34)}</defs>`;
    for (const x of [40, w - 40]) {
      s += `<path d="M${x} -2V${by + 3}" stroke="#7a5534" stroke-width="3.6" stroke-linecap="round"/>`;
      s += `<path d="M${x} -2V${by + 3}" stroke="#d2a66d" stroke-width="2" stroke-dasharray="2.2 1.6"/>`;
    }
    s += `<path d="${rr(bx, by + 3, bw, bh, r)}" fill="${C.woodEdge}" opacity=".45"/>`;
    s += `<path d="${rr(bx, by, bw, bh, r)}" fill="url(#${g})"/><path d="${rr(bx, by, bw, bh, r)}" fill="#000" filter="url(#${f})"/>`;
    s += `<path d="${rr(bx + 2, by + 2, bw - 4, bh - 4, r - 2)}" fill="none" stroke="#fff3d6" stroke-opacity=".55" stroke-width="1.4"/>`;
    s += `<path d="${rr(bx, by, bw, bh, r)}" fill="none" stroke="${C.woodEdge}" stroke-width="2"/>`;
    // inset cream face with journal dots
    s += `<path d="${rr(fx, fy - .5, fw, fh + 1.5, 9)}" fill="${C.woodDeep}" opacity=".38"/>`;
    s += `<path d="${rr(fx, fy, fw, fh, 9)}" fill="url(#${fp})"/><path d="${rr(fx, fy, fw, fh, 9)}" fill="url(#${d})"/>`;
    s += `<rect x="${fx + 7}" y="${fy + 2}" width="${fw - 14}" height="1.8" rx=".9" fill="#fff" opacity=".85"/>`;
    s += `<path d="${rr(fx, fy, fw, fh, 9)}" fill="none" stroke="${C.woodDeep}" stroke-opacity=".5" stroke-width="1.1"/>`;
    for (const [x, y] of [[7.5, by + 8.5], [w - 7.5, by + 8.5], [7.5, by + bh - 8.5], [w - 7.5, by + bh - 8.5]]) s += A.rivet(x, y, 3.5, { flower: true });
    // rope rings, sprout on the left shoulder, flower posy on the right shoulder
    for (const x of [40, w - 40]) s += `<circle cx="${x}" cy="${by + 2.5}" r="2.8" fill="${C.brass}" stroke="${C.woodDeep}" stroke-width="1.1"/>`;
    s += A.sprout(23, by + 4, .95);
    s += A.leaf(w - 27, by + 1.5, 9, -165, { fill: C.leafLight }) + A.leaf(w - 27, by + 1.5, 9, -20, { fill: C.leafMid });
    s += A.flower(w - 21, by + .5, 5.6, { petal: C.blush, center: C.coin });
    s += A.flower(w - 33, by - .5, 4, { petal: C.cream, center: C.coin });
    return svg(w, h, s);
  }

  // Wooden arrow signpost for 返回主线. Node 98 x 36 (board 33 + 3 lip).
  function backBtn(state = 'normal', w = 98, h = 36) {
    const pressed = state === 'pressed', hover = state === 'hover';
    const tone = hover ? WOOD_HOVER : pressed ? WOOD_PRESSED : WOOD;
    const g = uid('bk'), f = uid('bf');
    const bh = h - 3, off = pressed ? 2 : 0, my = bh / 2;
    const P = y => `M16 ${y + 1}H${w - 10}A8 8 0 0 1 ${w - 2} ${y + 9}V${y + bh - 9}A8 8 0 0 1 ${w - 10} ${y + bh - 1}H16L4.4 ${r2(y + my + 2.8)}Q2.2 ${y + my} 4.4 ${r2(y + my - 2.8)}Z`;
    let s = `<defs>${lin(g, [[0, tone[0]], [.6, tone[1]], [1, tone[2]]])}${A.woodFilter(f, { seed: 12, alpha: .26 })}</defs>`;
    if (!pressed) s += `<path d="${P(3)}" fill="${C.woodEdge}" opacity=".45"/>`;
    if (hover) s += `<path d="${P(off)}" fill="none" stroke="#ffe7a6" stroke-width="5" stroke-linejoin="round" opacity=".9"/>`;
    s += `<path d="${P(off)}" fill="url(#${g})"/><path d="${P(off)}" fill="#000" filter="url(#${f})"/>`;
    s += `<path d="M18 ${off + 3.6}H${w - 11}" stroke="#fff6df" stroke-opacity=".75" stroke-width="1.6" stroke-linecap="round"/>`;
    s += `<path d="${P(off)}" fill="none" stroke="${C.woodEdge}" stroke-width="2" stroke-linejoin="round"/>`;
    s += A.rivet(w - 10.5, off + my, 3.1, { flower: true });
    if (hover) s += A.sparkle(w - 22, off + 5.5, 3.3, '#fffbe6', { stroke: C.gold, sw: .6 });
    return svg(w, h, s);
  }

  // Ticket stub chip for 最近游玩. Node 186 x 46; pad 3 for glow and lip.
  function chipRecent(state = 'normal', w = 186, h = 46) {
    const hov = state === 'hover';
    const g = uid('cr'), d = uid('cd'), cp = uid('cc');
    const bh = h - 4, px = w - 33, nr = 4, r = 10;
    const p = `M${1 + r} 1H${px - nr}A${nr} ${nr} 0 0 0 ${px + nr} 1H${w - 1 - r}A${r} ${r} 0 0 1 ${w - 1} ${1 + r}V${bh - r}A${r} ${r} 0 0 1 ${w - 1 - r} ${bh}H${px + nr}A${nr} ${nr} 0 0 0 ${px - nr} ${bh}H${1 + r}A${r} ${r} 0 0 1 1 ${bh - r}V${1 + r}A${r} ${r} 0 0 1 ${1 + r} 1Z`;
    let s = `<defs>${lin(g, [[0, hov ? '#fffef9' : '#fffcf2'], [1, hov ? '#fbf3de' : '#f7ebd1']])}${A.dotsPattern(d, 11, .85, '#c9a070', .3)}<clipPath id="${cp}"><path d="${p}"/></clipPath></defs>`;
    s += `<path d="${p}" transform="translate(0 3)" fill="${C.line}" opacity=".26"/>`;
    if (hov) s += `<path d="${p}" fill="none" stroke="#cfe6a8" stroke-width="5.5" stroke-linejoin="round"/>`;
    s += `<path d="${p}" fill="url(#${g})"/><path d="${p}" fill="url(#${d})"/>`;
    s += `<g clip-path="url(#${cp})"><rect x="${px}" y="0" width="${w - px}" height="${h}" fill="${hov ? '#e3f0cf' : '#eef4e1'}"/></g>`;
    s += `<path d="M${px} ${1 + nr + 2.5}V${bh - nr - 2.5}" stroke="${C.ruleStrong}" stroke-width="1.4" stroke-dasharray="3 2.6" stroke-linecap="round"/>`;
    s += `<rect x="${r}" y="3.4" width="${px - r - 8}" height="1.6" rx=".8" fill="#fff" opacity=".9"/>`;
    s += `<path d="${p}" fill="none" stroke="${hov ? C.leafDark : C.line}" stroke-width="1.8" stroke-linejoin="round"/>`;
    return padded(w, h, [3, 3, 3, 3], s);
  }

  // Coin purse chip for 金币. Node 168 x 46; pad 3.
  function chipWallet(w = 168, h = 46) {
    const g = uid('cw'), wl = uid('cwl');
    const bh = h - 4, r = 14;
    let s = `<defs>${lin(g, [[0, '#fff8de'], [1, '#fbe6ad']])}${A.rad(wl, [[0, '#f0cf78'], [.75, '#f6dd97'], [1, '#fbe8b4']], .5, .45, .6)}</defs>`;
    s += `<path d="${rr(1, 4, w - 2, bh - 1, r)}" fill="${C.line}" opacity=".26"/>`;
    s += `<path d="${rr(1, 1, w - 2, bh - 1, r)}" fill="url(#${g})"/>`;
    s += `<path d="${rr(4.5, 4.5, w - 9, bh - 8, r - 3.5)}" fill="none" stroke="#d4a94c" stroke-opacity=".75" stroke-width="1.2" stroke-dasharray="3.6 2.6"/>`;
    s += `<rect x="${r}" y="3.6" width="${w - r * 2 - 18}" height="1.6" rx=".8" fill="#fff" opacity=".9"/>`;
    s += `<circle cx="23" cy="${r2(bh / 2 + .5)}" r="15.5" fill="url(#${wl})" stroke="#c99a3c" stroke-opacity=".7" stroke-width="1.2"/>`;
    s += `<path d="M12.5 ${r2(bh / 2 - 6)}A13 13 0 0 1 30 ${r2(bh / 2 - 12)}" fill="none" stroke="#b8862a" stroke-opacity=".35" stroke-width="2" stroke-linecap="round"/>`;
    s += `<path d="${rr(1, 1, w - 2, bh - 1, r)}" fill="none" stroke="${C.line}" stroke-width="1.8"/>`;
    s += A.clover(w - 15, 10, 5.2, { fill: C.leafLight });
    return padded(w, h, [3, 3, 3, 3], s);
  }

  // ------------------------------------------------------------------ featured
  const AWN = {
    rose: ['#f6b8ad', C.blush, '#d4776b'], leaf: [C.leafPale, C.leafLight, C.leafMid],
    sky: ['#cfe6ec', C.skyLight, C.sky], wheat: ['#fbe3a8', '#f2cd7e', '#d9a84a'], lilac: ['#e8dcf6', C.lilacLight, C.lilac],
  };
  // Striped market awning on a wooden rod. W = 36 + 32 n (caps 18 + n periods of 32).
  // The middle 32 n px repeats with period 32 (cream 16 + colour 16, one scallop each).
  function awning(n = 5, tone = 'rose') {
    const [cl, cm, cd] = AWN[tone];
    const cap = 18, per = 32, W = cap * 2 + per * n, H = 34, top = 6, hem = 24, sr = 8;
    const id = uid('aw'), rg = uid('awr');
    let path = `M10 ${top}H${W - 10}V${hem}A4 4 0 0 1 ${W - 18} ${hem}`;
    for (let i = n * 2 - 1; i >= 0; i--) path += `A${sr} ${sr * .9} 0 0 1 ${cap + i * 16} ${hem}`;
    path += `A4 4 0 0 1 10 ${hem}Z`;
    let stripes = `<rect x="10" y="0" width="8" height="${H}" fill="${cd}"/><rect x="${W - 18}" y="0" width="8" height="${H}" fill="${cd}"/>`;
    for (let i = 0; i < n * 2; i++) {
      const x = cap + i * 16;
      if (i % 2 === 0) stripes += `<rect x="${x}" y="0" width="16" height="${H}" fill="${cm}"/><circle cx="${x + 8}" cy="15" r="1.5" fill="#fff" opacity=".6"/>`;
      else stripes += `<rect x="${x}" y="0" width="16" height="${H}" fill="#fffaf0"/><circle cx="${x + 8}" cy="15" r="1.5" fill="${cl}"/>`;
    }
    let s = `<defs><clipPath id="${id}"><path d="${path}"/></clipPath>${lin(rg, [[0, WOOD[0]], [.6, WOOD[1]], [1, WOOD[2]]])}</defs>`;
    s += `<path d="${path}" transform="translate(0 2.4)" fill="${C.line}" opacity=".3"/>`;
    s += `<g clip-path="url(#${id})">${stripes}<rect x="0" y="${top}" width="${W}" height="6" fill="#fff" opacity=".22"/><rect x="0" y="${hem - 5}" width="${W}" height="14" fill="${C.ink}" opacity=".07"/></g>`;
    s += `<path d="${path}" fill="none" stroke="${C.line}" stroke-width="1.6" stroke-linejoin="round"/>`;
    // rod + knobs
    s += `<rect x="3" y="1" width="${W - 6}" height="7" rx="3.5" fill="url(#${rg})" stroke="${C.woodEdge}" stroke-width="1.3"/>`;
    s += `<rect x="6" y="2.4" width="${W - 12}" height="1.4" rx=".7" fill="#fff6df" opacity=".75"/>`;
    for (const x of [4.5, W - 4.5]) s += A.rivet(x, 4.5, 4, {});
    return { svg: svg(W, H, s), w: W, h: H };
  }

  // Warm wooden picture frame for the featured cards (hero 620x294, side 600x141).
  // pad [5,4,5,7] holds the drop lip and the hover glow. Centre is transparent.
  function frameWood(w = 620, h = 294, state = 'normal', o = {}) {
    const bw = o.border ?? 8, r = o.r ?? 18, hov = state === 'hover', ir = Math.max(5, r - bw + 1);
    const tone = hov ? WOOD_HOVER : WOOD;
    const g = uid('fw'), fh = uid('fh'), fv = uid('fv'), ch = uid('fch'), cv = uid('fcv'), cin = uid('fci');
    const outer = rr(0, 0, w, h, r), inner = rr(bw, bw, w - bw * 2, h - bw * 2, ir);
    const ring = `${outer}${inner}`;
    let s = `<defs>${lin(g, [[0, tone[0]], [.5, tone[1]], [1, tone[2]]], 0, 0, .35, 1)}` +
      `${A.woodFilter(fh, { seed: 21, alpha: .34, fx: .012, fy: .3 })}${A.woodFilter(fv, { seed: 23, alpha: .34, fx: .3, fy: .012 })}` +
      `<clipPath id="${ch}"><path d="M0 0H${w}L${w - r} ${r}H${r}ZM0 ${h}H${w}L${w - r} ${h - r}H${r}Z"/></clipPath>` +
      `<clipPath id="${cv}"><path d="M0 0L${r} ${r}V${h - r}L0 ${h}ZM${w} 0L${w - r} ${r}V${h - r}L${w} ${h}Z"/></clipPath>` +
      `<clipPath id="${cin}"><path d="${inner}"/></clipPath></defs>`;
    if (hov) s += `<path d="${outer}" fill="none" stroke="#ffe39b" stroke-width="7" opacity=".95"/><path d="${outer}" fill="none" stroke="#fff5cf" stroke-width="3"/>`;
    s += `<path d="${ring}" fill-rule="evenodd" transform="translate(0 3)" fill="${C.woodEdge}" opacity=".42"/>`;
    s += `<path d="${ring}" fill-rule="evenodd" fill="url(#${g})"/>`;
    s += `<g clip-path="url(#${ch})"><path d="${ring}" fill-rule="evenodd" fill="#000" filter="url(#${fh})"/></g>`;
    s += `<g clip-path="url(#${cv})"><path d="${ring}" fill-rule="evenodd" fill="#000" filter="url(#${fv})"/></g>`;
    // bevels: light outer rim, dark inner lip, soft shadow cast onto the picture
    s += `<path d="${rr(1.6, 1.6, w - 3.2, h - 3.2, r - 1.6)}" fill="none" stroke="#fff3d6" stroke-opacity=".6" stroke-width="1.4"/>`;
    s += `<g clip-path="url(#${cin})"><path d="${inner}" fill="none" stroke="${C.ink}" stroke-opacity=".28" stroke-width="5"/></g>`;
    s += `<path d="${inner}" fill="none" stroke="${C.woodDeep}" stroke-opacity=".8" stroke-width="1.6"/>`;
    s += `<path d="${outer}" fill="none" stroke="${C.woodEdge}" stroke-width="2"/>`;
    // carved corners: flower nails + leaf sprig (top-left) + posy (bottom-right)
    for (const [x, y] of [[7, 7], [w - 7, 7], [7, h - 7], [w - 7, h - 7]]) s += A.rivet(x, y, 3.8, { flower: true });
    s += A.leaf(13, 4, 10, -12, { fill: C.leafLight, sw: 1 }) + A.leaf(4, 13, 10, 78, { fill: C.leafMid, sw: 1 });
    s += A.leaf(w - 13, h - 4, 10, 168, { fill: C.leafLight, sw: 1 }) + A.leaf(w - 4, h - 13, 10, -102, { fill: C.leafMid, sw: 1 });
    s += A.flower(w - 20, h - 4.5, 4.4, { petal: C.blush, center: C.coin, sw: .8 });
    if (hov) s += A.sparkle(w - 26, 3, 5, '#fffbe6', { stroke: C.gold, sw: .7 }) + A.sparkle(w - 14, 15, 3, '#fff');
    return padded(w, h, [5, 4, 5, 7], s);
  }

  // Cream paper note with washi tape (hero and side-card text). pad [4,8,4,6].
  function note(w = 252, h = 258, o = {}) {
    const r = o.r ?? 12, g = uid('ng'), d = uid('nd'), tp = uid('nt');
    const tape = o.tape || 'leaf';
    const tc = tape === 'rose' ? ['#f9d8d0', '#fffaf4', '#b9776c'] : tape === 'wheat' ? ['#fbe7b4', '#fffaf0', '#b88f3a'] : ['#eef4df', '#93b46a', '#7a8f5a'];
    let s = `<defs>${A.dotsPattern(d, 11, .9, '#c9a070', .32)}`; // flat paper: the note tiles in both axes, a gradient would band
    s += tape === 'leaf'
      ? `<pattern id="${tp}" width="6" height="6" patternUnits="userSpaceOnUse"><rect width="6" height="6" fill="${tc[0]}"/><rect width="3" height="6" fill="${tc[1]}" opacity=".42"/><rect width="6" height="3" fill="${tc[1]}" opacity=".42"/></pattern>`
      : `<pattern id="${tp}" width="5" height="5" patternUnits="userSpaceOnUse"><rect width="5" height="5" fill="${tc[0]}"/><circle cx="2.5" cy="2.5" r="1.05" fill="${tc[1]}"/></pattern>`;
    s += `</defs>`;
    s += `<path d="${rr(0, 3, w, h, r)}" fill="${C.ink}" opacity=".2"/>`;
    s += `<path d="${rr(0, 0, w, h, r)}" fill="#fdf7e7"/><path d="${rr(0, 0, w, h, r)}" fill="url(#${d})"/>`;
    s += `<rect x="${r}" y="2.4" width="${w - r * 2}" height="1.6" rx=".8" fill="#fff" opacity=".9"/>`;
    s += `<path d="${rr(0, 0, w, h, r)}" fill="none" stroke="${C.ruleStrong}" stroke-width="1.4"/>`;
    s += `<path d="${rr(4, 4, w - 8, h - 8, r - 3)}" fill="none" stroke="${C.rule}" stroke-width="1" stroke-dasharray="4 3"/>`;
    // washi tape across the top-left corner
    const tx = 20, ty = -7;
    s += `<g transform="rotate(-9 ${tx + 23} ${ty + 7})"><path d="M${tx} ${ty}H${tx + 46}L${tx + 44.4} ${ty + 2.3}L${tx + 46} ${ty + 4.6}L${tx + 44.4} ${ty + 6.9}L${tx + 46} ${ty + 9.2}L${tx + 44.4} ${ty + 11.5}L${tx + 46} ${ty + 13.8}H${tx}L${tx + 1.6} ${ty + 11.5}L${tx} ${ty + 9.2}L${tx + 1.6} ${ty + 6.9}L${tx} ${ty + 4.6}L${tx + 1.6} ${ty + 2.3}Z" fill="url(#${tp})" opacity=".93" stroke="${tc[2]}" stroke-opacity=".35" stroke-width=".6"/><rect x="${tx + 2}" y="${ty + 1.2}" width="42" height="2" fill="#fff" opacity=".45"/></g>`;
    // doodle heart, bottom-right
    s += A.heart(w - 15, h - 14, 9, C.blush, { stroke: C.line, sw: .9 });
    return padded(w, h, [4, 8, 4, 6], s);
  }

  // ------------------------------------------------------------------ grid tiles
  // Paper ticket shell for 3x2 tiles (400x142): cream border round the cover, a 46 px
  // name stub with perforation and punched notches, a faint sprout stamp (normal).
  function ticket(w = 400, h = 142, state = 'normal') {
    const hov = state === 'hover', lock = state === 'locked';
    const r = 16, stub = 46, py = h - stub, nr = 6, bw = 4;
    const O = (dy = 0) => `M${r} ${dy}H${w - r}A${r} ${r} 0 0 1 ${w} ${r + dy}V${py - nr + dy}A${nr} ${nr} 0 0 0 ${w} ${py + nr + dy}V${h - r + dy}A${r} ${r} 0 0 1 ${w - r} ${h + dy}H${r}A${r} ${r} 0 0 1 0 ${h - r + dy}V${py + nr + dy}A${nr} ${nr} 0 0 0 0 ${py - nr + dy}V${r + dy}A${r} ${r} 0 0 1 ${r} ${dy}Z`;
    const outer = O(0);
    const wr = r - bw;
    const win = `M${bw + wr} ${bw}H${w - bw - wr}A${wr} ${wr} 0 0 1 ${w - bw} ${bw + wr}V${py}H${bw}V${bw + wr}A${wr} ${wr} 0 0 1 ${bw + wr} ${bw}Z`;
    const g = uid('tk'), d = uid('td'), cw = uid('tw'), co = uid('to');
    const paper = lock ? ['#f4efe4', '#e9e1d0'] : hov ? ['#fffef8', '#fbf2dc'] : ['#fffcf2', '#f8ecd2'];
    const line = lock ? '#9c8a72' : hov ? C.leafDark : C.line;
    let s = `<defs>${lin(g, [[0, paper[0]], [1, paper[1]]])}${A.dotsPattern(d, 11, .85, '#c9a070', lock ? .2 : .3)}<clipPath id="${cw}"><path d="${win}"/></clipPath><clipPath id="${co}"><path d="${outer}"/></clipPath></defs>`;
    if (hov) s += `<path d="${outer}" fill="none" stroke="#cfe6a8" stroke-width="7" stroke-linejoin="round"/><path d="${outer}" fill="none" stroke="#f1f8e2" stroke-width="3"/>`;
    // drop lip: shifted outline minus the (unshifted) picture window, so no shade falls on the cover
    s += `<path d="${O(3)}${win}" fill-rule="evenodd" fill="${C.line}" opacity=".24"/>`;
    // paper ring + stub (window cut out)
    s += `<path d="${outer}${win}" fill-rule="evenodd" fill="url(#${g})"/>`;
    s += `<g clip-path="url(#${co})"><rect x="0" y="${py}" width="${w}" height="${stub}" fill="url(#${d})"/></g>`;
    // picture edge: soft inner shadow + fine paper line
    s += `<g clip-path="url(#${cw})"><path d="${win}" fill="none" stroke="${C.ink}" stroke-opacity=".26" stroke-width="4"/></g>`;
    s += `<path d="${win}" fill="none" stroke="${C.ruleStrong}" stroke-width="1"/>`;
    // perforation + punched notches
    s += `<path d="M${nr + 7} ${py + 2.5}H${w - nr - 7}" stroke="${lock ? '#c9bba3' : C.ruleStrong}" stroke-width="1.5" stroke-dasharray="5 4" stroke-linecap="round"/>`;
    s += `<rect x="${r}" y="${py + 6}" width="${w - r * 2}" height="1.4" rx=".7" fill="#fff" opacity=".8"/>`;
    s += `<path d="${outer}" fill="none" stroke="${line}" stroke-width="${hov ? 2.3 : 2}" stroke-linejoin="round"/>`;
    // stamp (normal) / padlock stamp (locked)
    const sx = w - 31, sy = py + 24;
    if (!hov && !lock) {
      s += `<g transform="rotate(-12 ${sx} ${sy})" opacity=".42"><circle cx="${sx}" cy="${sy}" r="15" fill="none" stroke="${C.leaf}" stroke-width="1.6" stroke-dasharray="3 2"/><circle cx="${sx}" cy="${sy}" r="11.5" fill="none" stroke="${C.leaf}" stroke-width="1"/>` +
        A.sprout(sx, sy + 7, .95, { line: C.leaf, stem: C.leaf, fill: 'none', fill2: 'none' }) + `</g>`;
    }
    if (lock) {
      s += `<g transform="rotate(-12 ${sx} ${sy})" opacity=".5"><circle cx="${sx}" cy="${sy}" r="15" fill="none" stroke="#8b7457" stroke-width="1.6" stroke-dasharray="3 2"/>` +
        `<path d="M${sx - 4} ${sy - 1}V${sy - 4.5}A4 4 0 0 1 ${sx + 4} ${sy - 4.5}V${sy - 1}" fill="none" stroke="#8b7457" stroke-width="1.8"/><rect x="${sx - 6.5}" y="${sy - 1.5}" width="13" height="10" rx="2.5" fill="none" stroke="#8b7457" stroke-width="1.8"/></g>`;
    }
    return padded(w, h, [4, 4, 4, 7], s);
  }

  // Price-tag state badge (未解锁 / 进行中 / 待开卡包 / 续玩 …). Node 88 x 22; pad [8,7,2,3]
  const TAG = {
    leaf: ['#eaf3d9', '#d6e8b9', C.leafDark], wheat: ['#fff3cf', '#f8df9b', '#9a7322'], rose: ['#fde6e0', '#f7c9bf', '#b4554c'],
    lilac: ['#f1eaf9', '#e0d1f2', C.lilacDark], sky: ['#e6f2f5', '#c9e2e9', C.skyDark], muted: ['#f3eee4', '#e3dacb', '#8b7457'],
  };
  function tag(tone = 'leaf', w = 88, h = 22) {
    const [c0, c1, ink] = TAG[tone];
    const g = uid('tg'), my = h / 2;
    const p = `M11 .8H${w - 6}A5.2 5.2 0 0 1 ${w - .8} 6V${h - 6}A5.2 5.2 0 0 1 ${w - 6} ${h - .8}H11L1.6 ${my + 2.6}Q.4 ${my} 1.6 ${my - 2.6}Z`;
    let s = `<defs>${lin(g, [[0, c0], [1, c1]])}</defs>`;
    s += `<path d="M9.5 ${my}C6 ${my - 6} 0 ${my - 10} -6 ${my - 13}" fill="none" stroke="${C.lineSoft}" stroke-width="1.3" stroke-linecap="round"/>`;
    s += `<path d="${p}" transform="translate(0 2)" fill="${C.line}" opacity=".25"/>`;
    s += `<path d="${p}" fill="url(#${g})"/>`;
    s += `<path d="M13 ${3.2}H${w - 7}" stroke="#fff" stroke-opacity=".85" stroke-width="1.3" stroke-linecap="round"/>`;
    s += `<path d="${rr(12.5, 3.4, w - 16.5, h - 6.8, 3.4)}" fill="none" stroke="#fff" stroke-opacity=".7" stroke-width="1"/>`;
    s += `<path d="${p}" fill="none" stroke="${ink}" stroke-width="1.4" stroke-linejoin="round"/>`;
    s += `<circle cx="8.6" cy="${my}" r="2.5" fill="#fffaf0" stroke="${ink}" stroke-width="1.1"/>`;
    return padded(w, h, [8, 7, 2, 3], s);
  }

  // White picket fence strip laid over the lower cover of a locked tile. Tile period 14.
  function lockFence(n = 8) {
    const per = 14, W = per * n, H = 32;
    const g = uid('lf');
    let pickets = '';
    for (let i = 0; i < n; i++) {
      const x = i * per + 2.5, pw = 9;
      pickets += `<path d="M${x} ${H - 1}V9L${x + pw / 2} 2.5L${x + pw} 9V${H - 1}Z"/>`;
    }
    const rails = `<rect x="-1" y="12" width="${W + 2}" height="4.4" rx="1"/><rect x="-1" y="23" width="${W + 2}" height="4.4" rx="1"/>`;
    let s = `<defs>${lin(g, [[0, '#fffdf5'], [1, '#efe4cc']])}</defs>`;
    s += `<g fill="${C.woodDeep}" opacity=".25" transform="translate(0 1.6)">${rails}${pickets}</g>`;
    s += `<g fill="url(#${g})" stroke="${C.woodEdge}" stroke-width="1.2" stroke-linejoin="round">${rails}</g>`;
    s += `<g fill="url(#${g})" stroke="${C.woodEdge}" stroke-width="1.2" stroke-linejoin="round">${pickets}</g>`;
    for (let i = 0; i < n; i++) s += `<rect x="${i * per + 4}" y="10" width="1.6" height="${H - 14}" rx=".8" fill="#fff" opacity=".9"/>`;
    return { svg: svg(W, H, s), w: W, h: H };
  }

  // Sleepy padlock that hangs on the fence of a locked tile. 40 x 46.
  function lockBadge() {
    const W = 40, H = 46, g = uid('lb'), sh = uid('ls');
    let s = `<defs>${lin(g, [[0, '#ffe7a0'], [.55, '#f1c460'], [1, '#d59f3a']])}${lin(sh, [[0, '#f4f1ea'], [1, '#b8ad9c']])}</defs>`;
    s += `<path d="M11 20V13A9 9 0 0 1 29 13V20" fill="none" stroke="${C.line}" stroke-width="6.4" stroke-linecap="round"/>`;
    s += `<path d="M11 20V13A9 9 0 0 1 29 13V20" fill="none" stroke="url(#${sh})" stroke-width="3.6" stroke-linecap="round"/>`;
    s += `<path d="${rr(3, 19, 34, 24, 9)}" transform="translate(0 2)" fill="${C.line}" opacity=".3"/>`;
    s += `<path d="${rr(3, 19, 34, 24, 9)}" fill="url(#${g})" stroke="${C.line}" stroke-width="2"/>`;
    s += A.gloss(8, 21.5, 14, 3.4, .75);
    s += A.face(20, 31, 1.15, 'sleep', { blushAlpha: .7 });
    s += A.leaf(31, 20, 8, -40, { fill: C.leafLight, sw: .9 });
    return { svg: svg(W, H, s), w: W, h: H };
  }

  // Round jelly "go" button for hovered tiles / side cards. 30 x 30 + pad [2,2,2,3].
  function goBtn(state = 'normal') {
    const hov = state === 'hover', g = uid('go');
    let s = `<defs>${A.rad(g, hov ? [[0, '#d6ecb0'], [.6, '#a9cf7c'], [1, '#86ae5e']] : [[0, C.leafJelly1 || '#bddb94'], [.6, '#9fc673'], [1, '#80a85a']], .42, .35, .7)}</defs>`;
    s += `<circle cx="15" cy="17" r="13.5" fill="${C.line}" opacity=".3"/>`;
    s += `<circle cx="15" cy="15" r="13.5" fill="url(#${g})" stroke="#5a7f40" stroke-width="1.8"/>`;
    s += A.gloss(7.5, 5.6, 9, 3.6, .7, -18);
    s += `<path d="M12.6 9.6L18 15L12.6 20.4" fill="none" stroke="${C.line}" stroke-opacity=".35" stroke-width="4.4" stroke-linecap="round" stroke-linejoin="round" transform="translate(0 .8)"/>`;
    s += `<path d="M12.6 9.6L18 15L12.6 20.4" fill="none" stroke="#fffef6" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>`;
    if (hov) s += A.sparkle(25, 4.5, 3.4, '#fffbe6', { stroke: C.gold, sw: .6 });
    return padded(30, 30, [2, 2, 2, 3], s);
  }

  // ------------------------------------------------------------------ divider
  // Wooden plank for 更多游乐项目 (176 x 30; board 27 + lip 3). Sprout on the left end.
  function sectionSign(w = 176, h = 30) {
    const g = uid('ss'), f = uid('sf');
    const bh = h - 3;
    let s = `<defs>${lin(g, [[0, WOOD[0]], [.6, WOOD[1]], [1, WOOD[2]]])}${A.woodFilter(f, { seed: 31, alpha: .28 })}</defs>`;
    s += `<path d="${rr(0, 3, w, bh, 9)}" fill="${C.woodEdge}" opacity=".45"/>`;
    s += `<path d="${rr(0, 0, w, bh, 9)}" fill="url(#${g})"/><path d="${rr(0, 0, w, bh, 9)}" fill="#000" filter="url(#${f})"/>`;
    s += `<path d="M10 3.2H${w - 10}" stroke="#fff6df" stroke-opacity=".75" stroke-width="1.5" stroke-linecap="round"/>`;
    s += `<path d="${rr(0, 0, w, bh, 9)}" fill="none" stroke="${C.woodEdge}" stroke-width="2"/>`;
    s += `<circle cx="16" cy="${bh / 2}" r="9" fill="#fff4dc" stroke="${C.woodEdge}" stroke-opacity=".6" stroke-width="1.1"/>`;
    s += A.sprout(16, bh / 2 + 6, .9);
    s += A.rivet(w - 7.5, bh / 2, 2.8, { flower: true });
    return svg(w, h, s);
  }

  // Garland swag: string sags between two flower pins; 5 flags. Tile 130 x 34, seamless.
  function garland(n = 1, o = {}) {
    const per = 130, W = per * n, H = 34, sag = 14;
    const cols = o.colors || ['#f4a99d', '#fbe08f', '#b9d98d', '#a9d2de', '#d7c3ef'];
    let s = '';
    for (let k = 0; k < n; k++) {
      const x0 = k * per, x1 = x0 + per, mx = x0 + per / 2, y0 = 4.5, my = y0 + sag * 2;
      const q = t => [(1 - t) * (1 - t) * x0 + 2 * (1 - t) * t * mx + t * t * x1, (1 - t) * (1 - t) * y0 + 2 * (1 - t) * t * my + t * t * y0];
      s += `<path d="M${x0} ${y0}Q${mx} ${my} ${x1} ${y0}" fill="none" stroke="${C.line}" stroke-width="1.4"/>`;
      for (let i = 0; i < 5; i++) {
        const t = .14 + i * .18, [px, py] = q(t), c = cols[i], fw = 13, fh = 15;
        const ang = (t - .5) * -16;
        s += `<g transform="rotate(${r2(ang)} ${r2(px)} ${r2(py)})"><path d="M${r2(px - fw / 2)} ${r2(py)}H${r2(px + fw / 2)}L${r2(px + 1.2)} ${r2(py + fh)}Q${r2(px)} ${r2(py + fh + 1.4)} ${r2(px - 1.2)} ${r2(py + fh)}Z" transform="translate(0 1.6)" fill="${C.line}" opacity=".22"/>` +
          `<path d="M${r2(px - fw / 2)} ${r2(py)}H${r2(px + fw / 2)}L${r2(px + 1.2)} ${r2(py + fh)}Q${r2(px)} ${r2(py + fh + 1.4)} ${r2(px - 1.2)} ${r2(py + fh)}Z" fill="${c}" stroke="${C.line}" stroke-width="1.2" stroke-linejoin="round"/>` +
          `<path d="M${r2(px - fw / 2 + 2)} ${r2(py + 2.2)}H${r2(px + fw / 2 - 2)}" stroke="#fff" stroke-width="1.2" stroke-linecap="round" opacity=".7"/>` +
          A.dot(px, py + 6.2, 1.3, '#fff', .8) + `</g>`;
      }
      // half flower pins at both ends, completed by the neighbouring tile
      for (const x of [x0, x1]) s += A.flower(x, y0, 5, { petal: C.cream, center: C.coin, sw: .9 });
    }
    return { svg: svg(W, H, s), w: W, h: H };
  }

  // Speech bubble for the greeter (今天玩点什么？). Node 132 x 40; tail at bottom-right.
  function speech(w = 132, h = 40) {
    const g = uid('sp'), bh = h - 8, r = 14;
    const p = `M${r} 1H${w - r}A${r - 1} ${r - 1} 0 0 1 ${w - 1} ${r}V${bh - r + 1}A${r - 1} ${r - 1} 0 0 1 ${w - r} ${bh}H${w - 20}L${w - 9} ${h - 1}L${w - 32} ${bh}H${r}A${r - 1} ${r - 1} 0 0 1 1 ${bh - r + 1}V${r}A${r - 1} ${r - 1} 0 0 1 ${r} 1Z`;
    let s = `<defs>${lin(g, [[0, '#fffefa'], [1, '#fbf1dc']])}</defs>`;
    s += `<path d="${p}" transform="translate(0 2.4)" fill="${C.line}" opacity=".25"/>`;
    s += `<path d="${p}" fill="url(#${g})" stroke="${C.line}" stroke-width="1.7" stroke-linejoin="round"/>`;
    s += `<rect x="${r}" y="3.4" width="${w - r * 2 - 10}" height="1.6" rx=".8" fill="#fff"/>`;
    s += A.heart(w - 12, 9, 8, C.blush, { stroke: C.line, sw: .9 });
    return padded(w, h, [2, 2, 2, 3], s);
  }

  // ------------------------------------------------------------------ background
  // 1280 x 720 page: pastel sky with a tiny fairground skyline in the header band,
  // calm dotted meadow behind the cards, grass band under the featured row, flower
  // verge along the bottom. Kept low-contrast so the painted covers stay the stars.
  function background(W = 1280, H = 720) {
    const sky = uid('bs'), dots = uid('bd'), hill1 = uid('bh1'), hill2 = uid('bh2'), band = uid('bb'), grass = uid('bg');
    let s = `<defs>${lin(sky, [[0, '#d5eaee'], [.55, '#e6f2ea'], [1, PAGE]])}${A.dotsPattern(dots, 26, 1.4, '#c9b48d', .22)}` +
      `${lin(hill1, [[0, '#d8e8bd'], [1, '#e7efd2']])}${lin(hill2, [[0, '#c4dc9f'], [1, '#d9e8bf']])}` +
      `${lin(band, [[0, '#e5edcf'], [1, '#dbe7c2']])}${lin(grass, [[0, '#cfe2ac'], [1, '#b8d48e']])}</defs>`;
    s += `<rect width="${W}" height="${H}" fill="${PAGE}"/><rect width="${W}" height="${H}" fill="url(#${dots})"/>`;
    s += `<rect width="${W}" height="150" fill="url(#${sky})"/>`;
    // sun glow + clouds
    s += `<circle cx="1000" cy="6" r="70" fill="#fff6d6" opacity=".55"/>`;
    s += A.cloud(430, 26, .75, { lineAlpha: .32 }) + A.cloud(668, 18, .62, { lineAlpha: .3 }) + A.cloud(842, 50, .45, { lineAlpha: .28 }) + A.cloud(1180, 64, .5, { lineAlpha: .25 });
    // far hills
    s += `<path d="M0 64Q120 44 240 60T480 56T720 50T960 58T1280 52V150H0Z" fill="url(#${hill1})"/>`;
    // fairground skyline (pastel): windmill, tents, ferris wheel
    const ln = '#a88f72';
    s += `<g opacity=".95">`;
    // windmill
    s += `<path d="M452 72L458 38H468L474 72Z" fill="#f6ead2" stroke="${ln}" stroke-width="1.2" stroke-linejoin="round"/><path d="M455 38L463 30L471 38Z" fill="#e8a99c" stroke="${ln}" stroke-width="1.2" stroke-linejoin="round"/>`;
    for (const a of [20, 110, 200, 290]) s += `<g transform="rotate(${a} 463 40)"><path d="M463 40L466 24L470 25L465 41Z" fill="#fffaf0" stroke="${ln}" stroke-width="1"/></g>`;
    s += `<circle cx="463" cy="40" r="2" fill="${ln}"/>`;
    // tents
    const tent = (x, y, w, h, c) => {
      let t = `<path d="M${x} ${y + h}L${x + w / 2} ${y}L${x + w} ${y + h}Z" fill="#fffaf0" stroke="${ln}" stroke-width="1.2" stroke-linejoin="round"/>`;
      for (let i = 0; i < 3; i++) { const a = x + w / 2, bx0 = x + (i * 2) * w / 6, bx1 = x + (i * 2 + 1) * w / 6; t += `<path d="M${a} ${y}L${r2(bx0)} ${y + h}H${r2(bx1)}Z" fill="${c}"/>`; }
      t += `<path d="M${x} ${y + h}L${x + w / 2} ${y}L${x + w} ${y + h}Z" fill="none" stroke="${ln}" stroke-width="1.2" stroke-linejoin="round"/>`;
      t += `<path d="M${x + w / 2} ${y}V${y - 8}" stroke="${ln}" stroke-width="1.1"/><path d="M${x + w / 2} ${y - 8}l7 2.5l-7 2.5z" fill="${c}" stroke="${ln}" stroke-width=".8"/>`;
      return t;
    };
    s += tent(620, 46, 34, 24, '#f4b4a8') + tent(662, 52, 28, 19, '#f6d98e') + tent(700, 48, 30, 22, '#b7d8e0');
    // ferris wheel
    const fx = 790, fy = 36, fr = 22;
    s += `<path d="M${fx - 12} 74L${fx} ${fy}L${fx + 12} 74" fill="none" stroke="${ln}" stroke-width="2" stroke-linecap="round"/>`;
    s += `<circle cx="${fx}" cy="${fy}" r="${fr}" fill="none" stroke="${ln}" stroke-width="1.5"/><circle cx="${fx}" cy="${fy}" r="${fr - 5}" fill="none" stroke="${ln}" stroke-width=".8" opacity=".6"/>`;
    for (let i = 0; i < 8; i++) {
      const a = i / 8 * Math.PI * 2, x = fx + Math.cos(a) * fr, y = fy + Math.sin(a) * fr;
      s += `<path d="M${fx} ${fy}L${r2(x)} ${r2(y)}" stroke="${ln}" stroke-width=".8" opacity=".7"/>`;
      s += `<path d="${rr(x - 3.6, y - 1, 7.2, 6.4, 2.4)}" fill="${['#f4b4a8', '#f6d98e', '#b9d98d', '#b7d8e0'][i % 4]}" stroke="${ln}" stroke-width="1"/>`;
    }
    s += `<circle cx="${fx}" cy="${fy}" r="3" fill="#fffaf0" stroke="${ln}" stroke-width="1.2"/>`;
    s += `</g>`;
    // near hills with round trees
    s += `<path d="M0 84Q90 64 200 76T420 72T640 80T860 70T1080 78T1280 70V150H0Z" fill="url(#${hill2})"/>`;
    for (const [x, y, r] of [[60, 74, 7], [76, 77, 5], [300, 70, 6], [560, 76, 5], [900, 68, 7], [918, 71, 5], [1120, 72, 6], [1236, 66, 6]]) {
      s += `<path d="M${x} ${y + r}V${y + r + 5}" stroke="${ln}" stroke-width="1.4"/><circle cx="${x}" cy="${y}" r="${r}" fill="#a9cd82" stroke="${ln}" stroke-width="1" opacity=".95"/><circle cx="${x - r * .35}" cy="${y - r * .35}" r="${r * .3}" fill="#fff" opacity=".45"/>`;
    }
    // fence line under the hills
    s += `<g opacity=".7">`;
    for (let x = 4; x < W; x += 18) s += `<path d="M${x} 112V97l3-3l3 3V112Z" fill="#fffaf0" stroke="${ln}" stroke-width=".9" stroke-linejoin="round"/>`;
    s += `<path d="M0 102H${W}M0 108H${W}" stroke="${ln}" stroke-width="1.2"/></g>`;
    s += `<path d="M0 112H${W}V150H0Z" fill="#e3edcc" opacity=".55"/>`;
    // soft blend into the dotted page
    const fade = uid('bf');
    s += `<defs>${lin(fade, [[0, '#e3edcc'], [1, PAGE, 0]])}</defs><rect y="112" width="${W}" height="80" fill="url(#${fade})"/>`;
    // grass band under the featured row (y 372..408)
    s += `<path d="M0 374${Array.from({ length: 64 }, (_, i) => `Q${i * 20 + 10} 368 ${i * 20 + 20} 374`).join('')}V410H0Z" fill="url(#${band})"/>`;
    s += `<path d="M0 374${Array.from({ length: 64 }, (_, i) => `Q${i * 20 + 10} 368 ${i * 20 + 20} 374`).join('')}" fill="none" stroke="#c6d7a5" stroke-width="1.4"/>`;
    for (let x = 30; x < W; x += 96) s += A.grassTuft(x, 408, .8, { color: '#a9c97f', color2: '#c3dc9e', line: '#86a865' });
    // flower verge along the bottom (y 700..720)
    s += `<path d="M0 704${Array.from({ length: 64 }, (_, i) => `Q${i * 20 + 10} 698 ${i * 20 + 20} 704`).join('')}V720H0Z" fill="url(#${grass})"/>`;
    s += `<path d="M0 704${Array.from({ length: 64 }, (_, i) => `Q${i * 20 + 10} 698 ${i * 20 + 20} 704`).join('')}" fill="none" stroke="#96b86e" stroke-width="1.3"/>`;
    const fc = [C.blush, C.cream, '#fbe08f', C.lilacLight];
    for (let i = 0, x = 14; x < W; i++, x += 37 + (i * 13) % 23) {
      if (i % 3 === 0) s += A.grassTuft(x, 718, .75, { color: '#9cc274', color2: '#b8d68e', line: '#7c9e5a' });
      else s += A.flower(x, 712 - (i % 2) * 2, 3.6, { petal: fc[i % 4], center: C.coin, sw: .7 });
    }
    // side vines peeking into the 24 px margins
    for (const [x, flip] of [[0, 1], [W, -1]]) {
      for (let k = 0; k < 4; k++) {
        const y = 170 + k * 120;
        s += `<path d="M${x} ${y - 30}Q${x + flip * 14} ${y} ${x} ${y + 40}" fill="none" stroke="#9bbb73" stroke-width="1.6" stroke-linecap="round"/>`;
        s += A.leaf(x + flip * 6, y - 6, 11, flip > 0 ? -30 : 210, { fill: '#bcd896', line: '#86a865', sw: .9 });
        s += A.leaf(x + flip * 7, y + 16, 10, flip > 0 ? 30 : 150, { fill: '#a9cd82', line: '#86a865', sw: .9 });
        if (k % 2 === 0) s += A.flower(x + flip * 12, y + 4, 4, { petal: fc[k % 4], center: C.coin, sw: .7 });
      }
    }
    return svg(W, H, s);
  }

  const api = { padded, sign, backBtn, chipRecent, chipWallet, AWN, awning, frameWood, note, ticket, TAG, tag, lockFence, lockBadge, goBtn, sectionSign, garland, speech, background, PAGE, HOLE };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.Lobby = api;
})(typeof window !== 'undefined' ? window : globalThis);
