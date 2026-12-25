/**
 * Round 2 Full 24-Map Real Frozen Integration Verifier (Q01-A .. Q08-C)
 * Runs against live tools/m45_review.py + real headless Edge (NO Godot).
 * Saves screenshots, per-map field readouts, canvas pixel-diff proofs, batch synthesis &
 * annotation roundtrip receipts into design/garden-guard/m45-gemini/verification_r2/.
 */
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const cp = require('node:child_process');
const assert = require('node:assert/strict');

const ROOT = path.resolve(__dirname, '../../..');
const OUT_DIR = path.join(__dirname, 'verification_r2');
const QA_TAG = 'm45-review-qa-r2-' + Date.now();
const ISOLATION_DIR = path.join(ROOT, 'tmp', 'checks', QA_TAG);
fs.mkdirSync(OUT_DIR, { recursive: true });
fs.mkdirSync(ISOLATION_DIR, { recursive: true });

const env = { ...process.env };
for (const k of ['APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP']) {
  env[k] = path.join(ISOLATION_DIR, 'isolation', k);
  fs.mkdirSync(env[k], { recursive: true });
}

const delay = ms => new Promise(r => setTimeout(r, ms));
async function wait(fn, ms = 25000) {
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
  scope: 'Round 2 live tools/m45_review.py + real frozen Q01-Q08 (24 candidates) in headless Edge; NO Godot executed',
  timestamp: new Date().toISOString(),
  per_map: [],
  mechanism_checks: [],
  batch_and_responsive: [],
  failures: [],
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
        report.failures.push('JS exception: ' + (msg.params.exceptionDetails?.exception?.description || msg.params.exceptionDetails?.text));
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
      await delay(140);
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

    const allQids = ['Q01', 'Q02', 'Q03', 'Q04', 'Q05', 'Q06', 'Q07', 'Q08'];
    for (const qid of allQids) {
      await ev(`(()=>{const s=document.getElementById('qid');s.value=${JSON.stringify(qid)};s.dispatchEvent(new Event('change'))})()`);
      await click('#frozen');
      await ready();
      await wait(() => ev("[...st.images.values()].filter(x=>x.state==='loading').length===0"));

      const topCount = await ev("st.set.top.length");
      assert.equal(topCount, 3, `${qid} must have 3 frozen candidates`);

      for (let ci = 0; ci < 3; ci++) {
        await click(`.thumb:nth-child(${ci + 1})`);
        await delay(140);
        await wait(() => ev("[...st.images.values()].filter(x=>x.state==='loading').length===0"));

        const probe = await ev(`(() => {
          const c = st.current.data;
          const ad = adaptSpecial(c);
          const cv = document.getElementById('mainmap');
          const ctx = cv.getContext('2d');
          const chk = document.getElementById('specialLayer');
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
          drawMap(cv, c);

          const largeKeys = Object.keys(c.goal?.boxes || {}).filter(k => footprint(c.goal, k).length === 4);
          let largeClickOk = null;
          if (largeKeys.length) {
            const fp = footprint(c.goal, largeKeys[0]);
            const hit = findTreasureAtCell(c.goal, fp[fp.length - 1]);
            largeClickOk = Boolean(hit && hit.isLarge && hit.cells.length === 4);
          }

          const missingImgs = [...st.images.entries()].filter(([, v]) => v.state !== 'ok').map(([k]) => k);
          const out = {
            id: c.id,
            qid: c.qid,
            region: c.brief.region,
            goal_kind: c.brief.goal_kind,
            special_kind: ad?.kind || null,
            is_mock: isMockOrLocal(c),
            mouths: (c.route.mouths || []).length,
            lengths: c.route.lengths,
            free_cells: (c.scene.free_cells || []).length,
            large_boxes: largeKeys,
            large_whole_select_ok: largeClickOk,
            home_skin: c.scene?.home?.skin_id ?? null,
            special_bar_text: document.getElementById('specialBar')?.textContent || '',
            special_canvas_diff_px: diffPx,
            drawn_paths: tel?.drawnPaths || [],
            markers_drawn: tel?.markersDrawn || 0,
            missing_images: missingImgs
          };

          if (ad?.kind === 'counterraid') {
            out.nests = ad.nests.map(n => ({ id: n.id, cell: n.cell, footprint: n.footprint, label: n.label }));
            out.north_delta = computeCounterraidDelta(c, 'north');
            out.south_delta = computeCounterraidDelta(c, 'south');
          } else if (ad?.kind === 'sluice') {
            out.fork_cell = ad.forkCell;
            out.wetland_cells = ad.wetlandCells;
            out.branches = ad.branches.map(b => ({ id: b.id, label: b.label, laneIds: b.laneIds, cellsN: b.cells.length, exclusiveN: b.exclusiveCells.length }));
            out.max_shared = ad.maxSharedCoverage;
          } else if (ad?.kind === 'dual') {
            out.baskets = ad.baskets.map(b => ({ id: b.id, cell: b.cell, hp: b.hp, label: b.label, lane: b.lane }));
            out.dual_stats = computeDualSplitStats(c);
          } else if (ad?.kind === 'escort') {
            out.station_count = ad.stations.length;
            out.station_display_indices = ad.stations.map(s => s.displayIndex);
            out.ambush_count = ad.ambushes.length;
            out.path_ids = ad.paths.map(p => ({ id: p.id, pts: p.worldPoints.length }));
          } else if (ad?.kind === 'boss') {
            out.boss_name = ad.bossName;
            out.boss_hp = ad.bossHp;
            out.boss_wave = ad.bossWave;
            out.cleanup_waves = ad.cleanupWaves;
            out.entry_cells = ad.entryMarkers.map(m => m.cell);
            out.cleanup_cells = ad.cleanupMarkers.map(m => m.cell);
          }
          return out;
        })()`);

        report.per_map.push(probe);

        // Universal per-map assertions
        ck(report.mechanism_checks, `${probe.id} real non-mock & zero missing images`, !probe.is_mock && probe.missing_images.length === 0, probe.missing_images);
        if (probe.large_boxes.length) {
          ck(report.mechanism_checks, `${probe.id} 4-cell treasure whole-footprint selection`, probe.large_whole_select_ok === true, probe.large_boxes);
        }

        // Mechanism-specific real assertions across ALL A/B/C variants!
        if (qid === 'Q04') {
          const nw2 = probe.north_delta.find(r => r.wave === 2);
          const sw2 = probe.south_delta.find(r => r.wave === 2);
          ck(report.mechanism_checks, `${probe.id} counterraid 2 real nests + W2 17->15 both branches + canvas paths drawn`,
            probe.nests.length === 2 && nw2?.base === 17 && nw2?.after === 15 && sw2?.base === 17 && sw2?.after === 15 && probe.drawn_paths.length >= 4 && probe.special_canvas_diff_px > 1200,
            { nw2, sw2, diffPx: probe.special_canvas_diff_px, drawn: probe.drawn_paths.length });
        } else if (qid === 'Q05') {
          ck(report.mechanism_checks, `${probe.id} sluice gate + 2 branches + wetland + canvas paths drawn`,
            probe.fork_cell != null && probe.branches.length === 2 && probe.wetland_cells.length >= 2 && probe.drawn_paths.length >= 2 && probe.special_canvas_diff_px > 1200,
            { fork: probe.fork_cell, branches: probe.branches.length, wet: probe.wetland_cells, diffPx: probe.special_canvas_diff_px });
        } else if (qid === 'Q06') {
          ck(report.mechanism_checks, `${probe.id} dual basket-1/basket-2 + 2 colored routes drawn`,
            probe.baskets.length === 2 && probe.baskets[0].id === 'basket-1' && probe.baskets[1].id === 'basket-2' && probe.drawn_paths.length === 2 && probe.special_canvas_diff_px > 1200,
            { baskets: probe.baskets, diffPx: probe.special_canvas_diff_px });
        } else if (qid === 'Q07') {
          ck(report.mechanism_checks, `${probe.id} escort 7 stations (1..7) + ambushes + escort/bypass routes drawn`,
            probe.station_count === 7 && JSON.stringify(probe.station_display_indices) === '[1,2,3,4,5,6,7]' && probe.ambush_count >= 7 && probe.drawn_paths.length >= 2 && probe.special_canvas_diff_px > 1200,
            { stations: probe.station_count, ambushes: probe.ambush_count, diffPx: probe.special_canvas_diff_px });
        } else if (qid === 'Q08') {
          ck(report.mechanism_checks, `${probe.id} boss W6 + cleanup W7 (not empty) + boss/support paths drawn`,
            probe.boss_wave === 6 && probe.cleanup_waves.includes(7) && !probe.special_bar_text.includes('后续清尾：无') && probe.drawn_paths.length >= 2 && probe.special_canvas_diff_px > 1200,
            { bossWave: probe.boss_wave, cleanup: probe.cleanup_waves, diffPx: probe.special_canvas_diff_px });
        }

        // Capture representative screenshots for all 5 mechanisms (A + interactive states)
        if (ci === 0 && ['Q04', 'Q05', 'Q06', 'Q07', 'Q08'].includes(qid)) {
          await ev("window.scrollTo(0,0)");
          if (qid === 'Q04') {
            await click('#specialBar button[data-nest-id="north"]');
            await delay(140);
            await shot('real_Q04-A_counterraid_north_demolished');
          } else if (qid === 'Q05') {
            await shot('real_Q05-A_sluice_north_bank');
            await click('#specialBar button[data-sluice-state="south-bank"]');
            await delay(140);
            await shot('real_Q05-A_sluice_south_wetland');
          } else if (qid === 'Q06') {
            await shot('real_Q06-A_dual_baskets');
          } else if (qid === 'Q07') {
            await shot('real_Q07-A_escort_all_7_stops');
            await click('#specialBar button[data-stop-index="2"]');
            await delay(140);
            await shot('real_Q07-A_escort_stop2_ambush');
          } else if (qid === 'Q08') {
            await shot('real_Q08-A_boss_w6_cleanup_w7');
          }
        }
      }
    }

    // Batch review: load all 8 groups, verify synthesis view, cross-group similarity, 8 verdicts + JSON restore roundtrip
    await click('#loadAllBatch');
    await ready();
    await click('#modeSynthesis');
    await delay(220);
    await ev("window.scrollTo(0,0)");
    await shot('real_batch_synthesis_24maps');

    const synthProof = await ev(`(() => {
      const rows = getAllBatchRows();
      // Test 8-verdict assignment + export payload + wipe + restore roundtrip
      setNote(rows[0].data, { verdict: 'keep', comment: 'R2真实联调测试保留' });
      setNote(rows[9].data, { verdict: 'reskin', comment: '需微调北侧景群' });
      setNote(rows[15].data, { verdict: 'too_similar', comment: '检查跨组路线相似度' });
      const exported = buildReviewNotesExportPayload();
      st.annotations = {};
      saveAnnotations();
      const restoredCount = restoreReviewNotesFromPayload(exported, false);
      const restoredOk = getNote(rows[0].data).verdict === 'keep' && getNote(rows[9].data).verdict === 'reskin' && getNote(rows[15].data).verdict === 'too_similar';
      // Clean up test annotations
      st.annotations = {};
      saveAnnotations();
      return {
        totalRows: rows.length,
        consecRows: document.querySelectorAll('#synthConsecutive tr').length - 1,
        tableRows: document.querySelectorAll('#synthTableWrap tr').length - 1,
        kpiText: document.getElementById('synthKpis').textContent,
        restoredCount,
        restoredOk
      };
    })()`);
    ck(report.batch_and_responsive, 'Synthesis table displays all 24 real maps & 7 consecutive pairs', synthProof.totalRows === 24 && synthProof.tableRows === 24 && synthProof.consecRows === 7, synthProof);
    ck(report.batch_and_responsive, 'Synthesis marks real combat evidence as 未验证 (no fabricated win rates)', synthProof.kpiText.includes('未验证'), synthProof.kpiText);
    ck(report.batch_and_responsive, '8-verdict export & JSON restore roundtrip works cleanly', synthProof.restoredCount === 3 && synthProof.restoredOk === true, synthProof);

    // Cross-group compare (Prev Group & Most Similar)
    await click('#synthClose');
    await click('#modeCompare');
    await delay(140);
    await click('#cmpPrevGroup');
    await delay(180);
    await shot('real_compare_prev_group');
    ck(report.batch_and_responsive, 'Compare mode supports Prev-Group 2-up view', await ev("document.querySelectorAll('#compareGrid canvas').length===2&&document.getElementById('compareHeading').textContent.includes('上一组')"));
    await click('#cmpMostSimilar');
    await delay(180);
    ck(report.batch_and_responsive, 'Compare mode supports Most-Similar 2-up view', await ev("document.querySelectorAll('#compareGrid canvas').length===2&&document.getElementById('compareHeading').textContent.includes('最相似')"));
    await click('#cmpClose');

    // Responsive check across 1280x720, 1600x900, 1920x1080
    for (const [w, h] of [[1280, 720], [1600, 900], [1920, 1080]]) {
      await send('Emulation.setDeviceMetricsOverride', { width: w, height: h, deviceScaleFactor: 1, mobile: false });
      await delay(150);
      const ov = await ev("document.documentElement.scrollWidth - window.innerWidth");
      ck(report.batch_and_responsive, `Viewport ${w}x${h} has no horizontal overflow (delta=${ov}px)`, ov <= 4, { w, h, ov });
    }

    await Promise.race([send('Browser.close').catch(() => {}), delay(2000)]);
    closed = true;
  } catch (err) {
    report.failures.push(String(err.stack || err));
  } finally {
    if (ws) try { ws.close(); } catch {}
    if (browser && !closed) browser.kill();
    server.kill();
    await delay(400);
    const outPath = path.join(OUT_DIR, 'real_24_map_integration_proof.json');
    fs.writeFileSync(outPath, JSON.stringify(report, null, 2), 'utf8');
    console.log(JSON.stringify({
      outPath: path.relative(ROOT, outPath),
      maps_verified: report.per_map.length,
      mechanism_checks_passed: report.mechanism_checks.filter(x => x.pass).length + '/' + report.mechanism_checks.length,
      batch_responsive_passed: report.batch_and_responsive.filter(x => x.pass).length + '/' + report.batch_and_responsive.length,
      screenshots: report.screenshots.length,
      failures: report.failures
    }, null, 2));
    process.exit(report.failures.length ? 1 : 0);
  }
})();
