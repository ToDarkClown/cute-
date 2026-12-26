/**
 * Generates standalone double-clickable offline HTML atlas:
 *   design/garden-guard/m45-gemini/fun_curio_road_atlas.html
 * Embeds fun_curio_road_library.json directly so file:// double-click works with zero server.
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const data = fs.readFileSync(path.join(__dirname, 'fun_curio_road_library.json'), 'utf8').trim();
const outPath = path.join(__dirname, 'fun_curio_road_atlas.html');

const html = `<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>守住萝卜田 · 趣味与奇物道路设计图鉴（40原型 / 60候选）</title>
<style>
:root{color-scheme:light;--ink:#20362f;--sub:#52665c;--line:#cfd5c3;--bg:#eceee3;--paper:#faf9f1;--pine:#243d35;--green:#325c47;--ochre:#b87836;--warn:#a63d28;font-family:"Segoe UI","Microsoft YaHei",sans-serif;font-size:13px;color:var(--ink);background:var(--bg)}
*{box-sizing:border-box}[hidden]{display:none!important}body{margin:0;line-height:1.45}
header{background:var(--pine);color:#f9f6ea;border-bottom:3px solid #b68b4d;padding:12px 18px;display:flex;align-items:center;justify-content:space-between;gap:12px;flex-wrap:wrap}
header h1{margin:0;font-size:19px;letter-spacing:1px}header small{color:#cddac6;font-size:11.5px;display:block;margin-top:2px}
.head-tools{display:flex;gap:7px;flex-wrap:wrap;align-items:center}
button,select{font:inherit;color:var(--ink);border:1px solid #aeb8a2;background:#f8f9f0;border-radius:6px;padding:5px 10px;font-size:12px;font-weight:600;cursor:pointer}
button:hover,select:hover{background:#ebefe0;border-color:#688a6d}
button.primary,button.on{background:var(--green);border-color:var(--green);color:#fffdf6}
button.guess-on{background:#9f561a;border-color:#d89d50;color:#fff7e6}
main{max-width:1760px;margin:0 auto;padding:12px 16px 28px}
.bar{background:var(--paper);border:1px solid var(--line);border-radius:9px;padding:9px 12px;margin-bottom:10px;display:flex;align-items:center;justify-content:space-between;gap:10px;flex-wrap:wrap}
.filters{display:flex;gap:6px;flex-wrap:wrap;align-items:center}
.stats-pills{display:flex;gap:6px;flex-wrap:wrap;font-size:11.5px;color:var(--sub)}
.pill{padding:2px 8px;border-radius:11px;background:#e6eadb;color:var(--pine);font-weight:600}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(275px,1fr));gap:10px}
.card{background:var(--paper);border:1px solid var(--line);border-radius:9px;padding:7px;display:flex;flex-direction:column;gap:6px;transition:border-color .12s,box-shadow .12s}
.card:hover{border-color:#6c9174;box-shadow:0 3px 10px rgba(32,54,47,.08)}
.card-view{border:0;padding:0;background:none;width:100%;display:block;cursor:pointer}
.card canvas{width:100%;aspect-ratio:16/9;display:block;border-radius:6px;background:#d6dfc0}
.card-head{display:flex;align-items:center;justify-content:space-between;gap:6px}
.card-head strong{font-size:13.5px}
.tag{font-size:10.5px;padding:1px 6px;border-radius:8px;background:#ebeede;color:#395244;font-weight:600}
.tag.curio{background:#f5e5c9;color:#784514}.tag.fun{background:#dff0dd;color:#235733}.tag.var{background:#dcecf6;color:#1e5575}.tag.draft{background:#f7ded6;color:#8e2f1d}
.card-meta{font-size:11.5px;color:var(--sub);display:flex;justify-content:space-between;gap:6px}
.card-desc{font-size:11.5px;color:#4a5e54;min-height:32px}
.guess-cover{background:#f4ead4;border:1px dashed #c89652;border-radius:6px;padding:6px 8px;display:flex;align-items:center;justify-content:space-between;gap:6px;font-size:12px;color:#744615}
dialog{width:min(1360px,96vw);max-height:94vh;background:var(--paper);border:1px solid #9eae96;border-radius:11px;padding:12px 14px;color:var(--ink)}
dialog::backdrop{background:rgba(17,34,29,.74)}
.dlg-head{display:flex;align-items:center;justify-content:space-between;gap:10px;flex-wrap:wrap;margin-bottom:8px;border-bottom:1px solid var(--line);padding-bottom:7px}
.dlg-body{display:grid;grid-template-columns:minmax(0,1.45fr) 360px;gap:12px;align-items:start}
.dlg-canvas-wrap canvas{width:100%;aspect-ratio:16/9;display:block;border-radius:8px;border:1px solid var(--line);cursor:crosshair}
.dlg-tools{display:flex;gap:5px;flex-wrap:wrap;align-items:center;margin:7px 0}
.dlg-side{background:#f2f3e8;border:1px solid #d7dccb;border-radius:8px;padding:10px;max-height:72vh;overflow-y:auto;font-size:12px;display:flex;flex-direction:column;gap:8px}
.kv{display:grid;grid-template-columns:1fr 1fr;gap:5px}
.kv div{background:#fafaf2;border:1px solid #dde1d2;border-radius:5px;padding:4px 6px}
.kv span{display:block;font-size:10px;color:var(--sub)}
.kv b{font-size:12px}
.cmp-box{margin-top:8px;background:#eef2e4;border:1px solid var(--line);border-radius:7px;padding:8px}
.cmp-grid{display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-top:6px}
.cmp-grid canvas{width:100%;aspect-ratio:16/9;border-radius:6px;border:1px solid var(--line);display:block}
footer{text-align:center;font-size:11.5px;color:#66786b;padding:14px 10px 24px}
@media(max-width:980px){.dlg-body{grid-template-columns:1fr}.cmp-grid{grid-template-columns:1fr}}
</style>
</head>
<body>
<header>
  <div>
    <h1>守住萝卜田 · 趣味与奇物道路设计图鉴</h1>
    <small id="subhead">离线双击可用 · 15×8 严格横纵道路 · 仅作 DOT 未来生成器输入建议，未改正式关表</small>
  </div>
  <div class="head-tools">
    <button id="guessToggle" type="button">隐藏标题猜图（纯轮廓测试）</button>
    <button id="revealAllBtn" type="button" hidden>全部揭晓答案</button>
    <label style="font-size:12px;color:#dbe6d6">实景底图
      <select id="globalRegion">
        <option value="blueprint">纯骨架手账图</option>
        <option value="spring">春芽萝卜田实景</option>
        <option value="summer">盛夏溪谷实景</option>
        <option value="autumn">金秋丰收镇实景</option>
        <option value="forest">萤火幽林实景</option>
        <option value="snow">冬雪山谷实景</option>
        <option value="ancient">远古萝卜之森实景</option>
      </select>
    </label>
    <button id="exportFiltered" type="button" class="primary">导出当前筛选 JSON ↓</button>
  </div>
</header>

<main>
  <section class="bar">
    <div class="filters">
      <select id="viewScope">
        <option value="prototypes">40 个正式原型</option>
        <option value="candidates" selected>全部 60 套候选（原型 + 变体）</option>
        <option value="variants">仅看 20 套战术变体</option>
        <option value="archived">草稿与淘汰归档（9 项）</option>
      </select>
      <select id="fltCat">
        <option value="">全部题材类别</option>
        <option value="animal">萌宠动物</option>
        <option value="harvest">田园蔬果</option>
        <option value="celestial">星月符号</option>
        <option value="curio">奇物器皿</option>
        <option value="festive">季节庆典</option>
        <option value="pattern">几何迷宫</option>
      </select>
      <select id="fltTier">
        <option value="">趣味 + 奇物</option>
        <option value="fun">趣味轮廓</option>
        <option value="curio">奇物轮廓</option>
      </select>
      <select id="fltOrigin">
        <option value="">全部来源</option>
        <option value="M45-Gemini">本轮新增原创 (FC)</option>
        <option value="M3A">M3A 保留经典</option>
        <option value="M3B2">M3B2 审核保留</option>
      </select>
      <select id="fltRegion">
        <option value="">适配任意区域</option>
        <option value="spring">春芽萝卜田</option>
        <option value="summer">盛夏溪谷</option>
        <option value="autumn">金秋丰收镇</option>
        <option value="forest">萤火幽林</option>
        <option value="snow">冬雪山谷</option>
        <option value="ancient">远古萝卜之森</option>
      </select>
      <select id="fltMouths">
        <option value="">全部入口数</option>
        <option value="1">单入口</option>
        <option value="2">双入口</option>
      </select>
      <select id="fltSim">
        <option value="">全部近似族</option>
      </select>
    </div>
    <div class="stats-pills" id="statsBar"></div>
  </section>

  <section id="grid" class="grid"></section>
</main>

<dialog id="modal">
  <div class="dlg-head">
    <div><strong id="dlgTitle" style="font-size:16px"></strong> <span id="dlgBadge"></span></div>
    <div class="head-tools">
      <button id="prevBtn" type="button">← 上一张</button>
      <button id="nextBtn" type="button">下一张 →</button>
      <button id="exportOneBtn" type="button">导出单图 JSON</button>
      <button id="closeBtn" type="button" class="primary">关闭 ×</button>
    </div>
  </div>
  <div class="dlg-body">
    <div class="dlg-canvas-wrap">
      <canvas id="detailCanvas" width="960" height="540"></canvas>
      <div class="dlg-tools">
        <button id="tArrows" type="button" class="on">道路方向</button>
        <button id="tWalkers" type="button" class="on">走线动画</button>
        <button id="tDeploy" type="button">部署空间与强区</button>
        <button id="tProbe" type="button">射程探针</button>
        <select id="probeRad">
          <option value="1.1">近 1.1 格</option>
          <option value="2.2" selected>中 2.2 格</option>
          <option value="3.3">远 3.3 格</option>
        </select>
        <select id="dlgRegion">
          <option value="blueprint">纯骨架</option>
          <option value="spring">春芽实景</option>
          <option value="summer">盛夏实景</option>
          <option value="autumn">金秋实景</option>
          <option value="forest">幽林实景</option>
          <option value="snow">冬雪实景</option>
          <option value="ancient">古森实景</option>
        </select>
        <button id="tCompare" type="button">原型 / 变体对比</button>
      </div>
      <div id="probeReadout" style="font-size:12px;color:#4a6156">点地图空地移动射程探针；切换区域下拉可预览真实 B2 地表与道路贴图。</div>
      <div id="cmpBox" class="cmp-box" hidden>
        <div style="display:flex;justify-content:space-between;align-items:center">
          <strong id="cmpTitle">原型与变体几何对比</strong>
          <small id="cmpNote"></small>
        </div>
        <div class="cmp-grid">
          <div><small id="cmpLeftLbl">原型</small><canvas id="cmpLeft" width="640" height="360"></canvas></div>
          <div><small id="cmpRightLbl">变体</small><canvas id="cmpRight" width="640" height="360"></canvas></div>
        </div>
      </div>
    </div>
    <aside class="dlg-side" id="dlgSide"></aside>
  </div>
</dialog>

<footer>守住萝卜田 · M4/M5 趣味与奇物道路设计库 | 所有坐标兼容 M3A A4.1（15×8 格，零基格号 15y+x），独立预览，不写入生产关表。</footer>

<script>
'use strict';
const LIB = ${data};
const CAT_NAMES = { animal:'萌宠动物', harvest:'田园蔬果', celestial:'星月符号', curio:'奇物器皿', festive:'季节庆典', pattern:'几何迷宫' };
const REG_NAMES = { spring:'春芽萝卜田', summer:'盛夏溪谷', autumn:'金秋丰收镇', forest:'萤火幽林', snow:'冬雪山谷', ancient:'远古萝卜之森' };
const REG_BG = {
  spring: { bg:'../../../game/assets/garden_guard_s7_4/spring/ground.png', road:'../../../game/assets/garden_guard_s7_4/spring/road_tile.png', edge:'../../../game/assets/garden_guard_s7_4/spring/road_shoulder_tile.png', home:'../../../game/assets/garden_guard_s7_4/landmark_homes/assets/spring/default.png', shade:'#d3e4b8' },
  summer: { bg:'../../../game/assets/garden_guard_s7_4/summer/ground.png', road:'../../../game/assets/garden_guard_s7_4/summer/road_tile.png', edge:'../../../game/assets/garden_guard_s7_4/summer/road_shoulder_tile.png', home:'../../../game/assets/garden_guard_s7_4/landmark_homes/assets/summer/default.png', shade:'#bfe0cf' },
  autumn: { bg:'../../../game/assets/garden_guard_s7_4/autumn/ground.png', road:'../../../game/assets/garden_guard_s7_4/autumn/road_tile.png', edge:'../../../game/assets/garden_guard_s7_4/autumn/road_shoulder_tile.png', home:'../../../game/assets/garden_guard_s7_4/landmark_homes/assets/autumn/default.png', shade:'#ebd4ab' },
  forest: { bg:'../../../game/assets/garden_guard_s7_4/forest/ground.png', road:'../../../game/assets/garden_guard_s7_4/forest/road_tile.png', edge:'../../../game/assets/garden_guard_s7_4/forest/road_shoulder_tile.png', home:'../../../game/assets/garden_guard_s7_4/landmark_homes/assets/forest/default.png', shade:'#7a9483' },
  snow:   { bg:'../../../game/assets/garden_guard_s7_4/snow/ground.png', road:'../../../game/assets/garden_guard_s7_4/snow/road_tile.png', edge:'../../../game/assets/garden_guard_s7_4/snow/road_shoulder_tile.png', home:'../../../game/assets/garden_guard_s7_4/landmark_homes/assets/snow/default.png', shade:'#dce4ef' },
  ancient:{ bg:'../../../game/assets/garden_guard_s7_4/ancient/ground.png', road:'../../../game/assets/garden_guard_s7_4/ancient/road_tile.png', edge:'../../../game/assets/garden_guard_s7_4/ancient/road_shoulder_tile.png', home:'../../../game/assets/garden_guard_s7_4/landmark_homes/assets/ancient/default.png', shade:'#9ab0a7' }
};
const $ = id => document.getElementById(id);
const world = ([x, y]) => [60 + 56 * x, 88 + 56 * y];
const cellOf = ([x, y]) => 15 * y + x;
const xyOf = k => [k % 15, Math.floor(k / 15)];
const protoById = Object.fromEntries(LIB.prototypes.map(p => [p.id, p]));
const imgs = new Map();

function loadImg(url) {
  if (!url) return null;
  let o = imgs.get(url);
  if (!o) {
    o = { im: new Image(), ok: false };
    imgs.set(url, o);
    o.im.onload = () => { o.ok = true; renderAllCanvases(); };
    o.im.src = url;
  }
  return o.ok ? o.im : null;
}

function expandPath(pts) {
  const out = [pts[0]];
  for (const [a, b] of pts.slice(1)) {
    let [x, y] = out[out.length - 1];
    while (x !== a || y !== b) {
      if (a !== x) x += Math.sign(a - x);
      else y += Math.sign(b - y);
      out.push([x, y]);
    }
  }
  return out;
}

const state = {
  guessMode: false,
  revealed: new Set(),
  items: [],
  curIndex: 0,
  arrows: true,
  walkers: true,
  deploy: false,
  probe: false,
  compare: false,
  probeCell: null,
  animT: 0
};

function drawRoadCanvas(cv, rec, opts = {}) {
  const ctx = cv.getContext('2d');
  ctx.setTransform(cv.width / 960, 0, 0, cv.height / 540, 0, 0);
  ctx.clearRect(0, 0, 960, 540);
  const reg = opts.region || $('globalRegion').value || 'blueprint';
  const rMeta = REG_BG[reg];
  const isReal = Boolean(rMeta);
  const lite = ['forest', 'ancient'].includes(reg);

  if (isReal) {
    ctx.fillStyle = rMeta.shade;
    ctx.fillRect(0, 0, 960, 540);
    const bgIm = loadImg(rMeta.bg);
    if (bgIm) ctx.drawImage(bgIm, 0, 0, 960, 540);
  } else {
    ctx.fillStyle = rec.tier === 'curio' ? '#f2e6c9' : '#dae6c4';
    ctx.fillRect(0, 0, 960, 540);
    ctx.strokeStyle = 'rgba(30,68,54,0.10)';
    ctx.lineWidth = 1;
    for (let k = 0; k < 120; k++) {
      const [x, y] = world(xyOf(k));
      ctx.strokeRect(x - 28, y - 28, 56, 56);
    }
  }

  const paths = rec.paths || [];
  const lanes = paths.map(expandPath);
  const roadSet = new Set(lanes.flat().map(cellOf));
  const homeXy = rec.recommended_home?.xy;
  const homeCell = homeXy ? cellOf(homeXy) : -1;

  // Deployable overlay
  if (opts.deploy) {
    for (let k = 0; k < 120; k++) {
      if (roadSet.has(k) || k === homeCell) continue;
      const [x, y] = world(xyOf(k));
      ctx.fillStyle = 'rgba(78, 168, 112, 0.22)';
      ctx.fillRect(x - 25, y - 25, 50, 50);
    }
    for (const pk of rec.metrics?.defense_pockets || []) {
      const [x, y] = world(pk.xy);
      ctx.fillStyle = 'rgba(36, 134, 146, 0.45)';
      ctx.strokeStyle = '#185e68';
      ctx.lineWidth = 2;
      ctx.fillRect(x - 24, y - 24, 48, 48);
      ctx.strokeRect(x - 24, y - 24, 48, 48);
    }
  }

  // Diff highlight
  if (opts.diffCells) {
    for (const k of opts.diffCells) {
      const [x, y] = world(xyOf(k));
      ctx.fillStyle = opts.diffFill || 'rgba(210, 74, 40, 0.30)';
      ctx.fillRect(x - 26, y - 26, 52, 52);
    }
  }

  // Road strokes
  const p2d = new Path2D();
  for (const pts of paths) {
    const wpts = pts.map(world);
    const [sx, sy] = pts[0];
    if (sx === 0) wpts.unshift([-8, wpts[0][1]]);
    else if (sx === 14) wpts.unshift([968, wpts[0][1]]);
    else if (sy === 0) wpts.unshift([wpts[0][0], -8]);
    else if (sy === 7) wpts.unshift([wpts[0][0], 548]);
    wpts.forEach(([x, y], i) => i ? p2d.lineTo(x, y) : p2d.moveTo(x, y));
  }
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';
  if (isReal) {
    const eIm = loadImg(rMeta.edge), rIm = loadImg(rMeta.road);
    ctx.strokeStyle = eIm ? ctx.createPattern(eIm, 'repeat') : '#9d8962';
    ctx.lineWidth = 56; ctx.stroke(p2d);
    ctx.strokeStyle = rIm ? ctx.createPattern(rIm, 'repeat') : '#e5d4b0';
    ctx.lineWidth = 48; ctx.stroke(p2d);
  } else {
    ctx.strokeStyle = 'rgba(44,64,54,0.18)'; ctx.lineWidth = 48; ctx.stroke(p2d);
    ctx.strokeStyle = '#b9834e'; ctx.lineWidth = 42; ctx.stroke(p2d);
    ctx.strokeStyle = '#fff0c4'; ctx.lineWidth = 35; ctx.stroke(p2d);
  }

  // Arrows
  if (opts.arrows !== false) {
    ctx.save();
    ctx.strokeStyle = lite ? '#f4e7c6' : '#8f5626';
    ctx.lineWidth = 3;
    const seen = new Set();
    for (const lane of lanes) {
      for (let i = 0; i + 1 < lane.length; i += 2) {
        const a = lane[i], b = lane[i + 1], k = cellOf(a) + '_' + cellOf(b);
        if (seen.has(k)) continue; seen.add(k);
        const [x1, y1] = world(a), [x2, y2] = world(b);
        ctx.save();
        ctx.translate((x1 + x2) / 2, (y1 + y2) / 2);
        ctx.rotate(Math.atan2(y2 - y1, x2 - x1));
        ctx.beginPath(); ctx.moveTo(-5, -5); ctx.lineTo(3, 0); ctx.lineTo(-5, 5); ctx.stroke();
        ctx.restore();
      }
    }
    ctx.restore();
  }

  // Home reserve
  if (homeXy) {
    const [hx, hy] = world(homeXy);
    if (isReal && loadImg(rMeta.home)) {
      ctx.drawImage(loadImg(rMeta.home), hx - 40, hy - 44, 80, 74);
    } else {
      ctx.save();
      ctx.fillStyle = rec.recommended_home?.strict_apron_ok === false ? '#fce2d8' : '#e6f4da';
      ctx.strokeStyle = rec.recommended_home?.strict_apron_ok === false ? '#b53922' : '#245946';
      ctx.lineWidth = 3; ctx.setLineDash([5, 3]);
      ctx.beginPath(); ctx.roundRect(hx - 19, hy - 19, 38, 38, 6); ctx.fill(); ctx.stroke();
      ctx.restore();
    }
  }

  // Entrances & Terminal
  const laneCols = ['#d95328', '#2368a8', '#834696'];
  paths.forEach((pts, li) => {
    const [sx, sy] = world(pts[0]);
    ctx.save();
    ctx.beginPath(); ctx.arc(sx, sy, opts.mini ? 14 : 16, 0, Math.PI * 2);
    ctx.fillStyle = laneCols[li % laneCols.length]; ctx.fill();
    ctx.strokeStyle = '#fffdf6'; ctx.lineWidth = 3; ctx.stroke();
    ctx.fillStyle = '#fff'; ctx.font = 'bold 13px sans-serif'; ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
    ctx.fillText(String(li + 1), sx, sy + 0.5);
    ctx.restore();
  });
  const [tx, ty] = world(paths[0][paths[0].length - 1]);
  ctx.save();
  ctx.beginPath(); ctx.arc(tx, ty, opts.mini ? 15 : 17, 0, Math.PI * 2);
  ctx.fillStyle = '#155748'; ctx.fill();
  ctx.strokeStyle = '#fffdf6'; ctx.lineWidth = 3; ctx.stroke();
  ctx.fillStyle = '#fffbe8'; ctx.font = 'bold 12px "Microsoft YaHei",sans-serif'; ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
  ctx.fillText('仓', tx, ty + 0.5);
  ctx.restore();

  // Animated walkers
  if (opts.walkers) {
    lanes.forEach((lane, li) => {
      const steps = lane.length - 1;
      const posF = (state.animT * 5.2) % steps;
      const i0 = Math.floor(posF), frac = posF - i0;
      const a = world(lane[i0]), b = world(lane[Math.min(steps, i0 + 1)]);
      const wx = a[0] + (b[0] - a[0]) * frac, wy = a[1] + (b[1] - a[1]) * frac;
      ctx.save();
      ctx.beginPath(); ctx.arc(wx, wy, 9, 0, Math.PI * 2);
      ctx.fillStyle = laneCols[li % laneCols.length]; ctx.fill();
      ctx.strokeStyle = '#fff'; ctx.lineWidth = 2.5; ctx.stroke();
      ctx.restore();
    });
  }

  // Range probe
  if (opts.probe && state.probeCell != null) {
    const pxy = xyOf(state.probeCell), [px, py] = world(pxy), rTiles = Number($('probeRad').value);
    const hits = new Set();
    const runs = lanes.map(lane => {
      let inside = false, n = 0;
      for (const pt of lane) {
        const ok = (pt[0] - pxy[0]) ** 2 + (pt[1] - pxy[1]) ** 2 <= rTiles * rTiles;
        if (ok) { hits.add(cellOf(pt)); if (!inside) n++; }
        inside = ok;
      }
      return n;
    });
    ctx.save();
    ctx.beginPath(); ctx.arc(px, py, rTiles * 56, 0, Math.PI * 2);
    ctx.fillStyle = 'rgba(255, 244, 170, 0.24)'; ctx.fill();
    ctx.strokeStyle = '#185c4b'; ctx.lineWidth = 2.2; ctx.setLineDash([6, 5]); ctx.stroke();
    ctx.restore();
    for (const hk of hits) {
      const [hx, hy] = world(xyOf(hk));
      ctx.beginPath(); ctx.arc(hx, hy, 8, 0, Math.PI * 2); ctx.fillStyle = '#f5ae28'; ctx.fill();
    }
    ctx.beginPath(); ctx.arc(px, py, 11, 0, Math.PI * 2); ctx.fillStyle = '#135746'; ctx.fill();
    ctx.strokeStyle = '#fff'; ctx.lineWidth = 2.5; ctx.stroke();
    $('probeReadout').textContent = \`探针格 \${state.probeCell} (\${pxy[0]+1}列\${pxy[1]+1}行) · 半径 \${rTiles}格：覆盖 \${hits.size} 个独立路格 · 各路进圈次数 [\${runs.join(' / ')}]\`;
  }
}

function getFilteredList() {
  const scope = $('viewScope').value;
  if (scope === 'archived') return LIB.draft_or_retired.map(x => ({ ...x, _archived: true, metrics: x.metrics || {} }));
  const baseList = scope === 'prototypes'
    ? LIB.prototypes
    : scope === 'variants'
      ? LIB.candidates.filter(c => c.is_variant)
      : LIB.candidates;
  const cat = $('fltCat').value, tier = $('fltTier').value, orig = $('fltOrigin').value, reg = $('fltRegion').value, mths = $('fltMouths').value, sim = $('fltSim').value;
  return baseList.filter(item => {
    const p = item.prototype_id ? protoById[item.prototype_id] : item;
    if (cat && (item.category || p?.category) !== cat) return false;
    if (tier && (item.tier || p?.tier) !== tier) return false;
    if (orig) {
      const o = p?.origin || item.origin || '';
      if (orig === 'M3A' && !o.startsWith('M3A')) return false;
      if (orig === 'M3B2' && o !== 'M3B2') return false;
      if (orig === 'M45-Gemini' && o !== 'M45-Gemini') return false;
    }
    if (reg && !(item.suitable_regions || p?.suitable_regions || []).includes(reg)) return false;
    if (mths && String((item.paths || []).length) !== mths) return false;
    if (sim && (item.similarity_family || p?.similarity_family) !== sim) return false;
    return true;
  });
}

function renderGrid() {
  state.items = getFilteredList();
  const s = LIB.summary;
  $('statsBar').innerHTML = \`
    <span class="pill">原有统计：M3A \${s.existing_inventory_audit.m3a_fun_curio_count} + M3B2 \${s.existing_inventory_audit.m3b2_z_draft_count}</span>
    <span class="pill">本库正式原型：\${s.qualified_prototypes}</span>
    <span class="pill">合格候选：\${s.qualified_candidates}（唯一指纹 \${s.unique_fingerprints}）</span>
    <span class="pill">当前显示：\${state.items.length}</span>\`;

  const grid = $('grid');
  grid.replaceChildren();
  state.items.forEach((rec, i) => {
    const key = rec.candidate_id || rec.id;
    const isHidden = state.guessMode && !state.revealed.has(key);
    const card = document.createElement('article');
    card.className = 'card';
    const btn = document.createElement('button');
    btn.className = 'card-view';
    btn.type = 'button';
    btn.onclick = () => openDetail(i);
    const cv = document.createElement('canvas');
    cv.width = 480; cv.height = 270;
    cv.dataset.idx = String(i);
    btn.append(cv);
    card.append(btn);

    if (isHidden) {
      const box = document.createElement('div');
      box.className = 'guess-cover';
      box.innerHTML = \`<span>猜猜这条路是什么轮廓？(#\${i+1})</span>\`;
      const rev = document.createElement('button');
      rev.type = 'button'; rev.textContent = '揭晓';
      rev.onclick = () => { state.revealed.add(key); renderGrid(); };
      box.append(rev);
      card.append(box);
    } else {
      const p = rec.prototype_id ? protoById[rec.prototype_id] : rec;
      const head = document.createElement('div');
      head.className = 'card-head';
      const badgeCls = rec._archived ? 'draft' : (rec.is_variant ? 'var' : (rec.tier || p?.tier || 'fun'));
      const badgeTxt = rec._archived ? (rec.status === 'retired' ? '淘汰' : '草稿') : (rec.is_variant ? '变体' : (rec.tier === 'curio' ? '奇物' : '趣味'));
      head.innerHTML = \`<strong>\${rec.name}</strong><span><span class="tag \${badgeCls}">\${badgeTxt}</span> <span class="tag">\${rec.candidate_id || rec.id}</span></span>\`;
      const meta = document.createElement('div');
      meta.className = 'card-meta';
      const lens = (rec.metrics?.lengths || []).join('/');
      const wt = rec.recommended_weight != null ? \`权重 \${rec.recommended_weight}\` : '';
      meta.innerHTML = \`<span>\${(rec.paths||[]).length}口 · \${lens}步 · 路\${rec.metrics?.road_cells || '?'}格</span><span>\${wt}</span>\`;
      const desc = document.createElement('div');
      desc.className = 'card-desc';
      desc.textContent = rec._archived ? rec.audit_reason : (rec.is_variant ? rec.variant_note : (p?.silhouette_recognition || ''));
      card.append(head, meta, desc);
    }
    grid.append(card);
  });
  renderAllCanvases();
}

function renderAllCanvases() {
  document.querySelectorAll('#grid canvas').forEach(cv => {
    const rec = state.items[Number(cv.dataset.idx)];
    if (rec) drawRoadCanvas(cv, rec, { mini: true, arrows: true });
  });
  if ($('modal').open) drawDetailModal();
}

function openDetail(i) {
  state.curIndex = i;
  const rec = state.items[i];
  const p = rec.prototype_id ? protoById[rec.prototype_id] : rec;
  state.probeCell = rec.metrics?.defense_pockets?.[0]?.cell ?? null;
  $('dlgRegion').value = $('globalRegion').value;
  $('modal').showModal();
  renderDetailSide(rec, p);
  drawDetailModal();
}

function renderDetailSide(rec, p) {
  const hidden = state.guessMode && !state.revealed.has(rec.candidate_id || rec.id);
  $('dlgTitle').textContent = hidden ? '【猜图模式 · 点击右侧或主栏揭晓】' : \`\${rec.candidate_id || rec.id} · \${rec.name}\`;
  $('dlgBadge').innerHTML = hidden ? '' : \`<span class="tag">\${CAT_NAMES[rec.category || p?.category] || '归档'}</span> <span class="tag">\${rec.similarity_family || p?.similarity_family || '—'}</span>\`;

  const side = $('dlgSide');
  if (hidden) {
    side.innerHTML = '<p>当前处于隐藏标题猜图模式。先看纯道路轮廓，再点击下方按钮揭晓。</p>';
    const b = document.createElement('button');
    b.className = 'primary'; b.textContent = '揭晓此图答案';
    b.onclick = () => { state.revealed.add(rec.candidate_id || rec.id); renderDetailSide(rec, p); renderGrid(); };
    side.append(b);
    return;
  }

  const m = rec.metrics || {};
  const regs = (rec.suitable_regions || p?.suitable_regions || []).map(r => REG_NAMES[r] || r).join('、') || '—';
  const ents = (rec.entrances || []).map(e => \`口\${e.lane+1}:格\${e.cell}(\${e.location==='border'?'边界':'内部'},\${e.direction})\`).join('；') || '—';
  const hm = rec.recommended_home ? \`格\${rec.recommended_home.cell} (\${rec.recommended_home.xy}) 朝\${rec.recommended_home.facing} · \${rec.recommended_home.strict_apron_ok ? '严格仓位OK' : '需适配仓口'}\` : '未配置';
  side.innerHTML = \`
    <div class="kv">
      <div><span>入口 / 步数</span><b>\${(rec.paths||[]).length}口 · \${(m.lengths||[]).join('/')}步</b></div>
      <div><span>占路 / 预留前空地</span><b>\${m.road_cells ?? '?'} / \${m.free_cells_before_scene ?? '?'}格</b></div>
      <div><span>推荐权重 / 近似族</span><b>\${rec.recommended_weight ?? '—'} · \${rec.similarity_family || p?.similarity_family || '—'}</b></div>
      <div><span>严格四向仓检查</span><b>\${m.strict_m45_home_ok ? '通过' : '需微调/单翼适配'}</b></div>
    </div>
    <div><b>入口与终点：</b>\${ents}；终点格 \${rec.terminal?.cell ?? '—'}</div>
    <div><b>建议仓位：</b>\${hm}</div>
    <div><b>轮廓识别说明：</b>\${p?.silhouette_recognition || rec.audit_reason || '—'}</div>
    <div><b>战术特点：</b>\${rec.is_variant ? rec.variant_note + '（基准：' + (p?.tactical_traits||'') + '）' : (p?.tactical_traits || '—')}</div>
    <div><b>适合区域与用途：</b>\${regs} · \${p?.recommended_usage || '—'}</div>
    <div><b>可变形范围：</b>\${p?.morph_range || '—'}</div>
    <div><b>已知风险：</b>\${(p?.known_risks || rec.geometry_errors || ['无']).join('；')}</div>
    <details><summary>绝对道路折点坐标（兼容 M3A JSON）</summary><pre style="font-size:11px;white-space:pre-wrap;background:#fafaf2;padding:6px;border-radius:5px">\${JSON.stringify(rec.paths)}</pre></details>
  \`;
}

function drawDetailModal() {
  const rec = state.items[state.curIndex];
  if (!rec) return;
  drawRoadCanvas($('detailCanvas'), rec, {
    region: $('dlgRegion').value,
    arrows: state.arrows,
    walkers: state.walkers,
    deploy: state.deploy,
    probe: state.probe
  });
  const p = rec.prototype_id ? protoById[rec.prototype_id] : rec;
  const pid = rec.prototype_id || rec.id;
  const sibling = rec.is_variant ? p : LIB.candidates.find(c => c.is_variant && c.prototype_id === pid);
  $('tCompare').disabled = !sibling;
  $('tCompare').title = sibling ? '对比基准原型与战术变体的道路几何差异' : '该原型目前无配对变体';
  $('cmpBox').hidden = !state.compare || !sibling;
  if (state.compare && sibling) {
    const leftRec = rec.is_variant ? p : rec;
    const rightRec = rec.is_variant ? rec : sibling;
    const lCells = new Set(leftRec.paths.flatMap(expandPath).map(cellOf));
    const rCells = new Set(rightRec.paths.flatMap(expandPath).map(cellOf));
    const onlyL = new Set([...lCells].filter(k => !rCells.has(k)));
    const onlyR = new Set([...rCells].filter(k => !lCells.has(k)));
    $('cmpTitle').textContent = \`原型 vs 变体对比（重叠度 \${Math.round((rightRec.geometric_overlap_with_base || 0) * 100)}% · 变体权重 \${rightRec.recommended_weight}）\`;
    $('cmpNote').textContent = rightRec.variant_note || '';
    $('cmpLeftLbl').textContent = \`基准原型：\${leftRec.name}（\${(leftRec.metrics?.lengths||[]).join('/')}步）\`;
    $('cmpRightLbl').textContent = \`战术变体：\${rightRec.name}（\${(rightRec.metrics?.lengths||[]).join('/')}步）\`;
    drawRoadCanvas($('cmpLeft'), leftRec, { region: $('dlgRegion').value, arrows: true, diffCells: onlyL, diffFill: 'rgba(206,68,38,0.28)' });
    drawRoadCanvas($('cmpRight'), rightRec, { region: $('dlgRegion').value, arrows: true, diffCells: onlyR, diffFill: 'rgba(38,156,92,0.28)' });
  }
}

function downloadJson(name, obj) {
  const a = document.createElement('a');
  a.download = name;
  a.href = URL.createObjectURL(new Blob([JSON.stringify(obj, null, 2)], { type: 'application/json' }));
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 1500);
}

// Init similarity family options
const sims = [...new Set(LIB.prototypes.map(p => p.similarity_family))].sort();
sims.forEach(s => { const o = document.createElement('option'); o.value = s; o.textContent = s; $('fltSim').append(o); });

['viewScope','fltCat','fltTier','fltOrigin','fltRegion','fltMouths','fltSim'].forEach(id => $(id).onchange = renderGrid);
$('globalRegion').onchange = renderAllCanvases;
$('dlgRegion').onchange = drawDetailModal;
$('probeRad').onchange = drawDetailModal;
$('guessToggle').onclick = () => {
  state.guessMode = !state.guessMode;
  state.revealed.clear();
  $('guessToggle').classList.toggle('guess-on', state.guessMode);
  $('guessToggle').textContent = state.guessMode ? '退出猜图模式（显示标题）' : '隐藏标题猜图（纯轮廓测试）';
  $('revealAllBtn').hidden = !state.guessMode;
  renderGrid();
};
$('revealAllBtn').onclick = () => {
  state.items.forEach(r => state.revealed.add(r.candidate_id || r.id));
  renderGrid();
};
$('tArrows').onclick = () => { state.arrows = !state.arrows; $('tArrows').classList.toggle('on', state.arrows); drawDetailModal(); };
$('tWalkers').onclick = () => { state.walkers = !state.walkers; $('tWalkers').classList.toggle('on', state.walkers); drawDetailModal(); };
$('tDeploy').onclick = () => { state.deploy = !state.deploy; $('tDeploy').classList.toggle('on', state.deploy); drawDetailModal(); };
$('tProbe').onclick = () => { state.probe = !state.probe; $('tProbe').classList.toggle('on', state.probe); drawDetailModal(); };
$('tCompare').onclick = () => { state.compare = !state.compare; $('tCompare').classList.toggle('on', state.compare); drawDetailModal(); };
$('detailCanvas').onclick = e => {
  const b = e.currentTarget.getBoundingClientRect();
  const x = Math.round((((e.clientX - b.left) / b.width) * 960 - 60) / 56);
  const y = Math.round((((e.clientY - b.top) / b.height) * 540 - 88) / 56);
  if (x >= 0 && x < 15 && y >= 0 && y < 8) {
    state.probe = true; $('tProbe').classList.add('on');
    state.probeCell = 15 * y + x;
    drawDetailModal();
  }
};
$('prevBtn').onclick = () => openDetail((state.curIndex - 1 + state.items.length) % state.items.length);
$('nextBtn').onclick = () => openDetail((state.curIndex + 1) % state.items.length);
$('closeBtn').onclick = () => $('modal').close();
$('exportOneBtn').onclick = () => {
  const r = state.items[state.curIndex];
  if (r) downloadJson((r.candidate_id || r.id) + '.json', r);
};
$('exportFiltered').onclick = () => downloadJson('fun-curio-filtered-' + state.items.length + '.json', { schema: LIB.schema, count: state.items.length, records: state.items });

setInterval(() => {
  if ($('modal').open && state.walkers) {
    state.animT += 0.05;
    drawDetailModal();
  }
}, 50);

renderGrid();
</script>
</body>
</html>
`;

fs.writeFileSync(outPath, html, 'utf8');
console.log(`Generated ${path.relative(path.resolve(__dirname, '../../..'), outPath)} (${fs.statSync(outPath).size} bytes)`);
