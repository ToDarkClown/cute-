/* M4/M5 Upgraded Map Review Workbench & 300-Level Pacing Planner Bundle (generated from tools/m45_review_ui/modules/*.js) */
'use strict';

/* ===== MODULE: 01_core.js ===== */

const $ = id => document.getElementById(id);
const el = (tag, txt) => { const n = document.createElement(tag); if (txt != null) n.textContent = txt; return n; };
const cl = (n, s) => { n.className = s; return n; };
const has = (o, k) => Object.prototype.hasOwnProperty.call(o || {}, k);
const opts = (id, arr) => {
  const n = $(id);
  if (!n) return;
  n.replaceChildren(...arr.map(([v, l]) => { const a = el('option', l); a.value = v; return a; }));
};
const fnum = (n, unit = '') => n != null && Number.isFinite(Number(n)) ? Number(Number(n).toFixed(2)) + unit : '未测';
const jstr = x => JSON.stringify(x, null, 2);
const val = x => x == null ? '未测' : typeof x === 'object' ? JSON.stringify(x) : String(x);
const detail = (title, thing) => { const d = el('details'); d.append(el('summary', title), el('pre', jstr(thing))); return d; };

const TILE = 56;
const world = k => Array.isArray(k) ? [60 + TILE * k[0], 88 + TILE * k[1]] : [60 + TILE * (k % 15), 88 + TILE * Math.floor(k / 15)];
const idx = k => Array.isArray(k) ? 15 * k[1] + k[0] : Number(k);
const xyOf = k => Array.isArray(k) ? [k[0], k[1]] : [k % 15, Math.floor(k / 15)];
const manhattan = (a, b) => { const [x1, y1] = xyOf(a), [x2, y2] = xyOf(b); return Math.abs(x1 - x2) + Math.abs(y1 - y2); };

const REGION_ORDER = ['spring', 'summer', 'autumn', 'forest', 'snow', 'ancient'];
const names = {
  spring: '春芽萝卜田',
  summer: '盛夏溪谷',
  autumn: '金秋丰收镇',
  forest: '萤火幽林',
  snow: '冬雪山谷',
  ancient: '远古萝卜之森'
};
const REGION_COLORS = {
  spring: '#6fa85a',
  summer: '#3a8ea5',
  autumn: '#c97e32',
  forest: '#395d54',
  snow: '#5d88ab',
  ancient: '#6e5c7a'
};
const guards = {
  bigmouth: '大嘴守卫',
  healer: '叶帽医师',
  fog: '雾团守护',
  bell: '铃铛团子',
  deepseek: '鸡太美',
  claude: '萝卜猫',
  longneck: '长颈哨兵',
  mushroom: '蘑菇投手'
};
const goalNames = {
  warehouse: '普通守仓',
  outpost: '前哨防守',
  multilane: '多路包围',
  counterraid: '反攻拆窝',
  sluice: '自动水闸',
  dual: '双筐分防',
  escort: '护送运菜车',
  boss: '首领围攻'
};
const boxKindNames = { box: '木箱', hay: '草堆', vault: '宝箱' };
const laneColors = ['#cf4d2c', '#2368a8', '#834696', '#217c5b'];

const ENEMY_CATALOG = {
  slime: { name: '草地史莱姆', role: 'basic', ranged: false, burrow: false },
  shell_slime: { name: '甲壳史莱姆', role: 'heavy', ranged: false, burrow: false },
  sprout_slime: { name: '分裂芽莱姆', role: 'split', ranged: false, burrow: false },
  armadillo: { name: '滚甲犰狳', role: 'fast', ranged: false, burrow: false },
  roller: { name: '滚球怪', role: 'fast', ranged: false, burrow: false },
  shell_thrower: { name: '果壳投手', role: 'ranged', ranged: true, burrow: false },
  chestnut_slinger: { name: '热栗投手', role: 'ranged', ranged: true, burrow: false },
  burrow_mole: { name: '掘地小鼹鼠', role: 'burrow', ranged: false, burrow: true },
  clover_medic: { name: '三叶草医师', role: 'support', ranged: false, burrow: false },
  herb_snail: { name: '草药蜗牛', role: 'support', ranged: false, burrow: false },
  wind_hare: { name: '顺风哨兔', role: 'support', ranged: false, burrow: false },
  brass_beetle: { name: '铜甲步兵', role: 'support', ranged: false, burrow: false },
  frost_moth: { name: '寒霜飞蛾', role: 'support', ranged: false, burrow: false }
};

const FUN_FAMILIES = new Set(['G', 'H', 'I', 'S', 'T', 'U', 'V', 'W', 'X']);
const CURIO_FAMILIES = new Set(['P', 'Q', 'R']);

const VERDICT_DEFS = [
  { id: 'recommend', short: '✦推荐', label: '✦ 推荐定稿', tone: 'rec' },
  { id: 'like', short: '★喜欢/收藏', label: '★ 喜欢 / 收藏', tone: 'like' },
  { id: 'keep', short: '✓保留', label: '✓ 保留', tone: 'keep' },
  { id: 'revise', short: '✎待修改', label: '✎ 待修改', tone: 'revise' },
  { id: 'reskin', short: '换景', label: '需要换景', tone: 'revise' },
  { id: 'rebox', short: '调宝', label: '需要调整宝物', tone: 'revise' },
  { id: 'reroute', short: '调路', label: '需要调整路线', tone: 'revise' },
  { id: 'mech_weak', short: '机制弱', label: '机制无意义', tone: 'warn' },
  { id: 'too_similar', short: '偏相似', label: '实际玩法过于相似', tone: 'warn' },
  { id: 'reject', short: '✕淘汰', label: '✕ 淘汰', tone: 'reject' }
];
const VERDICT_MAP = Object.fromEntries(VERDICT_DEFS.map(v => [v.id, v]));

const CANDIDATE_TIERS = [
  { id: '', label: '未评级' },
  { id: 'S', label: 'S · 标杆优选' },
  { id: 'A', label: 'A · 正式候选' },
  { id: 'B', label: 'B · 备选/微调' },
  { id: 'C', label: 'C · 观察降权' },
  { id: 'D', label: 'D · 建议淘汰' }
];

const REVIEW_REASON_PRESETS = [
  '路线镜像/雷同',
  '缩60%射程后缺强位',
  '景群重复/构图拥挤',
  '趣味轮廓不清',
  '机制体验弱',
  '宝物/封格位置欠佳',
  '怪潮拥堵/压力失衡',
  '视觉构图优秀',
  '攻防取舍出彩',
  '高地/拐点联动佳'
];

// Bounded image decode queue to prevent multi-map browser jank (especially at 24-90 thumbnails)
const IMG_MAX_CONCURRENT = 6;

const st = {
  token: '',
  art: {},
  sessionFrozen: {},
  availableQids: [],
  set: { top: [] },
  current: null,
  trail: [],
  index: -1,
  sel: -1,
  locks: new Set(),
  iter: 0,
  revisionMap: new Map(),
  images: new Map(),
  imgQueue: [],
  imgActive: 0,
  paint: false,
  paintTimer: 0,
  busy: false,
  saves: [],
  shelf: new Map(),
  snapshots: new Map(),
  viewMode: 'single',
  ruleViewMode: 'diff', // 'frozen' | 'effective' | 'diff'
  zoom: 1,
  lbZoom: 1,
  hoverGroup: null,
  riskPing: null,
  editTarget: '景群',
  activeRail: 'edit',
  waveDirIndex: -1,
  specialUi: {
    sluiceState: null,
    demolishedDen: null,
    dualFocus: 'all',
    escortStop: 0,
    showOutpostFeet: false
  },
  lastRenderedSpecial: null,
  batchPool: new Map(),
  rowMeta: new Map(),
  batchLoaded: false,
  compareModeKind: 'triplet',
  compareCustomPair: null,
  paletteRows: [],
  annotations: {},
  wallBlindMode: false,
  wallRoadOnly: false,
  wallIncludeCatalog: true,
  wallRecFilter: '',
  wallTierFilter: '',
  wallQidFilter: '',
  wallKindFilter: '',
  thumbBitmapCache: new Map(),
  perf: {
    maxConcurrentLimit: IMG_MAX_CONCURRENT,
    peakConcurrentImg: 0,
    totalImgRequested: 0,
    totalImgLoaded: 0,
    totalImgFailed: 0,
    wallRenderMs: 0,
    plannerRenderMs: 0,
    renderedThumbs: 0,
    deferredThumbs: 0,
    paintCount: 0,
    lastPaintMs: 0,
    maxPaintMs: 0
  }
};

function isMockOrLocal(c) {
  return Boolean(c?.mock || c?.brief?.mock || st.set?.mock || st.set?.localImport || (st.current?.key && String(st.current.key).startsWith('mock-')) || (st.current?.key && String(st.current.key).startsWith('local-')));
}

function status(msg, err = false) {
  const n = $('state');
  if (!n) return;
  n.textContent = msg;
  n.title = msg;
  n.classList.toggle('warn', err);
}

function setEditTarget(label) {
  st.editTarget = label;
  const b = $('editTargetBadge');
  if (b) b.textContent = '当前编辑：' + label;
}

function updateOriginBadge(c) {
  const b = $('dataOriginBadge');
  if (!b) return;
  if (st.set?.localImport || (st.current?.key && String(st.current.key).startsWith('local-'))) {
    b.textContent = '本地导入预览';
    b.className = 'origin-pill origin-local';
  } else if (c?.mock || c?.brief?.mock || st.set?.mock) {
    b.textContent = '模拟数据 · 仅前端验证';
    b.className = 'origin-pill origin-mock';
  } else if (st.set?.frozen) {
    b.textContent = '真实冻结数据';
    b.className = 'origin-pill origin-real';
  } else {
    b.textContent = '真实生成数据';
    b.className = 'origin-pill origin-real';
  }
}

async function api(p, data) {
  const release = $('releaseVersion')?.value || 'trial_v5';
  if (data && ['frozen','generate','edit','restore','save'].includes(p) && !data.view) data = {...data, view:release};
  if (p.startsWith('item/') && !p.includes('?')) p += '?view='+encodeURIComponent(release);
  const a = await fetch('/api/' + p, data == null ? {} : {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', 'X-Review-Token': st.token },
    body: JSON.stringify(data)
  });
  const r = await a.json();
  if (!a.ok) throw Error(r.message || a.status);
  return r;
}

async function job(p, data) {
  const { job: jid } = await api(p, data);
  for (;;) {
    await new Promise(ok => setTimeout(ok, 420));
    const r = await api('job/' + jid);
    if (r.status === 'done') return r.result;
    if (r.status === 'failed') throw Error(r.message);
  }
}

function queuePaint() {
  if (st.paint) return;
  st.paint = true;
  requestAnimationFrame(() => {
    st.paint = false;
    const t0 = performance.now();
    paintAll();
    const dt = performance.now() - t0;
    st.perf.paintCount++;
    st.perf.lastPaintMs = Number(dt.toFixed(2));
    st.perf.maxPaintMs = Number(Math.max(st.perf.maxPaintMs, dt).toFixed(2));
  });
}

function pumpImageQueue() {
  while (st.imgActive < IMG_MAX_CONCURRENT && st.imgQueue.length > 0) {
    const entry = st.imgQueue.shift();
    if (!entry || entry.started) continue;
    entry.started = true;
    st.imgActive++;
    if (st.imgActive > st.perf.peakConcurrentImg) {
      st.perf.peakConcurrentImg = st.imgActive;
    }
    entry.im.decoding = 'async';
    entry.im.onload = () => {
      entry.state = 'ok';
      st.imgActive = Math.max(0, st.imgActive - 1);
      st.perf.totalImgLoaded++;
      st.thumbBitmapCache.clear();
      pumpImageQueue();
      queuePaint();
    };
    entry.im.onerror = () => {
      entry.state = 'missing';
      st.imgActive = Math.max(0, st.imgActive - 1);
      st.perf.totalImgFailed++;
      pumpImageQueue();
      queuePaint();
    };
    entry.im.src = '/api/image?p=' + encodeURIComponent(entry.ref);
  }
}

function tex(ref, priority = 'normal') {
  if (!ref || typeof ref !== 'string' || !ref.startsWith('res://')) return null;
  let o = st.images.get(ref);
  if (!o) {
    o = { ref, im: new Image(), state: 'loading', started: false };
    st.images.set(ref, o);
    st.perf.totalImgRequested++;
    if (priority === 'high') st.imgQueue.unshift(o);
    else st.imgQueue.push(o);
    pumpImageQueue();
  } else if (priority === 'high' && !o.started && o.state === 'loading') {
    const qi = st.imgQueue.indexOf(o);
    if (qi > 0) {
      st.imgQueue.splice(qi, 1);
      st.imgQueue.unshift(o);
    }
  }
  return o.state === 'ok' ? o.im : null;
}

function getPerfSnapshot() {
  let loading = 0, ok = 0, missing = 0;
  for (const v of st.images.values()) {
    if (v.state === 'ok') ok++;
    else if (v.state === 'missing') missing++;
    else loading++;
  }
  return {
    ...st.perf,
    cachedImages: st.images.size,
    okImages: ok,
    loadingImages: loading,
    missingImages: missing,
    activeFetches: st.imgActive,
    queuedFetches: st.imgQueue.length
  };
}
if (typeof window !== 'undefined') window.__m45Perf = getPerfSnapshot;

function fnart(n) { return 'res://tests/m3c_art/' + n + '.png'; }
function footprint(g, kind) { return g?.box_footprints?.[kind] || (g?.boxes?.[kind] != null ? [g.boxes[kind]] : []); }
function boxCells(g) { return Object.keys(g?.boxes || {}).flatMap(kind => footprint(g, kind)); }
function findTreasureAtCell(g, k) {
  if (!g?.boxes || k < 0) return null;
  for (const kind of Object.keys(g.boxes)) {
    const cells = footprint(g, kind);
    if (cells.includes(k)) return { kind, cells, isLarge: cells.length === 4, anchor: g.boxes[kind] };
  }
  return null;
}

function registerRowMeta(row) {
  if (!row || typeof row !== 'object') return;
  const meta = {
    key: row.key || null,
    raw: row.raw || null,
    effective: row.effective || null,
    trial_v4: row.trial_v4 || null,
    trial_v5: row.trial_v5 || null,
    receipts_v5: row.receipts_v5 || null,
    v5_awards: row.v5_awards || null,
    v5_crop: row.v5_crop || null,
    trial_v4_data: row.trial_v4_data || null,
    receipts: row.receipts || null,
    exp_waves: row.exp_waves || null,
    view: row.view || (row.data?.view_only ? 'effective' : 'raw'),
    source_candidate_id: row.source_candidate_id || row.raw?.candidate_id || row.data?.source_candidate_id || row.data?.candidate_id || null
  };
  if (row.key) st.rowMeta.set(row.key, meta);
  if (row.data?.effective_id) st.rowMeta.set(row.data.effective_id, meta);
  if (row.trial_v4?.effective_id) st.rowMeta.set(row.trial_v4.effective_id, meta);
  if (row.trial_v4_data?.effective_id) st.rowMeta.set(row.trial_v4_data.effective_id, meta);
  if (row.data?.candidate_id) st.rowMeta.set(row.data.candidate_id, meta);
  if (row.data?.source_candidate_id) st.rowMeta.set(row.data.source_candidate_id, meta);
  if (row.data?.id) st.rowMeta.set('id:' + row.data.id, meta);
  if (row.raw?.candidate_id) st.rowMeta.set(row.raw.candidate_id, meta);
}

function getRowMeta(c) {
  if (!c) return null;
  return (c.effective_id && st.rowMeta.get(c.effective_id))
    || (c.source_candidate_id && st.rowMeta.get(c.source_candidate_id))
    || (c.candidate_id && st.rowMeta.get(c.candidate_id))
    || (c.id && st.rowMeta.get('id:' + c.id))
    || null;
}

const CURIO_PREFIX_RE = /^(M3A-[PQR]|M3B-Z0[5678]|M3B-Z15|FC-1[23467])/;
const FUN_PREFIX_RE = /^(M3A-[GHISTUVWX]|M3B-|FC-|wing-M3A-[GHISTUVWX]|wing-FC-)/;

function classifyMapCategory(c) {
  const fam = String(c?.route?.family || '');
  const id = String(c?.id || c?.candidate_id || '');
  if (CURIO_FAMILIES.has(fam) || CURIO_PREFIX_RE.test(fam) || CURIO_PREFIX_RE.test(id)) return 'curio';
  if (FUN_FAMILIES.has(fam) || FUN_PREFIX_RE.test(fam) || FUN_PREFIX_RE.test(id)) return 'fun';
  if (c?.goal?.special?.kind || (c?.brief?.goal_kind && !['warehouse', 'multilane'].includes(c.brief.goal_kind))) return 'special';
  return 'normal';
}

function sortQids(list) {
  return [...new Set(list)].sort((a, b) => {
    const na = parseInt(String(a).replace(/\D+/g, ''), 10);
    const nb = parseInt(String(b).replace(/\D+/g, ''), 10);
    if (Number.isFinite(na) && Number.isFinite(nb) && na !== nb) return na - nb;
    return String(a).localeCompare(String(b));
  });
}

function item(ctx, id, x, y, size = null, angle = 0, anchor = null, priority = 'normal') {
  const a = st.art.items?.[id];
  const im = tex(fnart(id), priority);
  if (!im) return false;
  const [w, h] = size || a?.display || [32, 32];
  const [ax, ay] = anchor || a?.anchor || [0.5, 0.5];
  ctx.save();
  ctx.translate(x, y);
  if (angle) ctx.rotate(angle);
  ctx.drawImage(im, -ax * w, -ay * h, w, h);
  ctx.restore();
  return true;
}

function drawRef(ctx, p, r, crop, priority = 'normal') {
  const im = tex(p, priority);
  if (!im || !Array.isArray(r) || r.length < 4) return false;
  const [x, y, w, h] = r;
  if (w <= 0 || h <= 0) return false;
  if (crop?.length === 4) ctx.drawImage(im, ...crop, x, y, w, h);
  else ctx.drawImage(im, x, y, w, h);
  return true;
}

function badge(ctx, p, s, color = '#294e43', fg = '#fffbe5') {
  ctx.save();
  ctx.font = 'bold 11.5px "Microsoft YaHei",sans-serif';
  const w = ctx.measureText(s).width + 10;
  ctx.fillStyle = color;
  ctx.beginPath();
  ctx.roundRect(p[0] - w / 2, p[1] - 9, w, 17, 5);
  ctx.fill();
  ctx.strokeStyle = 'rgba(255,252,235,0.65)';
  ctx.lineWidth = 1;
  ctx.stroke();
  ctx.fillStyle = fg;
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText(s, p[0], p[1] - 0.2);
  ctx.restore();
}


/* ===== MODULE: 02_mock_specials.js ===== */
/* Auto-generated from design/garden-guard/m45-gemini/mock_special_q04_q08.json */
const M45_MOCK_SPECIAL_SETS = {"schema":"m45-gemini.mock-special-samples/1.0","mock":true,"notice":"以下 Q04–Q08 均为前端验证用独立模拟 JSON；当 DOT 在 /api/session 返回真实冻结 Q04–Q08 时，审图台自动优先读取真实数据，不再加载模拟样本。","sets":{"Q04":{"schema":"garden-q/1.0-mock","mock":true,"data_origin":"m45-gemini-frontend-mock","brief":{"id":"Q04","title":"冬雪山谷 · 反攻拆窝","region":"snow","region_no":5,"goal_kind":"counterraid","source":"G212-MOCK","seed":450401,"intent":"双钳两翼各有一座雪地怪窝；拆西窝或拆东窝会真实扣减对应线路的增援波量，中路主压仍须守仓。","exploratory":false,"mock":true,"data_origin":"m45-gemini-frontend-mock","grid":[15,8],"wave_minimum":15},"recommended":"Q04-A","top":[{"key":"mock-q04-a","data":{"schema":"garden-q/1.0-mock","mock":true,"data_origin":"m45-gemini-frontend-mock","qid":"Q04","id":"Q04-A","brief":{"id":"Q04","title":"冬雪山谷 · 反攻拆窝","region":"snow","region_no":5,"goal_kind":"counterraid","source":"G212-MOCK","seed":450401,"intent":"双钳两翼各有一座雪地怪窝；拆西窝或拆东窝会真实扣减对应线路的增援波量，中路主压仍须守仓。","exploratory":false,"mock":true,"data_origin":"m45-gemini-frontend-mock","grid":[15,8],"wave_minimum":15},"route":{"id":"Q04-mock-route","family":"C","family_label":"双钳抱月","fingerprint":"5af2093b389965f4883668a82959745f","paths":[[[0,1],[5,1],[5,3],[2,3],[2,6],[7,6],[7,4]],[[14,6],[9,6],[9,4],[12,4],[12,1],[7,1],[7,4]]],"expanded":[[[0,1],[1,1],[2,1],[3,1],[4,1],[5,1],[5,2],[5,3],[4,3],[3,3],[2,3],[2,4],[2,5],[2,6],[3,6],[4,6],[5,6],[6,6],[7,6],[7,5],[7,4]],[[14,6],[13,6],[12,6],[11,6],[10,6],[9,6],[9,5],[9,4],[10,4],[11,4],[12,4],[12,3],[12,2],[12,1],[11,1],[10,1],[9,1],[8,1],[7,1],[7,2],[7,3],[7,4]]],"road_cells":[15,16,17,18,19,20,22,23,24,25,26,27,35,37,42,47,48,49,50,52,57,62,67,69,70,71,72,77,82,84,92,93,94,95,96,97,99,100,101,102,103,104],"mouths":[{"cell":15,"lanes":[0],"entry":"east","initial_straight":2},{"cell":104,"lanes":[1],"entry":"west","initial_straight":2}],"junctions":[{"cell":67,"parents":[82,52],"children":[]}],"terminal_cell":67,"home_cell":66,"home_facing":"east","reserved_cells":[66],"facility_cells":[35,84],"lengths":[20,21],"melee_contact_cells":[0,1,2,3,4,5,7,8,9,10,11,12,21,30,31,32,33,34,36,38,39,40,41,46,51,53,54,55,56,58,63,64,65,68,78,79,80,81,83,85,86,87,91,98,107,108,109,110,111,112,114,115,116,117,118,119],"common_tail_steps":0},"scene":{"schema":"m45.b2-scene/1","region":"snow","region_no":5,"background":{"edge":"res://assets/garden_guard_s7_4/snow/road_shoulder_tile.png","path":"res://assets/garden_guard_s7_4/snow/ground.png","road":"res://assets/garden_guard_s7_4/snow/road_tile.png"},"home":{"skin_id":"s74_landmark_home_snow_default","path":"res://tests/m32_home_art/snow/default/east.png","facing":"east","world_rect":[350.0,265.0,92.0,82.0],"source_crop":null,"sill_world":[[424.0,296.0],[424.0,328.0]],"terminal_cell":67,"avoid_cells":[51,66],"covered_legal_foot_cells":[],"skin_fits":{"s74_landmark_home_snow_alpine_beacon":{"path":"res://tests/m32_home_art/snow/alpine_beacon/east.png","facing":"east","world_rect":[350.0,265.0,92.0,82.0],"source_crop":null,"sill_world":[[424.0,296.0],[424.0,328.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":null},"s74_landmark_home_snow_aurora_cold":{"path":"res://tests/m32_home_art/snow/aurora_cold/east.png","facing":"east","world_rect":[350.0,265.0,92.0,82.0],"source_crop":null,"sill_world":[[424.0,296.0],[424.0,328.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":null},"s74_landmark_home_snow_aurora_prism":{"path":"res://tests/m32_home_art/snow/aurora_prism/east.png","facing":"east","world_rect":[350.0,265.0,92.0,82.0],"source_crop":null,"sill_world":[[424.0,296.0],[424.0,328.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":null},"s74_landmark_home_snow_berry_warming_depot":{"path":"res://tests/m32_home_art/snow/berry_warming_depot/east.png","facing":"east","world_rect":[350.0,265.0,92.0,82.0],"source_crop":null,"sill_world":[[424.0,296.0],[424.0,328.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":null},"s74_landmark_home_snow_default":{"path":"res://tests/m32_home_art/snow/default/east.png","facing":"east","world_rect":[350.0,265.0,92.0,82.0],"source_crop":null,"sill_world":[[424.0,296.0],[424.0,328.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":null},"s74_landmark_home_snow_frost_vent_stack":{"path":"res://tests/m32_home_art/snow/frost_vent_stack/east.png","facing":"east","world_rect":[350.0,265.0,92.0,82.0],"source_crop":null,"sill_world":[[424.0,296.0],[424.0,328.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":null}},"fit_kind":"mock-preview"},"objects":[{"id":"1:solid:43:s74_snow_hero_warm_porch_lamp","group":1,"asset_id":"s74_snow_hero_warm_porch_lamp","asset":"res://assets/garden_guard_s7_4/snow/props/hero_warm_porch_lamp.png","role":"伴景","kind":"solid","world_rect":[763.0,178.7,50,42.7],"alpha_rect":[763.0,178.7,50,42.7],"footprint_cells":[43],"scale":[1,1],"rotation":0},{"id":"2:solid:60:star","group":2,"asset_id":"star","asset":"res://assets/garden_guard_s7_4/snow/props/s74_g250_star_fir.png","role":"金星树","kind":"solid","world_rect":[53.9,296.0,68.3,88],"alpha_rect":[53.9,296.0,68.3,88],"footprint_cells":[60,61,75,76],"scale":[1,1],"rotation":0},{"id":"2:solid:90:littleStar","group":2,"asset_id":"littleStar","asset":"res://assets/garden_guard_s7_4/snow/props/s74_g250_star_fir.png","role":"小金星树","kind":"solid","world_rect":[38.7,396.5,42.7,55],"alpha_rect":[38.7,396.5,42.7,55],"footprint_cells":[90],"scale":[1,1],"rotation":0},{"id":"3:solid:73:spruce","group":3,"asset_id":"spruce","asset":"res://assets/garden_guard_s7_4/snow/props/s74_g250_snowy_pine.png","role":"雪松","kind":"solid","world_rect":[785.7,308.0,60.6,64],"alpha_rect":[785.7,308.0,60.6,64],"footprint_cells":[73,74,88,89],"scale":[1,1],"rotation":0},{"id":"3:solid:13:s74_snow_hero_snow_rock","group":3,"asset_id":"s74_snow_hero_snow_rock","asset":"res://assets/garden_guard_s7_4/snow/props/hero_snow_rock.png","role":"雪岩","kind":"solid","world_rect":[778.3,81.3,75.3,69.3],"alpha_rect":[778.3,81.3,75.3,69.3],"footprint_cells":[13,14,28,29],"scale":[1,1],"rotation":0}],"props":[],"low":[],"accents":[],"edges":[],"groups":[{"id":1,"members":["1:solid:43:s74_snow_hero_warm_porch_lamp"],"world_rect":[763.0,178.7,50.0,42.7],"footprint_cells":[43],"roles":["伴景"],"fingerprint":"5ab08cba4d01ae3caf6fa46d"},{"id":2,"members":["2:solid:60:star","2:solid:90:littleStar"],"world_rect":[38.7,296.0,83.5,155.5],"footprint_cells":[60,61,75,76,90],"roles":["金星树","小金星树"],"fingerprint":"e748c5838a34ed942714b730"},{"id":3,"members":["3:solid:73:spruce","3:solid:13:s74_snow_hero_snow_rock"],"world_rect":[778.3,81.3,75.3,290.7],"footprint_cells":[13,14,28,29,73,74,88,89],"roles":["雪松","雪岩"],"fingerprint":"2f2cca62e2051c6179edabe7"}],"resources":{"s74_snow_hero_warm_porch_lamp":{"alias":"s74_snow_hero_warm_porch_lamp","b2_role":"small","display_size":[50,42.667],"footprint":[1,1],"path":"res://assets/garden_guard_s7_4/snow/props/hero_warm_porch_lamp.png","source_size":[75,64],"tight_alpha_bbox":[2,2,73,62]},"star":{"alias":"s74_g250_star_fir","b2_role":"tree","display_size":[68.29850746268657,88],"footprint":[2,2],"path":"res://assets/garden_guard_s7_4/snow/props/s74_g250_star_fir.png","source_size":[208,268],"tight_alpha_bbox":[3,2,204,265]},"littleStar":{"alias":"s74_g250_star_fir","b2_role":"small","display_size":[42.6865671641791,55],"footprint":[1,1],"path":"res://assets/garden_guard_s7_4/snow/props/s74_g250_star_fir.png","source_size":[208,268],"tight_alpha_bbox":[3,2,204,265]},"spruce":{"alias":"s74_g250_snowy_pine","b2_role":"tree","display_size":[60.63157894736842,64],"footprint":[2,2],"path":"res://assets/garden_guard_s7_4/snow/props/s74_g250_snowy_pine.png","source_size":[216,228],"tight_alpha_bbox":[4,3,213,228]},"s74_snow_hero_snow_rock":{"alias":"s74_snow_hero_snow_rock","b2_role":"small","display_size":[75.333,69.333],"footprint":[2,2],"path":"res://assets/garden_guard_s7_4/snow/props/hero_snow_rock.png","source_size":[113,104],"tight_alpha_bbox":[2,2,111,102]}},"free_cells":[0,1,2,3,4,5,6,7,8,9,10,11,12,21,30,31,32,33,34,36,38,39,40,41,44,45,46,51,53,54,55,56,58,59,63,64,65,68,78,79,80,81,83,85,86,87,91,98,105,106,107,108,109,110,111,112,113,114,115,116,117,118,119],"solid":[13,14,28,29,43,60,61,73,74,75,76,88,89,90],"blocked_click_cells":[51],"click_audit":{"covered_foot_cells":[],"obscured_item_badge_cells":[],"blocked":[51]},"grid":[15,8],"board_size":[960,540],"atmosphere":{"seed":0,"region":"snow","renderer":"mock-static-preview"}},"goal":{"kind":"counterraid","home_cell":66,"terminal_cell":67,"home_facing":"east","facility_cells":[35,84],"high_cell":53,"boxes":{"box":63,"hay":40,"vault":106},"box_footprints":{"box":[63,64,78,79],"hay":[40],"vault":[106]},"seals":[83,36],"special":{"kind":"counterraid","summary":"两座可主动拆除的雪地窝点分别绑定西翼（路1）与东翼（路2）；拆窝后对应路增援永久减少，剩余总量仍≥15只。","markers":[{"id":"den_west","type":"den","cell":15,"label":"西翼霜窝（A）","lane":0,"state":"active","hp":120,"reduction_total":14,"reduction_by_wave":{"2":4,"3":5,"4":5}},{"id":"den_east","type":"den","cell":104,"label":"东翼雪窝（B）","lane":1,"state":"active","hp":120,"reduction_total":12,"reduction_by_wave":{"2":3,"3":4,"4":5}},{"id":"raid_warn_1","type":"raid_rally","cell":47,"label":"西翼折返集结点","lane":0},{"id":"raid_warn_2","type":"raid_rally","cell":72,"label":"东翼折返集结点","lane":1}],"paths":[{"id":"raid_lane_west","label":"西翼霜窝增援线","lane":0,"den_id":"den_west","path":[[0,1],[5,1],[5,3],[2,3],[2,6],[7,6],[7,4]]},{"id":"raid_lane_east","label":"东翼雪窝增援线","lane":1,"den_id":"den_east","path":[[14,6],[9,6],[9,4],[12,4],[12,1],[7,1],[7,4]]}],"events":[{"wave":1,"type":"choice_open","label":"W1 备战后可择一窝点反攻，另一窝继续满额增援","cell":15},{"wave":2,"type":"reinforce","label":"W2 霜窝增援：西窝+4 / 东窝+3（拆除对应窝即真实扣减）","lane":0,"delta_if_demolished":{"den_west":-4,"den_east":-3}},{"wave":3,"type":"reinforce","label":"W3 霜窝增援：西窝+5 / 东窝+4（不动态补怪）","lane":1,"delta_if_demolished":{"den_west":-5,"den_east":-4}},{"wave":4,"type":"reinforce","label":"W4 决胜增援：西窝+5 / 东窝+5（剩单窝后每波仍≥15只）","lane":0,"delta_if_demolished":{"den_west":-5,"den_east":-5}}]}},"wave":{"waves":[{"wave":1,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":49,"lane":0,"enemy":"slime"},{"at_tick":58,"lane":0,"enemy":"armadillo"},{"at_tick":67,"lane":0,"enemy":"slime"},{"at_tick":76,"lane":0,"enemy":"slime"},{"at_tick":85,"lane":0,"enemy":"armadillo"},{"at_tick":7,"lane":1,"enemy":"armadillo"},{"at_tick":16,"lane":1,"enemy":"slime"},{"at_tick":25,"lane":1,"enemy":"slime"},{"at_tick":34,"lane":1,"enemy":"armadillo"},{"at_tick":43,"lane":1,"enemy":"slime"},{"at_tick":52,"lane":1,"enemy":"slime"},{"at_tick":61,"lane":1,"enemy":"armadillo"},{"at_tick":70,"lane":1,"enemy":"slime"},{"at_tick":79,"lane":1,"enemy":"slime"},{"at_tick":88,"lane":1,"enemy":"armadillo"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":15,"counts":10,"start_tick":4,"tail_tick":94},{"cell":104,"counts":10,"start_tick":4,"tail_tick":94}],"note":"前端模拟样本：未经过DOT真实承载验证"}},{"wave":2,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":49,"lane":0,"enemy":"slime"},{"at_tick":58,"lane":0,"enemy":"armadillo"},{"at_tick":67,"lane":0,"enemy":"slime"},{"at_tick":76,"lane":0,"enemy":"slime"},{"at_tick":85,"lane":0,"enemy":"armadillo"},{"at_tick":94,"lane":0,"enemy":"slime"},{"at_tick":7,"lane":1,"enemy":"armadillo"},{"at_tick":16,"lane":1,"enemy":"slime"},{"at_tick":25,"lane":1,"enemy":"slime"},{"at_tick":34,"lane":1,"enemy":"armadillo"},{"at_tick":43,"lane":1,"enemy":"slime"},{"at_tick":52,"lane":1,"enemy":"slime"},{"at_tick":61,"lane":1,"enemy":"armadillo"},{"at_tick":70,"lane":1,"enemy":"slime"},{"at_tick":79,"lane":1,"enemy":"slime"},{"at_tick":88,"lane":1,"enemy":"armadillo"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":15,"counts":11,"start_tick":4,"tail_tick":103},{"cell":104,"counts":10,"start_tick":4,"tail_tick":94}],"note":"前端模拟样本：未经过DOT真实承载验证"}},{"wave":3,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":49,"lane":0,"enemy":"slime"},{"at_tick":58,"lane":0,"enemy":"armadillo"},{"at_tick":67,"lane":0,"enemy":"slime"},{"at_tick":76,"lane":0,"enemy":"slime"},{"at_tick":85,"lane":0,"enemy":"armadillo"},{"at_tick":94,"lane":0,"enemy":"slime"},{"at_tick":103,"lane":0,"enemy":"slime"},{"at_tick":7,"lane":1,"enemy":"armadillo"},{"at_tick":16,"lane":1,"enemy":"slime"},{"at_tick":25,"lane":1,"enemy":"slime"},{"at_tick":34,"lane":1,"enemy":"armadillo"},{"at_tick":43,"lane":1,"enemy":"slime"},{"at_tick":52,"lane":1,"enemy":"slime"},{"at_tick":61,"lane":1,"enemy":"armadillo"},{"at_tick":70,"lane":1,"enemy":"slime"},{"at_tick":79,"lane":1,"enemy":"slime"},{"at_tick":88,"lane":1,"enemy":"armadillo"},{"at_tick":97,"lane":1,"enemy":"slime"},{"at_tick":106,"lane":1,"enemy":"slime"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":15,"counts":12,"start_tick":4,"tail_tick":112},{"cell":104,"counts":12,"start_tick":4,"tail_tick":112}],"note":"前端模拟样本：未经过DOT真实承载验证"}},{"wave":4,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":49,"lane":0,"enemy":"slime"},{"at_tick":58,"lane":0,"enemy":"armadillo"},{"at_tick":67,"lane":0,"enemy":"slime"},{"at_tick":76,"lane":0,"enemy":"slime"},{"at_tick":85,"lane":0,"enemy":"armadillo"},{"at_tick":94,"lane":0,"enemy":"slime"},{"at_tick":103,"lane":0,"enemy":"slime"},{"at_tick":112,"lane":0,"enemy":"armadillo"},{"at_tick":7,"lane":1,"enemy":"armadillo"},{"at_tick":16,"lane":1,"enemy":"slime"},{"at_tick":25,"lane":1,"enemy":"slime"},{"at_tick":34,"lane":1,"enemy":"armadillo"},{"at_tick":43,"lane":1,"enemy":"slime"},{"at_tick":52,"lane":1,"enemy":"slime"},{"at_tick":61,"lane":1,"enemy":"armadillo"},{"at_tick":70,"lane":1,"enemy":"slime"},{"at_tick":79,"lane":1,"enemy":"slime"},{"at_tick":88,"lane":1,"enemy":"armadillo"},{"at_tick":97,"lane":1,"enemy":"slime"},{"at_tick":106,"lane":1,"enemy":"slime"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":15,"counts":13,"start_tick":4,"tail_tick":121},{"cell":104,"counts":12,"start_tick":4,"tail_tick":112}],"note":"前端模拟样本：未经过DOT真实承载验证"}}]},"report":{"actors":{"bigmouth":{"cost":2,"radius":104,"high_radius":104,"opening_affordable":true,"role":"front"},"claude":{"cost":4,"radius":220,"high_radius":252,"opening_affordable":true,"role":"ranged"},"deepseek":{"cost":4,"radius":228,"high_radius":260,"opening_affordable":true,"role":"ranged"},"fog":{"cost":3,"radius":180,"high_radius":180,"opening_affordable":true,"role":"front"},"healer":{"cost":2,"radius":204,"high_radius":204,"opening_affordable":true,"role":"support"},"longneck":{"cost":5,"radius":204,"high_radius":236,"opening_affordable":true,"role":"ranged"}},"heat":[{"cell":53,"score":98.0,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.05,0.18],"contact_px":1120,"passes":2},"claude":{"radius":252.0,"cover":[0.48,0.86],"contact_px":224,"passes":2},"deepseek":{"radius":260.0,"cover":[0.48,0.86],"contact_px":224,"passes":2},"fog":{"radius":180.0,"cover":[0.24,0.55],"contact_px":336,"passes":2},"healer":{"radius":204.0,"cover":[0.33,0.64],"contact_px":280,"passes":2},"longneck":{"radius":236.0,"cover":[0.38,0.77],"contact_px":280,"passes":2}}},{"cell":65,"score":88.0,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.1,0.0],"contact_px":392,"passes":1},"claude":{"radius":220.0,"cover":[0.86,0.18],"contact_px":168,"passes":1},"deepseek":{"radius":228.0,"cover":[0.86,0.23],"contact_px":168,"passes":2},"fog":{"radius":180.0,"cover":[0.76,0.14],"contact_px":224,"passes":2},"healer":{"radius":204.0,"cover":[0.86,0.18],"contact_px":168,"passes":1},"longneck":{"radius":204.0,"cover":[0.86,0.18],"contact_px":168,"passes":1}}},{"cell":54,"score":85.8,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.09],"contact_px":392,"passes":1},"claude":{"radius":220.0,"cover":[0.14,0.86],"contact_px":1008,"passes":1},"deepseek":{"radius":228.0,"cover":[0.19,0.86],"contact_px":392,"passes":2},"fog":{"radius":180.0,"cover":[0.1,0.77],"contact_px":1064,"passes":2},"healer":{"radius":204.0,"cover":[0.14,0.86],"contact_px":1008,"passes":1},"longneck":{"radius":204.0,"cover":[0.14,0.86],"contact_px":1008,"passes":1}}},{"cell":51,"score":84.7,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.14,0.14],"contact_px":336,"passes":2},"claude":{"radius":220.0,"cover":[0.62,0.36],"contact_px":168,"passes":2},"deepseek":{"radius":228.0,"cover":[0.67,0.36],"contact_px":168,"passes":2},"fog":{"radius":180.0,"cover":[0.52,0.27],"contact_px":224,"passes":2},"healer":{"radius":204.0,"cover":[0.62,0.36],"contact_px":168,"passes":2},"longneck":{"radius":204.0,"cover":[0.62,0.36],"contact_px":168,"passes":2}}},{"cell":55,"score":83.5,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.14],"contact_px":392,"passes":1},"claude":{"radius":220.0,"cover":[0.1,0.91],"contact_px":1064,"passes":1},"deepseek":{"radius":228.0,"cover":[0.1,0.91],"contact_px":1064,"passes":1},"fog":{"radius":180.0,"cover":[0.05,0.82],"contact_px":1120,"passes":2},"healer":{"radius":204.0,"cover":[0.1,0.91],"contact_px":1064,"passes":1},"longneck":{"radius":204.0,"cover":[0.1,0.91],"contact_px":1064,"passes":1}}},{"cell":68,"score":83.5,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.1,0.18],"contact_px":1064,"passes":2},"claude":{"radius":220.0,"cover":[0.33,0.64],"contact_px":336,"passes":2},"deepseek":{"radius":228.0,"cover":[0.33,0.68],"contact_px":336,"passes":2},"fog":{"radius":180.0,"cover":[0.24,0.55],"contact_px":392,"passes":2},"healer":{"radius":204.0,"cover":[0.33,0.64],"contact_px":336,"passes":2},"longneck":{"radius":204.0,"cover":[0.33,0.64],"contact_px":336,"passes":2}}},{"cell":80,"score":79.7,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.14,0.0],"contact_px":840,"passes":1},"claude":{"radius":220.0,"cover":[0.71,0.14],"contact_px":336,"passes":1},"deepseek":{"radius":228.0,"cover":[0.76,0.18],"contact_px":280,"passes":2},"fog":{"radius":180.0,"cover":[0.67,0.09],"contact_px":336,"passes":2},"healer":{"radius":204.0,"cover":[0.71,0.14],"contact_px":336,"passes":1},"longneck":{"radius":204.0,"cover":[0.71,0.14],"contact_px":336,"passes":1}}},{"cell":39,"score":78.1,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.14],"contact_px":840,"passes":1},"claude":{"radius":220.0,"cover":[0.1,0.73],"contact_px":1064,"passes":1},"deepseek":{"radius":228.0,"cover":[0.14,0.77],"contact_px":336,"passes":2},"fog":{"radius":180.0,"cover":[0.05,0.68],"contact_px":1120,"passes":2},"healer":{"radius":204.0,"cover":[0.1,0.73],"contact_px":1064,"passes":1},"longneck":{"radius":204.0,"cover":[0.1,0.73],"contact_px":1064,"passes":1}}},{"cell":34,"score":74.8,"passes":3,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.33,0.0],"contact_px":168,"passes":1},"claude":{"radius":220.0,"cover":[0.62,0.18],"contact_px":56,"passes":2},"deepseek":{"radius":228.0,"cover":[0.67,0.18],"contact_px":56,"passes":3},"fog":{"radius":180.0,"cover":[0.52,0.14],"contact_px":56,"passes":1},"healer":{"radius":204.0,"cover":[0.62,0.18],"contact_px":56,"passes":2},"longneck":{"radius":204.0,"cover":[0.62,0.18],"contact_px":56,"passes":2}}},{"cell":81,"score":74.2,"passes":3,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.24,0.05],"contact_px":896,"passes":1},"claude":{"radius":220.0,"cover":[0.52,0.27],"contact_px":336,"passes":2},"deepseek":{"radius":228.0,"cover":[0.57,0.27],"contact_px":336,"passes":3},"fog":{"radius":180.0,"cover":[0.48,0.27],"contact_px":336,"passes":2},"healer":{"radius":204.0,"cover":[0.52,0.27],"contact_px":336,"passes":2},"longneck":{"radius":204.0,"cover":[0.52,0.27],"contact_px":336,"passes":2}}},{"cell":38,"score":73.7,"passes":3,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.23],"contact_px":896,"passes":1},"claude":{"radius":220.0,"cover":[0.24,0.55],"contact_px":280,"passes":2},"deepseek":{"radius":228.0,"cover":[0.24,0.59],"contact_px":280,"passes":3},"fog":{"radius":180.0,"cover":[0.24,0.5],"contact_px":280,"passes":2},"healer":{"radius":204.0,"cover":[0.24,0.55],"contact_px":280,"passes":2},"longneck":{"radius":204.0,"cover":[0.24,0.55],"contact_px":280,"passes":2}}},{"cell":56,"score":73.1,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.23],"contact_px":448,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.77],"contact_px":56,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.82],"contact_px":56,"passes":2},"fog":{"radius":180.0,"cover":[0.0,0.64],"contact_px":112,"passes":2},"healer":{"radius":204.0,"cover":[0.0,0.77],"contact_px":56,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.77],"contact_px":56,"passes":1}}},{"cell":85,"score":73.1,"passes":3,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.32],"contact_px":168,"passes":1},"claude":{"radius":220.0,"cover":[0.14,0.64],"contact_px":1008,"passes":2},"deepseek":{"radius":228.0,"cover":[0.14,0.68],"contact_px":1008,"passes":3},"fog":{"radius":180.0,"cover":[0.14,0.55],"contact_px":1008,"passes":2},"healer":{"radius":204.0,"cover":[0.14,0.64],"contact_px":1008,"passes":2},"longneck":{"radius":204.0,"cover":[0.14,0.64],"contact_px":1008,"passes":2}}},{"cell":21,"score":69.2,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.1,0.09],"contact_px":280,"passes":1},"claude":{"radius":220.0,"cover":[0.38,0.27],"contact_px":168,"passes":2},"deepseek":{"radius":228.0,"cover":[0.43,0.32],"contact_px":112,"passes":2},"fog":{"radius":180.0,"cover":[0.33,0.27],"contact_px":168,"passes":2},"healer":{"radius":204.0,"cover":[0.38,0.27],"contact_px":168,"passes":2},"longneck":{"radius":204.0,"cover":[0.38,0.27],"contact_px":168,"passes":2}}},{"cell":98,"score":68.7,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.1,0.09],"contact_px":1008,"passes":1},"claude":{"radius":220.0,"cover":[0.24,0.41],"contact_px":896,"passes":2},"deepseek":{"radius":228.0,"cover":[0.29,0.45],"contact_px":840,"passes":2},"fog":{"radius":180.0,"cover":[0.24,0.36],"contact_px":896,"passes":2},"healer":{"radius":204.0,"cover":[0.24,0.41],"contact_px":896,"passes":2},"longneck":{"radius":204.0,"cover":[0.24,0.41],"contact_px":896,"passes":2}}},{"cell":33,"score":67.6,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.29,0.0],"contact_px":112,"passes":2},"claude":{"radius":220.0,"cover":[0.62,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.67,0.05],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.62,0.0],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.62,0.0],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.62,0.0],"contact_px":0,"passes":1}}},{"cell":86,"score":66.0,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.27],"contact_px":112,"passes":2},"claude":{"radius":220.0,"cover":[0.0,0.59],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.05,0.64],"contact_px":1064,"passes":2},"fog":{"radius":180.0,"cover":[0.0,0.59],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.59],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.59],"contact_px":0,"passes":1}}},{"cell":32,"score":64.8,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.24,0.0],"contact_px":56,"passes":2},"claude":{"radius":220.0,"cover":[0.62,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.67,0.0],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.62,0.0],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.62,0.0],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.62,0.0],"contact_px":0,"passes":1}}},{"cell":41,"score":63.2,"passes":3,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.23],"contact_px":616,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.55],"contact_px":336,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.64],"contact_px":168,"passes":3},"fog":{"radius":180.0,"cover":[0.0,0.5],"contact_px":392,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.55],"contact_px":336,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.55],"contact_px":336,"passes":1}}},{"cell":87,"score":63.2,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.23],"contact_px":56,"passes":2},"claude":{"radius":220.0,"cover":[0.0,0.59],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.64],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.59],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.59],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.59],"contact_px":0,"passes":1}}},{"cell":46,"score":62.1,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.1,0.0],"contact_px":560,"passes":1},"claude":{"radius":220.0,"cover":[0.57,0.0],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.62,0.0],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.48,0.0],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.57,0.0],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.57,0.0],"contact_px":0,"passes":2}}},{"cell":114,"score":61.0,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.09],"contact_px":224,"passes":1},"claude":{"radius":220.0,"cover":[0.19,0.41],"contact_px":952,"passes":2},"deepseek":{"radius":228.0,"cover":[0.19,0.41],"contact_px":952,"passes":2},"fog":{"radius":180.0,"cover":[0.14,0.32],"contact_px":952,"passes":1},"healer":{"radius":204.0,"cover":[0.19,0.41],"contact_px":952,"passes":2},"longneck":{"radius":204.0,"cover":[0.19,0.41],"contact_px":952,"passes":2}}},{"cell":7,"score":58.8,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.09],"contact_px":952,"passes":1},"claude":{"radius":220.0,"cover":[0.19,0.27],"contact_px":224,"passes":1},"deepseek":{"radius":228.0,"cover":[0.24,0.32],"contact_px":224,"passes":2},"fog":{"radius":180.0,"cover":[0.14,0.27],"contact_px":224,"passes":1},"healer":{"radius":204.0,"cover":[0.19,0.27],"contact_px":224,"passes":1},"longneck":{"radius":204.0,"cover":[0.19,0.27],"contact_px":224,"passes":1}}},{"cell":112,"score":58.8,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.1,0.0],"contact_px":952,"passes":1},"claude":{"radius":220.0,"cover":[0.29,0.23],"contact_px":840,"passes":2},"deepseek":{"radius":228.0,"cover":[0.29,0.27],"contact_px":840,"passes":2},"fog":{"radius":180.0,"cover":[0.29,0.18],"contact_px":840,"passes":2},"healer":{"radius":204.0,"cover":[0.29,0.23],"contact_px":840,"passes":2},"longneck":{"radius":204.0,"cover":[0.29,0.23],"contact_px":840,"passes":2}}},{"cell":113,"score":58.8,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.05,0.05],"contact_px":1008,"passes":1},"claude":{"radius":220.0,"cover":[0.24,0.32],"contact_px":896,"passes":2},"deepseek":{"radius":228.0,"cover":[0.24,0.32],"contact_px":896,"passes":2},"fog":{"radius":180.0,"cover":[0.24,0.27],"contact_px":896,"passes":2},"healer":{"radius":204.0,"cover":[0.24,0.32],"contact_px":896,"passes":2},"longneck":{"radius":204.0,"cover":[0.24,0.32],"contact_px":896,"passes":2}}},{"cell":58,"score":58.2,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.14],"contact_px":560,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.55],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.0,0.55],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.0,0.45],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.0,0.55],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.0,0.55],"contact_px":0,"passes":2}}},{"cell":110,"score":57.2,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.14,0.0],"contact_px":840,"passes":1},"claude":{"radius":220.0,"cover":[0.43,0.05],"contact_px":672,"passes":1},"deepseek":{"radius":228.0,"cover":[0.48,0.05],"contact_px":392,"passes":2},"fog":{"radius":180.0,"cover":[0.33,0.0],"contact_px":728,"passes":1},"healer":{"radius":204.0,"cover":[0.43,0.05],"contact_px":672,"passes":1},"longneck":{"radius":204.0,"cover":[0.43,0.05],"contact_px":672,"passes":1}}},{"cell":2,"score":56.6,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.14,0.0],"contact_px":56,"passes":1},"claude":{"radius":220.0,"cover":[0.48,0.0],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.52,0.0],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.38,0.0],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.48,0.0],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.48,0.0],"contact_px":0,"passes":2}}},{"cell":3,"score":56.6,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.14,0.0],"contact_px":112,"passes":1},"claude":{"radius":220.0,"cover":[0.52,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.52,0.0],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.48,0.0],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.52,0.0],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.52,0.0],"contact_px":0,"passes":1}}},{"cell":31,"score":56.6,"passes":3,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.19,0.0],"contact_px":0,"passes":2},"claude":{"radius":220.0,"cover":[0.48,0.0],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.52,0.0],"contact_px":0,"passes":3},"fog":{"radius":180.0,"cover":[0.48,0.0],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.48,0.0],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.48,0.0],"contact_px":0,"passes":2}}},{"cell":116,"score":55.5,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.14],"contact_px":112,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.5],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.5],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.45],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.0,0.5],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.5],"contact_px":0,"passes":1}}},{"cell":117,"score":55.5,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.14],"contact_px":56,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.45],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.0,0.5],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.0,0.36],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.0,0.45],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.0,0.45],"contact_px":0,"passes":2}}},{"cell":45,"score":54.4,"passes":2,"by_actor":{"claude":{"radius":220.0,"cover":[0.43,0.0],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.48,0.0],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.33,0.0],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.43,0.0],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.43,0.0],"contact_px":0,"passes":2}}},{"cell":109,"score":54.4,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.14,0.0],"contact_px":784,"passes":1},"claude":{"radius":220.0,"cover":[0.43,0.0],"contact_px":616,"passes":1},"deepseek":{"radius":228.0,"cover":[0.48,0.0],"contact_px":448,"passes":2},"fog":{"radius":180.0,"cover":[0.33,0.0],"contact_px":672,"passes":1},"healer":{"radius":204.0,"cover":[0.43,0.0],"contact_px":616,"passes":1},"longneck":{"radius":204.0,"cover":[0.43,0.0],"contact_px":616,"passes":1}}},{"cell":111,"score":53.9,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.14,0.0],"contact_px":896,"passes":1},"claude":{"radius":220.0,"cover":[0.33,0.14],"contact_px":784,"passes":2},"deepseek":{"radius":228.0,"cover":[0.33,0.14],"contact_px":784,"passes":2},"fog":{"radius":180.0,"cover":[0.33,0.09],"contact_px":784,"passes":2},"healer":{"radius":204.0,"cover":[0.33,0.14],"contact_px":784,"passes":2},"longneck":{"radius":204.0,"cover":[0.33,0.14],"contact_px":784,"passes":2}}},{"cell":4,"score":53.3,"passes":1,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.14,0.0],"contact_px":168,"passes":1},"claude":{"radius":220.0,"cover":[0.48,0.09],"contact_px":56,"passes":1},"deepseek":{"radius":228.0,"cover":[0.48,0.09],"contact_px":56,"passes":1},"fog":{"radius":180.0,"cover":[0.43,0.05],"contact_px":56,"passes":1},"healer":{"radius":204.0,"cover":[0.48,0.09],"contact_px":56,"passes":1},"longneck":{"radius":204.0,"cover":[0.48,0.09],"contact_px":56,"passes":1}}},{"cell":5,"score":52.8,"passes":1,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.1,0.0],"contact_px":224,"passes":1},"claude":{"radius":220.0,"cover":[0.38,0.18],"contact_px":112,"passes":1},"deepseek":{"radius":228.0,"cover":[0.38,0.18],"contact_px":112,"passes":1},"fog":{"radius":180.0,"cover":[0.33,0.14],"contact_px":112,"passes":1},"healer":{"radius":204.0,"cover":[0.38,0.18],"contact_px":112,"passes":1},"longneck":{"radius":204.0,"cover":[0.38,0.18],"contact_px":112,"passes":1}}},{"cell":9,"score":52.8,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.14],"contact_px":840,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.41],"contact_px":672,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.45],"contact_px":392,"passes":2},"fog":{"radius":180.0,"cover":[0.0,0.32],"contact_px":728,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.41],"contact_px":672,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.41],"contact_px":672,"passes":1}}},{"cell":10,"score":52.8,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.14],"contact_px":784,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.41],"contact_px":616,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.45],"contact_px":448,"passes":2},"fog":{"radius":180.0,"cover":[0.0,0.32],"contact_px":672,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.41],"contact_px":616,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.41],"contact_px":616,"passes":1}}},{"cell":115,"score":52.2,"passes":1,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.14],"contact_px":168,"passes":1},"claude":{"radius":220.0,"cover":[0.1,0.45],"contact_px":1008,"passes":1},"deepseek":{"radius":228.0,"cover":[0.1,0.45],"contact_px":1008,"passes":1},"fog":{"radius":180.0,"cover":[0.05,0.41],"contact_px":1008,"passes":1},"healer":{"radius":204.0,"cover":[0.1,0.45],"contact_px":1008,"passes":1},"longneck":{"radius":204.0,"cover":[0.1,0.45],"contact_px":1008,"passes":1}}},{"cell":6,"score":50.6,"passes":1,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.05,0.05],"contact_px":280,"passes":1},"claude":{"radius":220.0,"cover":[0.29,0.23],"contact_px":168,"passes":1},"deepseek":{"radius":228.0,"cover":[0.29,0.23],"contact_px":168,"passes":1},"fog":{"radius":180.0,"cover":[0.24,0.23],"contact_px":168,"passes":1},"healer":{"radius":204.0,"cover":[0.29,0.23],"contact_px":168,"passes":1},"longneck":{"radius":204.0,"cover":[0.29,0.23],"contact_px":168,"passes":1}}},{"cell":59,"score":50.5,"passes":2,"by_actor":{"claude":{"radius":220.0,"cover":[0.0,0.41],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.0,0.41],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.0,0.32],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.0,0.41],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.0,0.41],"contact_px":0,"passes":2}}},{"cell":30,"score":48.9,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.1,0.0],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.38,0.0],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.38,0.0],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.33,0.0],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.38,0.0],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.38,0.0],"contact_px":0,"passes":2}}},{"cell":108,"score":48.9,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.14,0.0],"contact_px":728,"passes":1},"claude":{"radius":220.0,"cover":[0.33,0.0],"contact_px":616,"passes":1},"deepseek":{"radius":228.0,"cover":[0.38,0.0],"contact_px":504,"passes":2},"fog":{"radius":180.0,"cover":[0.33,0.0],"contact_px":616,"passes":1},"healer":{"radius":204.0,"cover":[0.33,0.0],"contact_px":616,"passes":1},"longneck":{"radius":204.0,"cover":[0.33,0.0],"contact_px":616,"passes":1}}},{"cell":11,"score":47.8,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.14],"contact_px":728,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.32],"contact_px":616,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.36],"contact_px":504,"passes":2},"fog":{"radius":180.0,"cover":[0.0,0.32],"contact_px":616,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.32],"contact_px":616,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.32],"contact_px":616,"passes":1}}},{"cell":1,"score":46.2,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.14,0.0],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.33,0.0],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.33,0.0],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.29,0.0],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.33,0.0],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.33,0.0],"contact_px":0,"passes":2}}},{"cell":44,"score":45.6,"passes":2,"by_actor":{"claude":{"radius":220.0,"cover":[0.0,0.27],"contact_px":504,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.32],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.0,0.23],"contact_px":560,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.27],"contact_px":504,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.27],"contact_px":504,"passes":1}}},{"cell":118,"score":45.6,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.14],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.32],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.0,0.32],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.0,0.27],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.0,0.32],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.0,0.32],"contact_px":0,"passes":2}}},{"cell":8,"score":45.1,"passes":1,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.14],"contact_px":896,"passes":1},"claude":{"radius":220.0,"cover":[0.1,0.32],"contact_px":280,"passes":1},"deepseek":{"radius":228.0,"cover":[0.1,0.32],"contact_px":280,"passes":1},"fog":{"radius":180.0,"cover":[0.05,0.32],"contact_px":280,"passes":1},"healer":{"radius":204.0,"cover":[0.1,0.32],"contact_px":280,"passes":1},"longneck":{"radius":204.0,"cover":[0.1,0.32],"contact_px":280,"passes":1}}},{"cell":91,"score":42.9,"passes":1,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.1,0.0],"contact_px":672,"passes":1},"claude":{"radius":220.0,"cover":[0.33,0.0],"contact_px":504,"passes":1},"deepseek":{"radius":228.0,"cover":[0.38,0.0],"contact_px":504,"passes":1},"fog":{"radius":180.0,"cover":[0.29,0.0],"contact_px":560,"passes":1},"healer":{"radius":204.0,"cover":[0.33,0.0],"contact_px":504,"passes":1},"longneck":{"radius":204.0,"cover":[0.33,0.0],"contact_px":504,"passes":1}}},{"cell":0,"score":41.2,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.1,0.0],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.24,0.0],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.24,0.0],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.19,0.0],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.24,0.0],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.24,0.0],"contact_px":0,"passes":2}}},{"cell":119,"score":40.6,"passes":2,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.09],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.23],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.0,0.23],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.0,0.18],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.23],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.0,0.23],"contact_px":0,"passes":2}}},{"cell":107,"score":40.2,"passes":1,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.1,0.0],"contact_px":728,"passes":1},"claude":{"radius":220.0,"cover":[0.29,0.0],"contact_px":616,"passes":1},"deepseek":{"radius":228.0,"cover":[0.33,0.0],"contact_px":560,"passes":1},"fog":{"radius":180.0,"cover":[0.29,0.0],"contact_px":616,"passes":1},"healer":{"radius":204.0,"cover":[0.29,0.0],"contact_px":616,"passes":1},"longneck":{"radius":204.0,"cover":[0.29,0.0],"contact_px":616,"passes":1}}},{"cell":12,"score":39.6,"passes":1,"by_actor":{"bigmouth":{"radius":104.0,"cover":[0.0,0.09],"contact_px":728,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.27],"contact_px":616,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.32],"contact_px":560,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.27],"contact_px":616,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.27],"contact_px":616,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.27],"contact_px":616,"passes":1}}},{"cell":105,"score":32.5,"passes":1,"by_actor":{"claude":{"radius":220.0,"cover":[0.19,0.0],"contact_px":616,"passes":1},"deepseek":{"radius":228.0,"cover":[0.19,0.0],"contact_px":616,"passes":1},"fog":{"radius":180.0,"cover":[0.14,0.0],"contact_px":672,"passes":1},"healer":{"radius":204.0,"cover":[0.19,0.0],"contact_px":616,"passes":1},"longneck":{"radius":204.0,"cover":[0.19,0.0],"contact_px":616,"passes":1}}}],"advantages":[34,53,81,80],"districts":[{"role":"front","cell":34,"score":74.8},{"role":"back","cell":53,"score":98.0},{"role":"cross","cell":81,"score":74.2},{"role":"hunt","cell":80,"score":79.7}],"score":null,"rejects":[],"tactical_signature":{"ports":2,"lanes":2,"length":20.5,"spread":1,"districts":4,"fire_cover":0.88},"coverage_scope":"模拟样本静态几何覆盖（仅用于前端特殊机制可视化验证，非DOT真实生成或实机胜负）","opening_food":11,"ranged_stop_conditions":[],"actual_first_contact":null,"natural_win":null},"seeds":{"route":450401,"scene":450402,"atmosphere":450403,"treasure":450404,"seal":450405},"versions":{"contract":"garden-q/1.0-mock","build":"m45-gemini-mock-preview"},"candidate_id":"Q04-mock-6067762db10b"}}],"rejections":[],"statistics":{"distinct_routes":null,"scene_attempts":null,"valid":null,"note":"仅前端模拟校验样本，非真实离线生产统计"}},"Q05":{"schema":"garden-q/1.0-mock","mock":true,"data_origin":"m45-gemini-frontend-mock","brief":{"id":"Q05","title":"盛夏溪谷 · 自动水闸","region":"summer","region_no":2,"goal_kind":"sluice","source":"G152-MOCK","seed":450501,"intent":"双入口经中段自动水闸切换北长渠与南短湿地渠；检查单守位能否无代价包办双渠，以及切闸前后覆盖差。","exploratory":false,"mock":true,"data_origin":"m45-gemini-frontend-mock","grid":[15,8],"wave_minimum":15},"recommended":"Q05-A","top":[{"key":"mock-q05-a","data":{"schema":"garden-q/1.0-mock","mock":true,"data_origin":"m45-gemini-frontend-mock","qid":"Q05","id":"Q05-A","brief":{"id":"Q05","title":"盛夏溪谷 · 自动水闸","region":"summer","region_no":2,"goal_kind":"sluice","source":"G152-MOCK","seed":450501,"intent":"双入口经中段自动水闸切换北长渠与南短湿地渠；检查单守位能否无代价包办双渠，以及切闸前后覆盖差。","exploratory":false,"mock":true,"data_origin":"m45-gemini-frontend-mock","grid":[15,8],"wave_minimum":15},"route":{"id":"Q05-mock-route","family":"E","family_label":"鱼腹分水","fingerprint":"5c5f6a8102e7c55122b71f15080927fa","paths":[[[0,1],[3,1],[3,4],[5,4],[5,1],[12,1],[12,5],[13,5]],[[0,6],[3,6],[3,4],[5,4],[5,1],[12,1],[12,5],[13,5]],[[0,1],[3,1],[3,4],[5,4],[5,6],[10,6],[10,5],[12,5],[13,5]],[[0,6],[3,6],[3,4],[5,4],[5,6],[10,6],[10,5],[12,5],[13,5]]],"expanded":[[[0,1],[1,1],[2,1],[3,1],[3,2],[3,3],[3,4],[4,4],[5,4],[5,3],[5,2],[5,1],[6,1],[7,1],[8,1],[9,1],[10,1],[11,1],[12,1],[12,2],[12,3],[12,4],[12,5],[13,5]],[[0,6],[1,6],[2,6],[3,6],[3,5],[3,4],[4,4],[5,4],[5,3],[5,2],[5,1],[6,1],[7,1],[8,1],[9,1],[10,1],[11,1],[12,1],[12,2],[12,3],[12,4],[12,5],[13,5]],[[0,1],[1,1],[2,1],[3,1],[3,2],[3,3],[3,4],[4,4],[5,4],[5,5],[5,6],[6,6],[7,6],[8,6],[9,6],[10,6],[10,5],[11,5],[12,5],[13,5]],[[0,6],[1,6],[2,6],[3,6],[3,5],[3,4],[4,4],[5,4],[5,5],[5,6],[6,6],[7,6],[8,6],[9,6],[10,6],[10,5],[11,5],[12,5],[13,5]]],"road_cells":[15,16,17,18,20,21,22,23,24,25,26,27,33,35,42,48,50,57,63,64,65,72,78,80,85,86,87,88,90,91,92,93,95,96,97,98,99,100],"mouths":[{"cell":15,"lanes":[0,2],"entry":"east","initial_straight":2},{"cell":90,"lanes":[1,3],"entry":"east","initial_straight":2}],"junctions":[{"cell":63,"parents":[48,78],"children":[64]}],"terminal_cell":88,"home_cell":89,"home_facing":"west","reserved_cells":[89],"facility_cells":[23,26,97,99],"lengths":[23,22,19,18],"melee_contact_cells":[0,1,2,3,5,6,7,8,9,10,11,12,19,30,31,32,34,36,37,38,39,40,41,47,49,51,56,62,70,71,73,77,79,83,84,94,101,102,103,105,106,108,110,111,112,113,114,115],"common_tail_steps":0},"scene":{"schema":"m45.b2-scene/1","region":"summer","region_no":2,"background":{"edge":"res://assets/garden_guard_s7_4/summer/road_shoulder_tile.png","path":"res://assets/garden_guard_s7_4/summer/ground.png","road":"res://assets/garden_guard_s7_4/summer/road_tile.png"},"home":{"skin_id":"s74_landmark_home_summer_default","path":"res://tests/m32_home_art/summer/default/west.png","facing":"west","world_rect":[798.0,321.0,92.0,82.0],"source_crop":null,"sill_world":[[816.0,352.0],[816.0,384.0]],"terminal_cell":88,"avoid_cells":[74,89],"covered_legal_foot_cells":[],"skin_fits":{"s74_landmark_home_summer_blue_moon_mill":{"path":"res://tests/m32_home_art/summer/blue_moon_mill/west.png","facing":"west","world_rect":[798.0,321.0,92.0,82.0],"source_crop":null,"sill_world":[[816.0,352.0],[816.0,384.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":null},"s74_landmark_home_summer_brass_lock_granary":{"path":"res://tests/m32_home_art/summer/brass_lock_granary/west.png","facing":"west","world_rect":[798.0,321.0,92.0,82.0],"source_crop":null,"sill_world":[[816.0,352.0],[816.0,384.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":null},"s74_landmark_home_summer_default":{"path":"res://tests/m32_home_art/summer/default/west.png","facing":"west","world_rect":[798.0,321.0,92.0,82.0],"source_crop":null,"sill_world":[[816.0,352.0],[816.0,384.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":null},"s74_landmark_home_summer_double_blue_mill":{"path":"res://tests/m32_home_art/summer/double_blue_mill/west.png","facing":"west","world_rect":[798.0,321.0,92.0,82.0],"source_crop":null,"sill_world":[[816.0,352.0],[816.0,384.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":null},"s74_landmark_home_summer_white_sail_grain_quay":{"path":"res://tests/m32_home_art/summer/white_sail_grain_quay/west.png","facing":"west","world_rect":[798.0,321.0,92.0,82.0],"source_crop":null,"sill_world":[[816.0,352.0],[816.0,384.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":null}},"fit_kind":"mock-preview"},"objects":[{"id":"1:solid:13:s74_summer_hero_blue_roof_shed","group":1,"asset_id":"s74_summer_hero_blue_roof_shed","asset":"res://assets/garden_guard_s7_4/summer/props/hero_blue_roof_shed.png","role":"主景","kind":"solid","world_rect":[769.0,71.0,94,90],"alpha_rect":[769.0,71.0,94,90],"footprint_cells":[13,14,28,29],"scale":[1,1],"rotation":0},{"id":"1:solid:43:s74_summer_hero_riverside_willow","group":1,"asset_id":"s74_summer_hero_riverside_willow","asset":"res://assets/garden_guard_s7_4/summer/props/hero_riverside_willow.png","role":"柳树","kind":"solid","world_rect":[761.0,173.0,110,110],"alpha_rect":[761.0,173.0,110,110],"footprint_cells":[43,44,58,59],"scale":[1,1],"rotation":0},{"id":"2:solid:60:s74_summer_sprite_039","group":2,"asset_id":"s74_summer_sprite_039","asset":"res://assets/garden_guard_s7_4/summer/sprites/s74_summer_sprite_039.png","role":"草丛","kind":"solid","world_rect":[45.0,298.0,86,84],"alpha_rect":[45.0,298.0,86,84],"footprint_cells":[60,61,75,76],"scale":[1,1],"rotation":0},{"id":"2:solid:107:s74_summer_hero_smooth_stone","group":2,"asset_id":"s74_summer_hero_smooth_stone","asset":"res://assets/garden_guard_s7_4/summer/props/hero_smooth_stone.png","role":"溪石","kind":"solid","world_rect":[148.7,459.3,46.7,41.3],"alpha_rect":[148.7,459.3,46.7,41.3],"footprint_cells":[107],"scale":[1,1],"rotation":0},{"id":"3:solid:66:s74_summer_sprite_026","group":3,"asset_id":"s74_summer_sprite_026","asset":"res://assets/garden_guard_s7_4/summer/props/s74_summer_sprite_026.png","role":"林荫","kind":"solid","world_rect":[381.0,296.7,86,86.7],"alpha_rect":[381.0,296.7,86,86.7],"footprint_cells":[66,67,81,82],"scale":[1,1],"rotation":0}],"props":[],"low":[],"accents":[],"edges":[],"groups":[{"id":1,"members":["1:solid:13:s74_summer_hero_blue_roof_shed","1:solid:43:s74_summer_hero_riverside_willow"],"world_rect":[761.0,71.0,110.0,212.0],"footprint_cells":[13,14,28,29,43,44,58,59],"roles":["主景","柳树"],"fingerprint":"0a3f99a27c6363fcc1e4a444"},{"id":2,"members":["2:solid:60:s74_summer_sprite_039","2:solid:107:s74_summer_hero_smooth_stone"],"world_rect":[45.0,298.0,150.4,202.6],"footprint_cells":[60,61,75,76,107],"roles":["草丛","溪石"],"fingerprint":"15588468379521ac9c9877a8"},{"id":3,"members":["3:solid:66:s74_summer_sprite_026"],"world_rect":[381.0,296.7,86.0,86.7],"footprint_cells":[66,67,81,82],"roles":["林荫"],"fingerprint":"7469310d97a746f7db5ec456"}],"resources":{"s74_summer_hero_blue_roof_shed":{"alias":"s74_summer_hero_blue_roof_shed","b2_role":"main","display_size":[94,90],"footprint":[2,2],"path":"res://assets/garden_guard_s7_4/summer/props/hero_blue_roof_shed.png","source_size":[141,135],"tight_alpha_bbox":[2,2,139,133]},"s74_summer_hero_riverside_willow":{"alias":"s74_summer_hero_riverside_willow","b2_role":"tree","display_size":[110,110],"footprint":[2,2],"path":"res://assets/garden_guard_s7_4/summer/props/hero_riverside_willow.png","source_size":[165,165],"tight_alpha_bbox":[2,2,163,163]},"s74_summer_sprite_039":{"alias":"s74_summer_sprite_039","b2_role":"small","display_size":[86,84],"footprint":[2,2],"path":"res://assets/garden_guard_s7_4/summer/sprites/s74_summer_sprite_039.png","source_size":[129,126],"tight_alpha_bbox":[2,2,129,124]},"s74_summer_hero_smooth_stone":{"alias":"s74_summer_hero_smooth_stone","b2_role":"small","display_size":[46.667,41.333],"footprint":[1,1],"path":"res://assets/garden_guard_s7_4/summer/props/hero_smooth_stone.png","source_size":[70,62],"tight_alpha_bbox":[2,2,68,60]},"s74_summer_sprite_026":{"alias":"s74_summer_sprite_026","b2_role":"tree","display_size":[86,86.667],"footprint":[2,2],"path":"res://assets/garden_guard_s7_4/summer/props/s74_summer_sprite_026.png","source_size":[129,130],"tight_alpha_bbox":[2,2,127,128]}},"free_cells":[0,1,2,3,4,5,6,7,8,9,10,11,12,19,30,31,32,34,36,37,38,39,40,41,45,46,47,49,51,52,53,54,55,56,62,68,69,70,71,73,74,77,79,83,84,94,101,102,103,104,105,106,108,109,110,111,112,113,114,115,116,117,118,119],"solid":[13,14,28,29,43,44,58,59,60,61,66,67,75,76,81,82,107],"blocked_click_cells":[74],"click_audit":{"covered_foot_cells":[],"obscured_item_badge_cells":[],"blocked":[74]},"grid":[15,8],"board_size":[960,540],"atmosphere":{"seed":0,"region":"summer","renderer":"mock-static-preview"}},"goal":{"kind":"sluice","home_cell":89,"terminal_cell":88,"home_facing":"west","facility_cells":[23,26,97,99],"high_cell":54,"boxes":{"box":37,"hay":46,"vault":116},"box_footprints":{"box":[37,38,52,53],"hay":[46],"vault":[116]},"seals":[49,55],"special":{"kind":"sluice","summary":"两入口在 (5,4) 水闸分流：北渠绕大弯（23/22步）利长程输出，南渠经湿地短冲（19/18步）减速并逼近仓口。","states":[{"id":"north","label":"北渠开放（长弯绕行）","active_lanes":[0,1],"wetland_active":false},{"id":"south","label":"南渠开放（短湿地渠）","active_lanes":[2,3],"wetland_active":true}],"markers":[{"id":"sluice_main","type":"sluice","cell":65,"label":"自动水闸（5,4）","state":"north"},{"id":"split_north","type":"branch","cell":35,"label":"北渠入口","state":"north","lane":0},{"id":"split_south","type":"branch","cell":80,"label":"南渠入口","state":"south","lane":2},{"id":"wet_1","type":"wetland","cell":97,"label":"湿地减速带 A","state":"south"},{"id":"wet_2","type":"wetland","cell":98,"label":"湿地减速带 B","state":"south"},{"id":"wet_3","type":"wetland","cell":99,"label":"湿地减速带 C","state":"south"}],"paths":[{"id":"sluice_north_0","label":"北入口→北长渠","state":"north","lane":0,"path":[[0,1],[3,1],[3,4],[5,4],[5,1],[12,1],[12,5],[13,5]]},{"id":"sluice_north_1","label":"南入口→北长渠","state":"north","lane":1,"path":[[0,6],[3,6],[3,4],[5,4],[5,1],[12,1],[12,5],[13,5]]},{"id":"sluice_south_0","label":"北入口→南湿地渠","state":"south","lane":2,"path":[[0,1],[3,1],[3,4],[5,4],[5,6],[10,6],[10,5],[12,5],[13,5]]},{"id":"sluice_south_1","label":"南入口→南湿地渠","state":"south","lane":3,"path":[[0,6],[3,6],[3,4],[5,4],[5,6],[10,6],[10,5],[12,5],[13,5]]}],"events":[{"wave":1,"tick":0,"type":"sluice_state","state":"north","label":"W1 默认走北长渠，适合观察长湾火力","cell":65},{"wave":2,"tick":0,"type":"sluice_switch","state":"south","label":"W2 自动切换至南湿地渠（已过闸敌人保持原路）","cell":65},{"wave":3,"tick":90,"type":"sluice_switch","state":"south","label":"W3 波中 4.5s 自动切闸：前半走北、后半走南","cell":65},{"wave":4,"tick":75,"type":"sluice_switch","state":"north","label":"W4 两次换闸：快慢怪交汇合流口 (12,5)","cell":87}]}},"wave":{"waves":[{"wave":1,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":49,"lane":0,"enemy":"slime"},{"at_tick":58,"lane":0,"enemy":"armadillo"},{"at_tick":67,"lane":0,"enemy":"slime"},{"at_tick":7,"lane":1,"enemy":"armadillo"},{"at_tick":16,"lane":1,"enemy":"slime"},{"at_tick":25,"lane":1,"enemy":"slime"},{"at_tick":34,"lane":1,"enemy":"armadillo"},{"at_tick":43,"lane":1,"enemy":"slime"},{"at_tick":52,"lane":1,"enemy":"slime"},{"at_tick":61,"lane":1,"enemy":"armadillo"},{"at_tick":70,"lane":1,"enemy":"slime"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":15,"counts":8,"start_tick":4,"tail_tick":76},{"cell":90,"counts":8,"start_tick":4,"tail_tick":76}],"note":"前端模拟样本：未经过DOT真实承载验证"}},{"wave":2,"spawns":[{"at_tick":10,"lane":2,"enemy":"armadillo"},{"at_tick":19,"lane":2,"enemy":"slime"},{"at_tick":28,"lane":2,"enemy":"slime"},{"at_tick":37,"lane":2,"enemy":"armadillo"},{"at_tick":46,"lane":2,"enemy":"slime"},{"at_tick":55,"lane":2,"enemy":"slime"},{"at_tick":64,"lane":2,"enemy":"armadillo"},{"at_tick":73,"lane":2,"enemy":"slime"},{"at_tick":82,"lane":2,"enemy":"slime"},{"at_tick":13,"lane":3,"enemy":"armadillo"},{"at_tick":22,"lane":3,"enemy":"slime"},{"at_tick":31,"lane":3,"enemy":"slime"},{"at_tick":40,"lane":3,"enemy":"armadillo"},{"at_tick":49,"lane":3,"enemy":"slime"},{"at_tick":58,"lane":3,"enemy":"slime"},{"at_tick":67,"lane":3,"enemy":"armadillo"},{"at_tick":76,"lane":3,"enemy":"slime"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":15,"counts":9,"start_tick":4,"tail_tick":85},{"cell":90,"counts":8,"start_tick":4,"tail_tick":76}],"note":"前端模拟样本：未经过DOT真实承载验证"}},{"wave":3,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":49,"lane":0,"enemy":"slime"},{"at_tick":7,"lane":1,"enemy":"armadillo"},{"at_tick":16,"lane":1,"enemy":"slime"},{"at_tick":25,"lane":1,"enemy":"slime"},{"at_tick":34,"lane":1,"enemy":"armadillo"},{"at_tick":43,"lane":1,"enemy":"slime"},{"at_tick":10,"lane":2,"enemy":"armadillo"},{"at_tick":19,"lane":2,"enemy":"slime"},{"at_tick":28,"lane":2,"enemy":"slime"},{"at_tick":37,"lane":2,"enemy":"armadillo"},{"at_tick":46,"lane":2,"enemy":"slime"},{"at_tick":13,"lane":3,"enemy":"armadillo"},{"at_tick":22,"lane":3,"enemy":"slime"},{"at_tick":31,"lane":3,"enemy":"slime"},{"at_tick":40,"lane":3,"enemy":"armadillo"},{"at_tick":49,"lane":3,"enemy":"slime"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":15,"counts":11,"start_tick":4,"tail_tick":103},{"cell":90,"counts":10,"start_tick":4,"tail_tick":94}],"note":"前端模拟样本：未经过DOT真实承载验证"}},{"wave":4,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":7,"lane":1,"enemy":"armadillo"},{"at_tick":16,"lane":1,"enemy":"slime"},{"at_tick":25,"lane":1,"enemy":"slime"},{"at_tick":34,"lane":1,"enemy":"armadillo"},{"at_tick":43,"lane":1,"enemy":"slime"},{"at_tick":10,"lane":2,"enemy":"armadillo"},{"at_tick":19,"lane":2,"enemy":"slime"},{"at_tick":28,"lane":2,"enemy":"slime"},{"at_tick":37,"lane":2,"enemy":"armadillo"},{"at_tick":46,"lane":2,"enemy":"slime"},{"at_tick":55,"lane":2,"enemy":"slime"},{"at_tick":64,"lane":2,"enemy":"armadillo"},{"at_tick":13,"lane":3,"enemy":"armadillo"},{"at_tick":22,"lane":3,"enemy":"slime"},{"at_tick":31,"lane":3,"enemy":"slime"},{"at_tick":40,"lane":3,"enemy":"armadillo"},{"at_tick":49,"lane":3,"enemy":"slime"},{"at_tick":58,"lane":3,"enemy":"slime"},{"at_tick":67,"lane":3,"enemy":"armadillo"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":15,"counts":12,"start_tick":4,"tail_tick":112},{"cell":90,"counts":12,"start_tick":4,"tail_tick":112}],"note":"前端模拟样本：未经过DOT真实承载验证"}}]},"report":{"actors":{"bell":{"cost":3,"radius":202,"high_radius":202,"opening_affordable":true,"role":"support"},"bigmouth":{"cost":2,"radius":104,"high_radius":104,"opening_affordable":true,"role":"front"},"deepseek":{"cost":4,"radius":228,"high_radius":260,"opening_affordable":true,"role":"ranged"},"fog":{"cost":3,"radius":180,"high_radius":180,"opening_affordable":true,"role":"front"},"healer":{"cost":2,"radius":204,"high_radius":204,"opening_affordable":true,"role":"support"},"longneck":{"cost":5,"radius":204,"high_radius":236,"opening_affordable":true,"role":"ranged"}},"heat":[{"cell":54,"score":96.8,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.46,0.48,0.35,0.37],"contact_px":672,"passes":1},"deepseek":{"radius":260.0,"cover":[0.67,0.7,0.55,0.58],"contact_px":448,"passes":2},"fog":{"radius":180.0,"cover":[0.33,0.35,0.25,0.26],"contact_px":728,"passes":2},"healer":{"radius":204.0,"cover":[0.46,0.48,0.35,0.37],"contact_px":672,"passes":1},"longneck":{"radius":236.0,"cover":[0.58,0.61,0.4,0.42],"contact_px":448,"passes":2}}},{"cell":68,"score":82.5,"passes":3,"by_actor":{"bell":{"radius":202.0,"cover":[0.33,0.35,0.5,0.53],"contact_px":448,"passes":2},"deepseek":{"radius":228.0,"cover":[0.42,0.43,0.55,0.58],"contact_px":392,"passes":3},"fog":{"radius":180.0,"cover":[0.21,0.22,0.45,0.47],"contact_px":448,"passes":2},"healer":{"radius":204.0,"cover":[0.33,0.35,0.5,0.53],"contact_px":448,"passes":2},"longneck":{"radius":204.0,"cover":[0.33,0.35,0.5,0.53],"contact_px":448,"passes":2}}},{"cell":51,"score":78.1,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.54,0.48,0.55,0.47],"contact_px":168,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.13,0.05,0.05],"contact_px":448,"passes":1},"deepseek":{"radius":228.0,"cover":[0.54,0.48,0.55,0.47],"contact_px":168,"passes":1},"fog":{"radius":180.0,"cover":[0.46,0.39,0.45,0.37],"contact_px":224,"passes":1},"healer":{"radius":204.0,"cover":[0.54,0.48,0.55,0.47],"contact_px":168,"passes":1},"longneck":{"radius":204.0,"cover":[0.54,0.48,0.55,0.47],"contact_px":168,"passes":1}}},{"cell":69,"score":76.7,"passes":3,"by_actor":{"bell":{"radius":202.0,"cover":[0.38,0.39,0.4,0.42],"contact_px":728,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.05,0.05],"contact_px":896,"passes":1},"deepseek":{"radius":228.0,"cover":[0.42,0.43,0.45,0.47],"contact_px":448,"passes":3},"fog":{"radius":180.0,"cover":[0.25,0.26,0.35,0.37],"contact_px":784,"passes":2},"healer":{"radius":204.0,"cover":[0.38,0.39,0.4,0.42],"contact_px":728,"passes":2},"longneck":{"radius":204.0,"cover":[0.38,0.39,0.4,0.42],"contact_px":728,"passes":2}}},{"cell":62,"score":76.2,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.46,0.43,0.55,0.53],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.08,0.09,0.1,0.11],"contact_px":280,"passes":1},"deepseek":{"radius":228.0,"cover":[0.46,0.43,0.55,0.53],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.38,0.39,0.45,0.47],"contact_px":56,"passes":1},"healer":{"radius":204.0,"cover":[0.46,0.43,0.55,0.53],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.46,0.43,0.55,0.53],"contact_px":0,"passes":1}}},{"cell":47,"score":75.6,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.5,0.48,0.5,0.47],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.04,0.15,0.05],"contact_px":224,"passes":1},"deepseek":{"radius":228.0,"cover":[0.5,0.48,0.5,0.47],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.46,0.39,0.45,0.37],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.5,0.48,0.5,0.47],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.5,0.48,0.5,0.47],"contact_px":0,"passes":1}}},{"cell":94,"score":75.6,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.21,0.35,0.4,0.58],"contact_px":280,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.09,0.1,0.21],"contact_px":168,"passes":2},"deepseek":{"radius":228.0,"cover":[0.21,0.39,0.45,0.68],"contact_px":280,"passes":1},"fog":{"radius":180.0,"cover":[0.21,0.35,0.4,0.58],"contact_px":280,"passes":1},"healer":{"radius":204.0,"cover":[0.21,0.35,0.4,0.58],"contact_px":280,"passes":1},"longneck":{"radius":204.0,"cover":[0.21,0.35,0.4,0.58],"contact_px":280,"passes":1}}},{"cell":70,"score":73.9,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.42,0.43,0.4,0.42],"contact_px":784,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.1,0.11],"contact_px":896,"passes":1},"deepseek":{"radius":228.0,"cover":[0.42,0.43,0.4,0.42],"contact_px":784,"passes":1},"fog":{"radius":180.0,"cover":[0.33,0.35,0.35,0.37],"contact_px":840,"passes":2},"healer":{"radius":204.0,"cover":[0.42,0.43,0.4,0.42],"contact_px":784,"passes":1},"longneck":{"radius":204.0,"cover":[0.42,0.43,0.4,0.42],"contact_px":784,"passes":1}}},{"cell":34,"score":73.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.54,0.39,0.45,0.26],"contact_px":56,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.25,0.13,0.15,0.0],"contact_px":168,"passes":2},"deepseek":{"radius":228.0,"cover":[0.54,0.39,0.45,0.26],"contact_px":56,"passes":1},"fog":{"radius":180.0,"cover":[0.54,0.39,0.45,0.26],"contact_px":56,"passes":1},"healer":{"radius":204.0,"cover":[0.54,0.39,0.45,0.26],"contact_px":56,"passes":1},"longneck":{"radius":204.0,"cover":[0.54,0.39,0.45,0.26],"contact_px":56,"passes":1}}},{"cell":36,"score":72.8,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.54,0.43,0.35,0.21],"contact_px":168,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.21,0.22,0.0,0.0],"contact_px":504,"passes":1},"deepseek":{"radius":228.0,"cover":[0.54,0.43,0.4,0.26],"contact_px":168,"passes":2},"fog":{"radius":180.0,"cover":[0.5,0.39,0.3,0.16],"contact_px":168,"passes":2},"healer":{"radius":204.0,"cover":[0.54,0.43,0.35,0.21],"contact_px":168,"passes":1},"longneck":{"radius":204.0,"cover":[0.54,0.43,0.35,0.21],"contact_px":168,"passes":1}}},{"cell":19,"score":72.6,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.54,0.35,0.4,0.16],"contact_px":56,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.17,0.09,0.1,0.0],"contact_px":168,"passes":2},"deepseek":{"radius":228.0,"cover":[0.62,0.39,0.45,0.16],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.54,0.35,0.4,0.16],"contact_px":56,"passes":1},"healer":{"radius":204.0,"cover":[0.54,0.35,0.4,0.16],"contact_px":56,"passes":1},"longneck":{"radius":204.0,"cover":[0.54,0.35,0.4,0.16],"contact_px":56,"passes":1}}},{"cell":77,"score":72.3,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.25,0.39,0.35,0.53],"contact_px":224,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.04,0.22,0.05,0.26],"contact_px":336,"passes":1},"deepseek":{"radius":228.0,"cover":[0.29,0.39,0.4,0.53],"contact_px":112,"passes":2},"fog":{"radius":180.0,"cover":[0.21,0.35,0.35,0.53],"contact_px":224,"passes":1},"healer":{"radius":204.0,"cover":[0.25,0.39,0.35,0.53],"contact_px":224,"passes":1},"longneck":{"radius":204.0,"cover":[0.25,0.39,0.35,0.53],"contact_px":224,"passes":1}}},{"cell":32,"score":70.9,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.5,0.3,0.45,0.21],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.21,0.0,0.25,0.0],"contact_px":56,"passes":1},"deepseek":{"radius":228.0,"cover":[0.5,0.35,0.45,0.26],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.46,0.26,0.4,0.16],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.5,0.3,0.45,0.21],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.5,0.3,0.45,0.21],"contact_px":0,"passes":1}}},{"cell":79,"score":69.0,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.29,0.39,0.45,0.58],"contact_px":224,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.22,0.25,0.37],"contact_px":336,"passes":1},"deepseek":{"radius":228.0,"cover":[0.29,0.39,0.45,0.58],"contact_px":224,"passes":1},"fog":{"radius":180.0,"cover":[0.29,0.39,0.45,0.58],"contact_px":224,"passes":1},"healer":{"radius":204.0,"cover":[0.29,0.39,0.45,0.58],"contact_px":224,"passes":1},"longneck":{"radius":204.0,"cover":[0.29,0.39,0.45,0.58],"contact_px":224,"passes":1}}},{"cell":83,"score":68.4,"passes":3,"by_actor":{"bell":{"radius":202.0,"cover":[0.08,0.09,0.5,0.53],"contact_px":448,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.15,0.16],"contact_px":672,"passes":1},"deepseek":{"radius":228.0,"cover":[0.17,0.17,0.55,0.58],"contact_px":448,"passes":3},"fog":{"radius":180.0,"cover":[0.04,0.04,0.5,0.53],"contact_px":448,"passes":1},"healer":{"radius":204.0,"cover":[0.08,0.09,0.5,0.53],"contact_px":448,"passes":1},"longneck":{"radius":204.0,"cover":[0.08,0.09,0.5,0.53],"contact_px":448,"passes":1}}},{"cell":84,"score":68.2,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.12,0.13,0.4,0.42],"contact_px":1120,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.2,0.21],"contact_px":728,"passes":1},"deepseek":{"radius":228.0,"cover":[0.21,0.22,0.5,0.53],"contact_px":840,"passes":2},"fog":{"radius":180.0,"cover":[0.08,0.09,0.4,0.42],"contact_px":1176,"passes":1},"healer":{"radius":204.0,"cover":[0.12,0.13,0.4,0.42],"contact_px":1120,"passes":1},"longneck":{"radius":204.0,"cover":[0.12,0.13,0.4,0.42],"contact_px":1120,"passes":1}}},{"cell":108,"score":67.9,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.12,0.35,0.3,0.58],"contact_px":336,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.09,0.0,0.11],"contact_px":112,"passes":1},"deepseek":{"radius":228.0,"cover":[0.17,0.35,0.35,0.58],"contact_px":280,"passes":1},"fog":{"radius":180.0,"cover":[0.08,0.3,0.25,0.53],"contact_px":336,"passes":2},"healer":{"radius":204.0,"cover":[0.12,0.35,0.3,0.58],"contact_px":336,"passes":1},"longneck":{"radius":204.0,"cover":[0.12,0.35,0.3,0.58],"contact_px":336,"passes":1}}},{"cell":110,"score":67.9,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.12,0.26,0.4,0.58],"contact_px":336,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.1,0.11],"contact_px":560,"passes":1},"deepseek":{"radius":228.0,"cover":[0.17,0.3,0.4,0.58],"contact_px":336,"passes":1},"fog":{"radius":180.0,"cover":[0.08,0.22,0.35,0.53],"contact_px":392,"passes":2},"healer":{"radius":204.0,"cover":[0.12,0.26,0.4,0.58],"contact_px":336,"passes":1},"longneck":{"radius":204.0,"cover":[0.12,0.26,0.4,0.58],"contact_px":336,"passes":1}}},{"cell":109,"score":65.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.12,0.3,0.35,0.58],"contact_px":336,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.04,0.05,0.11],"contact_px":168,"passes":2},"deepseek":{"radius":228.0,"cover":[0.12,0.3,0.35,0.58],"contact_px":336,"passes":1},"fog":{"radius":180.0,"cover":[0.12,0.3,0.35,0.58],"contact_px":336,"passes":1},"healer":{"radius":204.0,"cover":[0.12,0.3,0.35,0.58],"contact_px":336,"passes":1},"longneck":{"radius":204.0,"cover":[0.12,0.3,0.35,0.58],"contact_px":336,"passes":1}}},{"cell":71,"score":63.0,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.38,0.39,0.35,0.37],"contact_px":840,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.13,0.15,0.16],"contact_px":1120,"passes":1},"deepseek":{"radius":228.0,"cover":[0.38,0.39,0.35,0.37],"contact_px":840,"passes":1},"fog":{"radius":180.0,"cover":[0.33,0.35,0.3,0.32],"contact_px":896,"passes":1},"healer":{"radius":204.0,"cover":[0.38,0.39,0.35,0.37],"contact_px":840,"passes":1},"longneck":{"radius":204.0,"cover":[0.38,0.39,0.35,0.37],"contact_px":840,"passes":1}}},{"cell":39,"score":62.4,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.42,0.43,0.1,0.11],"contact_px":672,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.13,0.0,0.0],"contact_px":784,"passes":1},"deepseek":{"radius":228.0,"cover":[0.46,0.48,0.15,0.16],"contact_px":560,"passes":2},"fog":{"radius":180.0,"cover":[0.38,0.39,0.05,0.05],"contact_px":672,"passes":1},"healer":{"radius":204.0,"cover":[0.42,0.43,0.1,0.11],"contact_px":672,"passes":1},"longneck":{"radius":204.0,"cover":[0.42,0.43,0.1,0.11],"contact_px":672,"passes":1}}},{"cell":56,"score":62.4,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.42,0.43,0.3,0.32],"contact_px":784,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.13,0.0,0.0],"contact_px":1064,"passes":1},"deepseek":{"radius":228.0,"cover":[0.42,0.43,0.3,0.32],"contact_px":784,"passes":1},"fog":{"radius":180.0,"cover":[0.38,0.39,0.25,0.26],"contact_px":840,"passes":1},"healer":{"radius":204.0,"cover":[0.42,0.43,0.3,0.32],"contact_px":784,"passes":1},"longneck":{"radius":204.0,"cover":[0.42,0.43,0.3,0.32],"contact_px":784,"passes":1}}},{"cell":31,"score":61.3,"passes":3,"by_actor":{"bell":{"radius":202.0,"cover":[0.33,0.13,0.4,0.16],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.0,0.15,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.38,0.22,0.4,0.21],"contact_px":0,"passes":3},"fog":{"radius":180.0,"cover":[0.29,0.04,0.35,0.05],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.33,0.13,0.4,0.16],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.33,0.13,0.4,0.16],"contact_px":0,"passes":1}}},{"cell":111,"score":60.5,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.08,0.17,0.4,0.53],"contact_px":392,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.15,0.16],"contact_px":560,"passes":1},"deepseek":{"radius":228.0,"cover":[0.08,0.17,0.4,0.53],"contact_px":392,"passes":2},"fog":{"radius":180.0,"cover":[0.04,0.09,0.35,0.42],"contact_px":448,"passes":2},"healer":{"radius":204.0,"cover":[0.08,0.17,0.4,0.53],"contact_px":392,"passes":2},"longneck":{"radius":204.0,"cover":[0.08,0.17,0.4,0.53],"contact_px":392,"passes":2}}},{"cell":45,"score":58.8,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.29,0.22,0.35,0.26],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.29,0.22,0.35,0.26],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.25,0.13,0.3,0.16],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.29,0.22,0.35,0.26],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.29,0.22,0.35,0.26],"contact_px":0,"passes":2}}},{"cell":3,"score":57.7,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.42,0.17,0.3,0.0],"contact_px":0,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.08,0.0,0.1,0.0],"contact_px":112,"passes":1},"deepseek":{"radius":228.0,"cover":[0.46,0.22,0.35,0.05],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.38,0.13,0.3,0.0],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.42,0.17,0.3,0.0],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.42,0.17,0.3,0.0],"contact_px":0,"passes":2}}},{"cell":4,"score":57.4,"passes":3,"by_actor":{"bell":{"radius":202.0,"cover":[0.42,0.22,0.25,0.0],"contact_px":56,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.08,0.04,0.05,0.0],"contact_px":168,"passes":2},"deepseek":{"radius":228.0,"cover":[0.46,0.26,0.3,0.05],"contact_px":56,"passes":3},"fog":{"radius":180.0,"cover":[0.42,0.22,0.25,0.0],"contact_px":56,"passes":2},"healer":{"radius":204.0,"cover":[0.42,0.22,0.25,0.0],"contact_px":56,"passes":2},"longneck":{"radius":204.0,"cover":[0.42,0.22,0.25,0.0],"contact_px":56,"passes":2}}},{"cell":5,"score":57.2,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.42,0.26,0.2,0.0],"contact_px":112,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.08,0.09,0.0,0.0],"contact_px":616,"passes":1},"deepseek":{"radius":228.0,"cover":[0.46,0.3,0.25,0.05],"contact_px":112,"passes":2},"fog":{"radius":180.0,"cover":[0.38,0.26,0.15,0.0],"contact_px":112,"passes":2},"healer":{"radius":204.0,"cover":[0.42,0.26,0.2,0.0],"contact_px":112,"passes":2},"longneck":{"radius":204.0,"cover":[0.42,0.26,0.2,0.0],"contact_px":112,"passes":2}}},{"cell":40,"score":56.6,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.42,0.43,0.15,0.16],"contact_px":728,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.13,0.0,0.0],"contact_px":840,"passes":1},"deepseek":{"radius":228.0,"cover":[0.42,0.43,0.2,0.21],"contact_px":728,"passes":1},"fog":{"radius":180.0,"cover":[0.38,0.39,0.1,0.11],"contact_px":728,"passes":1},"healer":{"radius":204.0,"cover":[0.42,0.43,0.15,0.16],"contact_px":728,"passes":1},"longneck":{"radius":204.0,"cover":[0.42,0.43,0.15,0.16],"contact_px":728,"passes":1}}},{"cell":41,"score":56.6,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.42,0.43,0.2,0.21],"contact_px":784,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.21,0.22,0.0,0.0],"contact_px":896,"passes":1},"deepseek":{"radius":228.0,"cover":[0.42,0.43,0.2,0.21],"contact_px":784,"passes":1},"fog":{"radius":180.0,"cover":[0.38,0.39,0.15,0.16],"contact_px":784,"passes":1},"healer":{"radius":204.0,"cover":[0.42,0.43,0.2,0.21],"contact_px":784,"passes":1},"longneck":{"radius":204.0,"cover":[0.42,0.43,0.2,0.21],"contact_px":784,"passes":1}}},{"cell":101,"score":53.9,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.17,0.17,0.35,0.37],"contact_px":1120,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.04,0.04,0.2,0.21],"contact_px":1232,"passes":1},"deepseek":{"radius":228.0,"cover":[0.17,0.17,0.4,0.42],"contact_px":1120,"passes":1},"fog":{"radius":180.0,"cover":[0.17,0.17,0.35,0.37],"contact_px":1120,"passes":1},"healer":{"radius":204.0,"cover":[0.17,0.17,0.35,0.37],"contact_px":1120,"passes":1},"longneck":{"radius":204.0,"cover":[0.17,0.17,0.35,0.37],"contact_px":1120,"passes":1}}},{"cell":102,"score":53.6,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.17,0.17,0.3,0.32],"contact_px":1120,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.08,0.09,0.15,0.16],"contact_px":1232,"passes":1},"deepseek":{"radius":228.0,"cover":[0.21,0.22,0.35,0.37],"contact_px":1064,"passes":1},"fog":{"radius":180.0,"cover":[0.17,0.17,0.3,0.32],"contact_px":1120,"passes":1},"healer":{"radius":204.0,"cover":[0.17,0.17,0.3,0.32],"contact_px":1120,"passes":1},"longneck":{"radius":204.0,"cover":[0.17,0.17,0.3,0.32],"contact_px":1120,"passes":1}}},{"cell":73,"score":52.2,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.29,0.3,0.25,0.26],"contact_px":952,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.17,0.17,0.1,0.11],"contact_px":1120,"passes":1},"deepseek":{"radius":228.0,"cover":[0.29,0.3,0.25,0.26],"contact_px":952,"passes":1},"fog":{"radius":180.0,"cover":[0.25,0.26,0.2,0.21],"contact_px":1008,"passes":1},"healer":{"radius":204.0,"cover":[0.29,0.3,0.25,0.26],"contact_px":952,"passes":1},"longneck":{"radius":204.0,"cover":[0.29,0.3,0.25,0.26],"contact_px":952,"passes":1}}},{"cell":115,"score":51.4,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.12,0.13,0.4,0.42],"contact_px":1176,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.1,0.11],"contact_px":784,"passes":1},"deepseek":{"radius":228.0,"cover":[0.12,0.13,0.4,0.42],"contact_px":1176,"passes":1},"fog":{"radius":180.0,"cover":[0.04,0.04,0.35,0.37],"contact_px":1232,"passes":1},"healer":{"radius":204.0,"cover":[0.12,0.13,0.4,0.42],"contact_px":1176,"passes":1},"longneck":{"radius":204.0,"cover":[0.12,0.13,0.4,0.42],"contact_px":1176,"passes":1}}},{"cell":30,"score":51.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.29,0.04,0.35,0.05],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.08,0.0,0.1,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.29,0.09,0.35,0.11],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.25,0.0,0.3,0.0],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.29,0.04,0.35,0.05],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.29,0.04,0.35,0.05],"contact_px":0,"passes":1}}},{"cell":6,"score":49.5,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.38,0.3,0.1,0.0],"contact_px":168,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.12,0.13,0.0,0.0],"contact_px":616,"passes":1},"deepseek":{"radius":228.0,"cover":[0.38,0.3,0.1,0.0],"contact_px":168,"passes":2},"fog":{"radius":180.0,"cover":[0.33,0.3,0.05,0.0],"contact_px":168,"passes":2},"healer":{"radius":204.0,"cover":[0.38,0.3,0.1,0.0],"contact_px":168,"passes":2},"longneck":{"radius":204.0,"cover":[0.38,0.3,0.1,0.0],"contact_px":168,"passes":2}}},{"cell":112,"score":49.5,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.04,0.04,0.45,0.47],"contact_px":448,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.15,0.16],"contact_px":616,"passes":1},"deepseek":{"radius":228.0,"cover":[0.04,0.04,0.45,0.47],"contact_px":448,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.0,0.35,0.37],"contact_px":504,"passes":1},"healer":{"radius":204.0,"cover":[0.04,0.04,0.45,0.47],"contact_px":448,"passes":1},"longneck":{"radius":204.0,"cover":[0.04,0.04,0.45,0.47],"contact_px":448,"passes":1}}},{"cell":118,"score":48.9,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.12,0.13,0.25,0.26],"contact_px":1176,"passes":1},"deepseek":{"radius":228.0,"cover":[0.12,0.13,0.25,0.26],"contact_px":1176,"passes":1},"fog":{"radius":180.0,"cover":[0.12,0.13,0.2,0.21],"contact_px":1176,"passes":2},"healer":{"radius":204.0,"cover":[0.12,0.13,0.25,0.26],"contact_px":1176,"passes":1},"longneck":{"radius":204.0,"cover":[0.12,0.13,0.25,0.26],"contact_px":1176,"passes":1}}},{"cell":104,"score":48.6,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.17,0.17,0.15,0.16],"contact_px":1120,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.04,0.04,0.05,0.05],"contact_px":1288,"passes":1},"deepseek":{"radius":228.0,"cover":[0.17,0.17,0.2,0.21],"contact_px":1120,"passes":2},"fog":{"radius":180.0,"cover":[0.12,0.13,0.15,0.16],"contact_px":1176,"passes":1},"healer":{"radius":204.0,"cover":[0.17,0.17,0.15,0.16],"contact_px":1120,"passes":1},"longneck":{"radius":204.0,"cover":[0.17,0.17,0.15,0.16],"contact_px":1120,"passes":1}}},{"cell":103,"score":48.4,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.17,0.17,0.25,0.26],"contact_px":1120,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.08,0.09,0.1,0.11],"contact_px":1232,"passes":1},"deepseek":{"radius":228.0,"cover":[0.17,0.17,0.3,0.32],"contact_px":1120,"passes":1},"fog":{"radius":180.0,"cover":[0.17,0.17,0.25,0.26],"contact_px":1120,"passes":1},"healer":{"radius":204.0,"cover":[0.17,0.17,0.25,0.26],"contact_px":1120,"passes":1},"longneck":{"radius":204.0,"cover":[0.17,0.17,0.25,0.26],"contact_px":1120,"passes":1}}},{"cell":117,"score":48.4,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.12,0.13,0.3,0.32],"contact_px":1176,"passes":1},"deepseek":{"radius":228.0,"cover":[0.17,0.17,0.3,0.32],"contact_px":1120,"passes":1},"fog":{"radius":180.0,"cover":[0.12,0.13,0.3,0.32],"contact_px":1176,"passes":1},"healer":{"radius":204.0,"cover":[0.12,0.13,0.3,0.32],"contact_px":1176,"passes":1},"longneck":{"radius":204.0,"cover":[0.12,0.13,0.3,0.32],"contact_px":1176,"passes":1}}},{"cell":2,"score":47.8,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.33,0.09,0.3,0.0],"contact_px":0,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.12,0.0,0.15,0.0],"contact_px":56,"passes":1},"deepseek":{"radius":228.0,"cover":[0.33,0.09,0.3,0.0],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.29,0.04,0.3,0.0],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.33,0.09,0.3,0.0],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.33,0.09,0.3,0.0],"contact_px":0,"passes":2}}},{"cell":113,"score":47.3,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.0,0.45,0.47],"contact_px":504,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.15,0.16],"contact_px":672,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.0,0.45,0.47],"contact_px":504,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.0,0.35,0.37],"contact_px":560,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.0,0.45,0.47],"contact_px":504,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.0,0.45,0.47],"contact_px":504,"passes":1}}},{"cell":114,"score":46.8,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.04,0.04,0.4,0.42],"contact_px":1232,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.15,0.16],"contact_px":728,"passes":1},"deepseek":{"radius":228.0,"cover":[0.04,0.04,0.4,0.42],"contact_px":1232,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.0,0.35,0.37],"contact_px":616,"passes":1},"healer":{"radius":204.0,"cover":[0.04,0.04,0.4,0.42],"contact_px":1232,"passes":1},"longneck":{"radius":204.0,"cover":[0.04,0.04,0.4,0.42],"contact_px":1232,"passes":1}}},{"cell":74,"score":44.5,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.25,0.26,0.15,0.16],"contact_px":1008,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.04,0.04,0.05,0.05],"contact_px":1288,"passes":1},"deepseek":{"radius":228.0,"cover":[0.25,0.26,0.15,0.16],"contact_px":1008,"passes":1},"fog":{"radius":180.0,"cover":[0.21,0.22,0.15,0.16],"contact_px":1064,"passes":1},"healer":{"radius":204.0,"cover":[0.25,0.26,0.15,0.16],"contact_px":1008,"passes":1},"longneck":{"radius":204.0,"cover":[0.25,0.26,0.15,0.16],"contact_px":1008,"passes":1}}},{"cell":7,"score":40.7,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.33,0.35,0.0,0.0],"contact_px":504,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.13,0.0,0.0],"contact_px":672,"passes":1},"deepseek":{"radius":228.0,"cover":[0.33,0.35,0.0,0.0],"contact_px":504,"passes":1},"fog":{"radius":180.0,"cover":[0.29,0.3,0.0,0.0],"contact_px":560,"passes":1},"healer":{"radius":204.0,"cover":[0.33,0.35,0.0,0.0],"contact_px":504,"passes":1},"longneck":{"radius":204.0,"cover":[0.33,0.35,0.0,0.0],"contact_px":504,"passes":1}}},{"cell":8,"score":40.7,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.33,0.35,0.0,0.0],"contact_px":560,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.13,0.0,0.0],"contact_px":728,"passes":1},"deepseek":{"radius":228.0,"cover":[0.33,0.35,0.0,0.0],"contact_px":560,"passes":1},"fog":{"radius":180.0,"cover":[0.29,0.3,0.0,0.0],"contact_px":616,"passes":1},"healer":{"radius":204.0,"cover":[0.33,0.35,0.0,0.0],"contact_px":560,"passes":1},"longneck":{"radius":204.0,"cover":[0.33,0.35,0.0,0.0],"contact_px":560,"passes":1}}},{"cell":9,"score":40.7,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.33,0.35,0.0,0.0],"contact_px":672,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.13,0.0,0.0],"contact_px":784,"passes":1},"deepseek":{"radius":228.0,"cover":[0.33,0.35,0.0,0.0],"contact_px":672,"passes":1},"fog":{"radius":180.0,"cover":[0.29,0.3,0.0,0.0],"contact_px":672,"passes":1},"healer":{"radius":204.0,"cover":[0.33,0.35,0.0,0.0],"contact_px":672,"passes":1},"longneck":{"radius":204.0,"cover":[0.33,0.35,0.0,0.0],"contact_px":672,"passes":1}}},{"cell":10,"score":40.7,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.33,0.35,0.0,0.0],"contact_px":728,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.13,0.0,0.0],"contact_px":840,"passes":1},"deepseek":{"radius":228.0,"cover":[0.33,0.35,0.0,0.0],"contact_px":728,"passes":1},"fog":{"radius":180.0,"cover":[0.29,0.3,0.0,0.0],"contact_px":728,"passes":1},"healer":{"radius":204.0,"cover":[0.33,0.35,0.0,0.0],"contact_px":728,"passes":1},"longneck":{"radius":204.0,"cover":[0.33,0.35,0.0,0.0],"contact_px":728,"passes":1}}},{"cell":106,"score":40.4,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.04,0.26,0.05,0.32],"contact_px":336,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.13,0.0,0.16],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.04,0.26,0.05,0.32],"contact_px":336,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.22,0.0,0.26],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.04,0.26,0.05,0.32],"contact_px":336,"passes":1},"longneck":{"radius":204.0,"cover":[0.04,0.26,0.05,0.32],"contact_px":336,"passes":1}}},{"cell":11,"score":38.2,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.29,0.3,0.0,0.0],"contact_px":784,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.13,0.0,0.0],"contact_px":896,"passes":1},"deepseek":{"radius":228.0,"cover":[0.29,0.3,0.0,0.0],"contact_px":784,"passes":1},"fog":{"radius":180.0,"cover":[0.29,0.3,0.0,0.0],"contact_px":784,"passes":1},"healer":{"radius":204.0,"cover":[0.29,0.3,0.0,0.0],"contact_px":784,"passes":1},"longneck":{"radius":204.0,"cover":[0.29,0.3,0.0,0.0],"contact_px":784,"passes":1}}},{"cell":12,"score":38.2,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.25,0.26,0.0,0.0],"contact_px":840,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.08,0.09,0.0,0.0],"contact_px":952,"passes":1},"deepseek":{"radius":228.0,"cover":[0.29,0.3,0.0,0.0],"contact_px":840,"passes":1},"fog":{"radius":180.0,"cover":[0.25,0.26,0.0,0.0],"contact_px":840,"passes":1},"healer":{"radius":204.0,"cover":[0.25,0.26,0.0,0.0],"contact_px":840,"passes":1},"longneck":{"radius":204.0,"cover":[0.25,0.26,0.0,0.0],"contact_px":840,"passes":1}}},{"cell":119,"score":37.4,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.12,0.13,0.15,0.16],"contact_px":1176,"passes":1},"deepseek":{"radius":228.0,"cover":[0.12,0.13,0.15,0.16],"contact_px":1176,"passes":1},"fog":{"radius":180.0,"cover":[0.08,0.09,0.1,0.11],"contact_px":1232,"passes":1},"healer":{"radius":204.0,"cover":[0.12,0.13,0.15,0.16],"contact_px":1176,"passes":1},"longneck":{"radius":204.0,"cover":[0.12,0.13,0.15,0.16],"contact_px":1176,"passes":1}}},{"cell":1,"score":37.1,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.25,0.0,0.3,0.0],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.0,0.15,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.25,0.0,0.3,0.0],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.21,0.0,0.25,0.0],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.25,0.0,0.3,0.0],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.25,0.0,0.3,0.0],"contact_px":0,"passes":1}}},{"cell":105,"score":35.2,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.22,0.0,0.26],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.09,0.0,0.11],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.22,0.0,0.26],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.17,0.0,0.21],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.22,0.0,0.26],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.22,0.0,0.26],"contact_px":0,"passes":1}}},{"cell":0,"score":34.6,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.21,0.0,0.25,0.0],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.08,0.0,0.1,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.21,0.0,0.25,0.0],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.17,0.0,0.2,0.0],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.21,0.0,0.25,0.0],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.21,0.0,0.25,0.0],"contact_px":0,"passes":1}}}],"advantages":[79,71,51,69],"districts":[{"role":"front","cell":79,"score":69.0},{"role":"back","cell":71,"score":63.0},{"role":"cross","cell":51,"score":78.1},{"role":"return","cell":69,"score":76.7}],"score":null,"rejects":[],"tactical_signature":{"ports":2,"lanes":4,"length":20.5,"spread":5,"districts":4,"fire_cover":0.821},"coverage_scope":"模拟样本静态几何覆盖（仅用于前端特殊机制可视化验证，非DOT真实生成或实机胜负）","opening_food":12,"ranged_stop_conditions":[],"actual_first_contact":null,"natural_win":null},"seeds":{"route":450501,"scene":450502,"atmosphere":450503,"treasure":450504,"seal":450505},"versions":{"contract":"garden-q/1.0-mock","build":"m45-gemini-mock-preview"},"candidate_id":"Q05-mock-87920a82b766"}}],"rejections":[],"statistics":{"distinct_routes":null,"scene_attempts":null,"valid":null,"note":"仅前端模拟校验样本，非真实离线生产统计"}},"Q06":{"schema":"garden-q/1.0-mock","mock":true,"data_origin":"m45-gemini-frontend-mock","brief":{"id":"Q06","title":"春芽萝卜田 · 双筐分防","region":"spring","region_no":1,"goal_kind":"dual","source":"G056-MOCK","seed":450601,"intent":"上下两只独立萝卜筐各自计血；两条路线分别攻向 A 筐与 B 筐，检验中路集火与两翼分防的机会成本。","exploratory":false,"mock":true,"data_origin":"m45-gemini-frontend-mock","grid":[15,8],"wave_minimum":15},"recommended":"Q06-A","top":[{"key":"mock-q06-a","data":{"schema":"garden-q/1.0-mock","mock":true,"data_origin":"m45-gemini-frontend-mock","qid":"Q06","id":"Q06-A","brief":{"id":"Q06","title":"春芽萝卜田 · 双筐分防","region":"spring","region_no":1,"goal_kind":"dual","source":"G056-MOCK","seed":450601,"intent":"上下两只独立萝卜筐各自计血；两条路线分别攻向 A 筐与 B 筐，检验中路集火与两翼分防的机会成本。","exploratory":false,"mock":true,"data_origin":"m45-gemini-frontend-mock","grid":[15,8],"wave_minimum":15},"route":{"id":"Q06-mock-route","family":"DUAL-MOCK","family_label":"春圃双筐","fingerprint":"afbd7537484205238ddf395c45dcbadd","paths":[[[0,1],[5,1],[5,3],[11,3],[11,1],[12,1]],[[0,6],[6,6],[6,4],[10,4],[10,6],[12,6]]],"expanded":[[[0,1],[1,1],[2,1],[3,1],[4,1],[5,1],[5,2],[5,3],[6,3],[7,3],[8,3],[9,3],[10,3],[11,3],[11,2],[11,1],[12,1]],[[0,6],[1,6],[2,6],[3,6],[4,6],[5,6],[6,6],[6,5],[6,4],[7,4],[8,4],[9,4],[10,4],[10,5],[10,6],[11,6],[12,6]]],"road_cells":[15,16,17,18,19,20,26,27,35,41,50,51,52,53,54,55,56,66,67,68,69,70,81,85,90,91,92,93,94,95,96,100,101,102],"mouths":[{"cell":15,"lanes":[0],"entry":"east","initial_straight":2},{"cell":90,"lanes":[1],"entry":"east","initial_straight":2}],"junctions":[],"terminal_cell":27,"home_cell":28,"home_facing":"west","reserved_cells":[28,103],"facility_cells":[53,68],"lengths":[16,16],"melee_contact_cells":[0,1,2,3,4,5,11,12,21,33,34,36,37,38,39,40,42,49,57,65,71,75,76,77,78,79,80,82,83,84,86,87,97,99,105,106,107,108,109,110,111,115,116,117],"common_tail_steps":0},"scene":{"schema":"m45.b2-scene/1","region":"spring","region_no":1,"background":{"edge":"res://assets/garden_guard_s7_4/spring/road_shoulder_tile.png","path":"res://assets/garden_guard_s7_4/spring/ground.png","road":"res://assets/garden_guard_s7_4/spring/road_tile.png"},"home":{"skin_id":"s74_landmark_home_spring_default","path":"res://tests/m32_home_art/spring/default/west.png","facing":"west","world_rect":[742.0,97.0,92.0,82.0],"source_crop":null,"sill_world":[[760.0,128.0],[760.0,160.0]],"terminal_cell":27,"avoid_cells":[13,28],"covered_legal_foot_cells":[],"skin_fits":{"s74_landmark_home_spring_blue_rain_nursery":{"path":"res://tests/m32_home_art/spring/blue_rain_nursery/west.png","facing":"west","world_rect":[742.0,97.0,92.0,82.0],"source_crop":null,"sill_world":[[760.0,128.0],[760.0,160.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":null},"s74_landmark_home_spring_default":{"path":"res://tests/m32_home_art/spring/default/west.png","facing":"west","world_rect":[742.0,97.0,92.0,82.0],"source_crop":null,"sill_world":[[760.0,128.0],[760.0,160.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":null},"s74_landmark_home_spring_honey_seed_exchange":{"path":"res://tests/m32_home_art/spring/honey_seed_exchange/west.png","facing":"west","world_rect":[742.0,97.0,92.0,82.0],"source_crop":null,"sill_world":[[760.0,128.0],[760.0,160.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":null},"s74_landmark_home_spring_mint_roof_vent":{"path":"res://tests/m32_home_art/spring/mint_roof_vent/west.png","facing":"west","world_rect":[742.0,97.0,92.0,82.0],"source_crop":null,"sill_world":[[760.0,128.0],[760.0,160.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":null},"s74_landmark_home_spring_pear_glass_bloom":{"path":"res://tests/m32_home_art/spring/pear_glass_bloom/west.png","facing":"west","world_rect":[742.0,97.0,92.0,82.0],"source_crop":null,"sill_world":[[760.0,128.0],[760.0,160.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":null}},"fit_kind":"mock-preview"},"objects":[{"id":"2:solid:30:s74_spring_hero_nursery_bed","group":2,"asset_id":"s74_spring_hero_nursery_bed","asset":"res://assets/garden_guard_s7_4/spring/props/hero_nursery_bed.png","role":"育苗畦","kind":"solid","world_rect":[43.7,191.3,144.7,73.3],"alpha_rect":[43.7,191.3,144.7,73.3],"footprint_cells":[30,31,32,45,46,47],"scale":[1,1],"rotation":0},{"id":"2:solid:58:s74_spring_hero_pear_blossom","group":2,"asset_id":"s74_spring_hero_pear_blossom","asset":"res://assets/garden_guard_s7_4/spring/props/hero_pear_blossom.png","role":"梨花树","kind":"solid","world_rect":[762.7,227.0,106.7,114],"alpha_rect":[762.7,227.0,106.7,114],"footprint_cells":[58,59,73,74],"scale":[1,1],"rotation":0},{"id":"3:solid:9:s74_spring_hero_spring_pear","group":3,"asset_id":"s74_spring_hero_spring_pear","asset":"res://assets/garden_guard_s7_4/spring/props/hero_spring_pear.png","role":"春梨","kind":"solid","world_rect":[543.3,64.0,97.3,104],"alpha_rect":[543.3,64.0,97.3,104],"footprint_cells":[9,10,24,25],"scale":[1,1],"rotation":0}],"props":[],"low":[],"accents":[],"edges":[],"groups":[{"id":2,"members":["2:solid:30:s74_spring_hero_nursery_bed","2:solid:58:s74_spring_hero_pear_blossom"],"world_rect":[43.7,191.3,825.7,149.7],"footprint_cells":[30,31,32,45,46,47,58,59,73,74],"roles":["育苗畦","梨花树"],"fingerprint":"76ec55a15f37fc0d588930f6"},{"id":3,"members":["3:solid:9:s74_spring_hero_spring_pear"],"world_rect":[543.3,64.0,97.3,104.0],"footprint_cells":[9,10,24,25],"roles":["春梨"],"fingerprint":"d0906328f746ecf44f94c791"}],"resources":{"s74_spring_hero_nursery_bed":{"alias":"s74_spring_hero_nursery_bed","b2_role":"main","display_size":[144.667,73.333],"footprint":[3,2],"path":"res://assets/garden_guard_s7_4/spring/props/hero_nursery_bed.png","source_size":[217,110],"tight_alpha_bbox":[2,2,215,108]},"s74_spring_hero_pear_blossom":{"alias":"s74_spring_hero_pear_blossom","b2_role":"tree","display_size":[106.667,114],"footprint":[2,2],"path":"res://assets/garden_guard_s7_4/spring/props/hero_pear_blossom.png","source_size":[160,171],"tight_alpha_bbox":[2,2,158,169]},"s74_spring_hero_spring_pear":{"alias":"s74_spring_hero_spring_pear","b2_role":"tree","display_size":[97.333,104],"footprint":[2,2],"path":"res://assets/garden_guard_s7_4/spring/props/hero_spring_pear.png","source_size":[146,156],"tight_alpha_bbox":[2,2,144,154]}},"free_cells":[0,1,2,3,4,5,6,7,8,11,12,13,14,21,22,23,29,33,34,36,37,38,39,40,42,43,44,48,49,57,60,61,62,63,64,65,71,72,75,76,77,78,79,80,82,83,84,86,87,88,89,97,98,99,104,105,106,107,108,109,110,111,112,113,114,115,116,117,118,119],"solid":[9,10,24,25,30,31,32,45,46,47,58,59,73,74],"blocked_click_cells":[13],"click_audit":{"covered_foot_cells":[],"obscured_item_badge_cells":[],"blocked":[13]},"grid":[15,8],"board_size":[960,540],"atmosphere":{"seed":0,"region":"spring","renderer":"mock-static-preview"}},"goal":{"kind":"dual","home_cell":28,"terminal_cell":27,"home_facing":"west","facility_cells":[53,68],"high_cell":37,"boxes":{"box":48,"hay":23,"vault":61},"box_footprints":{"box":[48,49,63,64],"hay":[23],"vault":[61]},"seals":[82,39],"special":{"kind":"dual","summary":"两只独立萝卜筐（北筐 A / 南筐 B）分别独立计血，不共用血条、不借仓库等比放大；单筐失守即判定失败。","markers":[{"id":"basket_a","type":"basket","cell":28,"label":"北萝卜筐 A","lane":0,"hp":6,"target_key":"A"},{"id":"basket_b","type":"basket","cell":103,"label":"南萝卜筐 B","lane":1,"hp":6,"target_key":"B"},{"id":"choke_mid","type":"split_risk","cell":52,"label":"中轴双顾位（距两筐均较远）"}],"paths":[{"id":"dual_lane_a","label":"北筐 A 进攻线","lane":0,"target_id":"basket_a","path":[[0,1],[5,1],[5,3],[11,3],[11,1],[12,1]]},{"id":"dual_lane_b","label":"南筐 B 进攻线","lane":1,"target_id":"basket_b","path":[[0,6],[6,6],[6,4],[10,4],[10,6],[12,6]]}],"events":[{"wave":1,"type":"dual_pressure","label":"W1 北筐与南筐错峰试探（9/8只）","cell":28},{"wave":3,"type":"dual_pressure","label":"W3 两筐同步施压，检验中轴集火与两翼分防","cell":103},{"wave":4,"type":"dual_pressure","label":"W4 南筐高密突进（13只），防漏后方短弯","cell":103}]}},"wave":{"waves":[{"wave":1,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":49,"lane":0,"enemy":"slime"},{"at_tick":58,"lane":0,"enemy":"armadillo"},{"at_tick":67,"lane":0,"enemy":"slime"},{"at_tick":76,"lane":0,"enemy":"slime"},{"at_tick":7,"lane":1,"enemy":"armadillo"},{"at_tick":16,"lane":1,"enemy":"slime"},{"at_tick":25,"lane":1,"enemy":"slime"},{"at_tick":34,"lane":1,"enemy":"armadillo"},{"at_tick":43,"lane":1,"enemy":"slime"},{"at_tick":52,"lane":1,"enemy":"slime"},{"at_tick":61,"lane":1,"enemy":"armadillo"},{"at_tick":70,"lane":1,"enemy":"slime"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":15,"counts":9,"start_tick":4,"tail_tick":85},{"cell":90,"counts":8,"start_tick":4,"tail_tick":76}],"note":"前端模拟样本：未经过DOT真实承载验证"}},{"wave":2,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":49,"lane":0,"enemy":"slime"},{"at_tick":58,"lane":0,"enemy":"armadillo"},{"at_tick":67,"lane":0,"enemy":"slime"},{"at_tick":76,"lane":0,"enemy":"slime"},{"at_tick":85,"lane":0,"enemy":"armadillo"},{"at_tick":7,"lane":1,"enemy":"armadillo"},{"at_tick":16,"lane":1,"enemy":"slime"},{"at_tick":25,"lane":1,"enemy":"slime"},{"at_tick":34,"lane":1,"enemy":"armadillo"},{"at_tick":43,"lane":1,"enemy":"slime"},{"at_tick":52,"lane":1,"enemy":"slime"},{"at_tick":61,"lane":1,"enemy":"armadillo"},{"at_tick":70,"lane":1,"enemy":"slime"},{"at_tick":79,"lane":1,"enemy":"slime"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":15,"counts":10,"start_tick":4,"tail_tick":94},{"cell":90,"counts":9,"start_tick":4,"tail_tick":85}],"note":"前端模拟样本：未经过DOT真实承载验证"}},{"wave":3,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":49,"lane":0,"enemy":"slime"},{"at_tick":58,"lane":0,"enemy":"armadillo"},{"at_tick":67,"lane":0,"enemy":"slime"},{"at_tick":76,"lane":0,"enemy":"slime"},{"at_tick":85,"lane":0,"enemy":"armadillo"},{"at_tick":94,"lane":0,"enemy":"slime"},{"at_tick":7,"lane":1,"enemy":"armadillo"},{"at_tick":16,"lane":1,"enemy":"slime"},{"at_tick":25,"lane":1,"enemy":"slime"},{"at_tick":34,"lane":1,"enemy":"armadillo"},{"at_tick":43,"lane":1,"enemy":"slime"},{"at_tick":52,"lane":1,"enemy":"slime"},{"at_tick":61,"lane":1,"enemy":"armadillo"},{"at_tick":70,"lane":1,"enemy":"slime"},{"at_tick":79,"lane":1,"enemy":"slime"},{"at_tick":88,"lane":1,"enemy":"armadillo"},{"at_tick":97,"lane":1,"enemy":"slime"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":15,"counts":11,"start_tick":4,"tail_tick":103},{"cell":90,"counts":11,"start_tick":4,"tail_tick":103}],"note":"前端模拟样本：未经过DOT真实承载验证"}},{"wave":4,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":49,"lane":0,"enemy":"slime"},{"at_tick":58,"lane":0,"enemy":"armadillo"},{"at_tick":67,"lane":0,"enemy":"slime"},{"at_tick":76,"lane":0,"enemy":"slime"},{"at_tick":85,"lane":0,"enemy":"armadillo"},{"at_tick":94,"lane":0,"enemy":"slime"},{"at_tick":103,"lane":0,"enemy":"slime"},{"at_tick":7,"lane":1,"enemy":"armadillo"},{"at_tick":16,"lane":1,"enemy":"slime"},{"at_tick":25,"lane":1,"enemy":"slime"},{"at_tick":34,"lane":1,"enemy":"armadillo"},{"at_tick":43,"lane":1,"enemy":"slime"},{"at_tick":52,"lane":1,"enemy":"slime"},{"at_tick":61,"lane":1,"enemy":"armadillo"},{"at_tick":70,"lane":1,"enemy":"slime"},{"at_tick":79,"lane":1,"enemy":"slime"},{"at_tick":88,"lane":1,"enemy":"armadillo"},{"at_tick":97,"lane":1,"enemy":"slime"},{"at_tick":106,"lane":1,"enemy":"slime"},{"at_tick":115,"lane":1,"enemy":"armadillo"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":15,"counts":12,"start_tick":4,"tail_tick":112},{"cell":90,"counts":13,"start_tick":4,"tail_tick":121}],"note":"前端模拟样本：未经过DOT真实承载验证"}}]},"report":{"actors":{"bell":{"cost":3,"radius":202,"high_radius":202,"opening_affordable":true,"role":"support"},"bigmouth":{"cost":2,"radius":104,"high_radius":104,"opening_affordable":true,"role":"front"},"claude":{"cost":4,"radius":220,"high_radius":252,"opening_affordable":true,"role":"ranged"},"deepseek":{"cost":4,"radius":228,"high_radius":260,"opening_affordable":true,"role":"ranged"},"fog":{"cost":3,"radius":180,"high_radius":180,"opening_affordable":true,"role":"front"},"healer":{"cost":2,"radius":204,"high_radius":204,"opening_affordable":true,"role":"support"},"longneck":{"cost":5,"radius":204,"high_radius":236,"opening_affordable":true,"role":"ranged"},"mushroom":{"cost":6,"radius":228,"high_radius":260,"opening_affordable":true,"role":"ranged"}},"heat":[{"cell":37,"score":93.0,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.53,0.35],"contact_px":224,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.18,0.0],"contact_px":448,"passes":1},"claude":{"radius":252.0,"cover":[0.76,0.53],"contact_px":168,"passes":1},"deepseek":{"radius":260.0,"cover":[0.76,0.53],"contact_px":168,"passes":1},"fog":{"radius":180.0,"cover":[0.53,0.29],"contact_px":224,"passes":1},"healer":{"radius":204.0,"cover":[0.53,0.35],"contact_px":224,"passes":1},"longneck":{"radius":236.0,"cover":[0.76,0.41],"contact_px":168,"passes":1},"mushroom":{"radius":260.0,"cover":[0.76,0.53],"contact_px":168,"passes":1}}},{"cell":97,"score":85.8,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.29,0.65],"contact_px":392,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.12],"contact_px":336,"passes":1},"claude":{"radius":220.0,"cover":[0.29,0.65],"contact_px":392,"passes":1},"deepseek":{"radius":228.0,"cover":[0.29,0.76],"contact_px":392,"passes":1},"fog":{"radius":180.0,"cover":[0.18,0.59],"contact_px":448,"passes":2},"healer":{"radius":204.0,"cover":[0.29,0.65],"contact_px":392,"passes":1},"longneck":{"radius":204.0,"cover":[0.29,0.65],"contact_px":392,"passes":1},"mushroom":{"radius":228.0,"cover":[0.29,0.76],"contact_px":392,"passes":1}}},{"cell":99,"score":83.0,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.29,0.65],"contact_px":504,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.12],"contact_px":728,"passes":1},"claude":{"radius":220.0,"cover":[0.29,0.65],"contact_px":504,"passes":1},"deepseek":{"radius":228.0,"cover":[0.29,0.71],"contact_px":504,"passes":1},"fog":{"radius":180.0,"cover":[0.18,0.59],"contact_px":560,"passes":2},"healer":{"radius":204.0,"cover":[0.29,0.65],"contact_px":504,"passes":1},"longneck":{"radius":204.0,"cover":[0.29,0.65],"contact_px":504,"passes":1},"mushroom":{"radius":228.0,"cover":[0.29,0.71],"contact_px":504,"passes":1}}},{"cell":38,"score":80.3,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.65,0.41],"contact_px":280,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.18,0.0],"contact_px":504,"passes":1},"claude":{"radius":220.0,"cover":[0.65,0.41],"contact_px":280,"passes":1},"deepseek":{"radius":228.0,"cover":[0.65,0.41],"contact_px":280,"passes":1},"fog":{"radius":180.0,"cover":[0.65,0.29],"contact_px":280,"passes":1},"healer":{"radius":204.0,"cover":[0.65,0.41],"contact_px":280,"passes":1},"longneck":{"radius":204.0,"cover":[0.65,0.41],"contact_px":280,"passes":1},"mushroom":{"radius":228.0,"cover":[0.65,0.41],"contact_px":280,"passes":1}}},{"cell":65,"score":80.3,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.47,0.53],"contact_px":168,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.12],"contact_px":392,"passes":1},"claude":{"radius":220.0,"cover":[0.47,0.53],"contact_px":168,"passes":1},"deepseek":{"radius":228.0,"cover":[0.47,0.59],"contact_px":168,"passes":1},"fog":{"radius":180.0,"cover":[0.41,0.47],"contact_px":224,"passes":1},"healer":{"radius":204.0,"cover":[0.47,0.53],"contact_px":168,"passes":1},"longneck":{"radius":204.0,"cover":[0.47,0.53],"contact_px":168,"passes":1},"mushroom":{"radius":228.0,"cover":[0.47,0.59],"contact_px":168,"passes":1}}},{"cell":83,"score":80.3,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.41,0.65],"contact_px":392,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.18],"contact_px":504,"passes":1},"claude":{"radius":220.0,"cover":[0.41,0.65],"contact_px":392,"passes":1},"deepseek":{"radius":228.0,"cover":[0.41,0.65],"contact_px":392,"passes":1},"fog":{"radius":180.0,"cover":[0.29,0.65],"contact_px":448,"passes":1},"healer":{"radius":204.0,"cover":[0.41,0.65],"contact_px":392,"passes":1},"longneck":{"radius":204.0,"cover":[0.41,0.65],"contact_px":392,"passes":1},"mushroom":{"radius":228.0,"cover":[0.41,0.65],"contact_px":392,"passes":1}}},{"cell":84,"score":80.3,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.41,0.65],"contact_px":448,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.29],"contact_px":560,"passes":1},"claude":{"radius":220.0,"cover":[0.41,0.65],"contact_px":448,"passes":1},"deepseek":{"radius":228.0,"cover":[0.41,0.65],"contact_px":448,"passes":1},"fog":{"radius":180.0,"cover":[0.29,0.65],"contact_px":504,"passes":1},"healer":{"radius":204.0,"cover":[0.41,0.65],"contact_px":448,"passes":1},"longneck":{"radius":204.0,"cover":[0.41,0.65],"contact_px":448,"passes":1},"mushroom":{"radius":228.0,"cover":[0.41,0.65],"contact_px":448,"passes":1}}},{"cell":98,"score":79.8,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.29,0.65],"contact_px":448,"passes":1},"claude":{"radius":220.0,"cover":[0.29,0.65],"contact_px":448,"passes":1},"deepseek":{"radius":228.0,"cover":[0.29,0.76],"contact_px":448,"passes":1},"fog":{"radius":180.0,"cover":[0.18,0.65],"contact_px":504,"passes":1},"healer":{"radius":204.0,"cover":[0.29,0.65],"contact_px":448,"passes":1},"longneck":{"radius":204.0,"cover":[0.29,0.65],"contact_px":448,"passes":1},"mushroom":{"radius":228.0,"cover":[0.29,0.76],"contact_px":448,"passes":1}}},{"cell":22,"score":77.0,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.53,0.24],"contact_px":224,"passes":1},"claude":{"radius":220.0,"cover":[0.53,0.24],"contact_px":224,"passes":1},"deepseek":{"radius":228.0,"cover":[0.65,0.24],"contact_px":168,"passes":2},"fog":{"radius":180.0,"cover":[0.47,0.18],"contact_px":224,"passes":1},"healer":{"radius":204.0,"cover":[0.53,0.24],"contact_px":224,"passes":1},"longneck":{"radius":204.0,"cover":[0.53,0.24],"contact_px":224,"passes":1},"mushroom":{"radius":228.0,"cover":[0.65,0.24],"contact_px":168,"passes":2}}},{"cell":62,"score":73.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.41,0.35],"contact_px":0,"passes":2},"claude":{"radius":220.0,"cover":[0.41,0.35],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.41,0.41],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.24,0.29],"contact_px":56,"passes":2},"healer":{"radius":204.0,"cover":[0.41,0.35],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.41,0.35],"contact_px":0,"passes":2},"mushroom":{"radius":228.0,"cover":[0.41,0.41],"contact_px":0,"passes":2}}},{"cell":79,"score":73.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.24,0.53],"contact_px":336,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.18],"contact_px":168,"passes":1},"claude":{"radius":220.0,"cover":[0.24,0.53],"contact_px":336,"passes":1},"deepseek":{"radius":228.0,"cover":[0.29,0.53],"contact_px":224,"passes":2},"fog":{"radius":180.0,"cover":[0.18,0.53],"contact_px":336,"passes":1},"healer":{"radius":204.0,"cover":[0.24,0.53],"contact_px":336,"passes":1},"longneck":{"radius":204.0,"cover":[0.24,0.53],"contact_px":336,"passes":1},"mushroom":{"radius":228.0,"cover":[0.29,0.53],"contact_px":224,"passes":2}}},{"cell":36,"score":70.4,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.53,0.29],"contact_px":168,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.29,0.0],"contact_px":280,"passes":1},"claude":{"radius":220.0,"cover":[0.53,0.29],"contact_px":168,"passes":1},"deepseek":{"radius":228.0,"cover":[0.53,0.35],"contact_px":168,"passes":1},"fog":{"radius":180.0,"cover":[0.53,0.24],"contact_px":168,"passes":1},"healer":{"radius":204.0,"cover":[0.53,0.29],"contact_px":168,"passes":1},"longneck":{"radius":204.0,"cover":[0.53,0.29],"contact_px":168,"passes":1},"mushroom":{"radius":228.0,"cover":[0.53,0.35],"contact_px":168,"passes":1}}},{"cell":71,"score":70.4,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.41,0.41],"contact_px":560,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.12],"contact_px":672,"passes":1},"claude":{"radius":220.0,"cover":[0.41,0.41],"contact_px":560,"passes":1},"deepseek":{"radius":228.0,"cover":[0.41,0.47],"contact_px":560,"passes":1},"fog":{"radius":180.0,"cover":[0.41,0.41],"contact_px":560,"passes":1},"healer":{"radius":204.0,"cover":[0.41,0.41],"contact_px":560,"passes":1},"longneck":{"radius":204.0,"cover":[0.41,0.41],"contact_px":560,"passes":1},"mushroom":{"radius":228.0,"cover":[0.41,0.47],"contact_px":560,"passes":1}}},{"cell":80,"score":70.4,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.29,0.53],"contact_px":336,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.29],"contact_px":224,"passes":1},"claude":{"radius":220.0,"cover":[0.29,0.53],"contact_px":336,"passes":1},"deepseek":{"radius":228.0,"cover":[0.35,0.53],"contact_px":280,"passes":1},"fog":{"radius":180.0,"cover":[0.24,0.53],"contact_px":336,"passes":1},"healer":{"radius":204.0,"cover":[0.29,0.53],"contact_px":336,"passes":1},"longneck":{"radius":204.0,"cover":[0.29,0.53],"contact_px":336,"passes":1},"mushroom":{"radius":228.0,"cover":[0.35,0.53],"contact_px":280,"passes":1}}},{"cell":34,"score":70.3,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.53,0.18],"contact_px":56,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.29,0.0],"contact_px":168,"passes":1},"claude":{"radius":220.0,"cover":[0.53,0.18],"contact_px":56,"passes":1},"deepseek":{"radius":228.0,"cover":[0.53,0.24],"contact_px":56,"passes":2},"fog":{"radius":180.0,"cover":[0.53,0.06],"contact_px":56,"passes":1},"healer":{"radius":204.0,"cover":[0.53,0.18],"contact_px":56,"passes":1},"longneck":{"radius":204.0,"cover":[0.53,0.18],"contact_px":56,"passes":1},"mushroom":{"radius":228.0,"cover":[0.53,0.24],"contact_px":56,"passes":2}}},{"cell":78,"score":70.3,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.18,0.53],"contact_px":336,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.18],"contact_px":112,"passes":1},"claude":{"radius":220.0,"cover":[0.18,0.53],"contact_px":336,"passes":1},"deepseek":{"radius":228.0,"cover":[0.24,0.53],"contact_px":168,"passes":2},"fog":{"radius":180.0,"cover":[0.06,0.53],"contact_px":392,"passes":1},"healer":{"radius":204.0,"cover":[0.18,0.53],"contact_px":336,"passes":1},"longneck":{"radius":204.0,"cover":[0.18,0.53],"contact_px":336,"passes":1},"mushroom":{"radius":228.0,"cover":[0.24,0.53],"contact_px":168,"passes":2}}},{"cell":57,"score":69.8,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.35,0.35],"contact_px":616,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.0],"contact_px":728,"passes":1},"claude":{"radius":220.0,"cover":[0.35,0.35],"contact_px":616,"passes":1},"deepseek":{"radius":228.0,"cover":[0.41,0.35],"contact_px":560,"passes":1},"fog":{"radius":180.0,"cover":[0.35,0.29],"contact_px":616,"passes":2},"healer":{"radius":204.0,"cover":[0.35,0.35],"contact_px":616,"passes":1},"longneck":{"radius":204.0,"cover":[0.35,0.35],"contact_px":616,"passes":1},"mushroom":{"radius":228.0,"cover":[0.41,0.35],"contact_px":560,"passes":1}}},{"cell":21,"score":67.7,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.53,0.18],"contact_px":168,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.0],"contact_px":280,"passes":1},"claude":{"radius":220.0,"cover":[0.53,0.18],"contact_px":168,"passes":1},"deepseek":{"radius":228.0,"cover":[0.59,0.24],"contact_px":112,"passes":1},"fog":{"radius":180.0,"cover":[0.47,0.12],"contact_px":168,"passes":1},"healer":{"radius":204.0,"cover":[0.53,0.18],"contact_px":168,"passes":1},"longneck":{"radius":204.0,"cover":[0.53,0.18],"contact_px":168,"passes":1},"mushroom":{"radius":228.0,"cover":[0.59,0.24],"contact_px":112,"passes":1}}},{"cell":40,"score":67.1,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.47,0.29],"contact_px":504,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.29,0.0],"contact_px":616,"passes":1},"claude":{"radius":220.0,"cover":[0.47,0.29],"contact_px":504,"passes":1},"deepseek":{"radius":228.0,"cover":[0.47,0.35],"contact_px":504,"passes":1},"fog":{"radius":180.0,"cover":[0.47,0.24],"contact_px":504,"passes":1},"healer":{"radius":204.0,"cover":[0.47,0.29],"contact_px":504,"passes":1},"longneck":{"radius":204.0,"cover":[0.47,0.29],"contact_px":504,"passes":1},"mushroom":{"radius":228.0,"cover":[0.47,0.35],"contact_px":504,"passes":1}}},{"cell":113,"score":67.0,"passes":3,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.65],"contact_px":280,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.65],"contact_px":280,"passes":1},"deepseek":{"radius":228.0,"cover":[0.06,0.65],"contact_px":560,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.53],"contact_px":280,"passes":3},"healer":{"radius":204.0,"cover":[0.0,0.65],"contact_px":280,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.65],"contact_px":280,"passes":1},"mushroom":{"radius":228.0,"cover":[0.06,0.65],"contact_px":560,"passes":1}}},{"cell":33,"score":63.8,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.53,0.06],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.18,0.0],"contact_px":112,"passes":1},"claude":{"radius":220.0,"cover":[0.53,0.06],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.53,0.12],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.53,0.0],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.53,0.06],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.53,0.06],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.53,0.12],"contact_px":0,"passes":2}}},{"cell":72,"score":63.8,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.35,0.35],"contact_px":616,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.06,0.0],"contact_px":728,"passes":1},"claude":{"radius":220.0,"cover":[0.35,0.35],"contact_px":616,"passes":1},"deepseek":{"radius":228.0,"cover":[0.35,0.41],"contact_px":616,"passes":1},"fog":{"radius":180.0,"cover":[0.35,0.35],"contact_px":616,"passes":1},"healer":{"radius":204.0,"cover":[0.35,0.35],"contact_px":616,"passes":1},"longneck":{"radius":204.0,"cover":[0.35,0.35],"contact_px":616,"passes":1},"mushroom":{"radius":228.0,"cover":[0.35,0.41],"contact_px":616,"passes":1}}},{"cell":86,"score":63.8,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.29,0.41],"contact_px":560,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.29],"contact_px":672,"passes":1},"claude":{"radius":220.0,"cover":[0.29,0.41],"contact_px":560,"passes":1},"deepseek":{"radius":228.0,"cover":[0.35,0.41],"contact_px":560,"passes":1},"fog":{"radius":180.0,"cover":[0.24,0.41],"contact_px":616,"passes":1},"healer":{"radius":204.0,"cover":[0.29,0.41],"contact_px":560,"passes":1},"longneck":{"radius":204.0,"cover":[0.29,0.41],"contact_px":560,"passes":1},"mushroom":{"radius":228.0,"cover":[0.35,0.41],"contact_px":560,"passes":1}}},{"cell":112,"score":63.7,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.59],"contact_px":224,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.0,0.06],"contact_px":336,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.59],"contact_px":224,"passes":2},"deepseek":{"radius":228.0,"cover":[0.06,0.59],"contact_px":504,"passes":2},"fog":{"radius":180.0,"cover":[0.0,0.47],"contact_px":224,"passes":2},"healer":{"radius":204.0,"cover":[0.0,0.59],"contact_px":224,"passes":2},"longneck":{"radius":204.0,"cover":[0.0,0.59],"contact_px":224,"passes":2},"mushroom":{"radius":228.0,"cover":[0.06,0.59],"contact_px":504,"passes":2}}},{"cell":114,"score":63.7,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.59],"contact_px":336,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.0,0.06],"contact_px":784,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.59],"contact_px":336,"passes":2},"deepseek":{"radius":228.0,"cover":[0.06,0.59],"contact_px":616,"passes":2},"fog":{"radius":180.0,"cover":[0.0,0.47],"contact_px":336,"passes":2},"healer":{"radius":204.0,"cover":[0.0,0.59],"contact_px":336,"passes":2},"longneck":{"radius":204.0,"cover":[0.0,0.59],"contact_px":336,"passes":2},"mushroom":{"radius":228.0,"cover":[0.06,0.59],"contact_px":616,"passes":2}}},{"cell":87,"score":63.2,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.24,0.35],"contact_px":616,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.12],"contact_px":840,"passes":1},"claude":{"radius":220.0,"cover":[0.24,0.35],"contact_px":616,"passes":1},"deepseek":{"radius":228.0,"cover":[0.29,0.35],"contact_px":616,"passes":2},"fog":{"radius":180.0,"cover":[0.18,0.35],"contact_px":672,"passes":1},"healer":{"radius":204.0,"cover":[0.24,0.35],"contact_px":616,"passes":1},"longneck":{"radius":204.0,"cover":[0.24,0.35],"contact_px":616,"passes":1},"mushroom":{"radius":228.0,"cover":[0.29,0.35],"contact_px":616,"passes":2}}},{"cell":8,"score":60.5,"passes":3,"by_actor":{"bell":{"radius":202.0,"cover":[0.53,0.0],"contact_px":280,"passes":3},"claude":{"radius":220.0,"cover":[0.53,0.0],"contact_px":280,"passes":3},"deepseek":{"radius":228.0,"cover":[0.53,0.06],"contact_px":280,"passes":3},"fog":{"radius":180.0,"cover":[0.29,0.0],"contact_px":280,"passes":3},"healer":{"radius":204.0,"cover":[0.53,0.0],"contact_px":280,"passes":3},"longneck":{"radius":204.0,"cover":[0.53,0.0],"contact_px":280,"passes":3},"mushroom":{"radius":228.0,"cover":[0.53,0.06],"contact_px":280,"passes":3}}},{"cell":42,"score":60.4,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.35,0.18],"contact_px":616,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.24,0.0],"contact_px":728,"passes":1},"claude":{"radius":220.0,"cover":[0.35,0.18],"contact_px":616,"passes":1},"deepseek":{"radius":228.0,"cover":[0.35,0.24],"contact_px":616,"passes":2},"fog":{"radius":180.0,"cover":[0.35,0.06],"contact_px":616,"passes":1},"healer":{"radius":204.0,"cover":[0.35,0.18],"contact_px":616,"passes":1},"longneck":{"radius":204.0,"cover":[0.35,0.18],"contact_px":616,"passes":1},"mushroom":{"radius":228.0,"cover":[0.35,0.24],"contact_px":616,"passes":2}}},{"cell":7,"score":57.2,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.47,0.0],"contact_px":224,"passes":1},"claude":{"radius":220.0,"cover":[0.47,0.0],"contact_px":224,"passes":1},"deepseek":{"radius":228.0,"cover":[0.47,0.06],"contact_px":224,"passes":1},"fog":{"radius":180.0,"cover":[0.35,0.0],"contact_px":224,"passes":2},"healer":{"radius":204.0,"cover":[0.47,0.0],"contact_px":224,"passes":1},"longneck":{"radius":204.0,"cover":[0.47,0.0],"contact_px":224,"passes":1},"mushroom":{"radius":228.0,"cover":[0.47,0.06],"contact_px":224,"passes":1}}},{"cell":77,"score":57.2,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.06,0.35],"contact_px":392,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.18],"contact_px":56,"passes":1},"claude":{"radius":220.0,"cover":[0.06,0.35],"contact_px":392,"passes":1},"deepseek":{"radius":228.0,"cover":[0.12,0.41],"contact_px":112,"passes":2},"fog":{"radius":180.0,"cover":[0.0,0.35],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.06,0.35],"contact_px":392,"passes":1},"longneck":{"radius":204.0,"cover":[0.06,0.35],"contact_px":392,"passes":1},"mushroom":{"radius":228.0,"cover":[0.12,0.41],"contact_px":112,"passes":2}}},{"cell":6,"score":51.2,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.47,0.0],"contact_px":168,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.06,0.0],"contact_px":280,"passes":1},"claude":{"radius":220.0,"cover":[0.47,0.0],"contact_px":168,"passes":1},"deepseek":{"radius":228.0,"cover":[0.47,0.06],"contact_px":168,"passes":1},"fog":{"radius":180.0,"cover":[0.41,0.0],"contact_px":168,"passes":1},"healer":{"radius":204.0,"cover":[0.47,0.0],"contact_px":168,"passes":1},"longneck":{"radius":204.0,"cover":[0.47,0.0],"contact_px":168,"passes":1},"mushroom":{"radius":228.0,"cover":[0.47,0.06],"contact_px":168,"passes":1}}},{"cell":110,"score":51.2,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.47],"contact_px":112,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.18],"contact_px":224,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.47],"contact_px":112,"passes":1},"deepseek":{"radius":228.0,"cover":[0.06,0.47],"contact_px":392,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.41],"contact_px":112,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.47],"contact_px":112,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.47],"contact_px":112,"passes":1},"mushroom":{"radius":228.0,"cover":[0.06,0.47],"contact_px":392,"passes":1}}},{"cell":111,"score":51.2,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.47],"contact_px":168,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.12],"contact_px":280,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.47],"contact_px":168,"passes":1},"deepseek":{"radius":228.0,"cover":[0.06,0.47],"contact_px":448,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.41],"contact_px":168,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.47],"contact_px":168,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.47],"contact_px":168,"passes":1},"mushroom":{"radius":228.0,"cover":[0.06,0.47],"contact_px":448,"passes":1}}},{"cell":3,"score":47.8,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.47,0.0],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.18,0.0],"contact_px":112,"passes":1},"claude":{"radius":220.0,"cover":[0.47,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.47,0.0],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.41,0.0],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.47,0.0],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.47,0.0],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.47,0.0],"contact_px":0,"passes":1}}},{"cell":4,"score":47.8,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.47,0.0],"contact_px":56,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.18,0.0],"contact_px":168,"passes":1},"claude":{"radius":220.0,"cover":[0.47,0.0],"contact_px":56,"passes":1},"deepseek":{"radius":228.0,"cover":[0.47,0.0],"contact_px":56,"passes":1},"fog":{"radius":180.0,"cover":[0.41,0.0],"contact_px":56,"passes":1},"healer":{"radius":204.0,"cover":[0.47,0.0],"contact_px":56,"passes":1},"longneck":{"radius":204.0,"cover":[0.47,0.0],"contact_px":56,"passes":1},"mushroom":{"radius":228.0,"cover":[0.47,0.0],"contact_px":56,"passes":1}}},{"cell":5,"score":47.8,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.47,0.0],"contact_px":112,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.0],"contact_px":224,"passes":1},"claude":{"radius":220.0,"cover":[0.47,0.0],"contact_px":112,"passes":1},"deepseek":{"radius":228.0,"cover":[0.47,0.0],"contact_px":112,"passes":1},"fog":{"radius":180.0,"cover":[0.41,0.0],"contact_px":112,"passes":1},"healer":{"radius":204.0,"cover":[0.47,0.0],"contact_px":112,"passes":1},"longneck":{"radius":204.0,"cover":[0.47,0.0],"contact_px":112,"passes":1},"mushroom":{"radius":228.0,"cover":[0.47,0.0],"contact_px":112,"passes":1}}},{"cell":88,"score":47.8,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.18,0.29],"contact_px":672,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.06],"contact_px":896,"passes":1},"claude":{"radius":220.0,"cover":[0.18,0.29],"contact_px":672,"passes":1},"deepseek":{"radius":228.0,"cover":[0.18,0.29],"contact_px":672,"passes":1},"fog":{"radius":180.0,"cover":[0.06,0.29],"contact_px":728,"passes":1},"healer":{"radius":204.0,"cover":[0.18,0.29],"contact_px":672,"passes":1},"longneck":{"radius":204.0,"cover":[0.18,0.29],"contact_px":672,"passes":1},"mushroom":{"radius":228.0,"cover":[0.18,0.29],"contact_px":672,"passes":1}}},{"cell":108,"score":47.8,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.47],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.18],"contact_px":112,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.47],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.47],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.41],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.47],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.47],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.47],"contact_px":0,"passes":1}}},{"cell":109,"score":47.8,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.47],"contact_px":56,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.18],"contact_px":168,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.47],"contact_px":56,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.47],"contact_px":56,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.41],"contact_px":56,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.47],"contact_px":56,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.47],"contact_px":56,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.47],"contact_px":56,"passes":1}}},{"cell":115,"score":47.8,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.41],"contact_px":560,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.12],"contact_px":784,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.41],"contact_px":560,"passes":1},"deepseek":{"radius":228.0,"cover":[0.06,0.41],"contact_px":672,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.35],"contact_px":616,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.41],"contact_px":560,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.41],"contact_px":560,"passes":1},"mushroom":{"radius":228.0,"cover":[0.06,0.41],"contact_px":672,"passes":1}}},{"cell":60,"score":45.1,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.18,0.24],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.18,0.24],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.18,0.24],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.12,0.18],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.18,0.24],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.18,0.24],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.18,0.24],"contact_px":0,"passes":1}}},{"cell":2,"score":44.5,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.41,0.0],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.18,0.0],"contact_px":56,"passes":1},"claude":{"radius":220.0,"cover":[0.41,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.41,0.0],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.35,0.0],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.41,0.0],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.41,0.0],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.41,0.0],"contact_px":0,"passes":1}}},{"cell":116,"score":44.5,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.35],"contact_px":616,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.18],"contact_px":784,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.35],"contact_px":616,"passes":1},"deepseek":{"radius":228.0,"cover":[0.06,0.35],"contact_px":728,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.29],"contact_px":672,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.35],"contact_px":616,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.35],"contact_px":616,"passes":1},"mushroom":{"radius":228.0,"cover":[0.06,0.35],"contact_px":728,"passes":1}}},{"cell":11,"score":41.2,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.35,0.0],"contact_px":616,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.0],"contact_px":840,"passes":1},"claude":{"radius":220.0,"cover":[0.35,0.0],"contact_px":616,"passes":1},"deepseek":{"radius":228.0,"cover":[0.35,0.0],"contact_px":616,"passes":1},"fog":{"radius":180.0,"cover":[0.29,0.0],"contact_px":672,"passes":1},"healer":{"radius":204.0,"cover":[0.35,0.0],"contact_px":616,"passes":1},"longneck":{"radius":204.0,"cover":[0.35,0.0],"contact_px":616,"passes":1},"mushroom":{"radius":228.0,"cover":[0.35,0.0],"contact_px":616,"passes":1}}},{"cell":43,"score":41.2,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.29,0.06],"contact_px":672,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.06,0.0],"contact_px":896,"passes":1},"claude":{"radius":220.0,"cover":[0.29,0.06],"contact_px":672,"passes":1},"deepseek":{"radius":228.0,"cover":[0.29,0.06],"contact_px":672,"passes":1},"fog":{"radius":180.0,"cover":[0.29,0.0],"contact_px":672,"passes":1},"healer":{"radius":204.0,"cover":[0.29,0.06],"contact_px":672,"passes":1},"longneck":{"radius":204.0,"cover":[0.29,0.06],"contact_px":672,"passes":1},"mushroom":{"radius":228.0,"cover":[0.29,0.06],"contact_px":672,"passes":1}}},{"cell":76,"score":41.2,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.29],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.18],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.29],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.06,0.29],"contact_px":56,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.29],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.29],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.29],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.06,0.29],"contact_px":56,"passes":1}}},{"cell":89,"score":41.2,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.06,0.12],"contact_px":728,"passes":1},"claude":{"radius":220.0,"cover":[0.06,0.12],"contact_px":728,"passes":1},"deepseek":{"radius":228.0,"cover":[0.06,0.18],"contact_px":728,"passes":2},"fog":{"radius":180.0,"cover":[0.0,0.12],"contact_px":840,"passes":1},"healer":{"radius":204.0,"cover":[0.06,0.12],"contact_px":728,"passes":1},"longneck":{"radius":204.0,"cover":[0.06,0.12],"contact_px":728,"passes":1},"mushroom":{"radius":228.0,"cover":[0.06,0.18],"contact_px":728,"passes":2}}},{"cell":107,"score":41.2,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.35],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.18],"contact_px":56,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.35],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.35],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.35],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.35],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.35],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.35],"contact_px":0,"passes":1}}},{"cell":75,"score":38.5,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.24],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.12],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.24],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.06,0.24],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.24],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.24],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.24],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.06,0.24],"contact_px":0,"passes":1}}},{"cell":1,"score":38.0,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.29,0.0],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.18,0.0],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.29,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.29,0.0],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.29,0.0],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.29,0.0],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.29,0.0],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.29,0.0],"contact_px":0,"passes":1}}},{"cell":12,"score":38.0,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.29,0.0],"contact_px":672,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.0],"contact_px":840,"passes":1},"claude":{"radius":220.0,"cover":[0.29,0.0],"contact_px":672,"passes":1},"deepseek":{"radius":228.0,"cover":[0.29,0.0],"contact_px":672,"passes":1},"fog":{"radius":180.0,"cover":[0.24,0.0],"contact_px":728,"passes":1},"healer":{"radius":204.0,"cover":[0.29,0.0],"contact_px":672,"passes":1},"longneck":{"radius":204.0,"cover":[0.29,0.0],"contact_px":672,"passes":1},"mushroom":{"radius":228.0,"cover":[0.29,0.0],"contact_px":672,"passes":1}}},{"cell":106,"score":38.0,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.29],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.18],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.29],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.29],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.29],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.29],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.29],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.29],"contact_px":0,"passes":1}}},{"cell":117,"score":38.0,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.29],"contact_px":672,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.12],"contact_px":840,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.29],"contact_px":672,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.29],"contact_px":672,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.24],"contact_px":728,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.29],"contact_px":672,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.29],"contact_px":672,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.29],"contact_px":672,"passes":1}}},{"cell":0,"score":35.2,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.24,0.0],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.12,0.0],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.24,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.24,0.0],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.24,0.0],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.24,0.0],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.24,0.0],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.24,0.0],"contact_px":0,"passes":1}}},{"cell":13,"score":35.2,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.24,0.0],"contact_px":728,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.06,0.0],"contact_px":896,"passes":1},"claude":{"radius":220.0,"cover":[0.24,0.0],"contact_px":728,"passes":1},"deepseek":{"radius":228.0,"cover":[0.24,0.0],"contact_px":728,"passes":1},"fog":{"radius":180.0,"cover":[0.18,0.0],"contact_px":784,"passes":1},"healer":{"radius":204.0,"cover":[0.24,0.0],"contact_px":728,"passes":1},"longneck":{"radius":204.0,"cover":[0.24,0.0],"contact_px":728,"passes":1},"mushroom":{"radius":228.0,"cover":[0.24,0.0],"contact_px":728,"passes":1}}},{"cell":29,"score":35.2,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.24,0.0],"contact_px":728,"passes":1},"claude":{"radius":220.0,"cover":[0.24,0.0],"contact_px":728,"passes":1},"deepseek":{"radius":228.0,"cover":[0.24,0.0],"contact_px":728,"passes":1},"fog":{"radius":180.0,"cover":[0.18,0.0],"contact_px":784,"passes":1},"healer":{"radius":204.0,"cover":[0.24,0.0],"contact_px":728,"passes":1},"longneck":{"radius":204.0,"cover":[0.24,0.0],"contact_px":728,"passes":1},"mushroom":{"radius":228.0,"cover":[0.24,0.0],"contact_px":728,"passes":1}}},{"cell":44,"score":35.2,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.24,0.0],"contact_px":728,"passes":1},"claude":{"radius":220.0,"cover":[0.24,0.0],"contact_px":728,"passes":1},"deepseek":{"radius":228.0,"cover":[0.24,0.0],"contact_px":728,"passes":1},"fog":{"radius":180.0,"cover":[0.24,0.0],"contact_px":728,"passes":1},"healer":{"radius":204.0,"cover":[0.24,0.0],"contact_px":728,"passes":1},"longneck":{"radius":204.0,"cover":[0.24,0.0],"contact_px":728,"passes":1},"mushroom":{"radius":228.0,"cover":[0.24,0.0],"contact_px":728,"passes":1}}},{"cell":105,"score":35.2,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.24],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.12],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.24],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.24],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.24],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.24],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.24],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.24],"contact_px":0,"passes":1}}},{"cell":118,"score":35.2,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.24],"contact_px":728,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.06],"contact_px":896,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.24],"contact_px":728,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.24],"contact_px":728,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.18],"contact_px":784,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.24],"contact_px":728,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.24],"contact_px":728,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.24],"contact_px":728,"passes":1}}},{"cell":14,"score":31.9,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.18,0.0],"contact_px":784,"passes":1},"claude":{"radius":220.0,"cover":[0.18,0.0],"contact_px":784,"passes":1},"deepseek":{"radius":228.0,"cover":[0.18,0.0],"contact_px":784,"passes":1},"fog":{"radius":180.0,"cover":[0.12,0.0],"contact_px":840,"passes":1},"healer":{"radius":204.0,"cover":[0.18,0.0],"contact_px":784,"passes":1},"longneck":{"radius":204.0,"cover":[0.18,0.0],"contact_px":784,"passes":1},"mushroom":{"radius":228.0,"cover":[0.18,0.0],"contact_px":784,"passes":1}}},{"cell":104,"score":31.9,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.12],"contact_px":840,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.12],"contact_px":840,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.18],"contact_px":784,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.12],"contact_px":840,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.12],"contact_px":840,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.12],"contact_px":840,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.18],"contact_px":784,"passes":1}}},{"cell":119,"score":28.6,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.12],"contact_px":840,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.12],"contact_px":840,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.12],"contact_px":840,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.12],"contact_px":840,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.12],"contact_px":840,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.12],"contact_px":840,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.12],"contact_px":840,"passes":1}}}],"advantages":[34,37,71,62],"districts":[{"role":"front","cell":34,"score":70.3},{"role":"cross","cell":37,"score":93.0},{"role":"back","cell":71,"score":70.4},{"role":"hunt","cell":62,"score":73.1}],"score":null,"rejects":[],"tactical_signature":{"ports":2,"lanes":2,"length":16.0,"spread":0,"districts":4,"fire_cover":0.845},"coverage_scope":"模拟样本静态几何覆盖（仅用于前端特殊机制可视化验证，非DOT真实生成或实机胜负）","opening_food":13,"ranged_stop_conditions":[],"actual_first_contact":null,"natural_win":null},"seeds":{"route":450601,"scene":450602,"atmosphere":450603,"treasure":450604,"seal":450605},"versions":{"contract":"garden-q/1.0-mock","build":"m45-gemini-mock-preview"},"candidate_id":"Q06-mock-2c0a97902b1c"}}],"rejections":[],"statistics":{"distinct_routes":null,"scene_attempts":null,"valid":null,"note":"仅前端模拟校验样本，非真实离线生产统计"}},"Q07":{"schema":"garden-q/1.0-mock","mock":true,"data_origin":"m45-gemini-frontend-mock","brief":{"id":"Q07","title":"金秋丰收镇 · 七站护送","region":"autumn","region_no":3,"goal_kind":"escort","source":"G180-MOCK","seed":450701,"intent":"丰收运菜车沿秋镇长折返停靠7个站点，站点触发伏击与预警；须利用固定位提前布防，车血与仓血分别核对。","exploratory":false,"mock":true,"data_origin":"m45-gemini-frontend-mock","grid":[15,8],"wave_minimum":15},"recommended":"Q07-A","top":[{"key":"mock-q07-a","data":{"schema":"garden-q/1.0-mock","mock":true,"data_origin":"m45-gemini-frontend-mock","qid":"Q07","id":"Q07-A","brief":{"id":"Q07","title":"金秋丰收镇 · 七站护送","region":"autumn","region_no":3,"goal_kind":"escort","source":"G180-MOCK","seed":450701,"intent":"丰收运菜车沿秋镇长折返停靠7个站点，站点触发伏击与预警；须利用固定位提前布防，车血与仓血分别核对。","exploratory":false,"mock":true,"data_origin":"m45-gemini-frontend-mock","grid":[15,8],"wave_minimum":15},"route":{"id":"Q07-mock-route","family":"K","family_label":"四渡长堤","fingerprint":"0c2401ddbf6f3cf6e22738ac51b891fe","paths":[[[0,1],[12,1],[12,3],[2,3],[2,5],[11,5],[11,6],[13,6]]],"expanded":[[[0,1],[1,1],[2,1],[3,1],[4,1],[5,1],[6,1],[7,1],[8,1],[9,1],[10,1],[11,1],[12,1],[12,2],[12,3],[11,3],[10,3],[9,3],[8,3],[7,3],[6,3],[5,3],[4,3],[3,3],[2,3],[2,4],[2,5],[3,5],[4,5],[5,5],[6,5],[7,5],[8,5],[9,5],[10,5],[11,5],[11,6],[12,6],[13,6]]],"road_cells":[15,16,17,18,19,20,21,22,23,24,25,26,27,42,47,48,49,50,51,52,53,54,55,56,57,62,77,78,79,80,81,82,83,84,85,86,101,102,103],"mouths":[{"cell":15,"lanes":[0],"entry":"east","initial_straight":2}],"junctions":[],"terminal_cell":103,"home_cell":104,"home_facing":"west","reserved_cells":[104],"facility_cells":[51],"lengths":[38],"melee_contact_cells":[0,1,2,3,4,5,6,7,8,9,10,11,12,30,31,32,33,34,35,36,37,38,39,40,41,46,61,63,64,65,66,67,68,69,70,71,76,92,93,94,95,96,97,98,99,100,116,117,118],"common_tail_steps":0},"scene":{"schema":"m45.b2-scene/1","region":"autumn","region_no":3,"background":{"edge":"res://assets/garden_guard_s7_4/autumn/road_shoulder_tile.png","path":"res://assets/garden_guard_s7_4/autumn/ground.png","road":"res://assets/garden_guard_s7_4/autumn/road_tile.png"},"home":{"skin_id":"s74_landmark_home_autumn_default","path":"res://tests/m32_home_art/autumn/default/west.png","facing":"west","world_rect":[798.0,377.0,92.0,82.0],"source_crop":null,"sill_world":[[816.0,408.0],[816.0,440.0]],"terminal_cell":103,"avoid_cells":[89,104],"covered_legal_foot_cells":[],"skin_fits":{"s74_landmark_home_autumn_cedar_step_wagon":{"path":"res://tests/m32_home_art/autumn/cedar_step_wagon/west.png","facing":"west","world_rect":[798.0,377.0,92.0,82.0],"source_crop":null,"sill_world":[[816.0,408.0],[816.0,440.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":null},"s74_landmark_home_autumn_cider_bakehouse":{"path":"res://tests/m32_home_art/autumn/cider_bakehouse/west.png","facing":"west","world_rect":[798.0,377.0,92.0,82.0],"source_crop":null,"sill_world":[[816.0,408.0],[816.0,440.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":null},"s74_landmark_home_autumn_default":{"path":"res://tests/m32_home_art/autumn/default/west.png","facing":"west","world_rect":[798.0,377.0,92.0,82.0],"source_crop":null,"sill_world":[[816.0,408.0],[816.0,440.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":null},"s74_landmark_home_autumn_harvest_bell_gate":{"path":"res://tests/m32_home_art/autumn/harvest_bell_gate/west.png","facing":"west","world_rect":[798.0,377.0,92.0,82.0],"source_crop":null,"sill_world":[[816.0,408.0],[816.0,440.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":null},"s74_landmark_home_autumn_orchard_fair_canopy":{"path":"res://tests/m32_home_art/autumn/orchard_fair_canopy/west.png","facing":"west","world_rect":[798.0,377.0,92.0,82.0],"source_crop":null,"sill_world":[[816.0,408.0],[816.0,440.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":null}},"fit_kind":"mock-preview"},"objects":[{"id":"2:solid:13:s74_autumn_hero_copper_barn","group":2,"asset_id":"s74_autumn_hero_copper_barn","asset":"res://assets/garden_guard_s7_4/autumn/props/hero_copper_barn.png","role":"谷仓","kind":"solid","world_rect":[759.3,77.0,113.3,78],"alpha_rect":[759.3,77.0,113.3,78],"footprint_cells":[13,14,28,29],"scale":[1,1],"rotation":0},{"id":"2:solid:43:s74_autumn_hero_harvest_apple_tree","group":2,"asset_id":"s74_autumn_hero_harvest_apple_tree","asset":"res://assets/garden_guard_s7_4/autumn/props/hero_harvest_apple_tree.png","role":"苹果树","kind":"solid","world_rect":[769.0,184.7,94,86.7],"alpha_rect":[769.0,184.7,94,86.7],"footprint_cells":[43,44,58,59],"scale":[1,1],"rotation":0},{"id":"3:solid:72:s74_autumn_cider_press","group":3,"asset_id":"s74_autumn_cider_press","asset":"res://assets/garden_guard_s7_4/autumn/props/s74_autumn_cider_press.png","role":"榨果坊","kind":"solid","world_rect":[711.5,288.1,97,103.7],"alpha_rect":[711.5,288.1,97,103.7],"footprint_cells":[72,73,87,88],"scale":[1,1],"rotation":0}],"props":[],"low":[],"accents":[],"edges":[],"groups":[{"id":2,"members":["2:solid:13:s74_autumn_hero_copper_barn","2:solid:43:s74_autumn_hero_harvest_apple_tree"],"world_rect":[759.3,77.0,113.3,194.4],"footprint_cells":[13,14,28,29,43,44,58,59],"roles":["谷仓","苹果树"],"fingerprint":"ebecf628a7a2d6c878974f5e"},{"id":3,"members":["3:solid:72:s74_autumn_cider_press"],"world_rect":[711.5,288.1,97.0,103.7],"footprint_cells":[72,73,87,88],"roles":["榨果坊"],"fingerprint":"63e37519dcc673a0278a96a9"}],"resources":{"s74_autumn_hero_copper_barn":{"alias":"s74_autumn_hero_copper_barn","b2_role":"main","display_size":[113.333,78],"footprint":[2,2],"path":"res://assets/garden_guard_s7_4/autumn/props/hero_copper_barn.png","source_size":[170,117],"tight_alpha_bbox":[2,2,168,115]},"s74_autumn_hero_harvest_apple_tree":{"alias":"s74_autumn_hero_harvest_apple_tree","b2_role":"tree","display_size":[94,86.667],"footprint":[2,2],"path":"res://assets/garden_guard_s7_4/autumn/props/hero_harvest_apple_tree.png","source_size":[141,130],"tight_alpha_bbox":[2,2,139,128]},"s74_autumn_cider_press":{"alias":"s74_autumn_cider_press","b2_role":"main","display_size":[97,103.723],"footprint":[2,2],"path":"res://assets/garden_guard_s7_4/autumn/props/s74_autumn_cider_press.png","source_size":[202,216],"tight_alpha_bbox":[2,2,200,214]}},"free_cells":[0,1,2,3,4,5,6,7,8,9,10,11,12,30,31,32,33,34,35,36,37,38,39,40,41,45,46,60,61,63,64,65,66,67,68,69,70,71,74,75,76,89,90,91,92,93,94,95,96,97,98,99,100,105,106,107,108,109,110,111,112,113,114,115,116,117,118,119],"solid":[13,14,28,29,43,44,58,59,72,73,87,88],"blocked_click_cells":[89],"click_audit":{"covered_foot_cells":[],"obscured_item_badge_cells":[],"blocked":[89]},"grid":[15,8],"board_size":[960,540],"atmosphere":{"seed":0,"region":"autumn","renderer":"mock-static-preview"}},"goal":{"kind":"escort","home_cell":104,"terminal_cell":103,"home_facing":"west","facility_cells":[51],"high_cell":67,"boxes":{"box":94,"hay":39,"vault":91},"box_footprints":{"box":[94,95,109,110],"hay":[39],"vault":[91]},"seals":[36,98],"special":{"kind":"escort","summary":"丰收菜车（14血）依次停靠 7 个装货站，最终汇入终点仓库（10血）；不可移动守卫，需在伏击站周边提前布防。","cart_hp":14,"home_hp":10,"markers":[{"id":"stop_1","type":"stop","stop_index":1,"cell":18,"label":"1站 · 镇口装筐","wave":1,"pre_deploy":[33,34,32]},{"id":"stop_2","type":"stop","stop_index":2,"cell":24,"label":"2站 · 麦田北角","wave":1,"pre_deploy":[38,40]},{"id":"stop_3","type":"stop","stop_index":3,"cell":57,"label":"3站 · 东弯压榨坊","wave":2,"pre_deploy":[41,71]},{"id":"stop_4","type":"stop","stop_index":4,"cell":52,"label":"4站 · 中央晒场（高危）","wave":3,"pre_deploy":[37,67,68]},{"id":"stop_5","type":"stop","stop_index":5,"cell":47,"label":"5站 · 西转角","wave":3,"pre_deploy":[33,63,61]},{"id":"stop_6","type":"stop","stop_index":6,"cell":81,"label":"6站 · 南垄货站","wave":4,"pre_deploy":[66,67,96]},{"id":"stop_7","type":"stop","stop_index":7,"cell":86,"label":"7站 · 仓前总检","wave":5,"pre_deploy":[70,71,100]},{"id":"ambush_a","type":"ambush","cell":25,"label":"伏击点 A（2站旁）","wave":2,"stop_index":2},{"id":"ambush_b","type":"ambush","cell":51,"label":"伏击点 B（4站截击）","wave":3,"stop_index":4},{"id":"ambush_c","type":"ambush","cell":84,"label":"伏击点 C（7站前突袭）","wave":5,"stop_index":7}],"paths":[{"id":"escort_convoy_route","label":"运菜车七站主干线","lane":0,"path":[[0,1],[12,1],[12,3],[2,3],[2,5],[11,5],[11,6],[13,6]]}],"events":[{"wave":1,"type":"stop_plan","label":"W1 停靠 1站→2站，常规护送起手","cell":18},{"wave":2,"type":"ambush","label":"W2 抵达 2–3站时东侧触发伏击 A","cell":25},{"wave":3,"type":"ambush","label":"W3 中央 4站停留并触发伏击 B，建议提前占据高地 (7,4)","cell":51},{"wave":4,"type":"stop_plan","label":"W4 经 5–6站回折，中线守卫可二次掩护","cell":81},{"wave":5,"type":"ambush","label":"W5 终站 7站伏击 C，同时防快怪绕后偷仓","cell":84}]}},"wave":{"waves":[{"wave":1,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":49,"lane":0,"enemy":"slime"},{"at_tick":58,"lane":0,"enemy":"armadillo"},{"at_tick":67,"lane":0,"enemy":"slime"},{"at_tick":76,"lane":0,"enemy":"slime"},{"at_tick":85,"lane":0,"enemy":"armadillo"},{"at_tick":94,"lane":0,"enemy":"slime"},{"at_tick":103,"lane":0,"enemy":"slime"},{"at_tick":112,"lane":0,"enemy":"armadillo"},{"at_tick":121,"lane":0,"enemy":"slime"},{"at_tick":130,"lane":0,"enemy":"slime"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":15,"counts":15,"start_tick":4,"tail_tick":139}],"note":"前端模拟样本：未经过DOT真实承载验证"}},{"wave":2,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":49,"lane":0,"enemy":"slime"},{"at_tick":58,"lane":0,"enemy":"armadillo"},{"at_tick":67,"lane":0,"enemy":"slime"},{"at_tick":76,"lane":0,"enemy":"slime"},{"at_tick":85,"lane":0,"enemy":"armadillo"},{"at_tick":94,"lane":0,"enemy":"slime"},{"at_tick":103,"lane":0,"enemy":"slime"},{"at_tick":112,"lane":0,"enemy":"armadillo"},{"at_tick":121,"lane":0,"enemy":"slime"},{"at_tick":130,"lane":0,"enemy":"slime"},{"at_tick":139,"lane":0,"enemy":"armadillo"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":15,"counts":16,"start_tick":4,"tail_tick":148}],"note":"前端模拟样本：未经过DOT真实承载验证"}},{"wave":3,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":49,"lane":0,"enemy":"slime"},{"at_tick":58,"lane":0,"enemy":"armadillo"},{"at_tick":67,"lane":0,"enemy":"slime"},{"at_tick":76,"lane":0,"enemy":"slime"},{"at_tick":85,"lane":0,"enemy":"armadillo"},{"at_tick":94,"lane":0,"enemy":"slime"},{"at_tick":103,"lane":0,"enemy":"slime"},{"at_tick":112,"lane":0,"enemy":"armadillo"},{"at_tick":121,"lane":0,"enemy":"slime"},{"at_tick":130,"lane":0,"enemy":"slime"},{"at_tick":139,"lane":0,"enemy":"armadillo"},{"at_tick":148,"lane":0,"enemy":"slime"},{"at_tick":157,"lane":0,"enemy":"slime"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":15,"counts":18,"start_tick":4,"tail_tick":166}],"note":"前端模拟样本：未经过DOT真实承载验证"}},{"wave":4,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":49,"lane":0,"enemy":"slime"},{"at_tick":58,"lane":0,"enemy":"armadillo"},{"at_tick":67,"lane":0,"enemy":"slime"},{"at_tick":76,"lane":0,"enemy":"slime"},{"at_tick":85,"lane":0,"enemy":"armadillo"},{"at_tick":94,"lane":0,"enemy":"slime"},{"at_tick":103,"lane":0,"enemy":"slime"},{"at_tick":112,"lane":0,"enemy":"armadillo"},{"at_tick":121,"lane":0,"enemy":"slime"},{"at_tick":130,"lane":0,"enemy":"slime"},{"at_tick":139,"lane":0,"enemy":"armadillo"},{"at_tick":148,"lane":0,"enemy":"slime"},{"at_tick":157,"lane":0,"enemy":"slime"},{"at_tick":166,"lane":0,"enemy":"armadillo"},{"at_tick":175,"lane":0,"enemy":"slime"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":15,"counts":20,"start_tick":4,"tail_tick":184}],"note":"前端模拟样本：未经过DOT真实承载验证"}},{"wave":5,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":49,"lane":0,"enemy":"slime"},{"at_tick":58,"lane":0,"enemy":"armadillo"},{"at_tick":67,"lane":0,"enemy":"slime"},{"at_tick":76,"lane":0,"enemy":"slime"},{"at_tick":85,"lane":0,"enemy":"armadillo"},{"at_tick":94,"lane":0,"enemy":"slime"},{"at_tick":103,"lane":0,"enemy":"slime"},{"at_tick":112,"lane":0,"enemy":"armadillo"},{"at_tick":121,"lane":0,"enemy":"slime"},{"at_tick":130,"lane":0,"enemy":"slime"},{"at_tick":139,"lane":0,"enemy":"armadillo"},{"at_tick":148,"lane":0,"enemy":"slime"},{"at_tick":157,"lane":0,"enemy":"slime"},{"at_tick":166,"lane":0,"enemy":"armadillo"},{"at_tick":175,"lane":0,"enemy":"slime"},{"at_tick":184,"lane":0,"enemy":"slime"},{"at_tick":193,"lane":0,"enemy":"armadillo"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":15,"counts":22,"start_tick":4,"tail_tick":202}],"note":"前端模拟样本：未经过DOT真实承载验证"}}]},"report":{"actors":{"bell":{"cost":3,"radius":202,"high_radius":202,"opening_affordable":true,"role":"support"},"bigmouth":{"cost":2,"radius":104,"high_radius":104,"opening_affordable":true,"role":"front"},"claude":{"cost":4,"radius":220,"high_radius":252,"opening_affordable":true,"role":"ranged"},"deepseek":{"cost":4,"radius":228,"high_radius":260,"opening_affordable":true,"role":"ranged"},"fog":{"cost":3,"radius":180,"high_radius":180,"opening_affordable":true,"role":"front"},"healer":{"cost":2,"radius":204,"high_radius":204,"opening_affordable":true,"role":"support"},"longneck":{"cost":5,"radius":204,"high_radius":236,"opening_affordable":true,"role":"ranged"},"mushroom":{"cost":6,"radius":228,"high_radius":260,"opening_affordable":true,"role":"ranged"}},"heat":[{"cell":67,"score":98.0,"passes":3,"by_actor":{"bell":{"radius":202.0,"cover":[0.49],"contact_px":280,"passes":3},"bigmouth":{"radius":104.0,"cover":[0.15],"contact_px":1008,"passes":2},"claude":{"radius":252.0,"cover":[0.67],"contact_px":224,"passes":3},"deepseek":{"radius":260.0,"cover":[0.67],"contact_px":224,"passes":3},"fog":{"radius":180.0,"cover":[0.44],"contact_px":336,"passes":3},"healer":{"radius":204.0,"cover":[0.49],"contact_px":280,"passes":3},"longneck":{"radius":236.0,"cover":[0.59],"contact_px":280,"passes":3},"mushroom":{"radius":260.0,"cover":[0.67],"contact_px":224,"passes":3}}},{"cell":69,"score":87.4,"passes":3,"by_actor":{"bell":{"radius":202.0,"cover":[0.54],"contact_px":392,"passes":3},"bigmouth":{"radius":104.0,"cover":[0.15],"contact_px":896,"passes":2},"claude":{"radius":220.0,"cover":[0.54],"contact_px":392,"passes":3},"deepseek":{"radius":228.0,"cover":[0.54],"contact_px":392,"passes":3},"fog":{"radius":180.0,"cover":[0.44],"contact_px":448,"passes":3},"healer":{"radius":204.0,"cover":[0.54],"contact_px":392,"passes":3},"longneck":{"radius":204.0,"cover":[0.54],"contact_px":392,"passes":3},"mushroom":{"radius":228.0,"cover":[0.54],"contact_px":392,"passes":3}}},{"cell":35,"score":84.1,"passes":3,"by_actor":{"bell":{"radius":202.0,"cover":[0.51],"contact_px":112,"passes":3},"bigmouth":{"radius":104.0,"cover":[0.15],"contact_px":224,"passes":2},"claude":{"radius":220.0,"cover":[0.51],"contact_px":112,"passes":3},"deepseek":{"radius":228.0,"cover":[0.51],"contact_px":112,"passes":3},"fog":{"radius":180.0,"cover":[0.44],"contact_px":112,"passes":3},"healer":{"radius":204.0,"cover":[0.51],"contact_px":112,"passes":3},"longneck":{"radius":204.0,"cover":[0.51],"contact_px":112,"passes":3},"mushroom":{"radius":228.0,"cover":[0.51],"contact_px":112,"passes":3}}},{"cell":38,"score":84.1,"passes":4,"by_actor":{"bell":{"radius":202.0,"cover":[0.49],"contact_px":280,"passes":3},"bigmouth":{"radius":104.0,"cover":[0.15],"contact_px":392,"passes":2},"claude":{"radius":220.0,"cover":[0.49],"contact_px":280,"passes":3},"deepseek":{"radius":228.0,"cover":[0.51],"contact_px":280,"passes":4},"fog":{"radius":180.0,"cover":[0.44],"contact_px":280,"passes":3},"healer":{"radius":204.0,"cover":[0.49],"contact_px":280,"passes":3},"longneck":{"radius":204.0,"cover":[0.49],"contact_px":280,"passes":3},"mushroom":{"radius":228.0,"cover":[0.51],"contact_px":280,"passes":4}}},{"cell":65,"score":84.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.51],"contact_px":168,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.15],"contact_px":1120,"passes":2},"claude":{"radius":220.0,"cover":[0.51],"contact_px":168,"passes":2},"deepseek":{"radius":228.0,"cover":[0.51],"contact_px":168,"passes":2},"fog":{"radius":180.0,"cover":[0.46],"contact_px":224,"passes":2},"healer":{"radius":204.0,"cover":[0.51],"contact_px":168,"passes":2},"longneck":{"radius":204.0,"cover":[0.51],"contact_px":168,"passes":2},"mushroom":{"radius":228.0,"cover":[0.51],"contact_px":168,"passes":2}}},{"cell":66,"score":84.1,"passes":4,"by_actor":{"bell":{"radius":202.0,"cover":[0.49],"contact_px":224,"passes":3},"bigmouth":{"radius":104.0,"cover":[0.15],"contact_px":1064,"passes":2},"claude":{"radius":220.0,"cover":[0.49],"contact_px":224,"passes":3},"deepseek":{"radius":228.0,"cover":[0.51],"contact_px":224,"passes":4},"fog":{"radius":180.0,"cover":[0.44],"contact_px":280,"passes":3},"healer":{"radius":204.0,"cover":[0.49],"contact_px":224,"passes":3},"longneck":{"radius":204.0,"cover":[0.49],"contact_px":224,"passes":3},"mushroom":{"radius":228.0,"cover":[0.51],"contact_px":224,"passes":4}}},{"cell":68,"score":84.1,"passes":3,"by_actor":{"bell":{"radius":202.0,"cover":[0.51],"contact_px":336,"passes":3},"bigmouth":{"radius":104.0,"cover":[0.15],"contact_px":952,"passes":2},"claude":{"radius":220.0,"cover":[0.51],"contact_px":336,"passes":3},"deepseek":{"radius":228.0,"cover":[0.51],"contact_px":336,"passes":3},"fog":{"radius":180.0,"cover":[0.44],"contact_px":392,"passes":3},"healer":{"radius":204.0,"cover":[0.51],"contact_px":336,"passes":3},"longneck":{"radius":204.0,"cover":[0.51],"contact_px":336,"passes":3},"mushroom":{"radius":228.0,"cover":[0.51],"contact_px":336,"passes":3}}},{"cell":70,"score":84.1,"passes":3,"by_actor":{"bell":{"radius":202.0,"cover":[0.51],"contact_px":448,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.15],"contact_px":840,"passes":2},"claude":{"radius":220.0,"cover":[0.51],"contact_px":448,"passes":2},"deepseek":{"radius":228.0,"cover":[0.51],"contact_px":448,"passes":2},"fog":{"radius":180.0,"cover":[0.44],"contact_px":504,"passes":3},"healer":{"radius":204.0,"cover":[0.51],"contact_px":448,"passes":2},"longneck":{"radius":204.0,"cover":[0.51],"contact_px":448,"passes":2},"mushroom":{"radius":228.0,"cover":[0.51],"contact_px":448,"passes":2}}},{"cell":34,"score":81.9,"passes":3,"by_actor":{"bell":{"radius":202.0,"cover":[0.49],"contact_px":56,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.15],"contact_px":168,"passes":2},"claude":{"radius":220.0,"cover":[0.49],"contact_px":56,"passes":2},"deepseek":{"radius":228.0,"cover":[0.49],"contact_px":56,"passes":2},"fog":{"radius":180.0,"cover":[0.44],"contact_px":56,"passes":3},"healer":{"radius":204.0,"cover":[0.49],"contact_px":56,"passes":2},"longneck":{"radius":204.0,"cover":[0.49],"contact_px":56,"passes":2},"mushroom":{"radius":228.0,"cover":[0.49],"contact_px":56,"passes":2}}},{"cell":37,"score":81.9,"passes":3,"by_actor":{"bell":{"radius":202.0,"cover":[0.49],"contact_px":224,"passes":3},"bigmouth":{"radius":104.0,"cover":[0.15],"contact_px":336,"passes":2},"claude":{"radius":220.0,"cover":[0.49],"contact_px":224,"passes":3},"deepseek":{"radius":228.0,"cover":[0.49],"contact_px":224,"passes":3},"fog":{"radius":180.0,"cover":[0.44],"contact_px":224,"passes":3},"healer":{"radius":204.0,"cover":[0.49],"contact_px":224,"passes":3},"longneck":{"radius":204.0,"cover":[0.49],"contact_px":224,"passes":3},"mushroom":{"radius":228.0,"cover":[0.49],"contact_px":224,"passes":3}}},{"cell":64,"score":78.6,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.46],"contact_px":112,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.15],"contact_px":1176,"passes":2},"claude":{"radius":220.0,"cover":[0.46],"contact_px":112,"passes":2},"deepseek":{"radius":228.0,"cover":[0.46],"contact_px":112,"passes":2},"fog":{"radius":180.0,"cover":[0.41],"contact_px":168,"passes":2},"healer":{"radius":204.0,"cover":[0.46],"contact_px":112,"passes":2},"longneck":{"radius":204.0,"cover":[0.46],"contact_px":112,"passes":2},"mushroom":{"radius":228.0,"cover":[0.46],"contact_px":112,"passes":2}}},{"cell":33,"score":76.4,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.44],"contact_px":0,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.15],"contact_px":112,"passes":2},"claude":{"radius":220.0,"cover":[0.44],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.44],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.41],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.44],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.44],"contact_px":0,"passes":2},"mushroom":{"radius":228.0,"cover":[0.44],"contact_px":0,"passes":2}}},{"cell":40,"score":76.4,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.44],"contact_px":392,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.15],"contact_px":504,"passes":2},"claude":{"radius":220.0,"cover":[0.44],"contact_px":392,"passes":2},"deepseek":{"radius":228.0,"cover":[0.44],"contact_px":392,"passes":2},"fog":{"radius":180.0,"cover":[0.41],"contact_px":392,"passes":2},"healer":{"radius":204.0,"cover":[0.44],"contact_px":392,"passes":2},"longneck":{"radius":204.0,"cover":[0.44],"contact_px":392,"passes":2},"mushroom":{"radius":228.0,"cover":[0.44],"contact_px":392,"passes":2}}},{"cell":71,"score":76.4,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.44],"contact_px":504,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.13],"contact_px":784,"passes":2},"claude":{"radius":220.0,"cover":[0.44],"contact_px":504,"passes":2},"deepseek":{"radius":228.0,"cover":[0.44],"contact_px":504,"passes":2},"fog":{"radius":180.0,"cover":[0.41],"contact_px":560,"passes":2},"healer":{"radius":204.0,"cover":[0.44],"contact_px":504,"passes":2},"longneck":{"radius":204.0,"cover":[0.44],"contact_px":504,"passes":2},"mushroom":{"radius":228.0,"cover":[0.44],"contact_px":504,"passes":2}}},{"cell":63,"score":73.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.41],"contact_px":56,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.18],"contact_px":1232,"passes":1},"claude":{"radius":220.0,"cover":[0.41],"contact_px":56,"passes":2},"deepseek":{"radius":228.0,"cover":[0.41],"contact_px":56,"passes":2},"fog":{"radius":180.0,"cover":[0.36],"contact_px":112,"passes":2},"healer":{"radius":204.0,"cover":[0.41],"contact_px":56,"passes":2},"longneck":{"radius":204.0,"cover":[0.41],"contact_px":56,"passes":2},"mushroom":{"radius":228.0,"cover":[0.41],"contact_px":56,"passes":2}}},{"cell":41,"score":69.8,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.36],"contact_px":448,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.18],"contact_px":560,"passes":1},"claude":{"radius":220.0,"cover":[0.36],"contact_px":448,"passes":2},"deepseek":{"radius":228.0,"cover":[0.38],"contact_px":448,"passes":2},"fog":{"radius":180.0,"cover":[0.33],"contact_px":448,"passes":2},"healer":{"radius":204.0,"cover":[0.36],"contact_px":448,"passes":2},"longneck":{"radius":204.0,"cover":[0.36],"contact_px":448,"passes":2},"mushroom":{"radius":228.0,"cover":[0.38],"contact_px":448,"passes":2}}},{"cell":32,"score":67.6,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.36],"contact_px":0,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.13],"contact_px":56,"passes":2},"claude":{"radius":220.0,"cover":[0.36],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.36],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.33],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.36],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.36],"contact_px":0,"passes":2},"mushroom":{"radius":228.0,"cover":[0.36],"contact_px":0,"passes":2}}},{"cell":99,"score":67.6,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.33],"contact_px":840,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.08],"contact_px":1792,"passes":1},"claude":{"radius":220.0,"cover":[0.33],"contact_px":840,"passes":2},"deepseek":{"radius":228.0,"cover":[0.36],"contact_px":840,"passes":2},"fog":{"radius":180.0,"cover":[0.28],"contact_px":896,"passes":2},"healer":{"radius":204.0,"cover":[0.33],"contact_px":840,"passes":2},"longneck":{"radius":204.0,"cover":[0.33],"contact_px":840,"passes":2},"mushroom":{"radius":228.0,"cover":[0.36],"contact_px":840,"passes":2}}},{"cell":9,"score":64.3,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.33],"contact_px":336,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.08],"contact_px":448,"passes":1},"claude":{"radius":220.0,"cover":[0.33],"contact_px":336,"passes":2},"deepseek":{"radius":228.0,"cover":[0.33],"contact_px":336,"passes":2},"fog":{"radius":180.0,"cover":[0.26],"contact_px":336,"passes":2},"healer":{"radius":204.0,"cover":[0.33],"contact_px":336,"passes":2},"longneck":{"radius":204.0,"cover":[0.33],"contact_px":336,"passes":2},"mushroom":{"radius":228.0,"cover":[0.33],"contact_px":336,"passes":2}}},{"cell":46,"score":64.3,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.31],"contact_px":0,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.05],"contact_px":1344,"passes":1},"claude":{"radius":220.0,"cover":[0.31],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.33],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.26],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.31],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.31],"contact_px":0,"passes":2},"mushroom":{"radius":228.0,"cover":[0.33],"contact_px":0,"passes":2}}},{"cell":97,"score":64.3,"passes":3,"by_actor":{"bell":{"radius":202.0,"cover":[0.31],"contact_px":952,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.08],"contact_px":1680,"passes":1},"claude":{"radius":220.0,"cover":[0.31],"contact_px":952,"passes":2},"deepseek":{"radius":228.0,"cover":[0.33],"contact_px":952,"passes":3},"fog":{"radius":180.0,"cover":[0.26],"contact_px":1008,"passes":2},"healer":{"radius":204.0,"cover":[0.31],"contact_px":952,"passes":2},"longneck":{"radius":204.0,"cover":[0.31],"contact_px":952,"passes":2},"mushroom":{"radius":228.0,"cover":[0.33],"contact_px":952,"passes":3}}},{"cell":100,"score":64.3,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.33],"contact_px":784,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.1],"contact_px":1848,"passes":1},"claude":{"radius":220.0,"cover":[0.33],"contact_px":784,"passes":2},"deepseek":{"radius":228.0,"cover":[0.33],"contact_px":784,"passes":2},"fog":{"radius":180.0,"cover":[0.28],"contact_px":840,"passes":2},"healer":{"radius":204.0,"cover":[0.33],"contact_px":784,"passes":2},"longneck":{"radius":204.0,"cover":[0.33],"contact_px":784,"passes":2},"mushroom":{"radius":228.0,"cover":[0.33],"contact_px":784,"passes":2}}},{"cell":4,"score":62.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.31],"contact_px":56,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.08],"contact_px":168,"passes":1},"claude":{"radius":220.0,"cover":[0.31],"contact_px":56,"passes":2},"deepseek":{"radius":228.0,"cover":[0.31],"contact_px":56,"passes":2},"fog":{"radius":180.0,"cover":[0.26],"contact_px":56,"passes":2},"healer":{"radius":204.0,"cover":[0.31],"contact_px":56,"passes":2},"longneck":{"radius":204.0,"cover":[0.31],"contact_px":56,"passes":2},"mushroom":{"radius":228.0,"cover":[0.31],"contact_px":56,"passes":2}}},{"cell":5,"score":62.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.31],"contact_px":112,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.08],"contact_px":224,"passes":1},"claude":{"radius":220.0,"cover":[0.31],"contact_px":112,"passes":2},"deepseek":{"radius":228.0,"cover":[0.31],"contact_px":112,"passes":2},"fog":{"radius":180.0,"cover":[0.26],"contact_px":112,"passes":2},"healer":{"radius":204.0,"cover":[0.31],"contact_px":112,"passes":2},"longneck":{"radius":204.0,"cover":[0.31],"contact_px":112,"passes":2},"mushroom":{"radius":228.0,"cover":[0.31],"contact_px":112,"passes":2}}},{"cell":6,"score":62.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.31],"contact_px":168,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.08],"contact_px":280,"passes":1},"claude":{"radius":220.0,"cover":[0.31],"contact_px":168,"passes":2},"deepseek":{"radius":228.0,"cover":[0.31],"contact_px":168,"passes":2},"fog":{"radius":180.0,"cover":[0.26],"contact_px":168,"passes":2},"healer":{"radius":204.0,"cover":[0.31],"contact_px":168,"passes":2},"longneck":{"radius":204.0,"cover":[0.31],"contact_px":168,"passes":2},"mushroom":{"radius":228.0,"cover":[0.31],"contact_px":168,"passes":2}}},{"cell":7,"score":62.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.31],"contact_px":224,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.08],"contact_px":336,"passes":1},"claude":{"radius":220.0,"cover":[0.31],"contact_px":224,"passes":2},"deepseek":{"radius":228.0,"cover":[0.31],"contact_px":224,"passes":2},"fog":{"radius":180.0,"cover":[0.26],"contact_px":224,"passes":2},"healer":{"radius":204.0,"cover":[0.31],"contact_px":224,"passes":2},"longneck":{"radius":204.0,"cover":[0.31],"contact_px":224,"passes":2},"mushroom":{"radius":228.0,"cover":[0.31],"contact_px":224,"passes":2}}},{"cell":8,"score":62.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.31],"contact_px":280,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.08],"contact_px":392,"passes":1},"claude":{"radius":220.0,"cover":[0.31],"contact_px":280,"passes":2},"deepseek":{"radius":228.0,"cover":[0.31],"contact_px":280,"passes":2},"fog":{"radius":180.0,"cover":[0.26],"contact_px":280,"passes":2},"healer":{"radius":204.0,"cover":[0.31],"contact_px":280,"passes":2},"longneck":{"radius":204.0,"cover":[0.31],"contact_px":280,"passes":2},"mushroom":{"radius":228.0,"cover":[0.31],"contact_px":280,"passes":2}}},{"cell":10,"score":62.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.31],"contact_px":392,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.08],"contact_px":504,"passes":1},"claude":{"radius":220.0,"cover":[0.31],"contact_px":392,"passes":1},"deepseek":{"radius":228.0,"cover":[0.31],"contact_px":392,"passes":1},"fog":{"radius":180.0,"cover":[0.26],"contact_px":392,"passes":2},"healer":{"radius":204.0,"cover":[0.31],"contact_px":392,"passes":1},"longneck":{"radius":204.0,"cover":[0.31],"contact_px":392,"passes":1},"mushroom":{"radius":228.0,"cover":[0.31],"contact_px":392,"passes":1}}},{"cell":96,"score":62.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.31],"contact_px":1008,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.08],"contact_px":1624,"passes":1},"claude":{"radius":220.0,"cover":[0.31],"contact_px":1008,"passes":2},"deepseek":{"radius":228.0,"cover":[0.31],"contact_px":1008,"passes":2},"fog":{"radius":180.0,"cover":[0.26],"contact_px":1064,"passes":2},"healer":{"radius":204.0,"cover":[0.31],"contact_px":1008,"passes":2},"longneck":{"radius":204.0,"cover":[0.31],"contact_px":1008,"passes":2},"mushroom":{"radius":228.0,"cover":[0.31],"contact_px":1008,"passes":2}}},{"cell":3,"score":58.8,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.28],"contact_px":0,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.08],"contact_px":112,"passes":1},"claude":{"radius":220.0,"cover":[0.28],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.28],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.26],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.28],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.28],"contact_px":0,"passes":2},"mushroom":{"radius":228.0,"cover":[0.28],"contact_px":0,"passes":2}}},{"cell":31,"score":58.8,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.28],"contact_px":0,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.1],"contact_px":0,"passes":2},"claude":{"radius":220.0,"cover":[0.28],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.28],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.26],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.28],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.28],"contact_px":0,"passes":2},"mushroom":{"radius":228.0,"cover":[0.28],"contact_px":0,"passes":2}}},{"cell":61,"score":58.8,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.28],"contact_px":0,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.08],"contact_px":1344,"passes":1},"claude":{"radius":220.0,"cover":[0.28],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.28],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.26],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.28],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.28],"contact_px":0,"passes":2},"mushroom":{"radius":228.0,"cover":[0.28],"contact_px":0,"passes":2}}},{"cell":2,"score":56.6,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.23],"contact_px":0,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.08],"contact_px":56,"passes":1},"claude":{"radius":220.0,"cover":[0.23],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.26],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.21],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.23],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.23],"contact_px":0,"passes":2},"mushroom":{"radius":228.0,"cover":[0.26],"contact_px":0,"passes":2}}},{"cell":45,"score":56.6,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.23],"contact_px":0,"passes":2},"claude":{"radius":220.0,"cover":[0.23],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.26],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.18],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.23],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.23],"contact_px":0,"passes":2},"mushroom":{"radius":228.0,"cover":[0.26],"contact_px":0,"passes":2}}},{"cell":76,"score":53.3,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.18],"contact_px":1232,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.05],"contact_px":1400,"passes":1},"claude":{"radius":220.0,"cover":[0.18],"contact_px":1232,"passes":1},"deepseek":{"radius":228.0,"cover":[0.23],"contact_px":56,"passes":2},"fog":{"radius":180.0,"cover":[0.15],"contact_px":1288,"passes":1},"healer":{"radius":204.0,"cover":[0.18],"contact_px":1232,"passes":1},"longneck":{"radius":204.0,"cover":[0.18],"contact_px":1232,"passes":1},"mushroom":{"radius":228.0,"cover":[0.23],"contact_px":56,"passes":2}}},{"cell":113,"score":53.3,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.21],"contact_px":1624,"passes":1},"claude":{"radius":220.0,"cover":[0.21],"contact_px":1624,"passes":1},"deepseek":{"radius":228.0,"cover":[0.23],"contact_px":1008,"passes":2},"fog":{"radius":180.0,"cover":[0.15],"contact_px":1680,"passes":2},"healer":{"radius":204.0,"cover":[0.21],"contact_px":1624,"passes":1},"longneck":{"radius":204.0,"cover":[0.21],"contact_px":1624,"passes":1},"mushroom":{"radius":228.0,"cover":[0.23],"contact_px":1008,"passes":2}}},{"cell":114,"score":53.3,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.21],"contact_px":1680,"passes":1},"claude":{"radius":220.0,"cover":[0.21],"contact_px":1680,"passes":1},"deepseek":{"radius":228.0,"cover":[0.23],"contact_px":952,"passes":2},"fog":{"radius":180.0,"cover":[0.18],"contact_px":1736,"passes":1},"healer":{"radius":204.0,"cover":[0.21],"contact_px":1680,"passes":1},"longneck":{"radius":204.0,"cover":[0.21],"contact_px":1680,"passes":1},"mushroom":{"radius":228.0,"cover":[0.23],"contact_px":952,"passes":2}}},{"cell":115,"score":53.3,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.21],"contact_px":1736,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.03],"contact_px":2016,"passes":1},"claude":{"radius":220.0,"cover":[0.21],"contact_px":1736,"passes":1},"deepseek":{"radius":228.0,"cover":[0.23],"contact_px":896,"passes":2},"fog":{"radius":180.0,"cover":[0.18],"contact_px":1792,"passes":1},"healer":{"radius":204.0,"cover":[0.21],"contact_px":1736,"passes":1},"longneck":{"radius":204.0,"cover":[0.21],"contact_px":1736,"passes":1},"mushroom":{"radius":228.0,"cover":[0.23],"contact_px":896,"passes":2}}},{"cell":30,"score":51.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.21],"contact_px":0,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.05],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.21],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.21],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.18],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.21],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.21],"contact_px":0,"passes":2},"mushroom":{"radius":228.0,"cover":[0.21],"contact_px":0,"passes":2}}},{"cell":60,"score":51.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.21],"contact_px":0,"passes":2},"claude":{"radius":220.0,"cover":[0.21],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.21],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.18],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.21],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.21],"contact_px":0,"passes":2},"mushroom":{"radius":228.0,"cover":[0.21],"contact_px":0,"passes":2}}},{"cell":74,"score":51.1,"passes":3,"by_actor":{"bell":{"radius":202.0,"cover":[0.21],"contact_px":672,"passes":2},"claude":{"radius":220.0,"cover":[0.21],"contact_px":672,"passes":2},"deepseek":{"radius":228.0,"cover":[0.21],"contact_px":672,"passes":2},"fog":{"radius":180.0,"cover":[0.15],"contact_px":728,"passes":3},"healer":{"radius":204.0,"cover":[0.21],"contact_px":672,"passes":2},"longneck":{"radius":204.0,"cover":[0.21],"contact_px":672,"passes":2},"mushroom":{"radius":228.0,"cover":[0.21],"contact_px":672,"passes":2}}},{"cell":89,"score":51.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.18],"contact_px":728,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.03],"contact_px":2128,"passes":1},"claude":{"radius":220.0,"cover":[0.18],"contact_px":728,"passes":2},"deepseek":{"radius":228.0,"cover":[0.21],"contact_px":728,"passes":2},"fog":{"radius":180.0,"cover":[0.13],"contact_px":784,"passes":2},"healer":{"radius":204.0,"cover":[0.18],"contact_px":728,"passes":2},"longneck":{"radius":204.0,"cover":[0.18],"contact_px":728,"passes":2},"mushroom":{"radius":228.0,"cover":[0.21],"contact_px":728,"passes":2}}},{"cell":111,"score":51.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.18],"contact_px":1512,"passes":1},"claude":{"radius":220.0,"cover":[0.18],"contact_px":1512,"passes":1},"deepseek":{"radius":228.0,"cover":[0.21],"contact_px":1120,"passes":2},"fog":{"radius":180.0,"cover":[0.13],"contact_px":1568,"passes":1},"healer":{"radius":204.0,"cover":[0.18],"contact_px":1512,"passes":1},"longneck":{"radius":204.0,"cover":[0.18],"contact_px":1512,"passes":1},"mushroom":{"radius":228.0,"cover":[0.21],"contact_px":1120,"passes":2}}},{"cell":112,"score":51.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.18],"contact_px":1568,"passes":1},"claude":{"radius":220.0,"cover":[0.18],"contact_px":1568,"passes":1},"deepseek":{"radius":228.0,"cover":[0.21],"contact_px":1064,"passes":2},"fog":{"radius":180.0,"cover":[0.13],"contact_px":1624,"passes":1},"healer":{"radius":204.0,"cover":[0.18],"contact_px":1568,"passes":1},"longneck":{"radius":204.0,"cover":[0.18],"contact_px":1568,"passes":1},"mushroom":{"radius":228.0,"cover":[0.21],"contact_px":1064,"passes":2}}},{"cell":116,"score":51.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.18],"contact_px":1792,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.05],"contact_px":2016,"passes":1},"claude":{"radius":220.0,"cover":[0.18],"contact_px":1792,"passes":1},"deepseek":{"radius":228.0,"cover":[0.21],"contact_px":840,"passes":2},"fog":{"radius":180.0,"cover":[0.15],"contact_px":1848,"passes":1},"healer":{"radius":204.0,"cover":[0.18],"contact_px":1792,"passes":1},"longneck":{"radius":204.0,"cover":[0.18],"contact_px":1792,"passes":1},"mushroom":{"radius":228.0,"cover":[0.21],"contact_px":840,"passes":2}}},{"cell":11,"score":50.6,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.26],"contact_px":448,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.08],"contact_px":560,"passes":1},"claude":{"radius":220.0,"cover":[0.26],"contact_px":448,"passes":1},"deepseek":{"radius":228.0,"cover":[0.26],"contact_px":448,"passes":1},"fog":{"radius":180.0,"cover":[0.23],"contact_px":448,"passes":1},"healer":{"radius":204.0,"cover":[0.26],"contact_px":448,"passes":1},"longneck":{"radius":204.0,"cover":[0.26],"contact_px":448,"passes":1},"mushroom":{"radius":228.0,"cover":[0.26],"contact_px":448,"passes":1}}},{"cell":93,"score":50.6,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.26],"contact_px":1176,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.08],"contact_px":1456,"passes":1},"claude":{"radius":220.0,"cover":[0.26],"contact_px":1176,"passes":1},"deepseek":{"radius":228.0,"cover":[0.26],"contact_px":1176,"passes":1},"fog":{"radius":180.0,"cover":[0.23],"contact_px":1232,"passes":1},"healer":{"radius":204.0,"cover":[0.26],"contact_px":1176,"passes":1},"longneck":{"radius":204.0,"cover":[0.26],"contact_px":1176,"passes":1},"mushroom":{"radius":228.0,"cover":[0.26],"contact_px":1176,"passes":1}}},{"cell":1,"score":47.8,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.18],"contact_px":0,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.08],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.18],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.18],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.15],"contact_px":0,"passes":2},"healer":{"radius":204.0,"cover":[0.18],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.18],"contact_px":0,"passes":2},"mushroom":{"radius":228.0,"cover":[0.18],"contact_px":0,"passes":2}}},{"cell":75,"score":47.8,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.13],"contact_px":1288,"passes":1},"claude":{"radius":220.0,"cover":[0.13],"contact_px":1288,"passes":1},"deepseek":{"radius":228.0,"cover":[0.18],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.1],"contact_px":1344,"passes":1},"healer":{"radius":204.0,"cover":[0.13],"contact_px":1288,"passes":1},"longneck":{"radius":204.0,"cover":[0.13],"contact_px":1288,"passes":1},"mushroom":{"radius":228.0,"cover":[0.18],"contact_px":0,"passes":2}}},{"cell":108,"score":47.8,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.15],"contact_px":1400,"passes":1},"claude":{"radius":220.0,"cover":[0.15],"contact_px":1400,"passes":1},"deepseek":{"radius":228.0,"cover":[0.18],"contact_px":1288,"passes":2},"fog":{"radius":180.0,"cover":[0.13],"contact_px":1400,"passes":1},"healer":{"radius":204.0,"cover":[0.15],"contact_px":1400,"passes":1},"longneck":{"radius":204.0,"cover":[0.15],"contact_px":1400,"passes":1},"mushroom":{"radius":228.0,"cover":[0.18],"contact_px":1288,"passes":2}}},{"cell":117,"score":47.8,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.15],"contact_px":1848,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.08],"contact_px":2016,"passes":1},"claude":{"radius":220.0,"cover":[0.15],"contact_px":1848,"passes":1},"deepseek":{"radius":228.0,"cover":[0.18],"contact_px":784,"passes":2},"fog":{"radius":180.0,"cover":[0.13],"contact_px":1904,"passes":1},"healer":{"radius":204.0,"cover":[0.15],"contact_px":1848,"passes":1},"longneck":{"radius":204.0,"cover":[0.15],"contact_px":1848,"passes":1},"mushroom":{"radius":228.0,"cover":[0.18],"contact_px":784,"passes":2}}},{"cell":12,"score":45.1,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.21],"contact_px":504,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.05],"contact_px":616,"passes":1},"claude":{"radius":220.0,"cover":[0.21],"contact_px":504,"passes":1},"deepseek":{"radius":228.0,"cover":[0.21],"contact_px":504,"passes":1},"fog":{"radius":180.0,"cover":[0.18],"contact_px":504,"passes":1},"healer":{"radius":204.0,"cover":[0.21],"contact_px":504,"passes":1},"longneck":{"radius":204.0,"cover":[0.21],"contact_px":504,"passes":1},"mushroom":{"radius":228.0,"cover":[0.21],"contact_px":504,"passes":1}}},{"cell":92,"score":45.1,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.21],"contact_px":1232,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.05],"contact_px":1456,"passes":1},"claude":{"radius":220.0,"cover":[0.21],"contact_px":1232,"passes":1},"deepseek":{"radius":228.0,"cover":[0.21],"contact_px":1232,"passes":1},"fog":{"radius":180.0,"cover":[0.18],"contact_px":1288,"passes":1},"healer":{"radius":204.0,"cover":[0.21],"contact_px":1232,"passes":1},"longneck":{"radius":204.0,"cover":[0.21],"contact_px":1232,"passes":1},"mushroom":{"radius":228.0,"cover":[0.21],"contact_px":1232,"passes":1}}},{"cell":0,"score":42.3,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.13],"contact_px":0,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.05],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.13],"contact_px":0,"passes":2},"deepseek":{"radius":228.0,"cover":[0.13],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.1],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.13],"contact_px":0,"passes":2},"longneck":{"radius":204.0,"cover":[0.13],"contact_px":0,"passes":2},"mushroom":{"radius":228.0,"cover":[0.13],"contact_px":0,"passes":2}}},{"cell":107,"score":38.5,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.13],"contact_px":1400,"passes":1},"claude":{"radius":220.0,"cover":[0.13],"contact_px":1400,"passes":1},"deepseek":{"radius":228.0,"cover":[0.15],"contact_px":1344,"passes":1},"fog":{"radius":180.0,"cover":[0.1],"contact_px":1400,"passes":1},"healer":{"radius":204.0,"cover":[0.13],"contact_px":1400,"passes":1},"longneck":{"radius":204.0,"cover":[0.13],"contact_px":1400,"passes":1},"mushroom":{"radius":228.0,"cover":[0.15],"contact_px":1344,"passes":1}}},{"cell":118,"score":36.3,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.13],"contact_px":1904,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.05],"contact_px":2072,"passes":1},"claude":{"radius":220.0,"cover":[0.13],"contact_px":1904,"passes":1},"deepseek":{"radius":228.0,"cover":[0.13],"contact_px":1904,"passes":1},"fog":{"radius":180.0,"cover":[0.1],"contact_px":1960,"passes":1},"healer":{"radius":204.0,"cover":[0.13],"contact_px":1904,"passes":1},"longneck":{"radius":204.0,"cover":[0.13],"contact_px":1904,"passes":1},"mushroom":{"radius":228.0,"cover":[0.13],"contact_px":1904,"passes":1}}},{"cell":90,"score":33.0,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.1],"contact_px":1344,"passes":1},"claude":{"radius":220.0,"cover":[0.1],"contact_px":1344,"passes":1},"deepseek":{"radius":228.0,"cover":[0.1],"contact_px":1344,"passes":1},"fog":{"radius":180.0,"cover":[0.08],"contact_px":1400,"passes":1},"healer":{"radius":204.0,"cover":[0.1],"contact_px":1344,"passes":1},"longneck":{"radius":204.0,"cover":[0.1],"contact_px":1344,"passes":1},"mushroom":{"radius":228.0,"cover":[0.1],"contact_px":1344,"passes":1}}},{"cell":106,"score":33.0,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.1],"contact_px":1400,"passes":1},"claude":{"radius":220.0,"cover":[0.1],"contact_px":1400,"passes":1},"deepseek":{"radius":228.0,"cover":[0.1],"contact_px":1400,"passes":1},"fog":{"radius":180.0,"cover":[0.08],"contact_px":1400,"passes":1},"healer":{"radius":204.0,"cover":[0.1],"contact_px":1400,"passes":1},"longneck":{"radius":204.0,"cover":[0.1],"contact_px":1400,"passes":1},"mushroom":{"radius":228.0,"cover":[0.1],"contact_px":1400,"passes":1}}},{"cell":119,"score":33.0,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.1],"contact_px":1960,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.03],"contact_px":2128,"passes":1},"claude":{"radius":220.0,"cover":[0.1],"contact_px":1960,"passes":1},"deepseek":{"radius":228.0,"cover":[0.1],"contact_px":1960,"passes":1},"fog":{"radius":180.0,"cover":[0.08],"contact_px":2016,"passes":1},"healer":{"radius":204.0,"cover":[0.1],"contact_px":1960,"passes":1},"longneck":{"radius":204.0,"cover":[0.1],"contact_px":1960,"passes":1},"mushroom":{"radius":228.0,"cover":[0.1],"contact_px":1960,"passes":1}}},{"cell":105,"score":30.8,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.08],"contact_px":1400,"passes":1},"claude":{"radius":220.0,"cover":[0.08],"contact_px":1400,"passes":1},"deepseek":{"radius":228.0,"cover":[0.08],"contact_px":1400,"passes":1},"fog":{"radius":180.0,"cover":[0.03],"contact_px":1456,"passes":1},"healer":{"radius":204.0,"cover":[0.08],"contact_px":1400,"passes":1},"longneck":{"radius":204.0,"cover":[0.08],"contact_px":1400,"passes":1},"mushroom":{"radius":228.0,"cover":[0.08],"contact_px":1400,"passes":1}}}],"advantages":[34,67,70,38],"districts":[{"role":"front","cell":34,"score":81.9},{"role":"return","cell":67,"score":98.0},{"role":"back","cell":70,"score":84.1},{"role":"hunt","cell":38,"score":84.1}],"score":null,"rejects":[],"tactical_signature":{"ports":1,"lanes":1,"length":38.0,"spread":0,"districts":4,"fire_cover":0.875},"coverage_scope":"模拟样本静态几何覆盖（仅用于前端特殊机制可视化验证，非DOT真实生成或实机胜负）","opening_food":15,"ranged_stop_conditions":[],"actual_first_contact":null,"natural_win":null},"seeds":{"route":450701,"scene":450702,"atmosphere":450703,"treasure":450704,"seal":450705},"versions":{"contract":"garden-q/1.0-mock","build":"m45-gemini-mock-preview"},"candidate_id":"Q07-mock-72e9e606e016"}}],"rejections":[],"statistics":{"distinct_routes":null,"scene_attempts":null,"valid":null,"note":"仅前端模拟校验样本，非真实离线生产统计"}},"Q08":{"schema":"garden-q/1.0-mock","mock":true,"data_origin":"m45-gemini-frontend-mock","brief":{"id":"Q08","title":"萤火幽林 · 首领围攻","region":"forest","region_no":4,"goal_kind":"boss","source":"G280-MOCK","seed":450801,"intent":"三入口萤火夜林，真实首领于第5波（非固定末波）由东口登场并附带预警，第6波仍须清尾防漏。","exploratory":false,"mock":true,"data_origin":"m45-gemini-frontend-mock","grid":[15,8],"wave_minimum":15},"recommended":"Q08-A","top":[{"key":"mock-q08-a","data":{"schema":"garden-q/1.0-mock","mock":true,"data_origin":"m45-gemini-frontend-mock","qid":"Q08","id":"Q08-A","brief":{"id":"Q08","title":"萤火幽林 · 首领围攻","region":"forest","region_no":4,"goal_kind":"boss","source":"G280-MOCK","seed":450801,"intent":"三入口萤火夜林，真实首领于第5波（非固定末波）由东口登场并附带预警，第6波仍须清尾防漏。","exploratory":false,"mock":true,"data_origin":"m45-gemini-frontend-mock","grid":[15,8],"wave_minimum":15},"route":{"id":"Q08-mock-route","family":"F","family_label":"风车三叶","fingerprint":"5b8de7e10bc0efc596eddec195b34f65","paths":[[[0,2],[3,2],[3,1],[7,1],[7,4]],[[14,2],[11,2],[11,4],[7,4]],[[11,7],[11,6],[4,6],[4,4],[7,4]]],"expanded":[[[0,2],[1,2],[2,2],[3,2],[3,1],[4,1],[5,1],[6,1],[7,1],[7,2],[7,3],[7,4]],[[14,2],[13,2],[12,2],[11,2],[11,3],[11,4],[10,4],[9,4],[8,4],[7,4]],[[11,7],[11,6],[10,6],[9,6],[8,6],[7,6],[6,6],[5,6],[4,6],[4,5],[4,4],[5,4],[6,4],[7,4]]],"road_cells":[18,19,20,21,22,30,31,32,33,37,41,42,43,44,52,56,64,65,66,67,68,69,70,71,79,94,95,96,97,98,99,100,101,116],"mouths":[{"cell":30,"lanes":[0],"entry":"east","initial_straight":2},{"cell":44,"lanes":[1],"entry":"west","initial_straight":2},{"cell":116,"lanes":[2],"entry":"north","initial_straight":2}],"junctions":[{"cell":67,"parents":[66,68,82],"children":[]}],"terminal_cell":67,"home_cell":52,"home_facing":"south","reserved_cells":[52],"facility_cells":[20,42,97],"lengths":[11,9,13],"melee_contact_cells":[3,4,5,6,7,23,26,27,28,29,34,35,36,38,40,45,46,47,48,49,50,51,53,54,55,57,63,72,80,81,82,83,84,85,86,93,102,109,111,112,113,114,115,117],"common_tail_steps":0},"scene":{"schema":"m45.b2-scene/1","region":"forest","region_no":4,"background":{"edge":"res://assets/garden_guard_s7_4/forest/road_shoulder_tile.png","path":"res://assets/garden_guard_s7_4/forest/ground.png","road":"res://assets/garden_guard_s7_4/forest/road_tile.png"},"home":{"skin_id":"s74_landmark_home_forest_default","path":"res://tests/m32_home_art/forest/default/south.png","facing":"south","world_rect":[406.0,209.0,92.0,82.0],"source_crop":null,"sill_world":[[436.0,284.0],[468.0,284.0]],"terminal_cell":67,"avoid_cells":[37,52],"covered_legal_foot_cells":[],"skin_fits":{"s74_landmark_home_forest_boughside_loft":{"path":"res://tests/m32_home_art/forest/boughside_loft/south.png","facing":"south","world_rect":[406.0,209.0,92.0,82.0],"source_crop":null,"sill_world":[[436.0,284.0],[468.0,284.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":18},"s74_landmark_home_forest_default":{"path":"res://tests/m32_home_art/forest/default/south.png","facing":"south","world_rect":[406.0,209.0,92.0,82.0],"source_crop":null,"sill_world":[[436.0,284.0],[468.0,284.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":18},"s74_landmark_home_forest_dew_leaf_crown":{"path":"res://tests/m32_home_art/forest/dew_leaf_crown/south.png","facing":"south","world_rect":[406.0,209.0,92.0,82.0],"source_crop":null,"sill_world":[[436.0,284.0],[468.0,284.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":18},"s74_landmark_home_forest_hanging_acorn_pods":{"path":"res://tests/m32_home_art/forest/hanging_acorn_pods/south.png","facing":"south","world_rect":[406.0,209.0,92.0,82.0],"source_crop":null,"sill_world":[[436.0,284.0],[468.0,284.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":18},"s74_landmark_home_forest_woodcutter_hoist":{"path":"res://tests/m32_home_art/forest/woodcutter_hoist/south.png","facing":"south","world_rect":[406.0,209.0,92.0,82.0],"source_crop":null,"sill_world":[[436.0,284.0],[468.0,284.0]],"fit_kind":"mock-preview","covered_legal_foot_cells":[],"cap_uncovered_samples":0,"other_road_footprints":[],"treasure_envelope_conflicts":[],"exposed_south_spur_px":18}},"fit_kind":"mock-preview"},"objects":[{"id":"1:solid:78:s74_forest_hero_acorn_lantern","group":1,"asset_id":"s74_forest_hero_acorn_lantern","asset":"res://assets/garden_guard_s7_4/forest/props/hero_acorn_lantern.png","role":"挂灯","kind":"solid","world_rect":[198.7,342.7,58.7,50.7],"alpha_rect":[198.7,342.7,58.7,50.7],"footprint_cells":[78],"scale":[1,1],"rotation":0},{"id":"2:solid:58:s74_forest_hero_leaf_tile_hut","group":2,"asset_id":"s74_forest_hero_leaf_tile_hut","asset":"res://assets/garden_guard_s7_4/forest/props/hero_leaf_tile_hut.png","role":"叶瓦屋","kind":"solid","world_rect":[759.7,252.7,112.7,118.7],"alpha_rect":[759.7,252.7,112.7,118.7],"footprint_cells":[58,59,73,74,88,89],"scale":[1,1],"rotation":0},{"id":"3:solid:0:s74_forest_hero_soft_forest_tree","group":3,"asset_id":"s74_forest_hero_soft_forest_tree","asset":"res://assets/garden_guard_s7_4/forest/props/hero_soft_forest_tree.png","role":"林木","kind":"solid","world_rect":[53.7,60.3,124.7,111.3],"alpha_rect":[53.7,60.3,124.7,111.3],"footprint_cells":[0,1,2,15,16,17],"scale":[1,1],"rotation":0},{"id":"3:solid:110:s5_scene_wet_mushroom","group":3,"asset_id":"s5_scene_wet_mushroom","asset":"res://assets/garden_guard_s5_scene/wet_mushroom.png","role":"菌丛","kind":"solid","world_rect":[323.5,463.5,33,33],"alpha_rect":[323.5,463.5,33,33],"footprint_cells":[110],"scale":[1,1],"rotation":0}],"props":[],"low":[],"accents":[],"edges":[],"groups":[{"id":1,"members":["1:solid:78:s74_forest_hero_acorn_lantern"],"world_rect":[198.7,342.7,58.7,50.7],"footprint_cells":[78],"roles":["挂灯"],"fingerprint":"46d9c826b31d94264af0ab4b"},{"id":2,"members":["2:solid:58:s74_forest_hero_leaf_tile_hut"],"world_rect":[759.7,252.7,112.7,118.7],"footprint_cells":[58,59,73,74,88,89],"roles":["叶瓦屋"],"fingerprint":"fb3026bfe7a89bcb0a3f774d"},{"id":3,"members":["3:solid:0:s74_forest_hero_soft_forest_tree","3:solid:110:s5_scene_wet_mushroom"],"world_rect":[53.7,60.3,302.8,436.2],"footprint_cells":[0,1,2,15,16,17,110],"roles":["林木","菌丛"],"fingerprint":"cb7eaec5edfee2bd5a63c74a"}],"resources":{"s74_forest_hero_acorn_lantern":{"alias":"s74_forest_hero_acorn_lantern","b2_role":"small","display_size":[58.667,50.667],"footprint":[1,1],"path":"res://assets/garden_guard_s7_4/forest/props/hero_acorn_lantern.png","source_size":[88,76],"tight_alpha_bbox":[2,2,86,74]},"s74_forest_hero_leaf_tile_hut":{"alias":"s74_forest_hero_leaf_tile_hut","b2_role":"main","display_size":[112.667,118.667],"footprint":[2,3],"path":"res://assets/garden_guard_s7_4/forest/props/hero_leaf_tile_hut.png","source_size":[169,178],"tight_alpha_bbox":[2,2,167,176]},"s74_forest_hero_soft_forest_tree":{"alias":"s74_forest_hero_soft_forest_tree","b2_role":"tree","display_size":[124.667,111.333],"footprint":[3,2],"path":"res://assets/garden_guard_s7_4/forest/props/hero_soft_forest_tree.png","source_size":[187,167],"tight_alpha_bbox":[2,2,185,165]},"s5_scene_wet_mushroom":{"alias":"s5_scene_wet_mushroom","b2_role":"small","display_size":[33,33],"footprint":[1,1],"path":"res://assets/garden_guard_s5_scene/wet_mushroom.png","source_size":[144,144],"tight_alpha_bbox":[13,9,130,136]}},"free_cells":[3,4,5,6,7,8,9,10,11,12,13,14,23,24,25,26,27,28,29,34,35,36,38,39,40,45,46,47,48,49,50,51,53,54,55,57,60,61,62,63,72,75,76,77,80,81,82,83,84,85,86,87,90,91,92,93,102,103,104,105,106,107,108,109,111,112,113,114,115,117,118,119],"solid":[0,1,2,15,16,17,58,59,73,74,78,88,89,110],"blocked_click_cells":[],"click_audit":{"covered_foot_cells":[],"obscured_item_badge_cells":[],"blocked":[]},"grid":[15,8],"board_size":[960,540],"atmosphere":{"seed":0,"region":"forest","renderer":"mock-static-preview"}},"goal":{"kind":"boss","home_cell":52,"terminal_cell":67,"home_facing":"south","facility_cells":[20,42,97],"high_cell":83,"boxes":{"box":38,"hay":76,"vault":87},"box_footprints":{"box":[38,39,53,54],"hay":[76],"vault":[87]},"seals":[51,84],"special":{"kind":"boss","summary":"唯一真实首领「提灯古兽」在 W5（倒数第二波）从东危险口 (14,2) 登场；W6 仍有双侧清尾潮，不可把首领写死末波。","boss_wave":5,"cleanup_waves":[6],"boss_name":"提灯古兽（模拟）","markers":[{"id":"boss_gate","type":"boss_spawn","cell":44,"label":"首领危险入口（W5）","lane":1,"wave":5,"warn_ticks":100},{"id":"boss_phase_1","type":"boss_phase","cell":41,"label":"首领50%血相位转弯","lane":1,"wave":5},{"id":"boss_warn_torch","type":"torch_zone","cell":70,"label":"火把照明与预警边缘区","lane":1},{"id":"cleanup_gate","type":"cleanup_spawn","cell":116,"label":"W6 后续清尾主口","lane":2,"wave":6}],"paths":[{"id":"boss_main_route","label":"首领主攻路线（东口→中仓）","lane":1,"wave":5,"path":[[14,2],[11,2],[11,4],[7,4]]}],"events":[{"wave":4,"tick":120,"type":"boss_foreshadow","label":"W4 尾声提前点亮东口首领预警（5秒倒数）","cell":44,"lane":1},{"wave":5,"tick":80,"type":"boss_entry","label":"W5 唯一真实首领由东口登场（100 tick 预警后实入）","cell":44,"lane":1},{"wave":5,"tick":210,"type":"boss_phase","label":"W5 东弯 (11,2) 触发相位召唤护卫","cell":41,"lane":1},{"wave":6,"tick":0,"type":"cleanup","label":"W6 首领后清尾波（22只三口合攻），核验残局防线","cell":116,"lane":2}]}},"wave":{"waves":[{"wave":1,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":49,"lane":0,"enemy":"slime"},{"at_tick":7,"lane":1,"enemy":"armadillo"},{"at_tick":16,"lane":1,"enemy":"slime"},{"at_tick":25,"lane":1,"enemy":"slime"},{"at_tick":34,"lane":1,"enemy":"armadillo"},{"at_tick":43,"lane":1,"enemy":"slime"},{"at_tick":10,"lane":2,"enemy":"armadillo"},{"at_tick":19,"lane":2,"enemy":"slime"},{"at_tick":28,"lane":2,"enemy":"slime"},{"at_tick":37,"lane":2,"enemy":"armadillo"},{"at_tick":46,"lane":2,"enemy":"slime"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":30,"counts":6,"start_tick":4,"tail_tick":58},{"cell":44,"counts":5,"start_tick":4,"tail_tick":49},{"cell":116,"counts":5,"start_tick":4,"tail_tick":49}],"note":"前端模拟样本：未经过DOT真实承载验证"}},{"wave":2,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":49,"lane":0,"enemy":"slime"},{"at_tick":7,"lane":1,"enemy":"armadillo"},{"at_tick":16,"lane":1,"enemy":"slime"},{"at_tick":25,"lane":1,"enemy":"slime"},{"at_tick":34,"lane":1,"enemy":"armadillo"},{"at_tick":43,"lane":1,"enemy":"slime"},{"at_tick":52,"lane":1,"enemy":"slime"},{"at_tick":10,"lane":2,"enemy":"armadillo"},{"at_tick":19,"lane":2,"enemy":"slime"},{"at_tick":28,"lane":2,"enemy":"slime"},{"at_tick":37,"lane":2,"enemy":"armadillo"},{"at_tick":46,"lane":2,"enemy":"slime"},{"at_tick":55,"lane":2,"enemy":"slime"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":30,"counts":6,"start_tick":4,"tail_tick":58},{"cell":44,"counts":6,"start_tick":4,"tail_tick":58},{"cell":116,"counts":6,"start_tick":4,"tail_tick":58}],"note":"前端模拟样本：未经过DOT真实承载验证"}},{"wave":3,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":49,"lane":0,"enemy":"slime"},{"at_tick":58,"lane":0,"enemy":"armadillo"},{"at_tick":7,"lane":1,"enemy":"armadillo"},{"at_tick":16,"lane":1,"enemy":"slime"},{"at_tick":25,"lane":1,"enemy":"slime"},{"at_tick":34,"lane":1,"enemy":"armadillo"},{"at_tick":43,"lane":1,"enemy":"slime"},{"at_tick":52,"lane":1,"enemy":"slime"},{"at_tick":61,"lane":1,"enemy":"armadillo"},{"at_tick":10,"lane":2,"enemy":"armadillo"},{"at_tick":19,"lane":2,"enemy":"slime"},{"at_tick":28,"lane":2,"enemy":"slime"},{"at_tick":37,"lane":2,"enemy":"armadillo"},{"at_tick":46,"lane":2,"enemy":"slime"},{"at_tick":55,"lane":2,"enemy":"slime"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":30,"counts":7,"start_tick":4,"tail_tick":67},{"cell":44,"counts":7,"start_tick":4,"tail_tick":67},{"cell":116,"counts":6,"start_tick":4,"tail_tick":58}],"note":"前端模拟样本：未经过DOT真实承载验证"}},{"wave":4,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":49,"lane":0,"enemy":"slime"},{"at_tick":58,"lane":0,"enemy":"armadillo"},{"at_tick":67,"lane":0,"enemy":"slime"},{"at_tick":7,"lane":1,"enemy":"armadillo"},{"at_tick":16,"lane":1,"enemy":"slime"},{"at_tick":25,"lane":1,"enemy":"slime"},{"at_tick":34,"lane":1,"enemy":"armadillo"},{"at_tick":43,"lane":1,"enemy":"slime"},{"at_tick":52,"lane":1,"enemy":"slime"},{"at_tick":61,"lane":1,"enemy":"armadillo"},{"at_tick":10,"lane":2,"enemy":"armadillo"},{"at_tick":19,"lane":2,"enemy":"slime"},{"at_tick":28,"lane":2,"enemy":"slime"},{"at_tick":37,"lane":2,"enemy":"armadillo"},{"at_tick":46,"lane":2,"enemy":"slime"},{"at_tick":55,"lane":2,"enemy":"slime"},{"at_tick":64,"lane":2,"enemy":"armadillo"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":30,"counts":8,"start_tick":4,"tail_tick":76},{"cell":44,"counts":7,"start_tick":4,"tail_tick":67},{"cell":116,"counts":7,"start_tick":4,"tail_tick":67}],"note":"前端模拟样本：未经过DOT真实承载验证"}},{"wave":5,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":49,"lane":0,"enemy":"slime"},{"at_tick":7,"lane":1,"enemy":"armadillo"},{"at_tick":16,"lane":1,"enemy":"slime"},{"at_tick":25,"lane":1,"enemy":"slime"},{"at_tick":34,"lane":1,"enemy":"armadillo"},{"at_tick":43,"lane":1,"enemy":"slime"},{"at_tick":52,"lane":1,"enemy":"slime"},{"at_tick":61,"lane":1,"enemy":"armadillo"},{"at_tick":70,"lane":1,"enemy":"forest_lantern_boss"},{"at_tick":10,"lane":2,"enemy":"armadillo"},{"at_tick":19,"lane":2,"enemy":"slime"},{"at_tick":28,"lane":2,"enemy":"slime"},{"at_tick":37,"lane":2,"enemy":"armadillo"},{"at_tick":46,"lane":2,"enemy":"slime"},{"at_tick":55,"lane":2,"enemy":"slime"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":30,"counts":6,"start_tick":4,"tail_tick":58},{"cell":44,"counts":8,"start_tick":4,"tail_tick":76},{"cell":116,"counts":6,"start_tick":4,"tail_tick":58}],"note":"前端模拟样本：未经过DOT真实承载验证"}},{"wave":6,"spawns":[{"at_tick":4,"lane":0,"enemy":"armadillo"},{"at_tick":13,"lane":0,"enemy":"slime"},{"at_tick":22,"lane":0,"enemy":"slime"},{"at_tick":31,"lane":0,"enemy":"armadillo"},{"at_tick":40,"lane":0,"enemy":"slime"},{"at_tick":49,"lane":0,"enemy":"slime"},{"at_tick":58,"lane":0,"enemy":"armadillo"},{"at_tick":67,"lane":0,"enemy":"slime"},{"at_tick":7,"lane":1,"enemy":"armadillo"},{"at_tick":16,"lane":1,"enemy":"slime"},{"at_tick":25,"lane":1,"enemy":"slime"},{"at_tick":34,"lane":1,"enemy":"armadillo"},{"at_tick":43,"lane":1,"enemy":"slime"},{"at_tick":52,"lane":1,"enemy":"slime"},{"at_tick":10,"lane":2,"enemy":"armadillo"},{"at_tick":19,"lane":2,"enemy":"slime"},{"at_tick":28,"lane":2,"enemy":"slime"},{"at_tick":37,"lane":2,"enemy":"armadillo"},{"at_tick":46,"lane":2,"enemy":"slime"},{"at_tick":55,"lane":2,"enemy":"slime"},{"at_tick":64,"lane":2,"enemy":"armadillo"},{"at_tick":73,"lane":2,"enemy":"slime"}],"capacity":{"accepted":null,"same_tick_pairs":null,"severe_pairs":null,"ports":[{"cell":30,"counts":8,"start_tick":4,"tail_tick":76},{"cell":44,"counts":6,"start_tick":4,"tail_tick":58},{"cell":116,"counts":8,"start_tick":4,"tail_tick":76}],"note":"前端模拟样本：未经过DOT真实承载验证"}}]},"report":{"actors":{"bell":{"cost":3,"radius":202,"high_radius":202,"opening_affordable":true,"role":"support"},"bigmouth":{"cost":2,"radius":104,"high_radius":104,"opening_affordable":true,"role":"front"},"claude":{"cost":4,"radius":220,"high_radius":252,"opening_affordable":true,"role":"ranged"},"deepseek":{"cost":4,"radius":228,"high_radius":260,"opening_affordable":true,"role":"ranged"},"fog":{"cost":3,"radius":180,"high_radius":180,"opening_affordable":true,"role":"front"},"healer":{"cost":2,"radius":204,"high_radius":204,"opening_affordable":true,"role":"support"},"longneck":{"cost":5,"radius":204,"high_radius":236,"opening_affordable":true,"role":"ranged"},"mushroom":{"cost":6,"radius":228,"high_radius":260,"opening_affordable":true,"role":"ranged"}},"heat":[{"cell":83,"score":98.0,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.25,0.6,0.79],"contact_px":504,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.08,0.3,0.29],"contact_px":616,"passes":2},"claude":{"radius":252.0,"cover":[0.42,0.7,1.0],"contact_px":392,"passes":1},"deepseek":{"radius":260.0,"cover":[0.42,0.7,1.0],"contact_px":392,"passes":1},"fog":{"radius":180.0,"cover":[0.25,0.5,0.71],"contact_px":504,"passes":2},"healer":{"radius":204.0,"cover":[0.25,0.6,0.79],"contact_px":504,"passes":2},"longneck":{"radius":236.0,"cover":[0.33,0.6,1.0],"contact_px":448,"passes":1},"mushroom":{"radius":260.0,"cover":[0.42,0.7,1.0],"contact_px":392,"passes":1}}},{"cell":49,"score":86.3,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.92,0.1,0.57],"contact_px":56,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.08,0.0,0.14],"contact_px":168,"passes":1},"claude":{"radius":220.0,"cover":[0.92,0.1,0.57],"contact_px":56,"passes":1},"deepseek":{"radius":228.0,"cover":[0.92,0.1,0.57],"contact_px":56,"passes":1},"fog":{"radius":180.0,"cover":[0.83,0.1,0.5],"contact_px":56,"passes":2},"healer":{"radius":204.0,"cover":[0.92,0.1,0.57],"contact_px":56,"passes":1},"longneck":{"radius":204.0,"cover":[0.92,0.1,0.57],"contact_px":56,"passes":1},"mushroom":{"radius":228.0,"cover":[0.92,0.1,0.57],"contact_px":56,"passes":1}}},{"cell":55,"score":86.3,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.33,0.9,0.36],"contact_px":448,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.0,0.5,0.0],"contact_px":168,"passes":1},"claude":{"radius":220.0,"cover":[0.33,0.9,0.36],"contact_px":448,"passes":2},"deepseek":{"radius":228.0,"cover":[0.33,0.9,0.36],"contact_px":448,"passes":2},"fog":{"radius":180.0,"cover":[0.25,0.9,0.29],"contact_px":504,"passes":2},"healer":{"radius":204.0,"cover":[0.33,0.9,0.36],"contact_px":448,"passes":2},"longneck":{"radius":204.0,"cover":[0.33,0.9,0.36],"contact_px":448,"passes":2},"mushroom":{"radius":228.0,"cover":[0.33,0.9,0.36],"contact_px":448,"passes":2}}},{"cell":82,"score":86.3,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.25,0.4,0.86],"contact_px":504,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.08,0.2,0.36],"contact_px":616,"passes":2},"claude":{"radius":220.0,"cover":[0.25,0.4,0.86],"contact_px":504,"passes":1},"deepseek":{"radius":228.0,"cover":[0.33,0.4,0.86],"contact_px":448,"passes":1},"fog":{"radius":180.0,"cover":[0.25,0.4,0.86],"contact_px":504,"passes":1},"healer":{"radius":204.0,"cover":[0.25,0.4,0.86],"contact_px":504,"passes":1},"longneck":{"radius":204.0,"cover":[0.25,0.4,0.86],"contact_px":504,"passes":1},"mushroom":{"radius":228.0,"cover":[0.33,0.4,0.86],"contact_px":448,"passes":1}}},{"cell":36,"score":85.2,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.75,0.3,0.36],"contact_px":168,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.42,0.0,0.0],"contact_px":336,"passes":1},"claude":{"radius":220.0,"cover":[0.75,0.3,0.36],"contact_px":168,"passes":1},"deepseek":{"radius":228.0,"cover":[0.83,0.3,0.43],"contact_px":112,"passes":2},"fog":{"radius":180.0,"cover":[0.75,0.2,0.29],"contact_px":168,"passes":1},"healer":{"radius":204.0,"cover":[0.75,0.3,0.36],"contact_px":168,"passes":1},"longneck":{"radius":204.0,"cover":[0.75,0.3,0.36],"contact_px":168,"passes":1},"mushroom":{"radius":228.0,"cover":[0.83,0.3,0.43],"contact_px":112,"passes":2}}},{"cell":35,"score":84.8,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.83,0.2,0.36],"contact_px":112,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.25,0.0,0.0],"contact_px":280,"passes":1},"claude":{"radius":220.0,"cover":[0.83,0.2,0.36],"contact_px":112,"passes":1},"deepseek":{"radius":228.0,"cover":[0.92,0.2,0.43],"contact_px":56,"passes":2},"fog":{"radius":180.0,"cover":[0.83,0.1,0.36],"contact_px":112,"passes":1},"healer":{"radius":204.0,"cover":[0.83,0.2,0.36],"contact_px":112,"passes":1},"longneck":{"radius":204.0,"cover":[0.83,0.2,0.36],"contact_px":112,"passes":1},"mushroom":{"radius":228.0,"cover":[0.92,0.2,0.43],"contact_px":56,"passes":2}}},{"cell":50,"score":83.2,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.83,0.2,0.64],"contact_px":112,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.21],"contact_px":560,"passes":1},"claude":{"radius":220.0,"cover":[0.83,0.2,0.64],"contact_px":112,"passes":1},"deepseek":{"radius":228.0,"cover":[0.83,0.2,0.64],"contact_px":112,"passes":1},"fog":{"radius":180.0,"cover":[0.83,0.2,0.57],"contact_px":112,"passes":1},"healer":{"radius":204.0,"cover":[0.83,0.2,0.64],"contact_px":112,"passes":1},"longneck":{"radius":204.0,"cover":[0.83,0.2,0.64],"contact_px":112,"passes":1},"mushroom":{"radius":228.0,"cover":[0.83,0.2,0.64],"contact_px":112,"passes":1}}},{"cell":40,"score":81.9,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.33,0.9,0.07],"contact_px":448,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.2,0.0],"contact_px":168,"passes":1},"claude":{"radius":220.0,"cover":[0.33,0.9,0.07],"contact_px":448,"passes":1},"deepseek":{"radius":228.0,"cover":[0.33,1.0,0.14],"contact_px":448,"passes":2},"fog":{"radius":180.0,"cover":[0.25,0.8,0.0],"contact_px":448,"passes":1},"healer":{"radius":204.0,"cover":[0.33,0.9,0.07],"contact_px":448,"passes":1},"longneck":{"radius":204.0,"cover":[0.33,0.9,0.07],"contact_px":448,"passes":1},"mushroom":{"radius":228.0,"cover":[0.33,1.0,0.14],"contact_px":448,"passes":2}}},{"cell":85,"score":81.9,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.17,0.8,0.5],"contact_px":560,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.0,0.3,0.21],"contact_px":280,"passes":1},"claude":{"radius":220.0,"cover":[0.17,0.8,0.5],"contact_px":560,"passes":2},"deepseek":{"radius":228.0,"cover":[0.17,0.8,0.5],"contact_px":560,"passes":2},"fog":{"radius":180.0,"cover":[0.08,0.7,0.5],"contact_px":616,"passes":2},"healer":{"radius":204.0,"cover":[0.17,0.8,0.5],"contact_px":560,"passes":2},"longneck":{"radius":204.0,"cover":[0.17,0.8,0.5],"contact_px":560,"passes":2},"mushroom":{"radius":228.0,"cover":[0.17,0.8,0.5],"contact_px":560,"passes":2}}},{"cell":81,"score":80.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.25,0.3,0.79],"contact_px":504,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.08,0.1,0.43],"contact_px":616,"passes":2},"claude":{"radius":220.0,"cover":[0.25,0.3,0.79],"contact_px":504,"passes":1},"deepseek":{"radius":228.0,"cover":[0.33,0.3,0.79],"contact_px":392,"passes":2},"fog":{"radius":180.0,"cover":[0.25,0.3,0.79],"contact_px":504,"passes":1},"healer":{"radius":204.0,"cover":[0.25,0.3,0.79],"contact_px":504,"passes":1},"longneck":{"radius":204.0,"cover":[0.25,0.3,0.79],"contact_px":504,"passes":1},"mushroom":{"radius":228.0,"cover":[0.33,0.3,0.79],"contact_px":392,"passes":2}}},{"cell":24,"score":78.2,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.42,0.8,0.07],"contact_px":392,"passes":1},"claude":{"radius":220.0,"cover":[0.42,0.8,0.07],"contact_px":392,"passes":1},"deepseek":{"radius":228.0,"cover":[0.5,0.8,0.07],"contact_px":336,"passes":1},"fog":{"radius":180.0,"cover":[0.33,0.6,0.0],"contact_px":392,"passes":2},"healer":{"radius":204.0,"cover":[0.42,0.8,0.07],"contact_px":392,"passes":1},"longneck":{"radius":204.0,"cover":[0.42,0.8,0.07],"contact_px":392,"passes":1},"mushroom":{"radius":228.0,"cover":[0.5,0.8,0.07],"contact_px":336,"passes":1}}},{"cell":34,"score":78.1,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.92,0.1,0.36],"contact_px":56,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.33,0.0,0.0],"contact_px":168,"passes":1},"claude":{"radius":220.0,"cover":[0.92,0.1,0.36],"contact_px":56,"passes":1},"deepseek":{"radius":228.0,"cover":[1.0,0.1,0.43],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.83,0.0,0.29],"contact_px":56,"passes":1},"healer":{"radius":204.0,"cover":[0.92,0.1,0.36],"contact_px":56,"passes":1},"longneck":{"radius":204.0,"cover":[0.92,0.1,0.36],"contact_px":56,"passes":1},"mushroom":{"radius":228.0,"cover":[1.0,0.1,0.43],"contact_px":0,"passes":1}}},{"cell":63,"score":77.1,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.58,0.0,0.5],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.14],"contact_px":504,"passes":1},"claude":{"radius":220.0,"cover":[0.58,0.0,0.5],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.67,0.1,0.57],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.42,0.0,0.43],"contact_px":56,"passes":1},"healer":{"radius":204.0,"cover":[0.58,0.0,0.5],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.58,0.0,0.5],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.67,0.1,0.57],"contact_px":0,"passes":2}}},{"cell":80,"score":76.8,"passes":3,"by_actor":{"bell":{"radius":202.0,"cover":[0.33,0.2,0.71],"contact_px":168,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.5],"contact_px":336,"passes":1},"claude":{"radius":220.0,"cover":[0.33,0.2,0.71],"contact_px":168,"passes":2},"deepseek":{"radius":228.0,"cover":[0.42,0.2,0.71],"contact_px":168,"passes":3},"fog":{"radius":180.0,"cover":[0.17,0.2,0.71],"contact_px":560,"passes":1},"healer":{"radius":204.0,"cover":[0.33,0.2,0.71],"contact_px":168,"passes":2},"longneck":{"radius":204.0,"cover":[0.33,0.2,0.71],"contact_px":168,"passes":2},"mushroom":{"radius":228.0,"cover":[0.42,0.2,0.71],"contact_px":168,"passes":3}}},{"cell":112,"score":76.8,"passes":3,"by_actor":{"bell":{"radius":202.0,"cover":[0.08,0.3,0.79],"contact_px":616,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.21],"contact_px":224,"passes":1},"claude":{"radius":220.0,"cover":[0.08,0.3,0.79],"contact_px":616,"passes":2},"deepseek":{"radius":228.0,"cover":[0.17,0.3,0.86],"contact_px":560,"passes":3},"fog":{"radius":180.0,"cover":[0.08,0.2,0.64],"contact_px":616,"passes":2},"healer":{"radius":204.0,"cover":[0.08,0.3,0.79],"contact_px":616,"passes":2},"longneck":{"radius":204.0,"cover":[0.08,0.3,0.79],"contact_px":616,"passes":2},"mushroom":{"radius":228.0,"cover":[0.17,0.3,0.86],"contact_px":560,"passes":3}}},{"cell":23,"score":76.4,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.5,0.6,0.14],"contact_px":336,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.17,0.0,0.0],"contact_px":448,"passes":1},"claude":{"radius":220.0,"cover":[0.5,0.6,0.14],"contact_px":336,"passes":2},"deepseek":{"radius":228.0,"cover":[0.58,0.6,0.14],"contact_px":280,"passes":2},"fog":{"radius":180.0,"cover":[0.5,0.4,0.07],"contact_px":336,"passes":2},"healer":{"radius":204.0,"cover":[0.5,0.6,0.14],"contact_px":336,"passes":2},"longneck":{"radius":204.0,"cover":[0.5,0.6,0.14],"contact_px":336,"passes":2},"mushroom":{"radius":228.0,"cover":[0.58,0.6,0.14],"contact_px":280,"passes":2}}},{"cell":113,"score":71.6,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.08,0.4,0.71],"contact_px":616,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.21],"contact_px":168,"passes":1},"claude":{"radius":220.0,"cover":[0.08,0.4,0.71],"contact_px":616,"passes":2},"deepseek":{"radius":228.0,"cover":[0.08,0.4,0.71],"contact_px":616,"passes":2},"fog":{"radius":180.0,"cover":[0.08,0.3,0.64],"contact_px":616,"passes":2},"healer":{"radius":204.0,"cover":[0.08,0.4,0.71],"contact_px":616,"passes":2},"longneck":{"radius":204.0,"cover":[0.08,0.4,0.71],"contact_px":616,"passes":2},"mushroom":{"radius":228.0,"cover":[0.08,0.4,0.71],"contact_px":616,"passes":2}}},{"cell":48,"score":71.3,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.67,0.0,0.43],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.17,0.0,0.07],"contact_px":112,"passes":1},"claude":{"radius":220.0,"cover":[0.67,0.0,0.43],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.75,0.0,0.43],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.58,0.0,0.36],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.67,0.0,0.43],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.67,0.0,0.43],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.75,0.0,0.43],"contact_px":0,"passes":2}}},{"cell":114,"score":70.2,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.08,0.5,0.57],"contact_px":616,"passes":2},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.21],"contact_px":112,"passes":1},"claude":{"radius":220.0,"cover":[0.08,0.5,0.57],"contact_px":616,"passes":2},"deepseek":{"radius":228.0,"cover":[0.08,0.5,0.57],"contact_px":616,"passes":2},"fog":{"radius":180.0,"cover":[0.0,0.3,0.5],"contact_px":336,"passes":1},"healer":{"radius":204.0,"cover":[0.08,0.5,0.57],"contact_px":616,"passes":2},"longneck":{"radius":204.0,"cover":[0.08,0.5,0.57],"contact_px":616,"passes":2},"mushroom":{"radius":228.0,"cover":[0.08,0.5,0.57],"contact_px":616,"passes":2}}},{"cell":111,"score":67.2,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.08,0.2,0.79],"contact_px":616,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.21],"contact_px":280,"passes":1},"claude":{"radius":220.0,"cover":[0.08,0.2,0.79],"contact_px":616,"passes":1},"deepseek":{"radius":228.0,"cover":[0.08,0.2,0.79],"contact_px":616,"passes":1},"fog":{"radius":180.0,"cover":[0.08,0.1,0.71],"contact_px":616,"passes":2},"healer":{"radius":204.0,"cover":[0.08,0.2,0.79],"contact_px":616,"passes":1},"longneck":{"radius":204.0,"cover":[0.08,0.2,0.79],"contact_px":616,"passes":1},"mushroom":{"radius":228.0,"cover":[0.08,0.2,0.79],"contact_px":616,"passes":1}}},{"cell":72,"score":65.6,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.8,0.29],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.2,0.0],"contact_px":224,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.8,0.29],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.9,0.29],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.8,0.21],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.8,0.29],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.8,0.29],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.9,0.29],"contact_px":0,"passes":1}}},{"cell":86,"score":64.5,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.8,0.36],"contact_px":56,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.2,0.14],"contact_px":280,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.8,0.36],"contact_px":56,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.8,0.36],"contact_px":56,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.7,0.36],"contact_px":112,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.8,0.36],"contact_px":56,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.8,0.36],"contact_px":56,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.8,0.36],"contact_px":56,"passes":1}}},{"cell":25,"score":63.4,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.25,0.8,0.0],"contact_px":448,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.1,0.0],"contact_px":168,"passes":1},"claude":{"radius":220.0,"cover":[0.25,0.8,0.0],"contact_px":448,"passes":1},"deepseek":{"radius":228.0,"cover":[0.33,0.8,0.0],"contact_px":392,"passes":1},"fog":{"radius":180.0,"cover":[0.17,0.7,0.0],"contact_px":448,"passes":1},"healer":{"radius":204.0,"cover":[0.25,0.8,0.0],"contact_px":448,"passes":1},"longneck":{"radius":204.0,"cover":[0.25,0.8,0.0],"contact_px":448,"passes":1},"mushroom":{"radius":228.0,"cover":[0.33,0.8,0.0],"contact_px":392,"passes":1}}},{"cell":102,"score":59.5,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.4,0.29],"contact_px":224,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.14],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.4,0.29],"contact_px":224,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.5,0.36],"contact_px":112,"passes":2},"fog":{"radius":180.0,"cover":[0.0,0.3,0.29],"contact_px":224,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.4,0.29],"contact_px":224,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.4,0.29],"contact_px":224,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.5,0.36],"contact_px":112,"passes":2}}},{"cell":57,"score":56.5,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.8,0.14],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.5,0.0],"contact_px":56,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.8,0.14],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.8,0.14],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.8,0.07],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.8,0.14],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.8,0.14],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.8,0.14],"contact_px":0,"passes":1}}},{"cell":62,"score":56.1,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.5,0.0,0.36],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.5,0.0,0.36],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.5,0.0,0.43],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.42,0.0,0.29],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.5,0.0,0.36],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.5,0.0,0.36],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.5,0.0,0.43],"contact_px":0,"passes":1}}},{"cell":9,"score":54.8,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.33,0.3,0.0],"contact_px":392,"passes":1},"claude":{"radius":220.0,"cover":[0.33,0.3,0.0],"contact_px":392,"passes":1},"deepseek":{"radius":228.0,"cover":[0.33,0.4,0.0],"contact_px":392,"passes":2},"fog":{"radius":180.0,"cover":[0.25,0.1,0.0],"contact_px":392,"passes":1},"healer":{"radius":204.0,"cover":[0.33,0.3,0.0],"contact_px":392,"passes":1},"longneck":{"radius":204.0,"cover":[0.33,0.3,0.0],"contact_px":392,"passes":1},"mushroom":{"radius":228.0,"cover":[0.33,0.4,0.0],"contact_px":392,"passes":2}}},{"cell":26,"score":54.3,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.8,0.0],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.2,0.0],"contact_px":112,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.8,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.08,0.8,0.0],"contact_px":448,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.7,0.0],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.8,0.0],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.8,0.0],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.08,0.8,0.0],"contact_px":448,"passes":1}}},{"cell":47,"score":53.9,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.58,0.0,0.29],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.25,0.0,0.0],"contact_px":56,"passes":1},"claude":{"radius":220.0,"cover":[0.58,0.0,0.29],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.58,0.0,0.29],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.5,0.0,0.21],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.58,0.0,0.29],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.58,0.0,0.29],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.58,0.0,0.29],"contact_px":0,"passes":1}}},{"cell":103,"score":53.3,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.3,0.21],"contact_px":224,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.3,0.21],"contact_px":224,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.4,0.29],"contact_px":56,"passes":2},"fog":{"radius":180.0,"cover":[0.0,0.1,0.21],"contact_px":280,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.3,0.21],"contact_px":224,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.3,0.21],"contact_px":224,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.4,0.29],"contact_px":56,"passes":2}}},{"cell":10,"score":52.6,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.17,0.4,0.0],"contact_px":448,"passes":1},"claude":{"radius":220.0,"cover":[0.17,0.4,0.0],"contact_px":448,"passes":1},"deepseek":{"radius":228.0,"cover":[0.17,0.5,0.0],"contact_px":448,"passes":2},"fog":{"radius":180.0,"cover":[0.08,0.3,0.0],"contact_px":448,"passes":1},"healer":{"radius":204.0,"cover":[0.17,0.4,0.0],"contact_px":448,"passes":1},"longneck":{"radius":204.0,"cover":[0.17,0.4,0.0],"contact_px":448,"passes":1},"mushroom":{"radius":228.0,"cover":[0.17,0.5,0.0],"contact_px":448,"passes":2}}},{"cell":115,"score":52.4,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.4,0.43],"contact_px":280,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.29],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.4,0.43],"contact_px":280,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.4,0.43],"contact_px":280,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.3,0.43],"contact_px":280,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.4,0.43],"contact_px":280,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.4,0.43],"contact_px":280,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.4,0.43],"contact_px":280,"passes":1}}},{"cell":4,"score":52.1,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.75,0.0,0.0],"contact_px":56,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.25,0.0,0.0],"contact_px":224,"passes":1},"claude":{"radius":220.0,"cover":[0.75,0.0,0.0],"contact_px":56,"passes":1},"deepseek":{"radius":228.0,"cover":[0.75,0.0,0.07],"contact_px":56,"passes":1},"fog":{"radius":180.0,"cover":[0.58,0.0,0.0],"contact_px":112,"passes":1},"healer":{"radius":204.0,"cover":[0.75,0.0,0.0],"contact_px":56,"passes":1},"longneck":{"radius":204.0,"cover":[0.75,0.0,0.0],"contact_px":56,"passes":1},"mushroom":{"radius":228.0,"cover":[0.75,0.0,0.07],"contact_px":56,"passes":1}}},{"cell":5,"score":52.1,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.75,0.0,0.0],"contact_px":112,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.25,0.0,0.0],"contact_px":280,"passes":1},"claude":{"radius":220.0,"cover":[0.75,0.0,0.0],"contact_px":112,"passes":1},"deepseek":{"radius":228.0,"cover":[0.75,0.0,0.07],"contact_px":112,"passes":1},"fog":{"radius":180.0,"cover":[0.58,0.0,0.0],"contact_px":168,"passes":1},"healer":{"radius":204.0,"cover":[0.75,0.0,0.0],"contact_px":112,"passes":1},"longneck":{"radius":204.0,"cover":[0.75,0.0,0.0],"contact_px":112,"passes":1},"mushroom":{"radius":228.0,"cover":[0.75,0.0,0.07],"contact_px":112,"passes":1}}},{"cell":8,"score":50.7,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.42,0.1,0.0],"contact_px":336,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.08,0.0,0.0],"contact_px":448,"passes":1},"claude":{"radius":220.0,"cover":[0.42,0.1,0.0],"contact_px":336,"passes":1},"deepseek":{"radius":228.0,"cover":[0.42,0.2,0.0],"contact_px":336,"passes":2},"fog":{"radius":180.0,"cover":[0.42,0.0,0.0],"contact_px":336,"passes":1},"healer":{"radius":204.0,"cover":[0.42,0.1,0.0],"contact_px":336,"passes":1},"longneck":{"radius":204.0,"cover":[0.42,0.1,0.0],"contact_px":336,"passes":1},"mushroom":{"radius":228.0,"cover":[0.42,0.2,0.0],"contact_px":336,"passes":2}}},{"cell":7,"score":49.5,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.5,0.0,0.0],"contact_px":280,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.17,0.0,0.0],"contact_px":392,"passes":1},"claude":{"radius":220.0,"cover":[0.5,0.0,0.0],"contact_px":280,"passes":1},"deepseek":{"radius":228.0,"cover":[0.58,0.1,0.07],"contact_px":280,"passes":1},"fog":{"radius":180.0,"cover":[0.5,0.0,0.0],"contact_px":280,"passes":1},"healer":{"radius":204.0,"cover":[0.5,0.0,0.0],"contact_px":280,"passes":1},"longneck":{"radius":204.0,"cover":[0.5,0.0,0.0],"contact_px":280,"passes":1},"mushroom":{"radius":228.0,"cover":[0.58,0.1,0.07],"contact_px":280,"passes":1}}},{"cell":6,"score":49.1,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.67,0.0,0.0],"contact_px":168,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.25,0.0,0.0],"contact_px":336,"passes":1},"claude":{"radius":220.0,"cover":[0.67,0.0,0.0],"contact_px":168,"passes":1},"deepseek":{"radius":228.0,"cover":[0.67,0.0,0.07],"contact_px":168,"passes":1},"fog":{"radius":180.0,"cover":[0.58,0.0,0.0],"contact_px":224,"passes":1},"healer":{"radius":204.0,"cover":[0.67,0.0,0.0],"contact_px":168,"passes":1},"longneck":{"radius":204.0,"cover":[0.67,0.0,0.0],"contact_px":168,"passes":1},"mushroom":{"radius":228.0,"cover":[0.67,0.0,0.07],"contact_px":168,"passes":1}}},{"cell":61,"score":48.0,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.42,0.0,0.21],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.42,0.0,0.21],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.42,0.0,0.29],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.33,0.0,0.14],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.42,0.0,0.21],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.42,0.0,0.21],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.42,0.0,0.29],"contact_px":0,"passes":1}}},{"cell":27,"score":47.7,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.7,0.0],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.3,0.0],"contact_px":56,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.7,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.7,0.0],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.6,0.0],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.7,0.0],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.7,0.0],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.7,0.0],"contact_px":0,"passes":1}}},{"cell":77,"score":47.3,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.33,0.0,0.36],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.33,0.0,0.36],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.33,0.0,0.36],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.25,0.0,0.36],"contact_px":56,"passes":1},"healer":{"radius":204.0,"cover":[0.33,0.0,0.36],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.33,0.0,0.36],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.33,0.0,0.36],"contact_px":0,"passes":1}}},{"cell":3,"score":46.6,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.67,0.0,0.0],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.17,0.0,0.0],"contact_px":224,"passes":1},"claude":{"radius":220.0,"cover":[0.67,0.0,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.67,0.0,0.0],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.58,0.0,0.0],"contact_px":56,"passes":1},"healer":{"radius":204.0,"cover":[0.67,0.0,0.0],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.67,0.0,0.0],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.67,0.0,0.0],"contact_px":0,"passes":1}}},{"cell":93,"score":45.8,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.0,0.5],"contact_px":336,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.14],"contact_px":448,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.0,0.5],"contact_px":336,"passes":1},"deepseek":{"radius":228.0,"cover":[0.08,0.0,0.57],"contact_px":168,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.0,0.43],"contact_px":336,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.0,0.5],"contact_px":336,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.0,0.5],"contact_px":336,"passes":1},"mushroom":{"radius":228.0,"cover":[0.08,0.0,0.57],"contact_px":168,"passes":1}}},{"cell":46,"score":45.5,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.5,0.0,0.14],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.25,0.0,0.0],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.5,0.0,0.14],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.5,0.0,0.14],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.42,0.0,0.07],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.5,0.0,0.14],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.5,0.0,0.14],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.5,0.0,0.14],"contact_px":0,"passes":1}}},{"cell":11,"score":44.0,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.6,0.0],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.4,0.0],"contact_px":56,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.6,0.0],"contact_px":0,"passes":1}}},{"cell":28,"score":44.0,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.6,0.0],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.3,0.0],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.6,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.6,0.0],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.6,0.0],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.6,0.0],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.6,0.0],"contact_px":0,"passes":1}}},{"cell":104,"score":43.0,"passes":2,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.1,0.14],"contact_px":280,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.1,0.14],"contact_px":280,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.2,0.21],"contact_px":0,"passes":2},"fog":{"radius":180.0,"cover":[0.0,0.0,0.14],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.1,0.14],"contact_px":280,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.1,0.14],"contact_px":280,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.2,0.21],"contact_px":0,"passes":2}}},{"cell":109,"score":42.9,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.0,0.57],"contact_px":280,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.14],"contact_px":392,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.0,0.57],"contact_px":280,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.0,0.57],"contact_px":280,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.0,0.5],"contact_px":280,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.0,0.57],"contact_px":280,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.0,0.57],"contact_px":280,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.0,0.57],"contact_px":280,"passes":1}}},{"cell":92,"score":40.7,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.0,0.36],"contact_px":392,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.0,0.36],"contact_px":392,"passes":1},"deepseek":{"radius":228.0,"cover":[0.08,0.0,0.43],"contact_px":112,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.0,0.29],"contact_px":392,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.0,0.36],"contact_px":392,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.0,0.36],"contact_px":392,"passes":1},"mushroom":{"radius":228.0,"cover":[0.08,0.0,0.43],"contact_px":112,"passes":1}}},{"cell":12,"score":40.3,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1}}},{"cell":13,"score":40.3,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.4,0.0],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1}}},{"cell":29,"score":40.3,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.2,0.0],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.4,0.0],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.5,0.0],"contact_px":0,"passes":1}}},{"cell":117,"score":40.0,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.2,0.29],"contact_px":280,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.14],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.2,0.29],"contact_px":280,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.2,0.29],"contact_px":280,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.1,0.29],"contact_px":280,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.2,0.29],"contact_px":280,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.2,0.29],"contact_px":280,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.2,0.29],"contact_px":280,"passes":1}}},{"cell":108,"score":37.8,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.0,0.43],"contact_px":336,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.0,0.0,0.07],"contact_px":448,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.0,0.43],"contact_px":336,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.0,0.43],"contact_px":336,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.0,0.36],"contact_px":336,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.0,0.43],"contact_px":336,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.0,0.43],"contact_px":336,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.0,0.43],"contact_px":336,"passes":1}}},{"cell":45,"score":37.4,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.42,0.0,0.0],"contact_px":0,"passes":1},"bigmouth":{"radius":104.0,"cover":[0.17,0.0,0.0],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.42,0.0,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.42,0.0,0.0],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.33,0.0,0.0],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.42,0.0,0.0],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.42,0.0,0.0],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.42,0.0,0.0],"contact_px":0,"passes":1}}},{"cell":14,"score":36.7,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.4,0.0],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.4,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.4,0.0],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.3,0.0],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.4,0.0],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.4,0.0],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.4,0.0],"contact_px":0,"passes":1}}},{"cell":60,"score":36.7,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.33,0.0,0.0],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.33,0.0,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.33,0.0,0.07],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.25,0.0,0.0],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.33,0.0,0.0],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.33,0.0,0.0],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.33,0.0,0.07],"contact_px":0,"passes":1}}},{"cell":91,"score":35.6,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.0,0.21],"contact_px":448,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.0,0.21],"contact_px":448,"passes":1},"deepseek":{"radius":228.0,"cover":[0.08,0.0,0.29],"contact_px":56,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.0,0.14],"contact_px":448,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.0,0.21],"contact_px":448,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.0,0.21],"contact_px":448,"passes":1},"mushroom":{"radius":228.0,"cover":[0.08,0.0,0.29],"contact_px":56,"passes":1}}},{"cell":75,"score":33.7,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.25,0.0,0.0],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.25,0.0,0.0],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.25,0.0,0.07],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.17,0.0,0.0],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.25,0.0,0.0],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.25,0.0,0.0],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.25,0.0,0.07],"contact_px":0,"passes":1}}},{"cell":118,"score":33.4,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.1,0.21],"contact_px":280,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.1,0.21],"contact_px":280,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.1,0.21],"contact_px":280,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.0,0.21],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.1,0.21],"contact_px":280,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.1,0.21],"contact_px":280,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.1,0.21],"contact_px":280,"passes":1}}},{"cell":107,"score":32.6,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.0,0.29],"contact_px":392,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.0,0.29],"contact_px":392,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.0,0.29],"contact_px":392,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.0,0.21],"contact_px":392,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.0,0.29],"contact_px":392,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.0,0.29],"contact_px":392,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.0,0.29],"contact_px":392,"passes":1}}},{"cell":90,"score":27.5,"passes":1,"by_actor":{"deepseek":{"radius":228.0,"cover":[0.08,0.0,0.07],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.08,0.0,0.07],"contact_px":0,"passes":1}}},{"cell":106,"score":27.1,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.0,0.14],"contact_px":448,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.0,0.14],"contact_px":448,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.0,0.14],"contact_px":448,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.0,0.07],"contact_px":448,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.0,0.14],"contact_px":448,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.0,0.14],"contact_px":448,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.0,0.14],"contact_px":448,"passes":1}}},{"cell":119,"score":27.1,"passes":1,"by_actor":{"bell":{"radius":202.0,"cover":[0.0,0.0,0.14],"contact_px":0,"passes":1},"claude":{"radius":220.0,"cover":[0.0,0.0,0.14],"contact_px":0,"passes":1},"deepseek":{"radius":228.0,"cover":[0.0,0.0,0.14],"contact_px":0,"passes":1},"fog":{"radius":180.0,"cover":[0.0,0.0,0.14],"contact_px":0,"passes":1},"healer":{"radius":204.0,"cover":[0.0,0.0,0.14],"contact_px":0,"passes":1},"longneck":{"radius":204.0,"cover":[0.0,0.0,0.14],"contact_px":0,"passes":1},"mushroom":{"radius":228.0,"cover":[0.0,0.0,0.14],"contact_px":0,"passes":1}}},{"cell":105,"score":22.0,"passes":0,"by_actor":{}}],"advantages":[55,83,81,40],"districts":[{"role":"front","cell":55,"score":86.3},{"role":"back","cell":83,"score":98.0},{"role":"cross","cell":81,"score":80.1},{"role":"hunt","cell":40,"score":81.9}],"score":null,"rejects":[],"tactical_signature":{"ports":3,"lanes":3,"length":11.0,"spread":4,"districts":4,"fire_cover":0.884},"coverage_scope":"模拟样本静态几何覆盖（仅用于前端特殊机制可视化验证，非DOT真实生成或实机胜负）","opening_food":14,"ranged_stop_conditions":[],"actual_first_contact":null,"natural_win":null},"seeds":{"route":450801,"scene":450802,"atmosphere":450803,"treasure":450804,"seal":450805},"versions":{"contract":"garden-q/1.0-mock","build":"m45-gemini-mock-preview"},"candidate_id":"Q08-mock-06d20b4fba29"}}],"rejections":[],"statistics":{"distinct_routes":null,"scene_attempts":null,"valid":null,"note":"仅前端模拟校验样本，非真实离线生产统计"}}}};


/* ===== MODULE: 02b_special_adapter.js ===== */
/* Unified Real-Data Adapter for Q04–Q08 Special Mechanisms (backward-compatible with mock & Q01–Q03) */

const BOSS_DISPLAY_NAMES = {
  lantern_warden: '萤灯伏壳',
  warden_shell: '萤灯伏壳'
};

const ENEMY_DISPLAY_NAMES = {
  shell_slime: '甲壳史莱姆',
  armadillo: '滚甲犰狳',
  slime: '史莱姆',
  nut_thrower: '果壳投手',
  acorn_thrower: '橡果投手',
  acorn_shooter: '橡果投手',
  spitter: '远程喷吐怪'
};

/**
 * Convert any special path entry into an array of [x, y] grid coordinates (0-based 15x8).
 * Supports:
 *  - Real DOT frozen format: p.cells = [cellInt, ...]
 *  - Legacy mock format:     p.path = [[x, y], ...] or [cellInt, ...]
 *  - Fallback to route.expanded[p.lane] when cells/path omitted
 */
function resolvePathCoords(p, c) {
  if (!p) return [];
  if (Array.isArray(p.traversal_cells) && p.traversal_cells.length >= 2 && (!Array.isArray(p.cells) || p.cells.length < 2)) {
    return p.traversal_cells.map(k => xyOf(k));
  }
  if (Array.isArray(p.cells) && p.cells.length) {
    return p.cells.map(k => xyOf(k));
  }
  if (Array.isArray(p.path) && p.path.length) {
    return p.path.map(pt => xyOf(pt));
  }
  if (p.lane != null && Array.isArray(c?.route?.expanded?.[p.lane])) {
    return c.route.expanded[p.lane].map(pt => xyOf(pt));
  }
  return [];
}

/**
 * Resolve full world-pixel polyline points [[wx, wy], ...] for a path entry.
 * Preserves optional p.end world coordinate for Q04 dispatch spurs when present.
 */
function resolvePathWorldPoints(p, c) {
  const coords = resolvePathCoords(p, c);
  const pts = coords.map(pt => world(pt));
  if (Array.isArray(p?.end) && p.end.length === 2) {
    const last = pts[pts.length - 1];
    if (!last || Math.hypot(last[0] - p.end[0], last[1] - p.end[1]) > 4) {
      pts.push([Number(p.end[0]), Number(p.end[1])]);
    }
  }
  return pts;
}

function formatSpecialEvent(ev) {
  if (!ev) return '';
  if (ev.label) {
    const parts = [];
    if (ev.wave != null) parts.push('W' + ev.wave);
    if (ev.tick != null && ev.tick > 0) parts.push('@' + ev.tick + 't');
    if (ev.switch_tick != null) parts.push('换闸@' + ev.switch_tick + 't');
    const prefix = parts.length ? parts.join(' ') + '：' : '';
    return prefix + ev.label;
  }
  const kind = ev.type || ev.kind || 'event';
  if (kind === 'choose_one_nest') {
    return `W${ev.wave ?? '?'} 战前反攻抉择：任拆1窝（${(ev.targets || []).join('/')}），直出 ${ev.direct_before ?? '?'}→${ev.direct_after ?? '?'} 只（减 ${ev.removed ?? '?'}）`;
  }
  if (kind === 'cart_stop') {
    return `W${ev.wave ?? '?'} 护送停靠格 ${ev.cell ?? '?'} · 行程 ${ev.distance_px ?? '?'}px · 停留 ${ev.duration_ticks ?? '?'}t`;
  }
  if (kind === 'ambush') {
    return `W${ev.wave ?? '?'} 伏击预警@${ev.warning_tick ?? '?'}t / 触发@${ev.tick ?? ev.at_tick ?? '?'}t · 格 ${ev.cell ?? '?'}`;
  }
  if (kind === 'auto_sluice') {
    const sw = ev.switch_tick != null ? `，${ev.switch_tick}t 切至支路 ${Number(ev.then ?? 0) + 1}` : '';
    return `W${ev.wave ?? '?'} 自动水闸开支路 ${Number(ev.open ?? 0) + 1}${sw}`;
  }
  if (kind === 'boss_entry') {
    return `W${ev.wave ?? '?'}@${ev.tick ?? 0}t 首领入场（路${Number(ev.lane ?? 0) + 1}）`;
  }
  if (kind === 'cleanup_wave') {
    return `W${ev.wave ?? '?'} 首领后清尾波`;
  }
  return `W${ev.wave ?? '?'} ${kind}`;
}

/**
 * Main adapter entry: returns a normalized mechanism object or null if candidate has no goal.special.
 * Does NOT mutate c. Strictly derives every number from real candidate data.
 */
function adaptSpecial(c) {
  const sp = c?.goal?.special;
  if (!sp || !sp.kind) return null;

  const rsp = c?.report?.special || {};
  const rawMarkers = Array.isArray(sp.markers) ? sp.markers : [];
  const rawPaths = Array.isArray(sp.paths) ? sp.paths : [];
  const rawEvents = Array.isArray(sp.events) ? sp.events : [];
  const reservedCells = Array.isArray(sp.reserved_cells) ? sp.reserved_cells.slice() : [];
  const base = {
    kind: sp.kind,
    raw: sp,
    reportSpecial: rsp,
    isMock: isMockOrLocal(c),
    reservedCells,
    events: rawEvents.map(ev => ({ ...ev, displayText: formatSpecialEvent(ev) })),
    rawMarkers,
    rawPaths
  };

  // ---------- Q04 Counterraid ----------
  if (sp.kind === 'counterraid') {
    const nests = rawMarkers
      .filter(m => ['counterraid_nest', 'den', 'nest'].includes(m.type))
      .map((m, i) => ({
        id: m.id || ('nest-' + (i + 1)),
        type: m.type,
        cell: idx(m.cell),
        footprint: Array.isArray(m.footprint) && m.footprint.length ? m.footprint.map(idx) : [idx(m.cell)],
        point: Array.isArray(m.point) && m.point.length === 2 ? m.point : world(m.cell),
        label: m.label || m.id || ('窝点 ' + (i + 1)),
        lane: m.lane != null ? Number(m.lane) : i,
        enemy: m.enemy || null,
        approachCell: m.approach_cell != null ? idx(m.approach_cell) : null,
        wave: m.wave ?? null,
        state: m.state || null,
        reductionByWave: m.reduction_by_wave || null,
        branchReceipt: rsp.branch_receipts?.[m.id] || null
      }));

    const rallyMarkers = rawMarkers.filter(m => m.type === 'raid_rally');
    const paths = [];
    rawPaths.forEach((p, i) => {
      const laneIdx = p.lane != null ? Number(p.lane) : i;
      const inferredNest = p.den_id
        || nests.find(n => p.id && p.id.endsWith('_' + n.id))?.id
        || nests.find(n => n.lane === laneIdx)?.id
        || null;
      // 1) The explicit special path (e.g. dispatch spur from approach_cell -> nest or full mock path)
      const worldPts = resolvePathWorldPoints(p, c);
      if (worldPts.length >= 2) {
        paths.push({
          id: p.id || ('counterraid-path-' + i),
          type: p.type || 'counterraid_path',
          nestId: inferredNest,
          lane: laneIdx,
          isDispatch: p.type === 'counterraid_dispatch' || p.along === 'reverse_lane',
          worldPoints: worldPts,
          cells: Array.isArray(p.cells) ? p.cells.slice() : []
        });
      }
      // 2) For real DOT reverse_lane dispatch, also attach the full enemy reinforcement lane from route.expanded[lane]
      if ((p.type === 'counterraid_dispatch' || p.along === 'reverse_lane') && Array.isArray(c?.route?.expanded?.[laneIdx])) {
        const lanePts = c.route.expanded[laneIdx].map(pt => world(pt));
        if (lanePts.length >= 2) {
          paths.push({
            id: (p.id || 'dispatch') + '-lane-' + laneIdx,
            type: 'counterraid_lane',
            nestId: inferredNest,
            lane: laneIdx,
            isDispatch: false,
            worldPoints: lanePts,
            cells: c.route.expanded[laneIdx].map(idx)
          });
        }
      }
    });

    const decisionEvent = rawEvents.find(e => e.type === 'choose_one_nest') || null;
    const summary = sp.summary || (decisionEvent
      ? `第 ${decisionEvent.wave} 波战前任拆 1 窝（${nests.map(n => n.label).join(' / ')}），本波直出 ${decisionEvent.direct_before}→${decisionEvent.direct_after} 只（减 ${decisionEvent.removed}）`
      : `${nests.length} 座独立反攻窝点`);

    return {
      ...base,
      summary,
      nests,
      rallyMarkers,
      paths,
      decisionEvent,
      branchReceipts: rsp.branch_receipts || {},
      strategy: sp.strategy || rsp.exclusive_strategy || null
    };
  }

  // ---------- Q05 Auto Sluice ----------
  if (sp.kind === 'sluice') {
    const gateMarkers = rawMarkers.filter(m => ['sluice_gate', 'sluice', 'gate'].includes(m.type));
    const branchMarkers = rawMarkers.filter(m => m.type === 'branch');
    const wetlandSet = new Set();
    for (const k of sp.wetland_cells || []) wetlandSet.add(idx(k));
    for (const m of rawMarkers) {
      if (m.type === 'wetland' && m.cell != null) wetlandSet.add(idx(m.cell));
    }
    const wetlandCells = [...wetlandSet];
    const forkCell = sp.fork_cell != null ? idx(sp.fork_cell) : (gateMarkers[0]?.cell != null ? idx(gateMarkers[0].cell) : null);
    const labels = Array.isArray(sp.labels) ? sp.labels : [];

    // Normalize branches from real sp.paths OR legacy sp.states
    let branches = [];
    if (rawPaths.length) {
      branches = rawPaths.map((p, i) => {
        const coords = resolvePathCoords(p, c);
        const cellIds = Array.isArray(p.cells) ? p.cells.map(idx) : coords.map(idx);
        const exclusive = Array.isArray(p.exclusive_cells) ? p.exclusive_cells.map(idx) : [];
        const id = p.id || p.state || (i === 0 ? 'north-bank' : 'south-bank');
        const mockState = (sp.states || []).find(s => s.id === p.state || s.id === id);
        const label = p.label || labels[i] || mockState?.label || (i === 0 ? '北岸支路' : '南岸支路');
        const laneIds = Array.isArray(p.lane_ids) ? p.lane_ids.slice()
          : Array.isArray(mockState?.active_lanes) ? mockState.active_lanes.slice()
          : (p.lane != null ? [Number(p.lane)] : [i]);
        const hasWetland = cellIds.some(k => wetlandSet.has(k));
        return {
          index: i,
          id,
          label,
          laneIds,
          cells: cellIds,
          exclusiveCells: exclusive,
          lengthSteps: p.length_steps ?? Math.max(0, cellIds.length - 1),
          hasWetland,
          worldPoints: resolvePathWorldPoints(p, c),
          exclusiveSeats: Array.isArray(rsp.exclusive_bank_seats) ? rsp.exclusive_bank_seats[i] : null
        };
      });
    } else if (Array.isArray(sp.states)) {
      branches = sp.states.map((s, i) => ({
        index: i,
        id: s.id,
        label: s.label || s.id,
        laneIds: s.active_lanes || [i],
        cells: [],
        exclusiveCells: [],
        lengthSteps: null,
        hasWetland: s.id === 'south',
        worldPoints: [],
        exclusiveSeats: null
      }));
    }

    const schedule = Array.isArray(sp.schedule) ? sp.schedule : [];
    const switchAudit = Array.isArray(sp.switch_audit) ? sp.switch_audit : [];
    const summary = sp.summary || (
      `分流闸格 ${forkCell ?? '未测'} · ${branches.map(b => `${b.label}(${b.lengthSteps ?? '?'}步)`).join(' / ')}` +
      (wetlandCells.length ? ` · 湿地 ${wetlandCells.length} 格` : '') +
      (rsp.max_shared_bank_coverage != null ? ` · 双岸最大共覆 ${Math.round(rsp.max_shared_bank_coverage * 100)}%` : '')
    );

    return {
      ...base,
      summary,
      forkCell,
      gateMarkers,
      branchMarkers,
      wetlandCells,
      branches,
      schedule,
      switchAudit,
      maxSharedCoverage: rsp.max_shared_bank_coverage ?? null,
      exclusiveBankSeats: Array.isArray(rsp.exclusive_bank_seats) ? rsp.exclusive_bank_seats : null
    };
  }

  // ---------- Q06 Dual Baskets ----------
  if (sp.kind === 'dual') {
    const homeTargets = Array.isArray(c?.scene?.home?.targets) ? c.scene.home.targets : [];
    const rawBaskets = rawMarkers.filter(m => m.type === 'basket');
    const baskets = rawBaskets.map((m, i) => {
      const tInfo = homeTargets.find(t => t.id === m.id || t.cell === m.cell) || null;
      return {
        index: i,
        id: m.id || ('basket-' + (i + 1)),
        label: m.label || tInfo?.label || ('粮筐 ' + (i + 1)),
        cell: idx(m.cell),
        facing: m.facing || tInfo?.facing || null,
        hp: m.hp ?? tInfo?.hp ?? null,
        maxHp: m.max_hp ?? tInfo?.max_hp ?? m.hp ?? null,
        lane: m.lane != null ? Number(m.lane) : (tInfo?.lane != null ? Number(tInfo.lane) : i),
        worldRect: Array.isArray(tInfo?.world_rect) ? tInfo.world_rect : null,
        doorWorld: Array.isArray(tInfo?.door_world) ? tInfo.door_world : null,
        assetPath: tInfo?.path || c?.scene?.home?.path || 'res://assets/garden_guard_s7_4/common/props/s74_basket_harvest.png',
        color: i === 0 ? '#d45a2a' : '#2a77b5',
        badgeColor: i === 0 ? '#a83c1c' : '#1e5b8f'
      };
    });

    const paths = rawPaths.map((p, i) => {
      const goalId = p.goal || p.target_id || null;
      const laneIdx = p.lane != null ? Number(p.lane) : null;
      const basket = baskets.find(b => (goalId && b.id === goalId) || (laneIdx != null && b.lane === laneIdx)) || baskets[i % Math.max(1, baskets.length)] || null;
      return {
        id: p.id || ('dual-path-' + (basket?.id || i)),
        basketId: basket?.id || goalId || ('basket-' + (i + 1)),
        basketIndex: basket ? basket.index : i,
        lane: laneIdx ?? basket?.lane ?? i,
        color: basket?.color || (i === 0 ? '#d45a2a' : '#2a77b5'),
        worldPoints: resolvePathWorldPoints(p, c),
        cells: Array.isArray(p.cells) ? p.cells.map(idx) : resolvePathCoords(p, c).map(idx)
      };
    });

    const splitRiskMarkers = rawMarkers.filter(m => m.type === 'split_risk');
    const dist = baskets.length >= 2 ? manhattan(baskets[0].cell, baskets[1].cell) : null;
    const summary = sp.summary || (
      `独立双筐（${baskets.map(b => `${b.label} 格${b.cell}·${b.hp ?? '?'}血`).join(' / ')}）` +
      (dist != null ? ` · 筐间距 ${dist} 格` : '')
    );

    return {
      ...base,
      summary,
      baskets,
      paths,
      splitRiskMarkers,
      basketDistance: dist,
      policy: sp.policy || null
    };
  }

  // ---------- Q07 Seven-Stop Escort ----------
  if (sp.kind === 'escort') {
    const stopMarkers = rawMarkers.filter(m => ['escort_stop', 'stop'].includes(m.type));
    const ambushMarkers = rawMarkers.filter(m => ['escort_ambush', 'ambush'].includes(m.type));
    const homeMarker = rawMarkers.find(m => m.type === 'escort_home') || null;
    const reportStations = Array.isArray(rsp.escort_stations) ? rsp.escort_stations : [];

    // Build canonical 1-based stations list from sp.stations (real 0-based index) OR stopMarkers (mock 1-based stop_index)
    let stations = [];
    if (Array.isArray(sp.stations) && sp.stations.length) {
      stations = sp.stations.map((s, i) => {
        const zeroIdx = s.index != null ? Number(s.index) : i;
        const displayIndex = zeroIdx + 1; // 1-based for player/reviewer display!
        const mk = stopMarkers.find(m => m.id === ('station-' + displayIndex) || m.wave === displayIndex || idx(m.cell) === idx(s.cell)) || null;
        const rStat = reportStations.find(rs => rs.wave === displayIndex || idx(rs.cell) === idx(s.cell)) || null;
        return {
          zeroIndex: zeroIdx,
          displayIndex,
          id: mk?.id || ('station-' + displayIndex),
          name: s.name || mk?.label || ('第 ' + displayIndex + ' 站'),
          label: mk?.label || `${displayIndex} ${s.name || ''}`.trim(),
          cell: idx(s.cell),
          wave: mk?.wave ?? displayIndex,
          distancePx: s.distance_px ?? null,
          progress: s.progress ?? null,
          waitTicks: s.wait_ticks ?? null,
          nearFeet: Array.isArray(rStat?.near_feet) ? rStat.near_feet.map(idx) : (Array.isArray(mk?.pre_deploy) ? mk.pre_deploy.map(idx) : []),
          segmentFeet: Array.isArray(rStat?.segment_feet) ? rStat.segment_feet.map(idx) : [],
          crossSegmentFeet: Array.isArray(rStat?.cross_segment_feet) ? rStat.cross_segment_feet.map(idx) : [],
          rangedFeet: Array.isArray(rStat?.ranged_feet) ? rStat.ranged_feet.map(idx) : []
        };
      });
    } else {
      stations = stopMarkers
        .map((m, i) => {
          const displayIndex = m.stop_index != null ? Number(m.stop_index) : (m.wave != null ? Number(m.wave) : i + 1);
          const rStat = reportStations.find(rs => rs.wave === displayIndex || idx(rs.cell) === idx(m.cell)) || null;
          return {
            zeroIndex: displayIndex - 1,
            displayIndex,
            id: m.id || ('station-' + displayIndex),
            name: m.label || ('第 ' + displayIndex + ' 站'),
            label: m.label || ('第 ' + displayIndex + ' 站'),
            cell: idx(m.cell),
            wave: m.wave ?? displayIndex,
            distancePx: null,
            progress: null,
            waitTicks: null,
            nearFeet: Array.isArray(rStat?.near_feet) ? rStat.near_feet.map(idx) : (Array.isArray(m.pre_deploy) ? m.pre_deploy.map(idx) : []),
            segmentFeet: Array.isArray(rStat?.segment_feet) ? rStat.segment_feet.map(idx) : [],
            crossSegmentFeet: Array.isArray(rStat?.cross_segment_feet) ? rStat.cross_segment_feet.map(idx) : [],
            rangedFeet: Array.isArray(rStat?.ranged_feet) ? rStat.ranged_feet.map(idx) : []
          };
        })
        .sort((a, b) => a.displayIndex - b.displayIndex);
    }

    // Normalize ambushes from sp.ambushes (real) OR ambushMarkers (mock)
    let ambushes = [];
    if (Array.isArray(sp.ambushes) && sp.ambushes.length) {
      ambushes = sp.ambushes.map((a, i) => {
        const mk = ambushMarkers.find(m => m.wave === a.wave && idx(m.cell) === idx(a.cell)) || ambushMarkers[i] || null;
        return {
          id: mk?.id || `ambush-${a.wave ?? i}-${a.source_index ?? i}`,
          wave: a.wave ?? mk?.wave ?? null,
          stopDisplayIndex: a.wave ?? mk?.stop_index ?? null,
          cell: idx(a.cell),
          atTick: a.at_tick ?? null,
          warningTick: a.warning_tick ?? null,
          distancePx: a.distance_px ?? null,
          progress: a.progress ?? mk?.progress ?? null,
          enemy: a.enemy || null,
          enemyLabel: ENEMY_DISPLAY_NAMES[a.enemy] || a.enemy || '',
          lane: a.lane ?? 0,
          label: mk?.label || `W${a.wave ?? '?'} 伏击`
        };
      });
    } else {
      ambushes = ambushMarkers.map((m, i) => ({
        id: m.id || ('ambush-' + i),
        wave: m.wave ?? null,
        stopDisplayIndex: m.stop_index ?? m.wave ?? null,
        cell: idx(m.cell),
        atTick: null,
        warningTick: null,
        distancePx: null,
        progress: m.progress ?? null,
        enemy: null,
        enemyLabel: '',
        lane: m.lane ?? 0,
        label: m.label || `W${m.wave ?? '?'} 伏击`
      }));
    }

    const paths = rawPaths.map((p, i) => {
      const isBypass = p.id === 'warehouse-bypass' || p.type === 'bypass' || (p.lane != null && sp.lane != null && Number(p.lane) !== Number(sp.lane));
      return {
        id: p.id || (isBypass ? 'warehouse-bypass' : 'escort-route'),
        type: isBypass ? 'warehouse_bypass' : 'escort_route',
        isBypass,
        lane: p.lane != null ? Number(p.lane) : i,
        label: isBypass ? '仓库旁袭路' : '菜车护送主路',
        worldPoints: resolvePathWorldPoints(p, c),
        cells: Array.isArray(p.cells) ? p.cells.map(idx) : resolvePathCoords(p, c).map(idx)
      };
    });

    const summary = sp.summary || (
      `共 ${stations.length} 站护送 · 菜车 ${sp.cart_hp ?? '未测'} 血 · 速 ${sp.speed ?? '未测'}px/s · ${ambushes.length} 处伏击点` +
      (sp.cart_start != null ? ` · 发车格 ${sp.cart_start}` : '')
    );

    return {
      ...base,
      summary,
      cartHp: sp.cart_hp ?? null,
      homeHp: sp.home_hp ?? null,
      cartStart: sp.cart_start != null ? idx(sp.cart_start) : null,
      speed: sp.speed ?? null,
      escortLane: sp.lane ?? 0,
      stations,
      ambushes,
      homeMarker: homeMarker ? { ...homeMarker, cell: idx(homeMarker.cell) } : null,
      paths
    };
  }

  // ---------- Q08 Boss Siege ----------
  if (sp.kind === 'boss') {
    const entryMarkers = rawMarkers.filter(m => ['boss_entry', 'boss_spawn', 'danger_mouth'].includes(m.type));
    const cleanupMarkers = rawMarkers.filter(m => ['boss_cleanup', 'cleanup_spawn'].includes(m.type));
    const phaseMarkers = rawMarkers.filter(m => m.type === 'boss_phase');
    const torchMarkers = rawMarkers.filter(m => m.type === 'torch_zone');

    const cleanupSet = new Set();
    if (sp.cleanup_wave != null) cleanupSet.add(Number(sp.cleanup_wave));
    if (Array.isArray(sp.cleanup_waves)) sp.cleanup_waves.forEach(w => cleanupSet.add(Number(w)));
    for (const m of cleanupMarkers) if (m.wave != null) cleanupSet.add(Number(m.wave));
    for (const ev of rawEvents) {
      if (['cleanup_wave', 'cleanup'].includes(ev.type || ev.kind) && ev.wave != null) cleanupSet.add(Number(ev.wave));
    }
    const cleanupWaves = [...cleanupSet].filter(Number.isFinite).sort((a, b) => a - b);

    const bossObj = sp.boss && typeof sp.boss === 'object' ? sp.boss : null;
    const bossId = bossObj?.id || null;
    const bossHp = bossObj?.hp ?? null;
    const bossName = sp.boss_name
      || (bossId && BOSS_DISPLAY_NAMES[bossId])
      || (entryMarkers[0]?.label ? entryMarkers[0].label.replace(/^第\d+波\s*/, '') : null)
      || bossId
      || '首领';
    const bossWave = sp.boss_wave ?? entryMarkers[0]?.wave ?? rawEvents.find(e => e.type === 'boss_entry')?.wave ?? null;
    const bossLane = sp.boss_lane ?? entryMarkers[0]?.lane ?? 0;

    const paths = rawPaths.map((p, i) => {
      const isBossPath = p.type === 'boss_path' || p.id === 'boss-lane-0' || (p.lane != null && Number(p.lane) === Number(bossLane) && p.type !== 'support_path');
      return {
        id: p.id || ('boss-path-' + i),
        type: isBossPath ? 'boss_path' : 'support_path',
        isBossPath,
        lane: p.lane != null ? Number(p.lane) : i,
        label: p.label || (isBossPath ? '首领主路' : '伴随支路'),
        worldPoints: resolvePathWorldPoints(p, c),
        cells: Array.isArray(p.cells) ? p.cells.map(idx) : resolvePathCoords(p, c).map(idx)
      };
    });

    const summary = sp.summary || (
      `首领「${bossName}」${bossHp != null ? '(' + bossHp + 'HP)' : ''} W${bossWave ?? '?'} 入场（路${Number(bossLane) + 1}）` +
      ` · 后续清尾：${cleanupWaves.length ? cleanupWaves.map(w => 'W' + w).join('/') : '无'}` +
      (sp.tactic ? ` · 战术：${sp.tactic}` : '')
    );

    return {
      ...base,
      summary,
      bossId,
      bossName,
      bossHp,
      bossWave,
      bossLane,
      cleanupWaves,
      enemy: sp.enemy || null,
      tactic: sp.tactic || null,
      rules: Array.isArray(sp.rules) ? sp.rules : [],
      sharedTailSteps: sp.shared_tail_steps ?? null,
      sharedTailFraction: sp.shared_tail_fraction ?? null,
      entryMarkers: entryMarkers.map(m => ({ ...m, cell: idx(m.cell) })),
      cleanupMarkers: cleanupMarkers.map(m => ({ ...m, cell: idx(m.cell) })),
      phaseMarkers: phaseMarkers.map(m => ({ ...m, cell: idx(m.cell) })),
      torchMarkers: torchMarkers.map(m => ({ ...m, cell: idx(m.cell) })),
      paths
    };
  }

  return { ...base, summary: sp.summary || sp.kind, paths: rawPaths.map((p, i) => ({ id: p.id || 'sp-' + i, worldPoints: resolvePathWorldPoints(p, c) })) };
}


/* ===== MODULE: 02c_design_catalogs.js ===== */
/* Auto-generated read-only catalog from production_roads_input.json (60 roads) & production_scene_clusters_input.json (48 clusters) */
const M45_DESIGN_CATALOGS = {"schema":"m45-design-catalogs-readonly/1.0","source_files":{"roads":"design/garden-guard/m45-gemini/production_roads_input.json","clusters":"design/garden-guard/m45-gemini/production_scene_clusters_input.json"},"roads_summary":{"total_production_candidates":60,"unique_prototypes_covered":40,"strict_m45_home_ok_count":60,"unique_fingerprints":60,"strict_home_revisions_count":3,"top20_priority_picks_count":20,"godot_live_battle_verified_count":0},"clusters_summary":{"regions":6,"total_clusters":48,"clusters_per_region":{"spring":8,"summer":8,"autumn":8,"forest":8,"snow":8,"ancient":8},"clusters_with_legal_substitutes":48,"scale_locked_clusters":48},"roads":[{"id":"M3A-G-BASE","prototype_id":"M3A-G","name":"大笑一场（原型）","category":"celestial","tier":"fun","paths":[[[1,2],[1,4],[3,4],[3,5],[5,5],[5,6],[9,6],[9,5],[11,5],[11,4],[13,4],[13,2]]],"entrances":[{"lane":0,"cell":31,"xy":[1,2],"dir":"south","loc":"interior"}],"terminal":43,"home":{"cell":28,"facing":"south","spur":false},"suitable_regions":["spring","summer","autumn"],"family":"SIM-ARC-SMILE","fingerprint":"09153932aa5165cbbd964c0c0d5b5730ef745bf8af901c3359280a9bfaa2c20f","repetition_weight":0.9,"blind_tier":"A_runner_up","top20_rank":null,"metrics":{"lengths":[20]},"known_risks":["内部起终点靠边较近，需确认仓体朝向不遮挡末段"]},{"id":"M3A-H-BASE","prototype_id":"M3A-H","name":"猫猫探头（原型）","category":"animal","tier":"fun","paths":[[[6,2],[5,2],[5,1],[4,1],[4,0],[3,0],[3,2],[2,2],[2,5],[3,5],[3,6],[5,6],[5,7],[9,7],[9,6],[11,6],[11,5],[12,5],[12,2],[11,2],[11,0],[10,0],[10,1],[9,1],[9,2],[8,2]]],"entrances":[{"lane":0,"cell":36,"xy":[6,2],"dir":"west","loc":"interior"}],"terminal":38,"home":{"cell":37,"facing":"east","spur":false},"suitable_regions":["spring","autumn","snow"],"family":"SIM-ANIMAL-HEAD","fingerprint":"6e3c2e968fdd1fea252e9c3c94c53bb850559319ac43d8e6da65b74168aeeca3","repetition_weight":0.95,"blind_tier":"S_top20","top20_rank":3,"metrics":{"lengths":[36]},"known_risks":["入口与终点在额头相隔仅 2 格，需醒目入口牌防止误读；首段直道仅 1 步","几何提醒：lane0_short_runway_1"]},{"id":"M3A-I-REV","prototype_id":"M3A-I","name":"垂耳小狗（严格仓位修订版）","category":"animal","tier":"fun","paths":[[[6,1],[3,1],[3,2],[1,2],[1,5],[3,5],[3,3],[4,3],[4,7],[7,7]],[[8,1],[11,1],[11,2],[13,2],[13,5],[11,5],[11,3],[10,3],[10,7],[7,7]]],"entrances":[{"lane":0,"cell":21,"xy":[6,1],"dir":"west","loc":"interior"},{"lane":1,"cell":23,"xy":[8,1],"dir":"east","loc":"interior"}],"terminal":112,"home":{"cell":97,"facing":"south","spur":true},"suitable_regions":["spring","summer","autumn"],"family":"SIM-ANIMAL-HEAD","fingerprint":"83438eceb01f13e9dcecdcc3c38035b9d1b84ddd4fbf5a1eeecf923d5ada166f","repetition_weight":0.9,"blind_tier":"S_top20","top20_rank":4,"metrics":{"lengths":[21,21]},"known_risks":["几何提醒：strict_home:HOME_NO_CLEAR_APPROACH","已由 M3A-I-BASE 修订并通过 strict choose_home（仍须 DOT Godot 实机验证）"]},{"id":"M3A-P-REV","prototype_id":"M3A-P","name":"王冠之巅（严格仓位修订版）","category":"curio","tier":"curio","paths":[[[6,7],[2,7],[2,5],[1,5],[1,1],[2,1],[2,2],[3,2],[3,3],[5,3],[5,0],[7,0]],[[8,7],[12,7],[12,5],[13,5],[13,1],[12,1],[12,2],[11,2],[11,3],[9,3],[9,0],[7,0]]],"entrances":[{"lane":0,"cell":111,"xy":[6,7],"dir":"west","loc":"border"},{"lane":1,"cell":113,"xy":[8,7],"dir":"east","loc":"border"}],"terminal":7,"home":{"cell":22,"facing":"north","spur":true},"suitable_regions":["autumn","snow","ancient"],"family":"SIM-SYMM-CROWN","fingerprint":"f6aa76cae40412c22ab418029c135eeb68a1f9c615e33895e4493c32cd197b8f","repetition_weight":0.75,"blind_tier":"A_runner_up","top20_rank":null,"metrics":{"lengths":[22,22]},"known_risks":["几何提醒：strict_home:HOME_NO_CLEAR_APPROACH","已由 M3A-P-BASE 修订并通过 strict choose_home（仍须 DOT Godot 实机验证）"]},{"id":"M3A-Q-BASE","prototype_id":"M3A-Q","name":"古堡攻防（原型）","category":"curio","tier":"curio","paths":[[[6,7],[1,7],[1,1],[3,1],[3,3],[5,3],[5,0],[9,0],[9,3],[11,3],[11,1],[13,1],[13,7],[8,7],[8,5],[6,5]]],"entrances":[{"lane":0,"cell":111,"xy":[6,7],"dir":"west","loc":"border"}],"terminal":81,"home":{"cell":80,"facing":"east","spur":false},"suitable_regions":["ancient","forest","snow"],"family":"SIM-ARCHITECTURE","fingerprint":"fb6f4196e87a1e9646a318852ee1f5b67bc8e1716dc6fb79c6dac3fdad53b5c0","repetition_weight":0.9,"blind_tier":"S_top20","top20_rank":8,"metrics":{"lengths":[48]},"known_risks":["49 格占路偏高，景群预算需控制在紧凑型以免挤占城内防区"]},{"id":"M3A-R-BASE","prototype_id":"M3A-R","name":"黄金钥匙（原型）","category":"curio","tier":"curio","paths":[[[6,4],[6,6],[2,6],[2,5],[1,5],[1,2],[2,2],[2,1],[6,1],[6,2],[14,2],[14,6],[12,6],[12,4],[10,4],[10,5],[8,5],[8,4]]],"entrances":[{"lane":0,"cell":66,"xy":[6,4],"dir":"south","loc":"interior"}],"terminal":68,"home":{"cell":53,"facing":"south","spur":false},"suitable_regions":["ancient","autumn","forest"],"family":"SIM-CURIO-TOOL","fingerprint":"d536d829077de2c08176f54434097693c3e74f527cfb07a1e666bbe20ee85b59","repetition_weight":0.95,"blind_tier":"S_top20","top20_rank":6,"metrics":{"lengths":[40]},"known_risks":["齿槽处近路相贴较密，需用清晰的箭头指示方向避免误看成捷径"]},{"id":"M3A-S-BASE","prototype_id":"M3A-S","name":"鲸鱼喷水（原型）","category":"animal","tier":"fun","paths":[[[10,1],[6,1],[6,2],[4,2],[4,3],[3,3],[3,2],[1,2],[1,4],[2,4],[2,5],[1,5],[1,7],[3,7],[3,6],[4,6],[4,5],[5,5],[5,6],[7,6],[7,7],[12,7],[12,6],[14,6],[14,3],[13,3],[13,2],[12,2],[12,1]]],"entrances":[{"lane":0,"cell":25,"xy":[10,1],"dir":"west","loc":"interior"}],"terminal":27,"home":{"cell":12,"facing":"south","spur":false},"suitable_regions":["summer","spring","snow"],"family":"SIM-SIDE-CREATURE","fingerprint":"2c9f5f1cfe89efc93be275ed8c026e390132686348b666b7ce025ece8b7b1d9f","repetition_weight":0.85,"blind_tier":"A_runner_up","top20_rank":null,"metrics":{"lengths":[44]},"known_risks":["尾鳍折返紧凑，需清晰路线箭头区分上下尾叶"]},{"id":"M3A-T-BASE","prototype_id":"M3A-T","name":"兔耳巡游（原型）","category":"animal","tier":"fun","paths":[[[6,3],[6,0],[4,0],[4,3],[3,3],[3,4],[2,4],[2,6],[4,6],[4,7],[7,7]],[[8,3],[8,0],[10,0],[10,3],[11,3],[11,4],[12,4],[12,6],[10,6],[10,7],[7,7]]],"entrances":[{"lane":0,"cell":51,"xy":[6,3],"dir":"north","loc":"interior"},{"lane":1,"cell":53,"xy":[8,3],"dir":"north","loc":"interior"}],"terminal":112,"home":{"cell":97,"facing":"south","spur":true},"suitable_regions":["spring","summer","autumn","snow"],"family":"SIM-ANIMAL-HEAD","fingerprint":"0a9e26350414e2160840e91b3377bfc0a555068f326f23a492cf13c4836bba5a","repetition_weight":1,"blind_tier":"S_top20","top20_rank":1,"metrics":{"lengths":[19,19]},"known_risks":["双内部出生口位于额头 (6,3)/(8,3)，需保留明显内部出怪口标记"]},{"id":"M3A-U-BASE","prototype_id":"M3A-U","name":"怦然心动（原型）","category":"celestial","tier":"fun","paths":[[[6,7],[6,6],[4,6],[4,5],[3,5],[3,4],[2,4],[2,3],[1,3],[1,1],[2,1],[2,0],[5,0],[5,1],[6,1],[6,2],[7,2]],[[8,7],[8,6],[10,6],[10,5],[11,5],[11,4],[12,4],[12,3],[13,3],[13,1],[12,1],[12,0],[9,0],[9,1],[8,1],[8,2],[7,2]]],"entrances":[{"lane":0,"cell":111,"xy":[6,7],"dir":"north","loc":"border"},{"lane":1,"cell":113,"xy":[8,7],"dir":"north","loc":"border"}],"terminal":37,"home":{"cell":52,"facing":"north","spur":true},"suitable_regions":["spring","autumn","snow"],"family":"SIM-HEART-BADGE","fingerprint":"ffbdb931aa504345973a19c984d29746885fe9fae86e51fca2bfca263862efcb","repetition_weight":0.9,"blind_tier":"S_top20","top20_rank":5,"metrics":{"lengths":[20,20]},"known_risks":["首段直道 1 步，且终点位于凹口 (7,2) 内侧，需确保 (7,3) 仓体留空","几何提醒：lane0_short_runway_1","几何提醒：lane1_short_runway_1"]},{"id":"M3A-V-BASE","prototype_id":"M3A-V","name":"螃蟹横着走（原型）","category":"animal","tier":"fun","paths":[[[4,0],[4,2],[2,2],[2,0],[0,0],[0,3],[1,3],[1,4],[3,4],[3,6],[5,6],[5,7],[7,7]],[[10,0],[10,2],[12,2],[12,0],[14,0],[14,3],[13,3],[13,4],[11,4],[11,6],[9,6],[9,7],[7,7]]],"entrances":[{"lane":0,"cell":4,"xy":[4,0],"dir":"south","loc":"border"},{"lane":1,"cell":10,"xy":[10,0],"dir":"south","loc":"border"}],"terminal":112,"home":{"cell":97,"facing":"south","spur":true},"suitable_regions":["summer","spring"],"family":"SIM-DOUBLE-CLAW","fingerprint":"62a27a3c8389f5dbc77ca9100b145c2e694241de075b109fc704c19624210501","repetition_weight":0.85,"blind_tier":"S_top20","top20_rank":9,"metrics":{"lengths":[22,22]},"known_risks":["蟹钳贴近顶边，上方边景装饰需退让"]},{"id":"M3A-W-BASE","prototype_id":"M3A-W","name":"蝴蝶扇翅（原型）","category":"animal","tier":"fun","paths":[[[6,2],[5,2],[5,1],[3,1],[3,0],[1,0],[1,3],[3,3],[3,4],[2,4],[2,7],[5,7],[5,6],[6,6],[6,4],[7,4]],[[8,2],[9,2],[9,1],[11,1],[11,0],[13,0],[13,3],[11,3],[11,4],[12,4],[12,7],[9,7],[9,6],[8,6],[8,4],[7,4]]],"entrances":[{"lane":0,"cell":36,"xy":[6,2],"dir":"west","loc":"interior"},{"lane":1,"cell":38,"xy":[8,2],"dir":"east","loc":"interior"}],"terminal":67,"home":{"cell":52,"facing":"south","spur":true},"suitable_regions":["spring","forest","summer"],"family":"SIM-DOUBLE-WING","fingerprint":"cbb959e43c5beb4329bd26bcc049416fd8c2c712cea09bfab26e3161e020dac4","repetition_weight":0.85,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[25,25]},"known_risks":["51 格占路偏高且首段 1 步，景群需保持轻盈留白","几何提醒：lane0_short_runway_1","几何提醒：lane1_short_runway_1"]},{"id":"M3A-X-BASE","prototype_id":"M3A-X","name":"幽灵夜游（原型）","category":"celestial","tier":"fun","paths":[[[6,6],[6,7],[4,7],[4,5],[2,5],[2,7],[1,7],[1,3],[2,3],[2,2],[3,2],[3,1],[5,1],[5,0],[9,0],[9,1],[11,1],[11,2],[12,2],[12,3],[13,3],[13,7],[12,7],[12,5],[10,5],[10,7],[8,7],[8,6]]],"entrances":[{"lane":0,"cell":96,"xy":[6,6],"dir":"south","loc":"interior"}],"terminal":98,"home":{"cell":83,"facing":"south","spur":false},"suitable_regions":["forest","ancient"],"family":"SIM-GHOST-HOOD","fingerprint":"8a97a7a658dfd6f814b156bfb035ee03b203a8c35d22db9c1f9dc9a4f1b6f615","repetition_weight":0.85,"blind_tier":"S_top20","top20_rank":11,"metrics":{"lengths":[46]},"known_risks":["底部波浪相邻路较近，须防视觉误读为横穿捷径","几何提醒：lane0_short_runway_1"]},{"id":"M3B-Z01-BASE","prototype_id":"M3B-Z01","name":"小熊圆耳（原型）","category":"animal","tier":"fun","paths":[[[6,2],[5,2],[5,1],[4,1],[4,0],[2,0],[2,2],[3,2],[3,3],[2,3],[2,5],[3,5],[3,6],[5,6],[5,7],[7,7]],[[8,2],[9,2],[9,1],[10,1],[10,0],[12,0],[12,2],[11,2],[11,3],[12,3],[12,5],[11,5],[11,6],[9,6],[9,7],[7,7]]],"entrances":[{"lane":0,"cell":36,"xy":[6,2],"dir":"west","loc":"interior"},{"lane":1,"cell":38,"xy":[8,2],"dir":"east","loc":"interior"}],"terminal":112,"home":{"cell":97,"facing":"south","spur":true},"suitable_regions":["autumn","snow","forest"],"family":"SIM-ANIMAL-HEAD","fingerprint":"80f40ac0b3ea7916d9e0207b890cd32af920fa280517a463f08a301e9167af06","repetition_weight":0.65,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[20,20]},"known_risks":["与猫猫探头、兔耳巡游同属对称兽首族，章节中不宜紧邻出现；首段 1 步","几何提醒：lane0_short_runway_1","几何提醒：lane1_short_runway_1"]},{"id":"M3B-Z02-BASE","prototype_id":"M3B-Z02","name":"小鹿双角（原型）","category":"animal","tier":"fun","paths":[[[4,0],[4,2],[2,2],[2,1],[1,1],[1,3],[4,3],[4,4],[3,4],[3,6],[5,6],[5,7],[7,7]],[[10,0],[10,2],[12,2],[12,1],[13,1],[13,3],[10,3],[10,4],[11,4],[11,6],[9,6],[9,7],[7,7]]],"entrances":[{"lane":0,"cell":4,"xy":[4,0],"dir":"south","loc":"border"},{"lane":1,"cell":10,"xy":[10,0],"dir":"south","loc":"border"}],"terminal":112,"home":{"cell":97,"facing":"south","spur":true},"suitable_regions":["forest","snow","autumn"],"family":"SIM-ANIMAL-HEAD","fingerprint":"0a5ed029ad10c400304f26a4b19bd7fee00542e3c7e7a9ff48914104ebaf6400","repetition_weight":0.8,"blind_tier":"A_runner_up","top20_rank":null,"metrics":{"lengths":[20,20]},"known_risks":["鹿角外缘靠近顶角，边景树冠需避让出生口"]},{"id":"M3B-Z05-BASE","prototype_id":"M3B-Z05","name":"带翼奖杯（原型）","category":"curio","tier":"curio","paths":[[[6,7],[4,7],[4,6],[6,6],[6,4],[4,4],[4,3],[2,3],[2,1],[4,1],[4,0],[7,0]],[[8,7],[10,7],[10,6],[8,6],[8,4],[10,4],[10,3],[12,3],[12,1],[10,1],[10,0],[7,0]]],"entrances":[{"lane":0,"cell":111,"xy":[6,7],"dir":"west","loc":"border"},{"lane":1,"cell":113,"xy":[8,7],"dir":"east","loc":"border"}],"terminal":7,"home":{"cell":22,"facing":"north","spur":true},"suitable_regions":["autumn","spring","ancient"],"family":"SIM-VESSEL-SYMM","fingerprint":"039b985aea7fbcefb9526ef821459639cc295a25f71ae4b4dcef01fbd6d80390","repetition_weight":0.8,"blind_tier":"A_runner_up","top20_rank":null,"metrics":{"lengths":[20,20]},"known_risks":["双路底部入口仅隔 2 格，需清晰方向箭头"]},{"id":"M3B-Z06-BASE","prototype_id":"M3B-Z06","name":"小火车头（原型）","category":"curio","tier":"curio","paths":[[[1,2],[4,2],[4,0],[6,0],[6,2],[8,2],[8,0],[12,0],[12,2],[13,2],[13,5],[14,5],[14,6],[12,6],[12,7],[10,7],[10,6],[6,6],[6,7],[4,7],[4,6],[1,6],[1,4],[3,4]]],"entrances":[{"lane":0,"cell":31,"xy":[1,2],"dir":"east","loc":"interior"}],"terminal":63,"home":{"cell":64,"facing":"west","spur":false},"suitable_regions":["autumn","snow","spring"],"family":"SIM-VEHICLE","fingerprint":"42fd48030364b89eb7c983c49e5978c442f912afb6621c8aab7e44c29026dff0","repetition_weight":0.9,"blind_tier":"S_top20","top20_rank":14,"metrics":{"lengths":[46]},"known_risks":["终点回折入车身内部 (3,4)，需保证 (4,4) 仓体周围视野清晰"]},{"id":"M3B-Z07-BASE","prototype_id":"M3B-Z07","name":"糖果蝴蝶结（原型）","category":"curio","tier":"curio","paths":[[[6,2],[4,2],[4,3],[3,3],[3,1],[1,1],[1,6],[3,6],[3,4],[4,4],[4,5],[6,5],[6,4],[7,4]],[[8,2],[10,2],[10,3],[11,3],[11,1],[13,1],[13,6],[11,6],[11,4],[10,4],[10,5],[8,5],[8,4],[7,4]]],"entrances":[{"lane":0,"cell":36,"xy":[6,2],"dir":"west","loc":"interior"},{"lane":1,"cell":38,"xy":[8,2],"dir":"east","loc":"interior"}],"terminal":67,"home":{"cell":52,"facing":"south","spur":true},"suitable_regions":["spring","snow","autumn"],"family":"SIM-DOUBLE-WING","fingerprint":"009151938b0103eacb8ee1f417d3fba54f469b47bfc7cad8857b8d1bc9ba1093","repetition_weight":0.85,"blind_tier":"S_top20","top20_rank":15,"metrics":{"lengths":[23,23]},"known_risks":["与蝴蝶扇翅同属双翼收腰族，出现权重适度错开"]},{"id":"M3B-Z08-BASE","prototype_id":"M3B-Z08","name":"双帆船（原型）","category":"curio","tier":"curio","paths":[[[6,0],[6,1],[5,1],[5,2],[4,2],[4,3],[3,3],[3,4],[6,4],[6,5],[1,5],[1,6],[3,6],[3,7],[7,7]],[[8,0],[8,1],[9,1],[9,2],[10,2],[10,3],[11,3],[11,4],[8,4],[8,5],[13,5],[13,6],[11,6],[11,7],[7,7]]],"entrances":[{"lane":0,"cell":6,"xy":[6,0],"dir":"south","loc":"border"},{"lane":1,"cell":8,"xy":[8,0],"dir":"south","loc":"border"}],"terminal":112,"home":{"cell":97,"facing":"south","spur":true},"suitable_regions":["summer","spring"],"family":"SIM-VEHICLE","fingerprint":"2c5a2e3e19f17c4477019e30dc34e9f7740ba70a4001e68a3df75ed0b954817d","repetition_weight":0.8,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[24,24]},"known_risks":["帆面多处 1 格锯齿转折，首段直道仅 1 步","几何提醒：lane0_short_runway_1","几何提醒：lane1_short_runway_1"]},{"id":"M3B-Z09-BASE","prototype_id":"M3B-Z09","name":"双层蛋糕（原型）","category":"festive","tier":"fun","paths":[[[6,0],[6,2],[4,2],[4,4],[2,4],[2,6],[1,6],[1,7],[7,7]],[[8,0],[8,2],[10,2],[10,4],[12,4],[12,6],[13,6],[13,7],[7,7]]],"entrances":[{"lane":0,"cell":6,"xy":[6,0],"dir":"south","loc":"border"},{"lane":1,"cell":8,"xy":[8,0],"dir":"south","loc":"border"}],"terminal":112,"home":{"cell":97,"facing":"south","spur":true},"suitable_regions":["spring","autumn","snow"],"family":"SIM-TIERED-PYRAMID","fingerprint":"d2f4df8d831e290a067a7840dc5c08fcf39cb92f8c8480a207da5bc6e3a91780","repetition_weight":0.85,"blind_tier":"A_runner_up","top20_rank":null,"metrics":{"lengths":[18,18]},"known_risks":["双路各 18 步属中短程，高移速波次需注意顶层抢攻"]},{"id":"M3B-Z12-BASE","prototype_id":"M3B-Z12","name":"圣诞松树（原型）","category":"festive","tier":"fun","paths":[[[6,0],[6,1],[4,1],[4,2],[5,2],[5,3],[2,3],[2,4],[4,4],[4,5],[1,5],[1,6],[5,6],[5,7],[7,7]],[[8,0],[8,1],[10,1],[10,2],[9,2],[9,3],[12,3],[12,4],[10,4],[10,5],[13,5],[13,6],[9,6],[9,7],[7,7]]],"entrances":[{"lane":0,"cell":6,"xy":[6,0],"dir":"south","loc":"border"},{"lane":1,"cell":8,"xy":[8,0],"dir":"south","loc":"border"}],"terminal":112,"home":{"cell":97,"facing":"south","spur":true},"suitable_regions":["snow","forest"],"family":"SIM-TIERED-TREE","fingerprint":"bd5c063a7710c840f377eedf94ea3923eaeb42b17b1a1c35e8ddb56b18908b2f","repetition_weight":0.95,"blind_tier":"S_top20","top20_rank":12,"metrics":{"lengths":[24,24]},"known_risks":["三层折角较多，需清晰流向箭头；原 Z12 顶点版本因仓位受限已重构为顶进底出","几何提醒：lane0_short_runway_1","几何提醒：lane1_short_runway_1"]},{"id":"M3B-Z13-BASE","prototype_id":"M3B-Z13","name":"森林蘑菇（原型）","category":"harvest","tier":"fun","paths":[[[6,7],[4,7],[4,4],[1,4],[1,3],[2,3],[2,2],[3,2],[3,1],[5,1],[5,0],[7,0]],[[8,7],[10,7],[10,4],[13,4],[13,3],[12,3],[12,2],[11,2],[11,1],[9,1],[9,0],[7,0]]],"entrances":[{"lane":0,"cell":111,"xy":[6,7],"dir":"west","loc":"border"},{"lane":1,"cell":113,"xy":[8,7],"dir":"east","loc":"border"}],"terminal":7,"home":{"cell":22,"facing":"north","spur":true},"suitable_regions":["forest","spring","ancient"],"family":"SIM-MUSHROOM","fingerprint":"7735f9e4dc39bfb1659b31407d207d3d29fe63c29927d20d8f4f8f6e9abbc941","repetition_weight":0.9,"blind_tier":"S_top20","top20_rank":13,"metrics":{"lengths":[18,18]},"known_risks":["终点在伞顶 (7,0)，仓体预留于伞内 (7,1)，四周伞腔留白充足"]},{"id":"M3B-Z15-BASE","prototype_id":"M3B-Z15","name":"招财元宝（原型）","category":"curio","tier":"curio","paths":[[[6,1],[4,1],[4,3],[2,3],[2,2],[0,2],[0,4],[1,4],[1,5],[2,5],[2,6],[4,6],[4,7],[7,7]],[[8,1],[10,1],[10,3],[12,3],[12,2],[14,2],[14,4],[13,4],[13,5],[12,5],[12,6],[10,6],[10,7],[7,7]]],"entrances":[{"lane":0,"cell":21,"xy":[6,1],"dir":"west","loc":"interior"},{"lane":1,"cell":23,"xy":[8,1],"dir":"east","loc":"interior"}],"terminal":112,"home":{"cell":97,"facing":"south","spur":true},"suitable_regions":["autumn","snow","spring"],"family":"SIM-VESSEL-SYMM","fingerprint":"63509104d9c9291d7a7fe8d2478ffb80a5343d86cde848657d5a9ceb4c852734","repetition_weight":0.75,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[21,21]},"known_risks":["元宝耳贴近左右边界 x=0/14，入口预警位置需避开边界装饰"]},{"id":"M3B-Z19-BASE","prototype_id":"M3B-Z19","name":"丰收大南瓜（原型）","category":"harvest","tier":"fun","paths":[[[6,0],[6,2],[4,2],[4,1],[3,1],[3,2],[2,2],[2,3],[1,3],[1,5],[2,5],[2,6],[4,6],[4,7],[7,7]],[[8,0],[8,2],[10,2],[10,1],[11,1],[11,2],[12,2],[12,3],[13,3],[13,5],[12,5],[12,6],[10,6],[10,7],[7,7]]],"entrances":[{"lane":0,"cell":6,"xy":[6,0],"dir":"south","loc":"border"},{"lane":1,"cell":8,"xy":[8,0],"dir":"south","loc":"border"}],"terminal":112,"home":{"cell":97,"facing":"south","spur":true},"suitable_regions":["autumn","spring"],"family":"SIM-ROUND-FRUIT","fingerprint":"ddfbd489f6eaf313112eace581a0f5fbbf6ee3682c658c6c8a8dbed2eb378a24","repetition_weight":0.9,"blind_tier":"A_runner_up","top20_rank":null,"metrics":{"lengths":[20,20]},"known_risks":["底部仓位 (7,6) 贴近下沿双路，需保持 (6,5)/(8,5) 视野干净"]},{"id":"FC-01-BASE","prototype_id":"FC-01","name":"田园大萝卜（原型）","category":"harvest","tier":"fun","paths":[[[0,0],[3,0],[3,2],[5,2],[5,1],[8,1],[8,2],[11,2],[11,3],[14,3],[14,4]],[[0,7],[3,7],[3,5],[5,5],[5,6],[8,6],[8,5],[11,5],[11,4],[14,4]]],"entrances":[{"lane":0,"cell":0,"xy":[0,0],"dir":"east","loc":"border"},{"lane":1,"cell":105,"xy":[0,7],"dir":"east","loc":"border"}],"terminal":74,"home":{"cell":89,"facing":"north","spur":true},"suitable_regions":["spring","autumn","summer"],"family":"SIM-TAPER-FRUIT","fingerprint":"b21f5184066255c300666992b51d6206499709a5bd648ef057abc352d37d43d5","repetition_weight":1,"blind_tier":"S_top20","top20_rank":2,"metrics":{"lengths":[20,19]},"known_risks":["末端 (14,4) 贴右边，仓体自动落位于萝卜尖内侧或南侧 (14,5)，需保留出仓视野"]},{"id":"FC-02-BASE","prototype_id":"FC-02","name":"机灵小狐狸（原型）","category":"animal","tier":"fun","paths":[[[5,1],[3,1],[3,0],[1,0],[1,4],[3,4],[3,5],[5,5],[5,7],[7,7]],[[9,1],[11,1],[11,0],[13,0],[13,4],[11,4],[11,5],[9,5],[9,7],[7,7]]],"entrances":[{"lane":0,"cell":20,"xy":[5,1],"dir":"west","loc":"interior"},{"lane":1,"cell":24,"xy":[9,1],"dir":"east","loc":"interior"}],"terminal":112,"home":{"cell":97,"facing":"south","spur":true},"suitable_regions":["autumn","forest","snow"],"family":"SIM-ANIMAL-HEAD","fingerprint":"5231df3a8cf8c33d6a985e2415571d51b2cca609c3ad11483221cff73e8f3474","repetition_weight":0.9,"blind_tier":"A_runner_up","top20_rank":null,"metrics":{"lengths":[18,18]},"known_risks":["双额头入口为内部出生口；下巴 (7,7) 窄吻需严格核验 (7,6) 仓位净空"]},{"id":"FC-03-BASE","prototype_id":"FC-03","name":"枝头小鸟（原型）","category":"animal","tier":"fun","paths":[[[0,2],[2,2],[2,4],[4,4],[4,1],[11,1],[11,2],[14,2],[14,3],[12,3],[12,5],[10,5],[10,6],[4,6],[4,5],[1,5],[1,7],[4,7]]],"entrances":[{"lane":0,"cell":30,"xy":[0,2],"dir":"east","loc":"border"}],"terminal":109,"home":{"cell":110,"facing":"west","spur":false},"suitable_regions":["spring","summer","autumn"],"family":"SIM-SIDE-CREATURE","fingerprint":"95118c20859151ab6b62c567ebdc8a474d14a553c62e86a171be15411d6db7f1","repetition_weight":0.9,"blind_tier":"A_runner_up","top20_rank":null,"metrics":{"lengths":[43]},"known_risks":["左侧尾羽与底爪间隔仅 1 格草地，需注意道路方向箭头可读性"]},{"id":"FC-04-BASE","prototype_id":"FC-04","name":"慢步蜗牛（原型）","category":"animal","tier":"fun","paths":[[[14,1],[12,1],[12,4],[10,4],[10,6],[13,6],[13,7],[1,7],[1,1],[9,1],[9,5],[3,5],[3,3],[7,3]]],"entrances":[{"lane":0,"cell":29,"xy":[14,1],"dir":"west","loc":"border"}],"terminal":52,"home":{"cell":53,"facing":"west","spur":false},"suitable_regions":["spring","summer","forest"],"family":"SIM-SPIRAL","fingerprint":"f7aa764ee58fa0676d6fe0c1d1fb2deb40c46ef1ddbdb41a5a88b2134cb3dd70","repetition_weight":0.95,"blind_tier":"S_top20","top20_rank":16,"metrics":{"lengths":[55]},"known_risks":["终点深藏螺心 (7,3)，须保留 (7,4) 或 (6,3) 仓体空间不被内圈封死"]},{"id":"FC-05-BASE","prototype_id":"FC-05","name":"溪间小鱼（原型）","category":"animal","tier":"fun","paths":[[[0,1],[2,1],[2,3],[4,3],[4,1],[6,1],[6,0],[10,0],[10,1],[12,1],[12,3],[14,3],[14,4]],[[0,7],[2,7],[2,5],[4,5],[4,6],[6,6],[6,7],[10,7],[10,6],[12,6],[12,4],[14,4]]],"entrances":[{"lane":0,"cell":15,"xy":[0,1],"dir":"east","loc":"border"},{"lane":1,"cell":105,"xy":[0,7],"dir":"east","loc":"border"}],"terminal":74,"home":{"cell":89,"facing":"north","spur":true},"suitable_regions":["summer","spring"],"family":"SIM-SIDE-CREATURE","fingerprint":"a38ef4436713841c13b775cf9e378cc0ebead86cf8eba7b3db9b98e50b0493e7","repetition_weight":0.95,"blind_tier":"S_top20","top20_rank":17,"metrics":{"lengths":[23,21]},"known_risks":["双路各约 23 步，鱼身内部大空地适合摆 4 格大宝物诱导先手破箱"]},{"id":"FC-06-BASE","prototype_id":"FC-06","name":"戏水小鸭（原型）","category":"animal","tier":"fun","paths":[[[14,2],[11,2],[11,0],[7,0],[7,3],[3,3],[3,2],[1,2],[1,5],[3,5],[3,7],[11,7],[11,5],[13,5],[13,4],[10,4]]],"entrances":[{"lane":0,"cell":44,"xy":[14,2],"dir":"west","loc":"border"}],"terminal":70,"home":{"cell":69,"facing":"east","spur":false},"suitable_regions":["summer","spring"],"family":"SIM-SIDE-CREATURE","fingerprint":"307f212447220f393f3dd92b3a46b70a0413f49f4b0ed6e9e3cabe31f3cbae75","repetition_weight":0.9,"blind_tier":"A_runner_up","top20_rank":null,"metrics":{"lengths":[42]},"known_risks":["终点 (10,4) 位于鸭胸内侧，仓体落位 (9,4) 需与右侧道路保持 1 格间距"]},{"id":"FC-07-BASE","prototype_id":"FC-07","name":"脆甜大苹果（原型）","category":"harvest","tier":"fun","paths":[[[9,0],[7,0],[7,2],[5,2],[5,1],[3,1],[3,2],[2,2],[2,5],[3,5],[3,6],[5,6],[5,7],[7,7],[7,6],[9,6],[9,7],[11,7],[11,6],[12,6],[12,2],[10,2],[10,1],[9,1]]],"entrances":[{"lane":0,"cell":9,"xy":[9,0],"dir":"west","loc":"border"}],"terminal":24,"home":{"cell":23,"facing":"east","spur":false},"suitable_regions":["autumn","spring"],"family":"SIM-ROUND-FRUIT","fingerprint":"0aaec2329f160d08f08f3a1545873a4216aa7e83d1adab62158190478e3021ff","repetition_weight":0.85,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[37]},"known_risks":["终点 (9,1) 靠近顶部果梗，仓体自动落位于 (9,2) 或 (8,1) 需确保路径清晰"]},{"id":"FC-08-BASE","prototype_id":"FC-08","name":"双枝樱桃（原型）","category":"harvest","tier":"fun","paths":[[[5,5],[5,7],[1,7],[1,4],[4,4],[4,2],[6,2],[6,1],[7,1]],[[9,5],[9,7],[13,7],[13,4],[10,4],[10,2],[8,2],[8,1],[7,1]]],"entrances":[{"lane":0,"cell":80,"xy":[5,5],"dir":"south","loc":"interior"},{"lane":1,"cell":84,"xy":[9,5],"dir":"south","loc":"interior"}],"terminal":22,"home":{"cell":7,"facing":"south","spur":true},"suitable_regions":["spring","summer","autumn"],"family":"SIM-TWIN-LOOP","fingerprint":"8ea7271f56f21573d900b20a3cb2b2c10065f949fa55b82df9d4827101beface","repetition_weight":0.9,"blind_tier":"S_top20","top20_rank":18,"metrics":{"lengths":[18,18]},"known_risks":["双出生口为果内侧内部入口 (5,5)/(9,5)，须配合醒目内部洞穴标记"]},{"id":"FC-09-BASE","prototype_id":"FC-09","name":"闪耀五角星（原型）","category":"celestial","tier":"fun","paths":[[[7,5],[5,5],[5,7],[2,7],[2,5],[3,5],[3,4],[1,4],[1,2],[5,2],[5,0],[7,0]],[[9,5],[9,7],[12,7],[12,5],[11,5],[11,4],[13,4],[13,2],[9,2],[9,0],[7,0]]],"entrances":[{"lane":0,"cell":82,"xy":[7,5],"dir":"west","loc":"interior"},{"lane":1,"cell":84,"xy":[9,5],"dir":"south","loc":"interior"}],"terminal":7,"home":{"cell":22,"facing":"north","spur":true},"suitable_regions":["snow","forest","ancient"],"family":"SIM-STAR-CRYSTAL","fingerprint":"83cb3276de3e2b6c660d1fc1f32cff39c5f743a91863fa5e382a5a2c4c935a9e","repetition_weight":0.95,"blind_tier":"A_runner_up","top20_rank":null,"metrics":{"lengths":[23,21]},"known_risks":["星顶终点 (7,0) 需将仓体落位于星心 (7,1)，且右侧入口起跑 2 步直道"]},{"id":"FC-10-BASE","prototype_id":"FC-10","name":"弯弯新月（原型）","category":"celestial","tier":"fun","paths":[[[11,0],[5,0],[5,1],[3,1],[3,2],[2,2],[2,5],[3,5],[3,6],[5,6],[5,7],[11,7],[11,6],[8,6],[8,5],[6,5],[6,2],[8,2],[8,1],[11,1]]],"entrances":[{"lane":0,"cell":11,"xy":[11,0],"dir":"west","loc":"border"}],"terminal":26,"home":{"cell":27,"facing":"west","spur":false},"suitable_regions":["forest","snow","ancient"],"family":"SIM-ARC-CRESCENT","fingerprint":"8ed3ddf9c68385bb67b43afb08b2d1d52589c7ae45a180fd08450aae9482fce4","repetition_weight":0.95,"blind_tier":"S_top20","top20_rank":19,"metrics":{"lengths":[41]},"known_risks":["终点 (11,1) 贴近起点 (11,0) 仅隔 1 格，需明显入口牌与仓体朝向区分"]},{"id":"FC-11-BASE","prototype_id":"FC-11","name":"暖阳小太阳（原型）","category":"celestial","tier":"fun","paths":[[[6,1],[6,0],[8,0],[8,1],[11,1],[11,3],[13,3],[13,5],[11,5],[11,6],[8,6],[8,7],[6,7],[6,6],[3,6],[3,5],[1,5],[1,3],[3,3],[3,1],[4,1]]],"entrances":[{"lane":0,"cell":21,"xy":[6,1],"dir":"north","loc":"interior"}],"terminal":19,"home":{"cell":20,"facing":"west","spur":false},"suitable_regions":["spring","summer","autumn"],"family":"SIM-STAR-CRYSTAL","fingerprint":"381a5fb0474e1ba646f9ecb7d6641c2f3832f528f4309dfe5a5896399bd7ff65","repetition_weight":0.8,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[36]},"known_risks":["终点 (5,3) 切入日核，仓体占据日核一侧，保留其余三侧强防位","几何提醒：lane0_short_runway_1"]},{"id":"FC-12-BASE","prototype_id":"FC-12","name":"清脆小铃铛（原型）","category":"curio","tier":"curio","paths":[[[6,0],[5,0],[5,1],[4,1],[4,3],[3,3],[3,5],[1,5],[1,6],[5,6],[5,7],[7,7]],[[8,0],[9,0],[9,1],[10,1],[10,3],[11,3],[11,5],[13,5],[13,6],[9,6],[9,7],[7,7]]],"entrances":[{"lane":0,"cell":6,"xy":[6,0],"dir":"west","loc":"border"},{"lane":1,"cell":8,"xy":[8,0],"dir":"east","loc":"border"}],"terminal":112,"home":{"cell":97,"facing":"south","spur":true},"suitable_regions":["snow","spring","autumn"],"family":"SIM-VESSEL-SYMM","fingerprint":"c2e47c7e9e1b4ee615c2a42b27c391cfec1f9eb3d21d2d4b9902a543af051d06","repetition_weight":0.9,"blind_tier":"A_runner_up","top20_rank":null,"metrics":{"lengths":[18,18]},"known_risks":["顶环入口间距较近，首段 1 步直道","几何提醒：lane0_short_runway_1","几何提醒：lane1_short_runway_1"]},{"id":"FC-13-BASE","prototype_id":"FC-13","name":"田园圆茶壶（原型）","category":"curio","tier":"curio","paths":[[[14,1],[12,1],[12,3],[10,3],[10,1],[8,1],[8,0],[6,0],[6,1],[4,1],[4,2],[1,2],[1,5],[4,5],[4,7],[10,7],[10,5],[12,5],[12,4]]],"entrances":[{"lane":0,"cell":29,"xy":[14,1],"dir":"west","loc":"border"}],"terminal":72,"home":{"cell":73,"facing":"west","spur":true},"suitable_regions":["spring","autumn","snow"],"family":"SIM-CURIO-TOOL","fingerprint":"b2e640f1a9e665a7fd46e051cacef1d04dee7cee3b34e498044f73297260b56c","repetition_weight":0.95,"blind_tier":"S_top20","top20_rank":20,"metrics":{"lengths":[39]},"known_risks":["终点 (12,4) 位于壶嘴下缘，仓体落位于 (13,4) 与上方壶嘴留有 1 格缓冲"]},{"id":"FC-14-BASE","prototype_id":"FC-14","name":"蝴蝶礼物盒（原型）","category":"curio","tier":"curio","paths":[[[6,1],[6,0],[3,0],[3,2],[1,2],[1,3],[2,3],[2,7],[7,7]],[[8,1],[8,0],[11,0],[11,2],[13,2],[13,3],[12,3],[12,7],[7,7]]],"entrances":[{"lane":0,"cell":21,"xy":[6,1],"dir":"north","loc":"interior"},{"lane":1,"cell":23,"xy":[8,1],"dir":"north","loc":"interior"}],"terminal":112,"home":{"cell":97,"facing":"south","spur":true},"suitable_regions":["snow","spring","autumn"],"family":"SIM-ARCHITECTURE","fingerprint":"06095617aa06cf0914f4be3fdfe5ac81a23ee91fe12c413b39a4982e4924ed53","repetition_weight":0.9,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[19,19]},"known_risks":["盒底 (7,7) 仓体预留于盒内 (7,6)，双路长度适中各 17 步","几何提醒：lane0_short_runway_1","几何提醒：lane1_short_runway_1"]},{"id":"FC-15-BASE","prototype_id":"FC-15","name":"冬日堆雪人（原型）","category":"festive","tier":"fun","paths":[[[6,0],[4,0],[4,2],[5,2],[5,3],[2,3],[2,4],[3,4],[3,6],[4,6],[4,7],[7,7]],[[8,0],[10,0],[10,2],[9,2],[9,3],[12,3],[12,4],[11,4],[11,6],[10,6],[10,7],[7,7]]],"entrances":[{"lane":0,"cell":6,"xy":[6,0],"dir":"west","loc":"border"},{"lane":1,"cell":8,"xy":[8,0],"dir":"east","loc":"border"}],"terminal":112,"home":{"cell":97,"facing":"south","spur":true},"suitable_regions":["snow"],"family":"SIM-TIERED-PYRAMID","fingerprint":"37ba7a5d10cec748345343f6e68ba6bc6cffb1827b1380174949ab5ca1643ae5","repetition_weight":0.95,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[18,18]},"known_risks":["两翼小树枝 (2,3)/(12,3) 弯折紧凑，建议用箭头强调外拐流向"]},{"id":"FC-16-BASE","prototype_id":"FC-16","name":"晶莹雪花（原型）","category":"festive","tier":"curio","paths":[[[6,0],[4,0],[4,1],[2,1],[2,3],[1,3],[1,4],[3,4],[3,5],[2,5],[2,7],[5,7],[5,6],[7,6]],[[8,0],[10,0],[10,1],[12,1],[12,3],[13,3],[13,4],[11,4],[11,5],[12,5],[12,7],[9,7],[9,6],[7,6]]],"entrances":[{"lane":0,"cell":6,"xy":[6,0],"dir":"west","loc":"border"},{"lane":1,"cell":8,"xy":[8,0],"dir":"east","loc":"border"}],"terminal":97,"home":{"cell":82,"facing":"south","spur":true},"suitable_regions":["snow","ancient"],"family":"SIM-STAR-CRYSTAL","fingerprint":"02ab4509457dda920cb528d31486496019fdf49769bfc0b7d44f9f56c004ff0f","repetition_weight":0.85,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[21,21]},"known_risks":["中央 (7,7)->(7,4) 共享尾段仅 3 步，双翼须提前分担输出"]},{"id":"FC-17-BASE","prototype_id":"FC-17","name":"双旋田园迷宫（原型）","category":"pattern","tier":"curio","paths":[[[0,0],[5,0],[5,4],[3,4],[3,2],[1,2],[1,6],[7,6],[7,4]],[[14,7],[10,7],[10,3],[12,3],[12,5],[14,5],[14,1],[7,1],[7,4]]],"entrances":[{"lane":0,"cell":0,"xy":[0,0],"dir":"east","loc":"border"},{"lane":1,"cell":119,"xy":[14,7],"dir":"west","loc":"border"}],"terminal":67,"home":{"cell":68,"facing":"west","spur":true},"suitable_regions":["ancient","spring","forest"],"family":"SIM-LABYRINTH","fingerprint":"ca1eff2720621fe4e01b4936a6858b3464d142f244e9c889665bb4d04a9e836c","repetition_weight":0.9,"blind_tier":"A_runner_up","top20_rank":null,"metrics":{"lengths":[27,28]},"known_risks":["迷宫相邻平行段较多，需开启清晰方向箭头防读错拐角；注意左侧 (4,3)->(5,3) 紧贴"]},{"id":"M3A-G-V2","prototype_id":"M3A-G","name":"大笑一场 · 眉眼双入","category":"celestial","tier":"fun","paths":[[[0,2],[2,2],[2,4],[4,4],[4,6],[7,6]],[[14,2],[12,2],[12,4],[10,4],[10,6],[7,6]]],"entrances":[{"lane":0,"cell":30,"xy":[0,2],"dir":"east","loc":"border"},{"lane":1,"cell":44,"xy":[14,2],"dir":"west","loc":"border"}],"terminal":97,"home":{"cell":82,"facing":"south","spur":true},"suitable_regions":["spring","summer","autumn"],"family":"SIM-ARC-SMILE","fingerprint":"590dce0d5b558988eee4da210fe1698164f539bcc30dfbb6c0aea35f8bb3321b","repetition_weight":0.75,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[11,11]},"known_risks":["内部起终点靠边较近，需确认仓体朝向不遮挡末段"]},{"id":"M3A-H-V2","prototype_id":"M3A-H","name":"猫猫探头 · 双耳分入","category":"animal","tier":"fun","paths":[[[4,0],[3,0],[3,2],[2,2],[2,5],[4,5],[4,7],[7,7]],[[10,0],[11,0],[11,2],[12,2],[12,5],[10,5],[10,7],[7,7]]],"entrances":[{"lane":0,"cell":4,"xy":[4,0],"dir":"west","loc":"border"},{"lane":1,"cell":10,"xy":[10,0],"dir":"east","loc":"border"}],"terminal":112,"home":{"cell":97,"facing":"south","spur":true},"suitable_regions":["spring","autumn","snow"],"family":"SIM-ANIMAL-HEAD","fingerprint":"26b207c9a36ec372edae0978e3f9e064b57b1d981c1eafc70a2f3d677b67b36b","repetition_weight":0.85,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[14,14]},"known_risks":["入口与终点在额头相隔仅 2 格，需醒目入口牌防止误读；首段直道仅 1 步","几何提醒：lane0_short_runway_1","几何提醒：lane1_short_runway_1"]},{"id":"M3A-I-V2","prototype_id":"M3A-I","name":"垂耳小狗 · 边界宽耳","category":"animal","tier":"fun","paths":[[[5,0],[3,0],[3,2],[1,2],[1,5],[3,5],[3,3],[4,3],[4,7],[7,7]],[[9,0],[11,0],[11,2],[13,2],[13,5],[11,5],[11,3],[10,3],[10,7],[7,7]]],"entrances":[{"lane":0,"cell":5,"xy":[5,0],"dir":"west","loc":"border"},{"lane":1,"cell":9,"xy":[9,0],"dir":"east","loc":"border"}],"terminal":112,"home":{"cell":97,"facing":"south","spur":true},"suitable_regions":["spring","summer","autumn"],"family":"SIM-ANIMAL-HEAD","fingerprint":"92098b22ff2e059d8895bab6bc6eeea480e53129be5d0095d00b4151872a526a","repetition_weight":0.85,"blind_tier":"A_runner_up","top20_rank":null,"metrics":{"lengths":[21,21]},"known_risks":["双路版本下巴终点 (7,7) 紧邻 (6,6)/(8,6) 道路，严格四向仓需预留南延或单翼适配","几何提醒：strict_home:HOME_NO_CLEAR_APPROACH"]},{"id":"M3A-P-V2","prototype_id":"M3A-P","name":"王冠之巅 · 降顶留仓","category":"curio","tier":"curio","paths":[[[5,7],[2,7],[2,5],[1,5],[1,2],[3,2],[3,4],[5,4],[5,1],[7,1]],[[9,7],[12,7],[12,5],[13,5],[13,2],[11,2],[11,4],[9,4],[9,1],[7,1]]],"entrances":[{"lane":0,"cell":110,"xy":[5,7],"dir":"west","loc":"border"},{"lane":1,"cell":114,"xy":[9,7],"dir":"east","loc":"border"}],"terminal":22,"home":{"cell":7,"facing":"south","spur":true},"suitable_regions":["autumn","snow","ancient"],"family":"SIM-SYMM-CROWN","fingerprint":"991f89a6cb2eacc40456791d73eaca560d4fb91656297a288315199c88061b0e","repetition_weight":0.8,"blind_tier":"A_runner_up","top20_rank":null,"metrics":{"lengths":[20,20]},"known_risks":["顶点 (7,0) 上方越界、左右紧邻路格，仓体落地需采用南侧内嵌或微调顶点高度","几何提醒：strict_home:HOME_NO_CLEAR_APPROACH"]},{"id":"M3A-Q-V2","prototype_id":"M3A-Q","name":"古堡攻防 · 双翼围城","category":"curio","tier":"curio","paths":[[[1,7],[1,1],[3,1],[3,3],[5,3],[5,1],[7,1],[7,5]],[[13,7],[13,1],[11,1],[11,3],[9,3],[9,1],[7,1],[7,5]]],"entrances":[{"lane":0,"cell":106,"xy":[1,7],"dir":"north","loc":"border"},{"lane":1,"cell":118,"xy":[13,7],"dir":"north","loc":"border"}],"terminal":82,"home":{"cell":97,"facing":"north","spur":false},"suitable_regions":["ancient","forest","snow"],"family":"SIM-ARCHITECTURE","fingerprint":"06314f782f4fa3c6702b03989b7788e401131a201de6624a690e42a2a9bd45cd","repetition_weight":0.8,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[20,20]},"known_risks":["49 格占路偏高，景群预算需控制在紧凑型以免挤占城内防区"]},{"id":"M3A-R-V2-REV","prototype_id":"M3A-R","name":"黄金钥匙 · 齿槽双攻（严格仓位修订版）","category":"curio","tier":"curio","paths":[[[6,4],[6,6],[2,6],[2,5],[1,5],[1,2],[2,2],[2,1],[6,1],[6,2],[14,2],[14,5],[12,5],[12,4],[10,4]],[[14,7],[8,7],[8,4],[10,4]]],"entrances":[{"lane":0,"cell":66,"xy":[6,4],"dir":"south","loc":"interior"},{"lane":1,"cell":119,"xy":[14,7],"dir":"west","loc":"border"}],"terminal":70,"home":{"cell":85,"facing":"north","spur":true},"suitable_regions":["ancient","autumn","forest"],"family":"SIM-CURIO-TOOL","fingerprint":"fd555ba3f9b66775fc46c5f0501e8c7116914e91dddf070404e9b2ac86d16ce9","repetition_weight":0.85,"blind_tier":"S_top20","top20_rank":7,"metrics":{"lengths":[34,11]},"known_risks":["齿槽处近路相贴较密，需用清晰的箭头指示方向避免误看成捷径","已由 M3A-R-V2 修订并通过 strict choose_home（仍须 DOT Godot 实机验证）"]},{"id":"M3A-T-V2","prototype_id":"M3A-T","name":"兔耳巡游 · 长短歪耳","category":"animal","tier":"fun","paths":[[[6,3],[6,0],[4,0],[4,3],[2,3],[2,6],[4,6],[4,7],[7,7]],[[8,3],[8,1],[13,1],[13,3],[10,3],[10,4],[12,4],[12,6],[10,6],[10,7],[7,7]]],"entrances":[{"lane":0,"cell":51,"xy":[6,3],"dir":"north","loc":"interior"},{"lane":1,"cell":53,"xy":[8,3],"dir":"north","loc":"interior"}],"terminal":112,"home":{"cell":97,"facing":"south","spur":true},"suitable_regions":["spring","summer","autumn","snow"],"family":"SIM-ANIMAL-HEAD","fingerprint":"aa07811ab32b12e8d75d013813fee394a5fc45b26812b43c83847e9fd60a9a1e","repetition_weight":0.9,"blind_tier":"A_runner_up","top20_rank":null,"metrics":{"lengths":[19,23]},"known_risks":["双内部出生口位于额头 (6,3)/(8,3)，需保留明显内部出怪口标记"]},{"id":"M3A-U-V2","prototype_id":"M3A-U","name":"怦然心动 · 单线绕心","category":"celestial","tier":"fun","paths":[[[7,2],[5,2],[5,0],[2,0],[2,1],[1,1],[1,4],[3,4],[3,6],[6,6],[6,7],[8,7],[8,6],[11,6],[11,4],[13,4],[13,1],[12,1],[12,0],[9,0],[9,2]]],"entrances":[{"lane":0,"cell":37,"xy":[7,2],"dir":"west","loc":"interior"}],"terminal":39,"home":{"cell":54,"facing":"north","spur":false},"suitable_regions":["spring","autumn","snow"],"family":"SIM-HEART-BADGE","fingerprint":"eadab3a54e65a9841c1f5819cbdd8f9f728c7bb7d28f5e1cc83503f38180f0fd","repetition_weight":0.75,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[40]},"known_risks":["首段直道 1 步，且终点位于凹口 (7,2) 内侧，需确保 (7,3) 仓体留空","几何提醒：lane0_short_runway_1","几何提醒：lane1_short_runway_1"]},{"id":"M3A-W-V2","prototype_id":"M3A-W","name":"蝴蝶扇翅 · 外翼入场","category":"animal","tier":"fun","paths":[[[0,0],[5,0],[5,2],[3,2],[3,4],[1,4],[1,7],[5,7],[5,5],[7,5]],[[14,0],[9,0],[9,2],[11,2],[11,4],[13,4],[13,7],[9,7],[9,5],[7,5]]],"entrances":[{"lane":0,"cell":0,"xy":[0,0],"dir":"east","loc":"border"},{"lane":1,"cell":14,"xy":[14,0],"dir":"west","loc":"border"}],"terminal":82,"home":{"cell":67,"facing":"south","spur":true},"suitable_regions":["spring","forest","summer"],"family":"SIM-DOUBLE-WING","fingerprint":"4c991209ee241f65da46b2b02721fc65c125d45e984e84a8c1e2076dda4548ba","repetition_weight":0.85,"blind_tier":"S_top20","top20_rank":10,"metrics":{"lengths":[24,24]},"known_risks":["51 格占路偏高且首段 1 步，景群需保持轻盈留白","几何提醒：lane0_short_runway_1","几何提醒：lane1_short_runway_1"]},{"id":"M3B-Z06-V2","prototype_id":"M3B-Z06","name":"小火车头 · 蒸汽双进","category":"curio","tier":"curio","paths":[[[1,2],[4,2],[4,0],[6,0],[6,2],[12,2],[12,6],[8,6]],[[0,6],[2,6],[2,4],[4,4],[4,6],[8,6]]],"entrances":[{"lane":0,"cell":31,"xy":[1,2],"dir":"east","loc":"interior"},{"lane":1,"cell":90,"xy":[0,6],"dir":"east","loc":"border"}],"terminal":98,"home":{"cell":83,"facing":"south","spur":true},"suitable_regions":["autumn","snow","spring"],"family":"SIM-VEHICLE","fingerprint":"b3a723d9ce564970d547616b55a8851f51a73efe6541768ed14b0d1ca4c324b5","repetition_weight":0.75,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[23,12]},"known_risks":["终点回折入车身内部 (3,4)，需保证 (4,4) 仓体周围视野清晰"]},{"id":"M3B-Z12-V2","prototype_id":"M3B-Z12","name":"圣诞松树 · 单线盘树","category":"festive","tier":"fun","paths":[[[1,7],[13,7],[13,5],[2,5],[2,3],[11,3],[11,1],[5,1],[5,0],[8,0]]],"entrances":[{"lane":0,"cell":106,"xy":[1,7],"dir":"east","loc":"border"}],"terminal":8,"home":{"cell":9,"facing":"west","spur":false},"suitable_regions":["snow","forest"],"family":"SIM-TIERED-TREE","fingerprint":"f410944cbea689e59b5da1bfa9738f4da2104b20927b84f71fa0e99caa8e2821","repetition_weight":0.85,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[48]},"known_risks":["三层折角较多，需清晰流向箭头；原 Z12 顶点版本因仓位受限已重构为顶进底出","几何提醒：lane0_short_runway_1","几何提醒：lane1_short_runway_1"]},{"id":"M3B-Z13-V2","prototype_id":"M3B-Z13","name":"森林蘑菇 · 单线绕伞","category":"harvest","tier":"fun","paths":[[[5,7],[5,4],[1,4],[1,2],[3,2],[3,0],[11,0],[11,2],[13,2],[13,4],[9,4],[9,7]]],"entrances":[{"lane":0,"cell":110,"xy":[5,7],"dir":"north","loc":"border"}],"terminal":114,"home":{"cell":114,"facing":"north","spur":false},"suitable_regions":["forest","spring","ancient"],"family":"SIM-MUSHROOM","fingerprint":"4fe0b80601a4954f0d469f5b52d31ec0de132ddfa54de674243e1e8183b248f8","repetition_weight":0.8,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[34]},"known_risks":["终点在伞顶 (7,0)，仓体预留于伞内 (7,1)，四周伞腔留白充足"]},{"id":"FC-01-V2","prototype_id":"FC-01","name":"田园大萝卜 · 整圈回旋","category":"harvest","tier":"fun","paths":[[[0,1],[3,1],[3,0],[6,0],[6,1],[10,1],[10,2],[13,2],[13,5],[10,5],[10,6],[6,6],[6,7],[3,7],[3,5],[1,5],[1,3],[4,3]]],"entrances":[{"lane":0,"cell":15,"xy":[0,1],"dir":"east","loc":"border"}],"terminal":49,"home":{"cell":50,"facing":"west","spur":false},"suitable_regions":["spring","autumn","summer"],"family":"SIM-TAPER-FRUIT","fingerprint":"89f63e59204606e5ad0428904b34782cb8730834843036bb94ba7fac265adb89","repetition_weight":0.9,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[40]},"known_risks":["末端 (14,4) 贴右边，仓体自动落位于萝卜尖内侧或南侧 (14,5)，需保留出仓视野"]},{"id":"FC-02-V2","prototype_id":"FC-02","name":"机灵小狐狸 · 顶耳边界双入","category":"animal","tier":"fun","paths":[[[2,0],[1,0],[1,4],[3,4],[3,6],[5,6],[5,7],[7,7]],[[12,0],[13,0],[13,4],[11,4],[11,6],[9,6],[9,7],[7,7]]],"entrances":[{"lane":0,"cell":2,"xy":[2,0],"dir":"west","loc":"border"},{"lane":1,"cell":12,"xy":[12,0],"dir":"east","loc":"border"}],"terminal":112,"home":{"cell":97,"facing":"south","spur":true},"suitable_regions":["autumn","forest","snow"],"family":"SIM-ANIMAL-HEAD","fingerprint":"480840920fda5245ff0df5e44f690cacd2b1cf59060a0e0c5d1d8d7a881992ed","repetition_weight":0.65,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[14,14]},"known_risks":["双额头入口为内部出生口；下巴 (7,7) 窄吻需严格核验 (7,6) 仓位净空","几何提醒：lane0_short_runway_1","几何提醒：lane1_short_runway_1"]},{"id":"FC-04-V2","prototype_id":"FC-04","name":"慢步蜗牛 · 触角尾壳双攻","category":"animal","tier":"fun","paths":[[[0,3],[0,1],[8,1],[8,4],[4,4],[4,3],[2,3],[2,6],[11,6]],[[14,0],[12,0],[12,3],[14,3],[14,6],[11,6]]],"entrances":[{"lane":0,"cell":45,"xy":[0,3],"dir":"north","loc":"border"},{"lane":1,"cell":14,"xy":[14,0],"dir":"west","loc":"border"}],"terminal":101,"home":{"cell":86,"facing":"south","spur":true},"suitable_regions":["spring","summer","forest"],"family":"SIM-SPIRAL","fingerprint":"d6697b6e5dd04b6e4b93f4ffa12d16d054dffcb6bf1f3a14d45e0861a116dfbf","repetition_weight":0.85,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[32,13]},"known_risks":["终点深藏螺心 (7,3)，须保留 (7,4) 或 (6,3) 仓体空间不被内圈封死"]},{"id":"FC-05-V2","prototype_id":"FC-05","name":"溪间小鱼 · 绕尾单游","category":"animal","tier":"fun","paths":[[[14,3],[12,3],[12,1],[6,1],[6,2],[4,2],[4,1],[1,1],[1,3],[2,3],[2,5],[1,5],[1,7],[4,7],[4,6],[10,6],[10,4],[12,4]]],"entrances":[{"lane":0,"cell":59,"xy":[14,3],"dir":"west","loc":"border"}],"terminal":72,"home":{"cell":73,"facing":"west","spur":false},"suitable_regions":["summer","spring"],"family":"SIM-SIDE-CREATURE","fingerprint":"fd5c13bb25ad4a3957cb75f14a27e1439f421b5dffc13091fcc266081b94c7a4","repetition_weight":0.8,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[39]},"known_risks":["双路各约 23 步，鱼身内部大空地适合摆 4 格大宝物诱导先手破箱"]},{"id":"FC-08-V2","prototype_id":"FC-08","name":"双枝樱桃 · 顶蒂倒灌双果","category":"harvest","tier":"fun","paths":[[[6,0],[6,2],[4,2],[4,3],[1,3],[1,6],[5,6],[5,5],[7,5]],[[8,0],[8,2],[10,2],[10,3],[13,3],[13,6],[9,6],[9,5],[7,5]]],"entrances":[{"lane":0,"cell":6,"xy":[6,0],"dir":"south","loc":"border"},{"lane":1,"cell":8,"xy":[8,0],"dir":"south","loc":"border"}],"terminal":82,"home":{"cell":67,"facing":"south","spur":true},"suitable_regions":["spring","summer","autumn"],"family":"SIM-TWIN-LOOP","fingerprint":"945139b7da8f9f17f0e4712a198eac51e0c757845ca6ddd54d198baba4c52941","repetition_weight":0.85,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[18,18]},"known_risks":["双出生口为果内侧内部入口 (5,5)/(9,5)，须配合醒目内部洞穴标记"]},{"id":"FC-09-V2","prototype_id":"FC-09","name":"闪耀五角星 · 顶星分流双翼","category":"celestial","tier":"fun","paths":[[[0,2],[4,2],[4,0],[6,0],[6,3],[2,3],[2,6],[5,6],[5,7],[7,7]],[[14,2],[10,2],[10,0],[8,0],[8,3],[12,3],[12,6],[9,6],[9,7],[7,7]]],"entrances":[{"lane":0,"cell":30,"xy":[0,2],"dir":"east","loc":"border"},{"lane":1,"cell":44,"xy":[14,2],"dir":"west","loc":"border"}],"terminal":112,"home":{"cell":97,"facing":"south","spur":true},"suitable_regions":["snow","forest","ancient"],"family":"SIM-STAR-CRYSTAL","fingerprint":"433599dedb8ea33addb9c95204961e4e506d9329269325bd9e2da2dc2200eca4","repetition_weight":0.8,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[24,24]},"known_risks":["星顶终点 (7,0) 需将仓体落位于星心 (7,1)，且右侧入口起跑 2 步直道"]},{"id":"FC-13-V2","prototype_id":"FC-13","name":"田园圆茶壶 · 盖嘴双路","category":"curio","tier":"curio","paths":[[[7,0],[4,0],[4,2],[1,2],[1,5],[4,5],[4,7],[9,7]],[[14,2],[11,2],[11,5],[9,5],[9,7]]],"entrances":[{"lane":0,"cell":7,"xy":[7,0],"dir":"west","loc":"border"},{"lane":1,"cell":44,"xy":[14,2],"dir":"west","loc":"border"}],"terminal":114,"home":{"cell":115,"facing":"west","spur":true},"suitable_regions":["spring","autumn","snow"],"family":"SIM-CURIO-TOOL","fingerprint":"6e50857953339a55eaff26073b1ac4cb3a45da034b1044ae84b9a4659cbbce33","repetition_weight":0.8,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[21,10]},"known_risks":["终点 (12,4) 位于壶嘴下缘，仓体落位于 (13,4) 与上方壶嘴留有 1 格缓冲"]},{"id":"FC-15-V2","prototype_id":"FC-15","name":"冬日堆雪人 · 围巾三折长线","category":"festive","tier":"fun","paths":[[[4,0],[10,0],[10,2],[3,2],[3,3],[12,3],[12,5],[10,5],[10,7],[4,7],[4,5],[7,5]]],"entrances":[{"lane":0,"cell":4,"xy":[4,0],"dir":"east","loc":"border"}],"terminal":82,"home":{"cell":83,"facing":"west","spur":false},"suitable_regions":["snow"],"family":"SIM-TIERED-PYRAMID","fingerprint":"90df172844c61c41d696e69cc8b460a89f8e1e4977aaaa783e96eff22e1b3d13","repetition_weight":0.85,"blind_tier":"B_secondary","top20_rank":null,"metrics":{"lengths":[42]},"known_risks":["两翼小树枝 (2,3)/(12,3) 弯折紧凑，建议用箭头强调外拐流向"]}],"clusters":[{"id":"SP-01","region":"spring","name":"育苗玻璃温室庭","scale_tier":"主地标","main_priority":10,"exclusive_group":"spring_major_building","total_solid_cells":18,"bbox_wh":[7,4],"intent":"以 4×3 玻璃育苗温室为核心，前接木框育苗畦、白篱与水桶，构成春芽田园最具代表性的农耕地标。","non_deformable":["s74_spring_hero_propagation_house","s74_spring_hero_nursery_bed","s74_spring_hero_pale_boundary"],"members":[{"alias":"s74_spring_hero_propagation_house","role":"primary"},{"alias":"s74_spring_hero_nursery_bed","role":"secondary"},{"alias":"s74_spring_hero_pale_boundary","role":"ground_low"},{"alias":"s74_spring_hero_garden_flower","role":"ground_low"},{"alias":"s5_scene_prop_bucket","role":"accent"}]},{"id":"SP-02","region":"spring","name":"梨花赏春庭院","scale_tier":"次景群","main_priority":8,"exclusive_group":null,"total_solid_cells":12,"bbox_wh":[5,3],"intent":"双株粉瓣梨花树（3×2 + 2×2）围出春日树荫，树桩与矮灌木形成小院歇脚角。","non_deformable":["s74_spring_sprite_031","s74_spring_hero_pear_blossom","s5_scene_prop_stump","s5_scene_bush_round"],"members":[{"alias":"s74_spring_sprite_031","role":"primary"},{"alias":"s74_spring_hero_pear_blossom","role":"secondary"},{"alias":"s5_scene_prop_stump","role":"accent"},{"alias":"s5_scene_bush_round","role":"accent"},{"alias":"s74_spring_hero_garden_flower","role":"ground_low"}]},{"id":"SP-03","region":"spring","name":"绿梨丰产果园","scale_tier":"次景群","main_priority":7,"exclusive_group":null,"total_solid_cells":8,"bbox_wh":[4,3],"intent":"青绿春梨树与幼梨错落成组，树下配木桶与收果木箱，突出春季生机而非单一粉色。","non_deformable":["s74_spring_hero_spring_pear","s74_spring_sprite_004"],"members":[{"alias":"s74_spring_hero_spring_pear","role":"primary"},{"alias":"s74_spring_sprite_004","role":"secondary"},{"alias":"s5_scene_prop_barrel","role":"ground_low"},{"alias":"s5_scene_prop_crate","role":"ground_low"},{"alias":"s74_spring_hero_garden_flower","role":"ground_low"}]},{"id":"SP-04","region":"spring","name":"花荫大苗圃坊","scale_tier":"主地标","main_priority":8,"exclusive_group":"spring_major_building","total_solid_cells":15,"bbox_wh":[5,4],"intent":"完整保留 5×3 大体量花荫苗圃主体，前缘仅配轻巧花丛与工具桶，不额外堆砌实体。","non_deformable":["s74_spring_sprite_005"],"members":[{"alias":"s74_spring_sprite_005","role":"primary"},{"alias":"s5_scene_prop_bucket","role":"ground_low"},{"alias":"s5_scene_prop_crate","role":"ground_low"},{"alias":"s74_spring_hero_garden_flower","role":"ground_low"}]},{"id":"SP-05","region":"spring","name":"白篱萝卜菜畦","scale_tier":"主地标","main_priority":9,"exclusive_group":null,"total_solid_cells":9,"bbox_wh":[5,3],"intent":"白篱围栏萝卜坡（3×2）配长条萝卜畦（3×1），展现《守住萝卜田》核心农作主题。","non_deformable":["s74_spring_sprite_018","s74_spring_sprite_007","s74_spring_hero_pale_boundary"],"members":[{"alias":"s74_spring_sprite_018","role":"primary"},{"alias":"s74_spring_sprite_007","role":"secondary"},{"alias":"s74_spring_hero_pale_boundary","role":"ground_low"},{"alias":"s5_scene_prop_crate","role":"ground_low"}]},{"id":"SP-06","region":"spring","name":"绯樱花篱小径","scale_tier":"边景林群","main_priority":6,"exclusive_group":null,"total_solid_cells":8,"bbox_wh":[4,3],"intent":"高低错落的两株粉花树配水平白篱与双花丛，营造春田边界疏朗林带而非厚墙。","non_deformable":["s74_spring_sprite_033","s74_spring_hero_pear_blossom","s74_spring_hero_pale_boundary"],"members":[{"alias":"s74_spring_sprite_033","role":"primary"},{"alias":"s74_spring_hero_pear_blossom","role":"secondary"},{"alias":"s74_spring_hero_pale_boundary","role":"ground_low"},{"alias":"s74_spring_hero_garden_flower","role":"ground_low"},{"alias":"s74_spring_hero_garden_flower","role":"ground_low"}]},{"id":"SP-07","region":"spring","name":"育苗作业角","scale_tier":"次景群","main_priority":7,"exclusive_group":null,"total_solid_cells":10,"bbox_wh":[5,3],"intent":"标准 3×2 木框育苗畦搭配绿梨小树与水桶木桶，适合中等空地。","non_deformable":["s74_spring_hero_nursery_bed","s74_spring_sprite_004"],"members":[{"alias":"s74_spring_hero_nursery_bed","role":"primary"},{"alias":"s74_spring_sprite_004","role":"secondary"},{"alias":"s5_scene_prop_barrel","role":"ground_low"},{"alias":"s5_scene_prop_bucket","role":"ground_low"}]},{"id":"SP-08","region":"spring","name":"树桩花篱小憩岛","scale_tier":"紧凑岛","main_priority":5,"exclusive_group":null,"total_solid_cells":2,"bbox_wh":[3,2],"intent":"仅占 2 格实体的微型景岛（树桩 + 圆灌木 + 零占格花丛与白篱），专治紧凑多路弯心留白。","non_deformable":["s5_scene_prop_stump","s5_scene_bush_round","s74_spring_hero_pale_boundary"],"members":[{"alias":"s5_scene_prop_stump","role":"primary"},{"alias":"s5_scene_bush_round","role":"secondary"},{"alias":"s74_spring_hero_garden_flower","role":"ground_low"},{"alias":"s74_spring_hero_pale_boundary","role":"ground_low"}]},{"id":"SU-01","region":"summer","name":"溪畔垂柳清岸","scale_tier":"次景群","main_priority":10,"exclusive_group":null,"total_solid_cells":9,"bbox_wh":[4,3],"intent":"大溪柳与夏柳错落成荫，岸脚配光滑溪石、芦苇蒲草与碎花草丛，呈现盛夏清凉溪岸。","non_deformable":["s74_summer_hero_riverside_willow","s74_summer_sprite_026","s74_summer_hero_smooth_stone"],"members":[{"alias":"s74_summer_hero_riverside_willow","role":"primary"},{"alias":"s74_summer_sprite_026","role":"secondary"},{"alias":"s74_summer_hero_smooth_stone","role":"accent"},{"alias":"s74_summer_hero_reed_clump","role":"ground_low"},{"alias":"s74_summer_sprite_053","role":"ground_low"}]},{"id":"SU-02","region":"summer","name":"蓝瓦避暑水棚","scale_tier":"主地标","main_priority":9,"exclusive_group":"summer_blue_roof_building","total_solid_cells":8,"bbox_wh":[4,3],"intent":"蓝瓦小屋依托高大溪柳遮阴，屋前摆放水桶、木桶与小白花，体现水乡农舍生活感。","non_deformable":["s74_summer_hero_riverside_willow","s74_summer_hero_blue_roof_shed"],"members":[{"alias":"s74_summer_hero_riverside_willow","role":"secondary"},{"alias":"s74_summer_hero_blue_roof_shed","role":"primary"},{"alias":"s5_scene_prop_bucket","role":"ground_low"},{"alias":"s5_scene_prop_barrel","role":"ground_low"},{"alias":"s74_summer_sprite_016","role":"ground_low"}]},{"id":"SU-03","region":"summer","name":"浅溪白花卵石滩","scale_tier":"紧凑岛","main_priority":8,"exclusive_group":null,"total_solid_cells":1,"bbox_wh":[3,2],"intent":"大圆卵石居中，四周环绕扁石、双卵石、蒲草与水边小白花，清爽低矮不挡视线。","non_deformable":["s74_summer_hero_smooth_stone"],"members":[{"alias":"s74_summer_hero_smooth_stone","role":"primary"},{"alias":"s74_summer_sprite_054","role":"ground_low"},{"alias":"s74_summer_sprite_019","role":"ground_low"},{"alias":"s74_summer_hero_reed_clump","role":"ground_low"},{"alias":"s74_summer_sprite_018","role":"ground_low"}]},{"id":"SU-04","region":"summer","name":"蒲草芦苇湿岸","scale_tier":"紧凑岛","main_priority":7,"exclusive_group":null,"total_solid_cells":5,"bbox_wh":[3,3],"intent":"茂密花灌木（2×2）伴圆灌木、蒲草与水石，勾勒夏日水渠与湿岸过渡带。","non_deformable":["s74_summer_sprite_039","s5_scene_bush_round"],"members":[{"alias":"s74_summer_sprite_039","role":"primary"},{"alias":"s5_scene_bush_round","role":"accent"},{"alias":"s74_summer_hero_reed_clump","role":"ground_low"},{"alias":"s74_summer_sprite_053","role":"ground_low"},{"alias":"s74_summer_sprite_019","role":"ground_low"}]},{"id":"SU-05","region":"summer","name":"树荫水渠工坊棚","scale_tier":"主地标","main_priority":8,"exclusive_group":"summer_blue_roof_building","total_solid_cells":7,"bbox_wh":[3,3],"intent":"3×2 树旁蓝瓦棚连体主景，前接木栅栏、水桶与芦苇丛，还原田间水渠边的小型农事建筑。","non_deformable":["s74_summer_sprite_010","s5_scene_prop_fence"],"members":[{"alias":"s74_summer_sprite_010","role":"primary"},{"alias":"s5_scene_prop_fence","role":"accent"},{"alias":"s5_scene_prop_bucket","role":"ground_low"},{"alias":"s74_summer_hero_reed_clump","role":"ground_low"}]},{"id":"SU-06","region":"summer","name":"蓝顶井亭备水院","scale_tier":"次景群","main_priority":7,"exclusive_group":"summer_blue_roof_building","total_solid_cells":8,"bbox_wh":[4,3],"intent":"蓝顶小亭与绿荫夏树相依，庭前设水桶、木桶与扁溪石，构成紧凑备水小院。","non_deformable":["s74_summer_sprite_028","s74_summer_sprite_006"],"members":[{"alias":"s74_summer_sprite_028","role":"primary"},{"alias":"s74_summer_sprite_006","role":"secondary"},{"alias":"s5_scene_prop_barrel","role":"ground_low"},{"alias":"s5_scene_prop_bucket","role":"ground_low"},{"alias":"s74_summer_sprite_054","role":"ground_low"}]},{"id":"SU-07","region":"summer","name":"双柳拂风夏荫坡","scale_tier":"边景林群","main_priority":6,"exclusive_group":null,"total_solid_cells":8,"bbox_wh":[4,3],"intent":"两款形态不同的夏柳（048/052）错位搭配矮灌与溪花，营造自然不呆板的夏林边景。","non_deformable":["s74_summer_sprite_048","s74_summer_sprite_052"],"members":[{"alias":"s74_summer_sprite_048","role":"primary"},{"alias":"s74_summer_sprite_052","role":"secondary"},{"alias":"s74_summer_sprite_016","role":"ground_low"},{"alias":"s74_summer_sprite_018","role":"ground_low"}]},{"id":"SU-08","region":"summer","name":"荫下木栅纳凉角","scale_tier":"次景群","main_priority":6,"exclusive_group":null,"total_solid_cells":11,"bbox_wh":[4,3],"intent":"夏树两株护住短木栅栏、圆灌木与光滑大卵石，形成有层次的乡间路口小景。","non_deformable":["s74_summer_sprite_007","s74_summer_sprite_012","s5_scene_prop_fence","s5_scene_bush_round","s74_summer_hero_smooth_stone"],"members":[{"alias":"s74_summer_sprite_007","role":"primary"},{"alias":"s74_summer_sprite_012","role":"secondary"},{"alias":"s5_scene_prop_fence","role":"accent"},{"alias":"s5_scene_bush_round","role":"accent"},{"alias":"s74_summer_hero_smooth_stone","role":"accent"}]},{"id":"AU-01","region":"autumn","name":"金穗麦田晒谷场","scale_tier":"主地标","main_priority":10,"exclusive_group":null,"total_solid_cells":8,"bbox_wh":[4,3],"intent":"完整保留 3×2 丰收麦田垄，场边紧挨扎麦捆、干草垛与木箱，一眼定调金秋丰收。","non_deformable":["s74_autumn_hero_harvest_furrows","s74_autumn_bound_wheat","s74_autumn_hero_wheat_bale"],"members":[{"alias":"s74_autumn_hero_harvest_furrows","role":"primary"},{"alias":"s74_autumn_bound_wheat","role":"accent"},{"alias":"s74_autumn_hero_wheat_bale","role":"accent"},{"alias":"s5_scene_prop_crate","role":"ground_low"}]},{"id":"AU-02","region":"autumn","name":"铜顶丰收谷仓院","scale_tier":"主地标","main_priority":9,"exclusive_group":"autumn_major_building","total_solid_cells":8,"bbox_wh":[4,3],"intent":"铜顶谷仓倚靠金秋树荫，门前摆放果酒木桶与成筐新摘苹果，温暖丰足。","non_deformable":["s74_autumn_hero_copper_barn","s74_autumn_sprite_007"],"members":[{"alias":"s74_autumn_hero_copper_barn","role":"primary"},{"alias":"s74_autumn_sprite_007","role":"secondary"},{"alias":"s5_scene_prop_barrel","role":"ground_low"},{"alias":"s74_autumn_hero_apple_crate","role":"ground_low"}]},{"id":"AU-03","region":"autumn","name":"屋檐秋收果蔬摊","scale_tier":"主地标","main_priority":8,"exclusive_group":"autumn_major_building","total_solid_cells":5,"bbox_wh":[3,3],"intent":"铜檐市集摊铺前摆南瓜堆、苹果筐与木箱，展现丰收镇热热闹闹的集市角。","non_deformable":["s74_autumn_hero_copper_market","s74_autumn_pumpkin_patch"],"members":[{"alias":"s74_autumn_hero_copper_market","role":"primary"},{"alias":"s74_autumn_pumpkin_patch","role":"accent"},{"alias":"s74_autumn_hero_apple_crate","role":"ground_low"},{"alias":"s5_scene_prop_crate","role":"ground_low"}]},{"id":"AU-04","region":"autumn","name":"红果满枝苹果园","scale_tier":"次景群","main_priority":8,"exclusive_group":null,"total_solid_cells":8,"bbox_wh":[4,3],"intent":"硕果苹果树配橙金秋树成对组合，树脚置苹果筐与采果水桶，色彩层次丰沛。","non_deformable":["s74_autumn_hero_harvest_apple_tree","s74_autumn_sprite_008"],"members":[{"alias":"s74_autumn_hero_harvest_apple_tree","role":"primary"},{"alias":"s74_autumn_sprite_008","role":"secondary"},{"alias":"s74_autumn_hero_apple_crate","role":"ground_low"},{"alias":"s5_scene_prop_bucket","role":"ground_low"}]},{"id":"AU-05","region":"autumn","name":"满载南瓜丰收车","scale_tier":"主地标","main_priority":9,"exclusive_group":null,"total_solid_cells":8,"bbox_wh":[4,3],"intent":"3×2 满载南瓜大木车为核心，车侧堆放扎麦捆、南瓜地与装货木箱，动感十足。","non_deformable":["s74_autumn_harvest_wain","s74_autumn_pumpkin_patch","s74_autumn_bound_wheat"],"members":[{"alias":"s74_autumn_harvest_wain","role":"primary"},{"alias":"s74_autumn_pumpkin_patch","role":"accent"},{"alias":"s74_autumn_bound_wheat","role":"accent"},{"alias":"s5_scene_prop_crate","role":"ground_low"}]},{"id":"AU-06","region":"autumn","name":"树荫鲜果榨汁坊","scale_tier":"主地标","main_priority":8,"exclusive_group":"autumn_major_building","total_solid_cells":8,"bbox_wh":[4,3],"intent":"高大木构榨汁亭（2×2）配金秋阔叶树，前设木桶、苹果筐与接汁桶，极富手工匠意。","non_deformable":["s74_autumn_cider_press","s74_autumn_sprite_034"],"members":[{"alias":"s74_autumn_cider_press","role":"primary"},{"alias":"s74_autumn_sprite_034","role":"secondary"},{"alias":"s5_scene_prop_barrel","role":"ground_low"},{"alias":"s74_autumn_hero_apple_crate","role":"ground_low"},{"alias":"s5_scene_prop_bucket","role":"ground_low"}]},{"id":"AU-07","region":"autumn","name":"金枫麦捆叠垛角","scale_tier":"边景林群","main_priority":6,"exclusive_group":null,"total_solid_cells":10,"bbox_wh":[4,3],"intent":"两株不同暖色秋树（012/037）前立成束金麦捆与草垛，构成疏朗暖金边林。","non_deformable":["s74_autumn_sprite_012","s74_autumn_sprite_037","s74_autumn_bound_wheat","s74_autumn_hero_wheat_bale"],"members":[{"alias":"s74_autumn_sprite_012","role":"primary"},{"alias":"s74_autumn_sprite_037","role":"secondary"},{"alias":"s74_autumn_bound_wheat","role":"accent"},{"alias":"s74_autumn_hero_wheat_bale","role":"accent"}]},{"id":"AU-08","region":"autumn","name":"田畔南瓜果筐小站","scale_tier":"紧凑岛","main_priority":5,"exclusive_group":null,"total_solid_cells":2,"bbox_wh":[2,2],"intent":"仅占 2 格实体的南瓜与麦捆组合，点缀苹果筐与木桶，适配紧凑弯心。","non_deformable":["s74_autumn_pumpkin_patch","s74_autumn_hero_wheat_bale"],"members":[{"alias":"s74_autumn_pumpkin_patch","role":"primary"},{"alias":"s74_autumn_hero_wheat_bale","role":"secondary"},{"alias":"s74_autumn_hero_apple_crate","role":"ground_low"},{"alias":"s5_scene_prop_barrel","role":"ground_low"}]},{"id":"FO-01","region":"forest","name":"橡果灯影工坊","scale_tier":"主地标","main_priority":10,"exclusive_group":"forest_major_building","total_solid_cells":11,"bbox_wh":[4,4],"intent":"3×3 橡果圆顶工坊为主体，前挂橡果提灯，侧伴湿润菌菇与树桩，构建幽林核心故事地标。","non_deformable":["s74_forest_hero_acorn_workshop","s74_forest_hero_acorn_lantern","s5_scene_wet_mushroom"],"members":[{"alias":"s74_forest_hero_acorn_workshop","role":"primary"},{"alias":"s74_forest_hero_acorn_lantern","role":"accent"},{"alias":"s5_scene_wet_mushroom","role":"accent"},{"alias":"s5_scene_prop_stump","role":"ground_low"}]},{"id":"FO-02","region":"forest","name":"阔叶菌菇林屋","scale_tier":"主地标","main_priority":9,"exclusive_group":"forest_major_building","total_solid_cells":12,"bbox_wh":[4,3],"intent":"2×3 叶瓦林屋旁横卧青苔朽木（2×2），配荧光菌菇与橡果挂灯，静谧神秘。","non_deformable":["s74_forest_hero_leaf_tile_hut","s5_scene_wet_log","s5_scene_wet_mushroom","s74_forest_hero_acorn_lantern"],"members":[{"alias":"s74_forest_hero_leaf_tile_hut","role":"primary"},{"alias":"s5_scene_wet_log","role":"secondary"},{"alias":"s5_scene_wet_mushroom","role":"accent"},{"alias":"s74_forest_hero_acorn_lantern","role":"accent"}]},{"id":"FO-03","region":"forest","name":"萤火林隙大聚落","scale_tier":"主地标","main_priority":8,"exclusive_group":"forest_major_building","total_solid_cells":19,"bbox_wh":[6,4],"intent":"完整呈现 6×3 萤火林隙大景（横跨苔木桥与林木群），前缘仅以提灯与碎石点亮。","non_deformable":["s74_forest_sprite_051","s74_forest_hero_acorn_lantern"],"members":[{"alias":"s74_forest_sprite_051","role":"primary"},{"alias":"s74_forest_hero_acorn_lantern","role":"accent"},{"alias":"s5_scene_prop_stump","role":"ground_low"},{"alias":"s74_forest_sprite_023","role":"ground_low"}]},{"id":"FO-04","region":"forest","name":"发光菌丛朽木床","scale_tier":"紧凑岛","main_priority":9,"exclusive_group":null,"total_solid_cells":6,"bbox_wh":[3,3],"intent":"青苔倒木配双簇荧光蘑菇、暗绿灌木与苔石，低矮通透又极具幽林辨识度。","non_deformable":["s5_scene_wet_log","s5_scene_wet_mushroom","s5_scene_wet_mushroom"],"members":[{"alias":"s5_scene_wet_log","role":"primary"},{"alias":"s5_scene_wet_mushroom","role":"accent"},{"alias":"s5_scene_wet_mushroom","role":"accent"},{"alias":"s5_scene_bush_dark","role":"ground_low"},{"alias":"s74_forest_sprite_014","role":"ground_low"}]},{"id":"FO-05","region":"forest","name":"深荫连冠火把林","scale_tier":"边景林群","main_priority":7,"exclusive_group":null,"total_solid_cells":11,"bbox_wh":[5,3],"intent":"阔冠幽林大树（3×2）配深绿高松（2×2），林缘立橡果挂灯与火把挂点，兼顾夜林纵深与照明。","non_deformable":["s74_forest_hero_soft_forest_tree","s74_forest_sprite_059","s74_forest_hero_acorn_lantern"],"members":[{"alias":"s74_forest_hero_soft_forest_tree","role":"primary"},{"alias":"s74_forest_sprite_059","role":"secondary"},{"alias":"s74_forest_hero_acorn_lantern","role":"accent"},{"alias":"s5_scene_bush_dark","role":"ground_low"}]},{"id":"FO-06","region":"forest","name":"幽潭苔石芦苇角","scale_tier":"次景群","main_priority":6,"exclusive_group":null,"total_solid_cells":6,"bbox_wh":[3,3],"intent":"宽阔苔冠树（3×2）护住池边暗芦苇与成组圆苔石，带来幽林湿潭意象。","non_deformable":["s74_forest_sprite_060"],"members":[{"alias":"s74_forest_sprite_060","role":"primary"},{"alias":"s74_forest_hero_pond_reeds","role":"ground_low"},{"alias":"s74_forest_sprite_023","role":"ground_low"},{"alias":"s74_forest_sprite_028","role":"ground_low"}]},{"id":"FO-07","region":"forest","name":"双冠夜灯守林隙","scale_tier":"次景群","main_priority":7,"exclusive_group":null,"total_solid_cells":6,"bbox_wh":[3,3],"intent":"2×2 双冠幽林树伴随橡果挂灯、荧光菇与苔石，精炼构图不冗杂。","non_deformable":["s74_forest_sprite_062","s74_forest_hero_acorn_lantern","s5_scene_wet_mushroom"],"members":[{"alias":"s74_forest_sprite_062","role":"primary"},{"alias":"s74_forest_hero_acorn_lantern","role":"accent"},{"alias":"s5_scene_wet_mushroom","role":"accent"},{"alias":"s74_forest_sprite_028","role":"ground_low"}]},{"id":"FO-08","region":"forest","name":"树桩微光路引岛","scale_tier":"紧凑岛","main_priority":5,"exclusive_group":null,"total_solid_cells":2,"bbox_wh":[2,2],"intent":"仅占 2 格实体的挂灯与菌菇微岛，树桩与苔石作底饰，专为多路交错图补光点睛。","non_deformable":["s74_forest_hero_acorn_lantern","s5_scene_wet_mushroom"],"members":[{"alias":"s74_forest_hero_acorn_lantern","role":"primary"},{"alias":"s5_scene_wet_mushroom","role":"secondary"},{"alias":"s5_scene_prop_stump","role":"ground_low"},{"alias":"s74_forest_sprite_014","role":"ground_low"}]},{"id":"SN-01","region":"snow","name":"雪坡暖汤温泉馆","scale_tier":"主地标","main_priority":10,"exclusive_group":"snow_major_building","total_solid_cells":17,"bbox_wh":[6,4],"intent":"4×3 冬雪温泉馆为核心，门前接石阶、暖灯与积雪岩，传递冬日温泉村的温暖对比。","non_deformable":["s74_snow_hero_snow_spa_lodge","s74_snow_hero_bath_steps","s74_snow_hero_warm_porch_lamp","s74_snow_hero_snow_rock"],"members":[{"alias":"s74_snow_hero_snow_spa_lodge","role":"primary"},{"alias":"s74_snow_hero_bath_steps","role":"ground_low"},{"alias":"s74_snow_hero_warm_porch_lamp","role":"accent"},{"alias":"s74_snow_hero_snow_rock","role":"secondary"}]},{"id":"SN-02","region":"snow","name":"露天雪松暖汤池","scale_tier":"主地标","main_priority":9,"exclusive_group":null,"total_solid_cells":9,"bbox_wh":[4,3],"intent":"蒸汽缭绕的 2×2 雪松暖汤池，配雪松遮风、门廊暖灯与石阶，极具冬谷特色。","non_deformable":["s74_snow_hero_cedar_warm_tub","spruce","s74_snow_hero_bath_steps","s74_snow_hero_warm_porch_lamp"],"members":[{"alias":"s74_snow_hero_cedar_warm_tub","role":"primary"},{"alias":"spruce","role":"secondary"},{"alias":"s74_snow_hero_bath_steps","role":"ground_low"},{"alias":"s74_snow_hero_warm_porch_lamp","role":"accent"}]},{"id":"SN-03","region":"snow","name":"金星圣诞树节庆簇","scale_tier":"次景群","main_priority":10,"exclusive_group":null,"total_solid_cells":7,"bbox_wh":[3,3],"intent":"高大金星树（88高）领衔，高低错落搭配小金星树（55高）、小雪松（48高）与暖灯，突出冬雪节日感。","non_deformable":["star","littleStar","littlePine","s74_snow_hero_warm_porch_lamp"],"members":[{"alias":"star","role":"primary"},{"alias":"littleStar","role":"accent"},{"alias":"littlePine","role":"accent"},{"alias":"s74_snow_hero_warm_porch_lamp","role":"accent"},{"alias":"s74_snow_sprite_007","role":"ground_low"}]},{"id":"SN-04","region":"snow","name":"雪梅篱笆冬庭院","scale_tier":"主地标","main_priority":8,"exclusive_group":"snow_major_building","total_solid_cells":10,"bbox_wh":[4,3],"intent":"4×2 粉白雪梅院墙主景，配倒木、暖灯与小雪丛，呈现典雅冬院风貌。","non_deformable":["s74_snow_sprite_005","s5_scene_wet_log","s74_snow_hero_warm_porch_lamp"],"members":[{"alias":"s74_snow_sprite_005","role":"primary"},{"alias":"s5_scene_wet_log","role":"accent"},{"alias":"s74_snow_hero_warm_porch_lamp","role":"accent"},{"alias":"s74_snow_sprite_011","role":"ground_low"}]},{"id":"SN-05","region":"snow","name":"高杉雪松松鼠林","scale_tier":"边景林群","main_priority":8,"exclusive_group":null,"total_solid_cells":15,"bbox_wh":[4,5],"intent":"修长雪杉（2×3）、雪松（2×2）、小雪松与雪灌木构成三层针叶林，是红松鼠跳跃核心活动区。","non_deformable":["s74_snow_sprite_016","spruce","littlePine","s74_snow_sprite_034"],"members":[{"alias":"s74_snow_sprite_016","role":"primary"},{"alias":"spruce","role":"secondary"},{"alias":"littlePine","role":"accent"},{"alias":"s74_snow_sprite_034","role":"secondary"}]},{"id":"SN-06","region":"snow","name":"霜枝红果背风岩","scale_tier":"次景群","main_priority":7,"exclusive_group":null,"total_solid_cells":12,"bbox_wh":[4,4],"intent":"挂霜红果树映衬大块雪岩与积雪灌木，用一抹暖红点亮冬雪冷色调。","non_deformable":["s74_snow_hero_frosted_berry_tree","s74_snow_hero_snow_rock","s74_snow_sprite_034"],"members":[{"alias":"s74_snow_hero_frosted_berry_tree","role":"primary"},{"alias":"s74_snow_hero_snow_rock","role":"secondary"},{"alias":"s74_snow_sprite_034","role":"secondary"},{"alias":"s74_snow_sprite_011","role":"ground_low"}]},{"id":"SN-07","region":"snow","name":"岩角暖灯石阶歇处","scale_tier":"紧凑岛","main_priority":6,"exclusive_group":null,"total_solid_cells":5,"bbox_wh":[3,3],"intent":"积雪岩配暖光门灯、低矮石阶与雪堆底饰，适合贴近路旁作暖色视觉路标。","non_deformable":["s74_snow_hero_snow_rock","s74_snow_hero_warm_porch_lamp","s74_snow_hero_bath_steps"],"members":[{"alias":"s74_snow_hero_snow_rock","role":"primary"},{"alias":"s74_snow_hero_warm_porch_lamp","role":"accent"},{"alias":"s74_snow_hero_bath_steps","role":"ground_low"},{"alias":"s74_snow_sprite_007","role":"ground_low"}]},{"id":"SN-08","region":"snow","name":"小星杉雪丘点景","scale_tier":"紧凑岛","main_priority":5,"exclusive_group":null,"total_solid_cells":2,"bbox_wh":[2,2],"intent":"小金星树、小雪松与圆雪灌木组成的 2×2 微型节庆岛，专配高密路网窄空地。","non_deformable":["littleStar","littlePine"],"members":[{"alias":"littleStar","role":"primary"},{"alias":"littlePine","role":"secondary"},{"alias":"s74_snow_sprite_007","role":"ground_low"},{"alias":"s74_snow_sprite_011","role":"ground_low"}]},{"id":"AN-01","region":"ancient","name":"盘错古根抱铭碑","scale_tier":"主地标","main_priority":10,"exclusive_group":null,"total_solid_cells":8,"bbox_wh":[4,3],"intent":"3×2 巨型盘错古根怀抱刻纹苔碑，脚边丛生蘑菇蕨与古苔地被，确立远古森林苍老气韵。","non_deformable":["s74_ancient_hero_ancient_roots","s74_ancient_hero_moss_marker","s74_ancient_fern_caps"],"members":[{"alias":"s74_ancient_hero_ancient_roots","role":"primary"},{"alias":"s74_ancient_hero_moss_marker","role":"accent"},{"alias":"s74_ancient_fern_caps","role":"accent"},{"alias":"s74_ancient_hero_tiny_ground_cover","role":"ground_low"}]},{"id":"AN-02","region":"ancient","name":"青芽古石遗迹门","scale_tier":"主地标","main_priority":9,"exclusive_group":"ancient_major_ruin","total_solid_cells":11,"bbox_wh":[5,3],"intent":"3×2 长出嫩芽的古石拱门配苔石与藤蔓旧陶罐，远观极具遗迹仪式感。","non_deformable":["s74_ancient_sprout_gate","s74_ancient_hero_moss_stone","s74_ancient_ivy_urns"],"members":[{"alias":"s74_ancient_sprout_gate","role":"primary"},{"alias":"s74_ancient_hero_moss_stone","role":"secondary"},{"alias":"s74_ancient_ivy_urns","role":"accent"},{"alias":"s74_ancient_hero_tiny_ground_cover","role":"ground_low"}]},{"id":"AN-03","region":"ancient","name":"青玉藏殿苔灯庭","scale_tier":"主地标","main_priority":9,"exclusive_group":"ancient_major_ruin","total_solid_cells":12,"bbox_wh":[4,4],"intent":"2×2 青玉藏殿旁立石雕苔灯与平滑苔石，底饰青蕨点缀，雅致肃穆。","non_deformable":["s74_ancient_hero_jade_archive","s74_ancient_moss_lamp","s74_ancient_hero_moss_stone"],"members":[{"alias":"s74_ancient_hero_jade_archive","role":"primary"},{"alias":"s74_ancient_moss_lamp","role":"secondary"},{"alias":"s74_ancient_hero_moss_stone","role":"secondary"},{"alias":"s74_ancient_hero_tiny_ground_cover","role":"ground_low"}]},{"id":"AN-04","region":"ancient","name":"残垣断墙苔蕨带","scale_tier":"边景林群","main_priority":8,"exclusive_group":null,"total_solid_cells":12,"bbox_wh":[5,3],"intent":"5×2 舒展石砌残墙带起藤蔓陶罐、菌蕨与矮苔石，勾勒遗迹长边层次而非厚实墙垛。","non_deformable":["s74_ancient_sprite_016","s74_ancient_ivy_urns","s74_ancient_fern_caps"],"members":[{"alias":"s74_ancient_sprite_016","role":"primary"},{"alias":"s74_ancient_ivy_urns","role":"accent"},{"alias":"s74_ancient_fern_caps","role":"accent"},{"alias":"s74_ancient_sprite_003","role":"ground_low"}]},{"id":"AN-05","region":"ancient","name":"古祭石盆汲水庭","scale_tier":"主地标","main_priority":8,"exclusive_group":null,"total_solid_cells":11,"bbox_wh":[5,3],"intent":"3×2 青苔雕纹祭水石盆配石灯与旧陶罐，构建幽静遗迹水庭。","non_deformable":["s74_ancient_ritual_basin","s74_ancient_moss_lamp","s74_ancient_ivy_urns"],"members":[{"alias":"s74_ancient_ritual_basin","role":"primary"},{"alias":"s74_ancient_moss_lamp","role":"secondary"},{"alias":"s74_ancient_ivy_urns","role":"accent"},{"alias":"s74_ancient_hero_tiny_ground_cover","role":"ground_low"}]},{"id":"AN-06","region":"ancient","name":"苔石断层菌蕨坡","scale_tier":"次景群","main_priority":7,"exclusive_group":null,"total_solid_cells":9,"bbox_wh":[4,3],"intent":"三组不同形态苔岩（001 / 007 / hero_moss_stone）叠落成自然岩坡，配蘑菇蕨点缀。","non_deformable":["s74_ancient_sprite_001","s74_ancient_sprite_007","s74_ancient_fern_caps"],"members":[{"alias":"s74_ancient_sprite_001","role":"primary"},{"alias":"s74_ancient_sprite_007","role":"secondary"},{"alias":"s74_ancient_fern_caps","role":"accent"},{"alias":"s74_ancient_sprite_003","role":"ground_low"},{"alias":"s74_ancient_hero_tiny_ground_cover","role":"ground_low"}]},{"id":"AN-07","region":"ancient","name":"铭石古灯迷雾角","scale_tier":"次景群","main_priority":6,"exclusive_group":null,"total_solid_cells":7,"bbox_wh":[4,3],"intent":"苔灯、长条石刻断块（2×1）与古铭碑围合出充满叙事感的小型遗迹角。","non_deformable":["s74_ancient_moss_lamp","s74_ancient_sprite_002","s74_ancient_hero_moss_marker"],"members":[{"alias":"s74_ancient_moss_lamp","role":"primary"},{"alias":"s74_ancient_sprite_002","role":"secondary"},{"alias":"s74_ancient_hero_moss_marker","role":"accent"},{"alias":"s74_ancient_hero_tiny_ground_cover","role":"ground_low"}]},{"id":"AN-08","region":"ancient","name":"旧陶苔碑遗迹空地","scale_tier":"紧凑岛","main_priority":5,"exclusive_group":null,"total_solid_cells":3,"bbox_wh":[2,2],"intent":"仅占 3 格零散小件的微型遗迹空地（旧陶罐 + 苔碑 + 蘑菇蕨 + 矮苔石），专治古森高密三路窄岛。","non_deformable":["s74_ancient_ivy_urns","s74_ancient_hero_moss_marker","s74_ancient_fern_caps"],"members":[{"alias":"s74_ancient_ivy_urns","role":"primary"},{"alias":"s74_ancient_hero_moss_marker","role":"secondary"},{"alias":"s74_ancient_fern_caps","role":"accent"},{"alias":"s74_ancient_sprite_003","role":"ground_low"}]}]};


/* ===== MODULE: 02d_runtime_rules.js ===== */
/* Latest Playtest Rules Sync & Historical Frozen (raw) vs Official Backend Effective Projection (m45.effective-policy/3.1)
 *
 * Reads DOT's official backend projection (`row.effective` + `row.raw`) whenever present.
 * When backend fields are NOT present (e.g., standalone local JSON import or dev mock):
 *  - Explicitly displays "后端实战投影尚未同步（缺少 effective 投影字段）"
 *  - Falls back to transparent deterministic source-rule mirror (m45_q04.gd / m45_session.gd / m45_q07.gd)
 *  - NEVER double-shrinks guard range and NEVER fabricates Godot combat pass receipts!
 */

const ALL_8_GUARDIANS_REF = {
  bigmouth: { name: '大嘴守卫', cost: 2, radius: 104, high_radius: 104, role: 'front' },
  healer:   { name: '叶帽医师', cost: 2, radius: 204, high_radius: 204, role: 'support' },
  fog:      { name: '雾团守护', cost: 3, radius: 180, high_radius: 180, role: 'front' },
  bell:     { name: '铃铛团子', cost: 3, radius: 202, high_radius: 202, role: 'support' },
  deepseek: { name: '鸡太美',   cost: 4, radius: 228, high_radius: 260, role: 'ranged' },
  claude:   { name: '萝卜猫',   cost: 4, radius: 220, high_radius: 252, role: 'ranged' },
  longneck: { name: '长颈哨兵', cost: 5, radius: 204, high_radius: 236, role: 'ranged' },
  mushroom: { name: '蘑菇投手', cost: 6, radius: 228, high_radius: 260, role: 'ranged' }
};
const GUARD_IDS_8 = ['bigmouth', 'healer', 'fog', 'bell', 'deepseek', 'claude', 'longneck', 'mushroom'];

const RANGED_ATTACK_ACTORS = new Set(['fog', 'deepseek', 'claude', 'longneck', 'mushroom']);

/**
 * Inspect candidate & its rowMeta for Trial v4 (m45.trial-v4/4.0) and v3.1 (m45.effective-policy/3.1).
 */
function detectBackendRuntimeProjection(c) {
  if (!c) {
    return { synced: false, partial: false, source: 'none', schema: null, statusText: '未载入候选', missingFields: [], raw: null, effective: null, trialV4: null, receipts: null, expWaves: null };
  }
  const meta = getRowMeta(c);
  const tv5 = meta?.trial_v5 || null;
  const tv4 = tv5 || (meta?.view === 'effective' ? null : meta?.trial_v4) || (c.rules_schema === 'm45.trial-v4/4.0' ? meta?.effective : null) || null;
  const eff90 = meta?.effective || c.runtime_projection || c.effective_runtime || null;
  const raw = meta?.raw || (!c.view_only ? c : null);
  const receipts = meta?.receipts || null;
  const expWaves = meta?.exp_waves || null;

  if (tv4 && tv4.native && tv4.native.actors) {
    return {
      synced: true,
      isTrialV4: true,
      partial: false,
      source: tv5 ? 'backend_trial_v5' : 'backend_trial_v4',
      trialV5: tv5,
      v5Receipts: meta?.receipts_v5 || null,
      v5Awards: meta?.v5_awards || null,
      v5Crop: meta?.v5_crop || null,
      schema: tv4.schema || 'm45.trial-v4/4.0',
      effectiveId: tv4.effective_id || null,
      rulesSha: tv4.v4_rules_sha256 || tv4.rules_sha256 || null,
      scope: tv4.scope || 'Trial v4 runtime-rule projection, not a combat outcome',
      statusText: tv5 ? 'V5 实际运行规则已同步；不是真人试玩回执' : `已同步 Trial v4 后端投影（${tv4.schema || 'm45.trial-v4/4.0'} · 60%对敌射程 · 非战斗胜负）`,
      missingFields: [],
      raw,
      effective: tv4,
      legacy90: eff90,
      trialV4: tv4,
      receipts,
      expWaves
    };
  }

  if (eff90 && eff90.native && eff90.native.actors) {
    return {
      synced: true,
      isTrialV4: false,
      partial: false,
      source: 'backend_effective',
      schema: eff90.schema || c.rules_schema || 'm45.effective-policy/3.1',
      effectiveId: eff90.effective_id || c.effective_id || null,
      rulesSha: eff90.rules_sha256 || null,
      scope: eff90.scope || 'runtime-rule projection, not a combat outcome',
      statusText: `已同步后端实战有效数据投影（${eff90.schema || 'm45.effective-policy/3.1'} · 非战斗胜负）`,
      missingFields: [],
      raw,
      effective: eff90,
      legacy90: eff90,
      trialV4: null,
      receipts,
      expWaves
    };
  }

  // Case: candidate itself is a view_only effective JSON imported without paired raw/effective envelope
  if (c.view_only && c.rules_schema) {
    return {
      synced: false,
      partial: true,
      source: 'view_only_without_raw',
      schema: c.rules_schema,
      statusText: `仅含有效视图（${c.rules_schema}），缺少成对原始冻结 raw 对照`,
      missingFields: ['row.raw(历史冻结原稿)', 'row.effective.native(原射程与释放格明细)'],
      raw: null,
      effective: null
    };
  }

  // Historical frozen or local JSON without backend effective projection
  const missing = ['row.effective (m45.effective-policy/3.1)', 'effective.native.actors(原/缩10%射程)', 'effective.report.heat(缩10%后逐格覆盖)'];
  if (c.qid === 'Q04' || c.goal?.special?.kind === 'counterraid') missing.push('effective.native.counterraid + released_legacy_footprints');
  if (c.qid === 'Q07' || c.goal?.special?.kind === 'escort') missing.push('effective.native.ambushes(安全距离重算)');

  return {
    synced: false,
    partial: false,
    source: 'unsynced_source_mirror',
    schema: null,
    statusText: '后端实战有效数据尚未同步（无 effective 字段；下方为源码规则对照，非Godot实测）',
    missingFields: missing,
    raw,
    effective: null
  };
}

/**
 * Return exact 3-tier radii (Original 100% -> Handover 90% -> Trial v4 60% non-melee enemy attack)
 * + highground (+32px added ONCE after base). Strictly reads backend actors first (zero double-scaling!).
 */
function getAllGuardianRanges(c) {
  const proj = detectBackendRuntimeProjection(c);
  const v4Actors = proj.trialV4?.native?.actors || null;
  const l90Actors = proj.legacy90?.native?.actors || null;
  const rawActors = proj.raw?.report?.actors || null;
  const curActors = c?.report?.actors || {};

  return GUARD_IDS_8.map(id => {
    const ref = ALL_8_GUARDIANS_REF[id];
    const ea = v4Actors?.[id] || l90Actors?.[id] || null;
    const ra = rawActors?.[id] || null;
    const ca = curActors?.[id] || null;
    const isRangedAtk = RANGED_ATTACK_ACTORS.has(id);

    let unlocked, cost, origRadius, origHighRadius, legacy90Radius, legacy90HighRadius, effRadius, effHighRadius, fromBackend;
    if (v4Actors?.[id]) {
      const a4 = v4Actors[id];
      unlocked = Boolean(a4.unlocked);
      cost = Number(a4.cost ?? ca?.cost ?? ref.cost);
      origRadius = Number(a4.original_radius ?? ra?.radius ?? ref.radius);
      origHighRadius = Number(a4.original_high_radius ?? ra?.high_radius ?? ref.high_radius);
      legacy90Radius = Number(a4.legacy_90_radius ?? Math.floor(origRadius * 0.9 + 0.5));
      legacy90HighRadius = Number(a4.legacy_90_high_radius ?? (legacy90Radius + Math.max(0, origHighRadius - origRadius)));
      effRadius = Number(a4.radius);
      effHighRadius = Number(a4.high_radius);
      fromBackend = true;
    } else if (l90Actors?.[id]) {
      const a9 = l90Actors[id];
      unlocked = Boolean(a9.unlocked);
      cost = Number(a9.cost ?? ca?.cost ?? ref.cost);
      origRadius = Number(a9.original_radius ?? ra?.radius ?? ref.radius);
      origHighRadius = Number(a9.original_high_radius ?? ra?.high_radius ?? ref.high_radius);
      const hb = Math.max(0, origHighRadius - origRadius);
      legacy90Radius = Number(a9.radius);
      legacy90HighRadius = Number(a9.high_radius);
      effRadius = isRangedAtk ? Math.floor(legacy90Radius * 0.6 + 0.5) : legacy90Radius;
      effHighRadius = effRadius + hb;
      fromBackend = true;
    } else {
      unlocked = Boolean(ca);
      cost = Number(ca?.cost ?? ref.cost);
      origRadius = Number(ra?.radius ?? ca?.radius ?? ref.radius);
      origHighRadius = Number(ra?.high_radius ?? ca?.high_radius ?? ref.high_radius);
      const hb = Math.max(0, origHighRadius - origRadius);
      legacy90Radius = Math.floor(origRadius * 0.9 + 0.5);
      legacy90HighRadius = legacy90Radius + hb;
      effRadius = isRangedAtk ? Math.floor(legacy90Radius * 0.6 + 0.5) : legacy90Radius;
      effHighRadius = effRadius + hb;
      fromBackend = false;
    }

    const highBonus = Math.max(0, origHighRadius - origRadius);
    return {
      id,
      name: ca?.name || guards[id] || ref.name,
      role: ca?.role || ref.role,
      isRangedAtk,
      cost,
      unlocked,
      openingAffordable: Boolean(ca?.opening_affordable),
      origRadius,
      origHighRadius,
      legacy90Radius,
      legacy90HighRadius,
      highBonus,
      effRadius,
      effHighRadius,
      deltaPx: effRadius - origRadius,
      deltaFrom90Px: effRadius - legacy90Radius,
      deltaPct: origRadius ? Math.round(((effRadius - origRadius) / origRadius) * 1000) / 10 : 0,
      fromBackend
    };
  });
}

function getGuardRangeForCell(c, actorId, cellId) {
  const list = getAllGuardianRanges(c);
  const info = list.find(x => x.id === actorId) || list[0];
  if (!info) return null;
  const isHigh = c?.goal?.high_cell != null && Number(c.goal.high_cell) === Number(cellId);
  return {
    ...info,
    isHigh,
    activeOrig: isHigh ? info.origHighRadius : info.origRadius,
    activeLegacy90: isHigh ? info.legacy90HighRadius : info.legacy90Radius,
    activeEff: isHigh ? info.effHighRadius : info.effRadius
  };
}

/**
 * Exact continuous segment-circle intersection matching tools/m45_capacity.py::intervals().
 */
function computeCellCoverageForRadius(c, siteCell, radius) {
  if (!c?.route?.expanded || siteCell < 0 || !(radius > 0)) return null;
  const [ox, oy] = xyOf(siteCell);
  const r2 = radius * radius;
  const expanded = c.route.expanded;
  const intervalsByLane = [];
  const coverByLane = [];
  const coveredWorldSegments = [];
  let totalCoveredPx = 0;
  let totalRoadPx = 0;
  let maxPasses = 0;
  let earliestContactPx = Infinity;

  for (let li = 0; li < expanded.length; li++) {
    const p = expanded[li];
    const laneLenPx = Math.max(1, (p.length - 1) * TILE);
    totalRoadPx += laneLenPx;
    const ivs = [];
    for (let i = 0; i + 1 < p.length; i++) {
      const a = p[i], b = p[i + 1];
      const ax = (a[0] - ox) * TILE;
      const ay = (a[1] - oy) * TILE;
      const dx = b[0] - a[0];
      const dy = b[1] - a[1];
      const dot = ax * dx + ay * dy;
      const cross = ax * dy - ay * dx;
      const disc = r2 - cross * cross;
      if (disc < 0) continue;
      const root = Math.sqrt(disc);
      const lo = Math.max(0, -dot - root);
      const hi = Math.min(TILE, -dot + root);
      if (hi <= lo) continue;

      const [awx, awy] = world(a);
      coveredWorldSegments.push([awx + dx * lo, awy + dy * lo, awx + dx * hi, awy + dy * hi, li]);

      const segStart = i * TILE + lo;
      const segEnd = i * TILE + hi;
      if (ivs.length && segStart <= ivs[ivs.length - 1][1] + 0.001) {
        ivs[ivs.length - 1][1] = segEnd;
      } else {
        ivs.push([segStart, segEnd]);
      }
    }
    const laneCovPx = ivs.reduce((s, [u, v]) => s + (v - u), 0);
    totalCoveredPx += laneCovPx;
    intervalsByLane.push(ivs);
    coverByLane.push(Number((laneCovPx / laneLenPx).toFixed(3)));
    if (ivs.length > maxPasses) maxPasses = ivs.length;
    if (ivs.length && ivs[0][0] < earliestContactPx) earliestContactPx = ivs[0][0];
  }

  const cornerSet = new Set();
  for (const pts of c.route.paths || []) {
    for (let i = 1; i + 1 < pts.length; i++) cornerSet.add(idx(pts[i]));
  }
  for (const j of c.route.junctions || []) cornerSet.add(idx(j.cell));
  const cornersCovered = [];
  for (const ck of cornerSet) {
    const [cx, cy] = xyOf(ck);
    const d2 = ((cx - ox) ** 2 + (cy - oy) ** 2) * TILE * TILE;
    if (d2 <= r2 + 0.01) cornersCovered.push(ck);
  }

  const treasuresCovered = [];
  for (const kind of Object.keys(c.goal?.boxes || {})) {
    const cells = footprint(c.goal, kind);
    const minD2 = Math.min(...cells.map(bk => {
      const [bx, by] = xyOf(bk);
      return ((bx - ox) ** 2 + (by - oy) ** 2) * TILE * TILE;
    }));
    if (minD2 <= r2 + 0.01) treasuresCovered.push(kind);
  }

  return {
    siteCell,
    radius,
    intervalsByLane,
    coverByLane,
    avgCover: coverByLane.length ? Number((coverByLane.reduce((s, v) => s + v, 0) / coverByLane.length).toFixed(3)) : 0,
    totalCoveredPx: Math.round(totalCoveredPx),
    totalRoadPx,
    passes: maxPasses,
    contactPx: Number.isFinite(earliestContactPx) ? Math.round(earliestContactPx * 10) / 10 : null,
    cornersCovered,
    totalCorners: cornerSet.size,
    treasuresCovered,
    coveredWorldSegments
  };
}

function compareSeatRangeDelta(c, siteCell, actorId) {
  const gp = getGuardRangeForCell(c, actorId, siteCell);
  if (!gp) return null;
  const orig = computeCellCoverageForRadius(c, siteCell, gp.activeOrig);
  const legacy90 = computeCellCoverageForRadius(c, siteCell, gp.activeLegacy90);
  const eff = computeCellCoverageForRadius(c, siteCell, gp.activeEff);
  if (!orig || !eff) return null;
  return {
    guard: gp,
    orig,
    legacy90: legacy90 || orig,
    eff,
    lostPx: Math.max(0, orig.totalCoveredPx - eff.totalCoveredPx),
    lostPct: orig.totalCoveredPx > 0 ? Math.round(((orig.totalCoveredPx - eff.totalCoveredPx) / orig.totalCoveredPx) * 1000) / 10 : 0,
    lostFrom90Px: legacy90 ? Math.max(0, legacy90.totalCoveredPx - eff.totalCoveredPx) : 0,
    lostFrom90Pct: legacy90 && legacy90.totalCoveredPx > 0 ? Math.round(((legacy90.totalCoveredPx - eff.totalCoveredPx) / legacy90.totalCoveredPx) * 1000) / 10 : 0,
    lostCorners: (legacy90 || orig).cornersCovered.filter(k => !eff.cornersCovered.includes(k)),
    lostTreasures: (legacy90 || orig).treasuresCovered.filter(k => !eff.treasuresCovered.includes(k)),
    lostPasses: Math.max(0, (legacy90 || orig).passes - eff.passes)
  };
}

/**
 * Counterraid (Q04 / Q22) Historical Frozen vs Official Backend Effective Projection Diff.
 */
function computeQ04RuntimeDiff(c) {
  if (!c || (c.goal?.special?.kind !== 'counterraid' && c.qid !== 'Q04')) return null;
  const proj = detectBackendRuntimeProjection(c);
  const rawSp = proj.raw?.goal?.special || c.goal?.special || {};
  const effSp = proj.effective?.goal?.special || null;
  const effRaids = proj.effective?.native?.counterraid || null;
  const hasBackend = Boolean(effSp && Array.isArray(effRaids) && effRaids.length > 0);

  const rawMarkers = (rawSp.markers || []).filter(m => ['counterraid_nest', 'den', 'nest'].includes(m.type));
  const frozenReserved = Array.isArray(rawSp.reserved_cells) ? rawSp.reserved_cells.map(idx) : [];
  const expanded = c.route?.expanded || [];

  const liveNests = rawMarkers.map((rm, i) => {
    const lane = rm.lane != null ? Number(rm.lane) : i;
    const em = hasBackend ? (effSp.markers || []).find(x => x.id === rm.id) : null;
    const er = hasBackend ? effRaids.find(x => x.id === rm.id) : null;
    const entryXy = expanded[lane]?.[0] || xyOf(rm.cell);
    const portalCell = em?.cell != null ? idx(em.cell) : (er?.cell != null ? idx(er.cell) : idx(entryXy));
    const portalPt = Array.isArray(em?.point) ? em.point : world(portalCell);
    const liveEnemy = er?.enemy || em?.enemy || (rm.id === 'south' && rm.enemy === 'wind_hare' ? 'burrow_mole' : (rm.enemy || 'shell_thrower'));
    const liveThreat = liveEnemy === 'burrow_mole' ? '遁地绕过前排' : '远程投掷压前排';
    const liveLabel = er?.label || em?.label || (liveEnemy === 'burrow_mole' ? '中窝 · 掘地小鼹鼠×2' : (rm.label || rm.id));
    return {
      id: rm.id,
      lane,
      frozenCell: idx(rm.cell),
      frozenPoint: Array.isArray(rm.point) ? rm.point : world(rm.cell),
      frozenFootprint: Array.isArray(rm.footprint) ? rm.footprint.map(idx) : [idx(rm.cell)],
      frozenEnemy: rm.enemy || (i === 0 ? 'shell_thrower' : 'wind_hare'),
      frozenLabel: rm.label || rm.id,
      liveCell: portalCell,
      liveFootprint: Array.isArray(em?.footprint) ? em.footprint.map(idx) : [portalCell],
      livePoint: portalPt,
      liveEnemy,
      liveEnemyName: ENEMY_CATALOG[liveEnemy]?.name || liveEnemy,
      frozenEnemyName: ENEMY_CATALOG[rm.enemy]?.name || rm.enemy || '未知',
      liveThreat,
      liveLabel
    };
  });

  const releasedCells = hasBackend
    ? (proj.effective.scene?.released_legacy_footprints || []).map(idx)
    : frozenReserved;

  const isLegacyShifted = releasedCells.length > 0 || liveNests.some(n => n.frozenCell !== n.liveCell || n.frozenEnemy !== n.liveEnemy);

  return {
    kind: 'counterraid',
    fromBackend: hasBackend,
    statusLabel: hasBackend
      ? `已同步后端 ${proj.schema} 实战投影`
      : 'Q04 源码规则对照（m45_q04.gd · 后端未同步）',
    nests: liveNests,
    frozenReserved,
    liveReserved: [],
    releasedCells,
    releasedCount: releasedCells.length,
    isLegacyShifted,
    highThreatCombo: liveNests.map(n => `${n.liveEnemyName}×2`).join(' + '),
    summary: isLegacyShifted
      ? `怪物窝由原离路 2×2 绑定至真实出怪口（格 ${liveNests.map(n => n.liveCell).join('/')}），释放原 ${releasedCells.length} 格；高威胁组合：${liveNests.map(n => n.liveEnemyName + '×2').join(' + ')}。`
      : `本关按新规原生绑定真实出怪口（格 ${liveNests.map(n => n.liveCell).join('/')}），零离路废占格；高威胁组合：${liveNests.map(n => n.liveEnemyName + '×2').join(' + ')}。`
  };
}

function _q07Along(points, d) {
  const maxI = Math.max(0, points.length - 2);
  const i = Math.max(0, Math.min(Math.floor(d / TILE), maxI));
  const a = points[i], b = points[i + 1] || a;
  const frac = d / TILE - i;
  return [60 + (a[0] + (b[0] - a[0]) * frac) * TILE, 88 + (a[1] + (b[1] - a[1]) * frac) * TILE];
}

function _q07Dist(p, q) {
  return Math.hypot(p[0] - q[0], p[1] - q[1]);
}

function _q07Landing(points, car, length, prior) {
  const origin = _q07Along(points, car);
  const gaps = prior.length === 0
    ? [120, 144, -160, -112, -144, 100, -100]
    : [-112, 144, -160, 120, -100, 100, 168, -172];
  for (const gap of gaps) {
    const d = car + gap;
    if (d < length * 0.10 || d > length * 0.92) continue;
    const pos = _q07Along(points, d);
    if (_q07Dist(origin, pos) < 78.0) continue;
    if (prior.some(old => _q07Dist(_q07Along(points, old), pos) < 42.0)) continue;
    return d;
  }
  return -1;
}

/**
 * Escort (Q07 / Q18) Historical Frozen vs Official Backend Effective Ambush Projection Diff.
 */
function computeQ07RuntimeDiff(c) {
  if (!c || (c.goal?.special?.kind !== 'escort' && c.qid !== 'Q07')) return null;
  const proj = detectBackendRuntimeProjection(c);
  const rawSp = proj.raw?.goal?.special || c.goal?.special || {};
  const v4Esc = proj.trialV4?.trial_v4?.escort || null;
  const isFourSeg = Boolean(v4Esc && v4Esc.mode === 'seven_waves_four_segments');
  const effAmbushes = (isFourSeg ? proj.trialV4?.native?.ambushes : null) || proj.effective?.native?.ambushes || null;
  const hasBackend = Boolean(Array.isArray(effAmbushes) && effAmbushes.length > 0);

  const stations = isFourSeg ? (v4Esc.stations || []) : (Array.isArray(rawSp.stations) ? rawSp.stations : []);
  const wavePlan = isFourSeg ? (v4Esc.wave_plan || []) : [];
  const rawAmbushes = Array.isArray(rawSp.ambushes) ? rawSp.ambushes : [];
  const points = c.route?.expanded?.[rawSp.lane ?? 0] || [];
  if (points.length < 2 || !stations.length) return null;

  const length = (points.length - 1) * TILE;
  const speed = Number(rawSp.speed || 58);

  const rows = [];
  if (hasBackend) {
    const byWavePts = new Map();
    for (const ea of effAmbushes) {
      const ra = rawAmbushes.find(x => x.wave === ea.wave && x.source_index === ea.source_index) || ea;
      const carPx = Number(ea.car_distance_px ?? 0);
      const carPt = _q07Along(points, carPx);
      const carCellPt = points[Math.max(0, Math.min(points.length - 1, Math.round(carPx / TILE)))];
      const frozenPx = Number(ra.distance_px ?? (Number(ea.authored_progress ?? ra.progress ?? 0) * length));
      const frozenPt = _q07Along(points, frozenPx);
      const frozenCarGapPx = Math.round(_q07Dist(carPt, frozenPt));
      const livePt = Array.isArray(ea.point) ? ea.point : _q07Along(points, Number(ea.distance_px));
      const prevPts = byWavePts.get(ea.wave) || [];
      const minSiblingGapPx = prevPts.length ? Math.round(Math.min(...prevPts.map(op => _q07Dist(op, livePt)))) : null;
      prevPts.push(livePt);
      byWavePts.set(ea.wave, prevPts);
      const warnTicks = Number(ea.at_tick) - Number(ea.warning_tick);

      rows.push({
        id: ea.id || `ambush-${ea.wave}-${ea.source_index}`,
        wave: Number(ea.wave),
        sourceIndex: ea.source_index,
        enemy: ea.enemy,
        enemyName: ENEMY_CATALOG[ea.enemy]?.name || ea.enemy || '伏兵',
        atTick: Number(ea.at_tick),
        warningTick: Number(ea.warning_tick),
        warningTicks: warnTicks,
        warningSec: Number((warnTicks / 20).toFixed(2)),
        warning3sOk: warnTicks === 60,
        carPx: Math.round(carPx),
        carCell: idx(carCellPt),
        frozenCell: idx(ra.cell),
        frozenPx: Math.round(frozenPx),
        frozenCarGapPx,
        frozenTooCloseToCart: frozenCarGapPx < 78,
        liveCell: idx(ea.cell),
        livePx: Math.round(Number(ea.distance_px)),
        livePoint: livePt,
        liveCarGapPx: Math.round(Number(ea.world_clearance_min_warn_window_px ?? ea.world_clearance_px ?? _q07Dist(carPt, livePt))),
        roadClearanceCells: ea.clearance_cells ?? null,
        unintervenedHitSec: ea.unintervened_hit_seconds ?? null,
        tier: ea.tier ?? null,
        minSiblingGapPx,
        validLanding: true,
        moved: idx(ea.cell) !== idx(ra.cell) || Math.abs(Number(ea.distance_px) - frozenPx) >= 8
      });
    }
  } else {
    const byWave = new Map();
    rawAmbushes.forEach((a, i) => {
      const w = Number(a.wave || 1);
      if (!byWave.has(w)) byWave.set(w, []);
      byWave.get(w).push({ ...a, _idx: i });
    });
    for (const [waveNum, list] of [...byWave.entries()].sort((a, b) => a[0] - b[0])) {
      const wi = waveNum - 1;
      const prev = wi <= 0 ? 0 : Number(stations[wi - 1]?.progress || 0) * length;
      const target = Number(stations[wi]?.progress ?? 1) * length;
      const landings = [];
      for (const amb of list) {
        const carPx = Math.min(target, prev + Number(amb.at_tick || 0) * speed * 0.05);
        const carPt = _q07Along(points, carPx);
        const carCell = idx(points[Math.max(0, Math.min(points.length - 1, Math.round(carPx / TILE)))]);
        const frozenPx = Number(amb.distance_px ?? (Number(amb.progress || 0) * length));
        const frozenCarGapPx = Math.round(_q07Dist(carPt, _q07Along(points, frozenPx)));
        const livePx = _q07Landing(points, carPx, length, landings);
        const validLanding = livePx >= 0;
        if (validLanding) landings.push(livePx);
        const livePt = validLanding ? _q07Along(points, livePx) : _q07Along(points, frozenPx);
        const liveCell = validLanding ? idx(points[Math.max(0, Math.min(points.length - 1, Math.round(livePx / TILE)))]) : idx(amb.cell);
        const minSiblingGapPx = validLanding && landings.length > 1
          ? Math.round(Math.min(...landings.slice(0, -1).map(old => _q07Dist(_q07Along(points, old), livePt))))
          : null;
        const warnTicks = Number(amb.at_tick) - Number(amb.warning_tick);
        rows.push({
          id: `ambush-${amb.wave}-${amb.source_index ?? amb._idx}`,
          wave: waveNum,
          sourceIndex: amb.source_index ?? amb._idx,
          enemy: amb.enemy,
          enemyName: ENEMY_CATALOG[amb.enemy]?.name || amb.enemy || '伏兵',
          atTick: Number(amb.at_tick),
          warningTick: Number(amb.warning_tick),
          warningTicks: warnTicks,
          warningSec: Number((warnTicks / 20).toFixed(2)),
          warning3sOk: warnTicks === 60,
          carPx: Math.round(carPx),
          carCell,
          frozenCell: idx(amb.cell),
          frozenPx: Math.round(frozenPx),
          frozenCarGapPx,
          frozenTooCloseToCart: frozenCarGapPx < 78,
          liveCell,
          livePx: validLanding ? Math.round(livePx) : null,
          livePoint: livePt,
          liveCarGapPx: validLanding ? Math.round(_q07Dist(carPt, livePt)) : null,
          minSiblingGapPx,
          validLanding,
          moved: liveCell !== idx(amb.cell) || Math.abs((livePx || 0) - frozenPx) >= 8
        });
      }
    }
  }

  const shiftedCount = rows.filter(r => r.moved).length;
  const frozenCloseCount = rows.filter(r => r.frozenTooCloseToCart).length;
  const allWarn3s = rows.every(r => r.warning3sOk);
  const minClear = isFourSeg ? 140 : 78;
  const allSafe = rows.every(r => r.validLanding && (r.liveCarGapPx == null || r.liveCarGapPx >= minClear));

  return {
    kind: 'escort',
    isFourSeg,
    stations,
    wavePlan,
    fromBackend: hasBackend,
    statusLabel: isFourSeg ? `Trial v4 七波四段护送（${proj.schema}）` : (hasBackend ? `已同步后端 ${proj.schema} 伏击投影` : 'Q07 源码规则对照（m45_q07.gd · 后端未同步）'),
    routeLengthPx: length,
    routeSteps: points.length - 1,
    speed,
    ambushes: rows,
    shiftedCount,
    frozenCloseCount,
    allWarn3s,
    allSafe,
    summary: isFourSeg
      ? `Trial v4 七波四段（${points.length - 1}步 · 4站 · 单波行进/双波驻守）：${rows.length} 处伏击全部按 4–6 格路距与双时刻直线距离校验，3秒预警：${allWarn3s ? '完整保留' : '异常'}。`
      : `共 ${rows.length} 处伏击：按菜车进度重选安全落点（移位 ${shiftedCount} 处，原冻结贴车<78px ${frozenCloseCount} 处→现全部≥78px且双伏击≥42px：${allSafe ? '满足' : '需查'}，3秒/60t预警：${allWarn3s ? '完整保留' : '异常'}）。`
  };
}

function buildRuntimeRuleComparison(c) {
  if (!c) return null;
  const proj = detectBackendRuntimeProjection(c);
  const guardians = getAllGuardianRanges(c);
  const q04 = computeQ04RuntimeDiff(c);
  const q07 = computeQ07RuntimeDiff(c);

  const unlockedRanged = guardians.find(g => g.unlocked && g.role === 'ranged') || guardians.find(g => g.unlocked) || guardians[0];
  const keySeats = [...new Set([...(c.report?.advantages || []), ...(c.report?.districts || []).map(d => d.cell), c.goal?.high_cell].filter(k => k != null && k >= 0))].slice(0, 6);
  const seatImpacts = unlockedRanged ? keySeats.map(k => compareSeatRangeDelta(c, k, unlockedRanged.id)).filter(Boolean) : [];
  const avgLostPct = seatImpacts.length
    ? Math.round((seatImpacts.reduce((s, x) => s + x.lostPct, 0) / seatImpacts.length) * 10) / 10
    : null;
  const droppedTreasureSeats = seatImpacts.filter(x => x.lostTreasures.length > 0).length;

  return {
    projection: proj,
    guardians,
    unlockedCount: guardians.filter(g => g.unlocked).length,
    rangeRefGuard: unlockedRanged,
    seatImpacts,
    avgLostPct,
    droppedTreasureSeats,
    q04,
    q07
  };
}


/* ===== MODULE: 02e_v5_ledger.js ===== */
/* Explicit V5 inspector, never re-label an older battle as a V5 pass. */
function renderV5Ledger(host, proj) {
  const p=proj.trialV5, v=p.trial_v5, m=v.map, qa=proj.v5Receipts || {};
  const panel=cl(el('div'),'rule-diff-card');
  panel.dataset.version='v5';
  const line=(label,value)=>panel.append(el('div',label+'：'+String(value)));
  const details=(label,data)=>{
    const d=el('details');d.append(el('summary',label));
    const pre=el('pre',JSON.stringify(data,null,2));pre.style.whiteSpace='pre-wrap'; d.append(pre);panel.append(d);
  };
  panel.append(el('strong','V5 · 本图真实参数与验证'));
  const r=m.route_metrics;
  line('地图',[m.slot,r?'实际主路 '+(r.steps)+' 步':'沿用原道路',m.geometry_changed?'派生几何':'',v.challenge?'手操挑战':''].filter(Boolean).join(' · '));
  line('2粮封格',(m.prior_effective_seals || []).join('、')+' → '+m.seals.join('、'));
  line('各波直接来敌',v.wave_counts.join(' / '));
  if(v.boss) line('真实首领',v.boss.effective_hp+' HP · 移速 '+v.boss.effective_speed+'（原始×'+v.boss.speed_multiplier+'） · W'+v.boss.boss_wave+' 出场、W'+v.boss.cleanup_wave+' 清尾');
  if(p.trial_v4.outpost) line('前哨',p.trial_v4.outpost.condition+'，另得 '+p.trial_v4.outpost.reward_coins+' 模拟金币');
  if(r)details('逐路行程、护送停靠与预警',r);
  line('进化',v.growth.cost_each+'粮 / 阶；攻击或治疗 '+v.growth.power_pct.join('/').replaceAll('/','% / ')+'%；范围按角色与高地单列');
  line('种田',proj.v5Crop?'首收 1/1；后续作物本体 '+proj.v5Crop.v4.join('/')+' → '+proj.v5Crop.v5.join('/')+'，天赋/地形另列':'未载入本图折算');
  details('八伙伴真实基础、一进、二进平地和高地射程',v.actor_stages);
  line('可见体量','鸡太美为标尺 · 进化 '+v.appearance.tier_scale.join(' / ')+' 倍');
  line('宝物','95% 为 100–600 模拟金币，四格合一份；战斗粮单独记账');
  details('本图封格取舍与免费替代',m.changes);
  if(proj.v5Awards)details('每个宝物的固定UID、占格与实际金币',proj.v5Awards);
  if(proj.expWaves)details('试验怪潮（不替代原波）',{theme:proj.expWaves.theme,intent:proj.expWaves.intent,burn_stagger:proj.expWaves.burn_stagger,revision:proj.expWaves.wave_experiment});
  if(qa.status==='matched'){
    line('实测来源','同候选 + 同规则指纹；模型、实窗、压力分列');
    const normal=qa.normal_grain || {};
    line('常规主动策略',normal.active_wins===undefined?'未验证':String(normal.active_wins)+' 胜 / '+String(normal.active_losses ?? 0)+' 负（同图同规则的常规策略）');
    const challenge=qa.challenge_grain || {};
    line('挑战专项策略',challenge.active_wins===undefined?'未验证':String(challenge.active_wins)+' 胜 / '+String(challenge.active_defeats ?? 0)+' 负；不并入常规胜率');
    if(challenge.winning_profiles?.length) line('专项合法胜法',challenge.winning_profiles.join(' / '));
    const budget=(qa.model || []).filter(x=>x.suite==='budget');
    line('成长预算对照',budget.length?budget.length+' 组；见各预算实际波次记录，不计入常规胜率':'未验证');
    line('故意失守',String(normal.intentional_losses ?? (qa.intentional || []).length)+' 局（仅验证失败路径）');
    for(const run of (qa.model || [])){
      const ledger=(run.waves || []).map(w=>{const l=w.ledger || {};return 'W'+w.wave+' 开局'+(l.opening??'–')+' 收成+'+(l.harvest??'–')+' 招募-'+(l.recruit??'–')+' 开地-'+(l.unseal??'–')+' 一进-'+(l.E1??'–')+' 二进-'+(l.E2??'–')+' 技能-'+(l.tools??'–')+' 其余'+(l.other_net??'–')+' → '+(l.closing??'–')+'粮';});
      details((run.profile || run.suite)+'：'+(run.outcome==='victory'?'胜':run.outcome==='defeat'?'负':run.outcome)+' · 仓'+String(run.hp??'–')+' · 首进W'+String(run.e1_first_wave??'–')+' / 二进W'+String(run.e2_first_wave??'–'),{ledger,route_triggers:run.route_triggers_by_tier,leaks:run.leaks_total,evidence:run.path});
    }
    if(qa.intentional?.length) details('故意失守（不计主动胜率）',qa.intentional.map(x=>({profile:x.profile,outcome:x.outcome,path:x.path})));
    for(const variant of Object.values(qa.comparisons || {}))details('专项对照 · '+variant.variant+'（不计默认地图胜率）',variant);
    for(const run of Object.values(qa.superseded_experiments || {}))details('已替换的实验潮 · 失败原始证据（不计本版）',run);
    for(const run of Object.values(qa.historical || {}))details('V4 历史真实对照 · '+run.variant+'（不计 V5 战绩）',run);
    details('原生窗口',qa.native || []);
    details('18/24人密集压力',qa.pressure || []);
    details('可复核证据',qa.evidence || []);
  }else line('V5 实测','尚无与本候选及当前规则指纹匹配的回执；V4记录仅在历史版展示');
  const person=(v.source_id || m.slot)==='Q20-A';
  line('项目方本人试玩',person?'项目方明示 Q20-A 正常通关，反馈“不算太难”；保留机器失败记录。人审未提供精确局签名，不能计入本版机器胜率。':'未确认此候选有效版本的人审');
  line('未验证',qa.status==='matched'?'未列出的档位、实窗、性能、专项策略不得推为已验':'尚未匹配本图有效规则回执');
  host.append(panel);
}


/* ===== MODULE: 03_special_modes.js ===== */
/* Q04–Q08 Special Mechanism Visualization + Q02 Outpost Overlay + Latest Runtime Rule Diff (Q04/Q07) */

function getSpecial(c) {
  return c?.goal?.special || null;
}

function resetSpecialUiForCandidate(c) {
  const ad = adaptSpecial(c);
  if (!ad) return;
  if (ad.kind === 'sluice') {
    st.specialUi.sluiceState = ad.branches[0]?.id || 'north-bank';
  } else if (ad.kind === 'counterraid') {
    st.specialUi.demolishedDen = null;
  } else if (ad.kind === 'dual') {
    st.specialUi.dualFocus = 'all';
  } else if (ad.kind === 'escort') {
    st.specialUi.escortStop = 0;
  }
}

function computeSluiceCoverageDiff(c) {
  const ad = adaptSpecial(c);
  if (!ad || ad.kind !== 'sluice' || st.sel < 0 || ad.branches.length < 2) return '';
  const actorId = $('actor')?.value;
  const row = (c.report?.heat || []).find(h => h.cell === st.sel);
  const by = row?.by_actor?.[actorId];
  if (!by || !Array.isArray(by.cover)) return `格 ${st.sel} 无该伙伴覆盖记录`;
  const avgFor = lanes => {
    const vals = (lanes || []).map(l => by.cover[l]).filter(v => typeof v === 'number');
    return vals.length ? vals.reduce((a, b) => a + b, 0) / vals.length : null;
  };
  const b0 = ad.branches[0], b1 = ad.branches[1];
  const a = avgFor(b0.laneIds);
  const b = avgFor(b1.laneIds);
  if (a == null || b == null) return '';
  const delta = Math.round((a - b) * 100);
  return `格 ${st.sel}（${guards[actorId] || actorId}）：${b0.label} ${Math.round(a * 100)}% vs ${b1.label} ${Math.round(b * 100)}%（差 ${delta >= 0 ? '+' : ''}${delta}%）`;
}

function computeDualSplitStats(c) {
  const ad = adaptSpecial(c);
  if (!ad || ad.kind !== 'dual') return null;
  const b0 = ad.baskets[0], b1 = ad.baskets[1];
  const actorId = $('actor')?.value;
  let both = 0, only0 = 0, only1 = 0;
  const l0 = b0?.lane ?? 0;
  const l1 = b1?.lane ?? 1;
  for (const h of c.report?.heat || []) {
    const cov = h.by_actor?.[actorId]?.cover;
    if (!Array.isArray(cov)) continue;
    const ca = (cov[l0] || 0) > 0.05;
    const cb = (cov[l1] || 0) > 0.05;
    if (ca && cb) both++;
    else if (ca) only0++;
    else if (cb) only1++;
  }
  return {
    dist: ad.basketDistance,
    both,
    onlyA: only0,
    onlyB: only1,
    labelA: b0?.label || '筐1',
    labelB: b1?.label || '筐2',
    baskets: ad.baskets
  };
}

/**
 * Exact wave-by-wave enemy counts for Q04 counterraid derived strictly from actual frozen data:
 *  1) Real wave.waves[].spawns[] filtered by counterraid_group === nestId
 *  2) Real goal.special.events[] (choose_one_nest: direct_before/direct_after/removed/targets)
 *  3) Mock fallback (delta_if_demolished / reduction_by_wave)
 */
function computeCounterraidDelta(c, nestId) {
  const ad = adaptSpecial(c);
  if (!ad || ad.kind !== 'counterraid') return [];
  const waves = c.wave?.waves || [];
  const nest = nestId ? ad.nests.find(n => n.id === nestId) : null;
  const rawEvents = ad.raw.events || [];

  return waves.map((w, i) => {
    const wn = w.wave ?? (i + 1);
    const spawns = Array.isArray(w.spawns) ? w.spawns : [];
    const base = spawns.length;
    let cut = 0;
    let source = 'none';

    if (nestId) {
      const taggedCut = spawns.filter(s => s && s.counterraid_group === nestId).length;
      if (taggedCut > 0) {
        cut = taggedCut;
        source = 'wave_spawns';
      } else {
        const realEv = rawEvents.find(e => e.wave === wn && e.type === 'choose_one_nest' && Array.isArray(e.targets) && e.targets.includes(nestId));
        if (realEv) {
          if (realEv.removed != null) cut = Math.abs(Number(realEv.removed));
          else if (realEv.direct_before != null && realEv.direct_after != null) cut = Math.max(0, Number(realEv.direct_before) - Number(realEv.direct_after));
          source = 'event_choose_one_nest';
        } else {
          const mockEv = rawEvents.find(e => e.wave === wn && e.delta_if_demolished && e.delta_if_demolished[nestId] != null);
          if (mockEv) {
            cut = Math.abs(Number(mockEv.delta_if_demolished[nestId]));
            source = 'mock_event';
          } else if (nest?.reductionByWave && nest.reductionByWave[String(wn)] != null) {
            cut = Math.abs(Number(nest.reductionByWave[String(wn)]));
            source = 'mock_marker';
          }
        }
      }
    }
    return { wave: wn, base, after: Math.max(0, base - cut), cut, source };
  });
}

function renderSpecialBar(c) {
  const bar = $('specialBar');
  if (!bar) return;
  const ad = adaptSpecial(c);
  const isOutpost = c?.brief?.goal_kind === 'outpost' && (c.goal?.outpost || c.route?.outpost);
  if (!ad && !isOutpost) {
    bar.hidden = true;
    bar.replaceChildren();
    return;
  }
  bar.hidden = false;
  bar.classList.toggle('is-mock', isMockOrLocal(c));
  bar.replaceChildren();

  const left = cl(el('div'), 'special-bar-left');
  const right = cl(el('div'), 'special-bar-right');

  if (!ad && isOutpost) {
    const op = c.goal.outpost || c.route.outpost;
    const pct = op.position_ratio != null ? Math.round(op.position_ratio * 1000) / 10 + '%' : '未测';
    left.append(
      el('strong', '前哨防守'),
      el('span', `全路中段 ${pct}（格 ${op.cell} · 朝向 ${op.facing || '—'} · 近身免费脚位 [${(op.guard_feet || []).join(',')}] · 前置拦截位 ${(op.approach_feet || []).length} 格）`)
    );
    const feetBtn = cl(el('button', st.specialUi.showOutpostFeet ? '隐藏前哨脚位' : '显示前哨脚位'), 'sp-btn' + (st.specialUi.showOutpostFeet ? ' on' : ''));
    feetBtn.type = 'button';
    feetBtn.onclick = () => { st.specialUi.showOutpostFeet = !st.specialUi.showOutpostFeet; renderSpecialBar(c); queuePaint(); };
    const btn = cl(el('button', '定位前哨格'), 'sp-btn');
    btn.type = 'button';
    btn.onclick = () => focusCellOnMap(op.cell, '前哨位置');
    right.append(feetBtn, btn);
    bar.append(left, right);
    return;
  }

  const tagText = (ad.isMock ? '[模拟] ' : '[真实] ') + (goalNames[ad.kind] || ad.kind);
  left.append(el('strong', tagText));

  if (ad.kind === 'counterraid') {
    const chosen = st.specialUi.demolishedDen;
    const chosenNest = chosen ? ad.nests.find(n => n.id === chosen) : null;
    const rows = computeCounterraidDelta(c, chosen);
    const totalCut = rows.reduce((s, r) => s + r.cut, 0);
    const minAfter = rows.length ? Math.min(...rows.map(r => r.after)) : null;
    const changedWave = rows.find(r => r.cut > 0);
    const receipt = chosenNest?.branchReceipt;
    const receiptStr = receipt?.ports
      ? ` · 分口 ${Object.entries(receipt.ports).map(([pc, n]) => `口${pc}:${n}只`).join('/')}`
      : '';
    const q4Diff = !ad.isMock ? computeQ04RuntimeDiff(c) : null;
    const ruleTag = q4Diff && st.ruleViewMode !== 'frozen'
      ? ` ｜ 新规(${q4Diff.fromBackend ? '后端同步' : '源码对照·未同步'})：绑真实出怪口[${q4Diff.nests.map(n => n.liveCell).join('/')}] · 释放${q4Diff.releasedCount}格 · 高威胁 ${q4Diff.highThreatCombo}`
      : '';
    left.append(el('span', (chosenNest
      ? `模拟已拆「${chosenNest.label}」：${changedWave ? `W${changedWave.wave} ${changedWave.base}→${changedWave.after}` : `实减 ${totalCut} 只`}（共减 ${totalCut} 只 · 各波 ${rows.map(r => `W${r.wave}:${r.after}`).join('/')} · 最低 ${minAfter} 只${receiptStr}）`
      : `共 ${ad.nests.length} 座独立窝点（${ad.nests.map(n => `${n.label}@格${n.cell}`).join(' / ')}）· 点击右侧切换拆除预览`) + ruleTag));
    const makeBtn = (id, label) => {
      const b = cl(el('button', label), 'sp-btn' + (chosen === id ? ' on' : ''));
      b.type = 'button';
      b.dataset.nestId = id || 'none';
      b.onclick = () => { st.specialUi.demolishedDen = id; renderSpecialBar(c); renderSpecialSummary(c); queuePaint(); };
      return b;
    };
    right.append(makeBtn(null, '全窝保留'));
    for (const n of ad.nests) {
      const liveInfo = q4Diff?.nests.find(x => x.id === n.id);
      const btnLabel = (st.ruleViewMode !== 'frozen' && liveInfo) ? `模拟拆：${liveInfo.liveLabel}` : `模拟拆：${n.label}`;
      right.append(makeBtn(n.id, btnLabel));
    }
  } else if (ad.kind === 'sluice') {
    const diffTxt = computeSluiceCoverageDiff(c);
    const sw = ad.switchAudit[0];
    const swTxt = sw ? ` · W${sw.wave}@${sw.switch_tick}t 换闸(${sw.nominal_crossings_before}→${sw.nominal_crossings_after})` : '';
    const covTxt = ad.maxSharedCoverage != null ? ` · 双岸最大共覆 ${Math.round(ad.maxSharedCoverage * 100)}%` : '';
    const seatTxt = ad.exclusiveBankSeats ? ` · 专岸守位 ${ad.exclusiveBankSeats.join('/')}` : '';
    left.append(el('span', diffTxt
      ? `${diffTxt}${swTxt}`
      : `闸格 ${ad.forkCell ?? '未测'} · 湿地 ${ad.wetlandCells.length} 格 [${ad.wetlandCells.join(',')}]${swTxt}${seatTxt}${covTxt}（点地图格实时查双岸覆盖差）`));
    const makeBtn = (sid, label) => {
      const b = cl(el('button', label), 'sp-btn' + (st.specialUi.sluiceState === sid ? ' on' : ''));
      b.type = 'button';
      b.dataset.sluiceState = sid;
      b.onclick = () => { st.specialUi.sluiceState = sid; renderSpecialBar(c); renderSpecialSummary(c); queuePaint(); };
      return b;
    };
    for (const b of ad.branches) right.append(makeBtn(b.id, `${b.label} (${b.lengthSteps ?? '?'}步)`));
    right.append(makeBtn('both', '双态叠加对比'));
  } else if (ad.kind === 'dual') {
    const ds = computeDualSplitStats(c);
    left.append(el('span', ds
      ? `独立双筐（${ad.baskets.map(b => `${b.label} 格${b.cell}·${b.hp ?? '?'}血`).join(' / ')}）· 间距 ${ds.dist ?? '未测'} 格 · 选中守卫双顾 ${ds.both} / 仅${ds.labelA} ${ds.onlyA} / 仅${ds.labelB} ${ds.onlyB}`
      : '独立双筐目标与分防风险核查'));
    const makeBtn = (mode, label) => {
      const b = cl(el('button', label), 'sp-btn' + (st.specialUi.dualFocus === mode ? ' on' : ''));
      b.type = 'button';
      b.dataset.dualFocus = mode;
      b.onclick = () => { st.specialUi.dualFocus = mode; renderSpecialBar(c); queuePaint(); };
      return b;
    };
    right.append(makeBtn('all', '双筐总览'));
    for (const bk of ad.baskets) right.append(makeBtn(bk.id, `仅看 ${bk.label}`));
  } else if (ad.kind === 'escort') {
    const stops = ad.stations;
    const curStop = stops.find(s => s.displayIndex === st.specialUi.escortStop);
    const waveAmbushes = curStop ? ad.ambushes.filter(a => a.wave === curStop.wave || a.stopDisplayIndex === curStop.displayIndex) : [];
    const q7Diff = !ad.isMock ? computeQ07RuntimeDiff(c) : null;
    const q7StopDiffs = (q7Diff && curStop) ? q7Diff.ambushes.filter(a => a.wave === curStop.wave) : [];
    const q7RuleNote = (q7Diff && st.ruleViewMode !== 'frozen')
      ? (curStop && q7StopDiffs.length
        ? ` ｜ 新规(${q7Diff.fromBackend ? '后端同步' : '源码对照·未同步'})：` + q7StopDiffs.map(a => `格${a.frozenCell}→格${a.liveCell}(距车${a.liveCarGapPx ?? '?'}px≥78, 预警${a.warningSec}s)`).join('；')
        : ` ｜ 新规(${q7Diff.fromBackend ? '后端同步' : '源码对照·未同步'})：安全距移位 ${q7Diff.shiftedCount}/${q7Diff.ambushes.length} 处 · 3s预警${q7Diff.allWarn3s ? '完整' : '异常'}`)
      : '';
    left.append(el('span', (curStop
      ? `第 ${curStop.displayIndex}/${stops.length} 站「${curStop.name}」· 格 ${curStop.cell} · 进度 ${curStop.progress != null ? Math.round(curStop.progress * 100) + '%' : '—'} · 距 ${curStop.distancePx ?? '—'}px · 停 ${curStop.waitTicks ?? '—'}t · 近防 ${curStop.nearFeet.length} / 段防 ${curStop.segmentFeet.length} 格${waveAmbushes.length ? ' · 本站伏击 ' + waveAmbushes.map(a => `格${a.cell}@${a.atTick ?? '?'}t(${a.enemyLabel || '怪'})`).join('、') : ''}`
      : `七站护送（共 ${stops.length} 站 · ${ad.ambushes.length} 处伏击 · 菜车 ${ad.cartHp ?? '未测'} 血 · 速 ${ad.speed ?? '未测'}px/s · 发车格 ${ad.cartStart ?? '—'}）· 点击站点查看预布防与伏击`) + q7RuleNote));
    const allBtn = cl(el('button', `全部${stops.length}站`), 'sp-btn' + (st.specialUi.escortStop === 0 ? ' on' : ''));
    allBtn.type = 'button';
    allBtn.dataset.stopIndex = '0';
    allBtn.onclick = () => { st.specialUi.escortStop = 0; renderSpecialBar(c); renderSpecialSummary(c); queuePaint(); };
    right.append(allBtn);
    for (const s of stops) {
      const b = cl(el('button', s.displayIndex + '站'), 'sp-btn' + (st.specialUi.escortStop === s.displayIndex ? ' on' : ''));
      b.type = 'button';
      b.dataset.stopIndex = String(s.displayIndex);
      b.title = `${s.label}（格 ${s.cell} · 进度 ${s.progress != null ? Math.round(s.progress * 100) + '%' : '—'}）`;
      b.onclick = () => {
        st.specialUi.escortStop = s.displayIndex;
        st.riskPing = { cell: s.cell, label: `${s.displayIndex}站 ${s.name}` };
        renderSpecialBar(c);
        renderSpecialSummary(c);
        queuePaint();
      };
      right.append(b);
    }
  } else if (ad.kind === 'boss') {
    const entry = ad.entryMarkers[0];
    const cleanup = ad.cleanupMarkers[0];
    const cleanupTxt = ad.cleanupWaves.length ? ad.cleanupWaves.map(w => 'W' + w).join('/') : '无';
    const hpTxt = ad.bossHp != null ? ` (${ad.bossHp}HP)` : '';
    const tailTxt = ad.sharedTailSteps != null ? ` · 共尾 ${ad.sharedTailSteps} 步` : '';
    left.append(el('span', `首领「${ad.bossName}」${hpTxt} · 入场 W${ad.bossWave ?? '未测'}（路${Number(ad.bossLane) + 1} 格${entry?.cell ?? '未测'}）· 后续清尾：${cleanupTxt}${tailTxt}${ad.tactic ? ' · ' + ad.tactic : ''}`));
    if (entry) {
      const b = cl(el('button', `定位首领口(W${ad.bossWave ?? '?'})`), 'sp-btn');
      b.type = 'button';
      b.onclick = () => focusCellOnMap(entry.cell, entry.label || '首领入口');
      right.append(b);
    }
    if (cleanup) {
      const b2 = cl(el('button', `定位清尾(W${cleanup.wave ?? ad.cleanupWaves[0] ?? '?'})`), 'sp-btn');
      b2.type = 'button';
      b2.onclick = () => focusCellOnMap(cleanup.cell, cleanup.label || '清尾波');
      right.append(b2);
    }
  }
  bar.append(left, right);
}

function drawWorldPolyline(ctx, worldPts, color, width, dash = [], alpha = 1) {
  if (!Array.isArray(worldPts) || worldPts.length < 2) return 0;
  ctx.save();
  ctx.globalAlpha = alpha;
  ctx.strokeStyle = color;
  ctx.lineWidth = width;
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';
  ctx.setLineDash(dash);
  ctx.beginPath();
  worldPts.forEach((pt, i) => {
    if (i === 0) ctx.moveTo(pt[0], pt[1]);
    else ctx.lineTo(pt[0], pt[1]);
  });
  ctx.stroke();
  ctx.restore();
  return worldPts.length;
}

function drawShiftArrow(ctx, fromPt, toPt, color = '#1e7a52') {
  const dx = toPt[0] - fromPt[0], dy = toPt[1] - fromPt[1];
  const dist = Math.hypot(dx, dy);
  if (dist < 6) return;
  const ang = Math.atan2(dy, dx);
  ctx.save();
  ctx.strokeStyle = color;
  ctx.fillStyle = color;
  ctx.lineWidth = 2.4;
  ctx.setLineDash([5, 3]);
  ctx.beginPath();
  ctx.moveTo(fromPt[0], fromPt[1]);
  ctx.lineTo(toPt[0], toPt[1]);
  ctx.stroke();
  ctx.setLineDash([]);
  ctx.translate(toPt[0], toPt[1]);
  ctx.rotate(ang);
  ctx.beginPath();
  ctx.moveTo(0, 0);
  ctx.lineTo(-9, -4.5);
  ctx.lineTo(-9, 4.5);
  ctx.closePath();
  ctx.fill();
  ctx.restore();
}

function drawSpecialLayer(ctx, c, mini = false, trackTelemetry = false) {
  const prio = mini ? 'low' : 'high';
  const rMode = mini ? 'frozen' : st.ruleViewMode;
  const telemetry = {
    kind: null,
    isMock: isMockOrLocal(c),
    ruleViewMode: rMode,
    drawnPaths: [],
    markersDrawn: 0
  };

  // 1. Q02 Outpost (works even without goal.special)
  const op = c?.goal?.outpost || c?.route?.outpost;
  if (op != null && c?.brief?.goal_kind === 'outpost') {
    telemetry.kind = 'outpost';
    const k = typeof op === 'number' ? op : (op.cell ?? op.cell_index);
    if (k != null) {
      const p = Array.isArray(op.point) ? op.point : world(k);
      if (!mini && (st.specialUi.showOutpostFeet || $('tactics')?.checked)) {
        for (const fk of op.approach_feet || []) {
          const [fx, fy] = world(fk);
          ctx.save();
          ctx.fillStyle = 'rgba(46, 152, 168, 0.22)';
          ctx.strokeStyle = '#267d8c';
          ctx.lineWidth = 1.5;
          ctx.setLineDash([4, 3]);
          ctx.fillRect(fx - 24, fy - 24, 48, 48);
          ctx.strokeRect(fx - 24, fy - 24, 48, 48);
          ctx.restore();
        }
        for (const gk of op.guard_feet || []) {
          const [gx, gy] = world(gk);
          ctx.save();
          ctx.fillStyle = 'rgba(72, 166, 86, 0.28)';
          ctx.strokeStyle = '#25703c';
          ctx.lineWidth = 2;
          ctx.fillRect(gx - 25, gy - 25, 50, 50);
          ctx.strokeRect(gx - 25, gy - 25, 50, 50);
          ctx.restore();
        }
      }
      item(ctx, '07_special_modes/outpost_badge', p[0], p[1], [43, 40], 0, [0.5, 0.8], prio);
      telemetry.markersDrawn++;
      if (!mini) {
        const pct = op.position_ratio != null ? Math.round(op.position_ratio * 100) + '%' : '';
        badge(ctx, [p[0], p[1] - 32], '前哨 ' + pct, '#8f471d');
      }
    }
  }

  const ad = adaptSpecial(c);
  if (!ad) {
    if (trackTelemetry) st.lastRenderedSpecial = telemetry.kind ? telemetry : null;
    return;
  }
  telemetry.kind = ad.kind;

  // 2. Q04 Counterraid (with historical frozen vs live portal-binding + 8 released cells diff!)
  if (ad.kind === 'counterraid') {
    const demolished = mini ? null : st.specialUi.demolishedDen;
    const q4Diff = !mini && !ad.isMock ? computeQ04RuntimeDiff(c) : null;

    for (const p of ad.paths) {
      const isOff = Boolean(demolished && p.nestId === demolished);
      const col = p.lane === 0 ? '#d85a2a' : '#3d63b8';
      const w = p.isDispatch ? (mini ? 4 : 6) : (mini ? 6 : 9);
      const dash = isOff ? [5, 8] : (p.isDispatch ? [6, 4] : [12, 6]);
      const ptsDrawn = drawWorldPolyline(ctx, p.worldPoints, isOff ? '#8d968e' : col, w, dash, isOff ? 0.42 : 0.82);
      if (ptsDrawn >= 2) telemetry.drawnPaths.push({ id: p.id, type: p.type, points: ptsDrawn });
    }

    // Highlight 8 released off-road cells in effective / diff modes
    if (q4Diff && rMode !== 'frozen') {
      for (const rk of q4Diff.releasedCells) {
        const [rx, ry] = world(rk);
        ctx.save();
        ctx.fillStyle = 'rgba(46, 168, 96, 0.24)';
        ctx.strokeStyle = '#1f874a';
        ctx.lineWidth = 2;
        ctx.setLineDash([4, 3]);
        ctx.fillRect(rx - 24, ry - 24, 48, 48);
        ctx.strokeRect(rx - 24, ry - 24, 48, 48);
        ctx.restore();
      }
    }

    for (const n of ad.nests) {
      const isOff = demolished === n.id;
      const col = n.lane === 0 ? '#c94c24' : '#3559ab';
      const liveInfo = q4Diff?.nests.find(x => x.id === n.id) || null;
      const frozenFoot = liveInfo?.frozenFootprint?.length ? liveInfo.frozenFootprint : n.footprint;
      const frozenPt = liveInfo?.frozenPoint || n.point;
      const showFrozenFoot = (rMode === 'frozen' || rMode === 'diff') && frozenFoot.length > 0 && (rMode === 'frozen' || frozenFoot.length >= 4 || liveInfo?.frozenCell !== liveInfo?.liveCell);

      if (showFrozenFoot) {
        const pts = frozenFoot.map(k => world(k));
        const xs = pts.map(pt => pt[0] - 25), ys = pts.map(pt => pt[1] - 25);
        const rx = Math.min(...xs), ry = Math.min(...ys);
        const rw = Math.max(...pts.map(pt => pt[0] + 25)) - rx;
        const rh = Math.max(...pts.map(pt => pt[1] + 25)) - ry;
        ctx.save();
        const ghost = rMode === 'diff' && Boolean(liveInfo);
        ctx.fillStyle = ghost ? 'rgba(56, 168, 96, 0.14)' : (isOff ? 'rgba(120,130,122,0.22)' : (n.lane === 0 ? 'rgba(216,90,42,0.22)' : 'rgba(61,99,184,0.22)'));
        ctx.strokeStyle = ghost ? '#228047' : (isOff ? '#758077' : col);
        ctx.lineWidth = mini ? 1.5 : 2.5;
        ctx.setLineDash(ghost || isOff ? [5, 4] : []);
        ctx.beginPath();
        ctx.roundRect(rx, ry, rw, rh, 7);
        ctx.fill();
        ctx.stroke();
        ctx.restore();
        if (ghost && !mini && frozenFoot.length >= 4) {
          badge(ctx, [rx + rw / 2, ry + rh + 9], '旧4格已释放', '#1f7041');
        }
      }

      if (rMode === 'frozen' || !liveInfo) {
        const p = frozenPt;
        const denSprite = n.lane === 0
          ? 'res://assets/garden_guard_s7_4/special_pilots/counterraid_acorn_den.png'
          : 'res://assets/garden_guard_s7_4/special_pilots/counterraid_leaf_den.png';
        const sprSize = frozenFoot.length >= 4 ? 72 : 56;
        drawRef(ctx, denSprite, [p[0] - sprSize / 2, p[1] - sprSize / 2, sprSize, sprSize], null, prio);
        item(ctx, isOff ? '07_special_modes/counterraid_demolished_seal' : '07_special_modes/counterraid_target_selectable', p[0], p[1], isOff ? [38, 38] : [62, 58], 0, null, prio);
        telemetry.markersDrawn++;
        if (!mini) {
          badge(ctx, [p[0], p[1] - (frozenFoot.length >= 4 ? 42 : 29)], (isOff ? '已拆 · ' : '[冻结] ') + (liveInfo?.frozenLabel || n.label), isOff ? '#5c665f' : (n.lane === 0 ? '#9c321d' : '#26498c'));
        }
      } else {
        // Portal-bound live rule marker
        const lp = liveInfo.livePoint;
        if (rMode === 'diff' && liveInfo.frozenCell !== liveInfo.liveCell) drawShiftArrow(ctx, frozenPt, lp, '#1f7a49');
        const denSprite = n.lane === 0
          ? 'res://assets/garden_guard_s7_4/special_pilots/counterraid_acorn_den.png'
          : 'res://assets/garden_guard_s7_4/special_pilots/counterraid_leaf_den.png';
        drawRef(ctx, denSprite, [lp[0] - 28, lp[1] - 28, 56, 56], null, prio);
        item(ctx, isOff ? '07_special_modes/counterraid_demolished_seal' : '07_special_modes/counterraid_target_selectable', lp[0], lp[1], isOff ? [36, 36] : [54, 52], 0, null, prio);
        telemetry.markersDrawn++;
        if (!mini) {
          const prefix = isOff ? '已拆 · ' : (q4Diff.fromBackend ? '[实战] ' : '[新规] ');
          badge(ctx, [Math.max(88, Math.min(872, lp[0])), Math.max(20, lp[1] - 32)], prefix + liveInfo.liveLabel, isOff ? '#5c665f' : (n.lane === 0 ? '#9c321d' : '#6c2d8f'));
        }
      }
    }
    for (const m of ad.rallyMarkers) {
      if (mini) continue;
      const p = world(m.cell);
      ctx.save();
      ctx.strokeStyle = '#c85e2a';
      ctx.lineWidth = 2;
      ctx.setLineDash([4, 3]);
      ctx.beginPath();
      ctx.arc(p[0], p[1], 18, 0, Math.PI * 2);
      ctx.stroke();
      ctx.restore();
    }
  }

  // 3. Q05 Auto Sluice
  else if (ad.kind === 'sluice') {
    const mode = mini ? (ad.branches[0]?.id || 'north-bank') : (st.specialUi.sluiceState || ad.branches[0]?.id || 'north-bank');
    const activeBranchObjs = mode === 'both' ? ad.branches : ad.branches.filter(b => b.id === mode);
    const wetActive = mode === 'both' || activeBranchObjs.some(b => b.hasWetland);

    if (!mini) {
      for (const b of activeBranchObjs) {
        const fill = b.index === 0 ? 'rgba(29, 117, 168, 0.16)' : 'rgba(214, 120, 34, 0.18)';
        for (const ek of b.exclusiveCells) {
          const [ex, ey] = world(ek);
          ctx.save();
          ctx.fillStyle = fill;
          ctx.fillRect(ex - 23, ey - 23, 46, 46);
          ctx.restore();
        }
      }
    }

    for (const wk of ad.wetlandCells) {
      const [x, y] = world(wk);
      ctx.save();
      ctx.globalAlpha = wetActive ? 0.9 : 0.38;
      const drew = drawRef(ctx, 'res://assets/garden_guard_s7_4/special_pilots/sluice_shallow_water.png', [x - 26, y - 26, 52, 52], null, prio);
      if (!drew) {
        ctx.fillStyle = 'rgba(55, 162, 212, 0.48)';
        ctx.fillRect(x - 26, y - 26, 52, 52);
      }
      ctx.strokeStyle = wetActive ? '#1477a6' : '#709cb0';
      ctx.lineWidth = 2;
      ctx.strokeRect(x - 25, y - 25, 50, 50);
      ctx.restore();
      telemetry.markersDrawn++;
      if (!mini) badge(ctx, [x, y + 20], '湿地', '#186385');
    }

    for (const b of ad.branches) {
      const active = mode === 'both' || mode === b.id;
      const col = b.index === 0 ? '#1d75a8' : '#d67822';
      const ptsDrawn = drawWorldPolyline(ctx, b.worldPoints, col, active ? (mini ? 6 : 10) : 4, active ? [] : [5, 7], active ? 0.84 : 0.28);
      if (ptsDrawn >= 2) telemetry.drawnPaths.push({ id: b.id, type: 'sluice_branch', points: ptsDrawn });
    }

    if (!mini) {
      ad.branchMarkers.forEach((m, i) => {
        const [x, y] = world(m.cell);
        const col = i === 0 ? '#1d75a8' : '#c96816';
        ctx.save();
        ctx.fillStyle = col;
        ctx.beginPath();
        ctx.arc(x, y, 7, 0, Math.PI * 2);
        ctx.fill();
        ctx.strokeStyle = '#fff';
        ctx.lineWidth = 2;
        ctx.stroke();
        ctx.restore();
      });
    }

    const gates = ad.gateMarkers.length ? ad.gateMarkers : (ad.forkCell != null ? [{ cell: ad.forkCell, label: '自动水闸' }] : []);
    for (const m of gates) {
      const [x, y] = world(m.cell);
      drawRef(ctx, 'res://assets/garden_guard_s7_4/special_pilots/sluice_gear_base.png', [x - 24, y - 24, 48, 48], null, prio);
      item(ctx, '07_special_modes/sluice_status_open', x + 16, y - 16, [22, 22], 0, null, prio);
      telemetry.markersDrawn++;
      if (!mini) {
        const activeLabel = mode === 'both' ? '双态' : (ad.branches.find(b => b.id === mode)?.label || mode);
        badge(ctx, [x, y - 28], '水闸 · ' + activeLabel, '#1a5a7a');
      }
    }
  }

  // 4. Q06 Dual Baskets
  else if (ad.kind === 'dual') {
    const focus = mini ? 'all' : st.specialUi.dualFocus;
    for (const p of ad.paths) {
      const active = focus === 'all' || focus === p.basketId;
      const ptsDrawn = drawWorldPolyline(ctx, p.worldPoints, p.color, active ? (mini ? 6 : 10) : 4, active ? [] : [5, 7], active ? 0.84 : 0.22);
      if (ptsDrawn >= 2) telemetry.drawnPaths.push({ id: p.id, type: 'dual_path', points: ptsDrawn });
    }
    for (const b of ad.baskets) {
      const [x, y] = world(b.cell);
      const rect = b.worldRect || [x - 28, y - 28, 56, 56];
      const cx = rect[0] + rect[2] / 2;
      const cy = rect[1] + rect[3] / 2;
      drawRef(ctx, b.assetPath, rect, null, prio);
      item(ctx, b.index === 0 ? '07_special_modes/dual_basket_id_a' : '07_special_modes/dual_basket_id_b', cx + 18, cy - 18, [22, 22], 0, null, prio);
      telemetry.markersDrawn++;
      if (!mini) {
        ctx.save();
        ctx.strokeStyle = b.color;
        ctx.lineWidth = 2.2;
        ctx.strokeRect(rect[0] - 2, rect[1] - 2, rect[2] + 4, rect[3] + 4);
        ctx.restore();
        badge(ctx, [cx, rect[1] + rect[3] + 13], `${b.label} · ${b.hp ?? '?'}血`, b.badgeColor);
      }
    }
    for (const m of ad.splitRiskMarkers) {
      if (mini) continue;
      const [x, y] = world(m.cell);
      ctx.save();
      ctx.strokeStyle = '#a35d1e';
      ctx.lineWidth = 2;
      ctx.setLineDash([5, 4]);
      ctx.strokeRect(x - 25, y - 25, 50, 50);
      ctx.restore();
      badge(ctx, [x, y - 22], '分防平衡点', '#87511b');
    }
  }

  // 5. Q07 Seven-Stop Escort (with safe-distance ambush landing diff!)
  else if (ad.kind === 'escort') {
    const activeStop = mini ? 0 : st.specialUi.escortStop;
    const q7Diff = !mini && !ad.isMock ? computeQ07RuntimeDiff(c) : null;

    for (const p of ad.paths) {
      const col = p.isBypass ? '#2d6ea3' : '#d07619';
      const dash = p.isBypass ? [6, 6] : [12, 6];
      const ptsDrawn = drawWorldPolyline(ctx, p.worldPoints, col, mini ? 5 : (p.isBypass ? 6 : 9), dash, p.isBypass ? 0.72 : 0.85);
      if (ptsDrawn >= 2) telemetry.drawnPaths.push({ id: p.id, type: p.type, points: ptsDrawn });
    }

    if (!mini && ad.cartStart != null) {
      const [sx, sy] = world(ad.cartStart);
      badge(ctx, [sx, sy + 22], '发车', '#7f4d14');
    }

    if (!mini) {
      for (const s of ad.stations) {
        const selected = activeStop === s.displayIndex;
        if (!selected && activeStop !== 0) continue;
        if (selected) {
          for (const sk of s.segmentFeet) {
            if (s.nearFeet.includes(sk)) continue;
            const [px, py] = world(sk);
            ctx.save();
            ctx.fillStyle = 'rgba(42, 138, 152, 0.22)';
            ctx.strokeStyle = '#247682';
            ctx.lineWidth = 1.5;
            ctx.setLineDash([3, 3]);
            ctx.fillRect(px - 23, py - 23, 46, 46);
            ctx.strokeRect(px - 23, py - 23, 46, 46);
            ctx.restore();
          }
        }
        for (const nk of s.nearFeet) {
          const [px, py] = world(nk);
          ctx.save();
          ctx.fillStyle = selected ? 'rgba(56, 168, 86, 0.36)' : 'rgba(56, 168, 86, 0.11)';
          ctx.strokeStyle = selected ? '#1d6e35' : '#4a8c5d';
          ctx.lineWidth = selected ? 2.2 : 1;
          ctx.fillRect(px - 24, py - 24, 48, 48);
          ctx.strokeRect(px - 24, py - 24, 48, 48);
          ctx.restore();
        }
      }
    }

    for (const s of ad.stations) {
      const [x, y] = world(s.cell);
      const selected = activeStop === s.displayIndex;
      if (selected) item(ctx, '07_special_modes/escort_next_stop_beacon', x, y - 4, [42, 40], 0, null, prio);
      ctx.save();
      ctx.beginPath();
      ctx.arc(x, y, selected ? 16 : 13, 0, Math.PI * 2);
      ctx.fillStyle = selected ? '#b5491c' : '#2a5f4c';
      ctx.fill();
      ctx.strokeStyle = '#fff9e6';
      ctx.lineWidth = 2.5;
      ctx.stroke();
      ctx.fillStyle = '#fffbe9';
      ctx.font = 'bold 12px "Microsoft YaHei",sans-serif';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(String(s.displayIndex), x, y + 0.5);
      ctx.restore();
      telemetry.markersDrawn++;
      if (!mini && selected) {
        badge(ctx, [x, y - 28], `${s.displayIndex}站 ${s.name} (W${s.wave ?? '—'})`, '#9e3e17');
      }
    }

    const stopCells = new Set(ad.stations.map(s => s.cell));
    if (q7Diff && rMode !== 'frozen') {
      for (const a of q7Diff.ambushes) {
        const hi = activeStop === 0 || activeStop === a.wave;
        if (!hi) continue;
        const fPt = world(a.frozenCell);
        const lPt = world(a.liveCell);
        const cPt = world(a.carCell);
        const overlapL = stopCells.has(a.liveCell);
        const lx = overlapL ? lPt[0] + 18 : lPt[0];
        const ly = overlapL ? lPt[1] - 14 : lPt[1];

        if (rMode === 'diff' && a.moved) {
          // Ghosted frozen ambush + shift vector arrow
          ctx.save();
          ctx.globalAlpha = 0.45;
          ctx.strokeStyle = '#995522';
          ctx.lineWidth = 2;
          ctx.setLineDash([3, 3]);
          ctx.beginPath();
          ctx.arc(fPt[0], fPt[1], 14, 0, Math.PI * 2);
          ctx.stroke();
          ctx.restore();
          drawShiftArrow(ctx, fPt, [lx, ly], '#1f7a49');
        }
        if (activeStop > 0) {
          // Show predicted cart position and >=78px safe clearance ring for selected stop
          ctx.save();
          ctx.strokeStyle = 'rgba(32, 114, 152, 0.55)';
          ctx.lineWidth = 1.6;
          ctx.setLineDash([4, 4]);
          ctx.beginPath();
          ctx.arc(cPt[0], cPt[1], 78, 0, Math.PI * 2);
          ctx.stroke();
          ctx.restore();
          badge(ctx, [cPt[0], cPt[1] - 20], `车@${a.carPx}px`, '#1f5e7d');
        }
        item(ctx, '07_special_modes/escort_ambush_warn', lx, ly, [30, 28], 0, null, prio);
        telemetry.markersDrawn++;
        badge(ctx, [lx, ly + 19], `新伏W${a.wave}(${a.liveCarGapPx ?? '?'}px)`, '#8c1f18');
      }
    } else {
      for (const a of ad.ambushes) {
        const hi = activeStop === 0 || activeStop === a.stopDisplayIndex || activeStop === a.wave;
        if (!hi) continue;
        const [bx, by] = world(a.cell);
        const overlap = stopCells.has(a.cell);
        const x = overlap ? bx + 18 : bx;
        const y = overlap ? by - 14 : by;
        item(ctx, '07_special_modes/escort_ambush_warn', x, y, [mini ? 24 : 30, mini ? 22 : 28], 0, null, prio);
        telemetry.markersDrawn++;
        if (!mini) badge(ctx, [x, y + 19], `伏W${a.wave ?? '?'}`, '#a82c22');
      }
    }
  }

  // 6. Q08 Boss Siege
  else if (ad.kind === 'boss') {
    if (!mini && c.brief?.region === 'forest') {
      const grad = ctx.createRadialGradient(480, 270, 210, 480, 270, 560);
      grad.addColorStop(0, 'rgba(10, 24, 34, 0)');
      grad.addColorStop(1, 'rgba(10, 24, 34, 0.26)');
      ctx.fillStyle = grad;
      ctx.fillRect(0, 0, 960, 540);
    }
    for (const p of ad.paths) {
      const col = p.isBossPath ? '#d9352b' : '#4a6bb5';
      const w = p.isBossPath ? (mini ? 7 : 11) : (mini ? 5 : 7);
      const dash = p.isBossPath ? [14, 6] : [7, 7];
      const ptsDrawn = drawWorldPolyline(ctx, p.worldPoints, col, w, dash, p.isBossPath ? 0.86 : 0.72);
      if (ptsDrawn >= 2) telemetry.drawnPaths.push({ id: p.id, type: p.type, points: ptsDrawn });
    }
    for (const m of ad.entryMarkers) {
      const [x, y] = world(m.cell);
      ctx.save();
      ctx.strokeStyle = '#ef4637';
      ctx.lineWidth = 3.2;
      ctx.beginPath();
      ctx.arc(x, y, 25, 0, Math.PI * 2);
      ctx.stroke();
      ctx.restore();
      item(ctx, '07_special_modes/boss_imminent_badge', x, y - 10, [34, 34], 0, null, prio);
      telemetry.markersDrawn++;
      if (!mini) {
        const hpTag = ad.bossHp != null ? ` ${ad.bossHp}HP` : '';
        badge(ctx, [Math.max(76, Math.min(884, x)), y + 24], `首领口 W${m.wave ?? ad.bossWave ?? '?'} · ${ad.bossName}${hpTag}`, '#a8201a');
      }
    }
    for (const m of ad.cleanupMarkers) {
      const [x, y] = world(m.cell);
      ctx.save();
      ctx.strokeStyle = '#2d688a';
      ctx.lineWidth = 2.5;
      ctx.setLineDash([4, 3]);
      ctx.beginPath();
      ctx.arc(x, y, 20, 0, Math.PI * 2);
      ctx.stroke();
      ctx.restore();
      telemetry.markersDrawn++;
      if (!mini) badge(ctx, [x, y - 24], `清尾 W${m.wave ?? ad.cleanupWaves[0] ?? '?'}`, '#205575');
    }
    for (const m of ad.phaseMarkers) {
      if (mini) continue;
      const [x, y] = world(m.cell);
      ctx.save();
      ctx.fillStyle = 'rgba(217, 61, 50, 0.26)';
      ctx.strokeStyle = '#d93d32';
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.arc(x, y, 18, 0, Math.PI * 2);
      ctx.fill();
      ctx.stroke();
      ctx.restore();
      telemetry.markersDrawn++;
      badge(ctx, [x, y - 24], m.label || '首领相位', '#9b2c25');
    }
    for (const m of ad.torchMarkers) {
      if (mini) continue;
      const [x, y] = world(m.cell);
      ctx.save();
      const g = ctx.createRadialGradient(x, y, 4, x, y, 54);
      g.addColorStop(0, 'rgba(255, 196, 88, 0.45)');
      g.addColorStop(1, 'rgba(255, 196, 88, 0)');
      ctx.fillStyle = g;
      ctx.beginPath();
      ctx.arc(x, y, 54, 0, Math.PI * 2);
      ctx.fill();
      ctx.restore();
    }
  }

  if (trackTelemetry) st.lastRenderedSpecial = telemetry;
}


/* ===== MODULE: 04_renderer.js ===== */
/* 16-Layer Map Canvas Renderer (Main, Equal-Size Compare, Lightbox, Diff, Wall & Blind Mode, Guard Seat -10% Overlay) */

function currentLayers() {
  const ck = id => Boolean($(id)?.checked);
  return {
    realScene: ck('realScene'),
    arrows: ck('arrows'),
    laneIds: ck('laneIds'),
    mouths: ck('mouths'),
    solid: ck('solid'),
    occ: ck('occ'),
    treasures: ck('treasures'),
    seals: ck('seals'),
    tactics: ck('tactics'),
    rangeBands: ck('rangeBands'),
    cover: ck('cover'),
    waveDirs: ck('waveDirs'),
    congestion: ck('congestion'),
    homeRisk: ck('homeRisk'),
    special: ck('specialLayer'),
    names: ck('names')
  };
}

/**
 * Draw clean vector preview for a read-only design road prototype (from M45_DESIGN_CATALOGS.roads)
 * or a 300-level planner placeholder without triggering texture fetches.
 */
function drawCatalogRoadPreview(cv, roadEntry, opts = {}) {
  if (!cv || !roadEntry) return;
  const ctx = cv.getContext('2d');
  ctx.setTransform(cv.width / 960, 0, 0, cv.height / 540, 0, 0);
  ctx.clearRect(0, 0, 960, 540);

  const region = opts.region || roadEntry.suitable_regions?.[0] || 'spring';
  const blind = Boolean(opts.blindMode);
  const bgMap = {
    spring: '#e9f0dc',
    summer: '#dff0eb',
    autumn: '#f4ead8',
    forest: '#2b3d3a',
    snow: '#e6eef5',
    ancient: '#3b3944'
  };
  const dark = region === 'forest' || region === 'ancient';
  ctx.fillStyle = blind ? '#f6f5ec' : (bgMap[region] || '#edf0e2');
  ctx.fillRect(0, 0, 960, 540);

  // Subtle 15x8 board grid
  ctx.strokeStyle = dark && !blind ? 'rgba(220,235,220,0.12)' : 'rgba(92,108,88,0.14)';
  ctx.lineWidth = 1;
  for (let gx = 0; gx < 15; gx++) {
    for (let gy = 0; gy < 8; gy++) {
      const [wx, wy] = world([gx, gy]);
      ctx.strokeRect(wx - 28, wy - 28, 56, 56);
    }
  }

  // Optional stylized cluster zone preview block for 300-level planner drafts
  if (opts.clusterColor && !blind) {
    ctx.save();
    ctx.fillStyle = opts.clusterColor;
    ctx.globalAlpha = 0.14;
    ctx.fillRect(14, 14, 932, 24);
    ctx.restore();
  }

  const paths = roadEntry.paths || [];
  const road = new Path2D();
  for (const pts of paths) {
    if (!pts || pts.length < 2) continue;
    const wpts = pts.map(world);
    for (let i = 0; i < wpts.length; i++) {
      if (i === 0) road.moveTo(wpts[i][0], wpts[i][1]);
      else road.lineTo(wpts[i][0], wpts[i][1]);
    }
  }

  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';
  ctx.strokeStyle = blind ? '#3d4c43' : (dark ? '#7a8a78' : '#b7976b');
  ctx.lineWidth = blind ? 46 : 44;
  ctx.stroke(road);
  ctx.strokeStyle = blind ? '#ebe3c7' : (dark ? '#5a6e60' : '#f7e5be');
  ctx.lineWidth = blind ? 36 : 35;
  ctx.stroke(road);

  // Entrances (triangles) & Home (green house badge)
  for (const [li, pts] of paths.entries()) {
    if (!pts || pts.length < 2) continue;
    const p0 = world(pts[0]), p1 = world(pts[1]);
    const ang = Math.atan2(p1[1] - p0[1], p1[0] - p0[0]);
    ctx.save();
    ctx.translate(p0[0], p0[1]);
    ctx.rotate(ang);
    ctx.fillStyle = laneColors[li % laneColors.length];
    ctx.beginPath();
    ctx.moveTo(15, 0); ctx.lineTo(-10, -10); ctx.lineTo(-10, 10); ctx.closePath();
    ctx.fill();
    ctx.strokeStyle = '#fff';
    ctx.lineWidth = 2;
    ctx.stroke();
    ctx.restore();
  }

  if (roadEntry.home?.cell != null) {
    const [hx, hy] = world(roadEntry.home.cell);
    ctx.save();
    ctx.fillStyle = '#2d6b47';
    ctx.strokeStyle = '#fff9e6';
    ctx.lineWidth = 2.5;
    ctx.beginPath();
    ctx.roundRect(hx - 20, hy - 20, 40, 40, 8);
    ctx.fill();
    ctx.stroke();
    ctx.fillStyle = '#fffbe9';
    ctx.font = 'bold 16px "Microsoft YaHei",sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText('仓', hx, hy + 1);
    ctx.restore();
  }

  if (!blind && opts.sourceBadge) {
    badge(ctx, [86, 28], opts.sourceBadge, opts.sourceBadgeColor || '#7e521b');
  }
}

function drawMap(cv, c, optsOrMini = false) {
  if (!cv) return;
  const opt = typeof optsOrMini === 'boolean' ? { mini: optsOrMini } : (optsOrMini || {});
  const mini = Boolean(opt.mini);
  const blind = Boolean(opt.blindMode);
  const roadOnly = Boolean(opt.roadOnly);
  const prio = mini ? 'low' : 'high';
  const layers = opt.layers || (mini
    ? { realScene: !roadOnly, arrows: !blind, mouths: !blind, special: !blind }
    : currentLayers());

  const ctx = cv.getContext('2d');
  ctx.setTransform(cv.width / 960, 0, 0, cv.height / 540, 0, 0);
  ctx.clearRect(0, 0, 960, 540);
  ctx.fillStyle = (layers.realScene && !roadOnly) ? '#d4d9bd' : '#edf0e2';
  ctx.fillRect(0, 0, 960, 540);
  if (!c) return;

  const s = c.scene || {};
  const r = c.route || {};
  const g = c.goal || {};
  const t = c.report || {};
  const reg = c.brief?.region || 'spring';
  const lite = ['ancient', 'forest'].includes(reg);
  const paths = r.paths || [];
  const ex = r.expanded || [];
  const home = s.home || {};
  const h = !mini && !opt.ignoreSkin && home.skin_fits?.[$('skin')?.value] || home;
  const bg = s.background || {};
  const objects = s.objects || [];

  // 1. Base Ground / Blueprint Grid
  if (layers.realScene && !roadOnly) {
    drawRef(ctx, bg.path, [0, 0, 960, 540], null, prio);
  } else {
    ctx.strokeStyle = '#c5ceb8';
    ctx.lineWidth = 1;
    for (let k = 0; k < 120; k++) {
      const [x, y] = world(k);
      ctx.fillStyle = ((k % 15) + Math.floor(k / 15)) % 2 ? '#e7ecda' : '#f1f4e7';
      ctx.fillRect(x - 28, y - 28, 56, 56);
      ctx.strokeRect(x - 28, y - 28, 56, 56);
    }
  }

  // 2. Road Surface
  const road = new Path2D();
  for (const pts of paths) {
    if (!pts.length) continue;
    const pts2 = pts.map(world);
    const [sx, sy] = pts[0];
    if (sx === 0) pts2.unshift([-8, pts2[0][1]]);
    else if (sx === 14) pts2.unshift([968, pts2[0][1]]);
    else if (sy === 0) pts2.unshift([pts2[0][0], -8]);
    else if (sy === 7) pts2.unshift([pts2[0][0], 548]);
    for (let i = 0; i < pts2.length; i++) {
      const [x, y] = pts2[i];
      if (i === 0) road.moveTo(x, y);
      else road.lineTo(x, y);
    }
  }
  if (layers.realScene && !roadOnly) {
    for (const [ref, w, fallback] of [[bg.edge, 59, lite ? '#797d69' : '#ad9c75'], [bg.road, 53, lite ? '#6a7865' : '#dfceac']]) {
      const im = tex(ref, prio);
      ctx.strokeStyle = im ? ctx.createPattern(im, 'repeat') : fallback;
      ctx.lineWidth = w;
      ctx.lineCap = 'round';
      ctx.lineJoin = 'round';
      ctx.stroke(road);
    }
  } else {
    ctx.strokeStyle = roadOnly ? '#4c5c50' : '#bd9b6d';
    ctx.lineWidth = 44;
    ctx.lineCap = 'round';
    ctx.lineJoin = 'round';
    ctx.stroke(road);
    ctx.strokeStyle = roadOnly ? '#f5e8c8' : '#f8e6bd';
    ctx.lineWidth = 36;
    ctx.stroke(road);
  }

  // 3. Ground Objects, Edges & Accents (when realScene ON and not roadOnly)
  function drawObj(o) { drawRef(ctx, o.asset || s.resources?.[o.asset_id]?.path, o.world_rect, null, prio); }
  function accent(row) {
    const [alias, x, y, w, h0] = row;
    const info = s.resources?.[alias];
    if (info) drawRef(ctx, info.path, [x, y, w, h0], null, prio);
  }
  if (layers.realScene && !roadOnly) {
    for (const o of objects.filter(o => o.kind === 'ground')) drawObj(o);
    for (const row of [...(s.edges || []), ...(s.accents || [])]) accent(row);
  }

  // 4. Occupancy / Solid / Seals / Free Grid Layers
  const solidSet = new Set(s.solid || []);
  const freeSet = new Set(s.free_cells || []);
  const boxSet = new Set(boxCells(g));
  const sealSet = new Set(g.seals || []);
  const reservedSet = new Set(g.special?.reserved_cells || []);
  if (!mini && (layers.occ || layers.solid)) {
    for (let k = 0; k < 120; k++) {
      const [x, y] = world(k);
      let fill = null;
      if (layers.occ) {
        fill = solidSet.has(k) ? '#52493966' : boxSet.has(k) ? '#c18a26aa' : sealSet.has(k) ? '#826384aa' : reservedSet.has(k) ? '#b5563366' : freeSet.has(k) ? '#9ebd8748' : null;
      } else if (layers.solid && solidSet.has(k)) {
        fill = '#6b473578';
      }
      if (!fill) continue;
      ctx.fillStyle = fill;
      ctx.fillRect(x - 26, y - 26, 52, 52);
      ctx.strokeStyle = layers.solid && solidSet.has(k) ? '#8f3a26aa' : '#53654768';
      ctx.lineWidth = 1;
      ctx.strokeRect(x - 26.5, y - 26.5, 53, 53);
    }
  }

  // 5. Real Actor Coverage Heat Layer (distinguishes historical frozen raw heat vs official -10% effective heat!)
  if (!mini && layers.cover) {
    const actorId = $('actor')?.value;
    const proj = detectBackendRuntimeProjection(c);
    const useShrunk = st.ruleViewMode !== 'frozen';
    const heatSource = useShrunk
      ? (proj.effective?.report?.heat || t.heat || [])
      : (proj.raw?.report?.heat || t.heat || []);
    for (const a of heatSource) {
      let intensity = 0;
      const values = a.by_actor?.[actorId]?.cover;
      if (Array.isArray(values)) {
        intensity = Math.max(0, ...values);
      } else if (useShrunk) {
        const gp = getGuardRangeForCell(c, actorId, a.cell);
        const covObj = gp ? computeCellCoverageForRadius(c, a.cell, gp.activeEff) : null;
        intensity = covObj ? Math.max(0, ...covObj.coverByLane) : 0;
      }
      if (!intensity) continue;
      const [x, y] = world(a.cell);
      ctx.fillStyle = (useShrunk ? 'rgba(30,115,152,' : 'rgba(42,132,135,') + Math.min(0.8, 0.09 + intensity * 0.78) + ')';
      ctx.fillRect(x - 25, y - 25, 50, 50);
    }
  }

  // 6. Lane IDs Layer
  if (!mini && layers.laneIds) {
    ex.forEach((lane, li) => {
      const col = laneColors[li % laneColors.length];
      ctx.save();
      ctx.strokeStyle = col;
      ctx.lineWidth = 5;
      ctx.globalAlpha = 0.78;
      ctx.setLineDash([8, 6]);
      ctx.beginPath();
      lane.forEach((pt, i) => {
        const [x, y] = world(pt);
        const off = (li - (ex.length - 1) / 2) * 5;
        if (i === 0) ctx.moveTo(x + off, y + off);
        else ctx.lineTo(x + off, y + off);
      });
      ctx.stroke();
      ctx.restore();
      const mid = lane[Math.min(lane.length - 1, Math.max(1, Math.floor(lane.length * 0.35)))];
      if (mid) {
        const [mx, my] = world(mid);
        badge(ctx, [mx, my - 12 - li * 5], `路${li + 1} (${lane.length - 1}步)`, col);
      }
    });
  }

  // 7. Directional Road Arrows
  if (layers.arrows) {
    const seen = new Set();
    for (const lane of ex) {
      for (let i = 0; i + 1 < lane.length; i++) {
        const p = world(lane[i]), q = world(lane[i + 1]);
        const a = Math.atan2(q[1] - p[1], q[0] - p[0]);
        const id = idx(lane[i]) + '_' + idx(lane[i + 1]);
        if (seen.has(id) || i % 3 !== 1) continue;
        seen.add(id);
        item(ctx, '04_route/route_arrow_double_' + (lite && !roadOnly ? 'light' : 'dark'), (p[0] + q[0]) / 2, (p[1] + q[1]) / 2, [39, 36], a, [0.5, 0.5], prio);
      }
    }
  }

  // 8. Real Advantages, Recommended Districts, Highland & Key Turning Points
  if (!mini && layers.tactics) {
    // Key turning points (route bend vertices + junctions)
    const cornerSet = new Set();
    for (const pts of paths) for (let i = 1; i + 1 < pts.length; i++) cornerSet.add(idx(pts[i]));
    for (const j of r.junctions || []) cornerSet.add(idx(j.cell));
    for (const ck of cornerSet) {
      const [cx, cy] = world(ck);
      ctx.save();
      ctx.translate(cx, cy);
      ctx.rotate(Math.PI / 4);
      ctx.fillStyle = 'rgba(235, 174, 48, 0.85)';
      ctx.strokeStyle = '#6c3e08';
      ctx.lineWidth = 1.6;
      ctx.fillRect(-6, -6, 12, 12);
      ctx.strokeRect(-6, -6, 12, 12);
      ctx.restore();
    }

    for (const k of t.advantages || []) {
      const p = world(idx(k));
      item(ctx, '05_deployment/deploy_advantage_cell', ...p, [44, 35], 0, [0.5, 0.5], prio);
    }
    const roles = { front: '前截', back: '仓前', return: '二入', cross: '交火', hunt: '清箱' };
    for (const d of t.districts || []) {
      const p = world(d.cell);
      item(ctx, '05_deployment/deploy_recommend_cell', ...p, [37, 33], 0, [0.5, 0.5], prio);
      badge(ctx, [p[0], p[1] - 20], roles[d.role] || '推荐');
    }
    if (g.high_cell != null && g.high_cell >= 0) {
      const [hx, hy] = world(g.high_cell);
      ctx.save();
      ctx.strokeStyle = '#d49a1e';
      ctx.lineWidth = 2.6;
      ctx.strokeRect(hx - 25, hy - 25, 50, 50);
      ctx.restore();
      badge(ctx, [hx, hy + 21], '高地+32', '#9c620a');
    }
  }

  // 9. Solid Scene Objects (Y-sorted)
  if (layers.realScene && !roadOnly) {
    for (const o of objects.filter(o => o.kind !== 'ground').sort((a, b) => (a.world_rect[1] + a.world_rect[3]) - (b.world_rect[1] + b.world_rect[3]))) {
      drawObj(o);
    }
  }

  // 10. Treasures (1x1 & 2x2 footprints)
  if (!roadOnly) {
    const selTreasure = !mini && st.sel >= 0 ? findTreasureAtCell(g, st.sel) : null;
    for (const [kind] of Object.entries(g.boxes || {})) {
      const cells = footprint(g, kind);
      const points = cells.map(k => world(k));
      const center = [0, 1].map(i => points.reduce((sum, v) => sum + v[i], 0) / points.length);
      const id = '01_treasure/' + reg + '/treasure_' + kind + '_' + reg + '_intact';
      const size = cells.length === 4 ? st.art.items?.[id]?.display?.map(v => v * 2) : null;
      const isSelBox = selTreasure && selTreasure.kind === kind;

      if (!mini && (layers.treasures || isSelBox)) {
        const xs = points.map(p => p[0] - 26), ys = points.map(p => p[1] - 26);
        const rx = Math.min(...xs), ry = Math.min(...ys);
        const rw = Math.max(...points.map(p => p[0] + 26)) - rx;
        const rh = Math.max(...points.map(p => p[1] + 26)) - ry;
        ctx.save();
        ctx.fillStyle = isSelBox ? 'rgba(240, 180, 44, 0.34)' : 'rgba(218, 160, 42, 0.22)';
        ctx.strokeStyle = isSelBox ? '#ffdf6e' : (cells.length === 4 ? '#c46f14' : '#a87d28');
        ctx.lineWidth = isSelBox ? 3.5 : 2;
        ctx.beginPath();
        ctx.roundRect(rx, ry, rw, rh, 6);
        ctx.fill();
        ctx.stroke();
        ctx.restore();
      }
      item(ctx, id, center[0], center[1], size, 0, null, prio);
      if (!mini && (layers.treasures || isSelBox)) {
        badge(ctx, [center[0], center[1] - (cells.length === 4 ? 38 : 22)],
          (cells.length === 4 ? '大4格·' : '小1格·') + (boxKindNames[kind] || kind),
          cells.length === 4 ? '#a15714' : '#7d6221');
      }
    }
  }

  // 11. Sealed Cells (supports Trial v4 relocated seals e.g. Q09-A [39,78] & ghost released old seals [69,86] in diff mode)
  if (!roadOnly) {
    const projSeal = detectBackendRuntimeProjection(c);
    const v4Seals = projSeal.trialV4?.trial_v4?.seals;
    const activeSeals = (st.ruleViewMode !== 'frozen' && v4Seals?.overridden) ? v4Seals.seals : (g.seals || []);
    const releasedSeals = (st.ruleViewMode === 'diff' && v4Seals?.overridden) ? (v4Seals.released || []) : [];
    for (const k of releasedSeals) {
      const [x, y] = world(k);
      if (!mini) {
        ctx.save();
        ctx.strokeStyle = '#3b8c5a';
        ctx.lineWidth = 2;
        ctx.setLineDash([4, 3]);
        ctx.strokeRect(x - 24, y - 24, 48, 48);
        ctx.restore();
        badge(ctx, [x, y + 21], '旧封已释', '#2f7a4c');
      }
    }
    for (const k of activeSeals) {
      const [x, y] = world(k);
      if (!mini && layers.seals) {
        ctx.save();
        ctx.fillStyle = 'rgba(136, 92, 150, 0.28)';
        ctx.strokeStyle = v4Seals?.overridden && st.ruleViewMode !== 'frozen' ? '#b82e2e' : '#754485';
        ctx.lineWidth = 2.4;
        ctx.fillRect(x - 26, y - 26, 52, 52);
        ctx.strokeRect(x - 26, y - 26, 52, 52);
        ctx.restore();
      }
      item(ctx, '03_locked_cell/' + reg + '/locked_cell_' + reg + '_body', x, y, null, 0, null, prio);
      if (!mini && layers.seals) badge(ctx, [x, y + 21], v4Seals?.overridden && st.ruleViewMode !== 'frozen' ? '新2粮封格' : '2粮封格', '#6e3f7d');
    }
  }

  // 12. Physical Mouths
  if (layers.mouths) {
    for (let i = 0; i < (r.mouths || []).length; i++) {
      const m = r.mouths[i], p = world(m.cell), k = idx(m.cell), [x, y] = p;
      let side = m.side || m.edge || m.facing;
      if (!['west', 'east', 'north', 'south'].includes(side)) {
        side = k % 15 === 0 ? 'west' : k % 15 === 14 ? 'east' : k < 15 ? 'north' : k >= 105 ? 'south' : 'interior';
      }
      const id = side === 'interior'
        ? '02_spawn/interior/spawn_interior_' + reg
        : '02_spawn/edge/' + reg + '/spawn_edge_' + reg + '_' + side;
      item(ctx, id, x, y, null, 0, null, prio);
      if (!blind) badge(ctx, [x + 14, y - 20], '口' + (i + 1));
    }
  }

  // 13. Directional Warehouse (unless dual-basket special replaces central home)
  const sp = getSpecial(c);
  const skipDefaultHome = sp?.kind === 'dual' || home.kind === 'dual';
  if (!roadOnly && !skipDefaultHome && h.path && h.world_rect) {
    drawRef(ctx, h.path, h.world_rect, h.source_crop, prio);
  }
  if (!roadOnly && !skipDefaultHome && !mini && (layers.arrows || layers.homeRisk) && Array.isArray(h.sill_world) && h.sill_world.length === 2 && Array.isArray(h.sill_world[0])) {
    ctx.beginPath();
    ctx.moveTo(...h.sill_world[0]);
    ctx.lineTo(...h.sill_world[1]);
    ctx.strokeStyle = '#eebd62';
    ctx.lineWidth = layers.homeRisk ? 3.5 : 2;
    ctx.stroke();
  }

  // 14. Warehouse & Adjacent Foot Risk Layer
  if (!mini && layers.homeRisk) {
    if (Array.isArray(h.world_rect)) {
      ctx.save();
      ctx.strokeStyle = '#d98a2b';
      ctx.lineWidth = 2;
      ctx.setLineDash([5, 3]);
      ctx.strokeRect(...h.world_rect);
      ctx.restore();
    }
    for (const k of h.avoid_cells || []) {
      const [x, y] = world(k);
      ctx.save();
      ctx.fillStyle = 'rgba(215, 130, 36, 0.25)';
      ctx.strokeStyle = '#b56014';
      ctx.lineWidth = 1.8;
      ctx.fillRect(x - 25, y - 25, 50, 50);
      ctx.strokeRect(x - 25, y - 25, 50, 50);
      ctx.restore();
    }
    for (const k of s.blocked_click_cells || []) {
      const [x, y] = world(k);
      ctx.save();
      ctx.strokeStyle = '#c93824';
      ctx.lineWidth = 2.5;
      ctx.beginPath();
      ctx.moveTo(x - 18, y - 18); ctx.lineTo(x + 18, y + 18);
      ctx.moveTo(x + 18, y - 18); ctx.lineTo(x - 18, y + 18);
      ctx.stroke();
      ctx.restore();
      badge(ctx, [x, y + 20], '热区避让', '#a83222');
    }
    for (const k of h.covered_legal_foot_cells || []) {
      const [x, y] = world(k);
      badge(ctx, [x, y], '压脚告警', '#b51e16');
    }
  }

  // 15. Per-Wave Attack Direction Layer
  if (!mini && layers.waveDirs) {
    const wavesArr = c.wave?.waves || [];
    const targetWaves = st.waveDirIndex >= 0 && wavesArr[st.waveDirIndex] ? [wavesArr[st.waveDirIndex]] : wavesArr;
    const byPort = new Map();
    for (const w of targetWaves) {
      for (const pt of w.capacity?.ports || []) {
        byPort.set(pt.cell, (byPort.get(pt.cell) || 0) + (pt.counts ?? pt.count ?? 0));
      }
    }
    const dirVec = { east: [1, 0], west: [-1, 0], north: [0, -1], south: [0, 1] };
    for (const m of r.mouths || []) {
      const [x, y] = world(m.cell);
      const [dx, dy] = dirVec[m.entry] || [1, 0];
      const total = byPort.get(m.cell);
      ctx.save();
      ctx.strokeStyle = '#d94c26';
      ctx.fillStyle = '#d94c26';
      ctx.lineWidth = 4;
      const ex2 = x + dx * 42, ey2 = y + dy * 42;
      ctx.beginPath();
      ctx.moveTo(x, y);
      ctx.lineTo(ex2, ey2);
      ctx.stroke();
      const ang = Math.atan2(dy, dx);
      ctx.translate(ex2, ey2);
      ctx.rotate(ang);
      ctx.beginPath();
      ctx.moveTo(8, 0); ctx.lineTo(-6, -7); ctx.lineTo(-6, 7); ctx.closePath();
      ctx.fill();
      ctx.restore();
      const label = (st.waveDirIndex >= 0 ? `W${st.waveDirIndex + 1}: ` : '总: ') + (total != null ? total + '只' : '未测');
      badge(ctx, [x + dx * 24, y + dy * 24 - 16], label, '#9e351b');
    }
  }

  // 16. Congestion & Ranged-Stop Risk Layer
  if (!mini && layers.congestion) {
    for (const junc of r.junctions || []) {
      const [x, y] = world(junc.cell);
      ctx.save();
      ctx.strokeStyle = '#b85c16';
      ctx.fillStyle = 'rgba(220, 128, 36, 0.25)';
      ctx.lineWidth = 2.5;
      ctx.beginPath();
      ctx.arc(x, y, 22, 0, Math.PI * 2);
      ctx.fill();
      ctx.stroke();
      ctx.restore();
      badge(ctx, [x, y - 24], '合流口', '#9e4c14');
    }
    for (const rsc of t.ranged_stop_conditions || []) {
      for (const ds of rsc.deploy_sensitive || []) {
        if (!ds.inside_entrance) continue;
        const [x, y] = world(ds.site);
        ctx.save();
        ctx.strokeStyle = '#c92e24';
        ctx.lineWidth = 2.5;
        ctx.setLineDash([4, 3]);
        ctx.strokeRect(x - 24, y - 24, 48, 48);
        ctx.restore();
        badge(ctx, [x, y + 20], '入镜停步', '#a8231c');
      }
    }
    for (const w of c.wave?.waves || []) {
      const cc = w.capacity || {};
      if ((cc.severe_pairs || 0) > 0 || (cc.same_tick_pairs || 0) > 0) {
        for (const p of cc.ports || []) {
          const [x, y] = world(p.cell);
          ctx.save();
          ctx.strokeStyle = '#d41d1d';
          ctx.lineWidth = 3.5;
          ctx.beginPath();
          ctx.arc(x, y, 26, 0, Math.PI * 2);
          ctx.stroke();
          ctx.restore();
        }
      }
    }
  }

  // 17. Special Mechanisms & Outpost Layer
  const isMainCanvas = !mini && cv.id === 'mainmap';
  if (layers.special && !roadOnly) {
    drawSpecialLayer(ctx, c, mini, isMainCanvas);
  } else if (isMainCanvas) {
    st.lastRenderedSpecial = { kind: sp?.kind || null, disabled: true, drawnPaths: [], markersDrawn: 0 };
  }

  // 18. Scene Group Names & Locked / Hovered Group Halos
  if (!mini && (layers.names || st.hoverGroup != null || st.locks.size > 0)) {
    for (const grp of s.groups || []) {
      const gid = String(grp.id);
      const locked = st.locks.has(gid);
      const hovered = st.hoverGroup === gid;
      if (!layers.names && !locked && !hovered) continue;
      const z = grp.world_rect;
      if (Array.isArray(z) && z.length === 4) {
        ctx.save();
        ctx.strokeStyle = hovered ? '#ffcf54' : locked ? '#d4872c' : '#2c5c4a';
        ctx.lineWidth = hovered ? 3.5 : locked ? 2.5 : 1.5;
        ctx.setLineDash(locked ? [] : [5, 4]);
        ctx.strokeRect(z[0], z[1], z[2], z[3]);
        ctx.restore();
        badge(ctx, [z[0] + z[2] / 2, Math.max(18, z[1] + 10)], (locked ? '🔒 景 ' : '景 ') + gid, locked ? '#9e5714' : '#294e43');
      }
    }
  }

  // 19. Diff Overlay (for Before/After comparison or Q03-C/Q08-C mirror overlay canvases)
  if (opt.diffCells && opt.diffCells.size > 0) {
    for (const k of opt.diffCells) {
      const [x, y] = world(k);
      ctx.save();
      ctx.fillStyle = opt.diffColor || 'rgba(220, 92, 46, 0.28)';
      ctx.strokeStyle = opt.diffStroke || '#cf3e1c';
      ctx.lineWidth = 2.5;
      ctx.fillRect(x - 26, y - 26, 52, 52);
      ctx.strokeRect(x - 26, y - 26, 52, 52);
      ctx.restore();
    }
  }

  // 20. Near / Mid / Far Range Bands Reference (1.1 / 2.2 / 3.3 tiles)
  if (!mini && layers.rangeBands) {
    const anchor = st.sel >= 0 ? st.sel : (t.districts?.[0]?.cell ?? t.heat?.[0]?.cell ?? -1);
    if (anchor >= 0) {
      const p = world(anchor);
      const rings = [[1.1, '#d97828', '近1.1'], [2.2, '#28826e', '中2.2'], [3.3, '#2d6fa3', '远3.3']];
      for (const [tiles, col, lbl] of rings) {
        ctx.save();
        ctx.beginPath();
        ctx.arc(p[0], p[1], tiles * TILE, 0, Math.PI * 2);
        ctx.strokeStyle = col;
        ctx.lineWidth = 1.8;
        ctx.setLineDash([6, 4]);
        ctx.stroke();
        ctx.fillStyle = col;
        ctx.font = 'bold 11px "Microsoft YaHei",sans-serif';
        ctx.fillText(lbl, p[0] + tiles * TILE - 22, p[1] - 4);
        ctx.restore();
      }
    }
  }

  // 21. Selected Cell + Real Original vs -10% Shrunk Range + Covered Road Segments
  if (!mini && !opt.hideSel && st.sel >= 0) {
    const p = world(st.sel);
    item(ctx, '05_deployment/deploy_selected_cell', ...p, [52, 45], 0, [0.5, 0.5], prio);
    const actorId = $('actor')?.value;
    const seatCmp = actorId ? compareSeatRangeDelta(c, st.sel, actorId) : null;
    if (seatCmp) {
      const { guard: gp, orig, eff } = seatCmp;
      // Highlight covered road segments (amber = lost from 90%->60%, emerald = retained under Trial v4 60%)
      if (st.ruleViewMode !== 'frozen') {
        const refCov = seatCmp.legacy90 || orig;
        ctx.save();
        ctx.lineCap = 'round';
        ctx.lineWidth = 10;
        ctx.strokeStyle = 'rgba(224, 118, 42, 0.55)';
        for (const seg of refCov.coveredWorldSegments) {
          ctx.beginPath();
          ctx.moveTo(seg[0], seg[1]);
          ctx.lineTo(seg[2], seg[3]);
          ctx.stroke();
        }
        ctx.lineWidth = 8;
        ctx.strokeStyle = 'rgba(34, 168, 108, 0.78)';
        for (const seg of eff.coveredWorldSegments) {
          ctx.beginPath();
          ctx.moveTo(seg[0], seg[1]);
          ctx.lineTo(seg[2], seg[3]);
          ctx.stroke();
        }
        ctx.restore();
      }
      // Draw Original 100% (frozen) OR Handover 90% comparison ring (diff)
      if (st.ruleViewMode === 'frozen' || st.ruleViewMode === 'diff') {
        const refR = st.ruleViewMode === 'frozen' ? gp.activeOrig : gp.activeLegacy90;
        ctx.save();
        ctx.beginPath();
        ctx.arc(...p, refR, 0, Math.PI * 2);
        ctx.fillStyle = st.ruleViewMode === 'frozen'
          ? (lite ? 'rgba(240,223,177,0.12)' : 'rgba(55,95,82,0.12)')
          : 'rgba(180,104,40,0.06)';
        ctx.fill();
        ctx.strokeStyle = st.ruleViewMode === 'frozen' ? (lite ? '#f0dfb1' : '#2a5a4c') : '#c26b24';
        ctx.lineWidth = 2;
        ctx.setLineDash([6, 4]);
        ctx.stroke();
        ctx.restore();
      }
      // Draw Trial v4 60% Attack Range circle (effective OR diff)
      if (st.ruleViewMode === 'effective' || st.ruleViewMode === 'diff') {
        ctx.save();
        ctx.beginPath();
        ctx.arc(...p, gp.activeEff, 0, Math.PI * 2);
        ctx.fillStyle = lite ? 'rgba(128,225,198,0.12)' : 'rgba(28,122,96,0.12)';
        ctx.fill();
        ctx.strokeStyle = lite ? '#7fe8ca' : '#1b7a5e';
        ctx.lineWidth = 2.4;
        ctx.stroke();
        ctx.restore();
        const roleTag = gp.isRangedAtk ? '新60%' : (gp.id === 'bigmouth' ? '近战保持' : '友方保持');
        const tag = gp.isHigh && gp.highBonus > 0
          ? `高地 ${roleTag}:${gp.activeEff}px (90%:${gp.activeLegacy90} 原:${gp.activeOrig})`
          : `${roleTag}:${gp.activeEff}px (90%:${gp.activeLegacy90} 原:${gp.activeOrig})`;
        badge(ctx, [p[0], Math.max(18, p[1] - Math.min(gp.activeEff, 110))], tag, '#1b5e4c');
      }
    }
  }

  // 22. Clicked Risk Locator Ping Ring
  if (!mini && st.riskPing && st.riskPing.cell >= 0) {
    const p = world(st.riskPing.cell);
    ctx.save();
    ctx.strokeStyle = '#e03324';
    ctx.lineWidth = 3.5;
    ctx.beginPath();
    ctx.arc(p[0], p[1], 29, 0, Math.PI * 2);
    ctx.stroke();
    ctx.strokeStyle = '#fff5c8';
    ctx.lineWidth = 1.8;
    ctx.beginPath();
    ctx.arc(p[0], p[1], 32, 0, Math.PI * 2);
    ctx.stroke();
    ctx.restore();
    if (st.riskPing.label) badge(ctx, [p[0], Math.max(18, p[1] - 35)], '定位：' + st.riskPing.label, '#b5281c');
  }

  cv.dataset.loaded = String([...st.images.values()].filter(x => x.state === 'ok').length);
}


/* ===== MODULE: 05_quality_diff.js ===== */
/* Quality Metrics, Wave Threat Profile, Clickable Risk Locator, Version Diff, and Independent Review Store */

const REVIEW_STORAGE_KEY = 'm45_review_annotations_v2';

function loadAnnotations() {
  try {
    const raw = localStorage.getItem(REVIEW_STORAGE_KEY);
    if (raw) st.annotations = JSON.parse(raw) || {};
  } catch {
    st.annotations = {};
  }
}

function saveAnnotations() {
  try {
    localStorage.setItem(REVIEW_STORAGE_KEY, JSON.stringify(st.annotations));
  } catch { /* ignore storage quota/privacy restrictions */ }
}

function noteKey(c) {
  if (typeof c === 'string') return c;
  return c?.candidate_id || c?.id || (c?.qid + '-' + (c?.route?.fingerprint || '').slice(0, 10));
}

function getNote(c) {
  if (!c) return { verdict: '', favorite: false, tier: '', reasons: [], blindRating: '', tags: [], comment: '', updatedAt: '' };
  const k = noteKey(c);
  const rec = st.annotations[k];
  if (rec) {
    return {
      verdict: rec.verdict || '',
      favorite: Boolean(rec.favorite),
      tier: rec.tier || '',
      reasons: Array.isArray(rec.reasons) ? rec.reasons : [],
      blindRating: rec.blindRating || '',
      tags: Array.isArray(rec.tags) ? rec.tags : [],
      comment: rec.comment || '',
      updatedAt: rec.updatedAt || '',
      id: rec.id || (typeof c === 'object' ? (c.id || c.qid) : k),
      qid: rec.qid || (typeof c === 'object' ? c.qid : ''),
      region: rec.region || (typeof c === 'object' ? (c.brief?.region || '') : '')
    };
  }
  return {
    verdict: '',
    favorite: false,
    tier: '',
    reasons: [],
    blindRating: '',
    tags: [],
    comment: '',
    updatedAt: '',
    id: typeof c === 'object' ? (c.id || c.qid) : k,
    qid: typeof c === 'object' ? (c.qid || '') : '',
    region: typeof c === 'object' ? (c.brief?.region || '') : ''
  };
}

function setNote(c, patch) {
  if (!c) return;
  const k = noteKey(c);
  const cur = getNote(c);
  const next = {
    ...cur,
    ...patch,
    id: typeof c === 'object' ? (c.id || c.qid || cur.id) : cur.id,
    qid: typeof c === 'object' ? (c.qid || cur.qid) : cur.qid,
    region: typeof c === 'object' ? (c.brief?.region || cur.region) : cur.region,
    candidate_id: (typeof c === 'object' && c.candidate_id) ? c.candidate_id : k,
    mock: typeof c === 'object' ? Boolean(isMockOrLocal(c)) : Boolean(cur.mock),
    updatedAt: new Date().toISOString()
  };
  const empty = !next.verdict && !next.favorite && !next.tier && !next.blindRating
    && (!next.reasons || !next.reasons.length)
    && (!next.tags || !next.tags.length)
    && !String(next.comment || '').trim();
  if (empty) {
    delete st.annotations[k];
  } else {
    st.annotations[k] = next;
  }
  saveAnnotations();
}

function verdictInfo(v) {
  return VERDICT_MAP[v] || { id: '', short: '', label: '未标注', tone: 'none' };
}

function getPrimaryTactic(c) {
  const spKind = c?.goal?.special?.kind;
  if (spKind) return spKind;
  if (c?.brief?.goal_kind === 'outpost') return 'outpost';
  const role = c?.report?.districts?.[0]?.role;
  if (role) return role;
  return c?.brief?.goal_kind || 'warehouse';
}

/**
 * Exact wave & threat composition profile derived strictly from frozen wave.waves[].spawns[].
 * Optionally reflects Codex Q04 south-nest burrow_mole override ONLY when useLiveRule=true (clearly flagged!).
 */
function computeWaveThreatProfile(c, useLiveRule = false) {
  const wavesArr = c?.wave?.waves || [];
  let total = 0, rangedTotal = 0, burrowTotal = 0, supportTotal = 0, peakWave = 0;
  const perWave = [];
  const isQ04 = c?.qid === 'Q04' || c?.goal?.special?.kind === 'counterraid';

  for (let i = 0; i < wavesArr.length; i++) {
    const w = wavesArr[i];
    const spawns = Array.isArray(w.spawns) ? w.spawns : [];
    let ranged = 0, burrow = 0, support = 0;
    for (const row of spawns) {
      let enemy = row.enemy;
      if (useLiveRule && isQ04 && row.counterraid_group === 'south') {
        enemy = 'burrow_mole';
      }
      const meta = ENEMY_CATALOG[enemy];
      if (meta?.ranged) ranged++;
      if (meta?.burrow) burrow++;
      if (meta?.role === 'support') support++;
    }
    const n = spawns.length;
    total += n;
    rangedTotal += ranged;
    burrowTotal += burrow;
    supportTotal += support;
    if (n > peakWave) peakWave = n;
    perWave.push({ wave: w.wave ?? (i + 1), count: n, ranged, burrow, support });
  }
  return {
    waveCount: wavesArr.length,
    total,
    peakWave,
    rangedTotal,
    burrowTotal,
    supportTotal,
    rangedRatio: total > 0 ? Math.round((rangedTotal / total) * 1000) / 10 : 0,
    burrowRatio: total > 0 ? Math.round((burrowTotal / total) * 1000) / 10 : 0,
    perWave
  };
}

function computeQualityMetrics(c) {
  if (!c) return null;
  const r = c.route || {};
  const s = c.scene || {};
  const g = c.goal || {};
  const t = c.report || {};
  const sig = t.tactical_signature || {};
  const paths = r.paths || [];
  const turnsByLane = paths.map(p => Math.max(0, p.length - 2));
  const totalTurns = turnsByLane.reduce((a, b) => a + b, 0);
  const boxEntries = Object.keys(g.boxes || {});
  const largeBoxes = boxEntries.filter(k => footprint(g, k).length === 4);
  const smallBoxes = boxEntries.filter(k => footprint(g, k).length !== 4);
  const wavesArr = c.wave?.waves || [];
  const waveCounts = wavesArr.map(w => (w.spawns || []).length);
  const portTotals = new Map();
  for (const w of wavesArr) {
    for (const p of w.capacity?.ports || []) {
      portTotals.set(p.cell, (portTotals.get(p.cell) || 0) + (p.counts ?? p.count ?? 0));
    }
  }
  const threat = computeWaveThreatProfile(c, st.ruleViewMode !== 'frozen');
  const ad = adaptSpecial(c);
  return {
    lengths: r.lengths || [],
    mouthCount: (r.mouths || []).length,
    junctionCount: (r.junctions || []).length,
    turnsByLane,
    totalTurns,
    commonTail: r.common_tail_steps,
    repeatAccess: sig.repeat_access,
    freeCells: (s.free_cells || []).length,
    solidCells: (s.solid || []).length,
    boxUnlockCells: boxCells(g).length,
    largeBoxes,
    smallBoxes,
    seals: g.seals || [],
    highCell: g.high_cell,
    advantages: t.advantages || [],
    districts: t.districts || [],
    fireCover: sig.fire_cover,
    meleeCount: (r.melee_contact_cells || []).length,
    waveCounts,
    threat,
    portTotals: [...portTotals.entries()],
    blockedClicks: s.blocked_click_cells || [],
    specialEvents: ad ? ad.events : [],
    rangedStops: t.ranged_stop_conditions || [],
    score: t.score,
    naturalWin: t.natural_win,
    actualFirstContact: t.actual_first_contact,
    primaryTactic: getPrimaryTactic(c),
    category: classifyMapCategory(c)
  };
}

function collectRisks(c, batchRejects = []) {
  const out = [];
  if (!c) return out;
  const s = c.scene || {};
  const g = c.goal || {};
  const t = c.report || {};
  const home = s.home || {};

  for (const rj of t.rejects || []) {
    out.push({ level: 'warn', title: '候选拒因：' + (rj.code || 'REJECT'), detail: rj.reason || rj.message || '', cell: rj.cell ?? -1 });
  }
  for (const k of home.covered_legal_foot_cells || []) {
    out.push({ level: 'warn', title: '仓体压住合法脚格', detail: `格 ${k} 存在仓体像素压脚冲突`, cell: k });
  }
  for (const k of s.blocked_click_cells || []) {
    out.push({ level: 'info', title: '像素点击热区避让格', detail: `格 ${k} 靠近建筑/仓体边缘，不推荐摆箱或作为首推阵地`, cell: k });
  }
  for (const rsc of t.ranged_stop_conditions || []) {
    for (const ds of rsc.deploy_sensitive || []) {
      if (ds.inside_entrance) {
        out.push({
          level: 'warn',
          title: `远程怪入镜停步风险（${ENEMY_CATALOG[rsc.actor]?.name || rsc.actor}）`,
          detail: `在格 ${ds.site} 布防可能使路${Number(ds.lane) + 1} 远程怪在入口 ${ds.first_lock_px}px 内停步`,
          cell: ds.site
        });
      }
    }
  }
  for (const [wi, w] of (c.wave?.waves || []).entries()) {
    const cc = w.capacity || {};
    if ((cc.same_tick_pairs || 0) > 0 || (cc.severe_pairs || 0) > 0) {
      const pcell = cc.ports?.[0]?.cell ?? -1;
      out.push({
        level: 'warn',
        title: `W${wi + 1} 入口拥堵告警`,
        detail: `同口齐出 ${val(cc.same_tick_pairs)} / 持续严重 ${val(cc.severe_pairs)}`,
        cell: pcell
      });
    }
    for (const tg of cc.tightest || []) {
      if (typeof tg.margin_ticks === 'number' && tg.margin_ticks <= 2) {
        out.push({
          level: 'info',
          title: `W${wi + 1} 紧凑间隔（余量 ${tg.margin_ticks} tick）`,
          detail: `入口格 ${tg.cell}：${(tg.actors || []).join('→')} 间隔 ${tg.gap} tick`,
          cell: tg.cell
        });
      }
    }
  }

  // Runtime rule drift alert when backend hasn't synced yet
  const proj = detectBackendRuntimeProjection(c);
  if (!proj.synced && !isMockOrLocal(c)) {
    out.push({
      level: 'info',
      title: '后端实战投影尚未同步',
      detail: `缺失字段：${proj.missingFields.join('；')}（当前新规数值仅为源码规则前端对照，不冒充Godot实测）`,
      cell: g.high_cell ?? -1
    });
  }

  // Unified real + mock special markers via adaptSpecial()
  const ad = adaptSpecial(c);
  if (ad) {
    if (ad.kind === 'counterraid') {
      const q4Diff = !ad.isMock ? computeQ04RuntimeDiff(c) : null;
      for (const n of ad.nests) {
        const live = q4Diff?.nests.find(x => x.id === n.id);
        out.push({
          level: 'info',
          title: `反攻窝点 · ${live && st.ruleViewMode !== 'frozen' ? live.liveLabel : n.label}`,
          detail: live && st.ruleViewMode !== 'frozen'
            ? `新规绑出怪口格 ${live.liveCell}（原离路4格 [${n.footprint.join(',')}] 释放）· ${live.liveThreat}`
            : `占格 [${n.footprint.join(',')}] · 关联路${n.lane + 1}${n.wave ? ' · W' + n.wave + '决策' : ''}`,
          cell: live && st.ruleViewMode !== 'frozen' ? live.liveCell : n.cell
        });
      }
    } else if (ad.kind === 'sluice') {
      if (ad.forkCell != null) {
        out.push({
          level: 'info',
          title: '自动水闸分流口',
          detail: `格 ${ad.forkCell} · ${ad.branches.map(b => b.label).join(' / ')}`,
          cell: ad.forkCell
        });
      }
      for (const wk of ad.wetlandCells) {
        out.push({ level: 'info', title: '水闸湿地减速格', detail: `格 ${wk} 位于湿地支路`, cell: wk });
      }
    } else if (ad.kind === 'dual') {
      for (const b of ad.baskets) {
        out.push({
          level: 'info',
          title: `双筐目标 · ${b.label}`,
          detail: `格 ${b.cell} · 朝向 ${b.facing || '—'} · 血量 ${b.hp ?? '?'} · 路${b.lane + 1}`,
          cell: b.cell
        });
      }
      for (const sr of ad.splitRiskMarkers) {
        out.push({ level: 'warn', title: '双筐分防平衡点', detail: `格 ${sr.cell} · 需防单点通吃两路`, cell: idx(sr.cell) });
      }
    } else if (ad.kind === 'escort') {
      for (const stn of ad.stations) {
        out.push({
          level: 'info',
          title: `护送第 ${stn.displayIndex} 站 · ${stn.name}`,
          detail: `格 ${stn.cell} · 进度 ${stn.progress != null ? Math.round(stn.progress * 100) + '%' : '—'} · 近防 ${stn.nearFeet.length} 格`,
          cell: stn.cell
        });
      }
      const q7Diff = !ad.isMock ? computeQ07RuntimeDiff(c) : null;
      if (q7Diff && st.ruleViewMode !== 'frozen') {
        for (const a of q7Diff.ambushes) {
          out.push({
            level: a.frozenTooCloseToCart ? 'warn' : 'info',
            title: `W${a.wave} 伏击新规落点（${a.enemyName}）`,
            detail: `冻结格${a.frozenCell}(距车${a.frozenCarGapPx}px) → 安全格${a.liveCell}(距车${a.liveCarGapPx ?? '?'}px) · ${a.warningSec}s预警`,
            cell: a.liveCell
          });
        }
      } else {
        for (const amb of ad.ambushes) {
          out.push({
            level: 'warn',
            title: `W${amb.wave ?? '?'} 护送伏击点`,
            detail: `格 ${amb.cell}${amb.atTick != null ? ` · 触发@${amb.atTick}t` : ''}${amb.enemyLabel ? ` · ${amb.enemyLabel}` : ''}`,
            cell: amb.cell
          });
        }
      }
    } else if (ad.kind === 'boss') {
      for (const em of ad.entryMarkers) {
        out.push({
          level: 'warn',
          title: `首领入场口 · ${ad.bossName}`,
          detail: `W${em.wave ?? ad.bossWave ?? '?'} 路${Number(em.lane ?? ad.bossLane) + 1}${ad.bossHp != null ? ` · ${ad.bossHp}HP` : ''}`,
          cell: em.cell
        });
      }
      for (const cm of ad.cleanupMarkers) {
        out.push({
          level: 'info',
          title: `首领后清尾点 · W${cm.wave ?? ad.cleanupWaves[0] ?? '?'}`,
          detail: cm.label || '击败首领后仍需完成清尾波',
          cell: cm.cell
        });
      }
    }
  } else if (c.brief?.goal_kind === 'outpost' && (g.outpost || c.route?.outpost)) {
    const op = g.outpost || c.route.outpost;
    out.push({
      level: 'info',
      title: '前哨中段点',
      detail: `占比 ${op.position_ratio != null ? Math.round(op.position_ratio * 1000) / 10 + '%' : '未测'} · 近身免费脚位 [${(op.guard_feet || []).join(',')}]`,
      cell: op.cell
    });
  }
  for (const br of (batchRejects || []).slice(0, 6)) {
    if (br.cell != null) {
      out.push({ level: 'info', title: '同批淘汰样本：' + (br.code || br.stage), detail: br.reason || br.message || '', cell: br.cell });
    }
  }
  return out;
}

function computeVersionDiff(base, curr) {
  if (!base || !curr) return null;
  const objKey = o => `${o.asset_id}@${(o.footprint_cells || []).join(',')}`;
  const baseObjs = new Map((base.scene?.objects || []).map(o => [objKey(o), o]));
  const currObjs = new Map((curr.scene?.objects || []).map(o => [objKey(o), o]));
  const removedObjects = [...baseObjs.entries()].filter(([k]) => !currObjs.has(k)).map(([, o]) => o);
  const addedObjects = [...currObjs.entries()].filter(([k]) => !baseObjs.has(k)).map(([, o]) => o);

  const baseGroups = new Map((base.scene?.groups || []).map(g => [String(g.id), g.fingerprint]));
  const currGroups = new Map((curr.scene?.groups || []).map(g => [String(g.id), g.fingerprint]));
  const keptGroups = [...currGroups.entries()].filter(([id, fp]) => baseGroups.get(id) === fp).map(([id]) => id);

  const boxesMoved = [];
  for (const kind of Object.keys(curr.goal?.boxes || {})) {
    const bfp = footprint(base.goal, kind).join(',');
    const cfp = footprint(curr.goal, kind).join(',');
    if (bfp !== cfp) boxesMoved.push({ kind, before: footprint(base.goal, kind), after: footprint(curr.goal, kind) });
  }
  const baseSeals = (base.goal?.seals || []).slice().sort((a, b) => a - b);
  const currSeals = (curr.goal?.seals || []).slice().sort((a, b) => a - b);
  const sealsChanged = JSON.stringify(baseSeals) !== JSON.stringify(currSeals);
  const edgesChanged = JSON.stringify(base.scene?.edges || []) !== JSON.stringify(curr.scene?.edges || []);

  const leftChangedCells = new Set();
  const rightChangedCells = new Set();
  removedObjects.forEach(o => (o.footprint_cells || []).forEach(k => leftChangedCells.add(k)));
  addedObjects.forEach(o => (o.footprint_cells || []).forEach(k => rightChangedCells.add(k)));
  boxesMoved.forEach(m => {
    m.before.forEach(k => leftChangedCells.add(k));
    m.after.forEach(k => rightChangedCells.add(k));
  });
  if (sealsChanged) {
    baseSeals.filter(k => !currSeals.includes(k)).forEach(k => leftChangedCells.add(k));
    currSeals.filter(k => !baseSeals.includes(k)).forEach(k => rightChangedCells.add(k));
  }

  const freeBefore = (base.scene?.free_cells || []).length;
  const freeAfter = (curr.scene?.free_cells || []).length;
  const parts = [];
  if (addedObjects.length || removedObjects.length) parts.push(`景物 +${addedObjects.length}/-${removedObjects.length}（保持不变景群 ${keptGroups.length} 组）`);
  if (boxesMoved.length) parts.push(`宝箱变动 ${boxesMoved.map(m => boxKindNames[m.kind] || m.kind).join('、')}`);
  if (sealsChanged) parts.push(`封禁格 [${baseSeals.join(',')}] → [${currSeals.join(',')}]`);
  if (edgesChanged) parts.push(`边景氛围更新（${(base.scene?.edges || []).length} → ${(curr.scene?.edges || []).length}）`);
  if (freeBefore !== freeAfter) parts.push(`免费格 ${freeBefore} → ${freeAfter}`);
  if (!parts.length) parts.push('与基线版本内容完全一致');

  return {
    summary: parts.join(' · '),
    addedObjects,
    removedObjects,
    keptGroups,
    boxesMoved,
    sealsChanged,
    baseSeals,
    currSeals,
    edgesChanged,
    freeBefore,
    freeAfter,
    leftChangedCells,
    rightChangedCells
  };
}

function downloadFile(filename, content, mime) {
  const a = document.createElement('a');
  a.download = filename;
  a.href = URL.createObjectURL(new Blob([content], { type: mime }));
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 1500);
}

function buildReviewNotesExportPayload() {
  const entries = Object.values(st.annotations).sort((a, b) => String(a.id).localeCompare(String(b.id)));
  return {
    schema: 'm45-review-annotations/3.0',
    exported_at: new Date().toISOString(),
    does_not_overwrite_frozen: true,
    note: '仅独立前端审核结论导出（含收藏/推荐/等级/淘汰原因/盲看识别记录），不覆盖后端真实冻结数据。',
    count: entries.length,
    records: entries
  };
}

function exportReviewNotes(format) {
  const doc = buildReviewNotesExportPayload();
  const entries = doc.records;
  const stamp = new Date().toISOString().slice(0, 19).replace(/[:T]/g, '-');
  if (format === 'json') {
    downloadFile(`m45-review-notes-${stamp}.json`, JSON.stringify(doc, null, 2), 'application/json');
    return doc;
  }
  const blindMap = { clear: '一眼认出', fuzzy: '勉强认出', unclear: '认不出', '': '—' };
  const lines = [
    '# 《守住萝卜田》M4/M5 地图综合审核记录',
    '',
    `导出时间：${new Date().toLocaleString()} · 共 ${entries.length} 条记录（独立导出，未改写任何真实冻结数据）`,
    '',
    '| 候选 | 关卡组 | 区域 | 收藏 | 等级 | 审核结论 | 具体原因 | 盲看识别 | 意见 | 来源 |',
    '|---|---|---|---|---|---|---|---|---|---|'
  ];
  for (const r of entries) {
    lines.push(`| ${r.id || r.candidate_id} | ${r.qid || '—'} | ${names[r.region] || r.region || '—'} | ${r.favorite ? '♥' : '—'} | ${r.tier || '—'} | ${verdictInfo(r.verdict).label} | ${(r.reasons || []).concat(r.tags || []).join('、') || '—'} | ${blindMap[r.blindRating || ''] || '—'} | ${String(r.comment || '—').replace(/\r?\n/g, ' ')} | ${r.mock ? '模拟' : '真实'} |`);
  }
  downloadFile(`m45-review-notes-${stamp}.md`, lines.join('\n') + '\n', 'text/markdown; charset=utf-8');
  return lines.join('\n');
}

function restoreReviewNotesFromPayload(parsed, merge = true) {
  let recs = [];
  if (Array.isArray(parsed?.records)) recs = parsed.records;
  else if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) recs = Object.values(parsed);
  else throw Error('无效的审核记录 JSON（需要 records 数组）');

  if (!merge) st.annotations = {};
  let count = 0;
  for (const r of recs) {
    if (!r || typeof r !== 'object') continue;
    const key = r.candidate_id || r.id;
    if (!key) continue;
    st.annotations[key] = {
      id: r.id || key,
      qid: r.qid || '',
      region: r.region || '',
      candidate_id: key,
      verdict: r.verdict || '',
      favorite: Boolean(r.favorite),
      tier: r.tier || '',
      reasons: Array.isArray(r.reasons) ? r.reasons.slice() : [],
      blindRating: r.blindRating || '',
      tags: Array.isArray(r.tags) ? r.tags.slice() : [],
      comment: String(r.comment || ''),
      mock: Boolean(r.mock),
      updatedAt: r.updatedAt || new Date().toISOString()
    };
    count++;
  }
  saveAnnotations();
  return count;
}


/* ===== MODULE: 05b_batch_synthesis.js ===== */
/* Global 90-Map Route Similarity (Mirror/Rotate/Translate/Variant/IO/Structure),
 * Dedicated Q03-C vs Q08-C Case Study, Landscape Repetition Audit & Synthesis Board */

function transformCoords(cells, mode) {
  const pts = [];
  for (const k of cells || []) {
    const [x, y] = xyOf(k);
    if (mode === 'id') pts.push([x, y]);
    else if (mode === 'mx') pts.push([14 - x, y]);
    else if (mode === 'my') pts.push([x, 7 - y]);
    else if (mode === 'mxy') pts.push([14 - x, 7 - y]);
    else if (mode === 'r90') pts.push([Math.round(((7 - y) / 7) * 14), Math.round((x / 14) * 7)]);
    else if (mode === 'r270') pts.push([Math.round((y / 7) * 14), Math.round(((14 - x) / 14) * 7)]);
  }
  return pts;
}

function ptsToCellSet(pts) {
  const out = new Set();
  for (const [x, y] of pts) out.add(15 * Math.max(0, Math.min(7, y)) + Math.max(0, Math.min(14, x)));
  return out;
}

function normalizeTranslatedSet(pts) {
  if (!pts.length) return new Set();
  const minX = Math.min(...pts.map(p => p[0]));
  const minY = Math.min(...pts.map(p => p[1]));
  const out = new Set();
  for (const [x, y] of pts) out.add(`${x - minX},${y - minY}`);
  return out;
}

function jaccardSets(a, b) {
  if (!a.size && !b.size) return 0;
  let inter = 0;
  for (const x of a) if (b.has(x)) inter++;
  const union = a.size + b.size - inter;
  return union ? inter / union : 0;
}

function levenshtein(a, b) {
  const m = a.length, n = b.length;
  if (!m) return n;
  if (!n) return m;
  let prev = Array.from({ length: n + 1 }, (_, j) => j);
  for (let i = 1; i <= m; i++) {
    const cur = [i];
    for (let j = 1; j <= n; j++) {
      const cost = a[i - 1] === b[j - 1] ? 0 : 1;
      cur[j] = Math.min(cur[j - 1] + 1, prev[j] + 1, prev[j - 1] + cost);
    }
    prev = cur;
  }
  return prev[n];
}

function extractTurnSignature(paths) {
  if (!Array.isArray(paths) || !paths.length) return '';
  const codes = paths.map(pts => {
    if (!Array.isArray(pts) || pts.length < 3) return '';
    let s = '';
    for (let i = 1; i + 1 < pts.length; i++) {
      const dx1 = Math.sign(pts[i][0] - pts[i - 1][0]), dy1 = Math.sign(pts[i][1] - pts[i - 1][1]);
      const dx2 = Math.sign(pts[i + 1][0] - pts[i][0]), dy2 = Math.sign(pts[i + 1][1] - pts[i][1]);
      const cross = dx1 * dy2 - dy1 * dx2;
      s += cross > 0 ? 'R' : cross < 0 ? 'L' : 'S';
    }
    return s;
  }).sort();
  return codes.join('|');
}

function flipTurnSignature(sig) {
  return sig.replace(/[LR]/g, ch => (ch === 'L' ? 'R' : 'L'));
}

/**
 * Exact tactical_distance aligned with tools/m45_capacity.py::tactical_distance().
 */
function computeExactTacticalDistance(a, b) {
  const x = a?.report?.tactical_signature || a?.tactical_signature;
  const y = b?.report?.tactical_signature || b?.tactical_signature;
  if (!x || !y) return null;
  const scales = {
    length: 13, spread: 8, shared_fraction: 0.40,
    early_access: 0.25, late_access: 0.25, cross_access: 0.36,
    repeat_access: 0.36, fire_cover: 0.20, districts: 2,
    box_access: 0.28, outpost_access: 0.30, ports: 1, lanes: 1
  };
  let sum = 0, used = 0;
  for (const k of Object.keys(scales)) {
    if (typeof x[k] === 'number' && typeof y[k] === 'number') {
      sum += Math.min(1, Math.abs(x[k] - y[k]) / scales[k]);
      used++;
    }
  }
  return used ? Number((sum / used).toFixed(4)) : null;
}

/**
 * Full 6-axis route & offense/defense similarity:
 *   1) Raw & Mirror (左右镜像 / 上下镜像 / 180°旋转)
 *   2) 90°/270° Rotation (aspect-normalized)
 *   3) Translation-aligned (bbox origin aligned across mirrors)
 *   4) Slight-variant turn-sequence edit similarity (L/R turn codes + mirror flip)
 *   5) Entrance/Exit topology similarity (mouth count, entry sides, home facing & quadrant)
 *   6) Offense/Defense structure similarity (exact m45_capacity tactical_distance)
 */
function computeRouteSimilarity(a, b) {
  if (!a || !b) return null;
  const cellsA = a.route?.road_cells || [];
  const cellsB = b.route?.road_cells || [];
  const ptsA = transformCoords(cellsA, 'id');
  const setA = ptsToCellSet(ptsA);
  const normA = normalizeTranslatedSet(ptsA);

  const rawJaccard = jaccardSets(setA, ptsToCellSet(transformCoords(cellsB, 'id')));

  // Mirror & 180° rotation
  let bestMirror = rawJaccard;
  let bestMode = '原位';
  let bestMirrorKey = 'id';
  for (const [m, lbl] of [['mx', '左右镜像'], ['my', '上下镜像'], ['mxy', '180°旋转']]) {
    const j = jaccardSets(setA, ptsToCellSet(transformCoords(cellsB, m)));
    if (j > bestMirror) { bestMirror = j; bestMode = lbl; bestMirrorKey = m; }
  }

  // 90° / 270° aspect-normalized rotation
  let bestRotate = 0;
  let bestRotateMode = '无';
  for (const [m, lbl] of [['r90', '90°顺转'], ['r270', '90°逆转']]) {
    const j = jaccardSets(setA, ptsToCellSet(transformCoords(cellsB, m)));
    if (j > bestRotate) { bestRotate = j; bestRotateMode = lbl; }
  }

  // Translation-aligned (origin-shifted across id/mx/my/mxy)
  let bestTranslate = 0;
  let bestTranslateMode = '原位平移';
  for (const [m, lbl] of [['id', '纯平移'], ['mx', '平移+左右镜像'], ['my', '平移+上下镜像'], ['mxy', '平移+180°']]) {
    const j = jaccardSets(normA, normalizeTranslatedSet(transformCoords(cellsB, m)));
    if (j > bestTranslate) { bestTranslate = j; bestTranslateMode = lbl; }
  }

  // Slight-variant turn sequence similarity
  const turnA = extractTurnSignature(a.route?.paths);
  const turnB = extractTurnSignature(b.route?.paths);
  let turnSeqSim = 0;
  if (turnA && turnB) {
    const d1 = levenshtein(turnA, turnB);
    const d2 = levenshtein(turnA, flipTurnSignature(turnB));
    const maxLen = Math.max(turnA.length, turnB.length, 1);
    turnSeqSim = Math.max(0, 1 - Math.min(d1, d2) / maxLen);
  }

  // Entrance/exit topology similarity
  const mA = a.route?.mouths || [], mB = b.route?.mouths || [];
  const mouthCountSim = 1 - Math.min(1, Math.abs(mA.length - mB.length) / Math.max(1, Math.max(mA.length, mB.length)));
  const sideSet = ms => new Set(ms.map(m => m.side || m.edge || m.entry || 'x'));
  const sideSim = jaccardSets(sideSet(mA), sideSet(mB));
  const homeFaceMatch = (a.route?.home_facing && a.route?.home_facing === b.route?.home_facing) ? 1 : 0;
  const homeDist = (a.route?.home_cell != null && b.route?.home_cell != null)
    ? Math.max(0, 1 - manhattan(a.route.home_cell, b.route.home_cell) / 14)
    : 0.5;
  const ioSim = mouthCountSim * 0.40 + sideSim * 0.25 + homeFaceMatch * 0.15 + homeDist * 0.20;

  // Offense/defense tactical structure distance
  const sigDist = computeExactTacticalDistance(a, b);
  const structSim = sigDist != null ? Math.max(0, 1 - sigDist) : null;

  const lenA = (a.route?.lengths || []).slice().sort((x, y) => x - y);
  const lenB = (b.route?.lengths || []).slice().sort((x, y) => x - y);
  const sumA = lenA.reduce((s, v) => s + v, 0);
  const sumB = lenB.reduce((s, v) => s + v, 0);
  const lenRatio = Math.max(sumA, sumB) > 0 ? Math.min(sumA, sumB) / Math.max(sumA, sumB) : 0;

  const sameFamily = Boolean(a.route?.family && b.route?.family && a.route.family === b.route.family);
  const sameRegion = Boolean(a.brief?.region && b.brief?.region && a.brief.region === b.brief.region);
  const sameMech = (a.goal?.special?.kind || a.brief?.goal_kind) === (b.goal?.special?.kind || b.brief?.goal_kind);

  const bestSpatial = Math.max(bestMirror, bestTranslate, bestRotate);
  const geomSim = Math.min(1, bestSpatial * 0.55 + turnSeqSim * 0.20 + lenRatio * 0.15 + (sameFamily ? 0.10 : 0));
  const overallSim = structSim != null
    ? Math.min(1, geomSim * 0.62 + structSim * 0.26 + ioSim * 0.12)
    : Math.min(1, geomSim * 0.80 + ioSim * 0.20);

  const flags = [];
  if (bestMirror >= 0.75 && bestMirrorKey !== 'id') flags.push(`${bestMode}高重合(${Math.round(bestMirror * 100)}%)`);
  else if (rawJaccard >= 0.70) flags.push(`原位高重合(${Math.round(rawJaccard * 100)}%)`);
  if (bestTranslate >= 0.72 && bestTranslate > bestMirror + 0.08) flags.push(`${bestTranslateMode}(${Math.round(bestTranslate * 100)}%)`);
  if (bestRotate >= 0.62 && bestRotate > bestMirror + 0.08) flags.push(`${bestRotateMode}(${Math.round(bestRotate * 100)}%)`);
  if (turnSeqSim >= 0.75 && bestMirror < 0.75) flags.push(`小幅变体(拐点${Math.round(turnSeqSim * 100)}%)`);
  if (structSim != null && structSim >= 0.85) flags.push(`攻防结构近同(距${sigDist})`);
  if (sameFamily) flags.push(`同族(${a.route.family})`);

  return {
    geomSim: Number(geomSim.toFixed(3)),
    overallSim: Number(overallSim.toFixed(3)),
    rawJaccard: Number(rawJaccard.toFixed(3)),
    bestMirrorJaccard: Number(bestMirror.toFixed(3)),
    bestMode,
    bestMirrorKey,
    bestRotateJaccard: Number(bestRotate.toFixed(3)),
    bestRotateMode,
    bestTranslateJaccard: Number(bestTranslate.toFixed(3)),
    bestTranslateMode,
    turnSeqSim: Number(turnSeqSim.toFixed(3)),
    ioSim: Number(ioSim.toFixed(3)),
    sigDist,
    structSim: structSim != null ? Number(structSim.toFixed(3)) : null,
    sameFamily,
    sameRegion,
    sameMech,
    flags
  };
}

/**
 * Landscape / Scenery Repetition Auditor:
 * Compares primary buildings/hero landmarks, scene clusters, solid footprints, fields/ground props, and composition!
 */
const FIELD_ASSET_RE = /furrow|field|wheat|pumpkin|crop|garden|meadow|flower|pond|reed|water|moss|farm|carrot|orchard|soil|bed/i;

function extractLandscapeSignature(c) {
  const s = c?.scene || {};
  const objs = s.objects || [];
  const heroes = new Set();
  const allAssets = new Set();
  const fieldAssets = new Set();

  for (const o of objs) {
    const aid = String(o.asset_id || '');
    if (!aid) continue;
    allAssets.add(aid);
    const fpLen = (o.footprint_cells || []).length;
    if (fpLen >= 4 || /hero_|hut|house|lodge|barn|gate|basin|mill|wain|archive|tower/i.test(aid)) {
      heroes.add(aid);
    }
    if (FIELD_ASSET_RE.test(aid) || o.kind === 'ground') {
      fieldAssets.add(aid);
    }
  }
  for (const row of s.low || []) {
    if (row?.[0]) {
      allAssets.add(String(row[0]));
      if (FIELD_ASSET_RE.test(String(row[0]))) fieldAssets.add(String(row[0]));
    }
  }

  // Cluster role multiset + solid quadrant distribution (NW, NE, SW, SE, Center)
  const clusterRoles = new Set();
  for (const g of s.groups || []) {
    for (const rl of g.roles || []) clusterRoles.add(String(rl));
  }
  const solid = s.solid || [];
  const solidSet = new Set(solid);
  const quad = [0, 0, 0, 0, 0];
  let cx = 0, cy = 0;
  for (const k of solid) {
    const [x, y] = xyOf(k);
    cx += x; cy += y;
    if (x >= 5 && x <= 9 && y >= 2 && y <= 5) quad[4]++;
    else if (x < 7 && y < 4) quad[0]++;
    else if (x >= 7 && y < 4) quad[1]++;
    else if (x < 7 && y >= 4) quad[2]++;
    else quad[3]++;
  }
  const n = Math.max(1, solid.length);
  return {
    region: c?.brief?.region || '',
    heroes,
    allAssets,
    fieldAssets,
    clusterRoles,
    clusterCount: (s.groups || []).length,
    solidSet,
    solidCount: solid.length,
    quad,
    centroid: [cx / n, cy / n]
  };
}

function cosineVec(a, b) {
  let dot = 0, ma = 0, mb = 0;
  for (let i = 0; i < a.length; i++) { dot += a[i] * b[i]; ma += a[i] * a[i]; mb += b[i] * b[i]; }
  return ma > 0 && mb > 0 ? dot / (Math.sqrt(ma) * Math.sqrt(mb)) : 0;
}

function computeLandscapeSimilarity(a, b) {
  if (!a || !b) return null;
  const la = extractLandscapeSignature(a);
  const lb = extractLandscapeSignature(b);

  const heroJaccard = jaccardSets(la.heroes, lb.heroes);
  const assetJaccard = jaccardSets(la.allAssets, lb.allAssets);
  const fieldSim = jaccardSets(la.fieldAssets, lb.fieldAssets);
  const roleSim = jaccardSets(la.clusterRoles, lb.clusterRoles);
  const solidOverlap = jaccardSets(la.solidSet, lb.solidSet);
  const quadrantSim = cosineVec(la.quad, lb.quad);
  const centroidDist = Math.hypot(la.centroid[0] - lb.centroid[0], la.centroid[1] - lb.centroid[1]);
  const centroidSim = Math.max(0, 1 - centroidDist / 10);
  const countRatio = Math.max(la.solidCount, lb.solidCount) > 0
    ? Math.min(la.solidCount, lb.solidCount) / Math.max(la.solidCount, lb.solidCount)
    : 1;
  const compSim = quadrantSim * 0.50 + centroidSim * 0.25 + countRatio * 0.25;

  const sharedHeroes = [...la.heroes].filter(h => lb.heroes.has(h));
  const sameRegion = Boolean(la.region && la.region === lb.region);
  const overall = Math.min(1, heroJaccard * 0.30 + assetJaccard * 0.24 + compSim * 0.22 + solidOverlap * 0.14 + fieldSim * 0.10);

  const flags = [];
  if (sameRegion && sharedHeroes.length >= 2) flags.push(`同区主建筑重复(${sharedHeroes.length}项)`);
  if (solidOverlap >= 0.45) flags.push(`实体占格重合${Math.round(solidOverlap * 100)}%`);
  if (quadrantSim >= 0.90 && sameRegion) flags.push(`构图重心雷同(${Math.round(quadrantSim * 100)}%)`);
  if (fieldSim >= 0.65 && la.fieldAssets.size > 0) flags.push(`田地/底饰雷同(${Math.round(fieldSim * 100)}%)`);

  return {
    overall: Number(overall.toFixed(3)),
    heroJaccard: Number(heroJaccard.toFixed(3)),
    assetJaccard: Number(assetJaccard.toFixed(3)),
    fieldSim: Number(fieldSim.toFixed(3)),
    roleSim: Number(roleSim.toFixed(3)),
    solidOverlap: Number(solidOverlap.toFixed(3)),
    quadrantSim: Number(quadrantSim.toFixed(3)),
    compSim: Number(compSim.toFixed(3)),
    sharedHeroes,
    sameRegion,
    flags
  };
}

function getAllBatchRows() {
  const rows = [];
  const seen = new Set();
  for (const qid of sortQids([...st.batchPool.keys()])) {
    const set = st.batchPool.get(qid);
    for (const row of set?.top || []) {
      const k = row.data?.id || row.key;
      if (seen.has(k)) continue;
      seen.add(k);
      rows.push({ qid, row, data: row.data, set });
    }
  }
  for (const row of st.set?.top || []) {
    const k = row.data?.id || row.key;
    if (seen.has(k)) continue;
    seen.add(k);
    rows.push({ qid: row.data?.qid || st.set.brief?.id || '当前', row, data: row.data, set: st.set });
  }
  return rows;
}

function populateFamilyFilter() {
  const sel = $('fltFamily');
  if (!sel) return;
  const prev = sel.value;
  const fams = new Map();
  for (const item of getAllBatchRows()) {
    const f = item.data?.route?.family;
    if (f) fams.set(String(f), item.data.route.family_label || String(f));
  }
  const entries = [['', '全部图案族'], ...[...fams.entries()].sort((a, b) => a[0].localeCompare(b[0])).map(([k, l]) => [k, `${k} · ${l}`])];
  opts('fltFamily', entries);
  if (entries.some(([k]) => k === prev)) sel.value = prev;

  // Also refresh Wall QID filter if present
  const qSel = $('wallFltQid');
  if (qSel) {
    const qPrev = qSel.value;
    const qids = sortQids([...new Set(getAllBatchRows().map(x => x.qid))]);
    opts('wallFltQid', [['', '全部地图组'], ...qids.map(q => [q, q])]);
    if (qids.includes(qPrev)) qSel.value = qPrev;
  }
}

async function loadAllFrozenGroups() {
  const qids = st.availableQids.filter(q => st.sessionFrozen?.[q]);
  if (!qids.length) {
    status('后端未发现可批量载入的已冻结关卡组。', true);
    return 0;
  }
  let loaded = 0;
  for (const q of qids) {
    status(`正在批量载入全库 (${loaded + 1}/${qids.length})：${q}…`);
    const fixed = await api('frozen', { qid: q });
    st.batchPool.set(q, fixed);
    for (const row of fixed.top || []) {
      st.snapshots.set(row.key, row.data);
      registerRowMeta(row);
    }
    loaded++;
  }
  st.batchLoaded = true;
  populateFamilyFilter();
  const totalCards = getAllBatchRows().length;
  status(`已载入全部 ${loaded} 组冻结地图（共 ${totalCards} 张真实候选），支持全库缩略图墙、相似度审核与 300 关规划。`);
  if (st.viewMode === 'synthesis') renderSynthesisBoard();
  if (st.viewMode === 'compare') buildCompareBoard();
  if (st.viewMode === 'wall' && typeof renderThumbnailWall === 'function') renderThumbnailWall();
  if (st.viewMode === 'planner' && typeof syncRealMapsIntoPlanner === 'function') syncRealMapsIntoPlanner();
  return totalCards;
}

function getPreviousGroupCandidate(c) {
  if (!c) return null;
  const qids = sortQids([...st.batchPool.keys()]);
  const curQ = c.qid || c.brief?.id;
  const qi = qids.indexOf(curQ);
  if (qi <= 0) return null;
  const prevSet = st.batchPool.get(qids[qi - 1]);
  if (!prevSet?.top?.length) return null;
  const rec = prevSet.top.find(r => r.data?.id === prevSet.recommended) || prevSet.top[0];
  return rec ? { qid: qids[qi - 1], row: rec, data: rec.data } : null;
}

function findMostSimilarCandidate(c) {
  if (!c) return null;
  const curQ = c.qid || c.brief?.id;
  const curId = c.id || noteKey(c);
  const pool = getAllBatchRows().filter(x => (x.data.id || noteKey(x.data)) !== curId && (x.qid !== curQ || st.batchPool.size <= 1));
  let best = null;
  for (const item of pool) {
    const sim = computeRouteSimilarity(c, item.data);
    if (!sim) continue;
    if (!best || sim.overallSim > best.sim.overallSim) best = { ...item, sim };
  }
  return best;
}

function openCrossCompare(leftData, rightData, title) {
  if (!leftData || !rightData) return;
  st.compareModeKind = 'custom';
  st.compareCustomPair = { left: leftData, right: rightData, title };
  setViewMode('compare');
}

async function jumpToBatchCandidate(qid, candId) {
  const set = st.batchPool.get(qid);
  if (set) {
    const idxInTop = (set.top || []).findIndex(r => r.data?.id === candId);
    if ($('qid')) $('qid').value = qid;
    renderSet(set);
    if (idxInTop >= 0) chooseTop(idxInTop);
    setViewMode('single');
    status(`已切换至 ${candId}（来自批量缓存 ${qid}）。`);
    return;
  }
  await perform(`正在载入 ${qid}…`, async () => {
    const fixed = await api('frozen', { qid });
    st.batchPool.set(qid, fixed);
    if ($('qid')) $('qid').value = qid;
    renderSet(fixed);
    const idxInTop = (fixed.top || []).findIndex(r => r.data?.id === candId);
    if (idxInTop >= 0) chooseTop(idxInTop);
    setViewMode('single');
  });
}

/**
 * Render the dedicated independent Q03-C vs Q08-C High-Similarity Case Study inside Synthesis Board.
 */
function renderQ03Q08CaseStudy(allRows) {
  const box = $('synthQ03Q08Case');
  if (!box) return;
  box.replaceChildren();
  const q03c = allRows.find(x => x.data?.id === 'Q03-C')?.data;
  const q08c = allRows.find(x => x.data?.id === 'Q08-C')?.data;
  if (!q03c || !q08c) {
    box.append(cl(el('p', '请先点击「批量载入全部已定稿组」加载 Q03-C 与 Q08-C，即可激活已发现的 94% 上下镜像高相似独立案例对照。'), 'tiny-note'));
    return;
  }

  const rSim = computeRouteSimilarity(q03c, q08c);
  const lSim = computeLandscapeSimilarity(q03c, q08c);
  const showOverlay = Boolean($('q03q08OverlayToggle')?.checked);

  // Compute mirrored road overlap sets for visual proof
  const setA = ptsToCellSet(transformCoords(q03c.route.road_cells, 'id'));
  const setBMy = ptsToCellSet(transformCoords(q08c.route.road_cells, 'my'));
  const overlapA = new Set([...setA].filter(k => setBMy.has(k)));
  const setB = ptsToCellSet(transformCoords(q08c.route.road_cells, 'id'));
  const setAMy = ptsToCellSet(transformCoords(q03c.route.road_cells, 'my'));
  const overlapB = new Set([...setB].filter(k => setAMy.has(k)));

  const wrap = cl(el('div'), 'case-study-grid');
  const makePane = (data, label, diffSet) => {
    const pane = cl(el('div'), 'case-pane');
    const head = cl(el('div'), 'case-pane-head');
    head.append(
      el('strong', `${data.id} · ${names[data.brief.region]}（${goalNames[data.goal?.special?.kind || data.brief.goal_kind]}）`),
      el('span', `族 ${data.route.family} · 路长 [${data.route.lengths.join('/')}] · 仓格${data.route.home_cell}(${data.route.home_facing})`)
    );
    const cv = el('canvas');
    cv.width = 560;
    cv.height = 315;
    drawMap(cv, data, {
      mini: false,
      layers: { realScene: true, arrows: true, mouths: true, special: true, treasures: true },
      hideSel: true,
      ignoreSkin: true,
      diffCells: showOverlay ? diffSet : null,
      diffColor: 'rgba(220, 56, 40, 0.30)',
      diffStroke: '#c92519'
    });
    pane.append(head, cv);
    return pane;
  };

  wrap.append(
    makePane(q03c, 'Q03-C', overlapA),
    makePane(q08c, 'Q08-C', overlapB)
  );

  const metrics = cl(el('div'), 'case-metrics');
  [
    ['镜像重合度（主风险）', `${Math.round(rSim.bestMirrorJaccard * 100)}%（${rSim.bestMode} · 47/50路格重合）`, true],
    ['平移 / 旋转 / 拐点', `平移 ${Math.round(rSim.bestTranslateJaccard * 100)}% · 旋转 ${Math.round(rSim.bestRotateJaccard * 100)}% · 拐点 ${Math.round(rSim.turnSeqSim * 100)}%`, false],
    ['攻防结构相似度', `${rSim.structSim != null ? Math.round(rSim.structSim * 100) + '%' : '—'}（战术距 ${rSim.sigDist ?? '—'} · 免费44 vs 43）`, true],
    ['入口与仓向拓扑', `同为3口 · Q03-C东仓(66) vs Q08-C西仓(68) · 拓扑相似 ${Math.round(rSim.ioSim * 100)}%`, false],
    ['景观与机制差异', `跨区换景（古森 vs 幽林，景重复 ${Math.round(lSim.overall * 100)}%）· 多路包围 vs W6首领战`, false],
    ['审图处置建议', '属于「跨关镜像高重合」典型案例：保留独立对照档案，300关排布严禁同区或相近20关内连续出现，建议后续 Q09–Q30 提高跨关镜像去重门槛。', false]
  ].forEach(([k, v, warn]) => {
    const item = cl(el('div'), 'case-kv' + (warn ? ' warn' : ''));
    item.append(el('span', k), el('b', v));
    metrics.append(item);
  });

  const actions = cl(el('div'), 'inline-tools');
  const bCmp = cl(el('button', '同尺寸大图并排精审'), 'primary');
  bCmp.type = 'button';
  bCmp.onclick = () => openCrossCompare(q03c, q08c, '已发现高相似案例独立对照：Q03-C ↔ Q08-C（94% 上下镜像）');
  const bMark = cl(el('button', '双图标注「实际玩法过于相似」'), '');
  bMark.type = 'button';
  bMark.onclick = () => {
    setNote(q03c, { verdict: 'too_similar', reasons: [...new Set([...getNote(q03c).reasons, '路线镜像/雷同'])] });
    setNote(q08c, { verdict: 'too_similar', reasons: [...new Set([...getNote(q08c).reasons, '路线镜像/雷同'])] });
    refreshThumbBadges();
    syncNotesPanel();
    renderSynthesisBoard();
    status('已将 Q03-C 与 Q08-C 标注为「实际玩法过于相似」（独立审核记录，未改动冻结文件）。');
  };
  actions.append(bCmp, bMark);

  box.append(wrap, metrics, actions);
}

function renderSynthesisBoard() {
  const board = $('synthesisBoard');
  if (!board || board.hidden) return;

  const allRows = getAllBatchRows();
  const filteredRows = allRows.filter(x => candidateMatchesFilters(x.data));
  const qidsLoaded = sortQids([...new Set(allRows.map(x => x.qid))]);
  const totalAvailable = Object.keys(st.sessionFrozen || {}).length;

  const metaEl = $('synthMeta');
  if (metaEl) {
    metaEl.textContent = `已载入 ${qidsLoaded.length}/${Math.max(totalAvailable, qidsLoaded.length)} 组（共 ${allRows.length} 张，当前筛选命中 ${filteredRows.length} 张）· 支持 30 组 90 图动态接入；实机战斗未提供时一律标「未验证」。`;
  }

  // 1. Summary KPI strip
  const kpiBox = $('synthKpis');
  if (kpiBox) {
    kpiBox.replaceChildren();
    const withLarge = allRows.filter(x => Object.keys(x.data.goal?.boxes || {}).some(k => footprint(x.data.goal, k).length === 4)).length;
    const realBattleCount = allRows.filter(x => x.data.report?.natural_win != null).length;
    const syncedRuntimeCount = allRows.filter(x => detectBackendRuntimeProjection(x.data).synced).length;
    const annotatedCount = allRows.filter(x => Boolean(getNote(x.data).verdict || getNote(x.data).favorite)).length;
    const specialCount = allRows.filter(x => Boolean(x.data.goal?.special?.kind)).length;
    const perf = getPerfSnapshot();
    const kpis = [
      ['已载入关卡组 / 候选', `${qidsLoaded.length} 组 · ${allRows.length} 张`],
      ['含特殊机制 / 4格大宝', `特殊 ${specialCount} · 大宝 ${withLarge} (${allRows.length ? Math.round(withLarge / allRows.length * 100) : 0}%)`],
      ['后端实战新规投影同步', syncedRuntimeCount > 0 ? `${syncedRuntimeCount}/${allRows.length} 已同步` : `0/${allRows.length} · 后端尚未同步（前端仅规则对照）`],
      ['真实战斗证据状态', realBattleCount > 0 ? `${realBattleCount}/${allRows.length} 有实机字段` : `0/${allRows.length} · 全部未验证(待Godot实测)`],
      ['审核进度 / 图片并发峰值', `已标 ${annotatedCount}/${allRows.length} · 解码并发≤${perf.peakConcurrentImg}/${perf.maxConcurrentLimit}`]
    ];
    for (const [k, v] of kpis) {
      const card = cl(el('div'), 'synth-kpi');
      card.append(el('span', k), el('b', v));
      kpiBox.append(card);
    }
  }

  // 2. Mechanism & Region Distribution Matrix
  const distBox = $('synthDist');
  if (distBox) {
    distBox.replaceChildren();
    const mechCounts = new Map();
    const regCounts = new Map();
    for (const x of allRows) {
      const m = x.data.goal?.special?.kind || x.data.brief?.goal_kind || 'warehouse';
      const r = x.data.brief?.region || 'unknown';
      mechCounts.set(m, (mechCounts.get(m) || 0) + 1);
      regCounts.set(r, (regCounts.get(r) || 0) + 1);
    }
    const row1 = cl(el('div'), 'synth-chip-row');
    row1.append(el('strong', '机制分布：'));
    for (const [k, n] of mechCounts.entries()) row1.append(cl(el('span', `${goalNames[k] || k} ×${n}`), 'pill-mini pill-special'));
    const row2 = cl(el('div'), 'synth-chip-row');
    row2.append(el('strong', '区域分布：'));
    for (const [k, n] of regCounts.entries()) row2.append(cl(el('span', `${names[k] || k} ×${n}`), 'pill-mini'));
    distBox.append(row1, row2);
  }

  // 3. Dedicated Q03-C vs Q08-C Case Study
  renderQ03Q08CaseStudy(allRows);

  // 4. Consecutive Group Tactical Repetition Risk (Q(n) vs Q(n+1))
  const consecBox = $('synthConsecutive');
  if (consecBox) {
    consecBox.replaceChildren();
    if (qidsLoaded.length < 2) {
      consecBox.append(cl(el('p', '点击右上角「批量载入全部已定稿组」后，将自动比对连续关卡（Q01→Q02→…→Q30）的路线、景观与战术重复风险。'), 'tiny-note'));
    } else {
      const tbl = el('table');
      const hd = el('tr');
      ['连续组对照', '区域 / 机制变化', '路线重合(镜像/平移/拐点)', '景观重复', '战术距', '重复风险判断', '操作'].forEach(t => hd.append(el('th', t)));
      tbl.append(hd);
      for (let i = 0; i + 1 < qidsLoaded.length; i++) {
        const qa = qidsLoaded[i], qb = qidsLoaded[i + 1];
        const setA = st.batchPool.get(qa), setB = st.batchPool.get(qb);
        const ca = (setA?.top?.find(r => r.data?.id === setA.recommended) || setA?.top?.[0])?.data;
        const cb = (setB?.top?.find(r => r.data?.id === setB.recommended) || setB?.top?.[0])?.data;
        if (!ca || !cb) continue;
        const sim = computeRouteSimilarity(ca, cb);
        const lsim = computeLandscapeSimilarity(ca, cb);
        const flags = [...sim.flags, ...lsim.flags];
        if (sim.sameRegion) flags.push('同区连出');
        if (sim.sameMech) flags.push('同机制连出');
        const tr = el('tr');
        tr.append(
          el('td', `${ca.id} → ${cb.id}`),
          el('td', `${names[ca.brief?.region] || ca.brief?.region}(${goalNames[ca.goal?.special?.kind || ca.brief?.goal_kind] || '—'}) → ${names[cb.brief?.region] || cb.brief?.region}(${goalNames[cb.goal?.special?.kind || cb.brief?.goal_kind] || '—'})`),
          el('td', `镜${Math.round(sim.bestMirrorJaccard * 100)}%(${sim.bestMode}) / 移${Math.round(sim.bestTranslateJaccard * 100)}% / 拐${Math.round(sim.turnSeqSim * 100)}%`),
          el('td', `${Math.round(lsim.overall * 100)}%`),
          el('td', sim.sigDist != null ? String(sim.sigDist) : '未测'),
          el('td', flags.length ? '⚠ ' + flags.slice(0, 3).join(' · ') : '差异良好')
        );
        const tdAct = el('td');
        const btn = cl(el('button', '同屏对比'), 'cell-link');
        btn.type = 'button';
        btn.onclick = () => openCrossCompare(ca, cb, `连续组对照：${ca.id} vs ${cb.id}`);
        tdAct.append(btn);
        tr.append(tdAct);
        tbl.append(tr);
      }
      consecBox.append(tbl);
    }
  }

  // 5. Global Route Similarity Audit (Mirror, Rotation, Translation, Turn-Variant, IO & Attack/Defense Structure)
  const simBox = $('synthSimilarPairs');
  if (simBox) {
    simBox.replaceChildren();
    const pairs = [];
    for (let i = 0; i < allRows.length; i++) {
      for (let j = i + 1; j < allRows.length; j++) {
        if (allRows[i].qid === allRows[j].qid) continue;
        const sim = computeRouteSimilarity(allRows[i].data, allRows[j].data);
        if (sim && (sim.bestMirrorJaccard >= 0.40 || sim.bestTranslateJaccard >= 0.45 || sim.bestRotateJaccard >= 0.45 || sim.turnSeqSim >= 0.72)) {
          pairs.push({ a: allRows[i].data, b: allRows[j].data, sim });
        }
      }
    }
    pairs.sort((x, y) => y.sim.overallSim - x.sim.overallSim);
    if (!pairs.length) {
      simBox.append(cl(el('p', allRows.length <= 3 ? '载入多组后将自动检测跨组镜像/旋转/平移/变体与攻防同构地图对。' : '跨组未发现高相似路线对。'), 'tiny-note'));
    } else {
      const tbl = el('table');
      const hd = el('tr');
      ['地图对', '镜像/原位', '平移/旋转', '拐点变体', '口仓/攻防', '特征', '操作'].forEach(t => hd.append(el('th', t)));
      tbl.append(hd);
      for (const p of pairs.slice(0, 14)) {
        const tr = el('tr');
        const isQ38 = (p.a.id === 'Q03-C' && p.b.id === 'Q08-C') || (p.a.id === 'Q08-C' && p.b.id === 'Q03-C');
        if (isQ38) tr.className = 'row-highlight-warn';
        tr.append(
          el('td', `${p.a.id}(${p.a.route?.family || '?'}) ↔ ${p.b.id}(${p.b.route?.family || '?'})`),
          el('td', `${Math.round(p.sim.bestMirrorJaccard * 100)}% (${p.sim.bestMode})`),
          el('td', `移${Math.round(p.sim.bestTranslateJaccard * 100)}% / 旋${Math.round(p.sim.bestRotateJaccard * 100)}%`),
          el('td', `${Math.round(p.sim.turnSeqSim * 100)}%`),
          el('td', `口${Math.round(p.sim.ioSim * 100)}% / 构${p.sim.structSim != null ? Math.round(p.sim.structSim * 100) + '%' : '—'}`),
          el('td', p.sim.flags.slice(0, 2).join(' · ') || '中度相近')
        );
        const tdA = el('td');
        const btn = cl(el('button', '对比'), 'cell-link');
        btn.type = 'button';
        btn.onclick = () => openCrossCompare(p.a, p.b, `全局路线相似对照：${p.a.id} vs ${p.b.id}`);
        tdA.append(btn);
        tr.append(tdA);
        tbl.append(tr);
      }
      simBox.append(tbl);
    }
  }

  // 6. Landscape Repetition Audit (Primary Buildings, Clusters, Solid Footprint, Fields & Composition)
  const landBox = $('synthLandscapeAudit');
  if (landBox) {
    landBox.replaceChildren();
    const lPairs = [];
    const heroFreq = new Map();
    for (const x of allRows) {
      const ls = extractLandscapeSignature(x.data);
      for (const h of ls.heroes) {
        const key = `${names[ls.region] || ls.region} · ${h}`;
        heroFreq.set(key, (heroFreq.get(key) || 0) + 1);
      }
    }
    for (let i = 0; i < allRows.length; i++) {
      for (let j = i + 1; j < allRows.length; j++) {
        const lsim = computeLandscapeSimilarity(allRows[i].data, allRows[j].data);
        if (lsim && (lsim.overall >= 0.42 || (lsim.sameRegion && lsim.sharedHeroes.length >= 2))) {
          lPairs.push({ a: allRows[i].data, b: allRows[j].data, lsim });
        }
      }
    }
    lPairs.sort((x, y) => y.lsim.overall - x.lsim.overall);

    const topHeroes = [...heroFreq.entries()].sort((a, b) => b[1] - a[1]).slice(0, 10);
    if (topHeroes.length) {
      const strip = cl(el('div'), 'synth-chip-row');
      strip.style.marginBottom = '6px';
      strip.append(el('strong', '高频主建筑/主景：'));
      for (const [k, n] of topHeroes) {
        strip.append(cl(el('span', `${k} ×${n}`), 'pill-mini' + (n >= 4 ? ' pill-warn' : '')));
      }
      landBox.append(strip);
    }

    if (!lPairs.length) {
      landBox.append(cl(el('p', '当前已载入地图未发现显著景观重复对（建议载入全库后检查同区主景与构图复用）。'), 'tiny-note'));
    } else {
      const tbl = el('table');
      const hd = el('tr');
      ['地图对', '同区/跨区', '主景/建筑', '实体占格', '田地/底饰', '构图重心', '景观重复', '操作'].forEach(t => hd.append(el('th', t)));
      tbl.append(hd);
      for (const p of lPairs.slice(0, 12)) {
        const tr = el('tr');
        tr.append(
          el('td', `${p.a.id} ↔ ${p.b.id}`),
          el('td', p.lsim.sameRegion ? `同区(${names[p.a.brief.region]})` : `${names[p.a.brief.region]}/${names[p.b.brief.region]}`),
          el('td', `${Math.round(p.lsim.heroJaccard * 100)}% (${p.lsim.sharedHeroes.length}同)`),
          el('td', `${Math.round(p.lsim.solidOverlap * 100)}%`),
          el('td', `${Math.round(p.lsim.fieldSim * 100)}%`),
          el('td', `${Math.round(p.lsim.quadrantSim * 100)}%`),
          el('td', `${Math.round(p.lsim.overall * 100)}% ${p.lsim.flags[0] ? '· ' + p.lsim.flags[0] : ''}`)
        );
        const tdA = el('td');
        const btn = cl(el('button', '对比'), 'cell-link');
        btn.type = 'button';
        btn.onclick = () => openCrossCompare(p.a, p.b, `景观重复对照：${p.a.id} vs ${p.b.id}`);
        tdA.append(btn);
        tr.append(tdA);
        tbl.append(tr);
      }
      landBox.append(tbl);
    }
  }

  // 7. Full Filterable Candidate Synthesis Table (30+ groups / 90+ rows ready)
  const tblWrap = $('synthTableWrap');
  if (tblWrap) {
    tblWrap.replaceChildren();
    if (!filteredRows.length) {
      tblWrap.append(cl(el('p', '当前筛选条件未命中任何候选，请放宽上方筛选器。'), 'noitem'));
      return;
    }
    const tbl = el('table');
    const hd = el('tr');
    ['候选', '区域 / 机制', '族 / 入口与合流', '路长', '免费 / 破箱 / 4格大宝', '缩10%射程影响 / 防区', '实机战斗证据', '等级 / 审核结论', '操作'].forEach(t => hd.append(el('th', t)));
    tbl.append(hd);

    for (const item of filteredRows) {
      const c = item.data;
      const m = computeQualityMetrics(c);
      const rc = buildRuntimeRuleComparison(c);
      const mech = c.goal?.special?.kind || c.brief?.goal_kind || 'warehouse';
      const note = getNote(c);
      const tr = el('tr');

      const tdId = el('td');
      tdId.append(el('strong', (note.favorite ? '♥ ' : '') + (c.id || c.qid)));
      if (item.set?.recommended === c.id) {
        const rec = cl(el('span', '推荐'), 'pill-mini pill-rec');
        rec.style.marginLeft = '4px';
        tdId.append(rec);
      }
      if (m.category === 'fun' || m.category === 'curio') {
        const tag = cl(el('span', m.category === 'fun' ? '趣味' : '奇物'), 'pill-mini pill-large');
        tag.style.marginLeft = '4px';
        tdId.append(tag);
      }

      const largeTxt = m.largeBoxes.length ? m.largeBoxes.map(k => boxKindNames[k]).join(',') : '全小件';
      const coverTxt = m.fireCover != null ? `原主覆 ${Math.round(m.fireCover * 100)}%` : '覆盖未测';
      const shrinkTxt = rc?.avgLostPct != null ? `缩10%减覆-${rc.avgLostPct}%` : '—';
      const battleTxt = m.naturalWin == null ? '未验证（待Godot实测）' : String(m.naturalWin);

      tr.append(
        tdId,
        el('td', `${names[c.brief?.region] || c.brief?.region} · ${goalNames[mech] || mech}`),
        el('td', `${c.route?.family || '—'} · ${m.mouthCount}口 / ${m.junctionCount}合流`),
        el('td', m.lengths.join('/') + '步'),
        el('td', `${m.freeCells}格 (+${m.boxUnlockCells}) · ${largeTxt}`),
        el('td', `${coverTxt} · ${shrinkTxt} · 优${m.advantages.length}`),
        el('td', battleTxt)
      );

      // Inline Tier + Verdict selector
      const tdV = el('td');
      const tSel = el('select');
      tSel.className = 'mini-select';
      tSel.style.marginRight = '4px';
      CANDIDATE_TIERS.forEach(t => { const o = el('option', t.id || '级'); o.value = t.id; tSel.append(o); });
      tSel.value = note.tier || '';
      tSel.onchange = () => { setNote(c, { tier: tSel.value }); refreshThumbBadges(); syncNotesPanel(); };

      const vSel = el('select');
      vSel.className = 'mini-select';
      vSel.setAttribute('aria-label', `${c.id} 审核结论`);
      [['', '未标注'], ...VERDICT_DEFS.map(v => [v.id, v.label])].forEach(([valId, lbl]) => {
        const opt = el('option', lbl);
        opt.value = valId;
        vSel.append(opt);
      });
      vSel.value = note.verdict || '';
      vSel.onchange = () => {
        setNote(c, { verdict: vSel.value });
        refreshThumbBadges();
        syncNotesPanel();
      };
      tdV.append(tSel, vSel);
      tr.append(tdV);

      const tdAct = el('td');
      const bOpen = cl(el('button', '精审'), 'cell-link');
      bOpen.type = 'button';
      bOpen.onclick = () => jumpToBatchCandidate(item.qid, c.id);
      const bSim = cl(el('button', '比相似'), 'cell-link');
      bSim.type = 'button';
      bSim.onclick = () => {
        const sim = findMostSimilarCandidate(c);
        if (!sim) { status('请先载入多个关卡组后再比较跨组相似地图。', true); return; }
        openCrossCompare(c, sim.data, `最相似对照：${c.id} vs ${sim.data.id}（路线重合 ${Math.round(sim.sim.bestMirrorJaccard * 100)}% ${sim.sim.bestMode}）`);
      };
      tdAct.append(bOpen, bSim);
      tr.append(tdAct);
      tbl.append(tr);
    }
    tblWrap.append(tbl);
  }
}


/* ===== MODULE: 05c_wall_and_audits.js ===== */
/* 90-Map Lazy Thumbnail Wall + Blind Fun/Curio Mode + A/B/C Gameplay-Impact Diff + Guard Seat Quality & Runtime Diff Inspector */

let wallObserver = null;
let wallRenderQueue = [];
let wallRafId = 0;

function stopWallRenderer() {
  if (wallObserver) { wallObserver.disconnect(); wallObserver = null; }
  wallRenderQueue = [];
  if (wallRafId) { cancelAnimationFrame(wallRafId); wallRafId = 0; }
}

/**
 * Chunked rAF thumbnail renderer: spends <= 8ms per frame so 24-90 thumbnails never freeze the browser!
 */
function pumpWallRenderQueue() {
  if (wallRafId) return;
  wallRafId = requestAnimationFrame(() => {
    wallRafId = 0;
    const t0 = performance.now();
    let count = 0;
    while (wallRenderQueue.length > 0 && (performance.now() - t0 < 8 || count === 0)) {
      const task = wallRenderQueue.shift();
      if (!task || task.cv.dataset.rendered === task.token) continue;
      if (task.kind === 'real') {
        drawMap(task.cv, task.data, {
          mini: true,
          blindMode: st.wallBlindMode,
          roadOnly: st.wallRoadOnly
        });
      } else {
        drawCatalogRoadPreview(task.cv, task.data, {
          blindMode: st.wallBlindMode,
          region: task.data.suitable_regions?.[0] || 'spring',
          sourceBadge: st.wallBlindMode ? '' : (task.data.tier === 'curio' ? '奇物库' : '趣味库')
        });
      }
      task.cv.dataset.rendered = task.token;
      st.perf.renderedThumbs++;
      count++;
    }
    st.perf.wallRenderMs = Number((st.perf.wallRenderMs + (performance.now() - t0)).toFixed(2));
    st.perf.deferredThumbs = wallRenderQueue.length;
    updateWallPerfBadge();
    if (wallRenderQueue.length > 0) pumpWallRenderQueue();
  });
}

function updateWallPerfBadge() {
  const b = $('wallPerfBadge');
  if (!b) return;
  const p = getPerfSnapshot();
  b.textContent = `性能监控：已绘 ${p.renderedThumbs} · 队列 ${p.deferredThumbs} · 图片并发峰值 ${p.peakConcurrentImg}/${p.maxConcurrentLimit} · 墙累计 ${p.wallRenderMs}ms`;
}

function getWallEntries() {
  const entries = [];
  const batchRows = getAllBatchRows();
  const fReg = $('fltRegion')?.value || '';
  const fMech = $('fltMech')?.value || '';
  const fQid = $('wallFltQid')?.value || '';
  const fRec = $('wallFltRec')?.value || '';
  const fTier = $('wallFltTier')?.value || '';
  const fKind = $('wallFltKind')?.value || '';
  const fVerd = $('fltVerdict')?.value || '';

  for (const item of batchRows) {
    const c = item.data;
    const note = getNote(c);
    const isRec = item.set?.recommended === c.id;
    const cat = classifyMapCategory(c);

    if (fReg && c.brief?.region !== fReg) continue;
    const mech = c.goal?.special?.kind || c.brief?.goal_kind || 'warehouse';
    if (fMech && mech !== fMech) continue;
    if (fQid && item.qid !== fQid) continue;
    if (fRec === 'rec' && !isRec) continue;
    if (fRec === 'non-rec' && isRec) continue;
    if (fRec === 'fav' && !note.favorite) continue;
    if (fTier && note.tier !== fTier) continue;
    if (fKind && cat !== fKind) continue;
    if (fVerd === 'none' && note.verdict !== '') continue;
    if (fVerd && fVerd !== 'none' && note.verdict !== fVerd) continue;
    if (!candidateMatchesFilters(c)) continue;

    entries.push({
      kind: 'real',
      uid: c.id || item.row.key,
      qid: item.qid,
      isRec,
      cat,
      data: c
    });
  }

  // Optionally include the 60 read-only fun/curio road prototypes for Blind Recognition Review!
  const includeCat = Boolean($('wallIncludeCatalog')?.checked);
  if (includeCat && typeof M45_DESIGN_CATALOGS !== 'undefined' && Array.isArray(M45_DESIGN_CATALOGS.roads)) {
    for (const r of M45_DESIGN_CATALOGS.roads) {
      const cat = r.tier === 'curio' ? 'curio' : 'fun';
      if (fQid) continue; // QID filter targets real Q groups
      if (fRec === 'rec' && !r.top20_rank) continue;
      if (fMech) continue;
      if (fReg && !(r.suitable_regions || []).includes(fReg)) continue;
      if (fKind && fKind !== cat) continue;
      const note = getNote(r.id);
      if (fRec === 'fav' && !note.favorite) continue;
      if (fTier && note.tier !== fTier) continue;
      if (fVerd === 'none' && note.verdict !== '') continue;
      if (fVerd && fVerd !== 'none' && note.verdict !== fVerd) continue;

      entries.push({
        kind: 'catalog',
        uid: r.id,
        qid: '设计库',
        isRec: Boolean(r.top20_rank),
        cat,
        data: r
      });
    }
  }
  return entries;
}

function renderThumbnailWall() {
  const board = $('wallBoard');
  const grid = $('wallGrid');
  if (!board || board.hidden || !grid) return;

  stopWallRenderer();
  st.perf.wallRenderMs = 0;
  st.perf.renderedThumbs = 0;
  st.perf.deferredThumbs = 0;

  st.wallBlindMode = Boolean($('wallBlindToggle')?.checked);
  st.wallRoadOnly = Boolean($('wallRoadOnlyToggle')?.checked);
  const entries = getWallEntries();

  const meta = $('wallMeta');
  if (meta) {
    const realN = entries.filter(e => e.kind === 'real').length;
    const catN = entries.filter(e => e.kind === 'catalog').length;
    meta.textContent = st.wallBlindMode
      ? `盲看模式开启（已隐藏全部名称、编号、图案族与提示）· 共 ${entries.length} 张（真实冻结 ${realN} + 趣味/奇物参考库 ${catN}）· 请仅凭缩略图判断图案清晰度`
      : `当前展示 ${entries.length} 张（真实冻结候选 ${realN} 张 · 趣味/奇物只读设计库 ${catN} 张）· 支持懒加载分帧渲染与快速收藏/评级/淘汰`;
  }

  grid.replaceChildren();
  grid.classList.toggle('blind-active', st.wallBlindMode);

  if (!entries.length) {
    grid.append(cl(el('p', '当前筛选条件未命中任何候选。可点击「批量载入全库」或放宽筛选器。'), 'noitem'));
    updateWallPerfBadge();
    return;
  }

  const renderToken = `${Date.now()}-${st.wallBlindMode ? 1 : 0}-${st.wallRoadOnly ? 1 : 0}`;
  const cardsToObserve = [];

  entries.forEach((entry, index) => {
    const card = cl(el('div'), 'wall-card' + (entry.kind === 'catalog' ? ' is-catalog' : ''));
    const cv = el('canvas');
    cv.width = 320;
    cv.height = 180;
    cv.dataset.wallUid = entry.uid;

    const noteObj = entry.kind === 'real' ? getNote(entry.data) : getNote(entry.uid);
    const vInfo = verdictInfo(noteObj.verdict);

    if (st.wallBlindMode) {
      // STRICTLY NAMELESS BLIND CARD!
      const blindHead = cl(el('div'), 'wall-card-head');
      const codeLbl = el('strong', `盲测样本 #${String(index + 1).padStart(2, '0')}`);
      const revBtn = cl(el('button', '揭晓名称'), 'cell-link');
      revBtn.type = 'button';
      revBtn.onclick = () => {
        const realName = entry.kind === 'real'
          ? `${entry.data.id} · ${entry.data.route?.family_label || entry.data.route?.family}（${names[entry.data.brief.region]}）`
          : `[设计库] ${entry.data.id} · ${entry.data.name}${entry.data.top20_rank ? ` (Top${entry.data.top20_rank})` : ''}`;
        codeLbl.textContent = realName;
        revBtn.disabled = true;
      };
      blindHead.append(codeLbl, revBtn);

      const rateRow = cl(el('div'), 'blind-rate-row');
      for (const [rid, rlbl] of [['clear', '✓ 一眼认出'], ['fuzzy', '△ 勉强'], ['unclear', '✕ 认不出']]) {
        const rb = cl(el('button', rlbl), 'sp-btn' + (noteObj.blindRating === rid ? ' on' : ''));
        rb.type = 'button';
        rb.onclick = () => {
          const next = noteObj.blindRating === rid ? '' : rid;
          setNote(entry.kind === 'real' ? entry.data : entry.uid, {
            blindRating: next,
            id: entry.uid,
            qid: entry.qid,
            region: entry.kind === 'real' ? entry.data.brief?.region : (entry.data.suitable_regions?.[0] || '')
          });
          renderThumbnailWall();
        };
        rateRow.append(rb);
      }
      card.append(blindHead, cv, rateRow);
    } else {
      const head = cl(el('div'), 'wall-card-head');
      const titleText = entry.kind === 'real'
        ? `${noteObj.favorite ? '♥ ' : ''}${entry.data.id}`
        : `${noteObj.favorite ? '♥ ' : ''}${entry.data.id} · ${entry.data.name}`;
      head.append(el('strong', titleText));
      const pills = cl(el('div'), 'thumb-tags');
      if (entry.kind === 'catalog') {
        pills.append(cl(el('span', entry.cat === 'curio' ? '奇物库(只读)' : '趣味库(只读)'), 'pill-mini pill-large'));
        if (entry.data.top20_rank) pills.append(cl(el('span', `盲测Top${entry.data.top20_rank}`), 'pill-mini pill-rec'));
      } else {
        if (entry.isRec) pills.append(cl(el('span', '推荐'), 'pill-mini pill-rec'));
        const mk = entry.data.goal?.special?.kind || entry.data.brief?.goal_kind;
        if (mk && mk !== 'warehouse') pills.append(cl(el('span', goalNames[mk] || mk), 'pill-mini pill-special'));
        if (entry.cat === 'fun' || entry.cat === 'curio') pills.append(cl(el('span', entry.cat === 'fun' ? '趣味' : '奇物'), 'pill-mini pill-large'));
      }
      if (noteObj.tier) pills.append(cl(el('span', noteObj.tier + '级'), 'pill-mini pill-keep'));
      if (noteObj.verdict) pills.append(cl(el('span', vInfo.short || vInfo.label), 'pill-mini pill-' + vInfo.tone));
      head.append(pills);

      const sub = cl(el('div'), 'wall-card-sub');
      if (entry.kind === 'real') {
        const c = entry.data;
        sub.textContent = `${names[c.brief.region]} · 族${c.route.family}(${c.route.family_label || ''}) · ${(c.route.mouths || []).length}口 · ${(c.route.lengths || []).join('/')}步 · 空${(c.scene.free_cells || []).length}格`;
      } else {
        const r = entry.data;
        sub.textContent = `原型 ${r.prototype_id} · ${(r.entrances || []).length}口 · ${(r.metrics?.lengths || []).join('/')}步 · 权${r.repetition_weight} · 非Godot实测`;
      }

      const foot = cl(el('div'), 'wall-card-actions');
      const favBtn = cl(el('button', noteObj.favorite ? '♥已藏' : '♡收藏'), 'vbtn' + (noteObj.favorite ? ' on' : ''));
      favBtn.type = 'button';
      favBtn.dataset.verdict = 'like';
      favBtn.onclick = () => {
        setNote(entry.kind === 'real' ? entry.data : entry.uid, { favorite: !noteObj.favorite, id: entry.uid, qid: entry.qid });
        refreshThumbBadges();
        syncNotesPanel();
        renderThumbnailWall();
      };
      foot.append(favBtn);

      if (entry.kind === 'real') {
        const openBtn = cl(el('button', '精审'), 'cell-link');
        openBtn.type = 'button';
        openBtn.onclick = () => jumpToBatchCandidate(entry.qid, entry.data.id);
        const rejBtn = cl(el('button', noteObj.verdict === 'reject' ? '已淘汰' : '淘汰'), 'vbtn' + (noteObj.verdict === 'reject' ? ' on' : ''));
        rejBtn.type = 'button';
        rejBtn.dataset.verdict = 'reject';
        rejBtn.onclick = () => {
          setNote(entry.data, { verdict: noteObj.verdict === 'reject' ? '' : 'reject' });
          refreshThumbBadges();
          syncNotesPanel();
          renderThumbnailWall();
        };
        foot.append(rejBtn, openBtn);
      } else {
        const planBtn = cl(el('button', '加入300关草案'), 'cell-link');
        planBtn.type = 'button';
        planBtn.onclick = () => {
          if (typeof stageRoadForPlanner === 'function') stageRoadForPlanner(entry.data);
        };
        foot.append(planBtn);
      }

      cv.onclick = () => {
        if (entry.kind === 'real') jumpToBatchCandidate(entry.qid, entry.data.id);
      };
      card.append(head, cv, sub, foot);
    }

    grid.append(card);
    cardsToObserve.push({ card, task: { cv, kind: entry.kind, data: entry.data, token: renderToken } });
  });

  // Use IntersectionObserver for genuine lazy thumbnail rendering (render only viewport + 240px margin)
  if (typeof IntersectionObserver !== 'undefined') {
    const taskByEl = new WeakMap();
    wallObserver = new IntersectionObserver(obsEntries => {
      for (const oe of obsEntries) {
        if (!oe.isIntersecting) continue;
        const t = taskByEl.get(oe.target);
        if (t && t.cv.dataset.rendered !== t.token) {
          wallRenderQueue.push(t);
          wallObserver.unobserve(oe.target);
        }
      }
      if (wallRenderQueue.length) pumpWallRenderQueue();
    }, { rootMargin: '240px 0px' });

    for (const item of cardsToObserve) {
      taskByEl.set(item.card, item.task);
      wallObserver.observe(item.card);
    }
  } else {
    cardsToObserve.forEach(item => wallRenderQueue.push(item.task));
    pumpWallRenderQueue();
  }
  updateWallPerfBadge();
}

/**
 * Render Gameplay-Impact Diff Matrix inside A/B/C Comparison Board.
 * Focuses strictly on factors that ACTUALLY change player strategy!
 */
function renderCompareGameplayDiffMatrix(entries) {
  const host = $('compareGameplayDiff');
  if (!host) return;
  host.replaceChildren();
  if (!Array.isArray(entries) || entries.length < 2) return;

  const title = cl(el('h3', '真正影响玩法的核心差异对照（自动标红分歧最大项）'), 'cmp-diff-title');
  const tbl = el('table');
  const hd = el('tr');
  hd.append(el('th', '影响玩法维度'));
  for (const e of entries) hd.append(el('th', `${e.data.id} (${e.data.route?.family || ''})`));
  hd.append(el('th', '玩法分歧判断'));
  tbl.append(hd);

  const metrics = entries.map(e => ({
    c: e.data,
    m: computeQualityMetrics(e.data),
    rc: buildRuntimeRuleComparison(e.data),
    ad: adaptSpecial(e.data)
  }));

  const addRow = (label, vals, note, isHighDiff = false) => {
    const tr = el('tr');
    if (isHighDiff) tr.className = 'row-diff-key';
    tr.append(el('td', label));
    vals.forEach(v => tr.append(el('td', String(v))));
    tr.append(el('td', note));
    tbl.append(tr);
  };

  // 1. Mouths & Entry Directions
  const mouthVals = metrics.map(x => `${x.m.mouthCount}口 (${(x.c.route?.mouths || []).map(p => p.entry || p.side || '?').join('/')})`);
  addRow('物理入口与来袭方向', mouthVals, new Set(mouthVals).size > 1 ? '攻防入口方向分化明显' : '入口结构接近', new Set(mouthVals).size > 1);

  // 2. Road Length Spread & Common Tail
  const lenSpreads = metrics.map(x => x.m.lengths.length > 1 ? Math.max(...x.m.lengths) - Math.min(...x.m.lengths) : 0);
  const lenVals = metrics.map((x, i) => `${x.m.lengths.join('/')}步（差${lenSpreads[i]} · 共尾${x.m.commonTail ?? '—'}）`);
  const spreadDelta = Math.max(...lenSpreads) - Math.min(...lenSpreads);
  addRow('路长 / 长短差 / 共尾', lenVals, spreadDelta >= 5 ? '长短线压迫节奏显著不同' : '行军节奏较接近', spreadDelta >= 5);

  // 3. Turns & Repeat Access
  const repVals = metrics.map(x => `弯${x.m.totalTurns} · 复射${x.m.repeatAccess != null ? Math.round(x.m.repeatAccess * 100) + '%' : '—'}`);
  const repNums = metrics.map(x => x.m.repeatAccess || 0);
  const repDiff = Math.max(...repNums) - Math.min(...repNums) >= 0.12;
  addRow('折返拐点与二次接敌', repVals, repDiff ? '回旋复射站位价值差异大' : '复射机会接近', repDiff);

  // 4. Deployable Space + Highland + -10% Range Impact
  const spaceVals = metrics.map(x => `空${x.m.freeCells}格 · 高地格${x.m.highCell ?? '—'} · 缩10%覆损-${x.rc?.avgLostPct ?? '?'}%`);
  const freeDiff = Math.max(...metrics.map(x => x.m.freeCells)) - Math.min(...metrics.map(x => x.m.freeCells)) >= 4;
  addRow('可部署空间 / 高地 / 缩10%影响', spaceVals, freeDiff ? '布阵宽紧度与阵型容量有差' : '基础空间接近', freeDiff);

  // 5. Treasures (4-cell vs 1-cell) & Seals
  const boxVals = metrics.map(x => `${x.m.largeBoxes.length ? '含4格大' + x.m.largeBoxes.map(k => boxKindNames[k]).join(',') : '全单格小宝'} · 破箱+${x.m.boxUnlockCells}格 · 封${x.m.seals.length}格`);
  addRow('大小宝物占格与2粮封地', boxVals, new Set(metrics.map(x => x.m.largeBoxes.length)).size > 1 ? '大件清障收益取舍不同' : '清箱规模相近', new Set(metrics.map(x => x.m.largeBoxes.length)).size > 1);

  // 6. Ranged / Burrow Wave Threat
  const threatVals = metrics.map(x => `总${x.m.threat.total}只（远程${x.m.threat.rangedTotal} / 遁地${x.m.threat.burrowTotal}）`);
  addRow('怪潮远程与遁地压力', threatVals, new Set(threatVals).size > 1 ? '压力来源构成不同' : '同需求同波表底本', false);

  // 7. Mechanism-specific tactical difference
  const spKind = metrics[0]?.ad?.kind || metrics[0]?.c?.brief?.goal_kind;
  if (['counterraid', 'sluice', 'dual', 'escort', 'boss', 'outpost'].includes(spKind)) {
    const spVals = metrics.map(x => {
      if (x.ad?.kind === 'counterraid') return `双窝[${x.ad.nests.map(n => n.cell).join('/')}] · 新规释8格`;
      if (x.ad?.kind === 'sluice') return `专岸${(x.ad.exclusiveBankSeats || []).join('/')} · 共覆${x.ad.maxSharedCoverage != null ? Math.round(x.ad.maxSharedCoverage * 100) + '%' : '—'}`;
      if (x.ad?.kind === 'dual') return `筐距${x.ad.basketDistance ?? '?'}格 · 筐格[${x.ad.baskets.map(b => b.cell).join('/')}]`;
      if (x.ad?.kind === 'escort') {
        const q7 = computeQ07RuntimeDiff(x.c);
        return `7站 · 车路${x.m.lengths[0]}步 · 新规移伏${q7?.shiftedCount ?? '?'}处`;
      }
      if (x.ad?.kind === 'boss') return `首领路${(x.ad.bossLane ?? 0) + 1} · 共尾${x.ad.sharedTailSteps ?? '—'}步 · ${x.ad.tactic || ''}`;
      const op = x.c.goal?.outpost || x.c.route?.outpost;
      return op ? `前哨${Math.round((op.position_ratio || 0) * 100)}% · 近防${(op.guard_feet || []).length}格` : '—';
    });
    addRow(`特殊机制差异（${goalNames[spKind] || spKind}）`, spVals, '比较机制触发点对布阵的迫使度', true);
  }

  // 8. Pairwise route + landscape similarity
  if (entries.length >= 2) {
    const sim01 = computeRouteSimilarity(entries[0].data, entries[1].data);
    const lsim01 = computeLandscapeSimilarity(entries[0].data, entries[1].data);
    const pairSummary = entries.length === 3
      ? (() => {
        const s02 = computeRouteSimilarity(entries[0].data, entries[2].data);
        const s12 = computeRouteSimilarity(entries[1].data, entries[2].data);
        return `A↔B 路${Math.round(sim01.bestMirrorJaccard * 100)}%/景${Math.round(lsim01.overall * 100)}% · A↔C 路${Math.round(s02.bestMirrorJaccard * 100)}% · B↔C 路${Math.round(s12.bestMirrorJaccard * 100)}%`;
      })()
      : `路线重合 ${Math.round(sim01.bestMirrorJaccard * 100)}%（${sim01.bestMode}）· 景观重复 ${Math.round(lsim01.overall * 100)}% · 攻防距 ${sim01.sigDist ?? '—'}`;
    addRow('两两路线与景观相似度', entries.map((_, i) => i === 0 ? pairSummary : '—'), sim01.bestMirrorJaccard >= 0.65 ? '⚠ 存在高重合风险' : '三优/双图区分度良好', sim01.bestMirrorJaccard >= 0.65);
  }

  host.append(title, tbl);
}

/**
 * Render Runtime Rules Sync Status, 8-Guardian Range (-10% + Highland) Comparison,
 * Seat Coverage Delta, and Q04/Q07 Concrete Diff Cards in the Right Inspector Rail!
 */
function renderRuntimeAndSeatInspector(c) {
  const host = $('runtimeRuleBox');
  if (!host) return;
  host.replaceChildren();
  if (!c) return;

  const rc = buildRuntimeRuleComparison(c);
  const proj = rc.projection;
  const tv4 = proj.trialV4?.trial_v4 || null;
  const receipts = proj.receipts || null;

  // 1. Explicit Sync Status Banner (NEVER hide unsynced status!)
  const ban = cl(el('div'), 'runtime-sync-banner ' + (proj.synced ? 'is-synced' : 'is-unsynced'));
  ban.append(
    el('strong', proj.synced ? `✓ 已同步后端实战有效数据（${proj.schema}）` : '⚠ 后端实战投影尚未同步（仅规则对照，非Godot实测）'),
    el('div', proj.synced
      ? `来自后端实时投影（effective_id ${(proj.effectiveId || '').slice(0, 10)}），严格区分原100% / 交接90% / 新规60%；${proj.scope}，仍不等同于真人试玩通过。`
      : `当前候选未包含后端有效字段：${proj.missingFields.join('、')}。下方数值为源码规则对照，不得冒充实战通过。`)
  );
  host.append(ban);
  if (proj.trialV5) { renderV5Ledger(host, proj); return; }

  // 1B. REAL Battle, P95 Performance & Scenery Cluster Receipts Card (ZERO fabricated numbers!)
  if (receipts) {
    const recBox = cl(el('div'), 'rule-diff-card');
    recBox.append(el('strong', '实测战斗、性能与景群来源回执（严格按候选/规则/波表指纹匹配）'));

    // Battle v4
    if (receipts.battle_v4 && receipts.battle_v4.length) {
      for (const b of receipts.battle_v4) {
        const polText = (b.policies || []).map(p => `${p.profile}:${p.phase === 'victory' ? '胜(HP' + p.hp + ')' : '负'}${p.intentional_fail ? '[故意失守]' : ''}`).join(' · ');
        recBox.append(el('div', `• 新规60%实测（${b.suite || b.mode}）：主动 ${b.active_wins}/${b.active_runs} 胜，故意失守 ${b.intentional_fail_losses}/${b.intentional_fail_runs} 负 · ${polText}`));
      }
    } else {
      recBox.append(el('div', '• 新规60%实测战斗：未测（待运行 tools/run_m45_v4_campaigns.py 写入回执）'));
    }

    // Historical 90% battle (clearly separated!)
    if (receipts.battle_historical_90) {
      const hb = receipts.battle_historical_90;
      recBox.append(el('div', `• 历史第三批90%回执（非新规）：主动 ${hb.active_wins}/${hb.active_runs} 胜，故意失守 ${hb.intentional_fail_runs} 局 · 来源 ${hb.source_file}`));
    }

    // Performance P95 (Trial v4 + Historical 90%)
    if (receipts.perf_v4 && receipts.perf_v4.length) {
      for (const p of receipts.perf_v4) {
        recBox.append(el('div', `• 新规富粮性能压测（${p.guards}人·W${p.wave} · 非正常粮）：P95 ${fnum(p.p95_ms, 'ms')} / 预算 ${p.threshold_ms}ms（${p.within_threshold ? '达标' : '超预算'}）`));
      }
    } else if (receipts.perf_historical_90 && receipts.perf_historical_90.length) {
      for (const p of receipts.perf_historical_90) {
        recBox.append(el('div', `• 历史90%富粮压测（${p.guards}人·W${p.wave} · 非新规）：P95 ${fnum(p.p95_ms, 'ms')} / 预算 ${p.threshold_ms}ms（${p.within_threshold ? '达标' : '超预算'}）`));
      }
    } else {
      recBox.append(el('div', '• 18/24人富粮性能压测：未测'));
    }

    // Scenery cluster source receipt (production_clusters)
    const sc = receipts.scenery_clusters;
    if (sc && sc.source === 'production_clusters') {
      const cList = (sc.placements || []).map(pl => `${pl.cluster_id}(${pl.name})`).join('、');
      recBox.append(el('div', `• 景群来源回执（${sc.schema}）：${cList || '无'} · 模板池 ${sc.catalog_groups} 组`));
    } else if (sc) {
      recBox.append(el('div', `• 景群来源回执：传统 B2 景群（${sc.catalog_groups} 组，无 production_clusters 编号）`));
    }

    recBox.append(el('div', `• 真人试玩状态：未测（${receipts.human_playtest_note}）`));
    host.append(recBox);
  }

  // 2. Selected Seat Coverage Quality (Original 100% -> Handover 90% -> Trial v4 60% + Highland +32)
  const actorId = $('actor')?.value || 'longneck';
  const inspectCell = st.sel >= 0 ? st.sel : (c.goal?.high_cell ?? c.report?.advantages?.[0] ?? -1);
  if (inspectCell >= 0) {
    const cmp = compareSeatRangeDelta(c, inspectCell, actorId);
    if (cmp) {
      const seatBox = cl(el('div'), 'seat-quality-card');
      const activeSeals = (tv4?.seals?.seals) || (c.goal?.seals || []);
      const isSeal = activeSeals.includes(inspectCell);
      const isHigh = c.goal?.high_cell === inspectCell;
      seatBox.append(el('strong', `守位质量对照 · 格 ${inspectCell}${isHigh ? '（高地+32）' : ''}${isSeal ? '（2粮封格）' : ''} · ${cmp.guard.name}`));
      const rows = [
        `三档射程：原 ${cmp.guard.activeOrig}px → 90% ${cmp.guard.activeLegacy90}px → 新60% ${cmp.guard.activeEff}px（较90% ${cmp.guard.deltaFrom90Px >= 0 ? '+' : ''}${cmp.guard.deltaFrom90Px}px${cmp.guard.highBonus ? `，高地+${cmp.guard.highBonus}px仅加一次` : ''}）`,
        `覆盖路段：原 ${cmp.orig.totalCoveredPx}px → 90% ${cmp.legacy90.totalCoveredPx}px → 新60% ${cmp.eff.totalCoveredPx}px（较90% -${cmp.lostFrom90Px}px / -${cmp.lostFrom90Pct}% · 进圈 ${cmp.legacy90.passes}→${cmp.eff.passes}次）`,
        `关键拐点：90%覆 ${cmp.legacy90.cornersCovered.length}/${cmp.legacy90.totalCorners} → 新60%覆 ${cmp.eff.cornersCovered.length}/${cmp.eff.totalCorners}${cmp.lostCorners.length ? `（丢失拐点格 ${cmp.lostCorners.join(',')}）` : '（未丢拐点）'}`,
        `宝物触达：90% [${cmp.legacy90.treasuresCovered.map(k => boxKindNames[k]).join('/') || '无'}] → 新60% [${cmp.eff.treasuresCovered.map(k => boxKindNames[k]).join('/') || '无'}]${cmp.lostTreasures.length ? ' ⚠ 失触：' + cmp.lostTreasures.map(k => boxKindNames[k]).join(',') : ''}`
      ];
      for (const r of rows) seatBox.append(el('div', r));
      host.append(seatBox);
    }
  }

  // 3. All 8 Guardians 3-Tier Range Table (Original 100% vs Handover 90% vs Trial v4 60% vs Highland)
  const det8 = el('details');
  det8.open = true;
  det8.append(el('summary', `八位守卫三档射程对照（原100% / 交接90% / 新规60% / 高地现值 · 解锁 ${rc.unlockedCount}/8）`));
  const tbl8 = el('table');
  const hd8 = el('tr');
  ['守卫', '态', '原100%', '90%', '新60%', '高地(现)'].forEach(t => hd8.append(el('th', t)));
  tbl8.append(hd8);
  for (const g of rc.guardians) {
    const tr = el('tr');
    if (!g.unlocked) tr.style.opacity = '0.58';
    tr.append(
      el('td', g.name),
      el('td', g.unlocked ? '解锁' : '未解'),
      el('td', `${g.origRadius}`),
      el('td', `${g.legacy90Radius}`),
      el('td', `${g.effRadius}${g.isRangedAtk ? '' : '(保)'}`),
      el('td', g.highBonus > 0 ? `${g.effHighRadius}(+${g.highBonus})` : `${g.effHighRadius}`)
    );
    tbl8.append(tr);
  }
  det8.append(tbl8);
  host.append(det8);

  // 3B. Seal Relocation & General Seal Audit Card (Item 1)
  if (tv4?.seals) {
    const sm = tv4.seals;
    const sealBox = cl(el('div'), 'rule-diff-card');
    sealBox.append(el('strong', sm.overridden ? 'Trial v4 封禁格修订与通用选位审核（已移位）' : 'Trial v4 封禁格通用选位审核'));
    if (sm.overridden) {
      sealBox.append(el('div', `新封禁格：[${sm.seals.join(', ')}]（2粮/格） · 已释放旧封格：[${sm.released.join(', ')}] · ${sm.reason || ''}`));
    } else {
      sealBox.append(el('div', `当前冻结封格：[${(sm.seals || []).join(', ')}] · 新60%射程通用算法建议：[${(sm.general_recommended || []).join(', ')}]`));
    }
    for (const row of sm.current_audit || []) {
      sealBox.append(el('div', `• 格 ${row.cell} (${(row.xy || []).join(',')}): 价值分 ${row.worthiness} · 远程覆 ${row.ranged_px}px · 贴路 ${row.ortho_roads} 边 · 状态 ${row.flag}`));
    }
    host.append(sealBox);
  }

  // 3C. Outpost Protection Reward Card (Item 3)
  if (tv4?.outpost) {
    const om = tv4.outpost;
    const outBox = cl(el('div'), 'rule-diff-card');
    outBox.append(el('strong', `前哨保护奖励说明（读取真实来源 ${om.source_level} · 非硬编码）`));
    outBox.append(el('div', `• 额外奖励：+${om.reward_coins} 模拟金币（领取键 ${om.claim_key} · 隔离试玩预览，不计入正式钱包）`));
    outBox.append(el('div', `• 领取条件：${om.condition}；${om.fallback_note}`));
    host.append(outBox);
  }

  // 3D. Boss Trial Stats & Dual Alert Card (Item 5)
  if (tv4?.boss) {
    const bm = tv4.boss;
    const bossBox = cl(el('div'), 'rule-diff-card');
    bossBox.append(el('strong', `首领试验参数与双次果园警报（${bm.boss_name} · 第 ${bm.boss_wave} 波 · ${bm.entrance_number} 号口）`));
    bossBox.append(el('div', `• 生命值：${bm.original_hp} → ${bm.effective_hp}（×${bm.hp_multiplier}） · 移速：${bm.original_speed} → ${bm.effective_speed}（×${bm.speed_multiplier}）`));
    bossBox.append(el('div', `• 两次原创果园警戒UI：首次备战提示第 ${bm.boss_wave} 波出现 BOSS；第 ${bm.boss_wave} 波备战提示 BOSS 马上出现（不重复弹、开波自动消失）。`));
    host.append(bossBox);
  }

  // 3E. Differentiated Experimental Waves Comparison Card (Part 2)
  if (proj.expWaves) {
    const ew = proj.expWaves;
    const wBox = cl(el('div'), 'rule-diff-card');
    wBox.append(el('strong', `差异化怪潮可玩对照 · ${ew.theme}（--wave-variant=exp）`));
    wBox.append(el('div', `设计意图：${ew.intent}`));
    const counts = (ew.waves || []).map((w, i) => `W${i + 1}:${(w.spawns || []).length}只`).join(' / ');
    wBox.append(el('div', `波次总量（保持≥15且对齐原总量）：${counts}`));
    if (receipts?.battle_exp_waves?.length) {
      const eb = receipts.battle_exp_waves[0];
      wBox.append(el('div', `• 试验怪潮60%实测：主动 ${eb.active_wins}/${eb.active_runs} 胜`));
    }
    host.append(wBox);
  }

  // 4. Q04 Concrete Historical vs Live Rule Diff Card
  if (rc.q04) {
    const q4Box = cl(el('div'), 'rule-diff-card');
    q4Box.append(el('strong', `Q04 反攻双版本差异（${rc.q04.fromBackend ? '后端已同步' : '源码规则对照·未同步'}）`));
    q4Box.append(el('div', rc.q04.summary));
    for (const n of rc.q04.nests) {
      q4Box.append(el('div', `• ${n.id === 'north' ? '北路' : '南/中路'}：冻结离路4格[${n.frozenFootprint.join(',')}](${n.frozenEnemyName}) → 新规出怪口格${n.liveCell}(${n.liveEnemyName}×2 · ${n.liveThreat})`));
    }
    const relBtn = cl(el('button', `定位释放格 [${rc.q04.releasedCells.slice(0, 4).join(',')}…]`), 'cell-link');
    relBtn.type = 'button';
    relBtn.onclick = () => { if (rc.q04.releasedCells.length) focusCellOnMap(rc.q04.releasedCells[0], 'Q04已释放离路格'); };
    q4Box.append(relBtn);
    host.append(q4Box);
  }

  // 5. Q07 / Q18 Escort 7-Wave 4-Segment Timeline & 4-6 Cell Safe Ambush Table
  if (rc.q07) {
    const q7Box = cl(el('div'), 'rule-diff-card');
    q7Box.append(el('strong', `护送节奏与安全伏击对照（${rc.q07.statusLabel}）`));
    q7Box.append(el('div', rc.q07.summary));
    if (rc.q07.isFourSeg && rc.q07.wavePlan?.length) {
      const wpLine = rc.q07.wavePlan.map(w => `W${w.wave}:${w.mode === 'drive' ? '行进→站' + (w.station_index + 1) : '驻守站' + (w.station_index + 1)}`).join(' · ');
      q7Box.append(el('div', `七波四段节奏：${wpLine}`));
      if (typeof loadDerivedEscortLong === 'function' && c.id !== 'Q18-A-LONG') {
        const longBtn = cl(el('button', '载入 Q18-A-LONG（36步加长四段对照图）'), 'cell-link');
        longBtn.type = 'button';
        longBtn.onclick = () => loadDerivedEscortLong();
        q7Box.append(longBtn);
      }
    }
    const tbl7 = el('table');
    const hd7 = el('tr');
    ['波', '格位', '路距/直距', '接敌/预警'].forEach(t => hd7.append(el('th', t)));
    tbl7.append(hd7);
    for (const a of rc.q07.ambushes) {
      const tr = el('tr');
      const tdPos = el('td');
      const b = cl(el('button', `${a.frozenCell}→${a.liveCell}`), 'cell-link');
      b.type = 'button';
      b.onclick = () => focusCellOnMap(a.liveCell, `W${a.wave} 新伏击格`);
      tdPos.append(b);
      const distTxt = a.roadClearanceCells != null
        ? `${a.roadClearanceCells}格 / ${a.liveCarGapPx}px`
        : `${a.frozenCarGapPx}→${a.liveCarGapPx ?? '?'}px`;
      const hitTxt = a.unintervenedHitSec != null ? `${a.unintervenedHitSec}s / 预${a.warningSec}s` : `预${a.warningSec}s`;
      tr.append(el('td', `W${a.wave}`), tdPos, el('td', distTxt), el('td', hitTxt));
      tbl7.append(tr);
    }
    q7Box.append(tbl7);
    host.append(q7Box);
  }
}


/* ===== MODULE: 05d_campaign_planner.js ===== */
/* 300-Level Overall Pacing & Planning Workbench (6 Zones × Configurable N Levels, Default 50/Zone = 300)
 *
 * Strict Provenance Policy:
 *  - 'real_frozen':   Real DOT frozen candidate (Q01-A..Q08-C, dynamically growing to Q09..Q30)
 *  - 'library_proto': Read-only design library simulation draft (60 strict fun/curio roads + 48 B2 scene clusters)
 *  - 'plan_slot':     Structured planning placeholder awaiting real DOT map generation
 * NEVER writes to official 300-level tables; exports independent draft JSON & Markdown audit reports.
 */

const PLANNER_STORAGE_KEY = 'm45_300level_planner_draft_v1';

const ZONE_META = [
  { index: 0, region: 'spring',  name: '第一区 · 春芽萝卜田', short: '春芽', desc: '入门与基础成长（自然开放守卫/田地/工具）', defaultCount: 50, baseWaveTotal: 78, rangedBase: 4,  burrowBase: 0 },
  { index: 1, region: 'summer',  name: '第二区 · 盛夏溪谷',   short: '盛夏', desc: '基础策略与种植（波次重叠/前哨/水闸初见）', defaultCount: 50, baseWaveTotal: 90, rangedBase: 8,  burrowBase: 2 },
  { index: 2, region: 'autumn',  name: '第三区 · 金秋丰收镇', short: '金秋', desc: '伙伴专精与进阶（护送/多口协同/一星成形）', defaultCount: 50, baseWaveTotal: 102, rangedBase: 12, burrowBase: 5 },
  { index: 3, region: 'forest',  name: '第四区 · 萤火幽林',   short: '幽林', desc: '机制挑战与首领（雾林视野/首领弱点/支援怪）', defaultCount: 50, baseWaveTotal: 112, rangedBase: 16, burrowBase: 7 },
  { index: 4, region: 'snow',    name: '第五区 · 冬雪山谷',   short: '冬雪', desc: '综合资源规划（反攻拆窝/防长颈通吃/冷暖节奏）', defaultCount: 50, baseWaveTotal: 118, rangedBase: 20, burrowBase: 10 },
  { index: 5, region: 'ancient', name: '第六区 · 远古萝卜之森', short: '古森', desc: '阶段最终挑战（多路高压/强化首领/综合毕业）', defaultCount: 50, baseWaveTotal: 128, rangedBase: 24, burrowBase: 12 }
];

const LEVEL_TYPE_META = {
  normal:  { label: '普通关', color: '#4d7a5b', bg: '#e3f0e4' },
  special: { label: '特殊目标', color: '#26698c', bg: '#ddeef6' },
  fun:     { label: '趣味关', color: '#b56d1c', bg: '#faedd5' },
  curio:   { label: '奇物关', color: '#7e4696', bg: '#f0e2f7' },
  breather:{ label: '放松关', color: '#3b8c71', bg: '#dcf4ec' },
  boss:    { label: '首领关', color: '#a82922', bg: '#fbe0dd' }
};

const SOURCE_META = {
  real_frozen:   { label: '真实候选', cls: 'src-real' },
  library_proto: { label: '设计库模拟', cls: 'src-lib' },
  plan_slot:     { label: '规划占位', cls: 'src-slot' }
};

const NORMAL_SHAPE_POOL = [
  { family: '01', name: '回旋入仓', mouths: 1, lengths: [36], turns: 6, facing: 'west',  paths: [[[0,1],[12,1],[12,6],[2,6],[2,3],[9,3],[9,4],[6,4]]] },
  { family: '02', name: '同岸折返', mouths: 1, lengths: [34], turns: 5, facing: 'west',  paths: [[[0,1],[13,1],[13,3],[3,3],[3,6],[11,6],[11,5]]] },
  { family: 'A',  name: '三座半岛', mouths: 1, lengths: [40], turns: 8, facing: 'south', paths: [[[0,2],[3,2],[3,6],[6,6],[6,1],[9,1],[9,6],[13,6],[13,3]]] },
  { family: 'B',  name: '葫芦腰',   mouths: 1, lengths: [34], turns: 6, facing: 'east',  paths: [[[1,1],[5,1],[5,3],[9,3],[9,1],[13,1],[13,6],[9,6],[9,4],[5,4],[5,6],[1,6]]] },
  { family: 'C',  name: '双钳抱月', mouths: 2, lengths: [21, 22], turns: 6, facing: 'north', paths: [[[0,1],[5,1],[5,5],[7,5]],[[14,1],[9,1],[9,5],[7,5]]] },
  { family: 'D',  name: '斜穿梯田', mouths: 1, lengths: [22], turns: 5, facing: 'west',  paths: [[[0,1],[4,1],[4,3],[8,3],[8,5],[12,5],[12,6]]] },
  { family: 'F',  name: '风车三叶', mouths: 3, lengths: [14, 14, 15], turns: 6, facing: 'south', paths: [[[0,2],[4,2],[4,4],[7,4]],[[14,2],[10,2],[10,4],[7,4]],[[7,0],[7,4]]] },
  { family: 'J',  name: '双卷云',   mouths: 1, lengths: [44], turns: 9, facing: 'east',  paths: [[[2,3],[5,3],[5,1],[1,1],[1,6],[13,6],[13,1],[9,1],[9,4],[11,4]]] },
  { family: 'K',  name: '四渡长堤', mouths: 1, lengths: [46], turns: 7, facing: 'west',  paths: [[[0,0],[13,0],[13,2],[1,2],[1,4],[13,4],[13,6],[2,6]]] },
  { family: 'M',  name: '连环山口', mouths: 2, lengths: [26, 20], turns: 7, facing: 'north', paths: [[[0,6],[3,6],[3,2],[7,2],[7,5]],[[14,6],[11,6],[11,2],[7,2],[7,5]]] },
  { family: 'N',  name: '阴阳双潮', mouths: 2, lengths: [24, 24], turns: 6, facing: 'south', paths: [[[0,1],[12,1],[12,4],[7,4]],[[14,6],[2,6],[2,4],[7,4]]] },
  { family: 'O',  name: '三重围城', mouths: 3, lengths: [36, 22, 13], turns: 8, facing: 'east', paths: [[[0,0],[13,0],[13,6],[7,6],[7,4]],[[0,4],[4,4],[4,6],[7,6],[7,4]],[[14,4],[7,4]]] }
];

const FACINGS = ['east', 'west', 'north', 'south'];
const FACING_ZH = { east: '东仓', west: '西仓', north: '北仓', south: '南仓', dual: '双筐' };

const plannerState = {
  initialized: false,
  zoneCounts: [50, 50, 50, 50, 50, 50],
  activeZone: 0,      // 0..5 or -1 for all 300 macro
  windowSize: 10,     // 10 | 20 | 50
  windowStart: 0,     // offset inside active zone
  selectedLevelIdx: 0,
  compareIds: [],     // selected global indices for zoomed comparison (up to 4)
  config: {
    simWarnThreshold: 0.45,
    familyCooldown: 4,
    mechCooldown: 2,
    highPressureStreakLimit: 3,
    minFunGap: 6
  },
  slots: [],
  undoStack: [],
  redoStack: [],
  pickerSlotIndex: -1,
  stagedRoad: null
};

function getClustersForRegion(region) {
  if (typeof M45_DESIGN_CATALOGS !== 'undefined' && Array.isArray(M45_DESIGN_CATALOGS.clusters)) {
    const list = M45_DESIGN_CATALOGS.clusters.filter(c => c.region === region);
    if (list.length) return list;
  }
  return [{ id: region.toUpperCase() + '-01', region, name: names[region] + '默认景群', scale_tier: '主地标', total_solid_cells: 16 }];
}

function getFunCurioCatalogForRegion(region, tier = null) {
  if (typeof M45_DESIGN_CATALOGS === 'undefined' || !Array.isArray(M45_DESIGN_CATALOGS.roads)) return [];
  const all = M45_DESIGN_CATALOGS.roads.filter(r => (!tier || r.tier === tier));
  const preferred = all.filter(r => (r.suitable_regions || []).includes(region));
  const list = preferred.length ? preferred : all;
  return list.slice().sort((a, b) => (a.top20_rank ?? 999) - (b.top20_rank ?? 999));
}

function expandPolylineCells(paths) {
  const out = new Set();
  for (const pts of paths || []) {
    for (let i = 0; i + 1 < pts.length; i++) {
      let [x, y] = pts[i];
      const [tx, ty] = pts[i + 1];
      out.add(15 * y + x);
      const sx = Math.sign(tx - x), sy = Math.sign(ty - y);
      let guard = 0;
      while ((x !== tx || y !== ty) && guard++ < 40) {
        if (x !== tx) x += sx;
        else if (y !== ty) y += sy;
        out.add(15 * y + x);
      }
    }
  }
  return [...out];
}

function buildSlotFromRealCandidate(c, globalNum, zoneIdx, localNum) {
  const m = computeQualityMetrics(c);
  const rc = buildRuntimeRuleComparison(c);
  const mech = c.goal?.special?.kind || c.brief?.goal_kind || 'warehouse';
  let levelType = 'normal';
  if (mech === 'boss') levelType = 'boss';
  else if (m.category === 'fun') levelType = 'fun';
  else if (m.category === 'curio') levelType = 'curio';
  else if (['outpost', 'counterraid', 'sluice', 'dual', 'escort'].includes(mech)) levelType = 'special';

  const clusters = (c.scene?.groups || []).map(g => `景${g.id}(${(g.roles || []).slice(0, 2).join('/')})`);
  const heroIds = [...extractLandscapeSignature(c).heroes].slice(0, 2);
  const isDual = mech === 'dual';
  return {
    uid: `L${String(globalNum).padStart(3, '0')}`,
    globalIndex: globalNum - 1,
    zoneIndex: zoneIdx,
    localIndex: localNum,
    region: c.brief.region,
    sourceType: 'real_frozen',
    locked: true,
    refId: c.id,
    qid: c.qid,
    title: `${c.id} · ${c.route?.family_label || c.route?.family || ''}`,
    levelType,
    goalKind: mech,
    family: String(c.route?.family || ''),
    familyLabel: c.route?.family_label || String(c.route?.family || ''),
    mouths: m.mouthCount,
    homeFacing: isDual ? 'dual' : (c.route?.home_facing || 'east'),
    lengths: m.lengths.slice(),
    turns: m.totalTurns,
    loopbacks: Math.max(0, Math.round((m.repeatAccess || 0) * 10)),
    clusterTheme: heroIds.length ? heroIds.join(' + ') : (clusters[0] || names[c.brief.region]),
    clusterId: heroIds[0] || clusters[0] || '',
    visualTheme: names[c.brief.region],
    roadCells: (c.route?.road_cells || []).slice(),
    paths: c.route?.paths || [],
    waveTotal: m.threat.total,
    perWave: m.threat.perWave,
    peakWave: m.threat.peakWave,
    rangedCount: m.threat.rangedTotal,
    burrowCount: m.threat.burrowTotal,
    freeCells: m.freeCells,
    goldenSeats: m.advantages.length,
    sealCount: m.seals.length,
    boxCells: m.boxUnlockCells,
    hasLargeTreasure: m.largeBoxes.length > 0,
    shrinkLossPct: rc?.avgLostPct ?? null,
    pressureScore: Math.min(100, Math.round(m.threat.total * 0.45 + m.threat.rangedTotal * 1.8 + m.threat.burrowTotal * 2.4 + (levelType === 'boss' ? 22 : levelType === 'special' ? 10 : 0)))
  };
}

function buildSlotFromCatalogRoad(road, cluster, region, zoneIdx, localNum, globalNum) {
  const zm = ZONE_META[zoneIdx] || ZONE_META[0];
  const progress = localNum / Math.max(1, plannerState.zoneCounts[zoneIdx] || 50);
  const levelType = road.tier === 'curio' ? 'curio' : 'fun';
  const waves = 4 + Math.floor(zoneIdx / 2);
  const perWave = Array.from({ length: waves }, (_, wi) => {
    const cnt = Math.max(15, Math.round((zm.baseWaveTotal / waves) * (0.82 + wi * 0.09) * 0.88)); // Fun/curio gentler breather pressure
    const ranged = wi >= 2 ? Math.max(0, Math.round(zm.rangedBase * 0.12)) : 0;
    const burrow = (zoneIdx >= 3 && wi === waves - 1) ? 1 : 0;
    return { wave: wi + 1, count: cnt, ranged, burrow, support: Math.round(cnt * 0.1) };
  });
  const total = perWave.reduce((s, w) => s + w.count, 0);
  const rangedTotal = perWave.reduce((s, w) => s + w.ranged, 0);
  const burrowTotal = perWave.reduce((s, w) => s + w.burrow, 0);
  const roadCells = expandPolylineCells(road.paths);
  const solid = cluster?.total_solid_cells ?? 16;
  const free = Math.max(26, 120 - roadCells.length - solid - 7);

  return {
    uid: `L${String(globalNum).padStart(3, '0')}`,
    globalIndex: globalNum - 1,
    zoneIndex: zoneIdx,
    localIndex: localNum,
    region,
    sourceType: 'library_proto',
    locked: false,
    refId: road.id,
    qid: '设计库',
    title: `${road.name}（${road.id}）`,
    levelType,
    goalKind: 'warehouse',
    family: road.prototype_id || road.family,
    familyLabel: road.name,
    mouths: (road.entrances || []).length || 1,
    homeFacing: road.home?.facing || FACINGS[(localNum + zoneIdx) % 4],
    lengths: road.metrics?.lengths || [roadCells.length],
    turns: road.metrics?.turns ?? 6,
    loopbacks: Math.max(1, Math.floor((road.metrics?.turns ?? 6) / 3)),
    clusterTheme: cluster ? `${cluster.id} ${cluster.name}` : names[region],
    clusterId: cluster?.id || '',
    visualTheme: names[region],
    roadCells,
    paths: road.paths || [],
    waveTotal: total,
    perWave,
    peakWave: Math.max(...perWave.map(w => w.count)),
    rangedCount: rangedTotal,
    burrowCount: burrowTotal,
    freeCells: free,
    goldenSeats: 4,
    sealCount: zoneIdx >= 1 ? 2 : 1,
    boxCells: 6,
    hasLargeTreasure: progress > 0.3,
    shrinkLossPct: null,
    pressureScore: Math.min(100, Math.round(total * 0.35 + rangedTotal * 1.2 + burrowTotal * 1.6))
  };
}

function buildPlaceholderSlot(zoneIdx, localNum, globalNum, totalInZone) {
  const zm = ZONE_META[zoneIdx] || ZONE_META[0];
  const region = zm.region;
  const clusters = getClustersForRegion(region);
  const cluster = clusters[(localNum - 1) % clusters.length];

  // Cadence template (configurable suggestion, NOT frozen formal table):
  //  - Every 10th level: Chapter climax (50th / 25th / 10th = boss or major special)
  //  - Every 4th level after high pressure: breather
  //  - Regular interspersed special goals by region biome affinity
  const chapterPos = ((localNum - 1) % 10) + 1; // 1..10
  let levelType = 'normal';
  let goalKind = 'warehouse';
  const regionSpecials = {
    spring:  ['outpost', 'dual', 'multilane'],
    summer:  ['outpost', 'sluice', 'multilane'],
    autumn:  ['escort', 'multilane', 'outpost'],
    forest:  ['multilane', 'boss', 'counterraid'],
    snow:    ['counterraid', 'dual', 'sluice'],
    ancient: ['multilane', 'counterraid', 'escort']
  }[region] || ['outpost', 'multilane'];

  if (localNum === totalInZone || (chapterPos === 10 && localNum >= 20)) {
    levelType = 'boss';
    goalKind = 'boss';
  } else if (chapterPos === 6 || chapterPos === 9) {
    levelType = 'special';
    goalKind = regionSpecials[(Math.floor(localNum / 10) + chapterPos) % regionSpecials.length];
  } else if (chapterPos === 4 || chapterPos === 8) {
    levelType = 'breather';
    goalKind = 'warehouse';
  }

  // Pick a distinct non-repeating normal road shape template
  const shape = NORMAL_SHAPE_POOL[(localNum * 5 + zoneIdx * 3) % NORMAL_SHAPE_POOL.length];
  const facing = goalKind === 'dual' ? 'dual' : FACINGS[(localNum + zoneIdx * 2) % 4];
  const progress = localNum / Math.max(1, totalInZone);
  const waveCount = levelType === 'boss' ? 7 : (levelType === 'breather' ? 4 : 5 + (progress > 0.6 ? 1 : 0));
  const stressMult = levelType === 'boss' ? 1.22 : levelType === 'special' ? 1.08 : levelType === 'breather' ? 0.80 : (0.90 + progress * 0.22);

  const perWave = Array.from({ length: waveCount }, (_, wi) => {
    const cnt = Math.max(15, Math.round((zm.baseWaveTotal / waveCount) * stressMult * (0.82 + wi * 0.08)));
    const ranged = levelType === 'breather'
      ? Math.max(0, Math.round(zm.rangedBase * 0.08))
      : Math.max(0, Math.round((zm.rangedBase / waveCount) * stressMult * (wi >= 1 ? 1.15 : 0.4)));
    const burrow = levelType === 'breather'
      ? 0
      : Math.max(0, Math.round((zm.burrowBase / waveCount) * stressMult * (wi >= 2 ? 1.25 : 0.3)));
    return { wave: wi + 1, count: cnt, ranged, burrow, support: Math.round(cnt * 0.14) };
  });

  const total = perWave.reduce((s, w) => s + w.count, 0);
  const rangedTotal = perWave.reduce((s, w) => s + w.ranged, 0);
  const burrowTotal = perWave.reduce((s, w) => s + w.burrow, 0);
  const roadCells = expandPolylineCells(shape.paths);
  const free = Math.max(30, 120 - roadCells.length - (cluster?.total_solid_cells ?? 18) - 8);
  const hasLarge = levelType !== 'breather' && ((localNum + zoneIdx) % 3 !== 0);

  return {
    uid: `L${String(globalNum).padStart(3, '0')}`,
    globalIndex: globalNum - 1,
    zoneIndex: zoneIdx,
    localIndex: localNum,
    region,
    sourceType: 'plan_slot',
    locked: false,
    refId: `PLAN-${region.toUpperCase().slice(0, 2)}-${String(localNum).padStart(2, '0')}`,
    qid: '规划占位',
    title: `${names[region].slice(0, 2)} #${localNum} · ${shape.name}`,
    levelType,
    goalKind,
    family: shape.family,
    familyLabel: shape.name,
    mouths: shape.mouths,
    homeFacing: facing,
    lengths: shape.lengths.slice(),
    turns: shape.turns,
    loopbacks: Math.max(1, Math.floor(shape.turns / 2)),
    clusterTheme: cluster ? `${cluster.id} ${cluster.name}` : names[region],
    clusterId: cluster?.id || '',
    visualTheme: names[region],
    roadCells,
    paths: shape.paths,
    waveTotal: total,
    perWave,
    peakWave: Math.max(...perWave.map(w => w.count)),
    rangedCount: rangedTotal,
    burrowCount: burrowTotal,
    freeCells: free,
    goldenSeats: levelType === 'breather' ? 6 : Math.max(3, 5 - Math.floor(zoneIdx / 3)),
    sealCount: zoneIdx === 0 && localNum <= 10 ? 1 : 2,
    boxCells: hasLarge ? 6 : 3,
    hasLargeTreasure: hasLarge,
    shrinkLossPct: null,
    pressureScore: Math.min(100, Math.round(total * 0.42 + rangedTotal * 1.7 + burrowTotal * 2.3 + (levelType === 'boss' ? 24 : levelType === 'special' ? 10 : levelType === 'breather' ? -15 : 0)))
  };
}

/**
 * Initialize or rebuild the 300-level draft plan (real frozen candidates placed FIRST in their native zones,
 * top-20 fun/curio prototypes gently interspersed at low frequency, remaining slots as explicit placeholders).
 */
function buildDefault300Plan(preserveLocked = false) {
  const prevLocked = new Map();
  if (preserveLocked) {
    for (const sl of plannerState.slots) {
      if (sl.locked) prevLocked.set(`${sl.zoneIndex}:${sl.localIndex}`, sl);
    }
  }

  // Group real frozen candidates by region (real data first!)
  // Prioritize recommended A candidates first so different Q groups spread cleanly across the 50 levels
  const realByRegion = new Map();
  for (const r of REGION_ORDER) realByRegion.set(r, []);
  const allRows = getAllBatchRows();
  const preferredRows = allRows.filter(x => x.set?.recommended === x.data.id || String(x.data.id).endsWith('-A'));
  const secondaryRows = allRows.filter(x => !preferredRows.includes(x));
  const useRows = plannerState.fillAllRealVariants ? [...preferredRows, ...secondaryRows] : preferredRows;
  for (const item of useRows) {
    const reg = item.data?.brief?.region;
    if (realByRegion.has(reg)) realByRegion.get(reg).push(item.data);
  }

  const slots = [];
  let globalNum = 1;
  for (let zi = 0; zi < 6; zi++) {
    const count = Math.max(5, Math.min(80, Number(plannerState.zoneCounts[zi] || 50)));
    const region = REGION_ORDER[zi];
    const realList = realByRegion.get(region) || [];
    const realProtoSet = new Set(realList.map(c => String(c.route?.family || '')));
    const funList = getFunCurioCatalogForRegion(region, 'fun').filter(r => !realProtoSet.has(r.prototype_id));
    const curioList = getFunCurioCatalogForRegion(region, 'curio').filter(r => !realProtoSet.has(r.prototype_id));
    const clusters = getClustersForRegion(region);
    let realIdx = 0, funIdx = 0, curioIdx = 0;

    // Distribute real frozen candidates across spaced anchor slots inside their native zone
    const realTargetPositions = new Set();
    if (realList.length > 0) {
      const step = Math.max(2, Math.floor(count / Math.max(realList.length + 1, 2)));
      for (let i = 0; i < realList.length; i++) {
        const pos = Math.min(count - 1, Math.max(1, 1 + i * step));
        // Boss real maps go to chapter climax / zone end when possible
        const isBoss = realList[i].goal?.special?.kind === 'boss';
        realTargetPositions.add(isBoss ? count : pos);
      }
    }

    for (let li = 1; li <= count; li++) {
      const lockedKey = `${zi}:${li}`;
      if (prevLocked.has(lockedKey)) {
        const kept = { ...prevLocked.get(lockedKey), uid: `L${String(globalNum).padStart(3, '0')}`, globalIndex: globalNum - 1, zoneIndex: zi, localIndex: li };
        slots.push(kept);
        globalNum++;
        continue;
      }

      let slot = null;
      // 1) Real frozen candidate priority
      if (realIdx < realList.length) {
        const nextReal = realList[realIdx];
        const isBoss = nextReal.goal?.special?.kind === 'boss';
        if ((isBoss && li === count) || (!isBoss && (realTargetPositions.has(li) || li === 1 + realIdx * 4))) {
          slot = buildSlotFromRealCandidate(nextReal, globalNum, zi, li);
          realIdx++;
        }
      }
      // 2) Low-frequency fun/curio design-library drafts (e.g., pos 7, 17, 27, 37, 47 -> interval ~10)
      if (!slot && li % 10 === 7 && funList.length) {
        const road = funList[(funIdx++) % funList.length];
        slot = buildSlotFromCatalogRoad(road, clusters[(li + 2) % clusters.length], region, zi, li, globalNum);
      } else if (!slot && li % 20 === 13 && curioList.length) {
        const road = curioList[(curioIdx++) % curioList.length];
        slot = buildSlotFromCatalogRoad(road, clusters[(li + 4) % clusters.length], region, zi, li, globalNum);
      }
      // 3) Structured planning placeholder
      if (!slot) {
        slot = buildPlaceholderSlot(zi, li, globalNum, count);
      }
      slots.push(slot);
      globalNum++;
    }

    // If any real frozen maps in this region weren't slotted yet (e.g., short custom zone count), assign to earliest unlocked slots
    while (realIdx < realList.length) {
      const targetSlot = slots.find(s => s.zoneIndex === zi && s.sourceType !== 'real_frozen' && !s.locked);
      if (!targetSlot) break;
      const built = buildSlotFromRealCandidate(realList[realIdx++], targetSlot.globalIndex + 1, zi, targetSlot.localIndex);
      slots[targetSlot.globalIndex] = built;
    }
  }

  plannerState.slots = slots;
  plannerState.initialized = true;
}

function syncRealMapsIntoPlanner() {
  if (!plannerState.initialized) {
    buildDefault300Plan(false);
  } else {
    // Inject newly loaded real recommended candidates not yet present in planner without disturbing user edits
    const presentRefs = new Set(plannerState.slots.filter(s => s.sourceType === 'real_frozen').map(s => s.refId));
    const allRows = getAllBatchRows();
    const pool = plannerState.fillAllRealVariants
      ? allRows
      : allRows.filter(x => x.set?.recommended === x.data.id || String(x.data.id).endsWith('-A'));
    const missingReal = pool.map(x => x.data).filter(c => !presentRefs.has(c.id));
    for (const c of missingReal) {
      const zi = REGION_ORDER.indexOf(c.brief?.region);
      if (zi < 0) continue;
      const target = plannerState.slots.find(s => s.zoneIndex === zi && s.sourceType === 'plan_slot' && !s.locked);
      if (target) {
        plannerState.slots[target.globalIndex] = buildSlotFromRealCandidate(c, target.globalIndex + 1, zi, target.localIndex);
      }
    }
  }
  renderPlannerBoard();
}

function pushPlannerUndo(desc) {
  plannerState.undoStack.push({
    desc,
    zoneCounts: plannerState.zoneCounts.slice(),
    slots: JSON.parse(JSON.stringify(plannerState.slots))
  });
  if (plannerState.undoStack.length > 50) plannerState.undoStack.shift();
  plannerState.redoStack = [];
}

function undoPlanner() {
  if (!plannerState.undoStack.length) return;
  plannerState.redoStack.push({
    desc: 'redo',
    zoneCounts: plannerState.zoneCounts.slice(),
    slots: JSON.parse(JSON.stringify(plannerState.slots))
  });
  const snap = plannerState.undoStack.pop();
  plannerState.zoneCounts = snap.zoneCounts;
  plannerState.slots = snap.slots;
  renderPlannerBoard();
  status(`300关规划已撤销：${snap.desc}`);
}

function redoPlanner() {
  if (!plannerState.redoStack.length) return;
  plannerState.undoStack.push({
    desc: '恢复操作',
    zoneCounts: plannerState.zoneCounts.slice(),
    slots: JSON.parse(JSON.stringify(plannerState.slots))
  });
  const snap = plannerState.redoStack.pop();
  plannerState.zoneCounts = snap.zoneCounts;
  plannerState.slots = snap.slots;
  renderPlannerBoard();
  status('300关规划已恢复。');
}

function renumberSlots() {
  const byZone = [0, 0, 0, 0, 0, 0];
  plannerState.slots.forEach((s, i) => {
    s.globalIndex = i;
    s.uid = `L${String(i + 1).padStart(3, '0')}`;
    byZone[s.zoneIndex] = (byZone[s.zoneIndex] || 0) + 1;
    s.localIndex = byZone[s.zoneIndex];
  });
}

function swapPlannerSlots(idxA, idxB, reason = '调整顺序') {
  const a = plannerState.slots[idxA], b = plannerState.slots[idxB];
  if (!a || !b || idxA === idxB) return false;
  if (a.locked || b.locked) {
    status(`无法移动：${a.locked ? a.uid : b.uid} 已锁定（请先解锁）。`, true);
    return false;
  }
  pushPlannerUndo(`${reason} (${a.uid} ↔ ${b.uid})`);
  const zA = a.zoneIndex, lA = a.localIndex, uA = a.uid;
  const zB = b.zoneIndex, lB = b.localIndex, uB = b.uid;
  plannerState.slots[idxA] = { ...b, globalIndex: idxA, zoneIndex: zA, localIndex: lA, uid: uA };
  plannerState.slots[idxB] = { ...a, globalIndex: idxB, zoneIndex: zB, localIndex: lB, uid: uB };
  renderPlannerBoard();
  status(`已交换 ${uA} ↔ ${uB}，整体节奏与重复预警已实时刷新。`);
  return true;
}

function toggleLockPlannerSlot(idx) {
  const s = plannerState.slots[idx];
  if (!s) return;
  pushPlannerUndo(`${s.locked ? '解锁' : '锁定'} ${s.uid}`);
  s.locked = !s.locked;
  renderPlannerBoard();
  status(`${s.uid} 已${s.locked ? '锁定' : '解锁'}。`);
}

function computeSlotPairSimilarity(a, b) {
  if (!a || !b) return 0;
  // If both are real frozen maps present in batchPool, use full computeRouteSimilarity!
  if (a.sourceType === 'real_frozen' && b.sourceType === 'real_frozen') {
    const rows = getAllBatchRows();
    const ca = rows.find(x => x.data.id === a.refId)?.data;
    const cb = rows.find(x => x.data.id === b.refId)?.data;
    if (ca && cb) return computeRouteSimilarity(ca, cb).bestMirrorJaccard;
  }
  // General road-cell mirror Jaccard for all slot types
  const setA = ptsToCellSet(transformCoords(a.roadCells || [], 'id'));
  let best = 0;
  for (const m of ['id', 'mx', 'my', 'mxy']) {
    const j = jaccardSets(setA, ptsToCellSet(transformCoords(b.roadCells || [], m)));
    if (j > best) best = j;
  }
  return Number(best.toFixed(3));
}

/**
 * Analyze pacing cadence, intervals & repetition warnings across a slice of levels (real-time!).
 */
function analyzePlannerWindow(windowSlots) {
  const cfg = plannerState.config;
  const warnings = [];
  const edgeSims = [];

  // Intervals tracking
  const typePos = { normal: [], special: [], fun: [], curio: [], breather: [], boss: [] };
  let highStreak = 0;
  let sameFacingStreak = 1;
  let sameMouthStreak = 1;
  let sameTacticStreak = 1;

  for (let i = 0; i < windowSlots.length; i++) {
    const cur = windowSlots[i];
    if (typePos[cur.levelType]) typePos[cur.levelType].push(i);

    if (cur.pressureScore >= 62) {
      highStreak++;
      if (highStreak > cfg.highPressureStreakLimit) {
        warnings.push({
          severity: 'warn',
          kind: '连续高压缺放松',
          slots: [cur.globalIndex],
          text: `${cur.uid} 处已连续 ${highStreak} 关高压力（阈值 ${cfg.highPressureStreakLimit}），建议穿插放松关或低频趣味关`
        });
      }
    } else {
      highStreak = 0;
    }

    if (i > 0) {
      const prev = windowSlots[i - 1];
      const sim = computeSlotPairSimilarity(prev, cur);
      edgeSims.push(sim);

      if (sim >= cfg.simWarnThreshold) {
        warnings.push({
          severity: 'error',
          kind: '相邻路线高重复',
          slots: [prev.globalIndex, cur.globalIndex],
          text: `${prev.uid}(${prev.family}) → ${cur.uid}(${cur.family}) 路线镜像重合 ${Math.round(sim * 100)}%（超阈值 ${Math.round(cfg.simWarnThreshold * 100)}%）`
        });
      }
      if (prev.clusterId && cur.clusterId && prev.clusterId === cur.clusterId && prev.region === cur.region) {
        warnings.push({
          severity: 'warn',
          kind: '连续景群雷同',
          slots: [prev.globalIndex, cur.globalIndex],
          text: `${prev.uid} → ${cur.uid} 连续使用相同景群「${cur.clusterTheme}」`
        });
      }
      if (prev.homeFacing === cur.homeFacing) {
        sameFacingStreak++;
        if (sameFacingStreak >= 4) {
          warnings.push({
            severity: 'info',
            kind: '仓向连续单一',
            slots: [cur.globalIndex],
            text: `${cur.uid} 处连续 ${sameFacingStreak} 关相同仓库方向（${FACING_ZH[cur.homeFacing] || cur.homeFacing}）`
          });
        }
      } else sameFacingStreak = 1;

      if (prev.mouths === cur.mouths) {
        sameMouthStreak++;
        if (sameMouthStreak >= 5) {
          warnings.push({
            severity: 'info',
            kind: '入口数连续不变',
            slots: [cur.globalIndex],
            text: `${cur.uid} 处连续 ${sameMouthStreak} 关均为 ${cur.mouths} 入口`
          });
        }
      } else sameMouthStreak = 1;

      if (prev.goalKind === cur.goalKind && prev.rangedCount === cur.rangedCount && prev.burrowCount === cur.burrowCount && cur.levelType === 'normal') {
        sameTacticStreak++;
        if (sameTacticStreak >= 4) {
          warnings.push({
            severity: 'warn',
            kind: '主力通吃风险',
            slots: [cur.globalIndex],
            text: `${cur.uid} 处连续 ${sameTacticStreak} 关普通同构压力，可能出现单套主力阵容连续通吃`
          });
        }
      } else sameTacticStreak = 1;
    }

    // Lookback cooldowns: same family within familyCooldown, same special mechanism within mechCooldown, fun/curio spacing
    for (let j = Math.max(0, i - cfg.familyCooldown); j < i; j++) {
      const old = windowSlots[j];
      if (old.family && cur.family && old.family === cur.family) {
        warnings.push({
          severity: 'warn',
          kind: '同图案族冷却不足',
          slots: [old.globalIndex, cur.globalIndex],
          text: `${old.uid} 与 ${cur.uid} 仅隔 ${i - j} 关便重复族 ${cur.family}（建议冷却 ≥${cfg.familyCooldown} 关）`
        });
        break;
      }
    }
    if (cur.levelType === 'special') {
      for (let j = Math.max(0, i - cfg.mechCooldown); j < i; j++) {
        if (windowSlots[j].goalKind === cur.goalKind) {
          warnings.push({
            severity: 'warn',
            kind: '同特殊机制过密',
            slots: [windowSlots[j].globalIndex, cur.globalIndex],
            text: `${windowSlots[j].uid} 与 ${cur.uid} 仅隔 ${i - j} 关重复机制「${goalNames[cur.goalKind] || cur.goalKind}」`
          });
          break;
        }
      }
    }
    if (cur.levelType === 'fun' || cur.levelType === 'curio') {
      for (let j = Math.max(0, i - cfg.minFunGap + 1); j < i; j++) {
        if (windowSlots[j].levelType === 'fun' || windowSlots[j].levelType === 'curio') {
          warnings.push({
            severity: 'warn',
            kind: '趣味/奇物过频',
            slots: [windowSlots[j].globalIndex, cur.globalIndex],
            text: `${windowSlots[j].uid} 与 ${cur.uid} 仅隔 ${i - j} 关，低于低频穿插建议（≥${cfg.minFunGap} 关）`
          });
          break;
        }
      }
    }
  }

  const avgGap = arr => {
    if (arr.length < 2) return null;
    let sum = 0;
    for (let i = 1; i < arr.length; i++) sum += arr[i] - arr[i - 1];
    return Math.round((sum / (arr.length - 1)) * 10) / 10;
  };

  return {
    warnings,
    edgeSims,
    typeCounts: Object.fromEntries(Object.entries(typePos).map(([k, v]) => [k, v.length])),
    typeAvgIntervals: {
      special: avgGap(typePos.special),
      fun: avgGap(typePos.fun),
      curio: avgGap(typePos.curio),
      breather: avgGap(typePos.breather),
      boss: avgGap(typePos.boss)
    }
  };
}

/**
 * Draw crisp HTML5 Canvas Multi-Series Pressure Curve (Wave Total, Peak Wave, Ranged, Burrow).
 */
function drawPressureCurveChart(cv, windowSlots) {
  if (!cv || !windowSlots.length) return;
  const ctx = cv.getContext('2d');
  const W = cv.width, H = cv.height;
  ctx.clearRect(0, 0, W, H);
  ctx.fillStyle = '#fbfbf4';
  ctx.fillRect(0, 0, W, H);

  const padL = 44, padR = 16, padT = 24, padB = 26;
  const gw = W - padL - padR, gh = H - padT - padB;
  const n = windowSlots.length;
  const maxTotal = Math.max(120, ...windowSlots.map(s => s.waveTotal || 0));
  const maxThreat = Math.max(30, ...windowSlots.map(s => Math.max(s.peakWave || 0, s.rangedCount || 0, s.burrowCount || 0)));

  // Horizontal grid lines
  ctx.strokeStyle = '#e2e6d8';
  ctx.lineWidth = 1;
  ctx.font = '10px Consolas, monospace';
  ctx.fillStyle = '#627368';
  for (let i = 0; i <= 4; i++) {
    const y = padT + (gh * i) / 4;
    ctx.beginPath(); ctx.moveTo(padL, y); ctx.lineTo(W - padR, y); ctx.stroke();
    const v = Math.round(maxTotal * (1 - i / 4));
    ctx.fillText(String(v), 6, y + 3);
  }

  const xOf = i => padL + (n === 1 ? gw / 2 : (gw * i) / (n - 1));
  const yTotal = v => padT + gh * (1 - Math.min(1, v / maxTotal));
  const yThreat = v => padT + gh * (1 - Math.min(1, v / maxThreat));

  // Bars for Ranged (orange) and Burrow (purple) threat counts
  const bw = Math.max(3, Math.min(14, (gw / Math.max(n, 1)) * 0.28));
  windowSlots.forEach((s, i) => {
    const x = xOf(i);
    if (s.rangedCount > 0) {
      const y = yThreat(s.rangedCount);
      ctx.fillStyle = 'rgba(217, 108, 42, 0.55)';
      ctx.fillRect(x - bw - 1, y, bw, padT + gh - y);
    }
    if (s.burrowCount > 0) {
      const y = yThreat(s.burrowCount);
      ctx.fillStyle = 'rgba(132, 66, 158, 0.65)';
      ctx.fillRect(x + 1, y, bw, padT + gh - y);
    }
  });

  // Polyline helper
  const drawSeries = (getter, yFn, color, width, dash = []) => {
    ctx.save();
    ctx.strokeStyle = color;
    ctx.lineWidth = width;
    ctx.setLineDash(dash);
    ctx.beginPath();
    windowSlots.forEach((s, i) => {
      const x = xOf(i), y = yFn(getter(s));
      if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
    });
    ctx.stroke();
    ctx.setLineDash([]);
    ctx.fillStyle = color;
    windowSlots.forEach((s, i) => {
      const x = xOf(i), y = yFn(getter(s));
      ctx.beginPath();
      ctx.arc(x, y, s.sourceType === 'real_frozen' ? 4.5 : 2.8, 0, Math.PI * 2);
      ctx.fill();
    });
    ctx.restore();
  };

  drawSeries(s => s.waveTotal, yTotal, '#27664e', 2.4);
  drawSeries(s => s.peakWave, yThreat, '#2c78a8', 1.8, [4, 3]);

  // X-axis level labels
  ctx.fillStyle = '#4e5f54';
  ctx.font = '10px Consolas, monospace';
  const step = n > 25 ? 5 : n > 14 ? 2 : 1;
  windowSlots.forEach((s, i) => {
    if (i % step !== 0 && i !== n - 1) return;
    ctx.fillText(s.uid, xOf(i) - 12, H - 8);
  });

  // Legend
  const lg = [
    ['怪潮总量', '#27664e'],
    ['单波峰值', '#2c78a8'],
    ['远程怪(果壳/热栗)', '#d96c2a'],
    ['遁地怪(鼹鼠)', '#84429e']
  ];
  let lx = padL;
  ctx.font = 'bold 11px "Microsoft YaHei", sans-serif';
  for (const [lbl, col] of lg) {
    ctx.fillStyle = col;
    ctx.fillRect(lx, 7, 10, 8);
    ctx.fillStyle = '#2d4036';
    ctx.fillText(lbl, lx + 14, 15);
    lx += ctx.measureText(lbl).width + 30;
  }
}

/**
 * Draw Board Economy & Tactical Space Statistics Chart (Free cells, Golden seats, Seals, Treasures).
 */
function drawSpaceStatsChart(cv, windowSlots) {
  if (!cv || !windowSlots.length) return;
  const ctx = cv.getContext('2d');
  const W = cv.width, H = cv.height;
  ctx.clearRect(0, 0, W, H);
  ctx.fillStyle = '#fbfbf4';
  ctx.fillRect(0, 0, W, H);

  const padL = 40, padR = 14, padT = 24, padB = 26;
  const gw = W - padL - padR, gh = H - padT - padB;
  const n = windowSlots.length;
  const maxFree = Math.max(60, ...windowSlots.map(s => (s.freeCells || 0) + (s.boxCells || 0) + (s.sealCount || 0)));

  ctx.strokeStyle = '#e2e6d8';
  ctx.lineWidth = 1;
  ctx.font = '10px Consolas, monospace';
  ctx.fillStyle = '#627368';
  for (let i = 0; i <= 3; i++) {
    const y = padT + (gh * i) / 3;
    ctx.beginPath(); ctx.moveTo(padL, y); ctx.lineTo(W - padR, y); ctx.stroke();
    ctx.fillText(String(Math.round(maxFree * (1 - i / 3))), 6, y + 3);
  }

  const slotW = gw / Math.max(1, n);
  const bw = Math.max(4, Math.min(22, slotW * 0.62));
  const hScale = gh / maxFree;

  windowSlots.forEach((s, i) => {
    const cx = padL + slotW * i + slotW / 2;
    const x = cx - bw / 2;
    let base = padT + gh;
    const stack = [
      [s.freeCells || 0, '#7eb57b'],
      [s.boxCells || 0, '#d89b32'],
      [s.sealCount || 0, '#8d649e']
    ];
    for (const [valN, col] of stack) {
      const bh = valN * hScale;
      ctx.fillStyle = col;
      ctx.fillRect(x, base - bh, bw, bh);
      base -= bh;
    }
    // Golden seat dot overlay
    const gy = padT + gh - Math.min(maxFree, (s.goldenSeats || 0) * 6) * hScale;
    ctx.fillStyle = '#c94322';
    ctx.beginPath();
    ctx.arc(cx, gy, 3.2, 0, Math.PI * 2);
    ctx.fill();

    const step = n > 25 ? 5 : n > 14 ? 2 : 1;
    if (i % step === 0 || i === n - 1) {
      ctx.fillStyle = '#4e5f54';
      ctx.fillText(s.uid, cx - 12, H - 8);
    }
  });

  const lg = [
    ['可部署格', '#7eb57b'],
    ['宝物占格', '#d89b32'],
    ['2粮封地', '#8d649e'],
    ['黄金位(×6刻度)', '#c94322']
  ];
  let lx = padL;
  ctx.font = 'bold 11px "Microsoft YaHei", sans-serif';
  for (const [lbl, col] of lg) {
    ctx.fillStyle = col;
    ctx.fillRect(lx, 7, 10, 8);
    ctx.fillStyle = '#2d4036';
    ctx.fillText(lbl, lx + 14, 15);
    lx += ctx.measureText(lbl).width + 28;
  }
}

function getPlannerWindowSlots() {
  if (plannerState.activeZone < 0) {
    return plannerState.slots.slice(plannerState.windowStart, plannerState.windowStart + plannerState.windowSize);
  }
  const zoneSlots = plannerState.slots.filter(s => s.zoneIndex === plannerState.activeZone);
  const maxStart = Math.max(0, zoneSlots.length - plannerState.windowSize);
  if (plannerState.windowStart > maxStart) plannerState.windowStart = maxStart;
  return zoneSlots.slice(plannerState.windowStart, plannerState.windowStart + plannerState.windowSize);
}

function openPlannerReplacePicker(globalIndex) {
  const slot = plannerState.slots[globalIndex];
  if (!slot) return;
  if (slot.locked) {
    status(`无法替换：${slot.uid} 已锁定，请先点解锁按钮。`, true);
    return;
  }
  plannerState.pickerSlotIndex = globalIndex;
  const dlg = $('plannerPickerDialog');
  const listEl = $('plannerPickerList');
  if (!dlg || !listEl) return;
  $('plannerPickerTitle').textContent = `替换 ${slot.uid}（${names[slot.region]} 第${slot.localIndex}关 · 当前：${slot.title}）`;
  renderPlannerPickerOptions('');
  dlg.showModal();
}

function renderPlannerPickerOptions(query = '') {
  const listEl = $('plannerPickerList');
  if (!listEl) return;
  listEl.replaceChildren();
  const slot = plannerState.slots[plannerState.pickerSlotIndex];
  if (!slot) return;
  const q = String(query || '').trim().toLowerCase();

  const addGroup = (heading, items, onPick) => {
    const filtered = items.filter(it => !q || it.search.includes(q));
    if (!filtered.length) return;
    listEl.append(cl(el('h4', heading), 'picker-group-head'));
    const grid = cl(el('div'), 'picker-grid');
    for (const it of filtered.slice(0, 30)) {
      const btn = cl(el('button'), 'picker-item ' + it.cls);
      btn.type = 'button';
      btn.append(el('strong', it.title), el('span', it.sub));
      btn.onclick = () => {
        onPick(it.payload);
        $('plannerPickerDialog')?.close();
      };
      grid.append(btn);
    }
    listEl.append(grid);
  };

  // 1. Real Frozen Candidates (priority!)
  const realRows = getAllBatchRows().map(x => ({
    title: `[真实] ${x.data.id} · ${names[x.data.brief.region]}`,
    sub: `${goalNames[x.data.goal?.special?.kind || x.data.brief.goal_kind]} · 族${x.data.route.family} · ${(x.data.route.mouths || []).length}口 · ${(x.data.route.lengths || []).join('/')}步`,
    cls: 'src-real',
    search: `${x.data.id} ${x.data.brief.region} ${names[x.data.brief.region]} ${x.data.route.family} ${x.data.route.family_label}`.toLowerCase(),
    payload: x.data
  }));
  addGroup('一、真实冻结候选（优先使用，来自 /api/frozen）', realRows, c => {
    pushPlannerUndo(`替换 ${slot.uid} 为真实候选 ${c.id}`);
    plannerState.slots[slot.globalIndex] = buildSlotFromRealCandidate(c, slot.globalIndex + 1, slot.zoneIndex, slot.localIndex);
    plannerState.slots[slot.globalIndex].locked = false;
    renderPlannerBoard();
    status(`已将 ${slot.uid} 替换为真实冻结候选 ${c.id}。`);
  });

  // 2. 60 Fun/Curio Design Library Roads
  const clusters = getClustersForRegion(slot.region);
  const libRoads = (typeof M45_DESIGN_CATALOGS !== 'undefined' ? M45_DESIGN_CATALOGS.roads || [] : []).map(r => ({
    title: `[设计库模拟] ${r.name} (${r.id})`,
    sub: `${r.tier === 'curio' ? '奇物' : '趣味'}${r.top20_rank ? ` Top${r.top20_rank}` : ''} · ${(r.entrances || []).length}口 · ${(r.metrics?.lengths || []).join('/')}步 · 权${r.repetition_weight}`,
    cls: 'src-lib',
    search: `${r.id} ${r.name} ${r.prototype_id} ${r.tier} ${r.category}`.toLowerCase(),
    payload: r
  }));
  addGroup('二、趣味/奇物道路设计库（模拟草案，非Godot实测）', libRoads, r => {
    pushPlannerUndo(`替换 ${slot.uid} 为设计库 ${r.id}`);
    plannerState.slots[slot.globalIndex] = buildSlotFromCatalogRoad(r, clusters[slot.localIndex % clusters.length], slot.region, slot.zoneIndex, slot.localIndex, slot.globalIndex + 1);
    renderPlannerBoard();
    status(`已将 ${slot.uid} 替换为设计库草案 ${r.name}（${r.id}）。`);
  });

  // 3. Planning Placeholder Archetypes
  const templates = [
    { key: 'normal', title: '[规划占位] 标准普通关', sub: '中压力 · 常规形状 · 待实图替换' },
    { key: 'breather', title: '[规划占位] 高压后放松关', sub: '低远程/零遁地 · 宽裕布阵舒缓节奏' },
    { key: 'outpost', title: '[规划占位] 前哨防守关', sub: '特殊目标 · 全路中段前哨保卫' },
    { key: 'counterraid', title: '[规划占位] 反攻拆窝关', sub: '特殊目标 · 双出怪口高威胁抉择' },
    { key: 'sluice', title: '[规划占位] 自动水闸关', sub: '特殊目标 · 双岸分流切换迫使换防' },
    { key: 'dual', title: '[规划占位] 双筐分防关', sub: '特殊目标 · 双独立终点防通吃' },
    { key: 'escort', title: '[规划占位] 七站护送关', sub: '特殊目标 · 跨段护车与安全距伏击' },
    { key: 'boss', title: '[规划占位] 章节首领关', sub: 'W6首领 + W7清尾高压节点' }
  ].map(t => ({ ...t, cls: 'src-slot', search: `${t.title} ${t.sub} ${t.key}`.toLowerCase(), payload: t.key }));
  addGroup('三、规划占位模板（待 DOT 生产新图后替换）', templates, key => {
    pushPlannerUndo(`替换 ${slot.uid} 为占位模板 ${key}`);
    const built = buildPlaceholderSlot(slot.zoneIndex, slot.localIndex, slot.globalIndex + 1, plannerState.zoneCounts[slot.zoneIndex]);
    if (key === 'normal' || key === 'breather' || key === 'boss') {
      built.levelType = key;
      built.goalKind = key === 'boss' ? 'boss' : 'warehouse';
    } else {
      built.levelType = 'special';
      built.goalKind = key;
    }
    if (key === 'breather') { built.pressureScore = 44; built.burrowCount = 0; built.rangedCount = Math.min(2, built.rangedCount); }
    if (key === 'boss') { built.pressureScore = Math.max(82, built.pressureScore); }
    plannerState.slots[slot.globalIndex] = built;
    renderPlannerBoard();
    status(`已将 ${slot.uid} 调整为「${key}」规划占位。`);
  });
}

function stageRoadForPlanner(road) {
  plannerState.stagedRoad = road;
  setViewMode('planner');
  status(`已将设计库道路「${road.name}」带入 300 关规划，点任意未锁定关卡的「替换」即可放入草案。`);
}

function openPlannerZoomCompare() {
  const dlg = $('plannerCompareDialog');
  const grid = $('plannerCompareGrid');
  if (!dlg || !grid) return;
  const ids = plannerState.compareIds.length >= 2
    ? plannerState.compareIds
    : getPlannerWindowSlots().slice(0, 3).map(s => s.globalIndex);
  const chosen = ids.map(i => plannerState.slots[i]).filter(Boolean);
  grid.replaceChildren();
  const realRows = getAllBatchRows();

  for (const s of chosen) {
    const card = cl(el('div'), 'cmp-card');
    const head = cl(el('div'), 'cmp-head');
    head.append(
      el('strong', `${s.uid} · ${s.title}`),
      cl(el('span', SOURCE_META[s.sourceType].label), 'pill-mini ' + SOURCE_META[s.sourceType].cls)
    );
    const cv = el('canvas');
    cv.width = 560;
    cv.height = 315;
    if (s.sourceType === 'real_frozen') {
      const c = realRows.find(x => x.data.id === s.refId)?.data;
      if (c) drawMap(cv, c, { mini: false, layers: { realScene: true, arrows: true, mouths: true, special: true }, hideSel: true, ignoreSkin: true });
    } else {
      drawCatalogRoadPreview(cv, { paths: s.paths, home: { cell: s.roadCells[s.roadCells.length - 1] } }, {
        region: s.region,
        clusterColor: REGION_COLORS[s.region],
        sourceBadge: SOURCE_META[s.sourceType].label,
        sourceBadgeColor: s.sourceType === 'library_proto' ? '#8c5319' : '#4a5c5e'
      });
    }
    const stats = cl(el('div'), 'cmp-stats');
    [
      ['类型 / 机制', `${LEVEL_TYPE_META[s.levelType]?.label || s.levelType} · ${goalNames[s.goalKind] || s.goalKind}`],
      ['形状 / 口数 / 仓向', `${s.family} · ${s.mouths}口 · ${FACING_ZH[s.homeFacing] || s.homeFacing}`],
      ['路长 / 折返', `${s.lengths.join('/')}步 · 弯${s.turns}`],
      ['景群主题', s.clusterTheme],
      ['怪潮(总/远/遁)', `${s.waveTotal} / 远${s.rangedCount} / 遁${s.burrowCount}`],
      ['空/金/封/宝', `${s.freeCells} / 金${s.goldenSeats} / 封${s.sealCount} / 宝${s.boxCells}`]
    ].forEach(([k, v]) => {
      const b = el('div');
      b.append(el('span', k), el('b', v));
      stats.append(b);
    });
    card.append(head, cv, stats);
    grid.append(card);
  }
  dlg.showModal();
}

function buildPlannerExportJson() {
  const realN = plannerState.slots.filter(s => s.sourceType === 'real_frozen').length;
  const libN = plannerState.slots.filter(s => s.sourceType === 'library_proto').length;
  const slotN = plannerState.slots.filter(s => s.sourceType === 'plan_slot').length;
  const allAnalysis = analyzePlannerWindow(plannerState.slots);
  return {
    schema: 'm45-300level-pacing-plan/1.0',
    exported_at: new Date().toISOString(),
    draft_only: true,
    formal_300_written: false,
    note: '独立 300 关整体节奏规划草案（不写入正式 300 关表；真实候选、设计库模拟与规划占位明确区分；不代表 Godot 实战通过）。',
    zone_counts: plannerState.zoneCounts,
    total_levels: plannerState.slots.length,
    provenance_summary: {
      real_frozen: realN,
      library_proto: libN,
      plan_slot: slotN
    },
    pacing_config: plannerState.config,
    global_warnings_count: allAnalysis.warnings.length,
    global_warnings_sample: allAnalysis.warnings.slice(0, 60),
    slots: plannerState.slots.map(s => ({
      uid: s.uid,
      zone: REGION_ORDER[s.zoneIndex],
      local_index: s.localIndex,
      source_type: s.sourceType,
      locked: s.locked,
      ref_id: s.refId,
      qid: s.qid,
      title: s.title,
      level_type: s.levelType,
      goal_kind: s.goalKind,
      family: s.family,
      mouths: s.mouths,
      home_facing: s.homeFacing,
      lengths: s.lengths,
      turns: s.turns,
      cluster_theme: s.clusterTheme,
      cluster_id: s.clusterId,
      wave_total: s.waveTotal,
      peak_wave: s.peakWave,
      ranged_count: s.rangedCount,
      burrow_count: s.burrowCount,
      free_cells: s.freeCells,
      golden_seats: s.goldenSeats,
      seal_count: s.sealCount,
      box_cells: s.boxCells,
      has_large_treasure: s.hasLargeTreasure,
      pressure_score: s.pressureScore
    }))
  };
}

function exportPlannerJson() {
  const payload = buildPlannerExportJson();
  const stamp = new Date().toISOString().slice(0, 19).replace(/[:T]/g, '-');
  downloadFile(`m45-300level-plan-${stamp}.json`, JSON.stringify(payload, null, 2), 'application/json');
  status(`已独立导出 300 关规划 JSON（共 ${payload.total_levels} 关，未写入正式关表）。`);
  return payload;
}

function exportPlannerAuditReport() {
  const payload = buildPlannerExportJson();
  const stamp = new Date().toISOString().slice(0, 19).replace(/[:T]/g, '-');
  const lines = [
    '# 《守住萝卜田》300 关整体节奏规划审核报告（独立草案）',
    '',
    `导出时间：${new Date().toLocaleString()} · 总关数：${payload.total_levels}（各区：${payload.zone_counts.join('/')}）`,
    `数据来源明示：**真实冻结候选 ${payload.provenance_summary.real_frozen} 关** · **设计库模拟草案 ${payload.provenance_summary.library_proto} 关** · **规划占位 ${payload.provenance_summary.plan_slot} 关**（未写入正式300关，不冒充Godot实战验收）。`,
    '',
    '## 一、六区节奏概览',
    '| 区域 | 关数 | 真实/模拟/占位 | 普通/特殊/趣味/奇物/放松/首领 | 平均怪量(远程/遁地) | 预警数 |',
    '|---|---:|---|---|---|---|'
  ];
  for (let zi = 0; zi < 6; zi++) {
    const zs = plannerState.slots.filter(s => s.zoneIndex === zi);
    const an = analyzePlannerWindow(zs);
    const rN = zs.filter(s => s.sourceType === 'real_frozen').length;
    const lN = zs.filter(s => s.sourceType === 'library_proto').length;
    const pN = zs.filter(s => s.sourceType === 'plan_slot').length;
    const avgW = zs.length ? Math.round(zs.reduce((a, b) => a + b.waveTotal, 0) / zs.length) : 0;
    const avgR = zs.length ? Math.round(zs.reduce((a, b) => a + b.rangedCount, 0) / zs.length * 10) / 10 : 0;
    const avgB = zs.length ? Math.round(zs.reduce((a, b) => a + b.burrowCount, 0) / zs.length * 10) / 10 : 0;
    const tc = an.typeCounts;
    lines.push(`| ${ZONE_META[zi].name} | ${zs.length} | ${rN}/${lN}/${pN} | ${tc.normal}/${tc.special}/${tc.fun}/${tc.curio}/${tc.breather}/${tc.boss} | ${avgW} (远${avgR}/遁${avgB}) | ${an.warnings.length} |`);
  }
  lines.push('', '## 二、当前节奏与重复预警（前 40 条）');
  const allAn = analyzePlannerWindow(plannerState.slots);
  if (!allAn.warnings.length) lines.push('- 当前规划未触发重复或节奏预警。');
  else allAn.warnings.slice(0, 40).forEach(w => lines.push(`- **[${w.kind}]** ${w.text}`));

  const md = lines.join('\n') + '\n';
  downloadFile(`m45-300level-audit-${stamp}.md`, md, 'text/markdown; charset=utf-8');
  status('已独立导出 300 关审核报告 Markdown。');
  return md;
}

function importPlannerJson(parsed) {
  if (!parsed || !Array.isArray(parsed.slots) || !parsed.slots.length) {
    throw Error('无效的 300 关规划 JSON（缺少 slots 数组）');
  }
  pushPlannerUndo('导入规划JSON');
  if (Array.isArray(parsed.zone_counts) && parsed.zone_counts.length === 6) {
    plannerState.zoneCounts = parsed.zone_counts.map(Number);
  }
  if (parsed.pacing_config && typeof parsed.pacing_config === 'object') {
    plannerState.config = { ...plannerState.config, ...parsed.pacing_config };
  }
  const realRows = getAllBatchRows();
  plannerState.slots = parsed.slots.map((raw, i) => {
    const zi = Math.max(0, REGION_ORDER.indexOf(raw.zone));
    if (raw.source_type === 'real_frozen') {
      const c = realRows.find(x => x.data.id === raw.ref_id)?.data;
      if (c) {
        const built = buildSlotFromRealCandidate(c, i + 1, zi, raw.local_index || (i + 1));
        built.locked = Boolean(raw.locked);
        return built;
      }
    }
    const base = buildPlaceholderSlot(zi, raw.local_index || (i + 1), i + 1, plannerState.zoneCounts[zi] || 50);
    return {
      ...base,
      uid: raw.uid || `L${String(i + 1).padStart(3, '0')}`,
      globalIndex: i,
      zoneIndex: zi,
      localIndex: raw.local_index || (i + 1),
      sourceType: raw.source_type === 'real_frozen' ? 'plan_slot' : (raw.source_type || 'plan_slot'),
      locked: Boolean(raw.locked),
      refId: raw.ref_id || base.refId,
      qid: raw.qid || base.qid,
      title: raw.title || base.title,
      levelType: raw.level_type || base.levelType,
      goalKind: raw.goal_kind || base.goalKind,
      family: raw.family || base.family,
      mouths: raw.mouths ?? base.mouths,
      homeFacing: raw.home_facing || base.homeFacing,
      lengths: Array.isArray(raw.lengths) ? raw.lengths : base.lengths,
      turns: raw.turns ?? base.turns,
      clusterTheme: raw.cluster_theme || base.clusterTheme,
      clusterId: raw.cluster_id || base.clusterId,
      waveTotal: raw.wave_total ?? base.waveTotal,
      peakWave: raw.peak_wave ?? base.peakWave,
      rangedCount: raw.ranged_count ?? base.rangedCount,
      burrowCount: raw.burrow_count ?? base.burrowCount,
      freeCells: raw.free_cells ?? base.freeCells,
      goldenSeats: raw.golden_seats ?? base.goldenSeats,
      sealCount: raw.seal_count ?? base.sealCount,
      boxCells: raw.box_cells ?? base.boxCells,
      hasLargeTreasure: Boolean(raw.has_large_treasure),
      pressureScore: raw.pressure_score ?? base.pressureScore
    };
  });
  plannerState.initialized = true;
  renderPlannerBoard();
  return plannerState.slots.length;
}

function renderPlannerBoard() {
  const board = $('plannerBoard');
  if (!board || board.hidden) return;
  const t0 = performance.now();
  if (!plannerState.initialized) buildDefault300Plan(false);

  const realRows = getAllBatchRows();
  const realCount = plannerState.slots.filter(s => s.sourceType === 'real_frozen').length;
  const libCount = plannerState.slots.filter(s => s.sourceType === 'library_proto').length;
  const slotCount = plannerState.slots.filter(s => s.sourceType === 'plan_slot').length;
  const totalLevels = plannerState.slots.length;

  // 1. Provenance Banner & Undo/Redo buttons
  if ($('plannerProvenance')) {
    $('plannerProvenance').textContent = `当前独立规划草案共 ${totalLevels} 关：真实冻结候选 ${realCount} 关 · 设计库模拟草案 ${libCount} 关 · 规划占位 ${slotCount} 关（不写入正式300关；模拟/占位不冒充Godot实战验收）`;
  }
  if ($('plannerUndo')) $('plannerUndo').disabled = plannerState.undoStack.length === 0;
  if ($('plannerRedo')) $('plannerRedo').disabled = plannerState.redoStack.length === 0;
  if ($('plannerCompareBtn')) $('plannerCompareBtn').textContent = `放大对比 (${plannerState.compareIds.length || '前3关'})`;

  // 2. Six-Zone Tab Bar (with per-zone counts)
  const zBar = $('plannerZoneTabs');
  if (zBar) {
    zBar.replaceChildren();
    ZONE_META.forEach((zm, zi) => {
      const zSlots = plannerState.slots.filter(s => s.zoneIndex === zi);
      const zReal = zSlots.filter(s => s.sourceType === 'real_frozen').length;
      const b = cl(el('button', `${zm.short}(${zSlots.length}关·真${zReal})`), 'mode-btn' + (plannerState.activeZone === zi ? ' on' : ''));
      b.type = 'button';
      b.dataset.zoneIdx = String(zi);
      b.onclick = () => {
        plannerState.activeZone = zi;
        plannerState.windowStart = 0;
        renderPlannerBoard();
      };
      zBar.append(b);
    });
    const allBtn = cl(el('button', `全${totalLevels}关连贯`), 'mode-btn' + (plannerState.activeZone === -1 ? ' on' : ''));
    allBtn.type = 'button';
    allBtn.onclick = () => { plannerState.activeZone = -1; plannerState.windowStart = 0; renderPlannerBoard(); };
    zBar.append(allBtn);
  }

  const windowSlots = getPlannerWindowSlots();
  const analysis = analyzePlannerWindow(windowSlots);
  const scopeCount = plannerState.activeZone < 0 ? plannerState.slots.length : plannerState.slots.filter(s => s.zoneIndex === plannerState.activeZone).length;
  if ($('plannerWindowLabel')) {
    const first = windowSlots[0]?.uid || '—', last = windowSlots[windowSlots.length - 1]?.uid || '—';
    const zTitle = plannerState.activeZone < 0 ? '全六区连贯视图' : ZONE_META[plannerState.activeZone].name;
    $('plannerWindowLabel').textContent = `${zTitle} · 当前窗口 ${first}–${last}（显示 ${windowSlots.length} / ${scopeCount} 关）`;
  }

  // 3. Interval & Cadence KPI Strip
  const kpiHost = $('plannerKpis');
  if (kpiHost) {
    kpiHost.replaceChildren();
    const tc = analysis.typeCounts;
    const iv = analysis.typeAvgIntervals;
    const avgFree = windowSlots.length ? Math.round(windowSlots.reduce((s, x) => s + x.freeCells, 0) / windowSlots.length) : 0;
    const avgGold = windowSlots.length ? (windowSlots.reduce((s, x) => s + x.goldenSeats, 0) / windowSlots.length).toFixed(1) : '0';
    const largeN = windowSlots.filter(x => x.hasLargeTreasure).length;
    const errN = analysis.warnings.filter(w => w.severity === 'error').length;
    [
      ['当前窗口构成', `普通${tc.normal} · 特殊${tc.special} · 趣味${tc.fun} · 奇物${tc.curio} · 放松${tc.breather} · 首领${tc.boss}`],
      ['各类关卡平均间隔', `特殊 ${iv.special ?? '—'}关 · 趣味 ${iv.fun ?? '—'}关 · 放松 ${iv.breather ?? '—'}关 · 首领 ${iv.boss ?? '—'}关`],
      ['空间 / 黄金位 / 大宝', `均空${avgFree}格 · 均金位${avgGold} · 含4格大宝 ${largeN}/${windowSlots.length}`],
      ['重复与节奏预警', `${analysis.warnings.length} 条（高危红警 ${errN} 条）`]
    ].forEach(([k, v]) => {
      const card = cl(el('div'), 'synth-kpi');
      card.append(el('span', k), el('b', v));
      kpiHost.append(card);
    });
  }

  // 4. Visual Cadence Ribbon (Color-coded level type bar across window)
  const cadenceHost = $('plannerCadenceStrip');
  if (cadenceHost) {
    cadenceHost.replaceChildren();
    windowSlots.forEach(s => {
      const meta = LEVEL_TYPE_META[s.levelType] || LEVEL_TYPE_META.normal;
      const chip = cl(el('button'), 'cadence-pip ' + SOURCE_META[s.sourceType].cls);
      chip.type = 'button';
      chip.style.borderTopColor = meta.color;
      chip.style.background = meta.bg;
      chip.title = `${s.uid} ${s.title} · ${meta.label} · ${SOURCE_META[s.sourceType].label} · 压力${s.pressureScore}`;
      chip.append(el('b', s.uid.slice(1)), el('span', meta.label.slice(0, 2)));
      chip.onclick = () => {
        plannerState.selectedLevelIdx = s.globalIndex;
        renderPlannerSlotDetail();
      };
      cadenceHost.append(chip);
    });
  }

  // 5. Render Pressure Curve & Space Stats Charts
  drawPressureCurveChart($('plannerPressureCanvas'), windowSlots);
  drawSpaceStatsChart($('plannerSpaceCanvas'), windowSlots);

  // 6. Real-Time Repetition & Pacing Warnings Panel
  const warnHost = $('plannerWarnings');
  if (warnHost) {
    warnHost.replaceChildren();
    if (!analysis.warnings.length) {
      warnHost.append(cl(el('p', '✓ 当前窗口未发现路线高重合、同族冷却不足、景群连重或连续高压缺放松问题。'), 'tiny-note'));
    } else {
      for (const w of analysis.warnings.slice(0, 18)) {
        const row = cl(el('button'), 'risk-item ' + (w.severity === 'error' ? '' : 'risk-info'));
        row.type = 'button';
        const d = el('div');
        d.append(el('strong', w.kind), el('span', w.text));
        row.append(d, cl(el('span', '定位'), 'risk-loc'));
        row.onclick = () => {
          plannerState.selectedLevelIdx = w.slots[0];
          if (w.slots.length >= 2) {
            plannerState.compareIds = w.slots.slice(0, 2);
            openPlannerZoomCompare();
          } else {
            renderPlannerSlotDetail();
          }
        };
        warnHost.append(row);
      }
    }
  }

  // 7. Consecutive Level Thumbnail Cards Strip (with inline similarity connector & direct edit controls!)
  const strip = $('plannerCards');
  if (strip) {
    strip.replaceChildren();
    windowSlots.forEach((s, wi) => {
      const card = cl(el('div'), `plan-card ${SOURCE_META[s.sourceType].cls}${s.locked ? ' is-locked' : ''}${plannerState.selectedLevelIdx === s.globalIndex ? ' is-selected' : ''}`);
      const head = cl(el('div'), 'plan-card-head');
      const leftH = cl(el('div'), 'inline-tools');
      leftH.append(
        el('strong', s.uid),
        cl(el('span', SOURCE_META[s.sourceType].label), 'pill-mini ' + SOURCE_META[s.sourceType].cls),
        cl(el('span', LEVEL_TYPE_META[s.levelType]?.label || s.levelType), 'pill-mini')
      );
      const cmpChk = el('input');
      cmpChk.type = 'checkbox';
      cmpChk.title = '勾选加入放大对比（最多4关）';
      cmpChk.checked = plannerState.compareIds.includes(s.globalIndex);
      cmpChk.onchange = () => {
        if (cmpChk.checked) {
          if (plannerState.compareIds.length >= 4) plannerState.compareIds.shift();
          plannerState.compareIds.push(s.globalIndex);
        } else {
          plannerState.compareIds = plannerState.compareIds.filter(x => x !== s.globalIndex);
        }
        if ($('plannerCompareBtn')) $('plannerCompareBtn').textContent = `放大对比 (${plannerState.compareIds.length || '前3关'})`;
      };
      head.append(leftH, cmpChk);

      const cv = el('canvas');
      cv.width = 256;
      cv.height = 144;
      cv.onclick = () => { plannerState.selectedLevelIdx = s.globalIndex; renderPlannerSlotDetail(); renderPlannerBoard(); };
      if (s.sourceType === 'real_frozen') {
        const c = realRows.find(x => x.data.id === s.refId)?.data;
        if (c) drawMap(cv, c, { mini: true });
      } else {
        drawCatalogRoadPreview(cv, { paths: s.paths, home: { cell: s.roadCells[s.roadCells.length - 1] } }, {
          region: s.region,
          clusterColor: REGION_COLORS[s.region],
          sourceBadge: SOURCE_META[s.sourceType].label,
          sourceBadgeColor: s.sourceType === 'library_proto' ? '#8c5319' : '#4a5c5e'
        });
      }

      const info = cl(el('div'), 'plan-card-meta');
      info.append(
        el('div', `${s.title} · 族${s.family}`),
        el('div', `${s.mouths}口 · ${FACING_ZH[s.homeFacing] || s.homeFacing} · ${s.lengths.join('/')}步 · 弯${s.turns}`),
        el('div', `景：${s.clusterTheme}`),
        el('div', `怪${s.waveTotal}(远${s.rangedCount}/遁${s.burrowCount}) · 空${s.freeCells}/金${s.goldenSeats}/封${s.sealCount}/宝${s.boxCells}`)
      );

      if (wi > 0) {
        const edgeSim = analysis.edgeSims[wi - 1] || 0;
        const simPill = cl(el('div', `较上关路重合 ${Math.round(edgeSim * 100)}%`), 'plan-edge-sim' + (edgeSim >= plannerState.config.simWarnThreshold ? ' warn' : ''));
        info.append(simPill);
      }

      const acts = cl(el('div'), 'plan-card-actions');
      const bPrev = cl(el('button', '◀'), 'mini-act');
      bPrev.type = 'button';
      bPrev.title = '与上一关互换顺序';
      bPrev.disabled = s.locked || s.globalIndex <= 0;
      bPrev.onclick = () => swapPlannerSlots(s.globalIndex, s.globalIndex - 1, '前移关卡');

      const bNext = cl(el('button', '▶'), 'mini-act');
      bNext.type = 'button';
      bNext.title = '与下一关互换顺序';
      bNext.disabled = s.locked || s.globalIndex >= plannerState.slots.length - 1;
      bNext.onclick = () => swapPlannerSlots(s.globalIndex, s.globalIndex + 1, '后移关卡');

      const bRep = cl(el('button', '替换'), 'mini-act');
      bRep.type = 'button';
      bRep.disabled = s.locked;
      bRep.onclick = () => openPlannerReplacePicker(s.globalIndex);

      const bLock = cl(el('button', s.locked ? '🔒' : '🔓'), 'mini-act');
      bLock.type = 'button';
      bLock.title = s.locked ? '已锁定，点击解锁' : '点击锁定此关位置';
      bLock.onclick = () => toggleLockPlannerSlot(s.globalIndex);

      acts.append(bPrev, bNext, bRep, bLock);
      if (s.sourceType === 'real_frozen') {
        const bOpen = cl(el('button', '精审'), 'mini-act');
        bOpen.type = 'button';
        bOpen.onclick = () => jumpToBatchCandidate(s.qid, s.refId);
        acts.append(bOpen);
      }
      card.append(head, cv, info, acts);
      strip.append(card);
    });
  }

  renderPlannerSlotDetail();
  st.perf.plannerRenderMs = Number((performance.now() - t0).toFixed(2));
}

function renderPlannerSlotDetail() {
  const host = $('plannerSlotDetail');
  if (!host) return;
  host.replaceChildren();
  const s = plannerState.slots[plannerState.selectedLevelIdx] || getPlannerWindowSlots()[0];
  if (!s) return;
  const prov = SOURCE_META[s.sourceType];
  host.append(
    el('strong', `选中关卡逐波详情 · ${s.uid} ${s.title} [${prov.label} · ${LEVEL_TYPE_META[s.levelType]?.label}]`),
    el('div', `区域：${names[s.region]} · 景群：${s.clusterTheme} · 入口 ${s.mouths} 口 · 仓向 ${FACING_ZH[s.homeFacing] || s.homeFacing} · 路长 ${s.lengths.join('/')} 步 · 拐点 ${s.turns} · 空 ${s.freeCells} 格 / 黄金位 ${s.goldenSeats} / 封格 ${s.sealCount} / 宝物占 ${s.boxCells} 格${s.hasLargeTreasure ? '(含4格大宝)' : '(全小件)'}`),
    el('div', `逐波数量与威胁（${s.sourceType === 'real_frozen' ? '真实冻结波表' : '规划草案估算，非实测'}）：` +
      (s.perWave || []).map(w => `W${w.wave}:${w.count}只(远${w.ranged}/遁${w.burrow})`).join(' ｜ '))
  );
}


/* ===== MODULE: 05e_m67_production.js ===== */
/* M6/M7 production wall. Render real frozen records only; don't turn planner placeholders into playable maps. */
const m67={rows:[],filtered:[],selected:new Set(),queue:[],active:0,canvases:new Map(),observer:null,detail:null,generation:0};
function m67Btn(label,action){const b=el('button',label);b.type='button';b.onclick=action;return b;}
function m67Meta(s){$('m67Status').textContent=s;}
const m67Difficulty={teaching:'教学',normal:'常规',relief:'轻松',tactical:'战术',challenge:'挑战',manual_challenge:'手操挑战',boss:'首领'};
function m67RowText(r){
 return [r.id, names[r.region] || '区域待定',goalNames[r.kind] || ({harvest:"订单收获",survive:"守住仓库"})[r.kind] || r.kind || '目标待定',m67Difficulty[r.difficulty] || r.difficulty || '难度待定'].join(' · ');
}
async function openM67(){
 if(!$('m67Board').open)$('m67Board').showModal();
 try{
  const m=await api('m67/list');m67.rows=m.rows;opts("m67SavedBatch",(m.checkpoints||[]).map(x=>[x.event_id,x.label+" · "+new Date(Number(x.event_id.slice(0,-6))).toLocaleString()]));
  $('m67Count').textContent=m.registered+' / '+m.slots+' 已生产注册；不是实战通过数';
  m67Meta(m.scope==='review only; no formal campaign writes'?'隔离源 · 不写正式关表 · 不启动 Godot':'隔离审核');
  renderM67Wall();
 }catch(e){m67Meta('读取失败：'+e.message);}
}
function m67Filters(){
 const region=$('m67Region').value, mech=$('m67Kind').value, size=+$('m67Span').value;
 const first=Math.max(1,Math.min(300,Number($('m67First').value)||1)),last=Math.min(300,first+size-1);
 const fun=$('m67Fun').checked, verdict=$('m67Verdict').value;
 return m67.rows.filter(r=>+r.id.slice(1)>=first && +r.id.slice(1)<=last && (!region || r.region===region) && (!mech || r.kind===mech) && (!fun || r.fun) && (!verdict || (verdict==='pending' ? !(r.current_notes||[]).length : (r.current_notes||[]).some(n=>n.verdict===verdict))));
}
function renderM67Wall(){
 m67.generation++;m67.observer?.disconnect();m67.queue=[];m67.canvases.clear();
 m67.filtered=m67Filters();
 const wall=$('m67Wall');wall.replaceChildren();
 $('m67Display').textContent='筛选 '+m67.filtered.length+' 关；选择最多四张进行实景并排对比';
 const marker=$('m67Blind').checked;
 m67.observer=new IntersectionObserver(entries=>{
  for(const entry of entries){if(!entry.isIntersecting)continue;const r=entry.target._m67row;
   m67.observer.unobserve(entry.target); if(!r||r.source==='planned_only')continue;
   m67.queue.push({row:r, cv:entry.target, stamp:m67.generation});
  } drainM67();
 },{root:$('m67Scroll'),rootMargin:'160px'});
 for(const r of m67.filtered){
  const card=cl(el('article'),'m67-card');
  const title=el('strong',marker?'地图 '+String(wall.children.length+1).padStart(3,'0'):m67RowText(r));
  if(r.source==='planned_only'){
   card.append(title,cl(el('div','规划占位 · 尚无生产候选'),'m67-placeholder'));
  }else{
   const cv=el('canvas');cv.width=288;cv.height=162;cv._m67row=r;cv.classList.add('m67-pending-image');cv.title='真实冻结图 · 点击详情';
   cv.onclick=()=>m67OpenDetail(r);card.append(title,cv);
   const line=marker?'无标题盲看 · 隔离实景':(r.source==='review_branch'?'审图分支（非主索引）':'已生产')+' · '+r.wave_count+' 波 / '+r.wave_totals.join('/')+' 只';
   card.append(el('small',line));
   if(!marker && r.road_nearest?.length)card.append(el('small','道路近似 '+r.road_nearest[0].id+' · '+Math.round(r.road_nearest[0].score*100)+'%（待人工判断）'));
   if(!marker && r.tactical_screen?.nearest_id)card.append(el('small','战术参照 '+r.tactical_screen.nearest_id+' · '+Math.round(100*(r.tactical_screen.tactical_similarity||0))+'%'));
   if(!marker && r.source!=='review_branch')card.append(el('small','相同景物组合 '+r.same_scene+' 张 · 相同逐波阵容 '+r.same_composition+' 张'));
   if(!marker && r.notes?.length)card.append(cl(el('small','人审记录 '+r.notes.length+' 条 · 本版 '+(r.current_notes?.at(-1)?.verdict||'待审')),'m67-note-tag'));
   const cmp=el('input');cmp.type='checkbox';cmp.checked=m67.selected.has(r.id);
   cmp.onchange=()=>{if(cmp.checked && m67.selected.size>=4){cmp.checked=false;return m67Meta('最多并排四张实图');}
      if(cmp.checked)m67.selected.add(r.id);else m67.selected.delete(r.id);};
   const lbl=el('label',' 对比');lbl.prepend(cmp);
   card.append(lbl,m67Btn('详情',()=>m67OpenDetail(r)));
   m67.observer.observe(cv);
  } wall.append(card);
 }
 if(!m67.filtered.length)wall.append(el('p','暂无匹配关卡'));
}
async function drainM67(){
 while(m67.active<4 && m67.queue.length){
  const req=m67.queue.shift();if(req.stamp!==m67.generation)continue;m67.active++;
  (async()=>{
    try{
      const x=await api('m67/thumb?g='+req.row.id+(req.row.revision?'&revision='+encodeURIComponent(req.row.revision):''));
      if(req.stamp===m67.generation && req.cv.isConnected){
        m67.canvases.set(req.cv,x.data);drawM67(req.cv,x.data);
      }
    }catch(e){if(req.cv.isConnected){req.cv.title=e.message;req.cv.replaceWith(el('small','读取失败：'+e.message));}}
    finally{m67.active--;drainM67();}
  })();
 }
}
function drawM67(cv,data){cv.classList.remove('m67-pending-image');drawMap(cv,data,{mini:true,blindMode:$('m67Blind').checked,layers:{realScene:true,arrows:!$('m67Blind').checked,mouths:!$('m67Blind').checked,special:!$('m67Blind').checked}});}
function repaintM67(){
 if(!$('m67Board')?.open)return;
 for(const [cv,d] of m67.canvases){
  if(!cv.isConnected){m67.canvases.delete(cv);continue;}
  const vis=cv.getBoundingClientRect(),frame=$('m67Scroll').getBoundingClientRect();
  if(vis.bottom>=frame.top-180 && vis.top<=frame.bottom+180)drawM67(cv,d);
 }
}
function m67Details(host,title,data){if(data==null)return;const node=detail(title,data);node.classList.add('m67-data');host.append(node);}
async function m67Detail(g,rev=null){
 const profile=$('m67Profile').value;
 const d=await api('m67/item',{level:g,profile,revision:rev});
 const host=$('m67Detail');host.hidden=false;host.replaceChildren();
 const row=d.candidate||{};
 host.append(el('h2',m67RowText(row)),el('small','候选 '+row.candidate_id+' · '+(d.registered?'生产索引':'审图分支，不覆盖主线')+' · '+profile+'档'));
 const cv=el('canvas');cv.width=960;cv.height=540;host.append(cv);m67.canvases.set(cv,d.data);drawM67(cv,d.data);
 host.append(el('p','实际逐波：'+(row.wave_totals||[]).join(' / ')+'；封地 '+(row.seals||[]).join('、')+'；优势格 '+(row.advantages||[]).join('、')));
 if(d.command){host.append(el('small','单独试玩须先关闭所有 Godot；以下仅复制命令'), el('code',d.command));}
 else host.append(el('p','尚无可用运行签名：'+(d.unverified_reason||'待集成')));
 // M9 has a separate signed runtime/receipt domain. Keep the historic review edits
 // below tied ONLY to M67. A branch review must not appear to launch as M9.
 if(!rev){
   const area=el('section');host.append(area);
   const arm=el('select');
   for(const [value,label] of [['base','M9 默认1/2/3方向'],['early','M9 G031起双核心对照']]){
     const opt=el('option',label);opt.value=value;arm.append(opt);
   }
   const panel=el('section');area.append(arm,m67Btn('查看 M9 隔离运行签名',async()=>{
     try{
       const m9=await api('m9/item',{level:g,profile,early_dual:arm.value==='early'});
       if(!panel.isConnected)return;
       const rules=m9.m9, q=m9.candidate;
       panel.replaceChildren(el('h3','M9 · 只读对照 · '+profile+'档'),
         el('p',m9.old_wave_count+' → '+q.wave_count+' 波；实际逐波 '+q.wave_totals.join(' / ')+'；方向容量 '+rules.route_capacity+'；萝卜猫 '+m9.native.actors.claude.cost+' 粮；进化 4+4 粮'),
         el('p','计划选牌：'+(rules.offer_waves.join('、')||'无')+'（实际需有合法伙伴）'),
         el('small','单独试玩请先关闭 Godot：'),el('code',m9.command));
       const map=el('canvas');map.width=960;map.height=540;panel.append(map);m67.canvases.set(map,m9.data);drawM67(map,m9.data);
       m67Details(panel,'M9 生效签名与养成／候选约束',{effective_id:m9.effective_id,runtime:rules,actors:m9.native.actors});
       m67Details(panel,'M9 实际预定队列和特殊目标',{wave_counts:q.wave_counts,goal:m9.data.goal,wave:m9.data.wave});
       m67Details(panel,'M9 独立匹配引擎回执（历史未复用、非人工胜率）',m9.receipts);
     }catch(e){if(panel.isConnected)panel.replaceChildren(el('p','M9 签名读取失败：'+e.message));}
   }),panel);
 }
 const r=d.receipts||{};
 const ordered=[['常规自动','routine'],['挑战专项','challenge'],['资源停滞解困：付费/重开（不计胜率）','resource_recovery'],['成长档对照','growth'],['订单专项成长档 A/D（非 C 胜率）','order_budget'],['故意失守','intentional'],['人工富粮压力','pressure'],['原生窗口','native'],['引擎实载（原判定，非通关）','engine_load'],['模型加载/队列','qualification'],['历史/不匹配回执（绝不算当前成绩）','historic'],['未分类','unmatched']];
 for(const [title,key] of ordered){
   const runs=r[key]||[], wins=runs.filter(x=>x.outcome==='victory').length, losses=runs.filter(x=>x.outcome==='defeat').length, stalls=runs.filter(x=>x.outcome==='resource_stalled').length, other=runs.filter(x=>x.outcome&&!['victory','defeat','resource_stalled'].includes(x.outcome)).length;
   host.append(el('div',title+'：'+(runs.length?runs.length+' 条'+(wins+losses+stalls+other?' · '+wins+'胜/'+losses+'负'+(stalls?' / '+stalls+'资源停滞（非失败）':'')+(other?' / '+other+'未终局或待验证':''):''):'未验')));
   if(runs.length){
     if(key==='challenge'||key==='order_budget'||key==='historic'){
       const namesByFixture={m67_counterstrategy:'机制专项反制',m67_boss_counterstrategy:'首领专项反制',m67_generic_counterstrategy:'通用合法 C 策略专项',m67_support_counterstrategy:'定向正常粮战术（随机候选、无注粮）',m67_order_counterstrategy:'订单正常粮专项',m67_authored_order_recovery:'终波订单正常粮专项（漏交重试独立）',m67_fixed_counterstrategy:'逐图固定合法战术专项',m67_raid_counterstrategy:'反攻正常粮专项（真实撤援与入场）'},groups=new Map();
       for(const rr of runs.filter(x=>x.fixture&&['challenge','order_budget'].includes(x.category))){
         const label=(namesByFixture[rr.fixture]||rr.fixture)+' / '+(rr.group||'独立版本')+(rr.plan_file?' / '+rr.plan_file:'');
         if(!groups.has(label))groups.set(label,[]);
         groups.get(label).push(rr);
       }
       for(const [label,items] of groups){
         const w=items.filter(x=>x.outcome==='victory').length,l=items.filter(x=>x.outcome==='defeat').length, stall=items.filter(x=>x.outcome==='resource_stalled').length, pending=items.filter(x=>x.outcome&&!['victory','defeat','resource_stalled'].includes(x.outcome)).length;
         host.append(el('small',(key==='historic'?'历史 · ':'专项 · ')+label+'：'+w+'胜/'+l+'负'+(stall?' / '+stall+'资源停滞':'')+(pending?' / '+pending+'未终局或待验证':'')+'（'+items.length+' 条，非普通策略）'));
       }
     }
     for(const rr of runs.filter(x=>x.raid_observation)){
       m67Details(host,'反攻 '+rr.strategy+'：真实撤援/入场进度'+(rr.raid_observation.dispatch_observed?'':'（该局尚未触发拆窝）'),rr.raid_observation);
     }
     const paired=runs.find(x=>x.authored_order_resolution);
     if(paired)m67Details(host,(key==='historic'?'历史 · ':'当前 · ')+'正常订单合法胜 + 独立原战术闭合漏交重试（重试不计胜场）',paired.authored_order_resolution);
     for(const rr of runs.filter(x=>x.category==='resource_recovery')){
       const z=rr.recovery?.recovery||rr.recovery||{};
       host.append(el('small',(key==='historic'?'历史 · ':'独立解困 · ')+(rr.recovery_kind||'资源停滞')+(z.paid?' · 实际支付 '+z.paid+' 金币':'')+(z.success||rr.retry_witness_pass?' · 独立恢复验证成功':' · 未证明成功')+'；不算普通战斗胜局。'));
     }
     const resolutions=runs.filter(x=>x.qualification_resolution);
     for(const rr of resolutions){
       const p=rr.qualification_resolution;
       const kinds=[];
       if(p.observed_switch_waves?.length)kinds.push('晚切闸独立补证');
       if(p.direct_tail_witness?.length)kinds.push('直接来敌尾时重核');
       if(p.order_retry_resolution)kinds.push('终波订单漏交重试独立补证');
       const label=kinds.join(' / ')||'独立资格证据';
       host.append(el('small',(rr.matched_current?label+'通过':'历史 '+label+'，不计当前')+'；原资格失败证据仍保留。'));
       m67Details(host,label+'：原失败与补证依据（非通关）',{...p,original_gate_failures:rr.original_gate_failures});
     }
     m67Details(host,title+' 原始回执与有效判定',runs);
   }
 }
 m67Details(host,'运行签名与成长档／可招募伙伴', {effective_id:d.effective_id,runtime:d.runtime});
 m67Details(host,'逐波敌种、时刻及实际目标', {wave_counts:row.wave_counts,wave_family:row.wave_family,waves_sha:row.waves_sha,wave:d.data.wave,goal:d.data.goal});
 m67Details(host,'源、路形、优势位、封位、景群、拒绝理由', {generation:d.production_record,geometry:d.data.route,scene_groups:d.data.scene.groups,report:d.data.report});
 if(row.fun_review?.candidate)host.append(el('small','趣味轮廓候选：'+row.fun_review.family+' · 人工辨识度待试玩判断'));
 m67Details(host,'战术去重、景群与逐波编排',{geometry:row.tactical_screen,tactics:row.tactical_signature,wave_families:row.wave_families,scenery:row.scene_fingerprint});
 if(d.runtime?.growth_plan)m67Details(host,'本档实际成长预算（不是战斗胜局）',d.runtime.growth_plan);
 if(d.separate_references?.controlled_Q_fixture)m67Details(host,'独立参照：Q 图 16 路线分层夹具（不算本关战绩）',d.separate_references.controlled_Q_fixture);
 if(d.separate_references?.live_checkpoint_chain)m67Details(host,'独立参照：连续模拟档实跑（不计快速 A/C/D 战绩）',d.separate_references.live_checkpoint_chain);
 if(d.separate_references?.objective_boundaries){
   const b=d.separate_references.objective_boundaries;
   if(b.current.length)m67Details(host,'独立目标验收：订单/前哨领取（非普通胜率）',b.current);
   if(b.live.length)m67Details(host,'真实隔离连续档：宝物首次领取与重玩（非 C 胜率）',b.live);
   if(b.historic.length)m67Details(host,'历史目标验收（签名或档位不同，非当前胜率）',b.historic);
 }
 const annotations=(d.history||[]).filter(x=>x.action==='note');
 m67Details(host,'人工收藏 / 淘汰 / 推荐 / 待改 / 实玩记录（旧版本保留）',annotations);
 const select=el('select');for(const [v,l] of [['favorite','收藏'],['recommend','推荐'],['reject','淘汰'],['revise','待修改'],['keep','保留'],['human_pass','本人实际通关'],['human_fail','本人实际失利']]){const opt=el('option',l);opt.value=v;select.append(opt);}
 const input=el('textarea');input.placeholder='亲自试玩与审图记录；明确档位、实际签名、所用操作，不替机器作证';
 host.append(select,input,m67Btn('追加人审记录',async()=>{
  try{await api('m67/note',{level:g,revision:rev,profile,verdict:select.value,comment:input.value,expected_sha:row.candidate_sha,expected_effective:d.effective_id});m67Meta('已追加记录，历史不覆盖');await m67Detail(g,rev);}catch(e){m67Meta(e.message);}
 }));
 const edit=el('select');for(const [v,l] of [['full','全图新候选'],['scene','仅景群'],['treasure','仅宝物'],['seal','仅封格'],['atmosphere','仅氛围']]){const opt=el('option',l);opt.value=v;edit.append(opt);}
 const itr=el('input');itr.type='number';itr.min='1';itr.max='999999';itr.value='1';
 host.append(el('h3','生成新分支（不自动替换、不继承战绩）'),edit,itr,m67Btn('生成并校验',async()=>{
  try{m67Meta('后台正在生成隔离候选；不启动游戏');const x=await job('m67/generate',{level:g,revision:rev,layer:edit.value,iteration:Number(itr.value),expected_sha:row.candidate_sha});await m67Detail(g,x.revision);m67Meta('新分支已生成；待重新实战');}catch(e){m67Meta('生成被拒，原图保留：'+e.message);}
 }));
 if(rev)host.append(m67Btn('在审核墙选用此分支',async()=>{await api('m67/select',{level:g,revision:rev});await openM67();m67Meta('审核视图已切换，主线索引未变');}));
 host.append(m67Btn('审核视图恢复生产版',async()=>{await api('m67/select',{level:g,revision:null});await openM67();await m67Detail(g,null);}));
 for(const event of (d.history||[]).filter(x=>x.action==='generate')){
  host.append(m67Btn('回看 '+event.layer+' '+event.revision.slice(-17,-5),()=>m67Detail(g,event.revision)));
 }
 $('m67Scroll').scrollTo({top:0,behavior:'smooth'});m67.detail={g,rev};
}
async function m67OpenDetail(r){
 try{await m67Detail(r.id,r.revision||null);}catch(e){m67Meta(e.message);}
}
async function m67Compare(){
 const ids=[...m67.selected];if(ids.length<2){m67Meta('请勾选两到四张实图');return;}
 const host=$('m67Detail');host.hidden=false;host.replaceChildren(el('h2','同章节 / 跨章节并排实景'));
 const grid=cl(el('div'),'m67-compare');
 host.append(grid);
 for(const id of ids){
   const r=m67.rows.find(a=>a.id===id);
   if(!r || r.source==='planned_only')continue;
   const x=await api('m67/thumb?g='+id+(r.revision?'&revision='+encodeURIComponent(r.revision):''));
   const wrap=el('article'),cv=el('canvas');cv.width=768;cv.height=432;wrap.append(el('h3',$('m67Blind').checked?'盲看':m67RowText(r)),cv,el('small',r.wave_count+' 波 · '+r.wave_totals.join('/')+' · 封位 '+r.seals.join(',')));
   grid.append(wrap);m67.canvases.set(cv,x.data);drawM67(cv,x.data);
 }
 $('m67Scroll').scrollTo({top:0,behavior:'smooth'});
}
function installM67(){
 $('modeM67').onclick=openM67;
 $('m67Close').onclick=()=>$('m67Board').close();
 $('m67Refresh').onclick=openM67;
 $('m67Checkpoint').onclick=async()=>{try{await api('m67/checkpoint',{label:$('m67CheckpointName').value});await openM67();m67Meta('批次审图视图已保存；不写生产索引');}catch(e){m67Meta(e.message);}};
 $('m67Rollback').onclick=async()=>{try{await api('m67/rollback',{event_id:$('m67SavedBatch').value});await openM67();m67Meta('审核批次已恢复，旧分支与标注仍保留');}catch(e){m67Meta(e.message);}};
 $('m67Compare').onclick=()=>m67Compare().catch(e=>m67Meta(e.message));
 $('m67DetailClose').onclick=()=>{$('m67Detail').hidden=true;m67.detail=null;};
 for(const id of ['m67Region','m67Kind','m67Span','m67First','m67Fun','m67Blind','m67Verdict'])$(id).onchange=()=>renderM67Wall();
 $('m67Profile').onchange=()=>{if(m67.detail)m67Detail(m67.detail.g,m67.detail.rev).catch(e=>m67Meta(e.message));};
 for(const [id,d] of [['m67Prev',-1],['m67Next',1]])$(id).onclick=()=>{const size=+$('m67Span').value;$('m67First').value=Math.max(1,Math.min(300,Number($('m67First').value)+d*size));renderM67Wall();};
}


/* ===== MODULE: 06_workbench.js ===== */
/* Main Workbench Controller (Single, A/B/C Compare, Diff, 90-Map Wall + Blind Mode, Global Audit, 300-Level Planner) */

function lockButtons(v) {
  st.busy = v;
  const mockBlock = isMockOrLocal(st.current?.data);
  const all = ['qid', 'region', 'seed', 'frozen', 'loadAllBatch', 'synthLoadAll', 'wallLoadAll', 'plannerLoadAll', 'generate', 'save', 'restore', 'undo', 'redo',
    'editScene', 'editBox', 'editSeal', 'editAtmos', 'history', 'branches', 'openBranch', 'groups'];
  for (const id of all) {
    const n = $(id);
    if (n) n.disabled = v;
  }
  document.querySelectorAll('.thumb').forEach(n => { n.disabled = v; });
  if (!v) {
    const noCurr = !st.current;
    ['save', 'editScene', 'editBox', 'editSeal', 'editAtmos'].forEach(i => {
      const n = $(i);
      if (n) {
        n.disabled = noCurr || mockBlock;
        n.title = mockBlock ? '模拟样本或本地导入快照无后端会话句柄，不可执行后端重抽或写盘保存' : '';
      }
    });
    if ($('undo')) $('undo').disabled = st.index <= 0;
    if ($('redo')) $('redo').disabled = st.index >= st.trail.length - 1;
    if ($('restore')) $('restore').disabled = !$('saved')?.value;
    const qval = $('qid')?.value || '';
    const isMockQid = qval.startsWith('mock:');
    if ($('generate')) $('generate').disabled = isMockQid;
  }
}

async function perform(txt, fn) {
  if (st.busy) return;
  lockButtons(true);
  status(txt);
  try {
    await fn();
  } catch (e) {
    status('未应用：' + e.message, true);
  } finally {
    lockButtons(false);
  }
}

function populateQidSelect(sessionData) {
  const realMap = sessionData.frozen || {};
  const extraQids = Array.isArray(sessionData.qids) ? sessionData.qids : [];
  const realQids = sortQids([...Object.keys(realMap), ...extraQids]);
  st.sessionFrozen = realMap;
  st.availableQids = realQids.length ? realQids : ['Q01', 'Q02', 'Q03'];

  const sel = $('qid');
  sel.replaceChildren();
  const realFallbackTitle = {
    Q01: '春芽萝卜田 · 普通成长',
    Q02: '盛夏溪谷 · 早期前哨',
    Q03: '远古萝卜之森 · 多路包围',
    Q04: '冬雪山谷 · 反攻拆窝',
    Q05: '盛夏溪谷 · 自动水闸',
    Q06: '春芽萝卜田 · 双筐分防',
    Q07: '金秋丰收镇 · 七站护送',
    Q08: '萤火幽林 · 首领围攻'
  };

  for (const q of st.availableQids) {
    const info = realMap[q];
    const regName = info?.region ? (names[info.region] || info.region) : '';
    const goalName = info?.goal_kind ? (goalNames[info.goal_kind] || info.goal_kind) : '';
    const desc = [regName, goalName].filter(Boolean).join(' · ') || realFallbackTitle[q] || '动态关卡';
    const label = `${q} · ${desc}`;
    const o = el('option', label);
    o.value = q;
    sel.append(o);
  }

  const mockSets = (typeof M45_MOCK_SPECIAL_SETS !== 'undefined' && M45_MOCK_SPECIAL_SETS?.sets) || {};
  const missingMocks = sortQids(Object.keys(mockSets)).filter(q => !realMap[q]);
  if (missingMocks.length) {
    const grp = document.createElement('optgroup');
    grp.label = 'Q04–Q08 特殊机制模拟样本（仅前端验证）';
    for (const q of missingMocks) {
      const b = mockSets[q].brief;
      const o = el('option', `${q} · ${b.title} [模拟]`);
      o.value = 'mock:' + q;
      grp.append(o);
    }
    sel.append(grp);
  }
}

function candidateMatchesFilters(c) {
  if (!c) return true;
  const fReg = $('fltRegion')?.value || '';
  const fMech = $('fltMech')?.value || '';
  const fFam = $('fltFamily')?.value || '';
  const fMouths = $('fltMouths')?.value || '';
  const fRoute = $('fltRoute')?.value || '';
  const fSpace = $('fltSpace')?.value || '';
  const fTactic = $('fltTactic')?.value || '';
  const fRisk = $('fltRisk')?.value || '';
  const fVerd = $('fltVerdict')?.value || '';

  if (fReg && c.brief?.region !== fReg) return false;
  const kind = c.goal?.special?.kind || c.brief?.goal_kind || '';
  if (fMech && kind !== fMech) return false;
  if (fFam && String(c.route?.family || '') !== fFam) return false;

  const lens = c.route?.lengths || [];
  const maxLen = Math.max(0, ...lens);
  const mouths = (c.route?.mouths || []).length;
  if (fMouths === '1' && mouths !== 1) return false;
  if (fMouths === '2' && mouths !== 2) return false;
  if (fMouths === '3' && mouths !== 3) return false;
  if (fMouths === '4+' && mouths < 4) return false;

  if (fRoute === 'short' && maxLen >= 20) return false;
  if (fRoute === 'mid' && (maxLen < 20 || maxLen >= 35)) return false;
  if (fRoute === 'long' && maxLen < 35) return false;
  if (fRoute === 'shortspread' && (lens.length < 2 || (Math.max(...lens) - Math.min(...lens)) < 10)) return false;

  const freeN = (c.scene?.free_cells || []).length;
  const hasLarge = Object.keys(c.goal?.boxes || {}).some(k => footprint(c.goal, k).length === 4);
  if (fSpace === 'tight' && freeN >= 42) return false;
  if (fSpace === 'balanced' && (freeN < 42 || freeN > 48)) return false;
  if (fSpace === 'wide' && freeN <= 48) return false;
  if (fSpace === 'large-treasure' && !hasLarge) return false;
  if (fSpace === 'small-only' && hasLarge) return false;

  if (fTactic) {
    const pt = getPrimaryTactic(c);
    const hasSpecial = Boolean(c.goal?.special?.kind);
    const roles = (c.report?.districts || []).map(d => d.role);
    if (fTactic === 'special') { if (!hasSpecial) return false; }
    else if (fTactic === 'outpost') { if (c.brief?.goal_kind !== 'outpost') return false; }
    else if (pt !== fTactic && !roles.includes(fTactic)) return false;
  }

  const risks = collectRisks(c);
  const hasWarn = risks.some(r => r.level === 'warn') || (c.scene?.blocked_click_cells?.length || 0) > 0;
  if (fRisk === 'has-risk' && !hasWarn) return false;
  if (fRisk === 'clean' && hasWarn) return false;

  const note = getNote(c);
  const verd = note.verdict || '';
  if (fVerd === 'none' && verd !== '') return false;
  if (fVerd === 'fav' && !note.favorite) return false;
  if (fVerd && fVerd !== 'none' && fVerd !== 'fav' && verd !== fVerd) return false;
  return true;
}

function paintAll() {
  repaintM67();
  document.querySelectorAll('#top canvas').forEach((cv, i) => {
    drawMap(cv, st.set.top[i]?.data, true);
  });
  drawMap($('mainmap'), st.current?.data);
  if (st.viewMode === 'compare') paintCompareBoard();
  if (st.viewMode === 'diff') paintDiffBoard();
  if (st.viewMode === 'synthesis') renderQ03Q08CaseStudy(getAllBatchRows());
  const lb = $('lightbox');
  if (lb && lb.open) drawMap($('lightboxCanvas'), st.current?.data);
}

function applyZoom() {
  const stage = $('canvasStage');
  if (stage) {
    stage.style.width = Math.round(st.zoom * 100) + '%';
    stage.style.height = Math.round(st.zoom * 100) + '%';
  }
  if ($('zoomLabel')) $('zoomLabel').textContent = Math.round(st.zoom * 100) + '%';
}

function setRuleViewMode(mode) {
  st.ruleViewMode = mode;
  ['ruleFrozen', 'ruleEffective', 'ruleDiff'].forEach(id => {
    const on = (id === 'ruleFrozen' && mode === 'frozen')
      || (id === 'ruleEffective' && mode === 'effective')
      || (id === 'ruleDiff' && mode === 'diff');
    $(id)?.classList.toggle('on', on);
  });
  const c = st.current?.data;
  if (c) {
    renderSpecialBar(c);
    renderSpecialSummary(c);
    renderRuntimeAndSeatInspector(c);
    actorInfo();
    queuePaint();
  }
}

function setViewMode(mode) {
  st.viewMode = mode;
  ['modeSingle', 'modeCompare', 'modeDiff', 'modeWall', 'modeSynthesis', 'modePlanner'].forEach(id => {
    const on = (id === 'modeSingle' && mode === 'single')
      || (id === 'modeCompare' && mode === 'compare')
      || (id === 'modeDiff' && mode === 'diff')
      || (id === 'modeWall' && mode === 'wall')
      || (id === 'modeSynthesis' && mode === 'synthesis')
      || (id === 'modePlanner' && mode === 'planner');
    $(id)?.classList.toggle('on', on);
    $(id)?.setAttribute('aria-selected', String(on));
  });
  if ($('compareBoard')) $('compareBoard').hidden = mode !== 'compare';
  if ($('diffBoard')) $('diffBoard').hidden = mode !== 'diff';
  if ($('wallBoard')) $('wallBoard').hidden = mode !== 'wall';
  if ($('synthesisBoard')) $('synthesisBoard').hidden = mode !== 'synthesis';
  if ($('plannerBoard')) $('plannerBoard').hidden = mode !== 'planner';

  if (mode !== 'wall' && typeof stopWallRenderer === 'function') stopWallRenderer();
  if (mode === 'compare') buildCompareBoard();
  if (mode === 'diff') buildDiffBoard();
  if (mode === 'wall' && typeof renderThumbnailWall === 'function') renderThumbnailWall();
  if (mode === 'synthesis') renderSynthesisBoard();
  if (mode === 'planner' && typeof renderPlannerBoard === 'function') {
    syncRealMapsIntoPlanner();
  }
  queuePaint();
}

function buildCompareBoard() {
  const grid = $('compareGrid');
  if (!grid) return;
  grid.replaceChildren();
  ['cmpTriplet', 'cmpPrevGroup', 'cmpMostSimilar'].forEach(id => {
    const on = (id === 'cmpTriplet' && st.compareModeKind === 'triplet')
      || (id === 'cmpPrevGroup' && st.compareModeKind === 'prev')
      || (id === 'cmpMostSimilar' && st.compareModeKind === 'similar');
    $(id)?.classList.toggle('on', on);
  });

  let entries = [];
  if (st.compareModeKind === 'custom' && st.compareCustomPair) {
    $('compareHeading').textContent = st.compareCustomPair.title || '跨组同尺寸对照';
    const sim = computeRouteSimilarity(st.compareCustomPair.left, st.compareCustomPair.right);
    $('compareMeta').textContent = sim
      ? `路线几何重合 ${Math.round(sim.bestMirrorJaccard * 100)}%（${sim.bestMode}）· 平移 ${Math.round(sim.bestTranslateJaccard * 100)}% · 攻防距 ${sim.sigDist ?? '未测'}`
      : '跨组双图同尺寸 16:9 对照';
    entries = [
      { data: st.compareCustomPair.left, key: st.compareCustomPair.left.id, tag: '左侧对比图', topIdx: -1 },
      { data: st.compareCustomPair.right, key: st.compareCustomPair.right.id, tag: '右侧对比图', topIdx: -1 }
    ];
  } else if (st.compareModeKind === 'prev' && st.current?.data) {
    const prev = getPreviousGroupCandidate(st.current.data);
    $('compareHeading').textContent = '当前图 vs 上一组推荐图';
    if (!prev) {
      $('compareMeta').textContent = '请先点「批量载入全库」，或在 Q02 及以上组别对比上一组。';
      grid.className = 'compare-grid';
      grid.append(cl(el('p', '当前组没有已载入的上一组地图。点击顶部「批量载入全库」即可随时对比相邻组。'), 'noitem'));
      if ($('compareGameplayDiff')) $('compareGameplayDiff').replaceChildren();
      return;
    }
    const sim = computeRouteSimilarity(prev.data, st.current.data);
    $('compareMeta').textContent = `${prev.data.id} → ${st.current.data.id} · 路线重合 ${Math.round((sim?.bestMirrorJaccard || 0) * 100)}%（${sim?.bestMode || '—'}）· 战术距 ${sim?.sigDist ?? '未测'}`;
    entries = [
      { data: prev.data, key: prev.row.key, tag: '上一组推荐', topIdx: -1 },
      { data: st.current.data, key: st.current.key, tag: '当前审图', topIdx: -1 }
    ];
  } else if (st.compareModeKind === 'similar' && st.current?.data) {
    const simHit = findMostSimilarCandidate(st.current.data);
    $('compareHeading').textContent = '当前图 vs 跨组最相似地图';
    if (!simHit) {
      $('compareMeta').textContent = '请先点「批量载入全库」以扫描跨组最相似地图。';
      grid.className = 'compare-grid';
      grid.append(cl(el('p', '暂未载入其他关卡组，无法查找跨组最相似地图。'), 'noitem'));
      if ($('compareGameplayDiff')) $('compareGameplayDiff').replaceChildren();
      return;
    }
    $('compareMeta').textContent = `最相似：${st.current.data.id} ↔ ${simHit.data.id} · 路线重合 ${Math.round(simHit.sim.bestMirrorJaccard * 100)}%（${simHit.sim.bestMode}）· 战术距 ${simHit.sim.sigDist ?? '未测'}`;
    entries = [
      { data: st.current.data, key: st.current.key, tag: '当前审图', topIdx: -1 },
      { data: simHit.data, key: simHit.row.key, tag: '最相似对照', topIdx: -1 }
    ];
  } else {
    $('compareHeading').textContent = 'A / B / C 同尺寸三优对照';
    const list = st.set.top || [];
    const dists = st.set.statistics?.pairwise_top_distances;
    $('compareMeta').textContent = dists?.length
      ? `共 ${list.length} 张同尺寸 16:9 对照 · 两两战术差异 ${dists.map(d => d.distance).join(' / ')}`
      : `共 ${list.length} 张同尺寸 16:9 对照 · 下方自动汇总真正影响玩法的核心差异`;
    entries = list.map((row, i) => ({ data: row.data, key: row.key, tag: st.set.recommended === row.data.id ? '推荐' : '', topIdx: i }));
  }

  if (!entries.length) {
    grid.className = 'compare-grid';
    grid.append(cl(el('p', '当前没有可对比的候选。'), 'noitem'));
    if ($('compareGameplayDiff')) $('compareGameplayDiff').replaceChildren();
    return;
  }
  grid.className = 'compare-grid' + (entries.length === 2 ? ' two-col' : '');
  st._compareRenderData = entries.map(e => e.data);

  entries.forEach((entry, i) => {
    const c = entry.data;
    const match = candidateMatchesFilters(c);
    const active = st.current?.key === entry.key;
    const card = cl(el('div'), 'cmp-card' + (active ? ' active' : '') + (match ? '' : ' filtered-out'));
    const head = cl(el('div'), 'cmp-head');
    const note = getNote(c);
    const vInfo = verdictInfo(note.verdict);
    const badges = cl(el('div'), 'thumb-tags');
    if (entry.tag) badges.append(cl(el('span', entry.tag), 'pill-mini pill-rec'));
    if (note.favorite) badges.append(cl(el('span', '♥收藏'), 'pill-mini pill-like'));
    if (note.tier) badges.append(cl(el('span', note.tier + '级'), 'pill-mini pill-keep'));
    if (note.verdict) badges.append(cl(el('span', vInfo.short || vInfo.label), 'pill-mini pill-' + vInfo.tone));
    head.append(el('strong', `${c.id} · ${c.route?.family_label || c.route?.family || ''}`), badges);

    const cv = el('canvas');
    cv.width = 720;
    cv.height = 405;
    cv.dataset.cmpIndex = String(i);
    cv.onclick = () => {
      if (st.busy) return;
      if (entry.topIdx >= 0) { chooseTop(entry.topIdx); setViewMode('single'); }
      else jumpToBatchCandidate(c.qid || c.brief?.id, c.id);
    };

    const m = computeQualityMetrics(c);
    const rc = buildRuntimeRuleComparison(c);
    const stats = cl(el('div'), 'cmp-stats');
    [
      ['路长 / 口数', `${m.lengths.join('/')}步 · ${m.mouthCount}口`],
      ['免费 / 破箱格', `${m.freeCells} / +${m.boxUnlockCells}`],
      ['大宝物 / 封格', `${m.largeBoxes.length ? m.largeBoxes.map(k => boxKindNames[k]).join(',') : '无'} · 封${m.seals.length}`],
      ['优势位 / 缩10%损', `${m.advantages.length}处 · -${rc?.avgLostPct ?? '?'}%`],
      ['远程 / 遁地怪', `远${m.threat.rangedTotal} · 遁${m.threat.burrowTotal}`],
      ['实机 / 告警', `${m.naturalWin == null ? '未验证' : m.naturalWin} · ${collectRisks(c).filter(x => x.level === 'warn').length}警`]
    ].forEach(([k, v]) => {
      const box = el('div');
      box.append(el('span', k), el('b', v));
      stats.append(box);
    });

    const acts = cl(el('div'), 'cmp-actions');
    const pickBtn = cl(el('button', active ? '当前主图' : '设为主图'), active ? 'primary' : '');
    pickBtn.type = 'button';
    pickBtn.onclick = () => {
      if (st.busy) return;
      if (entry.topIdx >= 0) { chooseTop(entry.topIdx); buildCompareBoard(); }
      else jumpToBatchCandidate(c.qid || c.brief?.id, c.id);
    };
    const quick = cl(el('div'), 'inline-tools');
    for (const [v, lbl] of [['recommend', '✦'], ['like', '★'], ['revise', '✎'], ['too_similar', '≈'], ['reject', '✕']]) {
      const vb = cl(el('button', lbl), 'vbtn' + (note.verdict === v ? ' on' : ''));
      vb.type = 'button';
      vb.dataset.verdict = v;
      vb.title = verdictInfo(v).label;
      vb.onclick = () => {
        setNote(c, { verdict: note.verdict === v ? '' : v });
        refreshThumbBadges();
        syncNotesPanel();
        buildCompareBoard();
      };
      quick.append(vb);
    }
    acts.append(pickBtn, quick);
    card.append(head, cv, stats, acts);
    grid.append(card);
  });

  if (typeof renderCompareGameplayDiffMatrix === 'function') {
    renderCompareGameplayDiffMatrix(entries);
  }
  paintCompareBoard();
}

function paintCompareBoard() {
  const sync = Boolean($('cmpSyncLayers')?.checked);
  const lay = sync ? currentLayers() : { realScene: true, arrows: true, mouths: true, special: true };
  document.querySelectorAll('#compareGrid canvas').forEach(cv => {
    const i = Number(cv.dataset.cmpIndex);
    const c = st._compareRenderData?.[i] || st.set.top[i]?.data;
    drawMap(cv, c, { mini: false, layers: lay, hideSel: true, ignoreSkin: true });
  });
}

function buildDiffBoard() {
  const sel = $('diffBaseSelect');
  if (!sel || !st.current) return;
  const baseChoices = st.trail.slice(0, Math.max(1, st.index)).map((r, i) => [r.key, `第 ${i + 1} 版 · ${r.why}`]);
  if (!baseChoices.length) baseChoices.push([st.current.key, '当前即初始版本（尚无修改）']);
  const prev = sel.value;
  opts('diffBaseSelect', baseChoices);
  if (baseChoices.some(([k]) => k === prev)) sel.value = prev;
  else sel.value = baseChoices[baseChoices.length - 1][0];
  paintDiffBoard();
}

async function paintDiffBoard() {
  if (!st.current) return;
  const baseKey = $('diffBaseSelect')?.value || st.current.key;
  let baseData = st.snapshots.get(baseKey);
  if (!baseData && baseKey && !baseKey.startsWith('mock-') && !baseKey.startsWith('local-')) {
    try {
      const r = await api('item/' + baseKey);
      baseData = r.data;
      st.snapshots.set(baseKey, baseData);
    } catch { baseData = st.current.data; }
  }
  baseData = baseData || st.current.data;
  const currData = st.current.data;
  const diff = computeVersionDiff(baseData, currData);

  $('diffLeftTitle').textContent = '对照基线 · ' + baseKey.slice(0, 8);
  $('diffLeftMeta').textContent = `景物 ${(baseData.scene?.objects || []).length} · 免费 ${(baseData.scene?.free_cells || []).length}`;
  $('diffRightTitle').textContent = '当前版本 · ' + st.current.key.slice(0, 8);
  $('diffRightMeta').textContent = `景物 ${(currData.scene?.objects || []).length} · 免费 ${(currData.scene?.free_cells || []).length}`;
  $('diffMeta').textContent = diff.summary;

  const lay = { realScene: true, arrows: true, mouths: true, treasures: true, seals: true, special: true };
  drawMap($('diffLeftCanvas'), baseData, { mini: false, layers: lay, hideSel: true, diffCells: diff.leftChangedCells, diffColor: 'rgba(205, 58, 38, 0.25)', diffStroke: '#c93420' });
  drawMap($('diffRightCanvas'), currData, { mini: false, layers: lay, hideSel: true, diffCells: diff.rightChangedCells, diffColor: 'rgba(38, 158, 86, 0.25)', diffStroke: '#1f8a4c' });

  const box = $('diffDetails');
  box.replaceChildren();
  const addCard = (title, txt) => {
    const d = cl(el('div'), 'diff-item');
    d.append(el('b', title), el('span', txt));
    box.append(d);
  };
  addCard('景群与实体变动', diff.addedObjects.length || diff.removedObjects.length
    ? `新增 ${diff.addedObjects.length} 项，移除 ${diff.removedObjects.length} 项；未变景群：[${diff.keptGroups.join(', ') || '无'}]`
    : '景物对象完全一致');
  addCard('宝物足迹变动', diff.boxesMoved.length
    ? diff.boxesMoved.map(m => `${boxKindNames[m.kind] || m.kind}: [${m.before.join(',')}] → [${m.after.join(',')}]`).join('；')
    : '三种宝物位置与占格均未变动');
  addCard('封禁格与自由格', `封禁格 [${diff.baseSeals.join(',')}] → [${diff.currSeals.join(',')}]；自由格 ${diff.freeBefore} → ${diff.freeAfter}`);
  addCard('氛围边景层', diff.edgesChanged ? '边景氛围已重抽更新' : '氛围层未变动');
}

function refreshThumbBadges() {
  document.querySelectorAll('#top .thumb').forEach((btn, i) => {
    const c = st.set.top[i]?.data;
    if (!c) return;
    btn.classList.toggle('filtered-out', !candidateMatchesFilters(c));
    const tagRow = btn.querySelector('.thumb-tags');
    if (!tagRow) return;
    tagRow.replaceChildren();
    if (st.set.recommended === c.id) tagRow.append(cl(el('span', '推荐'), 'pill-mini pill-rec'));
    const sp = getSpecial(c);
    if (sp) tagRow.append(cl(el('span', goalNames[sp.kind] || sp.kind), 'pill-mini pill-special'));
    else if (c.brief?.goal_kind === 'outpost') tagRow.append(cl(el('span', '前哨'), 'pill-mini pill-special'));
    const hasLarge = Object.keys(c.goal?.boxes || {}).some(k => footprint(c.goal, k).length === 4);
    if (hasLarge) tagRow.append(cl(el('span', '4格大宝'), 'pill-mini pill-large'));
    const note = getNote(c);
    if (note.favorite) tagRow.append(cl(el('span', '♥收藏'), 'pill-mini pill-like'));
    if (note.tier) tagRow.append(cl(el('span', note.tier + '级'), 'pill-mini pill-keep'));
    if (note.verdict) {
      const vi = verdictInfo(note.verdict);
      tagRow.append(cl(el('span', vi.short || vi.label), 'pill-mini pill-' + vi.tone));
    }
  });
}

function renderSet(s) {
  st.set = s;
  st.current = null;
  st.trail = [];
  st.index = -1;
  st.iter = 0;
  st.locks.clear();
  st.sel = -1;
  st.riskPing = null;
  st.waveDirIndex = -1;
  if ($('result')) $('result').textContent = '';
  if ($('playhelp')) $('playhelp').textContent = '';

  const box = $('top');
  box.replaceChildren();
  const n = s.statistics || {};
  const counts = [
    n.distinct_routes == null ? null : n.distinct_routes + ' 路',
    n.scene_attempts == null ? null : n.scene_attempts + ' 景',
    n.valid == null ? null : n.valid + ' 通过'
  ].filter(Boolean);
  $('batchinfo').textContent = (s.mock ? '模拟样本 · ' : s.localImport ? '本地导入 · ' : s.brief?.exploratory ? '跨区探索 · ' : '')
    + (counts.join(' · ') || `候选数 ${s.top.length}`);

  for (const [i, row] of s.top.entries()) {
    st.snapshots.set(row.key, row.data);
    registerRowMeta(row);
    const c = row.data;
    const b = cl(el('button'), 'thumb');
    b.type = 'button';
    b.setAttribute('aria-label', '查看 ' + c.id);
    b.onclick = () => { if (!st.busy) chooseTop(i); };
    const cv = el('canvas');
    cv.width = 480;
    cv.height = 270;
    const cap = cl(el('div'), 'thumbfoot');
    const topLine = cl(el('div'), 'thumb-top-line');
    topLine.append(el('strong', c.id), el('em', names[c.brief?.region] || c.brief?.region || ''));
    const desc = el('em', `${c.route?.family_label || c.route?.family || '路'} · ${(c.route?.mouths || []).length}口 · ${(c.route?.lengths || []).join('/')}步`);
    const tags = cl(el('div'), 'thumb-tags');
    cap.append(topLine, desc, tags);
    b.append(cv, cap);
    box.append(b);
  }
  if (s.frozen && s.brief?.id && !s.mock && !s.localImport) {
    st.batchPool.set(s.brief.id, s);
  }
  populateFamilyFilter();
  refreshThumbBadges();
  if (s.top.length) chooseTop(0);
  else {
    box.append(cl(el('p', '本轮没有符合要求的方案，没有使用替代假图。请查看下方具体拒因。'), 'noitem'));
    renderCurrent(null);
  }
  rejects(s);
  if (st.viewMode === 'compare') buildCompareBoard();
  if (st.viewMode === 'synthesis') renderSynthesisBoard();
  if (st.viewMode === 'wall' && typeof renderThumbnailWall === 'function') renderThumbnailWall();
  queuePaint();
}

function chooseTop(i) {
  const row = st.set.top[i];
  if (!row) return;
  st.trail = [{ key: row.key, label: row.data.id, why: st.set.mock ? '模拟机制样本' : st.set.localImport ? '本地JSON导入' : st.set.frozen ? '项目冻结推荐' : '自动生成', revision: 0 }];
  st.index = 0;
  st.iter = 0;
  st.locks.clear();
  st.sel = -1;
  st.riskPing = null;
  document.querySelectorAll('.thumb').forEach((b, j) => b.setAttribute('aria-pressed', String(i === j)));
  renderCurrent(row);
}

function versionSelect() {
  const cur = st.current;
  if (cur) {
    const tail = st.trail[st.index] || {};
    st.shelf.set(cur.key, `${cur.data.id} · ${tail.why || '当前'} · ${cur.key.slice(0, 6)}`);
    opts('branches', [...st.shelf.entries()]);
    $('branches').value = cur.key;
  }
  opts('history', st.trail.map((r, i) => [i, (i + 1) + ' · ' + r.why]));
  $('history').value = String(st.index);
  $('undo').disabled = st.index <= 0;
  $('redo').disabled = st.index >= st.trail.length - 1;
}

function focusCellOnMap(cellId, label = '') {
  if (cellId == null || cellId < 0 || cellId >= 120) return;
  st.sel = cellId;
  st.riskPing = { cell: cellId, label: label || ('格 ' + cellId) };
  if (st.viewMode !== 'single') setViewMode('single');
  actorInfo();
  if (st.current?.data) renderRuntimeAndSeatInspector(st.current.data);
  $('mainmap')?.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
}

function renderQualityTab(c) {
  const grid = $('qualityGrid');
  const riskList = $('riskList');
  if (!grid || !riskList) return;
  grid.replaceChildren();
  riskList.replaceChildren();
  if (!c) {
    $('riskCountBadge').textContent = '0';
    if ($('runtimeRuleBox')) $('runtimeRuleBox').replaceChildren();
    return;
  }
  const m = computeQualityMetrics(c);
  $('realTestStatus').textContent = m.naturalWin == null ? '实机：未测' : '实机：' + String(m.naturalWin);

  const addKv = (label, value, wide = false) => {
    const d = cl(el('div'), 'kv-cell' + (wide ? ' kv-wide' : ''));
    d.append(el('span', label));
    if (typeof value === 'string') d.append(el('b', value));
    else d.append(value);
    grid.append(d);
  };
  const cellBtns = (cells, prefix = '') => {
    const wrap = el('div');
    if (!cells.length) { wrap.append(el('b', '无')); return wrap; }
    for (const k of cells) {
      const b = cl(el('button', `${prefix}${k}`), 'cell-link');
      b.type = 'button';
      b.onclick = () => focusCellOnMap(k, prefix + '格 ' + k);
      wrap.append(b);
    }
    return wrap;
  };

  addKv('路长（各路步数）', m.lengths.length ? m.lengths.join(' / ') + ' 步' : '未测');
  addKv('入口数 / 转弯数', `${m.mouthCount} 口 · 弯 ${m.turnsByLane.join('/')}`);
  addKv('可部署免费格', `${m.freeCells} 格（近战接触 ${m.meleeCount} 格）`);
  addKv('破箱释放格 / 大件', `+${m.boxUnlockCells} 格（大4格：${m.largeBoxes.map(k => boxKindNames[k]).join('/') || '无'}）`);
  addKv('主力覆盖 / 回旋复射', `${m.fireCover != null ? Math.round(m.fireCover * 100) + '%' : '未测'} · 复射 ${m.repeatAccess != null ? Math.round(m.repeatAccess * 100) + '%' : '未测'}`);
  addKv('远程 / 遁地压力', `总${m.threat.total} · 远程 ${m.threat.rangedTotal} (${m.threat.rangedRatio}%) · 遁地 ${m.threat.burrowTotal}`);
  addKv('高地 / 封禁格', cellBtns([m.highCell, ...m.seals].filter(k => k != null && k >= 0), '格'));
  addKv('优势与推荐守位（点击定位）', cellBtns(m.advantages, '优'));
  addKv('各波直接怪量', m.waveCounts.length ? m.waveCounts.map((n, i) => `W${i + 1}:${n}`).join(' · ') : '未测', true);
  if (m.portTotals.length) {
    const pWrap = el('div');
    for (const [cellId, tot] of m.portTotals) {
      const b = cl(el('button', `口格${cellId}: ${tot}只`), 'cell-link');
      b.type = 'button';
      b.onclick = () => focusCellOnMap(cellId, `物理口格 ${cellId}`);
      pWrap.append(b);
    }
    addKv('物理入口累计压力', pWrap, true);
  }

  renderRuntimeAndSeatInspector(c);
  renderSpecialSummary(c);

  const risks = collectRisks(c, st.set.rejections);
  const warnN = risks.filter(r => r.level === 'warn').length;
  const badgeEl = $('riskCountBadge');
  badgeEl.textContent = String(risks.length);
  badgeEl.classList.toggle('has-warn', warnN > 0);

  if (!risks.length) {
    riskList.append(cl(el('p', '当前候选未检出需要定位的几何或拥堵风险项。'), 'tiny-note'));
  } else {
    for (const rk of risks) {
      const b = cl(el('button'), 'risk-item' + (rk.level === 'info' ? ' risk-info' : ''));
      b.type = 'button';
      const txt = el('div');
      txt.append(el('strong', rk.title), el('span', rk.detail));
      const loc = cl(el('span', rk.cell >= 0 ? `格 ${rk.cell}` : '全局'), 'risk-loc');
      b.append(txt, loc);
      b.onclick = () => {
        if (rk.cell >= 0) focusCellOnMap(rk.cell, rk.title);
      };
      riskList.append(b);
    }
  }
}

function renderSpecialSummary(c) {
  const box = $('specialSummaryBox');
  if (!box) return;
  box.replaceChildren();
  const ad = adaptSpecial(c);
  if (ad) {
    box.append(el('div', `${ad.isMock ? '[模拟] ' : '[真实] '}${goalNames[ad.kind] || ad.kind}：${ad.summary}`));
    if (ad.kind === 'counterraid') {
      const rows = computeCounterraidDelta(c, st.specialUi.demolishedDen);
      box.append(el('div', '逐波来敌校验：' + rows.map(r => `W${r.wave} ${r.base}→${r.after}`).join(' / ')));
      if (st.specialUi.demolishedDen && ad.branchReceipts[st.specialUi.demolishedDen]) {
        const br = ad.branchReceipts[st.specialUi.demolishedDen];
        box.append(el('div', `拆窝分口回执：总直出 ${br.direct} · ${Object.entries(br.ports || {}).map(([k, v]) => `口${k}:${v}只`).join(' / ')} · 同口齐出 ${br.same_mouth_tick_pairs ?? 0}`));
      }
    } else if (ad.kind === 'sluice' && ad.switchAudit.length) {
      for (const sw of ad.switchAudit) {
        box.append(el('div', `换闸核验：W${sw.wave}@${sw.switch_tick}t（前 ${sw.nominal_crossings_before} / 后 ${sw.nominal_crossings_after}，静态无阻估算）`));
      }
    } else if (ad.kind === 'escort' && ad.stations.length) {
      const cur = ad.stations.find(s => s.displayIndex === st.specialUi.escortStop);
      if (cur) {
        box.append(el('div', `第 ${cur.displayIndex} 站「${cur.name}」· 格 ${cur.cell} · 进度 ${cur.progress != null ? Math.round(cur.progress * 100) + '%' : '—'} · 距 ${cur.distancePx ?? '—'}px · 停 ${cur.waitTicks ?? '—'}t`));
        box.append(el('div', `实测预布防格：近防 [${cur.nearFeet.join(',')}] · 段防 ${cur.segmentFeet.length} 格 · 远程 ${cur.rangedFeet.length} 格`));
      }
    } else if (ad.kind === 'boss') {
      box.append(el('div', `首领 ${ad.bossName}${ad.bossHp != null ? ' (' + ad.bossHp + 'HP)' : ''} · W${ad.bossWave ?? '?'} 入场 · 清尾：${ad.cleanupWaves.length ? ad.cleanupWaves.map(w => 'W' + w).join('/') : '无'}`));
    }
    for (const ev of ad.events.slice(0, 12)) {
      box.append(el('div', '• ' + ev.displayText));
    }
  } else if (c?.brief?.goal_kind === 'outpost' && (c.goal?.outpost || c.route?.outpost)) {
    const op = c.goal.outpost || c.route.outpost;
    box.append(el('div', `前哨位于全路 ${Math.round((op.position_ratio || 0) * 1000) / 10}%（格 ${op.cell}），朝向 ${op.facing}，近身免费脚格 [${(op.guard_feet || []).join(',')}]。`));
  } else {
    box.append(el('div', '本图未配置 goal.special，按标准守仓/多路逻辑审核（完全兼容旧 Q01–Q03）。'));
  }
}

function syncNotesPanel() {
  const c = st.current?.data;
  const note = getNote(c);
  document.querySelectorAll('.verdict-quick .vbtn').forEach(b => {
    if (b.id === 'vFav') b.classList.toggle('on', Boolean(c && note.favorite));
    else b.classList.toggle('on', Boolean(c && note.verdict === b.dataset.verdict));
  });
  if ($('verdictSelect')) {
    $('verdictSelect').value = c ? (note.verdict || '') : '';
    $('verdictSelect').disabled = !c;
  }
  if ($('tierSelect')) {
    $('tierSelect').value = c ? (note.tier || '') : '';
    $('tierSelect').disabled = !c;
  }
  document.querySelectorAll('#reviewReasons input').forEach(inp => {
    inp.checked = Boolean(c && (note.reasons || []).includes(inp.value));
    inp.disabled = !c;
  });
  document.querySelectorAll('#reviewTags input').forEach(inp => {
    inp.checked = Boolean(c && (note.tags || []).includes(inp.value));
    inp.disabled = !c;
  });
  const ta = $('reviewComment');
  if (ta) {
    ta.value = c ? (note.comment || '') : '';
    ta.disabled = !c;
  }
  const ledger = $('reviewLedger');
  if (ledger) {
    ledger.replaceChildren();
    const list = Object.values(st.annotations);
    if (!list.length) {
      ledger.append(cl(el('p', '尚无本地审核标注。点收藏/推荐/等级/淘汰原因或填写意见即可独立记录。'), 'tiny-note'));
    } else {
      for (const r of list) {
        const row = cl(el('div'), 'ledger-row');
        const reasonStr = [...(r.reasons || []), ...(r.tags || [])].join('·');
        row.textContent = `${r.favorite ? '♥' : ''}${r.id} ${r.tier ? `[${r.tier}级]` : ''}[${verdictInfo(r.verdict).label}] ${reasonStr}${r.comment ? ' — ' + r.comment.slice(0, 32) : ''}`;
        ledger.append(row);
      }
    }
  }
}

function updateEditDiffBanner(c) {
  const ban = $('editDiffBanner');
  if (!ban) return;
  if (!c || st.index <= 0) {
    ban.hidden = true;
    return;
  }
  const prevKey = st.trail[st.index - 1]?.key;
  const prevData = st.snapshots.get(prevKey);
  if (!prevData) {
    ban.hidden = true;
    return;
  }
  const diff = computeVersionDiff(prevData, c);
  ban.hidden = false;
  ban.textContent = '较上版变化：' + diff.summary;
}

function renderCurrent(row) {
  st.current = row;
  const c = row?.data;
  if (row && c) {
    st.snapshots.set(row.key, c);
    registerRowMeta(row);
  }

  updateOriginBadge(c);
  $('actorinfo').textContent = '';
  $('skininfo').textContent = '';
  $('playhelp').replaceChildren();
  $('groups').replaceChildren();
  $('result').textContent = '';
  $('cellhelp').textContent = '点地图任一脚格，查看占用、四格宝物整块足迹、原射程 vs 缩10%射程覆盖路段与关键拐点。';

  if (!c) {
    $('selection').textContent = '没有可审候选';
    $('identity').textContent = '';
    opts('actor', []);
    $('waves').replaceChildren();
    renderSpecialBar(null);
    renderQualityTab(null);
    syncNotesPanel();
    queuePaint();
    return;
  }

  resetSpecialUiForCandidate(c);
  const mechLbl = goalNames[c.goal?.special?.kind || c.brief?.goal_kind] || '';
  const proj = detectBackendRuntimeProjection(c);
  $('selection').textContent = `${c.id || c.qid} · ${names[c.brief.region] || c.brief.region} / ${c.route.family_label || c.route.family || ''}（${mechLbl}）`;
  $('identity').textContent = `种子 ${c.brief.seed} · ${row.key.slice(0, 10)}`;
  $('openingFoodBadge').textContent = `开局粮 ${val(c.report?.opening_food)}`;
  if ($('runtimeSyncChip')) {
    $('runtimeSyncChip').textContent = proj.synced ? `已同步后端投影 (${proj.schema})` : '实战投影未同步(源码对照)';
    $('runtimeSyncChip').className = 'sync-chip ' + (proj.synced ? 'synced' : 'unsynced');
  }

  const wArr = c.wave?.waves || [];
  opts('waveDirSelect', [['-1', '全部波次'], ...wArr.map((w, i) => [String(i), `W${i + 1} (${(w.spawns || []).length}只)`])]);
  $('waveDirSelect').value = String(st.waveDirIndex);

  const a = c.report?.actors || {}, last = $('actor').value;
  opts('actor', Object.entries(a).map(([id, v]) => [id, `${v.name || v.label || guards[id] || id} (${v.cost}粮)`]));
  if (has(a, last)) $('actor').value = last;

  for (const g of c.scene?.groups || []) {
    const gid = String(g.id);
    const l = el('label');
    const box = el('input');
    box.type = 'checkbox';
    box.value = gid;
    box.checked = st.locks.has(gid);
    box.onchange = () => {
      if (box.checked) st.locks.add(gid);
      else st.locks.delete(gid);
      setEditTarget('景群');
      $('lockSummary').textContent = `已锁 ${st.locks.size} / ${(c.scene?.groups || []).length}`;
      queuePaint();
    };
    l.onmouseenter = () => { st.hoverGroup = gid; queuePaint(); };
    l.onmouseleave = () => { if (st.hoverGroup === gid) { st.hoverGroup = null; queuePaint(); } };
    const fpN = (g.footprint_cells || []).length;
    const memN = (g.members || []).length;
    l.title = `景群 ${gid}：${memN} 个对象，共占 ${fpN} 格（${(g.roles || []).join('/')}）`;
    l.append(box, document.createTextNode(`锁景 ${gid} (${fpN}格)`));
    $('groups').append(l);
  }
  $('lockSummary').textContent = `已锁 ${st.locks.size} / ${(c.scene?.groups || []).length}`;

  const isDualHome = c.goal?.special?.kind === 'dual' || c.scene?.home?.kind === 'dual';
  const hats = c.scene?.home?.skin_fits || {};
  if (isDualHome) {
    opts('skin', [['', '双筐模式（无单仓皮肤）']]);
  } else {
    opts('skin', [['', '地图默认仓'], ...Object.keys(hats).filter(id => id !== c.scene.home.skin_id).map(id => [id, st.art.skin_names?.[id] || id])]);
  }
  updateSkinInfo();

  versionSelect();
  updateEditDiffBanner(c);
  renderSpecialBar(c);
  actorInfo();
  waves(c);
  renderQualityTab(c);
  syncNotesPanel();
  queuePaint();

  if (isMockOrLocal(c)) {
    $('playhelp').textContent = '模拟或本地导入样本仅用于前端审图与特殊机制可视化验证，不生成实机启动命令。';
  } else {
    const original = st.set.frozen && !c.brief.exploratory && st.set.top.some(t => t.key === row.key);
    if (original) {
      $('playhelp').append(el('small', '历史候选回放（仅比较，不是正式验收，须先关闭 Godot）：'), el('code', 'python -B -X utf8 tools/play_m45.py --legacy-test ' + c.id));
    } else {
      $('playhelp').textContent = c.brief.exploratory
        ? '跨地区探索图可保存审阅，不登记为正式 Q 样板。'
        : '先点“保存固定候选”，再复制专用试玩命令（不由浏览器启动游戏）。';
    }
  }
  lockButtons(st.busy);
}

function updateSkinInfo() {
  const c = st.current?.data;
  const info = $('skininfo');
  if (!c || !info) return;
  if (c.goal?.special?.kind === 'dual' || c.scene?.home?.kind === 'dual') {
    const targets = c.scene?.home?.targets || [];
    info.textContent = `原生双筐模式（共 ${targets.length} 筐，无单仓皮肤替换；避让格 ${(c.scene?.home?.avoid_cells || []).length} 格）`;
    return;
  }
  const sid = $('skin')?.value || c.scene?.home?.skin_id;
  const fit = (sid && c.scene?.home?.skin_fits?.[sid]) || c.scene?.home;
  if (!fit) { info.textContent = ''; return; }
  const crop = Array.isArray(fit.source_crop) ? fit.source_crop.join(',') : '整图';
  info.textContent = `朝向 ${fit.facing || '—'} · 裁剪 [${crop}] · 压脚 ${(fit.covered_legal_foot_cells || []).length} 格（仅预览，不改商城装备）`;
}

function actorInfo() {
  const c = st.current?.data;
  if (!c) return;
  const id = $('actor').value;
  const a = c.report?.actors?.[id];
  const gp = getGuardRangeForCell(c, id, st.sel >= 0 ? st.sel : -1);
  const rr = (c.report?.heat || []).find(h => h.cell === st.sel);
  const v = rr?.by_actor?.[id];
  $('actorinfo').textContent = a && gp
    ? `${a.role === 'support' ? '辅助半径 ' : '普通射程 '}原${fnum(gp.origRadius, 'px')} → 缩10%:${fnum(gp.effRadius, 'px')} · 高地 原${fnum(gp.origHighRadius, 'px')}→现${fnum(gp.effHighRadius, 'px')} · ${fnum(a.cost, '粮')}${a.opening_affordable ? ' · 开局可招' : ' · 需积粮'}`
    : '未返回已解锁伙伴参数，不使用演示半径。';

  if (st.sel >= 0) {
    const k = st.sel;
    const tHit = findTreasureAtCell(c.goal, k);
    const zone = c.route.road_cells.includes(k) ? '道路'
      : c.scene.solid.includes(k) ? '实体景物'
      : tHit ? (tHit.isLarge ? `大型4格${boxKindNames[tHit.kind] || tHit.kind}（整块占格 [${tHit.cells.join(',')}] · 任点一格选中）` : `单格${boxKindNames[tHit.kind] || tHit.kind}（破箱释放）`)
      : c.goal.seals.includes(k) ? '花粮封格(2粮)'
      : c.scene.free_cells.includes(k) ? '可部署草地'
      : '目标/保留地';
    const sluiceTxt = getSpecial(c)?.kind === 'sluice' ? (' · ' + computeSluiceCoverageDiff(c)) : '';
    const cmp = compareSeatRangeDelta(c, k, id);
    const shrinkTxt = cmp ? ` ｜ 缩10%对照：${cmp.guard.activeOrig}→${cmp.guard.activeEff}px，路段 ${cmp.orig.totalCoveredPx}→${cmp.eff.totalCoveredPx}px(-${cmp.lostPct}%)，拐点 ${cmp.eff.cornersCovered.length}/${cmp.orig.totalCorners}` : '';
    const msg = `格 ${k}（${k % 15 + 1}列 ${Math.floor(k / 15) + 1}行） · ${zone}`
      + (v ? `　该守卫射程 ${fnum(v.radius, ' px')}；分路覆盖 ${(v.cover || []).map(x => fnum(100 * x, '%')).join(' / ')}；首接敌距离 ${fnum(v.contact_px, ' px')}，进圈 ${fnum(v.passes, ' 次')}` : '　此地无该守卫可部署的战术记录。')
      + (c.goal.high_cell === k ? ' · 高地(+32px)' : '')
      + ((c.scene.blocked_click_cells || []).includes(k) ? ' · 像素热区避让' : '')
      + shrinkTxt + sluiceTxt;
    $('cellhelp').textContent = msg;
    if ($('lbCellInfo')) $('lbCellInfo').textContent = msg;
    if (getSpecial(c)?.kind === 'sluice') renderSpecialBar(c);
    renderRuntimeAndSeatInspector(c);
  }
  queuePaint();
}

function waves(c) {
  const out = $('waves');
  out.replaceChildren();
  const tab = el('table'), thead = el('tr');
  ['波次', '直接怪数', '远程 / 遁地 / 分路', '拥堵 / 合流 / 无阻到仓'].forEach(t => thead.append(el('th', t)));
  tab.append(thead);
  const threat = computeWaveThreatProfile(c, st.ruleViewMode !== 'frozen');
  for (const [i, w] of (c.wave?.waves || []).entries()) {
    const sp = w.spawns || [], by = {};
    for (const m of sp) by[m.lane] = (by[m.lane] || 0) + 1;
    const tw = threat.perWave[i] || { ranged: 0, burrow: 0 };
    const tr = el('tr');
    [
      'W' + (i + 1),
      sp.length,
      `远${tw.ranged}/遁${tw.burrow} · ` + Object.entries(by).map(([l, n]) => '路' + (Number(l) + 1) + ':' + n).join('/')
    ].forEach(v => tr.append(el('td', v)));
    const cc = w.capacity || {}, td = el('td'), det = el('details');
    det.append(el('summary', `同口齐出 ${fnum(cc.same_tick_pairs)} / 持续严重 ${fnum(cc.severe_pairs)}`));
    const ports = cc.ports || [];
    const pRow = el('p');
    pRow.append(document.createTextNode('物理口：'));
    if (Array.isArray(ports) && ports.length) {
      ports.forEach(x => {
        const b = cl(el('button', `格${x.cell}：${val(x.counts ?? x.count)}只 (${val(x.start_tick ?? x.first_tick)}–${val(x.tail_tick ?? x.last_tick)}t)`), 'cell-link');
        b.type = 'button';
        b.onclick = () => focusCellOnMap(x.cell, `W${i + 1} 物理口格 ${x.cell}`);
        pRow.append(b);
      });
    } else {
      pRow.append(document.createTextNode('未测'));
    }
    det.append(
      pRow,
      el('p', '合流计时（tick，20/s）：' + val(cc.merge_eta)),
      el('p', '无阻到仓（tick，非实战）：' + val(cc.eta_ticks ?? cc.home_eta ?? cc.eta_by_lane ?? c.report?.home_eta)),
      detail('原始证书与时间窗（没有测值保留为空）', cc)
    );
    td.append(det);
    tr.append(td);
    tab.append(tr);
  }
  const sc = cl(el('div'), 'scroll');
  sc.append(tab);
  out.append(sc);
  if (c.report?.tactical_signature) {
    out.append(detail('战术特征、推荐阵地与接战机会', {
      '推荐阵地': c.report.districts,
      '优势格': c.report.advantages,
      '战术特征': c.report.tactical_signature,
      '各伙伴静态首接敌机会（tick）': c.report.opening_actor_first_opportunity,
      'R2 可达寻宝窗口（远程保底列独立）': c.report.treasure_reach,
      '远程停步风险（实际目标依赖战斗）': c.report.ranged_stop_conditions
    }));
  }
}

function rejects(s) {
  const rs = s.rejections || [], out = $('rejects');
  out.replaceChildren();
  $('rejsum').textContent = rs.length
    ? `本轮记录 ${rs.length} 条告警/拒因；缺少具体波次的几何问题不冒充战斗失败。`
    : s.statistics?.distinct_routes != null
      ? '本轮没有返回拒绝记录。'
      : s.mock ? '模拟样本不含离线批量淘汰日志。' : '该冻结包未随附筛选日志；运行“生成并筛选候选”可查看本次真实统计。';

  const by = {};
  for (const r of rs) {
    const k = r.code || r.stage || 'reject';
    (by[k] ||= []).push(r);
  }
  for (const [k, gg] of Object.entries(by)) {
    const d = el('details');
    d.append(el('summary', `${k}　×${gg.length}`));
    for (const r of gg) {
      const p = el('p');
      const title = [r.family, r.route_id, r.slot == null ? null : '景 ' + r.slot, r.wave == null ? null : 'W' + r.wave].filter(Boolean).join(' / ');
      p.append(document.createTextNode((title ? title + '：' : '') + (r.reason || r.message || k) + ' '));
      if (r.cell != null) {
        const b = cl(el('button', `定位格 ${r.cell}`), 'cell-link');
        b.type = 'button';
        b.onclick = () => focusCellOnMap(r.cell, k);
        p.append(b);
      }
      d.append(p);
      if (Object.keys(r).length > 3) d.append(detail('约束及观测值', r));
    }
    out.append(d);
  }
  if (s.statistics?.routes) out.append(detail('道路预算与各路通过数', s.statistics.routes));
  if (s.statistics?.pairwise_top_distances) out.append(detail('优选两两战术差异', s.statistics.pairwise_top_distances));
}

async function selectHist(ix) {
  if (ix < 0 || ix >= st.trail.length) return;
  const key = st.trail[ix].key;
  let r;
  if (st.snapshots.has(key) && (key.startsWith('mock-') || key.startsWith('local-'))) {
    r = { key, data: st.snapshots.get(key), history: st.trail };
  } else {
    r = await api('item/' + key);
  }
  st.index = ix;
  st.locks.clear();
  renderCurrent(r);
  status(`正在查看第 ${ix + 1} 个固定版本；其余历史仍可切换。`);
}

async function edit(layer, targetLabel) {
  setEditTarget(targetLabel);
  await perform('正在按冻结道路重新检查约束…', async () => {
    const count = (st.revisionMap.get(st.current.key + '-' + layer) || 0) + 1;
    st.revisionMap.set(st.current.key + '-' + layer, count);
    const res = await job('edit', { key: st.current.key, layer, iteration: count, locks: [...st.locks] });
    st.trail = res.history;
    st.index = st.trail.length - 1;
    renderCurrent(res);
    status(`已生成「${targetLabel}」子版本；未选图层保持不变。可对比差异、撤销或保存。`);
  });
}

function refreshSaved(list) {
  st.saves = list;
  opts('saved', list.length ? list.map(x => [x, x]) : [['', '暂无磁盘版本']]);
  if ($('restore')) $('restore').disabled = !list.length;
}

function renderPaletteFiltered() {
  const out = $('palette');
  const f = $('paletteFilter')?.value || '';
  out.replaceChildren();
  const rows = st.paletteRows.filter(a => !f || a.type === f);
  for (const asset of rows) {
    const fig = el('figure'), im = el('img'), cap = el('figcaption', asset.type + ' · ' + asset.name);
    im.alt = asset.name;
    im.loading = 'lazy';
    im.decoding = 'async';
    im.src = '/api/image?p=' + encodeURIComponent(asset.path);
    fig.title = asset.path;
    fig.append(im, cap);
    out.append(fig);
  }
  const reg = $('paletteRegion').value || 'spring';
  $('paletteInfo').textContent = `${names[reg]} · 显示 ${rows.length} / ${st.paletteRows.length} 个原始资源。`;
}

async function showPalette() {
  const reg = $('paletteRegion').value || 'spring';
  const p = await api('palette/' + reg);
  if (reg !== $('paletteRegion').value) return;
  st.paletteRows = p.assets || [];
  renderPaletteFiltered();
}

function handleCanvasPick(cv, e) {
  if (!st.current) return;
  const b = cv.getBoundingClientRect();
  const x = Math.round((((e.clientX - b.left) / b.width) * 960 - 60) / TILE);
  const y = Math.round((((e.clientY - b.top) / b.height) * 540 - 88) / TILE);
  st.sel = x >= 0 && x < 15 && y >= 0 && y < 8 ? 15 * y + x : -1;
  st.riskPing = null;
  actorInfo();
}

async function openSelectedQid() {
  const qval = $('qid').value;
  if (qval.startsWith('mock:')) {
    const mq = qval.slice(5);
    const mockSet = M45_MOCK_SPECIAL_SETS?.sets?.[mq];
    if (!mockSet) { status('未找到该模拟样本：' + mq, true); return; }
    $('region').value = '';
    $('seed').value = String(mockSet.brief.seed);
    renderSet(mockSet);
    status(`已载入 ${mq} 特殊机制模拟样本（仅前端验证；待 DOT 真实冻结就绪后将自动优先读取真实数据）。`);
    return;
  }
  await perform('正在读取项目冻结数据…', async () => {
    const fixed = await api('frozen', { qid: qval });
    $('region').value = '';
    $('seed').value = String(fixed.brief.seed);
    renderSet(fixed);
    status(`已载入 ${qval} 真实冻结候选；比较的是实际布局，不是随机缩略图。`);
  });
}

function openMockDeck() {
  const mockSets = (typeof M45_MOCK_SPECIAL_SETS !== 'undefined' && M45_MOCK_SPECIAL_SETS?.sets) || {};
  const list = sortQids(Object.keys(mockSets)).map(q => mockSets[q].top[0]);
  if (!list.length) { status('未加载到模拟数据集合。', true); return; }
  const combined = {
    schema: 'garden-q/1.0-mock',
    mock: true,
    brief: { id: 'Q04–Q08', region: list[0].data.brief.region, seed: list[0].data.brief.seed, exploratory: false, mock: true },
    recommended: null,
    top: list,
    rejections: [],
    statistics: { distinct_routes: null, scene_attempts: null, valid: null }
  };
  renderSet(combined);
  $('loadMockBtn').classList.add('on');
  status('已载入 Q04–Q08 特殊机制模拟合集（共5套，仅前端可视化验证，不写盘、不调用后端编辑）。');
}

function handleLocalJsonImport(file) {
  if (!file) return;
  const reader = new FileReader();
  reader.onload = () => {
    try {
      const parsed = JSON.parse(String(reader.result));
      let top = [];
      if (parsed.sets && typeof parsed.sets === 'object') {
        for (const s of Object.values(parsed.sets)) {
          for (const row of s.top || []) top.push({ key: 'local-' + (row.key || Math.random().toString(36).slice(2, 10)), data: row.data || row });
        }
      } else if (Array.isArray(parsed.top)) {
        top = parsed.top.map((r, i) => ({ key: 'local-' + i + '-' + Date.now().toString(36), data: r.data || r }));
      } else if (parsed.route && parsed.scene && parsed.goal) {
        top = [{ key: 'local-' + (parsed.candidate_id || Date.now().toString(36)), data: parsed }];
      } else {
        throw Error('无法识别的候选 JSON 结构（需要 route/scene/goal 或 top 数组）');
      }
      renderSet({
        localImport: true,
        mock: Boolean(parsed.mock),
        brief: top[0].data.brief || {},
        recommended: null,
        top,
        rejections: parsed.rejections || [],
        statistics: parsed.statistics || {}
      });
      status(`已从本地文件「${file.name}」导入 ${top.length} 张候选用于只读审阅。`);
    } catch (err) {
      status('导入 JSON 失败：' + err.message, true);
    }
  };
  reader.readAsText(file, 'utf-8');
}

function install() {
  $('releaseVersion').onchange = () => perform('切换试玩版本…', async () => {
    const q = st.current?.data?.qid || $('qid')?.value || 'Q01';
    const previous = st.current?.raw?.id;
    const fixed = await api('frozen', {qid:q});
    st.batchPool.clear();st.batchLoaded=false;st.rowMeta.clear();st.snapshots.clear();
    renderSet(fixed);
    const same = fixed.top.find(r => r.raw?.id===previous); if(same)renderCurrent(same);
    status($('releaseVersion').selectedOptions[0].textContent+'已载入');
  });
  loadAnnotations();
  opts('paletteRegion', Object.entries(names));
  $('paletteRegion').onchange = () => showPalette().catch(e => status(e.message, true));
  $('paletteFilter').onchange = renderPaletteFiltered;
  document.querySelector('.paletteWrap').ontoggle = e => { if (e.currentTarget.open) showPalette().catch(x => status(x.message, true)); };

  // Build preset reason chips inside Notes rail
  const reasonHost = $('reviewReasons');
  if (reasonHost) {
    reasonHost.replaceChildren();
    for (const r of REVIEW_REASON_PRESETS) {
      const lb = el('label');
      const inp = el('input');
      inp.type = 'checkbox';
      inp.value = r;
      inp.onchange = () => {
        const c = st.current?.data;
        if (!c) return;
        const reasons = [...document.querySelectorAll('#reviewReasons input:checked')].map(x => x.value);
        setNote(c, { reasons });
        syncNotesPanel();
      };
      lb.append(inp, document.createTextNode(r));
      reasonHost.append(lb);
    }
  }

  ['qid', 'region', 'seed'].forEach(id => $(id).addEventListener('change', () => {
    $('loadMockBtn').classList.remove('on');
    lockButtons(st.busy);
    if (st.current) status(`生成条件已改；下方仍是 ${st.current.data.id} 的预览，点击“载入已定稿三优”或“生成并筛选候选”刷新。`);
  }));

  $('generate').onclick = () => perform('正在生成并实测筛选 24 条道路 × 6 套景群；不会打开游戏。', async () => {
    $('loadMockBtn').classList.remove('on');
    const v = $('seed').value.trim(), q = $('qid').value, reg = $('region').value;
    if (q.startsWith('mock:')) throw Error('模拟样本无后端生成器，请选择真实关卡 Q 编号');
    const d = await job('generate', { qid: q, region: reg, seed: v === '' ? null : Number(v) });
    renderSet(d);
    status('完成。' + (d.top.length === 3 ? '三优已同屏。' : `真实通过的优选仅 ${d.top.length} 张。`));
  });

  $('frozen').onclick = () => { $('loadMockBtn').classList.remove('on'); openSelectedQid(); };
  $('loadAllBatch').onclick = () => perform('正在批量载入全部已定稿关卡组…', () => loadAllFrozenGroups());
  $('synthLoadAll').onclick = () => perform('正在批量载入全部已定稿关卡组…', () => loadAllFrozenGroups());
  if ($('wallLoadAll')) $('wallLoadAll').onclick = () => perform('正在批量载入全部已定稿关卡组…', () => loadAllFrozenGroups());
  if ($('plannerLoadAll')) $('plannerLoadAll').onclick = () => perform('正在批量载入全部真实候选并同步至 300 关规划…', () => loadAllFrozenGroups());
  $('loadMockBtn').onclick = openMockDeck;
  if ($('loadDerivedBtn')) $('loadDerivedBtn').onclick = loadDerivedEscortLong;

  $('importJsonBtn').onclick = () => $('importJsonFile').click();
  $('importJsonFile').onchange = e => { handleLocalJsonImport(e.target.files?.[0]); e.target.value = ''; };

  // View modes
  $('modeSingle').onclick = () => setViewMode('single');
  $('modeCompare').onclick = () => { st.compareModeKind = 'triplet'; setViewMode('compare'); };
  $('modeDiff').onclick = () => setViewMode('diff');
  if ($('modeWall')) $('modeWall').onclick = () => setViewMode('wall');
  $('modeSynthesis').onclick = () => setViewMode('synthesis');
  if ($('modePlanner')) $('modePlanner').onclick = () => setViewMode('planner');

  $('cmpTriplet').onclick = () => { st.compareModeKind = 'triplet'; buildCompareBoard(); };
  $('cmpPrevGroup').onclick = () => { st.compareModeKind = 'prev'; buildCompareBoard(); };
  $('cmpMostSimilar').onclick = () => { st.compareModeKind = 'similar'; buildCompareBoard(); };
  $('cmpClose').onclick = () => setViewMode('single');
  $('diffClose').onclick = () => setViewMode('single');
  $('synthClose').onclick = () => setViewMode('single');
  if ($('wallClose')) $('wallClose').onclick = () => setViewMode('single');
  if ($('plannerClose')) $('plannerClose').onclick = () => setViewMode('single');
  $('jumpDiffBtn').onclick = () => setViewMode('diff');
  $('cmpSyncLayers').onchange = paintCompareBoard;
  $('diffBaseSelect').onchange = paintDiffBoard;
  if ($('q03q08OverlayToggle')) $('q03q08OverlayToggle').onchange = () => renderQ03Q08CaseStudy(getAllBatchRows());

  // Rule View Mode Switcher (Historical Frozen vs Trial v4 Live Rules vs Diff Overlay)
  if ($('ruleFrozen')) $('ruleFrozen').onclick = () => setRuleViewMode('frozen');
  if ($('ruleEffective')) $('ruleEffective').onclick = () => setRuleViewMode('effective');
  if ($('ruleDiff')) $('ruleDiff').onclick = () => setRuleViewMode('diff');

  // Thumbnail Wall & Blind Mode controls
  ['wallFltQid', 'wallFltRec', 'wallFltTier', 'wallFltKind', 'wallBlindToggle', 'wallRoadOnlyToggle', 'wallIncludeCatalog'].forEach(id => {
    const n = $(id);
    if (n) n.onchange = () => { if (st.viewMode === 'wall') renderThumbnailWall(); };
  });

  // 300-Level Planner Controls
  if ($('plannerWindowSize')) $('plannerWindowSize').onchange = () => {
    plannerState.windowSize = Number($('plannerWindowSize').value) || 10;
    plannerState.windowStart = 0;
    renderPlannerBoard();
  };
  if ($('plannerStepPrev')) $('plannerStepPrev').onclick = () => {
    plannerState.windowStart = Math.max(0, plannerState.windowStart - Math.min(10, plannerState.windowSize));
    renderPlannerBoard();
  };
  if ($('plannerStepNext')) $('plannerStepNext').onclick = () => {
    const total = plannerState.activeZone < 0 ? plannerState.slots.length : plannerState.slots.filter(s => s.zoneIndex === plannerState.activeZone).length;
    plannerState.windowStart = Math.min(Math.max(0, total - plannerState.windowSize), plannerState.windowStart + Math.min(10, plannerState.windowSize));
    renderPlannerBoard();
  };
  if ($('plannerPerZoneCount')) $('plannerPerZoneCount').onchange = () => {
    const v = Math.max(5, Math.min(80, Number($('plannerPerZoneCount').value) || 50));
    pushPlannerUndo(`调整每区关数为 ${v}`);
    plannerState.zoneCounts = [v, v, v, v, v, v];
    buildDefault300Plan(true);
    plannerState.windowStart = 0;
    renderPlannerBoard();
    status(`已将六区各设为 ${v} 关（总计 ${v * 6} 关），锁定槽位已保留。`);
  };
  if ($('plannerSimThresh')) $('plannerSimThresh').onchange = () => {
    plannerState.config.simWarnThreshold = Math.max(0.2, Math.min(0.9, Number($('plannerSimThresh').value) / 100));
    renderPlannerBoard();
  };
  if ($('plannerUndo')) $('plannerUndo').onclick = undoPlanner;
  if ($('plannerRedo')) $('plannerRedo').onclick = redoPlanner;
  if ($('plannerCompareBtn')) $('plannerCompareBtn').onclick = openPlannerZoomCompare;
  if ($('plannerCompareClose')) $('plannerCompareClose').onclick = () => $('plannerCompareDialog')?.close();
  if ($('plannerPickerClose')) $('plannerPickerClose').onclick = () => $('plannerPickerDialog')?.close();
  if ($('plannerPickerSearch')) $('plannerPickerSearch').oninput = e => renderPlannerPickerOptions(e.target.value);
  if ($('plannerResetDraft')) $('plannerResetDraft').onclick = () => {
    pushPlannerUndo('重置300关草案');
    buildDefault300Plan(false);
    renderPlannerBoard();
    status('已按真实候选优先 + 低频趣味/奇物节拍重新生成独立草案。');
  };
  if ($('plannerExportJson')) $('plannerExportJson').onclick = exportPlannerJson;
  if ($('plannerExportMd')) $('plannerExportMd').onclick = exportPlannerAuditReport;
  if ($('plannerImportBtn')) $('plannerImportBtn').onclick = () => $('plannerImportFile').click();
  if ($('plannerImportFile')) $('plannerImportFile').onchange = e => {
    const file = e.target.files?.[0];
    e.target.value = '';
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      try {
        const n = importPlannerJson(JSON.parse(String(reader.result)));
        status(`已从「${file.name}」导入 ${n} 关规划草案（未写入正式300关）。`);
      } catch (err) {
        status('导入规划 JSON 失败：' + err.message, true);
      }
    };
    reader.readAsText(file, 'utf-8');
  };

  // Filters
  ['fltRegion', 'fltMech', 'fltFamily', 'fltMouths', 'fltRoute', 'fltSpace', 'fltTactic', 'fltRisk', 'fltVerdict'].forEach(id => {
    const n = $(id);
    if (!n) return;
    n.onchange = () => {
      refreshThumbBadges();
      if (st.viewMode === 'compare') buildCompareBoard();
      if (st.viewMode === 'synthesis') renderSynthesisBoard();
      if (st.viewMode === 'wall') renderThumbnailWall();
    };
  });

  // Rail Tabs
  document.querySelectorAll('.rail-tab').forEach(tab => {
    tab.onclick = () => {
      const target = tab.dataset.rail;
      st.activeRail = target;
      document.querySelectorAll('.rail-tab').forEach(t => {
        const on = t.dataset.rail === target;
        t.classList.toggle('on', on);
        t.setAttribute('aria-selected', String(on));
      });
      $('paneEdit').hidden = target !== 'edit';
      $('paneQuality').hidden = target !== 'quality';
      $('paneNotes').hidden = target !== 'notes';
    };
  });

  // Layer checkboxes
  ['realScene', 'arrows', 'laneIds', 'mouths', 'solid', 'occ', 'treasures', 'seals', 'names', 'tactics', 'rangeBands', 'cover', 'waveDirs', 'congestion', 'homeRisk', 'specialLayer'].forEach(id => {
    const n = $(id);
    if (!n) return;
    n.onchange = () => {
      if (id === 'waveDirs') $('waveDirSelect').hidden = !n.checked;
      if (id === 'treasures') setEditTarget('宝箱');
      else if (id === 'seals') setEditTarget('封禁格');
      else if (id === 'names') setEditTarget('景群');
      else if (id === 'laneIds' || id === 'arrows') setEditTarget('道路（只读锁定）');
      queuePaint();
    };
  });
  $('waveDirSelect').onchange = () => { st.waveDirIndex = Number($('waveDirSelect').value); queuePaint(); };

  // Zoom controls & Lightbox
  $('zoomIn').onclick = () => { st.zoom = Math.min(2.2, Math.round((st.zoom + 0.25) * 100) / 100); applyZoom(); };
  $('zoomOut').onclick = () => { st.zoom = Math.max(1, Math.round((st.zoom - 0.25) * 100) / 100); applyZoom(); };
  $('zoomReset').onclick = () => { st.zoom = 1; applyZoom(); };
  $('openLightbox').onclick = () => {
    if (!st.current) return;
    $('lightboxTitle').textContent = $('selection').textContent;
    st.lbZoom = 1;
    $('lightboxCanvas').style.width = '100%';
    $('lbZoomVal').textContent = '100%';
    $('lightbox').showModal();
    drawMap($('lightboxCanvas'), st.current.data);
  };
  $('lbZoomIn').onclick = () => { st.lbZoom = Math.min(2.5, Math.round((st.lbZoom + 0.25) * 100) / 100); $('lightboxCanvas').style.width = Math.round(st.lbZoom * 100) + '%'; $('lbZoomVal').textContent = Math.round(st.lbZoom * 100) + '%'; };
  $('lbZoomOut').onclick = () => { st.lbZoom = Math.max(1, Math.round((st.lbZoom - 0.25) * 100) / 100); $('lightboxCanvas').style.width = Math.round(st.lbZoom * 100) + '%'; $('lbZoomVal').textContent = Math.round(st.lbZoom * 100) + '%'; };
  $('lbZoomReset').onclick = () => { st.lbZoom = 1; $('lightboxCanvas').style.width = '100%'; $('lbZoomVal').textContent = '100%'; };
  $('lbClose').onclick = () => $('lightbox').close();
  $('lightboxCanvas').onclick = e => handleCanvasPick($('lightboxCanvas'), e);

  // Quick verdict / favorite / tier buttons & Notes panel
  document.querySelectorAll('.verdict-quick .vbtn').forEach(b => {
    b.onclick = () => {
      const c = st.current?.data;
      if (!c) return;
      if (b.id === 'vFav') {
        setNote(c, { favorite: !getNote(c).favorite });
      } else {
        const cur = getNote(c).verdict;
        setNote(c, { verdict: cur === b.dataset.verdict ? '' : b.dataset.verdict });
      }
      refreshThumbBadges();
      syncNotesPanel();
      if (st.viewMode === 'synthesis') renderSynthesisBoard();
      if (st.viewMode === 'wall') renderThumbnailWall();
    };
  });
  $('verdictSelect').onchange = () => {
    const c = st.current?.data;
    if (!c) return;
    setNote(c, { verdict: $('verdictSelect').value });
    refreshThumbBadges();
    syncNotesPanel();
    if (st.viewMode === 'synthesis') renderSynthesisBoard();
  };
  if ($('tierSelect')) $('tierSelect').onchange = () => {
    const c = st.current?.data;
    if (!c) return;
    setNote(c, { tier: $('tierSelect').value });
    refreshThumbBadges();
    syncNotesPanel();
    if (st.viewMode === 'synthesis') renderSynthesisBoard();
  };
  document.querySelectorAll('#reviewTags input').forEach(inp => {
    inp.onchange = () => {
      const c = st.current?.data;
      if (!c) return;
      const tags = [...document.querySelectorAll('#reviewTags input:checked')].map(x => x.value);
      setNote(c, { tags });
      syncNotesPanel();
    };
  });
  $('reviewComment').oninput = () => {
    const c = st.current?.data;
    if (!c) return;
    setNote(c, { comment: $('reviewComment').value });
    syncNotesPanel();
  };
  $('exportNotesJson').onclick = () => { exportReviewNotes('json'); status('已独立导出审核意见 JSON（不覆盖冻结数据）。'); };
  $('exportNotesMd').onclick = () => { exportReviewNotes('md'); status('已独立导出审核意见 Markdown。'); };
  $('importNotesBtn').onclick = () => $('importNotesFile').click();
  $('importNotesFile').onchange = e => {
    const file = e.target.files?.[0];
    e.target.value = '';
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      try {
        const parsed = JSON.parse(String(reader.result));
        const n = restoreReviewNotesFromPayload(parsed, true);
        refreshThumbBadges();
        syncNotesPanel();
        if (st.viewMode === 'synthesis') renderSynthesisBoard();
        if (st.viewMode === 'wall') renderThumbnailWall();
        status(`已从「${file.name}」恢复 ${n} 条审核标注。`);
      } catch (err) {
        status('恢复审核记录失败：' + err.message, true);
      }
    };
    reader.readAsText(file, 'utf-8');
  };
  $('clearRiskPing').onclick = () => { st.riskPing = null; queuePaint(); };

  // Real Backend Edit Buttons
  $('editScene').onclick = () => edit('scene', '景群');
  $('editBox').onclick = () => edit('treasure', '宝箱');
  $('editSeal').onclick = () => edit('seal', '封禁格');
  $('editAtmos').onclick = () => edit('atmosphere', '环境氛围');

  $('actor').onchange = () => { actorInfo(); if (getSpecial(st.current?.data)?.kind === 'dual') renderSpecialBar(st.current.data); };
  $('skin').onchange = () => { updateSkinInfo(); queuePaint(); };
  $('mainmap').onclick = e => handleCanvasPick($('mainmap'), e);

  // History & Branch navigation
  $('undo').onclick = () => perform('正在恢复上一版…', () => selectHist(st.index - 1));
  $('redo').onclick = () => perform('正在恢复下一版…', () => selectHist(st.index + 1));
  $('history').onchange = () => perform('正在读取选定版本…', () => selectHist(Number($('history').value)));
  $('openBranch').onclick = () => perform('正在重新打开历史分支…', async () => {
    const key = $('branches').value;
    let d;
    if (st.snapshots.has(key) && (key.startsWith('mock-') || key.startsWith('local-'))) {
      d = { key, data: st.snapshots.get(key), history: [{ key, why: '分支恢复' }] };
    } else {
      d = await api('item/' + key);
    }
    st.trail = d.history;
    st.index = st.trail.length - 1;
    st.sel = -1;
    st.locks.clear();
    document.querySelectorAll('.thumb').forEach((b, i) => b.setAttribute('aria-pressed', String(st.set.top[i]?.key === d.key)));
    renderCurrent(d);
    status('已恢复所选分支，未删除本次看过的其他版本。');
  });

  // Save & Restore (backend)
  $('save').onclick = () => perform('正在保存固定坐标与版本历史…', async () => {
    const r = await api('save', { key: st.current.key });
    $('result').textContent = `${r.path} · ${r.history} 节点 · SHA256 ${r.hash.slice(0, 16)}…`;
    $('playhelp').replaceChildren(el('small', r.play ? '项目根目录手动运行（需先关闭已有 Godot，独立隔离档）：' : '此为跨区探索版本，不启动/不登记为正式样板。'));
    if (r.play) $('playhelp').append(el('code', r.play));
    refreshSaved((await api('saves')).saves);
    $('saved').value = r.slug;
    status('已保存至磁盘。关掉审图台也能用此版本和历史。');
  });

  $('restore').onclick = () => perform('正在验证磁盘快照…', async () => {
    const r = await api('restore', { slug: $('saved').value });
    st.trail = r.history;
    st.index = st.trail.length - 1;
    document.querySelectorAll('.thumb').forEach(b => b.setAttribute('aria-pressed', 'false'));
    st.locks.clear();
    st.sel = -1;
    renderCurrent(r);
    status('从磁盘恢复成功，可按历史回溯。');
  });
}

async function loadDerivedEscortLong() {
  if (st.busy) return;
  await perform('正在载入 Trial v4 加长护送派生对照图 Q18-A-LONG…', async () => {
    const r = await api('derived');
    const items = r.items || [];
    const target = items.find(x => x.raw?.id === 'Q18-A-LONG') || items[0];
    if (!target) {
      status('未发现已生成的派生对照图');
      return;
    }
    $('releaseVersion').value='trial_v4';
    renderSet({ brief: target.raw.brief, recommended: target.raw.id, top: [target], frozen: false });
    setViewMode('single');
    status(`已载入派生加长护送对照：${target.raw.id}（36步 · 7波4段 · 4-6格安全伏击）`);
  });
}

(async () => {
  install();
  installM67();
  try {
    const s = await api('session');
    st.token = s.token;
    st.art = s.art;
    populateQidSelect(s);
    refreshSaved(s.saves || []);
    const firstQ = st.availableQids.find(q => s.frozen?.[q]);
    if (firstQ) {
      $('qid').value = firstQ;
      await perform(`正在载入 ${firstQ} 的三张固定候选…`, async () => {
        const fixed = await api('frozen', { qid: firstQ });
        $('seed').value = String(fixed.brief.seed);
        renderSet(fixed);
        status(`已载入 ${firstQ} 固定推荐（可用实时冻结：${Object.keys(s.frozen).join(', ')}）。`);
      });
    } else {
      status('未发现已冻结候选。请选择需求并点击“生成并筛选候选”。');
    }
    lockButtons(false);
  } catch (e) {
    status('无法连接本机审图工具：' + e.message, true);
  }
})();
