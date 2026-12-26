/* Unified Real-Data Adapter for Q04–Q08 Special Mechanisms (backward-compatible with mock & Q01–Q03) */
'use strict';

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
