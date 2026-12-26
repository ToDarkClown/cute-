/* Q04–Q08 Special Mechanism Visualization + Q02 Outpost Overlay + Latest Runtime Rule Diff (Q04/Q07) */
'use strict';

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
