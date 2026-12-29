"""Automated Windows startup/notice checks with isolated saves and HWND evidence."""
import argparse
import ctypes
import json
import os
import subprocess
import time
from pathlib import Path

from check_assets import engine_errors
from export_s3 import sources, sha
from run_s5_runtime import GODOT, ROOT


def native_probe(executable, runtime, mode, launch, fixture):
    """Launch the release template normally: release builds ignore --script."""
    env = dict(os.environ)
    for key in ['APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP']:
        folder = runtime / ('native_' + key.lower())
        folder.mkdir()
        env[key] = str(folder)
    save = Path(env['APPDATA']) / 'GardenGuardS1/test_garden_guard_s5/save.json'
    from opentracks_release import seed_smoke_receipt
    seed_smoke_receipt(save.parent.parent)
    if mode != 'fresh':
        save.parent.mkdir(parents=True)
        save.write_bytes(fixture.read_bytes())
    startup = subprocess.STARTUPINFO()
    if launch == 'minimized_launcher':
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = 2
    user = ctypes.windll.user32
    callback_type = ctypes.WINFUNCTYPE(ctypes.c_bool, ctypes.c_void_p, ctypes.c_void_p)
    user.EnumWindows.argtypes = [callback_type, ctypes.c_void_p]
    user.GetWindowThreadProcessId.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_ulong)]
    user.GetWindowTextW.argtypes = [ctypes.c_void_p, ctypes.c_wchar_p, ctypes.c_int]
    user.IsWindowVisible.argtypes = [ctypes.c_void_p]
    user.IsIconic.argtypes = [ctypes.c_void_p]
    log = runtime / 'native_engine.log'
    process = subprocess.Popen([str(executable), '--log-file', str(log), '--',
                                '--smoke-test', '--test-user'], cwd=executable.parent,
                               env=env, startupinfo=startup, stdout=subprocess.DEVNULL,
                               stderr=subprocess.DEVNULL)
    snapshots = []
    started = time.monotonic()
    try:
        while process.poll() is None:
            windows = []
            @callback_type
            def collect(handle, unused):
                pid = ctypes.c_ulong()
                user.GetWindowThreadProcessId(handle, ctypes.byref(pid))
                if pid.value == process.pid:
                    title = ctypes.create_unicode_buffer(256)
                    user.GetWindowTextW(handle, title, 256)
                    if 'S5' in title.value:
                        windows.append({'title': title.value,
                                        'visible': bool(user.IsWindowVisible(handle)),
                                        'iconic': bool(user.IsIconic(handle))})
                return True
            user.EnumWindows(collect, None)
            snapshots.append({'elapsed': time.monotonic()-started, 'windows': windows})
            assert time.monotonic()-started < 30, 'Release did not complete smoke launch'
            time.sleep(.05)
    finally:
        if process.poll() is None:
            process.kill()
            process.wait()
    end = time.monotonic()-started
    steady = [s for s in snapshots if end-.9 <= s['elapsed'] <= end-.3]
    expected = 'main' if mode == 'fresh' else 'garden' if mode == 'desktop' else mode
    def active_matches(sample):
        visible = [w for w in sample['windows'] if w['visible'] and not w['iconic']]
        return len(visible) == 1 and ('桌边' in visible[0]['title']) == (expected != 'main')
    fatal, _ = engine_errors(log.read_text('utf8') if log.exists() else '')
    assert process.returncode == 0 and not fatal, (mode, launch, fatal)
    assert len(steady) >= 3 and all(active_matches(s) for s in steady), (mode, launch, steady)
    state = json.loads(save.read_text('utf8'))
    assert state['mode'] == expected and state['save_sequence'] >= 1, (mode, state['mode'])
    return {'case': mode+'_'+launch, 'assertions': 3, 'steady_hwnd_samples': steady,
            'saved_mode': state['mode'], 'passed': True}


def run(executable=None, project=None):
    project = Path(project) if project is not None else ROOT / 'game'
    executable = Path(executable or GODOT).resolve()
    standalone = executable != Path(GODOT).resolve()
    output = Path(os.environ.get('GARDEN_GUARD_REPORT_DIR') or ROOT / 'tmp/checks')
    output.mkdir(parents=True, exist_ok=True)
    results = []
    native_results = []
    for launch in ['normal', 'minimized_launcher', 'native_minimized_during_ready']:
        for mode in ['fresh', 'main', 'garden', 'pet', 'desktop']:
            label = mode + '_' + launch
            runtime = ROOT / 'tmp' / ('s5_startup_' + label + '_' + str(time.time_ns()))
            runtime.mkdir(parents=True)
            env = dict(os.environ)
            for key in ['APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP']:
                folder = runtime / key.lower()
                folder.mkdir()
                env[key] = str(folder)
            report = runtime / 'checks.json'
            cmd = [str(Path(GODOT).resolve())]
            if standalone:
                cmd += ['--main-pack', str(executable.with_suffix('.pck'))]
            else:
                cmd += ['--path', str(project)]
            cmd += ['--script', str(project / 'tests/s5_notice_startup_test.gd'),
                    '--log-file', str(runtime / 'engine.log'), '--', str(report),
                    '--test-user', '--startup-mode', mode, '--emit-fixture']
            if label == 'fresh_normal':
                cmd += ['--notices']
            if launch == 'native_minimized_during_ready':
                cmd += ['--native-minimize-during-ready']
            startup = subprocess.STARTUPINFO()
            if launch == 'minimized_launcher':
                startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
                startup.wShowWindow = 2  # SW_SHOWMINIMIZED, as a minimized shortcut.
            process = subprocess.run(cmd, env=env, cwd=executable.parent,
                                     startupinfo=startup, capture_output=True,
                                     text=True, encoding='utf8', errors='replace', timeout=90)
            log = (runtime / 'engine.log').read_text('utf8')
            fatal, _ = engine_errors(log + process.stdout + process.stderr)
            assert not process.returncode and not fatal, (label, str(runtime), log[-5000:])
            data = json.loads(report.read_text('utf8'))
            assert not data['failures'], (label, data['failures'])
            results.append({'case': label, **data})
            if standalone and launch != 'native_minimized_during_ready':
                native_results.append(native_probe(executable, runtime, mode, launch,
                                                   Path(str(report)+'.fixture.json')))
            for screenshot in runtime.glob('s5_notice_*.png'):
                (output / screenshot.name).write_bytes(screenshot.read_bytes())
            print(label + ': ' + str(data['assertions']) + ' assertions passed', flush=True)
    result = {'ok': True, 'standalone': standalone,
              'executable_sha256': sha(executable), 'sources': sources(project),
              'pck_sha256': sha(executable.with_suffix('.pck')) if standalone else None,
              'assertions': sum(case['assertions'] for case in results), 'cases': results,
              'native_release_cases': native_results,
              'native_release_assertions': sum(case['assertions'] for case in native_results)}
    destination = output / ('s5_standalone_startup_checks.json' if standalone else 's5_startup_checks.json')
    destination.write_text(json.dumps(result, ensure_ascii=False, indent=2) + '\n', 'utf8')
    return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--executable')
    args = parser.parse_args()
    run(args.executable)
