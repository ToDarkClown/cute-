/* Global 90-Map Route Similarity (Mirror/Rotate/Translate/Variant/IO/Structure),
 * Dedicated Q03-C vs Q08-C Case Study, Landscape Repetition Audit & Synthesis Board */
'use strict';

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
