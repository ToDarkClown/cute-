"""Latest M21 online gift. Current formal scene only, synthetic isolated profiles only.
'all' takes at least 300 real seconds. Cold arms open the copied A/B banks from
the corresponding successful producer in a different process and four brand-new directories.
No gameplay clock override, system-time changes, player profile, wagering, or packaging.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import time
import uuid
from check_assets import engine_errors
from m20_source_gate import preflight, verify_live
from play_level import idle
from studio_guard import desktop_lock, native_engine, run_guarded

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / 'game'
EVIDENCE = ROOT / 'design/garden-guard/m21/evidence'
CASES = ('controlled', 'layouts', 'modes', 'cold-ready', 'graduation', 'real', 'cold-partial')


def write(p, value):
    p.write_text(json.dumps(value, ensure_ascii=False, indent=2) + '\n', 'utf-8')


def exact_json(a, b):
    """JSON-native type-preserving deep equality; bool is never equal to int."""
    if type(a) is not type(b):
        return False
    if isinstance(a, dict):
        return a.keys() == b.keys() and all(exact_json(a[k], b[k]) for k in a)
    if isinstance(a, list):
        return len(a) == len(b) and all(exact_json(x, y) for x, y in zip(a, b))
    return a == b


def run_case(kind, parent, prior=None):
    assert kind in CASES
    tag = uuid.uuid4().hex
    iso = ROOT / 'tmp' / ('m21-gift-' + tag)
    dest = parent / kind
    dest.mkdir(exist_ok=False)
    iso.mkdir(exist_ok=False)
    env = {k: v for k, v in os.environ.items() if not k.startswith(('GG_M', 'GARDEN_GUARD_REPORT', *(f'M{i}_' for i in range(8, 22))))}
    for key in ('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP'):
        path = iso / key
        path.mkdir(exist_ok=False)
        env[key] = str(path)
    user = iso / 'APPDATA/GardenGuard'
    user.mkdir(exist_ok=False)
    # Explicit fictional previous-consent fixture, same as other M21 gates.
    # Never read a player's terms receipt and never click the acceptance dialog.
    terms = (GAME / 'data/opentracks_terms.txt').read_text('utf-8-sig').strip()
    if not terms:
        raise ValueError('Missing fixture terms text')
    (user / 'audio_terms.sha256').write_text(hashlib.sha256(terms.encode()).hexdigest(), 'ascii')
    cold = kind.startswith('cold-')
    if cold:
        want = {'cold-ready': 'modes', 'cold-partial': 'real'}[kind]
        if not prior or not prior['passed'] or prior['kind'] != want:
            raise ValueError('Cold arm requires this suite’s successful matching producer')
        src = Path(prior['iso']).resolve()
        if src.parent != ROOT / 'tmp' or not src.name.startswith('m21-gift-'):
            raise ValueError('Not a private synthetic gift producer')
        bank = src / 'APPDATA/GardenGuard/players/slot-main'
        cold_bank = user / 'players/slot-main'
        cold_bank.mkdir(parents=True)
        for name in ['state.a', 'state.b']:
            f = bank / name
            if f.is_symlink() or not f.resolve().is_relative_to(src):
                raise ValueError('Redirected synthetic bank refused')
            if f.exists():
                shutil.copyfile(f, cold_bank / name)
        if not any(cold_bank.iterdir()):
            raise ValueError('Producer failed to save its isolated banks')
        env['GG_M21_GIFT_EXPECT'] = json.dumps(prior['snapshot'])
        # Deliberate time OUTSIDE any running Godot. Do not fake system time.
        if not idle():
            raise RuntimeError('External Godot in offline gap, abort')
        time.sleep(6.5)
    visible = kind not in ('controlled', 'cold-partial')
    env['GARDEN_GUARD_REPORT_DIR'] = str(dest)
    env['GG_M21_GIFT_CASE'] = kind
    report = dest / 'report.json'
    log = dest / 'engine.log'
    eng = native_engine(env.get('GODOT_BIN', 'D:/godot/Godot_v4.7.2-stable_win64_console.exe'))
    argv = [eng, '--path', str(GAME), '--script', 'res://tests/m21_gift_native.gd', '--accessibility', 'disabled']
    if not visible:
        argv += ['--headless']
    argv += ['--', str(report), '--test-user']
    pre = preflight(GAME)
    with desktop_lock():
        if not idle():
            raise RuntimeError('Godot/production game already active; refusing to run')
        start = time.monotonic()
        rc = run_guarded(argv, env=env, logfile=log, timeout=(385 if kind == 'real' else 115))
        elapsed = time.monotonic() - start
        clean = idle()
    if not clean:
        raise RuntimeError('Godot still present after test; stop before any later arm')
    data = json.loads(report.read_bytes()) if report.exists() else {}
    errors, notes = engine_errors(log.read_text('utf-8', errors='replace'))
    fails = list(data.get('failures', []))
    provenance = [data.get('source', {})] + data.get('other_sources', [])
    for v in provenance:
        try:
            if not verify_live(v, GAME):
                raise ValueError('verify_live refused')
            if Path(v['user_dir']).resolve() != user.resolve():
                raise ValueError('Live gate did not use this run’s fresh profile')
        except (KeyError, ValueError, OSError) as exc:
            fails.append(str(exc))
    checks = data.get('checks', [])
    if not checks or any(row.get('ok') is not True for row in checks):
        fails.append('Missing or false engine assertions')
    if data.get('kind') != kind or not data.get('pid'):
        fails.append('Missing matching native case report or process identity')
    elif not data.get('evidence_complete'):
        fails.append('Native arm not accepted; see its preserved failed assertions')
    if visible and not data.get('frames'):
        fails.append('No native frame in visual arm')
    for capture in data.get('frames', []):
        path = dest / capture['name']
        if path.parent != dest or not path.is_file() or path.stat().st_size < 3000:
            fails.append('Missing native screenshot '+str(path))
    if kind == 'real':
        w = data.get('real_wait', {})
        if (elapsed < 300 or w.get('wall_before_click_ms', -1) < 300000 or
                w.get('wallet_before') != 6000 or w.get('wallet_after') != 6500 or
                w.get('early_ready') is not False or w.get('applied') != 500 or w.get('pending') != 0 or
                w.get('floating_amounts') != ['\u83b7\u5f97\u91d1\u5e01 +500']):
            fails.append('Real time, real input, or actual wallet evidence incomplete')
    snap = data.get('snapshot', {})
    if cold and (not isinstance(snap.get('book'), dict) or
                 kind == 'cold-partial' and not exact_json(snap['book'], prior['snapshot']['book'])):
        fails.append('Independent post-process ledger check: keys, types, arrays or values differ')

    result = dict(kind=kind, native=visible, pid=data.get('pid'), passed=not errors and rc == 0 and not fails,
                  exit_code=rc, exited=clean, checks=len(checks), seconds=round(elapsed, 3), iso=str(iso),
                  evidence=str(dest.relative_to(ROOT)), fail=fails, engine_errors=errors, notes=notes,
                  source_receipts=len(provenance), source_preflight=pre, snapshot=snap,
                  shots=data.get('frames', []), real_wait=data.get('real_wait'),
                  seeded_from=prior['evidence'] if prior and cold else None,
                  scope='Developer-run; real elapsed wait in real arm; synthetic input and controlled setups, not human QA.')
    write(dest / 'receipt.json', result)
    print(kind, 'PASS' if result['passed'] else 'FAIL', result['checks'], result['seconds'], str(dest), flush=True)
    if result['fail'] or errors:
        print(result['fail'], errors, flush=True)
    return result


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('case', choices=('all', 'controlled', 'layouts', 'modes', 'graduation', 'real', 'ready-pair', 'real-pair'))
    a = p.parse_args()
    cases = {'all': CASES, 'ready-pair': ('modes', 'cold-ready'),
             'real-pair': ('real', 'cold-partial')}.get(a.case, (a.case,))
    dest = EVIDENCE / ('gift-' + time.strftime('%Y%m%d-%H%M%S-') + uuid.uuid4().hex[:8])
    dest.mkdir(parents=True, exist_ok=False)
    rows = []
    for kind in cases:
        prior = None
        if kind.startswith('cold-'):
            prior = rows[-1]
        value = run_case(kind, dest, prior)
        rows.append(value)
        passed = len(rows) == len(cases) and all(row['passed'] for row in rows)
        result = dict(schema='m21.gift.qa/1', suite=a.case, expected=list(cases), passed=passed, rows=rows,
                      full_gift=passed and a.case=='all', checks=sum(r['checks'] for r in rows))
        write(dest / 'receipt.json', result)
        if not value['passed']:
            break
    print('RECEIPT', dest/'receipt.json', flush=True)
    return 0 if result['passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())

