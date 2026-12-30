/* Main Workbench Controller (Single, A/B/C Compare, Diff, 90-Map Wall + Blind Mode, Global Audit, 300-Level Planner) */
'use strict';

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
