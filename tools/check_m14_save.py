"""Native headless M14 crash/recovery. Never open a historical/player save."""
import argparse
import hashlib
import json
import os
import subprocess
import time
import uuid
from pathlib import Path

import play_m14
from studio_guard import check_memory, desktop_lock, native_engine

ROOT = Path(__file__).resolve().parents[1]
PHASES = ('seed', 'interrupted', 'verify')

SOURCES = ['game/scripts/garden_guard/m14/'+x for x in ('save_store.gd','save_path.gd','save_io.gd','reward_book.gd')] + ['game/tests/m14_save_probe.gd','tools/check_m14_save.py']
def signature():
    return {k:hashlib.sha256((ROOT/k).read_bytes()).hexdigest() for k in SOURCES}

def run(phases=PHASES):
    if not play_m14.idle():
        raise RuntimeError('已有游戏进程，未开始。')
    home = ROOT / 'tmp/checks' / ('m14-save-cold-' + uuid.uuid4().hex)
    home.mkdir(parents=True)
    shared = play_m14.new_slot()
    rows = []
    before = signature()
    for phase in phases:
        if not play_m14.idle():
            raise RuntimeError('上项仍未退出。')
        case = home / phase
        case.mkdir()
        env = play_m14.isolated(case)
        env.update(GG_M14_PROFILE_ROOT=str(play_m14.new_slot() if phase in ('matrix','paths') else shared), GG_M14_SLOT='main')
        out = case / 'result.json'
        log = case / 'engine.log'
        cmd = [native_engine(play_m14.engine()), '--headless', '--accessibility', 'disabled', '--path', str(ROOT / 'game'), '--script', 'res://tests/m14_save_probe.gd', '--', str(out), phase, '--test-user']
        check_memory()
        with desktop_lock(), log.open('wb') as stream:
            proc = subprocess.Popen(cmd, stdout=stream, stderr=subprocess.STDOUT, env=env)
            until = time.monotonic() + 35
            try:
                while not out.exists() and proc.poll() is None and time.monotonic()<until:
                    time.sleep(.05)
                if not out.is_file():
                    raise RuntimeError(f'{phase} 未产出回执: {log}')
                # Files are tiny. A successful complete decode is required before killing.
                for _ in range(10):
                    try:
                        receipt = json.loads(out.read_bytes())
                        break
                    except (ValueError, PermissionError):
                        time.sleep(.03)
                else:
                    raise ValueError(f'{phase}: invalid receipt')
                if receipt['native_pid'] != proc.pid or receipt['failures']:
                    raise RuntimeError(f'{phase}: wrong process or failed: {receipt}')
                if phase in ('seed','interrupted'):
                    if receipt['done'] or proc.poll() is not None:
                        raise RuntimeError('fault boundary was not reached in a live process')
                    proc.kill()  # EXACT process we launched, after durable marker; no broad kill.
                rc = proc.wait(timeout=10)
                if phase not in ('seed','interrupted') and (not receipt['done'] or rc != 0):
                    raise RuntimeError('final cold restart failed')
            finally:
                if proc.poll() is None:
                    proc.kill()
                    proc.wait(timeout=6)
        if not play_m14.idle():
            raise RuntimeError('测试笔结束有Godot进程残留，请检查。')
        if any(x in log.read_text('utf-8', errors='replace') for x in ('SCRIPT ERROR:', 'ERROR:')):
            raise RuntimeError(f'{phase}: {log}')
        rows.append(dict(phase=phase, killed=phase in ('seed','interrupted'), code=rc, receipt=receipt,
                         isolated={k:env[k] for k in ('APPDATA','LOCALAPPDATA','TEMP','TMP')}))
    (home/'summary.json').write_text(json.dumps({'signatures_before':before,'signatures_after':signature(),'cases':rows,'shared_root':str(shared),'type':'native headless OS process death; no player QA'},ensure_ascii=False,indent=2),encoding='utf8')
    print(home)
if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--suite',choices=('all','paths','matrix','cold'),default='cold')
    part=cli.parse_args().suite
    run(('paths','matrix',*PHASES) if part=='all' else PHASES if part=='cold' else (part,))
