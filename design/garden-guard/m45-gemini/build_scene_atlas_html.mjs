/**
 * Generates standalone double-clickable offline HTML scene cluster atlas:
 *   design/garden-guard/m45-gemini/six_zone_scene_atlas.html
 * Renders all 48 real B2 scene cluster recipes using actual repo PNG assets via relative paths.
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const jsonPath = path.join(__dirname, 'six_zone_scene_clusters.json');
const outPath = path.join(__dirname, 'six_zone_scene_atlas.html');
const data = fs.readFileSync(jsonPath, 'utf8').trim();

const html = `<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>守住萝卜田 · 六区 B2 景群组合设计图鉴（48 组真实素材配方）</title>
<style>
:root{color-scheme:light;--ink:#20362f;--sub:#52665c;--line:#cfd5c3;--bg:#eceee3;--paper:#faf9f1;--pine:#243d35;--green:#325c47;--ochre:#b87836;font-family:"Segoe UI","Microsoft YaHei",sans-serif;font-size:13px;color:var(--ink);background:var(--bg)}
*{box-sizing:border-box}[hidden]{display:none!important}body{margin:0;line-height:1.45}
header{background:var(--pine);color:#f9f6ea;border-bottom:3px solid #b68b4d;padding:12px 18px;display:flex;align-items:center;justify-content:space-between;gap:12px;flex-wrap:wrap}
header h1{margin:0;font-size:19px;letter-spacing:1px}header small{color:#cddac6;font-size:11.5px;display:block;margin-top:2px}
button,select{font:inherit;color:var(--ink);border:1px solid #aeb8a2;background:#f8f9f0;border-radius:6px;padding:5px 10px;font-size:12px;font-weight:600;cursor:pointer}
button:hover,select:hover{background:#ebefe0;border-color:#688a6d}
button.on,button.primary{background:var(--green);border-color:var(--green);color:#fffdf6}
main{max-width:1760px;margin:0 auto;padding:12px 16px 28px}
.zone-tabs{display:grid;grid-template-columns:repeat(7,minmax(0,1fr));gap:6px;margin-bottom:10px}
.zone-btn{display:flex;align-items:center;justify-content:center;gap:6px;padding:8px 6px;border-radius:8px;background:var(--paper);border:1px solid var(--line);font-size:12.5px}
.zone-btn i{width:10px;height:10px;border-radius:50%;display:inline-block;box-shadow:0 0 0 1px rgba(0,0,0,.2)}
.zone-btn.on{background:var(--green);color:#fff;border-color:var(--green)}
.bar{background:var(--paper);border:1px solid var(--line);border-radius:9px;padding:9px 12px;margin-bottom:10px;display:flex;align-items:center;justify-content:space-between;gap:10px;flex-wrap:wrap}
.tools{display:flex;gap:6px;flex-wrap:wrap;align-items:center}
.zone-guide{font-size:12px;color:var(--sub);background:#eef2e4;border:1px solid var(--line);border-radius:7px;padding:7px 11px;margin-bottom:10px}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(320px,1fr));gap:11px}
.card{background:var(--paper);border:1px solid var(--line);border-radius:9px;padding:8px;display:flex;flex-direction:column;gap:6px}
.card:hover{border-color:#699072;box-shadow:0 3px 10px rgba(32,54,47,.08)}
.card-view{border:0;padding:0;background:none;width:100%;display:block;cursor:pointer}
.card canvas{width:100%;aspect-ratio:16/10;display:block;border-radius:6px;background:#ced8bc}
.card-head{display:flex;justify-content:space-between;align-items:center;gap:6px}
.card-head strong{font-size:14px}
.tag{font-size:10.5px;padding:1px 6px;border-radius:8px;background:#e8ece0;color:#344e40;font-weight:600}
.tag.hi{background:#f7dfd7;color:#8c2e1c}.tag.med{background:#f7ebd1;color:#7a4b12}.tag.lo{background:#dff1dc;color:#225632}
.tag.dyn{background:#dcecf6;color:#1d5473}
.card-meta{font-size:11.5px;color:var(--sub);display:flex;justify-content:space-between;gap:6px;flex-wrap:wrap}
.card-intent{font-size:11.5px;color:#465b51}
dialog{width:min(1340px,96vw);max-height:94vh;background:var(--paper);border:1px solid #9ead95;border-radius:11px;padding:12px 14px;color:var(--ink)}
dialog::backdrop{background:rgba(17,34,29,.74)}
.dlg-head{display:flex;justify-content:space-between;align-items:center;gap:8px;flex-wrap:wrap;border-bottom:1px solid var(--line);padding-bottom:7px;margin-bottom:9px}
.dlg-body{display:grid;grid-template-columns:minmax(0,1.25fr) 410px;gap:12px;align-items:start}
.dlg-left canvas{width:100%;aspect-ratio:16/10;display:block;border-radius:8px;border:1px solid var(--line)}
.dlg-side{background:#f2f3e8;border:1px solid #d7dccb;border-radius:8px;padding:10px;max-height:74vh;overflow-y:auto;font-size:12px;display:flex;flex-direction:column;gap:8px}
table{width:100%;border-collapse:collapse;font-size:11.5px}
th,td{padding:4px 5px;border-bottom:1px solid var(--line);text-align:left;vertical-align:top}
th{color:var(--sub);background:#eaece0}
footer{text-align:center;font-size:11.5px;color:#66786b;padding:14px 10px 24px}
@media(max-width:980px){.zone-tabs{grid-template-columns:repeat(3,1fr)}.dlg-body{grid-template-columns:1fr}}
</style>
</head>
<body>
<header>
  <div>
    <h1>守住萝卜田 · 六区 B2 景群组合设计图鉴</h1>
    <small>48 组真实素材景群配方（每区 8 组） · 保持真实原画体量与 B2 风格 · 双击离线可看真实贴图组合</small>
  </div>
  <div class="tools">
    <button id="toggleGrid" type="button">占格网格</button>
    <button id="toggleBbox" type="button">遮挡包围盒</button>
    <button id="toggleHooks" type="button" class="on">动态挂点示意</button>
    <button id="toggleGuard" type="button">大嘴守卫站位对照</button>
    <button id="exportJson" type="button" class="primary">导出当前筛选 JSON ↓</button>
  </div>
</header>

<main>
  <nav class="zone-tabs" id="zoneTabs"></nav>
  <div id="zoneGuide" class="zone-guide"></div>
  <section class="bar">
    <div class="tools">
      <select id="fltTier">
        <option value="">全部体量级别</option>
        <option value="主地标">主地标（大建筑/大农田）</option>
        <option value="次景群">次景群（树荫/工坊小院）</option>
        <option value="边景林群">边景林群（疏朗外围）</option>
        <option value="紧凑岛">紧凑岛（窄弯心低矮组）</option>
      </select>
      <select id="fltOcc">
        <option value="">全部遮挡等级</option>
        <option value="low">低遮挡 (low)</option>
        <option value="medium">中遮挡 (medium)</option>
        <option value="high">高遮挡 (high)</option>
      </select>
      <select id="fltDyn">
        <option value="">动态挂点：全部</option>
        <option value="yes">含动态挂点（松鼠/火把/萤火/花瓣/薄雾）</option>
        <option value="no">纯静态景群</option>
      </select>
    </div>
    <div class="tools" id="statsPills"></div>
  </section>
  <section id="grid" class="grid"></section>
</main>

<dialog id="modal">
  <div class="dlg-head">
    <div><strong id="dlgTitle" style="font-size:16px"></strong> <span id="dlgTags"></span></div>
    <div class="tools">
      <button id="prevBtn" type="button">← 上一组</button>
      <button id="nextBtn" type="button">下一组 →</button>
      <button id="closeBtn" type="button" class="primary">关闭 ×</button>
    </div>
  </div>
  <div class="dlg-body">
    <div class="dlg-left">
      <canvas id="detailCanvas" width="960" height="600"></canvas>
      <div class="tools" style="margin-top:8px">
        <button id="dGrid" type="button">占格框（红实体 / 蓝0格底饰）</button>
        <button id="dBbox" type="button">原画包围盒</button>
        <button id="dHooks" type="button" class="on">动态挂点</button>
        <button id="dGuard" type="button">周围试放大嘴守卫</button>
      </div>
    </div>
    <aside class="dlg-side" id="dlgSide"></aside>
  </div>
</dialog>

<footer>守住萝卜田 · 六区 B2 景群配方设计库 | 全部素材直接读取自 game/assets/ 真实登记 PNG，未新增未经授权原画。</footer>

<script>
'use strict';
const LIB = ${data};
const ZONE_ORDER = ['spring','summer','autumn','forest','snow','ancient'];
const ZONE_COLORS = { spring:'#e898ac', summer:'#82c5ab', autumn:'#e8b256', forest:'#558868', snow:'#9ec2df', ancient:'#8f9c7f' };
const GUARD_PATH = '../../../game/assets/brown_bunny/Creatures Animated/Big Mouth/BigMouth_idle.png';
const $ = id => document.getElementById(id);
const resUrl = p => '../../../game/' + p.slice(6);
const imgs = new Map();

function loadImg(url) {
  if (!url) return null;
  let o = imgs.get(url);
  if (!o) {
    o = { im: new Image(), ok: false };
    imgs.set(url, o);
    o.im.onload = () => { o.ok = true; paintAll(); };
    o.im.src = url;
  }
  return o.ok ? o.im : null;
}

const state = {
  region: 'all',
  grid: false,
  bbox: false,
  hooks: true,
  guard: false,
  items: [],
  curIndex: 0
};

function allClusters() {
  return ZONE_ORDER.flatMap(r => LIB.regions[r].clusters);
}

function drawCluster(cv, clu, opts = {}) {
  const ctx = cv.getContext('2d');
  const W = 640, H = 400;
  ctx.setTransform(cv.width / W, 0, 0, cv.height / H, 0, 0);
  ctx.clearRect(0, 0, W, H);
  const rInfo = LIB.regions[clu.region];
  const bg = loadImg(resUrl(rInfo.background.path));
  ctx.fillStyle = ZONE_COLORS[clu.region] || '#cfd9bd';
  ctx.fillRect(0, 0, W, H);
  if (bg) ctx.drawImage(bg, 0, 0, W, H);

  // Subtle top road strip preview to contextualize spacing
  const roadIm = loadImg(resUrl(rInfo.background.road));
  ctx.save();
  ctx.globalAlpha = 0.55;
  ctx.fillStyle = roadIm ? ctx.createPattern(roadIm, 'repeat') : '#dcc79f';
  ctx.fillRect(0, H - 34, W, 34);
  ctx.restore();

  const TILE = 56;
  const [bw, bh] = clu.bounding_cells_wh;
  const scale = Math.min(1.0, (W - 96) / Math.max(240, bw * TILE), (H - 96) / Math.max(180, bh * TILE));
  const originX = (W - bw * TILE * scale) / 2;
  const originY = (H - 26 - bh * TILE * scale) / 2;

  ctx.save();
  ctx.translate(originX, originY);
  ctx.scale(scale, scale);

  // Grid backdrop
  if (opts.grid) {
    ctx.strokeStyle = 'rgba(20, 56, 44, 0.32)';
    ctx.lineWidth = 1.2;
    for (let y = -1; y <= bh; y++) {
      for (let x = -1; x <= bw; x++) {
        ctx.strokeRect(x * TILE, y * TILE, TILE, TILE);
      }
    }
    for (const m of clu.members) {
      const [dx, dy] = m.relative_offset_cells;
      const [nx, ny] = m.visual_span_cells_wh;
      ctx.fillStyle = m.deployable_overlay ? 'rgba(34, 134, 188, 0.25)' : 'rgba(182, 62, 44, 0.28)';
      ctx.strokeStyle = m.deployable_overlay ? '#166ea0' : '#a83424';
      ctx.lineWidth = 2;
      ctx.fillRect(dx * TILE + 2, dy * TILE + 2, nx * TILE - 4, ny * TILE - 4);
      ctx.strokeRect(dx * TILE + 2, dy * TILE + 2, nx * TILE - 4, ny * TILE - 4);
    }
  }

  // Soft ground shadows under solid members
  for (const m of clu.members) {
    if (m.deployable_overlay) continue;
    const [dx, dy] = m.relative_offset_cells;
    const [nx, ny] = m.visual_span_cells_wh;
    const [dw, dh] = m.display_size;
    const cx = (dx + nx / 2) * TILE + m.relative_offset_px[0];
    const cy = (dy + ny / 2) * TILE + m.relative_offset_px[1];
    ctx.fillStyle = 'rgba(30, 38, 22, 0.18)';
    ctx.beginPath();
    ctx.ellipse(cx, cy + dh * 0.30, dw * 0.44, Math.min(12, dh * 0.18), 0, 0, Math.PI * 2);
    ctx.fill();
  }

  // Draw members sorted by ground-first then Y-bottom
  const sorted = [...clu.members].sort((a, b) => {
    if (a.z_layer !== b.z_layer) return a.z_layer === 'ground' ? -1 : 1;
    const ay = (a.relative_offset_cells[1] + a.visual_span_cells_wh[1] / 2) * TILE + a.display_size[1] / 2;
    const by = (b.relative_offset_cells[1] + b.visual_span_cells_wh[1] / 2) * TILE + b.display_size[1] / 2;
    return ay - by;
  });
  for (const m of sorted) {
    const [dx, dy] = m.relative_offset_cells;
    const [nx, ny] = m.visual_span_cells_wh;
    const [dw, dh] = m.display_size;
    const cx = (dx + nx / 2) * TILE + m.relative_offset_px[0];
    const cy = (dy + ny / 2) * TILE + m.relative_offset_px[1];
    const im = loadImg(resUrl(m.asset_path));
    if (im) ctx.drawImage(im, cx - dw / 2, cy - dh / 2, dw, dh);
    if (opts.bbox) {
      ctx.strokeStyle = m.role === 'primary' ? '#ffe58c' : (m.deployable_overlay ? '#67c8f5' : '#ffffff');
      ctx.lineWidth = 1.8;
      ctx.setLineDash([4, 3]);
      ctx.strokeRect(cx - dw / 2, cy - dh / 2, dw, dh);
      ctx.setLineDash([]);
    }
  }

  // Optional guard scale reference next to cluster
  if (opts.guard) {
    const gIm = loadImg(GUARD_PATH);
    const gx = -0.5 * TILE, gy = (bh - 0.5) * TILE;
    if (gIm) ctx.drawImage(gIm, 14, 49, 99, 77, gx - 26, gy - 24, 52, 40.5);
    const gx2 = (bw + 0.5) * TILE, gy2 = 0.5 * TILE;
    if (gIm) ctx.drawImage(gIm, 14, 49, 99, 77, gx2 - 26, gy2 - 24, 52, 40.5);
  }

  // Dynamic hooks
  if (opts.hooks) {
    for (const hk of clu.dynamic_hooks || []) {
      const [hx, hy] = [(hk.offset_cells[0] + 0.5) * TILE, (hk.offset_cells[1] + 0.5) * TILE];
      if (hk.type === 'torch_flame') {
        const g = ctx.createRadialGradient(hx, hy - 14, 4, hx, hy - 14, 44);
        g.addColorStop(0, 'rgba(255, 198, 92, 0.62)'); g.addColorStop(1, 'rgba(255, 160, 56, 0)');
        ctx.fillStyle = g; ctx.fillRect(hx - 46, hy - 60, 92, 92);
        const tim = loadImg(resUrl(hk.asset));
        if (tim) ctx.drawImage(tim, 256, 192, 128, 192, hx - 16, hy - 42, 32, 48);
      } else if (hk.type === 'firefly_swarm') {
        const fim = loadImg(resUrl(hk.asset));
        [[-12, -10], [8, -16], [14, 2]].forEach(([ox, oy]) => {
          ctx.fillStyle = 'rgba(232, 254, 90, 0.35)';
          ctx.beginPath(); ctx.arc(hx + ox, hy + oy, 9, 0, Math.PI * 2); ctx.fill();
          if (fim) ctx.drawImage(fim, hx + ox - 5, hy + oy - 5, 10, 10);
        });
      } else if (hk.type.startsWith('snow_squirrel')) {
        const sim = loadImg(resUrl(hk.asset));
        if (sim) ctx.drawImage(sim, hx - 14, hy - 12, 28, 22);
      } else if (hk.type === 'spring_petal_drift') {
        const pim = loadImg(resUrl(hk.asset));
        [[-14, -8], [10, -14], [4, 6]].forEach(([ox, oy]) => { if (pim) ctx.drawImage(pim, hx + ox, hy + oy, 11, 11); });
      } else if (hk.type === 'ancient_fog_ribbon') {
        const fog = loadImg(resUrl(hk.asset));
        ctx.save(); ctx.globalAlpha = 0.55;
        if (fog) ctx.drawImage(fog, hx - 48, hy - 14, 96, 28);
        ctx.restore();
      } else {
        ctx.save();
        ctx.fillStyle = '#ffe994'; ctx.strokeStyle = '#8b4628'; ctx.lineWidth = 1.4;
        ctx.beginPath(); ctx.ellipse(hx - 4, hy - 2, 5, 8, -0.4, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
        ctx.beginPath(); ctx.ellipse(hx + 4, hy - 2, 5, 8, 0.4, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
        ctx.restore();
      }
    }
  }
  ctx.restore();
}

function getFiltered() {
  const tier = $('fltTier').value, occ = $('fltOcc').value, dyn = $('fltDyn').value;
  return allClusters().filter(c => {
    if (state.region !== 'all' && c.region !== state.region) return false;
    if (tier && c.scale_tier !== tier) return false;
    if (occ && c.occlusion_risk?.level !== occ) return false;
    if (dyn === 'yes' && !(c.dynamic_hooks && c.dynamic_hooks.length)) return false;
    if (dyn === 'no' && c.dynamic_hooks && c.dynamic_hooks.length) return false;
    return true;
  });
}

function renderZoneTabs() {
  const nav = $('zoneTabs');
  nav.replaceChildren();
  const make = (id, label, color) => {
    const b = document.createElement('button');
    b.type = 'button'; b.className = 'zone-btn' + (state.region === id ? ' on' : '');
    b.innerHTML = (color ? \`<i style="background:\${color}"></i>\` : '') + label;
    b.onclick = () => { state.region = id; renderAll(); };
    return b;
  };
  nav.append(make('all', \`全部六区 (\${LIB.summary.total_clusters})\`, null));
  for (const r of ZONE_ORDER) {
    nav.append(make(r, \`\${LIB.regions[r].region_name} (\${LIB.regions[r].cluster_count})\`, ZONE_COLORS[r]));
  }
}

function renderAll() {
  renderZoneTabs();
  const guide = $('zoneGuide');
  if (state.region === 'all') {
    guide.textContent = \`六区共 \${LIB.summary.total_clusters} 组可复用 B2 景群配方，全部基于 \${LIB.summary.unique_verified_real_pngs} 张已验证真实 PNG 原画；保持主景体量、主次层次与草坪留白。\`;
  } else {
    const z = LIB.regions[state.region];
    guide.innerHTML = \`<b>\${z.region_name}构图基调：</b>\${z.mood}　|　<b>防堆砌约束：</b>\${z.anti_clutter_guideline}\`;
  }
  state.items = getFiltered();
  $('statsPills').innerHTML = \`<span class="tag">当前显示 \${state.items.length} / \${LIB.summary.total_clusters} 组</span>\`;

  const grid = $('grid');
  grid.replaceChildren();
  state.items.forEach((c, i) => {
    const card = document.createElement('article');
    card.className = 'card';
    const btn = document.createElement('button');
    btn.type = 'button'; btn.className = 'card-view';
    btn.onclick = () => openModal(i);
    const cv = document.createElement('canvas');
    cv.width = 640; cv.height = 400; cv.dataset.idx = String(i);
    btn.append(cv);

    const occCls = c.occlusion_risk.level === 'high' ? 'hi' : (c.occlusion_risk.level === 'medium' ? 'med' : 'lo');
    const head = document.createElement('div');
    head.className = 'card-head';
    head.innerHTML = \`<strong>\${c.id} · \${c.name}</strong><span><span class="tag">\${c.scale_tier}</span> <span class="tag \${occCls}">遮挡:\${c.occlusion_risk.level}</span>\${c.dynamic_hooks.length ? ' <span class="tag dyn">动态挂点</span>' : ''}</span>\`;
    const meta = document.createElement('div');
    meta.className = 'card-meta';
    meta.innerHTML = \`<span>\${c.region_name} · 实体占 \${c.total_solid_cells} 格 · 最小空地 \${c.min_clear_area_wh.join('×')}</span><span>\${c.members.length} 构件</span>\`;
    const desc = document.createElement('div');
    desc.className = 'card-intent';
    desc.textContent = c.composition_intent;
    card.append(btn, head, meta, desc);
    grid.append(card);
  });
  paintAll();
}

function paintAll() {
  document.querySelectorAll('#grid canvas').forEach(cv => {
    const c = state.items[Number(cv.dataset.idx)];
    if (c) drawCluster(cv, c, { grid: state.grid, bbox: state.bbox, hooks: state.hooks, guard: state.guard });
  });
  if ($('modal').open) {
    const c = state.items[state.curIndex];
    if (c) drawCluster($('detailCanvas'), c, { grid: state.grid, bbox: state.bbox, hooks: state.hooks, guard: state.guard });
  }
}

function openModal(i) {
  state.curIndex = i;
  const c = state.items[i];
  $('dlgTitle').textContent = \`\${c.id} · \${c.name}（\${c.region_name}）\`;
  $('dlgTags').innerHTML = \`<span class="tag">\${c.scale_tier}</span> <span class="tag">实体 \${c.total_solid_cells}格</span> <span class="tag">最小空地 \${c.min_clear_area_wh.join('×')}</span>\`;
  const rows = c.members.map(m => \`<tr><td>\${m.role}</td><td><code>\${m.asset_alias}</code></td><td>\${m.display_size.join('×')}</td><td>[\${m.relative_offset_cells}]</td><td>\${m.deployable_overlay ? '0(底饰)' : m.solid_cells_count+'格'}</td></tr>\`).join('');
  const hooksHtml = c.dynamic_hooks.length
    ? c.dynamic_hooks.map(h => \`<div>• <b>\${h.type}</b> @[\${h.offset_cells}]：\${h.note}</div>\`).join('')
    : '<div>无额外动态挂点</div>';
  $('dlgSide').innerHTML = \`
    <div><b>组合意图：</b>\${c.composition_intent}</div>
    <div><b>摆放规则：</b>\${c.placement_rules}</div>
    <div><b>遮挡风险（\${c.occlusion_risk.level}）：</b>\${c.occlusion_risk.note}</div>
    <div><b>动态挂点：</b>\${hooksHtml}</div>
    <div><b>成员清单（真实资产别名与原始显示尺寸）：</b>
      <table><tr><th>主次</th><th>资产别名</th><th>尺寸px</th><th>相对格</th><th>占格</th></tr>\${rows}</table>
    </div>\`;
  $('modal').showModal();
  paintAll();
}

function syncToggles() {
  [['toggleGrid','dGrid','grid'],['toggleBbox','dBbox','bbox'],['toggleHooks','dHooks','hooks'],['toggleGuard','dGuard','guard']].forEach(([a,b,k]) => {
    $(a).classList.toggle('on', state[k]);
    $(b).classList.toggle('on', state[k]);
  });
  paintAll();
}
[['toggleGrid','dGrid','grid'],['toggleBbox','dBbox','bbox'],['toggleHooks','dHooks','hooks'],['toggleGuard','dGuard','guard']].forEach(([a,b,k]) => {
  $(a).onclick = $(b).onclick = () => { state[k] = !state[k]; syncToggles(); };
});
['fltTier','fltOcc','fltDyn'].forEach(id => $(id).onchange = renderAll);
$('prevBtn').onclick = () => openModal((state.curIndex - 1 + state.items.length) % state.items.length);
$('nextBtn').onclick = () => openModal((state.curIndex + 1) % state.items.length);
$('closeBtn').onclick = () => $('modal').close();
$('exportJson').onclick = () => {
  const a = document.createElement('a');
  a.download = 'six-zone-scene-clusters-' + state.region + '.json';
  a.href = URL.createObjectURL(new Blob([JSON.stringify({ schema: LIB.schema, count: state.items.length, clusters: state.items }, null, 2)], { type: 'application/json' }));
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 1500);
};
renderAll();
</script>
</body>
</html>
`;

fs.writeFileSync(outPath, html, 'utf8');
console.log(`Generated ${path.relative(path.resolve(__dirname, '../../..'), outPath)} (${fs.statSync(outPath).size} bytes)`);
