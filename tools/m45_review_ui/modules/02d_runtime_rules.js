/* Latest Playtest Rules Sync & Historical Frozen (raw) vs Official Backend Effective Projection (m45.effective-policy/3.1)
 *
 * Reads DOT's official backend projection (`row.effective` + `row.raw`) whenever present.
 * When backend fields are NOT present (e.g., standalone local JSON import or dev mock):
 *  - Explicitly displays "后端实战投影尚未同步（缺少 effective 投影字段）"
 *  - Falls back to transparent deterministic source-rule mirror (m45_q04.gd / m45_session.gd / m45_q07.gd)
 *  - NEVER double-shrinks guard range and NEVER fabricates Godot combat pass receipts!
 */
'use strict';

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
