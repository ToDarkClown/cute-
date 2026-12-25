'use strict';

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
