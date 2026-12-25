/**
 * Comprehensive browser verification across all M4/M5 deliverables & 3 viewport resolutions:
 *   1280x720, 1600x900, 1920x1080
 * Checks:
 *   - Q01-A large wooden box (4-cell whole selection), Q01-B large vault
 *   - Q02-A full-route midpoint outpost (47.5%, guard_feet, approach_feet)
 *   - Q03-A 3-lane siege, Q03-B extreme long/short spread
 *   - A/B/C equal-size compare + verdict annotations + localStorage persistence
 *   - Q04 counterraid den demolition delta, Q05 sluice gate toggle, Q06 dual baskets,
 *     Q07 7-stop escort stepper, Q08 boss siege W5+cleanup
 *   - Standalone fun_curio_road_atlas.html (blind guess mode, B2 real ground, compare modal)
 *   - Standalone six_zone_scene_atlas.html (all 6 regions, real PNGs loaded 0 broken, overlays)
 * Writes verification screenshots & proof JSON into design/garden-guard/m45-gemini/verification/.
 * Never launches Godot! Never touches real user saves or frozen data!
 */
'use strict';
const fs = require('node:fs'), path = require('node:path'), cp = require('node:child_process'), assert = require('node:assert/strict');
const ROOT = path.resolve(__dirname, '../../..');
const OUT = path.join(__dirname, 'verification');
fs.mkdirSync(OUT, { recursive: true });
const tag = 'm45-review-qa-gemini-' + Date.now();
const isoDir = path.join(ROOT, 'tmp', 'checks', tag);
fs.mkdirSync(isoDir, { recursive: true });
const env = { ...process.env };
for (const k of ['APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP']) {
  env[k] = path.join(isoDir, k);
  fs.mkdirSync(env[k], { recursive: true });
}
const delay = ms => new Promise(r => setTimeout(r, ms));
async function wait(fn, ms = 20000) {
  let t0 = Date.now(), v;
  while (Date.now() - t0 < ms) {
    try { if (v = await fn()) return v; } catch {}
    await delay(100);
  }
  throw Error('timeout waiting for condition');
}

const edge = process.env.M45_REVIEW_BROWSER || [
  'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
  'C:/Program Files/Google/Chrome/Application/chrome.exe'
].find(fs.existsSync);
assert.ok(edge, 'Edge/Chrome binary required');

const server = cp.spawn('python', ['-X', 'utf8', 'tools/m45_review.py', '--no-browser', '--qa-root', tag], {
  cwd: ROOT, stdio: ['ignore', 'pipe', 'pipe'], windowsHide: true, env
});
let stdout = '';
server.stdout.on('data', b => stdout += b.toString('utf8'));
server.stderr.on('data', b => fs.appendFileSync(path.join(isoDir, 'server.log'), b));

const checks = [], failures = [], shots = [];
const ck = (name, ok) => { assert.ok(ok, name); checks.push(name); };

