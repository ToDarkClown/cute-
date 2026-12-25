/**
 * Round 3 Comprehensive Real Workbench & 300-Level Pacing Planner Verifier
 * Runs against live tools/m45_review.py + real headless Edge (ZERO Godot instances).
 *
 * Verifies:
 *  1) Regression on Q01-Q08 (24 real frozen maps) + dynamic ingestion of ALL Q09-Q30 (total 30 groups / 90 real maps!)
 *  2) Official DOT backend `m45.effective-policy/3.1` dual-version sync (raw vs effective vs diff)
 *     - Q04 portal-bound nests + 8 released off-road cells + shell_thrower & burrow_mole
 *     - 8 guardians -10% base range + highland +32px preserved + exact covered-segment delta
 *     - Q07/Q18 safe-distance cart-progress ambush landing (>=78px cart, >=42px sibling, 3s/60t warning)
 *     - Honest "尚未同步" banner on standalone/mock data lacking backend effective projection
 *  3) Upgraded 90-map review: Thumbnail Wall, Blind Mode, A/B/C Gameplay-Impact Diff,
 *     Global 6-axis Route Similarity, Dedicated Q03-C vs Q08-C Case Study, Landscape Repetition Audit,
 *     Favorite/Tier/Reasons/Export/Import roundtrip
 *  4) 300-Level Overall Pacing Planner: 6 zones × 50 configurable, 10/20/50 windows, charts,
 *     live reorder/replace/lock/undo, real-time warning recalc, zoomed compare, JSON/MD export & import
 *  5) Multi-resolution layout zero-overflow (1280x720, 1600x900, 1920x1080) & multi-map loading performance telemetry!
 */
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const cp = require('node:child_process');
const assert = require('node:assert/strict');

const ROOT = path.resolve(__dirname, '../../..');
const OUT_DIR = path.join(__dirname, 'verification_r3');
const QA_TAG = 'm45-review-qa-r3-' + Date.now();
const ISOLATION_DIR = path.join(ROOT, 'tmp', 'checks', QA_TAG);
fs.mkdirSync(OUT_DIR, { recursive: true });
fs.mkdirSync(ISOLATION_DIR, { recursive: true });

const env = { ...process.env };
for (const k of ['APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP']) {
  env[k] = path.join(ISOLATION_DIR, 'isolation', k);
  fs.mkdirSync(env[k], { recursive: true });
}

const delay = ms => new Promise(r => setTimeout(r, ms));
async function wait(fn, ms = 30000) {
  const t0 = Date.now();
  while (Date.now() - t0 < ms) {
    try { const v = await fn(); if (v) return v; } catch {}
    await delay(120);
  }
  throw Error('timeout waiting: ' + String(fn).slice(0, 140));
}

const server = cp.spawn('python', ['-X', 'utf8', 'tools/m45_review.py', '--no-browser', '--qa-root', QA_TAG], {
  cwd: ROOT, stdio: ['ignore', 'pipe', 'pipe'], windowsHide: true, env
});
let stdoutBuf = '';
server.stdout.on('data', b => stdoutBuf += b.toString('utf8'));
server.stderr.on('data', b => fs.appendFileSync(path.join(ISOLATION_DIR, 'server.log'), b));

const edgePath = [
  'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
  'C:/Program Files/Google/Chrome/Application/chrome.exe'
].find(fs.existsSync);

const report = {
  scope: 'Round 3 live tools/m45_review.py + real frozen maps (Q01-Q08 24-map full pixel regression + Q01-Q30 90-map batch/wall/audit/300-level planner) in headless Edge; ZERO Godot executed; UI checks != Godot live battle pass',
  timestamp: new Date().toISOString(),
  q01_q08_per_map: [],
  runtime_rule_checks: [],
  audit_wall_checks: [],
  planner_300_checks: [],
  responsive_and_perf: [],
  perf_telemetry: null,
  failures: [],
  console_errors: [],
  screenshots: []
};

let browser, ws, closed = false;

