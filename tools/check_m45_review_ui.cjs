// M45 local acceptance through the same HTML/HTTP entry. No Godot spawned.
// Node 22+ global fetch/WebSocket, installed Edge/Chromium; no external npm package.
// Includes:
//  - Original core acceptance (3-up, actor coverage, locks, layer rerolls, undo/redo, save/restore, branch switch, 6-region art, shop skin)
//  - Mandatory REAL frozen Q04-Q08 integration checks (adapter readouts, interactive controls, AND actual canvas pixel diff for drawn special paths)
//  - Q09-Q30 batch synthesis & 8-verdict annotation roundtrip
//  - Separate dev_mock_regression section (explicitly NOT counted toward real integration pass!)
'use strict';
const fs = require('node:fs'), path = require('node:path'), cp = require('node:child_process'), assert = require('node:assert/strict');
const ROOT = path.resolve(__dirname, '..'), tag = 'm45-review-qa-' + Date.now(), dir = path.join(ROOT, 'tmp', 'checks', tag);
const go = process.argv.includes('--generate'), brief = process.argv.find(x => /^Q\d{2}$/.test(x)) || 'Q01';
fs.mkdirSync(dir, { recursive: true });
const env = { ...process.env };
for (const k of ['APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP']) {
  env[k] = path.join(dir, 'isolation', k);
  fs.mkdirSync(env[k], { recursive: true });
}
const child = (e, args, o = {}) => cp.spawn(e, args, { cwd: ROOT, stdio: ['ignore', 'pipe', 'pipe'], windowsHide: true, env, ...o });
const delay = x => new Promise(r => setTimeout(r, x));
async function wait(fn, ms = 20000) {
  let start = Date.now(), x;
  while (Date.now() - start < ms) {
    try { if (x = await fn()) return x; } catch {}
    await delay(110);
  }
  throw Error('timeout ' + String(fn).slice(0, 150));
}
const publish = process.argv.includes('--shared-save');
const seedArg = process.argv.find(x => /^--seed=\d+$/.test(x));
const tmp = publish ? path.join(ROOT, 'tmp/checks/m45-reviewed') : path.join(dir, 'm45-reviewed');
const s = child('python', ['-X', 'utf8', 'tools/m45_review.py', '--no-browser', ...(publish ? [] : ['--qa-root', tag])]);
const logs = [], realSpecialLogs = [], devMockLogs = [], failures = [], shots = [], qs = [];
let browser, ws, base, scripted;
let so = '';
s.stdout.on('data', b => so += b.toString('utf8'));
s.stderr.on('data', b => fs.appendFileSync(path.join(dir, 'server.log'), b));

