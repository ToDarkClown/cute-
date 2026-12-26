/* Quality Metrics, Wave Threat Profile, Clickable Risk Locator, Version Diff, and Independent Review Store */
'use strict';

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
