/* 90-Map Lazy Thumbnail Wall + Blind Fun/Curio Mode + A/B/C Gameplay-Impact Diff + Guard Seat Quality & Runtime Diff Inspector */
'use strict';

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