(async () => {
  try {
    base = await wait(() => so.match(/http:\/\/127\.0\.0\.1:\d+\//)?.[0]);
    const edge = process.env.M45_REVIEW_BROWSER || [
      'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
      'C:/Program Files/Google/Chrome/Application/chrome.exe'
    ].find(fs.existsSync);
    assert.ok(edge, 'local Edge/Chrome required, no download');
    const profile = path.join(dir, 'browser');
    browser = child(edge, [
      '--headless=new', '--disable-extensions', '--disable-background-networking',
      '--disable-component-update', '--no-first-run', '--no-default-browser-check',
      '--remote-debugging-address=127.0.0.1', '--remote-debugging-port=0',
      '--user-data-dir=' + profile, '--window-size=1440,1040', base
    ]);
    const port = await wait(() => {
      let p = path.join(profile, 'DevToolsActivePort');
      return fs.existsSync(p) && fs.readFileSync(p, 'utf8').split('\n')[0];
    });
    const target = await wait(async () => {
      let a = await (await fetch('http://127.0.0.1:' + port + '/json/list')).json();
      return a.find(x => x.type === 'page' && x.url.startsWith(base));
    });
    ws = new WebSocket(target.webSocketDebuggerUrl);
    await new Promise((r, j) => { ws.onopen = r; ws.onerror = j; });
    const pending = new Map();
    let id = 0;
    ws.onmessage = e => {
      let j = JSON.parse(e.data);
      if (j.id && pending.has(j.id)) {
        let [ok, no] = pending.get(j.id);
        pending.delete(j.id);
        j.error ? no(Error(j.error.message)) : ok(j.result);
      } else if (j.method === 'Runtime.exceptionThrown') {
        failures.push(j.params.exceptionDetails?.exception?.description || j.params.exceptionDetails?.text);
      }
    };
    const send = (method, params = {}) => new Promise((ok, no) => { pending.set(++id, [ok, no]); ws.send(JSON.stringify({ id, method, params })); });
    const ev = async expression => {
      let r = await send('Runtime.evaluate', { expression, returnByValue: true, awaitPromise: true });
      if (r.exceptionDetails) throw Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text);
      return r.result.value;
    };
    await send('Runtime.enable');
    await send('Page.enable');
    await send('Emulation.setDeviceMetricsOverride', { width: 1440, height: 1040, deviceScaleFactor: 1, mobile: false });

    const clickAt = async (x, y) => {
      await send('Input.dispatchMouseEvent', { type: 'mouseMoved', x, y });
      await send('Input.dispatchMouseEvent', { type: 'mousePressed', x, y, button: 'left', buttons: 1, clickCount: 1 });
      await send('Input.dispatchMouseEvent', { type: 'mouseReleased', x, y, button: 'left', buttons: 0, clickCount: 1 });
    };
    const click = async selector => {
      const p = await ev("(()=>{let b=document.querySelector(" + JSON.stringify(selector) + ");if(!b||b.disabled)throw Error('control missing or disabled: '+" + JSON.stringify(selector) + ");b.scrollIntoView({block:'center'});let r=b.getBoundingClientRect();return [r.x+r.width/2,r.y+r.height/2]})()");
      return clickAt(...p);
    };
    const key = async name => {
      const map = { Home: 36, End: 35, Enter: 13, ArrowDown: 40, Tab: 9 };
      for (const typ of ['keyDown', 'keyUp']) await send('Input.dispatchKeyEvent', { type: typ, key: name, windowsVirtualKeyCode: map[name] });
    };
    const select = async (sel, k) => {
      await ev("document.querySelector(" + JSON.stringify(sel) + ").focus()");
      await key('Home');
      for (let i = 0; i < k; i++) await key('ArrowDown');
      await key('Enter');
    };
    const selectByValue = async (sel, val) => {
      const idx = await ev(`Array.from(document.querySelector(${JSON.stringify(sel)}).options).findIndex(o=>o.value===${JSON.stringify(val)})`);
      assert.ok(idx >= 0, `option ${val} missing in ${sel}`);
      await select(sel, idx);
    };
    const ready = async () => { await delay(130); return wait(() => ev("!st.busy"), 180000); };
    const stat = async () => await ev("document.getElementById('state').textContent");
    const ck = (what, v, bucket = logs) => { assert.ok(v, what); bucket.push(what); };
    const shot = async name => {
      await delay(150);
      const r = await send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false });
      const fn = name + '.png';
      fs.writeFileSync(path.join(dir, fn), Buffer.from(r.data, 'base64'));
      shots.push(fn);
    };

    // Measure actual RGBA pixel diff on #mainmap when toggling #specialLayer ON vs OFF
    const measureSpecialCanvasPixelDiff = async () => {
      return await ev(`(() => {
        const cv = document.getElementById('mainmap');
        const ctx = cv.getContext('2d');
        const chk = document.getElementById('specialLayer');
        chk.checked = true;
        drawMap(cv, st.current.data);
        const onData = ctx.getImageData(0, 0, cv.width, cv.height).data.slice();
        const telemetry = st.lastRenderedSpecial;
        chk.checked = false;
        drawMap(cv, st.current.data);
        const offData = ctx.getImageData(0, 0, cv.width, cv.height).data;
        let diffPixels = 0;
        for (let i = 0; i < onData.length; i += 4) {
          if (Math.abs(onData[i] - offData[i]) + Math.abs(onData[i + 1] - offData[i + 1]) + Math.abs(onData[i + 2] - offData[i + 2]) > 24) {
            diffPixels++;
          }
        }
        chk.checked = true;
        drawMap(cv, st.current.data);
        return { diffPixels, telemetry };
      })()`);
    };

    // 1. Wait for initial session + dynamic QID discovery (Q01-Q08)
    await wait(() => ev("typeof st!=='undefined'&&!!st.token&&!st.busy&&!!st.current"));
    if(process.argv.includes('--m67-only')) {
      await selectByValue('#qid','Q20');await click('#frozen');await ready();
      ck('Q20-A human normal clear is separate from preserved machine evidence',await ev("document.querySelector('[data-version=v5]')?.textContent.includes('项目方明示 Q20-A 正常通关')"));
      await click('#top button:nth-child(2)');await ready();
      ck('Q20-B challenge 2/1 and ordinary 0/9 separately rendered',await ev("(()=>{const n=document.querySelector('[data-version=v5]');const t=n?.textContent||'';return t.includes('常规主动策略：0 胜 / 9 负')&&t.includes('挑战专项策略：2 胜 / 1 负')})()"));
      await click('#modeM67');await wait(()=>ev("m67.rows.length===300&&document.querySelectorAll('#m67Wall article').length===300"));
      ck('300 real production slot identities, no hidden fictional records',await ev("m67.rows.every((x,i)=>x.id==='G'+String(i+1).padStart(3,'0')) && m67.rows.every(x=>['registered_frozen','planned_only','review_branch'].includes(x.source))"));
      ck('unproduced slots explicitly identified as placeholders',await ev("m67.rows.filter(x=>x.source==='planned_only').length===document.querySelectorAll('#m67Wall .m67-placeholder').length"));
      await wait(()=>ev("m67.queue.length===0 && m67.active===0 && m67.canvases.size>=10 && st.imgActive===0 && [...st.images.values()].every(x=>x.state!=='loading')"),45000);
      await ev("repaintM67()");
      await shot('m67-300-overview');
      await selectByValue('#m67Span','20');
      await wait(()=>ev("document.querySelectorAll('#m67Wall article').length===20"));
      await click('#m67Next');await wait(()=>ev("m67.filtered[0].id==='G021'"));
      ck('20-level paging and level filtering',await ev("m67.filtered.length===20&&m67.filtered.at(-1).id==='G040'"));
      await selectByValue('#m67Region','snow');await wait(()=>ev("m67.filtered.every(r=>r.region==='snow')"));
      ck('actual plan region filter',await ev("m67.filtered.every(r=>r.region==='snow')"));
      await click('#m67Blind');ck('blind mode masks slot titles',await ev("[...document.querySelectorAll('#m67Wall strong')].every(n=>!n.textContent.includes('G0'))"));
      await ev("document.querySelector('#m67First').value=1;document.querySelector('#m67Region').value='';renderM67Wall()");
      await selectByValue('#m67Span','10');ck('10 consecutive G ids',await ev("m67.filtered.length===10&&m67.filtered.at(-1).id==='G010'"));
      await selectByValue('#m67Span','50');ck('50 consecutive G ids',await ev("m67.filtered.length===50&&m67.filtered.at(-1).id==='G050'"));
      await selectByValue('#m67Span','300');await click('#m67Fun');
      ck('34 actually sourced fun candidate shapes (not approvals)',await ev("m67.filtered.length===34&&m67.filtered.every(x=>x.fun_review?.candidate)"));
      await click('#m67Fun');await selectByValue('#m67Kind','boss');
      ck('14 real boss maps in selector',await ev("m67.filtered.length===14&&m67.filtered.every(x=>x.kind==='boss')"));
      await selectByValue('#m67Kind','');await selectByValue('#m67Verdict','pending');
      ck('unreviewed filter tracks current candidate, not stale decision',await ev("m67.filtered.length===300&&m67.filtered.every(x=>!x.current_notes.length)"));
      await selectByValue('#m67Span','10');
      const populated=await ev("m67.rows.filter(r=>r.source==='registered_frozen').map(r=>r.id)");
      if(populated.length){
        await ev("document.querySelector('#m67Region').value='';document.querySelector('#m67First').value="+Number(populated[0].slice(1))+";document.querySelector('#m67Blind').checked=false;renderM67Wall()");
        await wait(()=>ev("m67.canvases.size>0"));
        ck('real indexed thumbnail rendered actual canvas',await ev("document.querySelector('#m67Wall canvas').dataset.loaded!==undefined"));
        await ev("m67OpenDetail(m67.filtered.find(r=>r.source==='registered_frozen'))");
        ck('actual candidate and signature displayed in detail',await ev("!document.querySelector('#m67Detail').hidden && document.querySelector('#m67Detail canvas')?.width===960 && document.querySelector('#m67Detail').textContent.includes(m67.filtered.find(r=>r.source==='registered_frozen').candidate_id)"));
        await shot('m67-real-detail');
        await ev("m67.selected=new Set(m67.rows.filter(r=>r.source==='registered_frozen').slice(0,2).map(x=>x.id));m67Compare()");
        if(populated.length>=2)ck('two real maps in same comparison renderer',await ev("document.querySelectorAll('#m67Detail .m67-compare canvas').length===2"));
      }else logs.push('NO registered G candidates yet: real canvas, signatures and branch generation explicitly untested');
      await Promise.race([send('Browser.close').catch(()=>{}),delay(2000)]);scripted=true;
      return;
    }
    ck('V5 default projects actual map and economy in actual browser',await ev("st.current.view==='trial_v5' && !!document.querySelector('[data-version=v5]') && st.current.data.trial_v5.growth.cost_each===4"));
    await selectByValue('#qid','Q18'); await click('#frozen'); await ready();
    ck('V5 Q18 default long map and escrowed original reward identity',await ev("st.current.trial_v5.trial_v5.map.route_metrics.steps===36 && st.current.data.id==='Q18-A' && st.current.v5_awards.items.length===3"));
    await shot('00-v5-Q18-default-long');
    if(process.argv.includes('--v5-receipts')) {
      for(const [q,index] of [['Q09',0],['Q13',0],['Q14',2],['Q18',0],['Q20',0],['Q21',0],['Q25',2],['Q08',0],['Q30',0]]) {
        await selectByValue('#qid',q);await click('#frozen');await ready();
        if(index){await click('#top button:nth-child('+(index+1)+')');await ready();}
        const facts=await ev(`(()=>{const row=st.current,p=row.trial_v5,r=row.receipts_v5,d=document.querySelector('[data-version=v5]');return {id:row.data.id,matched:r.status==='matched'&&r.effective_id===p.effective_id,hasLedger:d?.textContent.includes('常规主动策略'),pressure:r.pressure?.length||0,native:r.native?.length||0,model:r.model?.length||0,exp:Object.values(r.comparisons||{}).filter(x=>x.variant==='exp'&&x.profiles?.length).length,oldExp:Object.keys(r.superseded_experiments||{}).length}})()`);
        ck('V5 '+facts.id+' actual ledger matches map and rule signature; native='+facts.native+' pressure='+facts.pressure,
           facts.matched&&facts.hasLedger&&facts.model>0);
        if(['Q13','Q18','Q30'].includes(q))ck('V5 '+q+' current pressure attached',facts.pressure>=2);
        if(q==='Q14')ck('Q14-C corrected optional wave has its own actual outcomes; both replaced experiments retained',facts.exp>0&&facts.oldExp>=2);
      }
      await shot('00b-v5-receipts');
      await selectByValue('#qid','Q18');await click('#frozen');await ready();
    }
    await selectByValue('#releaseVersion','trial_v4');await ready();
    ck('V4 full comparison visibly restores shorter Q18 geometry and removes V5 ledger',await ev("st.current.view==='trial_v4' && st.current.data.route.expanded[0].length-1===26 && !document.querySelector('[data-version=v5]')"));
    await selectByValue('#qid','Q01'); await click('#frozen'); await ready();
    ck('dynamic QIDs Q01-Q08 loaded from /api/session frozen index',
      await ev("['Q01','Q02','Q03','Q04','Q05','Q06','Q07','Q08'].every(q=>st.availableQids.includes(q)&&!!st.sessionFrozen[q])"));

    // 2. Test Q01-A whole 4-cell large wooden box selection before switching to target brief
    const q1LargeCheck = await ev("(()=>{let fp=st.current.data.goal.box_footprints?.box;if(!fp||fp.length!==4)return null;return fp})()");
    if (q1LargeCheck) {
      let xyLast = await ev(`(()=>{let k=${q1LargeCheck[3]},n=document.querySelector('#mainmap');n.scrollIntoView({block:'center'});let r=n.getBoundingClientRect(),p=world(k);return [r.x+p[0]*r.width/960,r.y+p[1]*r.height/540]})()`);
      await clickAt(...xyLast);
      ck('clicking 4th cell of Q01-A large wooden box selects whole 4-cell footprint', await ev("document.querySelector('#cellhelp').textContent.includes('大型4格')"));
    }

    // 3. Select requested brief and load/generate
    await selectByValue('#qid', brief);
    if (go) {
      if (seedArg) { await click('#seed'); await send('Input.insertText', { text: seedArg.split('=')[1] }); }
      await click('#generate');
      await ready();
      ck('UI generated requested brief', await ev("st.set.brief?.id") === brief);
      if (seedArg) ck('UI respected nondefault seed', await ev('st.set.brief.seed') === Number(seedArg.split('=')[1]));
    } else {
      await click('#frozen');
      await ready();
    }
    ck('three generated distinct maps in three live canvases', await ev("st.set.top.length===3&&new Set(st.set.top.map(x=>x.data.route.fingerprint)).size===3&&document.querySelectorAll('#top canvas').length===3"));
    await wait(() => ev("[...st.images.values()].filter(x=>x.state==='loading').length===0"));
    ck('real images loaded with no missing renderer urls', await ev("st.images.size>20&&[...st.images.values()].every(x=>x.state==='ok')"));
    await ev("window.scrollTo(0,0)");
    await shot('01-three-candidates');

    // 4. Test equal-size A/B/C comparison board
    await click('#modeCompare');
    await delay(200);
    ck('equal-size A/B/C comparison renders 3 synchronized canvases', await ev("!document.querySelector('#compareBoard').hidden&&document.querySelectorAll('#compareGrid canvas').length===3"));
    await shot('08-compare-abc');
    await click('#cmpClose');

    // 5. Select B, test layers & actor coverage
    await click('.thumb:nth-child(2)');
    let initial = await ev("st.current.key");
    ck('native click selects B', await ev("st.current.data.id.endsWith('-B')"));
    await click('#occ');
    await click('#tactics');
    await click('#cover');
    await click('#names');
    await select('#actor', Math.min(1, await ev("document.querySelector('#actor').options.length-1")));
    let xy = await ev("(()=>{let k=st.current.data.report.heat[0].cell,n=document.querySelector('#mainmap');n.scrollIntoView({block:'center'});let r=n.getBoundingClientRect(),p=world(k);return [r.x+p[0]*r.width/960,r.y+p[1]*r.height/540]})()");
    await clickAt(...xy);
    ck('foot cell reports actor coverage and economic data', await ev("st.sel>=0&&document.querySelector('#cellhelp').textContent.includes('该守卫射程')"));
    await shot('02-actor-coverage');

    // 6. Test quality/risk tab
    await click('#tabQuality');
    await delay(120);
    ck('quality tab reports real metrics and explicit unmeasured live combat status', await ev("document.querySelector('#qualityGrid').textContent.includes('步')&&document.querySelector('#realTestStatus').textContent.includes('未测')"));
    await click('#tabEdit');

    // 7. Test all-locked rejection, partial lock + layer rerolls + before/after diff
    const gN = await ev("document.querySelectorAll('#groups input').length");
    ck('at least two independently lockable groups', gN >= 2);
    for (let i = 0; i < gN; i++) await click('#groups label:nth-child(' + (i + 1) + ') input');
    await click('#editScene');
    await ready();
    ck('all groups locked: exact conflict, no drift', await ev("st.current.key") === initial && (await stat()).includes('所有景群'));
    await shot('03-lock-rejection');

    for (let i = 1; i < gN; i++) await click('#groups label:nth-child(' + (i + 1) + ') input');
    let fixed = await ev("JSON.stringify(st.current.data.scene.groups[0])");
    let edited = false;
    for (let i = 0; i < 12 && !edited; i++) {
      await click('#editScene');
      await ready();
      edited = await ev("st.current.key") !== initial;
    }
    ck('partial lock generated a distinct legal scene: ' + await stat(), edited);
    ck('locked transform/member identities preserved', await ev("st.current.data.scene.groups.some(g=>JSON.stringify(g)===" + JSON.stringify(fixed) + ")"));
    let afterScene = await ev('st.current.key');

    await click('#modeDiff');
    await delay(200);
    ck('before/after diff board summarizes concrete edits', await ev("!document.querySelector('#diffBoard').hidden&&document.querySelector('#diffMeta').textContent.includes('景物')"));
    await click('#diffClose');

    for (let layer of ['Box', 'Seal']) {
      let orig = await ev("st.current.key"), ok = false;
      for (let i = 0; i < 12 && !ok; i++) {
        await click('#edit' + layer);
        await ready();
        ok = await ev("st.current.key") !== orig;
      }
      ck('layer-only ' + layer + ' reroll: ' + await stat(), ok);
    }

    // 8. Undo / Redo / Save / Restore / Branch switch
    let latest = await ev("st.current.key");
    await click('#undo');
    await ready();
    ck('undo selects the actual previous immutable key', await ev('st.current.key') !== latest);
    await click('#redo');
    await ready();
    ck('restore selects identical latest key', await ev('st.current.key') === latest);

    await click('#save');
    await ready();
    ck('saved fixed candidate and lineage', fs.existsSync(tmp) && fs.readdirSync(tmp).some(n => n.endsWith('.json')));
    const slug = await ev("document.querySelector('#saved').value");
    qs.push(slug);
    let file = JSON.parse(fs.readFileSync(path.join(tmp, slug + '.json'), 'utf8'));
    ck('saved absolute actors/paths/scenery/wave snapshot, not a seed', file.scene.objects.length > 0 && file.wave.waves[0].spawns.length >= 15 && file.route.paths[0].length > 1);
    ck('safe independent Godot launch command present; game not started', await ev("document.getElementById('playhelp').textContent.includes('--candidate-file')"));

    await click('.thumb:first-child');
    await click('#restore');
    await ready();
    ck('restored saved version by exact key and full trace', await ev("st.current.key") === latest && await ev("st.trail.length") >= 4);
    await shot('04-saved-and-restored');

    let oldBranch = await ev("Array.from(document.querySelector('#branches').options).findIndex(o=>o.value===" + JSON.stringify(afterScene) + ")");
    ck('retained older branch/edits in current browser session', oldBranch >= 0);
    await select('#branches', oldBranch);
    await click('#openBranch');
    await ready();
    ck('native branch switch restores exact immutable scene-only version', await ev('st.current.key') === afterScene);
    await click('#restore');
    await ready();

    // 9. Waves & Rejections
    await click('#waves details summary');
    await ev("document.querySelector('.diagnostics').scrollIntoView({block:'center'})");
    await shot('05-wave-congestion-and-rejections');
    ck('real selected wave summary present', await ev("document.querySelectorAll('#waves tr').length===st.current.data.wave.waves.length+1"));

    // 10. Six-region real art palette
    await click('.paletteWrap>summary');
    for (let i = 0; i < 6; i++) {
      await select('#paletteRegion', i);
      await wait(() => ev("document.querySelector('#paletteInfo').textContent.includes(document.querySelector('#paletteRegion option:checked').textContent)"));
      ck('real region palette loaded: ' + i, await ev("document.querySelectorAll('#palette figure').length>=12&&[...document.querySelectorAll('#palette figcaption')].some(x=>x.textContent.includes('功能物件'))"));
    }
    await shot('06-six-region-art');

    // 11. Same-region shop warehouse preview
    await select('#skin', 1);
    await delay(250);
    ck('shop skin has a genuine frozen facing and source crop', await ev("!!st.current.data.scene.home.skin_fits[document.querySelector('#skin').value]?.source_crop"));
    await ev("document.querySelector('#mainmap').scrollIntoView({block:'center'})");
    await shot('07-shop-warehouse-preview');

    // Turn off dense diagnostic overlays before real Q04-Q08 inspection
    for (const lid of ['occ', 'tactics', 'cover', 'names']) {
      if (await ev(`document.getElementById(${JSON.stringify(lid)}).checked`)) await click('#' + lid);
    }

    // 12. MANDATORY REAL FROZEN Q04-Q08 INTEGRATION ACCEPTANCE (against actual /api/frozen!)
    // Q04 Counterraid (real)
    await selectByValue('#qid', 'Q04');
    await click('#frozen');
    await ready();
    await wait(() => ev("[...st.images.values()].filter(x=>x.state==='loading').length===0"));
    ck('REAL Q04 loads 3 frozen candidates with real data badge', await ev("st.set.top.length===3&&!isMockOrLocal(st.current.data)&&document.querySelector('#dataOriginBadge').textContent.includes('真实')"), realSpecialLogs);
    await click('#specialBar button[data-nest-id="north"]');
    await delay(150);
    const q4Delta = await ev("computeCounterraidDelta(st.current.data, 'north')");
    const q4W2 = q4Delta.find(r => r.wave === 2);
    ck('REAL Q04-A north nest demolition computes exact 17->15 from wave spawns (not hardcoded)', q4W2 && q4W2.base === 17 && q4W2.after === 15 && q4W2.source === 'wave_spawns', realSpecialLogs);
    ck('REAL Q04-A bar displays W2 17->15 & port receipt', await ev("document.querySelector('#specialBar').textContent.includes('17→15')"), realSpecialLogs);
    const q4Px = await measureSpecialCanvasPixelDiff();
    ck('REAL Q04-A actually draws counterraid paths & footprints on canvas (pxDiff=' + q4Px.diffPixels + ')', q4Px.diffPixels > 1200 && q4Px.telemetry.drawnPaths.length >= 4, realSpecialLogs);
    await shot('09-real-q04-counterraid');

    // Q05 Auto Sluice (real)
    await selectByValue('#qid', 'Q05');
    await click('#frozen');
    await ready();
    await wait(() => ev("[...st.images.values()].filter(x=>x.state==='loading').length===0"));
    ck('REAL Q05 loads 3 frozen candidates with sluice_gate + 2 branches + wetland', await ev("(()=>{const ad=adaptSpecial(st.current.data);return !ad.isMock&&ad.kind==='sluice'&&ad.branches.length===2&&ad.wetlandCells.length>=2&&ad.gateMarkers.length>=1})()"), realSpecialLogs);
    await click('#specialBar button[data-sluice-state="south-bank"]');
    await delay(150);
    const q5Px = await measureSpecialCanvasPixelDiff();
    ck('REAL Q05-A draws sluice branch paths from cells[] on canvas (pxDiff=' + q5Px.diffPixels + ')', q5Px.diffPixels > 1200 && q5Px.telemetry.drawnPaths.length >= 2, realSpecialLogs);
    await shot('10-real-q05-sluice');

    // Q06 Dual Baskets (real)
    await selectByValue('#qid', 'Q06');
    await click('#frozen');
    await ready();
    await wait(() => ev("[...st.images.values()].filter(x=>x.state==='loading').length===0"));
    ck('REAL Q06 adapts basket-1 & basket-2 + dual cells[] paths cleanly', await ev("(()=>{const ad=adaptSpecial(st.current.data);return !ad.isMock&&ad.kind==='dual'&&ad.baskets.length===2&&ad.baskets[0].id==='basket-1'&&ad.baskets[1].id==='basket-2'&&ad.paths.length===2&&ad.paths.every(p=>p.worldPoints.length>=10)})()"), realSpecialLogs);
    const q6Px = await measureSpecialCanvasPixelDiff();
    ck('REAL Q06-A draws dual-basket colored routes on canvas (pxDiff=' + q6Px.diffPixels + ')', q6Px.diffPixels > 1200 && q6Px.telemetry.drawnPaths.length === 2, realSpecialLogs);
    await shot('11-real-q06-dual');

    // Archive the genuine seven-stop contract explicitly; V4 and V5 use four segments.
    await selectByValue('#releaseVersion','effective');await ready();
    // Q07 Seven-Stop Escort (real)
    await selectByValue('#qid', 'Q07');
    await click('#frozen');
    await ready();
    await wait(() => ev("[...st.images.values()].filter(x=>x.state==='loading').length===0"));
    ck('REAL Q07 adapts all 7 stations (0-based->1-based 1..7) & all ambushes', await ev("(()=>{const ad=adaptSpecial(st.current.data);return !ad.isMock&&ad.kind==='escort'&&ad.stations.length===7&&ad.stations[0].displayIndex===1&&ad.stations[6].displayIndex===7&&ad.ambushes.length>=7&&ad.paths.length>=2})()"), realSpecialLogs);
    await click('#specialBar button[data-stop-index="2"]');
    await delay(150);
    ck('REAL Q07-A stop 2 shows real distance_px, wait_ticks, near_feet & ambush', await ev("(()=>{const t=document.querySelector('#specialBar').textContent;return t.includes('第 2/7 站')&&t.includes('px')&&t.includes('近防')})()"), realSpecialLogs);
    const q7Px = await measureSpecialCanvasPixelDiff();
    ck('REAL Q07-A draws escort-route & warehouse-bypass on canvas (pxDiff=' + q7Px.diffPixels + ')', q7Px.diffPixels > 1200 && q7Px.telemetry.drawnPaths.length >= 2, realSpecialLogs);
    await shot('12-real-q07-escort');

    // Q08 Boss Siege (real)
    await selectByValue('#releaseVersion','trial_v4');await ready();
    await selectByValue('#qid', 'Q08');
    await click('#frozen');
    await ready();
    await wait(() => ev("[...st.images.values()].filter(x=>x.state==='loading').length===0"));
    ck('REAL Q08 adapts boss_entry (W6) & boss_cleanup (W7, NOT empty)', await ev("(()=>{const ad=adaptSpecial(st.current.data);const t=document.querySelector('#specialBar').textContent;return !ad.isMock&&ad.kind==='boss'&&ad.bossWave===6&&ad.cleanupWaves.includes(7)&&t.includes('W6')&&t.includes('W7')&&!t.includes('后续清尾：无')})()"), realSpecialLogs);
    const q8Px = await measureSpecialCanvasPixelDiff();
    ck('REAL Q08-A draws boss_path & support_path on canvas (pxDiff=' + q8Px.diffPixels + ')', q8Px.diffPixels > 1200 && q8Px.telemetry.drawnPaths.length >= 2, realSpecialLogs);
    await shot('13-real-q08-boss');

    // 13. Batch Synthesis View (loads ALL available Q01-Q30 groups, Q03-C vs Q08-C case, landscape audit, explicit unverified live combat status)
    await click('#loadAllBatch');
    await ready();
    await click('#modeSynthesis');
    await delay(260);
    ck('batch synthesis loads all available real groups (>=24 maps, supports 90) and marks real combat as 未验证',
      await ev("getAllBatchRows().length>=24&&!document.querySelector('#synthesisBoard').hidden&&document.querySelector('#synthKpis').textContent.includes('未验证')"), realSpecialLogs);
    ck('synthesis renders dedicated Q03-C vs Q08-C high-similarity case study & landscape repetition audit',
      await ev("document.querySelector('#synthQ03Q08Case').textContent.includes('94%')&&document.querySelector('#synthLandscapeAudit').textContent.length>20"), realSpecialLogs);
    await shot('14-batch-synthesis-all');
    await click('#synthClose');

    // 13b. Official Backend Trial v4 vs Historical Frozen (raw) Runtime Sync Verification
    await selectByValue('#qid', 'Q04');
    await click('#frozen');
    await ready();
    await click('#tabQuality');
    await delay(140);
    ck('Q04 syncs Trial v4 backend projection (portal nests + 8 released cells + burrow_mole + 3-tier ranges)',
      await ev("(()=>{const c=st.current.data;const rc=buildRuntimeRuleComparison(c);return rc.projection.synced&&rc.projection.isTrialV4&&rc.q04.fromBackend&&rc.q04.releasedCount===8&&rc.q04.highThreatCombo.includes('掘地小鼹鼠')&&rc.guardians.every(g=>g.fromBackend&&g.effRadius<g.origRadius)})()"), realSpecialLogs);
    await click('#ruleFrozen');
    await delay(120);
    await click('#ruleDiff');
    await delay(120);

    // 13b2. Verify Trial v4 Q09-A seals [39,78], production_clusters, and Q18-A-LONG derived load
    await selectByValue('#qid', 'Q09');
    await click('#frozen');
    await ready();
    ck('Q09-A displays Trial v4 seals [39,78], released [69,86], exp waves & production_clusters receipt',
      await ev("(()=>{const c=st.current.data;const p=detectBackendRuntimeProjection(c);const s=p.trialV4?.trial_v4?.seals;const sc=p.receipts?.scenery_clusters;return s?.overridden&&JSON.stringify(s.seals)==='[39,78]'&&sc?.source==='production_clusters'&&sc.cluster_ids.length>=1&&Boolean(p.expWaves)})()"), realSpecialLogs);
    await click('#loadDerivedBtn');
    await ready();
    ck('Derived button loads Q18-A-LONG (36-step 7-wave 4-segment escort)',
      await ev("(()=>{const c=st.current.data;const q7=computeQ07RuntimeDiff(c);return c.id==='Q18-A-LONG'&&q7?.isFourSeg&&q7.routeSteps===36&&q7.stations.length===4&&q7.ambushes.length===8})()"), realSpecialLogs);
    await selectByValue('#qid', 'Q01');
    await click('#frozen');
    await ready();
    await click('#tabEdit');

    // 13c. 90-Map Lazy Thumbnail Wall & Nameless Blind Mode + Bounded Image Concurrency
    await click('#modeWall');
    await delay(300);
    ck('thumbnail wall renders lazily with bounded concurrent image decodes (<=6)',
      await ev("(()=>{const p=window.__m45Perf();return !document.querySelector('#wallBoard').hidden&&document.querySelectorAll('#wallGrid .wall-card').length>=24&&p.peakConcurrentImg<=p.maxConcurrentLimit})()"), realSpecialLogs);
    await click('#wallBlindToggle');
    await delay(240);
    ck('blind mode hides map titles/QIDs cleanly for visual pattern recognition',
      await ev("document.querySelector('#wallGrid').classList.contains('blind-active')&&!document.querySelector('#wallGrid').textContent.includes('Q01-A')"), realSpecialLogs);
    await click('#wallBlindToggle');
    await click('#wallClose');

    // 13d. 300-Level Overall Pacing Planner (6 zones x 50 configurable, reorder, lock, undo, export/import roundtrip)
    await click('#modePlanner');
    await delay(320);
    ck('300-level planner initializes 6 zones x 50 levels with real_frozen provenance clearly distinguished from draft/placeholder',
      await ev("plannerState.slots.length===300&&plannerState.slots.some(s=>s.sourceType==='real_frozen')&&plannerState.slots.some(s=>s.sourceType==='plan_slot')&&document.querySelector('#plannerProvenance').textContent.includes('不写入正式300关')"), realSpecialLogs);
    ck('300-level planner supports live reorder, undo, and JSON export/import roundtrip',
      await ev(`(()=>{
        const uIdx = plannerState.slots.findIndex((s, i) => i > 0 && !s.locked && !plannerState.slots[i-1].locked);
        if (uIdx < 1) return false;
        const beforeTitle = plannerState.slots[uIdx].title;
        const okSwap = swapPlannerSlots(uIdx, uIdx - 1, 'QA测试调序');
        const swappedOk = okSwap && plannerState.slots[uIdx - 1].title === beforeTitle;
        undoPlanner();
        const undoneOk = plannerState.slots[uIdx].title === beforeTitle;
        const exp = buildPlannerExportJson();
        const reimported = importPlannerJson(exp);
        return swappedOk && undoneOk && exp.formal_300_written === false && reimported === 300;
      })()`), realSpecialLogs);
    await shot('15-planner-300levels');
    await click('#plannerClose');

    // 14. Separate DEV-ONLY Mock Regression (explicitly separated from real integration!)
    await click('#loadMockBtn');
    await delay(250);
    await wait(() => ev("[...st.images.values()].filter(x=>x.state==='loading').length===0"));
    ck('[dev_mock_regression] mock deck loads 5 mechanisms with mock badge & backend edits disabled',
      await ev("st.set.top.length===5&&document.querySelector('#dataOriginBadge').textContent.includes('模拟')&&document.querySelector('#save').disabled&&document.querySelector('#editScene').disabled"), devMockLogs);
    ck('[dev_mock_regression] mock without backend effective explicitly shows 尚未同步 warning',
      await ev("!detectBackendRuntimeProjection(st.current.data).synced&&detectBackendRuntimeProjection(st.current.data).statusText.includes('尚未同步')"), devMockLogs);

    await Promise.race([send('Browser.close').catch(() => {}), delay(2000)]);
    scripted = true;
  } catch (e) {
    failures.push(String(e.stack || e));
  } finally {
    if (ws) try { ws.close(); } catch {}
    if (browser && !scripted) browser.kill();
    s.kill();
    await delay(400);
    const record = {
      scope: 'local Edge headless; CDP trusted mouse/keyboard, not live Godot or independent human QA',
      brief, seed: seedArg ? seedArg.split('=')[1] : null, generated: go, shared: publish,
      saved_slugs: qs,
      core_checks: logs,
      real_q04_q08_integration_checks: realSpecialLogs,
      dev_mock_regression_checks: devMockLogs,
      failures,
      shots
    };
    fs.writeFileSync(path.join(dir, 'ui-proof.json'), JSON.stringify(record, null, 2));
    console.log(JSON.stringify({
      dir,
      core_passed: logs.length,
      real_q04_q08_passed: realSpecialLogs.length,
      dev_mock_passed: devMockLogs.length,
      failures,
      shots
    }));
    process.exit(failures.length ? 1 : 0);
  }
})();
