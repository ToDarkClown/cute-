"""M20 final same-source integration gate. Explicitly no export or package.
Run in the coordinator's exclusive engine slot after all parallel edits settle.
Every gate gets fresh profile and temp roots; all failures and source drift survive.
Historical checker fixtures are NOT formal runtime acceptance.
"""
from __future__ import annotations
import argparse, csv, datetime, hashlib, json, os, re, subprocess, sys, time, uuid
from pathlib import Path
from studio_guard import check_memory

ROOT = Path(__file__).resolve().parents[1]
EVIDENCE = ROOT / 'design/garden-guard/m20/evidence'
PY = [sys.executable, '-B', '-X', 'utf8']


def dump(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')


def sha(path):
    with path.open('rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()


def git(*args):
    return subprocess.check_output(['git', '--no-optional-locks', *args], cwd=ROOT)


def identity():
    # Hash every current tracked or nonignored untracked game source/resource,
    # QA/tool input, registration and license. Historical receipts/screenshots
    # and generated .godot cache are not source; imported payloads have their
    # own exact checks. A removed tracked member appears as a missing entry.
    names = set(git('ls-files', '-z', '--cached', '--others', '--exclude-standard').decode('utf-8').split('\0'))
    rows = {}
    for name in sorted(names):
        if not name:
            continue
        if not (name.startswith(('game/', 'tools/', 'licenses/')) or name in {'AGENTS.md', 'README.md', 'play.cmd', 'THIRD-PARTY-NOTICES.txt', 'THIRD-PARTY-REFERENCES.md', 'design/garden-guard/asset_registry.json', 'design/garden-guard/asset_plan.json', 'design/garden-guard/content_plan.json'}):
            continue
        if name.startswith('game/.godot/') or '/__pycache__/' in name:
            continue
        p = ROOT / name
        rows[name] = sha(p) if p.is_file() else None
    payload = json.dumps(rows, ensure_ascii=False, sort_keys=True, separators=(',', ':')).encode()
    return {'schema':'m20.source/1', 'head':git('rev-parse','HEAD').decode().strip(), 'count':len(rows), 'sha256':hashlib.sha256(payload).hexdigest(), 'files':rows}


def godot_idle():
    if os.name != 'nt':
        raise RuntimeError('M20 authority is the Win10 source worktree')
    output = subprocess.check_output(['tasklist', '/FO', 'CSV', '/NH'], text=True, errors='replace')
    rows = [row for row in csv.reader(output.splitlines()) if len(row) >= 5 and row[1].strip().isdigit()]
    if not rows:
        raise RuntimeError('No trustworthy Windows process list; refusing to launch or certify exit')
    return not any(row[0].lower().startswith('godot') for row in rows)


def env_for(dest, label, engine):
    base = ROOT / 'tmp/checks' / ('m20-iso-' + uuid.uuid4().hex)
    base.mkdir(parents=True, exist_ok=False)
    env = dict(os.environ, GODOT_BIN=str(engine), PYTHONDONTWRITEBYTECODE='1', PYTHONIOENCODING='utf-8', GARDEN_GUARD_REPORT_DIR=str(dest))
    for name in tuple(env):
        if name.startswith(('GG_M','M8_','M9_','M10_','M11_','M12_','M13_','M14_','M15_','M16_','M17_','M18_','M19_','M20_')):
            env.pop(name)
    dirs = {}
    for key in ('APPDATA','LOCALAPPDATA','TEMP','TMP'):
        p = base / key
        p.mkdir()
        env[key] = dirs[key] = str(p)
    return env, dirs


def run_one(name, argv, timeout, dest, engine):
    if not godot_idle():
        raise RuntimeError('External Godot is running. No process was started or stopped.')
    env, dirs = env_for(dest, name, engine)
    log = dest / (name + '.log')
    start = time.monotonic()
    abort = ''
    code = None
    with log.open('wb') as stream:
        check_memory()
        child = subprocess.Popen(argv, cwd=ROOT, env=env, stdout=stream, stderr=subprocess.STDOUT)
        try:
            deadline = start + timeout
            while child.poll() is None:
                check_memory()
                if time.monotonic() >= deadline:
                    raise subprocess.TimeoutExpired(argv, timeout)
                time.sleep(1)
            code = child.returncode
        except (RuntimeError, OSError, subprocess.TimeoutExpired) as err:
            abort = str(err)
            if child.poll() is None:
                child.kill()
                child.wait(timeout=20)
    exited = godot_idle()
    row = {'name':name, 'argv':argv, 'exit':code, 'abort':abort, 'godot_exited':exited, 'seconds':round(time.monotonic()-start,3), 'isolation':dirs, 'log':log.name, 'log_sha256':sha(log), 'passed':code == 0 and not abort and exited}
    if name == 'formal-live-source' and row['passed']:
        try:
            from m20_source_gate import verify_live
            witness = json.loads((dest / 'm20_source_probe.json').read_text('utf-8'))
            assert verify_live(witness['provenance']) is True
            assert witness['rejected']['legacy']['ok'] is False and witness['rejected']['forged']['ok'] is False
            row['live_provenance_verified'] = True
        except (ImportError, ValueError, KeyError, AssertionError, OSError) as err:
            row['live_provenance_verified'] = False
            row['provenance_error'] = str(err)
            row['passed'] = False
    if name == 'python-full':
        log_text = log.read_text('utf-8', errors='replace')
        row['unittest_summary'] = re.findall(r'(?m)^(?:Ran \d+ tests?[^\r\n]*|OK(?: \([^\r\n]*\))?|FAILED[^\r\n]*)$', log_text)
    return row


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('suite', choices=('static','python','engine','all','signature'))
    p.add_argument('--godot', type=Path, default=Path('D:/godot/Godot_v4.7.2-stable_win64_console.exe'))
    p.add_argument('--only', help='Exact gate selection; recorded as subset')
    a = p.parse_args()
    engine = a.godot.resolve()
    if not engine.is_file():
        p.error('Godot path missing')
    if not godot_idle():
        p.error('Godot busy; no test started')
    run = EVIDENCE / ('joint-' + datetime.datetime.now().strftime('%Y%m%d-%H%M%S-') + uuid.uuid4().hex[:8])
    run.mkdir(parents=True, exist_ok=False)
    before = identity()
    dump(run/'before.json', before)
    if a.suite == 'signature':
        print(run, before['sha256'], before['count'], flush=True)
        return 0
    groups = {
        'static':[
            ('campaign-contract',PY+['tools/m20_campaign_contract.py','--report',str(run/'campaign-contract.json')],120),
            ('controlled-growth-witness',PY+['tools/m20_level_growth.py','--verify'],120),
            ('asset-disposition',PY+['tools/check_m20_asset_disposition.py'],300),
            ('asset-registry',PY+['tools/build_asset_registry.py','--check'],300),
            ('m13-projection',PY+['tools/m13_core_projection.py'],300),
            ('m14-projection',PY+['tools/m14_runtime_projection.py','--check'],300),
            ('formal-source',PY+['tools/check_m15_formal.py'],300),
            ('positive-closure',PY+['tools/m15_export_policy.py'],300),
            ('license',PY+['tools/check_licenses.py','--report',str(run/'license_strict.json')],300),
            ('docs',PY+['design/garden-guard/validate_plan.py'],180),
        ],
        'python':[('python-full',PY+['-m','unittest','discover','-s','tools/tests','-v'],10800)],
        'engine':[
            ('formal-live-source',PY+['tools/run_s5_runtime.py','m20_source_probe','--visible','--timeout','90'],120),
            ('legacy-entry-reject',PY+['tools/m20_entry_qa.py','legacy-reject'],100),
            ('legacy-component-control',PY+['tools/m20_entry_qa.py','legacy-component'],120),
            ('wallet-cold-formal',PY+['tools/m20_experience_qa.py','wallet'],180),
            ('course-formal-g001-g004',PY+['tools/m16r_tutorial_course.py'],650),
            ('graduation-formal-native',PY+['tools/m20_graduation_qa.py','--visible'],120),
            ('collection-visual-fixture',PY+['tools/m19_acceptance.py','probe','m19_album_test','--visible','--capture','--fixture-terms','--timeout','100'],180),
            ('project',['powershell','-NoProfile','-File','tools/check.ps1','-RequireGame','-Godot',str(engine),'-Python',sys.executable,'-Report',str(run/'asset_check.json')],900),
            ('godot-checker-fixtures',PY+['tools/test_godot_checker.py','--godot',str(engine)],900),
        ],
    }
    gates = [g for section in groups for g in groups[section] if (a.suite == 'all' or a.suite == section) and (not a.only or g[0] == a.only)]
    if not gates:
        p.error('No matching gate')
    rows = []
    for name, argv, timeout in gates:
        print('START',name,flush=True)
        row = run_one(name,argv,timeout,run,engine)
        rows.append(row)
        dump(run/'gates.json',rows)
        print('END',name,row['exit'],row['godot_exited'],flush=True)
        # Do not automatically retry, and stop on unsafe resource/process state.
        if row['abort'] or not row['godot_exited']:
            break
    after = identity()
    dump(run/'after.json',after)
    changed = sorted(k for k in set(before['files'])|set(after['files']) if before['files'].get(k) != after['files'].get(k) or (k in before['files']) != (k in after['files']))
    same = before['sha256'] == after['sha256'] and before['head'] == after['head']
    ok = same and len(rows)==len(gates) and all(r['passed'] for r in rows)
    receipt = {'schema':'m20.joint/1','suite':a.suite,'subset':a.only,'scope':'Developer-run source/fixture checks only; not production packaging, independent QA or human play. Formal runtime receipts separate.','source_before':before['sha256'],'source_after':after['sha256'],'same_source':same,'changed':changed,'expected_gates':len(gates),'gates':rows,'passed':ok}
    dump(run/'receipt.json',receipt)
    print('RECEIPT',run,'PASS',ok,flush=True)
    return 0 if ok else 1


if __name__=='__main__':
    raise SystemExit(main())