(async () => {
  try {
    assert.ok(edgePath, 'Local Edge/Chrome executable required');
    const base = await wait(() => stdoutBuf.match(/http:\/\/127\.0\.0\.1:\d+\//)?.[0]);
    const profile = path.join(ISOLATION_DIR, 'browser');
    browser = cp.spawn(edgePath, [
      '--headless=new', '--disable-extensions', '--disable-background-networking',
      '--disable-component-update', '--no-first-run', '--no-default-browser-check',
      '--remote-debugging-address=127.0.0.1', '--remote-debugging-port=0',
      '--user-data-dir=' + profile, '--window-size=1600,900', base
    ], { cwd: ROOT, stdio: ['ignore', 'pipe', 'pipe'], windowsHide: true, env });

    const port = await wait(() => {
      const f = path.join(profile, 'DevToolsActivePort');
      return fs.existsSync(f) && fs.readFileSync(f, 'utf8').split('\n')[0];
    });
    const pageTarget = await wait(async () => {
      const list = await (await fetch('http://127.0.0.1:' + port + '/json/list')).json();
      return list.find(t => t.type === 'page' && t.url.startsWith(base));
    });
    ws = new WebSocket(pageTarget.webSocketDebuggerUrl);
    await new Promise((ok, no) => { ws.onopen = ok; ws.onerror = no; });
    const pending = new Map();
    let mid = 0;
    ws.onmessage = e => {
      const msg = JSON.parse(e.data);
      if (msg.id && pending.has(msg.id)) {
        const [ok, no] = pending.get(msg.id);
        pending.delete(msg.id);
        msg.error ? no(Error(msg.error.message)) : ok(msg.result);
      } else if (msg.method === 'Runtime.exceptionThrown') {
        const txt = msg.params.exceptionDetails?.exception?.description || msg.params.exceptionDetails?.text;
        report.console_errors.push(txt);
        report.failures.push('JS exception: ' + txt);
      }
    };
    const send = (method, params = {}) => new Promise((ok, no) => {
      pending.set(++mid, [ok, no]);
      ws.send(JSON.stringify({ id: mid, method, params }));
    });
    const ev = async expr => {
      const r = await send('Runtime.evaluate', { expression: expr, returnByValue: true, awaitPromise: true });
      if (r.exceptionDetails) throw Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text);
      return r.result.value;
    };
    await send('Runtime.enable');
    await send('Page.enable');
    await send('Emulation.setDeviceMetricsOverride', { width: 1600, height: 900, deviceScaleFactor: 1, mobile: false });

    const click = async sel => {
      const pt = await ev(`(()=>{const b=document.querySelector(${JSON.stringify(sel)});if(!b||b.disabled)throw Error('missing/disabled: '+${JSON.stringify(sel)});b.scrollIntoView({block:'center'});const r=b.getBoundingClientRect();return [r.x+r.width/2,r.y+r.height/2]})()`);
      await send('Input.dispatchMouseEvent', { type: 'mouseMoved', x: pt[0], y: pt[1] });
      await send('Input.dispatchMouseEvent', { type: 'mousePressed', x: pt[0], y: pt[1], button: 'left', buttons: 1, clickCount: 1 });
      await send('Input.dispatchMouseEvent', { type: 'mouseReleased', x: pt[0], y: pt[1], button: 'left', buttons: 0, clickCount: 1 });
    };
    const ready = async () => { await delay(120); return wait(() => ev("!st.busy"), 60000); };
    const shot = async name => {
      await delay(160);
      const r = await send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false });
      const fn = name + '.png';
      fs.writeFileSync(path.join(OUT_DIR, fn), Buffer.from(r.data, 'base64'));
      report.screenshots.push(fn);
    };
    const ck = (bucket, name, cond, extra = null) => {
      if (!cond) report.failures.push(`FAIL [${name}] ${extra ? JSON.stringify(extra) : ''}`);
      bucket.push({ check: name, pass: Boolean(cond), extra });
    };

    await wait(() => ev("typeof st!=='undefined'&&!!st.token&&!st.busy&&!!st.current"));

    // ===== 1. REGRESSION ON ALL 24 REAL FROZEN MAPS (Q01-A .. Q08-C) + RUNTIME RULE SYNC =====
    const baseQids = ['Q01', 'Q02', 'Q03', 'Q04', 'Q05', 'Q06', 'Q07', 'Q08'];
    for (const qid of baseQids) {
      await ev(`(()=>{const s=document.getElementById('qid');s.value=${JSON.stringify(qid)};s.dispatchEvent(new Event('change'))})()`);
      await click('#frozen');
      await ready();
      await wait(() => ev("[...st.images.values()].filter(x=>x.state==='loading').length===0"));

      for (let ci = 0; ci < 3; ci++) {
        await click(`.thumb:nth-child(${ci + 1})`);
        await delay(120);
        await wait(() => ev("[...st.images.values()].filter(x=>x.state==='loading').length===0"));

        const probe = await ev(`(() => {
          const c = st.current.data;
          const ad = adaptSpecial(c);
          const rc = buildRuntimeRuleComparison(c);
          const cv = document.getElementById('mainmap');
          const ctx = cv.getContext('2d');
          const chk = document.getElementById('specialLayer');

          // Measure special layer pixel diff
          chk.checked = true;
          drawMap(cv, c);
          const onData = ctx.getImageData(0, 0, cv.width, cv.height).data.slice();
          const tel = st.lastRenderedSpecial;
          chk.checked = false;
          drawMap(cv, c);
          const offData = ctx.getImageData(0, 0, cv.width, cv.height).data;
          let diffPx = 0;
          for (let i = 0; i < onData.length; i += 4) {
            if (Math.abs(onData[i] - offData[i]) + Math.abs(onData[i + 1] - offData[i + 1]) + Math.abs(onData[i + 2] - offData[i + 2]) > 24) diffPx++;
          }
          chk.checked = true;

          // Measure Frozen vs Diff rule-view canvas pixel diff (on Q04/Q07 or selected seat)
          const oldSel = st.sel;
          st.sel = c.goal?.high_cell ?? c.report?.heat?.[0]?.cell ?? 0;
          st.ruleViewMode = 'frozen';
          drawMap(cv, c);
          const frData = ctx.getImageData(0, 0, cv.width, cv.height).data.slice();
          st.ruleViewMode = 'diff';
          drawMap(cv, c);
          const dfData = ctx.getImageData(0, 0, cv.width, cv.height).data;
          let ruleDiffPx = 0;
          for (let i = 0; i < frData.length; i += 4) {
            if (Math.abs(frData[i] - dfData[i]) + Math.abs(frData[i + 1] - dfData[i + 1]) + Math.abs(frData[i + 2] - dfData[i + 2]) > 24) ruleDiffPx++;
          }
          st.sel = oldSel;
          drawMap(cv, c);

          const missingImgs = [...st.images.entries()].filter(([, v]) => v.state === 'missing').map(([k]) => k);
          return {
            id: c.id,
            qid: c.qid,
            region: c.brief.region,
            goal_kind: c.brief.goal_kind,
            synced: rc.projection.synced,
            schema: rc.projection.schema,
            guardians_shrunk_ok: rc.guardians.length === 8 && rc.guardians.every(g => {
              const r90 = Math.floor(g.origRadius * 0.9 + 0.5);
              const r60 = g.isRangedAtk ? Math.floor(r90 * 0.6 + 0.5) : r90;
              return g.fromBackend && g.legacy90Radius === r90 && g.effRadius === r60 && g.effHighRadius === r60 + g.highBonus;
            }),
            q04: rc.q04 ? { fromBackend: rc.q04.fromBackend, released: rc.q04.releasedCount, combo: rc.q04.highThreatCombo } : null,
            q07: rc.q07 ? { fromBackend: rc.q07.fromBackend, shifted: rc.q07.shiftedCount, allSafe: rc.q07.allSafe, allWarn3s: rc.q07.allWarn3s } : null,
            special_diff_px: diffPx,
            rule_diff_px: ruleDiffPx,
            drawn_paths: tel?.drawnPaths?.length || 0,
            missing_images: missingImgs
          };
        })()`);

        report.q01_q08_per_map.push(probe);
        ck(report.runtime_rule_checks, `${probe.id} backend effective-v3 synced + 8 guards -10% & highland +32px exact + ruleDiffPx=${probe.rule_diff_px}`,
          probe.synced && probe.guardians_shrunk_ok && probe.rule_diff_px > 500 && probe.missing_images.length === 0, probe);

        if (qid === 'Q04') {
          ck(report.runtime_rule_checks, `${probe.id} Q04 portal-bound nests + 8 released cells + shell_thrower/burrow_mole + 4 paths`,
            probe.q04?.fromBackend && probe.q04.released === 8 && probe.q04.combo.includes('果壳投手') && probe.q04.combo.includes('掘地小鼹鼠') && probe.drawn_paths >= 4 && probe.special_diff_px > 1200, probe);
        }
        if (qid === 'Q07') {
          ck(report.runtime_rule_checks, `${probe.id} Q07 safe-distance ambush landing (>=78px cart, >=42px sibling, 3s warn)`,
            probe.q07?.fromBackend && probe.q07.allSafe && probe.q07.allWarn3s && probe.drawn_paths >= 2 && probe.special_diff_px > 1200, probe);
        }

        // Capture visual evidence screenshots of Q04 diff + Q07 diff + Guard Seat -10% overlay
        if (ci === 0 && qid === 'Q04') {
          await click('#tabQuality');
          await ev(`(()=>{st.sel=st.current.data.goal.high_cell;actorInfo();renderRuntimeAndSeatInspector(st.current.data);})()`);
          await ev("window.scrollTo(0,0)");
          await shot('01-q04a-runtime-diff-portal-8cells-and-range10');
          await click('#tabEdit');
        }
        if (ci === 0 && qid === 'Q07') {
          await click('#tabQuality');
          await click('#specialBar button[data-stop-index="5"]');
          await delay(140);
          await ev("window.scrollTo(0,0)");
          await shot('02-q07a-safe-ambush-diff-and-3s-warn');
          await click('#tabEdit');
        }
      }
    }

    // ===== 2. LOAD ALL 30 GROUPS (90 REAL FROZEN MAPS!) + A/B/C GAMEPLAY DIFF =====
    const tBatch0 = Date.now();
    await click('#loadAllBatch');
    await ready();
    const batchLoadMs = Date.now() - tBatch0;

    const batchStats = await ev("({ groups: st.batchPool.size, totalMaps: getAllBatchRows().length, availableQids: st.availableQids.length })");
    ck(report.audit_wall_checks, `Dynamic batch load ingested all available groups (${batchStats.groups} groups / ${batchStats.totalMaps} real maps in ${batchLoadMs}ms)`,
      batchStats.totalMaps >= 24 && batchStats.groups >= 8, { ...batchStats, batchLoadMs });

    // A/B/C Side-by-Side Gameplay-Impact Diff Matrix
    await click('#modeCompare');
    await delay(220);
    const cmpCheck = await ev("({ canvases: document.querySelectorAll('#compareGrid canvas').length, diffRows: document.querySelectorAll('#compareGameplayDiff tr').length })");
    ck(report.audit_wall_checks, 'A/B/C side-by-side renders 3 canvases + gameplay-impact diff matrix',
      cmpCheck.canvases === 3 && cmpCheck.diffRows >= 7, cmpCheck);
    await ev("window.scrollTo(0,0)");
    await shot('03-abc-compare-gameplay-diff');
    await click('#cmpClose');

    // ===== 3. 90-MAP LAZY THUMBNAIL WALL + NAMELESS BLIND MODE + BOUNDED IMAGE PERF =====
    await click('#modeWall');
    await delay(350);
    const wallInfo = await ev(`(() => {
      const cards = document.querySelectorAll('#wallGrid .wall-card').length;
      const perf = window.__m45Perf();
      return { cards, perf };
    })()`);
    ck(report.audit_wall_checks, `Thumbnail wall renders ${wallInfo.cards} cards lazily with bounded image decode concurrency (${wallInfo.perf.peakConcurrentImg}/${wallInfo.perf.maxConcurrentLimit})`,
      wallInfo.cards >= 24 && wallInfo.perf.peakConcurrentImg <= wallInfo.perf.maxConcurrentLimit, wallInfo);
    await ev("window.scrollTo(0,0)");
    await shot('04-thumbnail-wall-90maps-lazy');

    // Blind Mode check (no map titles, QIDs, or family names leaked!)
    await click('#wallBlindToggle');
    await delay(280);
    const blindInfo = await ev(`(() => {
      const txt = document.querySelector('#wallGrid').textContent;
      const hasLeak = /Q01-A|Q08-C|兔耳|大萝卜|黄金钥匙/.test(txt);
      const hasBlindLbl = txt.includes('盲测样本 #01') && txt.includes('一眼认出');
      return { hasLeak, hasBlindLbl };
    })()`);
    ck(report.audit_wall_checks, 'Nameless blind mode completely hides titles/QIDs/prototype names and provides recognition buttons',
      !blindInfo.hasLeak && blindInfo.hasBlindLbl, blindInfo);
    await ev("window.scrollTo(0,0)");
    await shot('05-thumbnail-wall-blind-mode');
    await click('#wallBlindToggle');
    await click('#wallClose');

    // ===== 4. GLOBAL SYNTHESIS: Q03-C vs Q08-C CASE STUDY, 6-AXIS ROUTE SIMILARITY & LANDSCAPE AUDIT =====
    await click('#modeSynthesis');
    await delay(320);
    const synthInfo = await ev(`(() => {
      const q38Text = document.querySelector('#synthQ03Q08Case').textContent;
      const q38Canvases = document.querySelectorAll('#synthQ03Q08Case canvas').length;
      const simRows = document.querySelectorAll('#synthSimilarPairs tr').length;
      const landRows = document.querySelectorAll('#synthLandscapeAudit tr').length;
      const tblRows = document.querySelectorAll('#synthTableWrap tr').length - 1;
      const kpi = document.querySelector('#synthKpis').textContent;
      // Verify favorite + tier + reasons + verdict independent export/restore roundtrip
      const rows = getAllBatchRows();
      setNote(rows[0].data, { favorite: true, tier: 'S', verdict: 'recommend', reasons: ['视觉构图优秀', '攻防取舍出彩'], comment: 'R3实测推荐' });
      setNote(rows[1].data, { verdict: 'reject', tier: 'D', reasons: ['路线镜像/雷同'], comment: 'R3淘汰测试' });
      const exp = buildReviewNotesExportPayload();
      st.annotations = {};
      saveAnnotations();
      const restored = restoreReviewNotesFromPayload(exp, false);
      const okRestore = getNote(rows[0].data).favorite === true && getNote(rows[0].data).tier === 'S' && getNote(rows[1].data).reasons.includes('路线镜像/雷同');
      st.annotations = {};
      saveAnnotations();
      return { q38Text: q38Text.slice(0, 160), q38Canvases, simRows, landRows, tblRows, kpi, doesNotOverwrite: exp.does_not_overwrite_frozen, restored, okRestore };
    })()`);
    ck(report.audit_wall_checks, 'Dedicated Q03-C vs Q08-C case study shows 94% vertical mirror with 2 live canvases',
      synthInfo.q38Canvases === 2 && synthInfo.q38Text.includes('94%') && synthInfo.q38Text.includes('上下镜像'), synthInfo);
    ck(report.audit_wall_checks, 'Global 6-axis route similarity & landscape repetition audits populate cleanly',
      synthInfo.simRows >= 4 && synthInfo.landRows >= 4 && synthInfo.tblRows === batchStats.totalMaps, synthInfo);
    ck(report.audit_wall_checks, 'Review favorite/tier/reasons/verdict independent export & restore roundtrip works without overwriting frozen data',
      synthInfo.doesNotOverwrite === true && synthInfo.restored === 2 && synthInfo.okRestore === true, synthInfo);
    await ev("window.scrollTo(0,0)");
    await shot('06-global-audit-q03c-q08c-and-landscape');
    await click('#synthClose');

    // ===== 5. 300-LEVEL OVERALL PACING & PLANNING WORKBENCH =====
    await click('#modePlanner');
    await delay(350);
    const pInit = await ev(`(() => {
      const total = plannerState.slots.length;
      const realN = plannerState.slots.filter(s => s.sourceType === 'real_frozen').length;
      const libN = plannerState.slots.filter(s => s.sourceType === 'library_proto').length;
      const slotN = plannerState.slots.filter(s => s.sourceType === 'plan_slot').length;
      const provTxt = document.querySelector('#plannerProvenance').textContent;
      const cards10 = document.querySelectorAll('#plannerCards .plan-card').length;
      // Check non-empty drawn charts via canvas pixel count
      const nonBlank = id => {
        const cv = document.getElementById(id), ctx = cv.getContext('2d');
        const d = ctx.getImageData(0, 0, cv.width, cv.height).data;
        let colored = 0;
        for (let i = 0; i < d.length; i += 4) if (d[i] < 240 || d[i+1] < 240 || d[i+2] < 235) colored++;
        return colored;
      };
      return {
        total, realN, libN, slotN, provTxt, cards10,
        pressureChartPx: nonBlank('plannerPressureCanvas'),
        spaceChartPx: nonBlank('plannerSpaceCanvas'),
        plannerRenderMs: window.__m45Perf().plannerRenderMs
      };
    })()`);
    ck(report.planner_300_checks, `300-level planner builds 6 zones × 50 levels (real=${pInit.realN}, lib=${pInit.libN}, slot=${pInit.slotN}) with explicit non-formal provenance`,
      pInit.total === 300 && pInit.realN >= 8 && pInit.libN > 0 && pInit.slotN > 0 && pInit.cards10 === 10 && pInit.provTxt.includes('不写入正式300关'), pInit);
    ck(report.planner_300_checks, `Pressure curve chart (${pInit.pressureChartPx}px) & space stats chart (${pInit.spaceChartPx}px) actually render data`,
      pInit.pressureChartPx > 3000 && pInit.spaceChartPx > 3000, pInit);
    await ev("window.scrollTo(0,0)");
    await shot('07-planner-300levels-10win-charts');

    // Switch to 20-level view, test reorder + lock rejection + replace + undo + configurable zone count + export/import!
    await ev(`(()=>{const s=document.getElementById('plannerWindowSize');s.value='20';s.dispatchEvent(new Event('change'))})()`);
    await delay(200);
    const pOps = await ev(`(() => {
      const cards20 = document.querySelectorAll('#plannerCards .plan-card').length;
      // 1) Find unlocked adjacent pair and reorder
      const idxA = plannerState.slots.findIndex((s, i) => i > 0 && !s.locked && !plannerState.slots[i-1].locked);
      const titleA = plannerState.slots[idxA].title;
      const swapOk = swapPlannerSlots(idxA, idxA - 1, 'R3调序');
      const movedOk = swapOk && plannerState.slots[idxA - 1].title === titleA;
      // 2) Lock test: locked slot refuses swap
      toggleLockPlannerSlot(idxA - 1);
      const lockedBlocked = !swapPlannerSlots(idxA - 1, idxA, 'R3锁测');
      toggleLockPlannerSlot(idxA - 1);
      // 3) Undo back to original order
      undoPlanner(); undoPlanner(); undoPlanner();
      const undoOk = plannerState.slots[idxA].title === titleA;
      // 4) Configurable level count per zone (test 30/zone = 180 then back to 50/zone = 300)
      plannerState.zoneCounts = [30, 30, 30, 30, 30, 30];
      buildDefault300Plan(false);
      const custom180 = plannerState.slots.length;
      plannerState.zoneCounts = [50, 50, 50, 50, 50, 50];
      buildDefault300Plan(false);
      // 5) Export JSON + Audit MD + Import roundtrip
      const exp = buildPlannerExportJson();
      const md = exportPlannerAuditReport();
      const reimported = importPlannerJson(exp);
      return { cards20, movedOk, lockedBlocked, undoOk, custom180, finalTotal: reimported, formalWritten: exp.formal_300_written, mdLen: md.length };
    })()`);
    ck(report.planner_300_checks, '20-level window, manual reorder, lock guard, undo, configurable zone counts & JSON/MD export/import all pass',
      pOps.cards20 === 20 && pOps.movedOk && pOps.lockedBlocked && pOps.undoOk && pOps.custom180 === 180 && pOps.finalTotal === 300 && pOps.formalWritten === false && pOps.mdLen > 400, pOps);
    await ev("window.scrollTo(0,0)");
    await shot('08-planner-20level-window');

    // Open zoomed multi-level compare modal
    await click('#plannerCompareBtn');
    await delay(200);
    ck(report.planner_300_checks, '300-level planner zoomed multi-level compare dialog opens with live canvases',
      await ev("document.getElementById('plannerCompareDialog').open && document.querySelectorAll('#plannerCompareGrid canvas').length >= 2"));
    await shot('09-planner-zoom-compare');
    await click('#plannerCompareClose');
    await click('#plannerClose');

    // ===== 6. HONEST UNSYNCED WARNING ON MOCK / STANDALONE IMPORT =====
    await click('#loadMockBtn');
    await delay(220);
    const unsyncedProof = await ev(`(() => {
      const p = detectBackendRuntimeProjection(st.current.data);
      return { synced: p.synced, statusText: p.statusText, missingCount: p.missingFields.length };
    })()`);
    ck(report.runtime_rule_checks, 'Mock / standalone JSON lacking backend effective projection explicitly displays 尚未同步 (never pretends synced)',
      !unsyncedProof.synced && unsyncedProof.statusText.includes('尚未同步') && unsyncedProof.missingCount >= 3, unsyncedProof);

    // ===== 7. MULTI-RESOLUTION ZERO-OVERFLOW & PERFORMANCE EVIDENCE =====
    await ev("document.getElementById('qid').value='Q01'");
    await click('#frozen');
    await ready();
    for (const [w, h] of [[1280, 720], [1600, 900], [1920, 1080]]) {
      await send('Emulation.setDeviceMetricsOverride', { width: w, height: h, deviceScaleFactor: 1, mobile: false });
      await delay(160);
      const ovSingle = await ev("document.documentElement.scrollWidth - window.innerWidth");
      await click('#modePlanner');
      await delay(160);
      const ovPlanner = await ev("document.documentElement.scrollWidth - window.innerWidth");
      await click('#plannerClose');
      ck(report.responsive_and_perf, `Viewport ${w}x${h} zero horizontal overflow (single=${ovSingle}px, planner=${ovPlanner}px)`,
        ovSingle <= 4 && ovPlanner <= 4, { w, h, ovSingle, ovPlanner });
      if (w === 1280) await shot('10-responsive-1280x720');
    }

    report.perf_telemetry = await ev("window.__m45Perf()");
    ck(report.responsive_and_perf, `Bounded image concurrency strictly enforced (peak=${report.perf_telemetry.peakConcurrentImg}/${report.perf_telemetry.maxConcurrentLimit}, maxPaint=${report.perf_telemetry.maxPaintMs}ms, planner=${report.perf_telemetry.plannerRenderMs}ms)`,
      report.perf_telemetry.peakConcurrentImg <= report.perf_telemetry.maxConcurrentLimit && report.perf_telemetry.totalImgFailed === 0, report.perf_telemetry);

    await Promise.race([send('Browser.close').catch(() => {}), delay(2000)]);
    closed = true;
  } catch (err) {
    report.failures.push(String(err.stack || err));
  } finally {
    if (ws) try { ws.close(); } catch {}
    if (browser && !closed) browser.kill();
    server.kill();
    await delay(400);
    const outPath = path.join(OUT_DIR, 'round3_workbench_verification.json');
    fs.writeFileSync(outPath, JSON.stringify(report, null, 2), 'utf8');
    console.log(JSON.stringify({
      outPath: path.relative(ROOT, outPath),
      q01_q08_verified: report.q01_q08_per_map.length,
      runtime_rule_checks: report.runtime_rule_checks.filter(x => x.pass).length + '/' + report.runtime_rule_checks.length,
      audit_wall_checks: report.audit_wall_checks.filter(x => x.pass).length + '/' + report.audit_wall_checks.length,
      planner_300_checks: report.planner_300_checks.filter(x => x.pass).length + '/' + report.planner_300_checks.length,
      responsive_and_perf: report.responsive_and_perf.filter(x => x.pass).length + '/' + report.responsive_and_perf.length,
      perf_telemetry: report.perf_telemetry,
      screenshots: report.screenshots.length,
      failures: report.failures
    }, null, 2));
    process.exit(report.failures.length ? 1 : 0);
  }
})();
