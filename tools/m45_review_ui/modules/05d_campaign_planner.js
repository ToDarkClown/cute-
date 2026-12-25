/* 300-Level Overall Pacing & Planning Workbench (6 Zones × Configurable N Levels, Default 50/Zone = 300)
 *
 * Strict Provenance Policy:
 *  - 'real_frozen':   Real DOT frozen candidate (Q01-A..Q08-C, dynamically growing to Q09..Q30)
 *  - 'library_proto': Read-only design library simulation draft (60 strict fun/curio roads + 48 B2 scene clusters)
 *  - 'plan_slot':     Structured planning placeholder awaiting real DOT map generation
 * NEVER writes to official 300-level tables; exports independent draft JSON & Markdown audit reports.
 */
'use strict';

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
