/* 16-Layer Map Canvas Renderer (Main, Equal-Size Compare, Lightbox, Diff, Wall & Blind Mode, Guard Seat -10% Overlay) */
'use strict';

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