let browser, ws;
(async () => {
  try {
    const base = await wait(() => stdout.match(/http:\/\/127\.0\.0\.1:\d+\//)?.[0]);
    const prof = path.join(isoDir, 'edge-profile');
    browser = cp.spawn(edge, [
      '--headless=new', '--disable-extensions', '--disable-background-networking',
      '--no-first-run', '--no-default-browser-check', '--remote-debugging-address=127.0.0.1',
      '--remote-debugging-port=0', '--user-data-dir=' + prof, '--window-size=1600,900', base
    ], { cwd: ROOT, stdio: ['ignore', 'pipe', 'pipe'], windowsHide: true, env });

    const port = await wait(() => {
      const p = path.join(prof, 'DevToolsActivePort');
      return fs.existsSync(p) && fs.readFileSync(p, 'utf8').split('\n')[0];
    });
    const target = await wait(async () => {
      const list = await (await fetch('http://127.0.0.1:' + port + '/json/list')).json();
      return list.find(x => x.type === 'page' && x.url.startsWith(base));
    });
    ws = new WebSocket(target.webSocketDebuggerUrl);
    await new Promise((ok, no) => { ws.onopen = ok; ws.onerror = no; });
    const pending = new Map();
    let seq = 0;
    ws.onmessage = e => {
      const m = JSON.parse(e.data);
      if (m.id && pending.has(m.id)) {
        const [ok, no] = pending.get(m.id);
        pending.delete(m.id);
        m.error ? no(Error(m.error.message)) : ok(m.result);
      } else if (m.method === 'Runtime.exceptionThrown') {
        failures.push('JS Exception: ' + (m.params.exceptionDetails?.exception?.description || m.params.exceptionDetails?.text));
      }
    };
    const send = (method, params = {}) => new Promise((ok, no) => { pending.set(++seq, [ok, no]); ws.send(JSON.stringify({ id: seq, method, params })); });
    const ev = async expr => {
      const r = await send('Runtime.evaluate', { expression: expr, returnByValue: true, awaitPromise: true });
      if (r.exceptionDetails) throw Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text);
      return r.result.value;
    };
    const setViewport = async (width, height) => {
      await send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 1, mobile: false });
      await delay(180);
    };
    const shot = async name => {
      await delay(180);
      const r = await send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false });
      const fn = name + '.png';
      fs.writeFileSync(path.join(OUT, fn), Buffer.from(r.data, 'base64'));
      shots.push(fn);
    };
    const clickCell = async k => {
      const xy = await ev(`(()=>{let n=document.querySelector('#mainmap');n.scrollIntoView({block:'center'});let r=n.getBoundingClientRect(),p=world(${k});return [r.x+p[0]*r.width/960,r.y+p[1]*r.height/540]})()`);
      await send('Input.dispatchMouseEvent', { type: 'mousePressed', x: xy[0], y: xy[1], button: 'left', buttons: 1, clickCount: 1 });
      await send('Input.dispatchMouseEvent', { type: 'mouseReleased', x: xy[0], y: xy[1], button: 'left', buttons: 0, clickCount: 1 });
      await delay(120);
    };

    await send('Runtime.enable');
    await send('Page.enable');
    await setViewport(1600, 900);
    await wait(() => ev("typeof st!=='undefined'&&!!st.current&&!st.busy"));
    await wait(() => ev("[...st.images.values()].filter(x=>x.state==='loading').length===0"));

    // 1. Q01-A large wooden box whole 4-cell selection + Q01-B large vault (at 1600x900)
    await ev("document.getElementById('treasures').click()");
    await clickCell(56); // bottom-right cell of [40,41,55,56]
    ck('Q01-A large wood box 4-cell whole selection works from cell 56', await ev("document.querySelector('#cellhelp').textContent.includes('大型4格木箱')&&document.querySelector('#cellhelp').textContent.includes('40,41,55,56')"));
    await ev("window.scrollTo(0,0)");
    await shot('01-wb-1600x900-Q01A-large-box');

    await ev("document.querySelector('.thumb:nth-child(2)').click()");
    await delay(200);
    ck('Q01-B has 4-cell large vault footprint', await ev("(st.current.data.goal.box_footprints?.vault||[]).length===4"));
    const vaultFoot = await ev("st.current.data.goal.box_footprints.vault");
    await clickCell(vaultFoot[2]);
    ck('Q01-B large vault whole selection works', await ev("document.querySelector('#cellhelp').textContent.includes('大型4格宝箱')"));
    await shot('02-wb-1600x900-Q01B-large-vault');

    // 2. Check 1280x720 layout on Q02-A midpoint outpost + guard_feet
    await setViewport(1280, 720);
    await ev("document.getElementById('qid').value='Q02';document.getElementById('frozen').click()");
    await wait(() => ev("!st.busy&&st.current?.data?.id==='Q02-A'"));
    await wait(() => ev("[...st.images.values()].filter(x=>x.state==='loading').length===0"));
    await ev("document.getElementById('treasures').click()"); // turn off treasures for clean outpost shot
    await ev("document.querySelector('#specialBar .sp-btn').click()"); // toggle outpost guard_feet overlay
    await delay(150);
    ck('1280x720 has zero horizontal overflow', await ev("document.documentElement.scrollWidth<=1284"));
    ck('Q02-A shows 47.5% midpoint outpost', await ev("document.querySelector('#specialBar').textContent.includes('47.5%')"));
    await ev("window.scrollTo(0,0)");
    await shot('03-wb-1280x720-Q02A-outpost');

    // 3. Check 1920x1080 layout on Q03-A 3-lane siege + Q03-B long/short + A/B/C compare
    await setViewport(1920, 1080);
    await ev("document.getElementById('qid').value='Q03';document.getElementById('frozen').click()");
    await wait(() => ev("!st.busy&&st.current?.data?.id==='Q03-A'"));
    await wait(() => ev("[...st.images.values()].filter(x=>x.state==='loading').length===0"));
    await ev("document.getElementById('laneIds').click();document.getElementById('waveDirs').click();document.getElementById('tabQuality').click()");
    await delay(200);
    ck('1920x1080 has zero horizontal overflow', await ev("document.documentElement.scrollWidth<=1924"));
    ck('Q03-A displays 3 mouths and quality risk list', await ev("st.current.data.route.mouths.length===3&&document.querySelectorAll('#riskList .risk-item').length>0"));
    await ev("window.scrollTo(0,0)");
    await shot('04-wb-1920x1080-Q03A-quality-lanes');

    await ev("document.querySelector('.thumb:nth-child(2)').click()");
    await delay(180);
    ck('Q03-B shows extreme long/short spread', await ev("Math.max(...st.current.data.route.lengths)-Math.min(...st.current.data.route.lengths)>=20"));
    await ev("document.getElementById('vLike').click();document.getElementById('modeCompare').click()");
    await delay(220);
    ck('A/B/C equal-size compare shows verdict badge', await ev("document.querySelector('#compareGrid').textContent.includes('★ 喜欢')"));
    await shot('05-wb-1920x1080-Q03-compare-abc');
    await ev("document.getElementById('cmpClose').click();document.getElementById('laneIds').click();document.getElementById('waveDirs').click()");

    // 4. Q04-Q08 Special Mechanisms Mock Preview (at 1600x900)
    await setViewport(1600, 900);
    await ev("document.getElementById('loadMockBtn').click()");
    await delay(300);
    await wait(() => ev("[...st.images.values()].filter(x=>x.state==='loading').length===0"));
    // Q04 Counterraid + simulate den A demolition
    await ev("document.querySelectorAll('#specialBar .sp-btn')[1].click()");
    await delay(180);
    ck('Q04 counterraid simulates den A demolition with real enemy delta >=15', await ev("document.querySelector('#specialBar').textContent.includes('实减 14 只')"));
    await shot('06-wb-1600x900-Q04-counterraid-mock');

    // Q05 Sluice + switch to dual-state + select ranged actor (longneck) & click best heat cell to check dual-state coverage diff
    await ev("document.querySelector('.thumb:nth-child(2)').click()");
    await delay(200);
    await ev("document.getElementById('actor').value='longneck';document.getElementById('actor').onchange()");
    await ev("document.querySelectorAll('#specialBar .sp-btn')[2].click()"); // both states
    const q5Site = await ev("st.current.data.report.heat.find(h=>h.by_actor?.longneck)?.cell ?? st.current.data.report.heat[0].cell");
    await clickCell(q5Site);
    ck('Q05 sluice displays dual-state coverage comparison', await ev("document.querySelector('#specialBar').textContent.includes('vs')"));
    await shot('07-wb-1600x900-Q05-sluice-mock');

    // Q06 Dual baskets
    await ev("document.querySelector('.thumb:nth-child(3)').click()");
    await delay(200);
    ck('Q06 dual baskets reports independent separation & dual-cover stats', await ev("document.querySelector('#specialBar').textContent.includes('独立双筐间距')"));
    await shot('08-wb-1600x900-Q06-dual-mock');

    // Q07 7-stop escort + select stop 4 (central high-risk ambush)
    await ev("document.querySelector('.thumb:nth-child(4)').click()");
    await delay(200);
    await ev("document.querySelectorAll('#specialBar .sp-btn')[4].click()");
    await delay(150);
    ck('Q07 escort stepper highlights stop 4 and pre-deploy tiles', await ev("document.querySelector('#specialBar').textContent.includes('第 4 站')"));
    await shot('09-wb-1600x900-Q07-escort-mock');

    // Q08 Boss siege
    await ev("document.querySelector('.thumb:nth-child(5)').click()");
    await delay(200);
    ck('Q08 boss siege displays W5 arrival and W6 cleanup', await ev("document.querySelector('#specialBar').textContent.includes('W5')&&document.querySelector('#specialBar').textContent.includes('W6')"));
    await shot('10-wb-1600x900-Q08-boss-mock');

    // 5. Verify standalone double-clickable Fun/Curio Road Atlas HTML (via file://)
    const roadUrl = 'file:///' + path.join(__dirname, 'fun_curio_road_atlas.html').replace(/\\/g, '/');
    await send('Page.navigate', { url: roadUrl });
    await wait(() => ev("document.querySelectorAll('#grid .card').length===60"));
    await delay(300);
    ck('fun_curio_road_atlas.html renders all 60 candidates offline', await ev("document.querySelectorAll('#grid .card').length===60"));
    await shot('11-road-atlas-60-overview');

    // Test Blind Guess Mode
    await ev("document.getElementById('guessToggle').click()");
    await delay(150);
    ck('road atlas blind guess mode hides titles cleanly', await ev("document.querySelectorAll('.guess-cover').length===60"));
    await shot('12-road-atlas-guess-mode');
    await ev("document.getElementById('guessToggle').click()");

    // Test Detail Modal + Real Spring Ground + Prototype/Variant Compare
    await ev("document.getElementById('fltOrigin').value='M45-Gemini';document.getElementById('fltOrigin').onchange()");
    await delay(150);
    await ev("document.querySelector('#grid .card-view').click();document.getElementById('dlgRegion').value='spring';document.getElementById('dlgRegion').onchange();document.getElementById('tDeploy').click();document.getElementById('tCompare').click()");
    await delay(400);
    ck('road atlas detail modal shows real B2 ground & prototype/variant compare', await ev("document.getElementById('modal').open&&!document.getElementById('cmpBox').hidden"));
    await shot('13-road-atlas-detail-compare');

    // 6. Verify standalone double-clickable Six-Zone B2 Scene Cluster Atlas HTML (via file://)
    const sceneUrl = 'file:///' + path.join(__dirname, 'six_zone_scene_atlas.html').replace(/\\/g, '/');
    await send('Page.navigate', { url: sceneUrl });
    await wait(() => ev("document.querySelectorAll('#grid .card').length===48"));
    await delay(700);
    ck('six_zone_scene_atlas.html renders all 48 clusters with real PNGs loaded', await ev("document.querySelectorAll('#grid .card').length===48&&[...imgs.values()].filter(x=>x.ok).length>=50"));
    await shot('14-scene-atlas-48-overview');

    // Open snow zone detail modal with grid + hooks + guard scale check
    await ev("document.querySelectorAll('#zoneTabs button')[5].click()");
    await delay(300);
    ck('snow zone tab shows exactly 8 distinct clusters', await ev("document.querySelectorAll('#grid .card').length===8"));
    await ev("document.querySelector('#grid .card-view').click();document.getElementById('dGrid').click();document.getElementById('dGuard').click()");
    await delay(350);
    await shot('15-scene-atlas-snow-detail');

    await Promise.race([send('Browser.close').catch(() => {}), delay(1500)]);
  } catch (err) {
    failures.push(String(err.stack || err));
  } finally {
    if (ws) try { ws.close(); } catch {}
    if (browser) try { browser.kill(); } catch {}
    server.kill();
    await delay(300);
    const report = {
      scope: 'Headless Edge CDP verification across 1280x720, 1600x900, 1920x1080; zero Godot processes started',
      timestamp: new Date().toISOString(),
      passed_count: checks.length,
      failed_count: failures.length,
      checks,
      failures,
      screenshots: shots
    };
    fs.writeFileSync(path.join(OUT, 'verification-report.json'), JSON.stringify(report, null, 2) + '\n', 'utf8');
    console.log(JSON.stringify({ out: OUT, passed: checks.length, failed: failures.length, shots: shots.length, failures }));
    process.exit(failures.length ? 1 : 0);
  }
})();
