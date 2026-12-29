"""Export and verify the S5 simultaneous-path revision without replacing earlier releases."""
import opentracks_release as music
import json
import os
import shutil
import subprocess
import time
import zipfile

from check_assets import engine_errors
from export_s3 import ROOT, sha, sources
from export_s5 import runtime_binaries
from package_s5 import dump, execute, independent
from run_s5_runtime import GODOT
from license_registry import stage_licenses


def main(campaign100=False, arcade=False, project=None):
    campaign100 = campaign100 or arcade
    project = project if project is not None else ROOT / 'game'
    suites = [
        's5_model_test', 's5_rules_test', 's5_compatibility_test',
        's5_campaign_test', 's5_app_test', 's5_usability_test', 's5_multilane_test',
    ]
    if campaign100:
        suites += ['s5_campaign100_test', 's5_campaign100_play_test', 's5_editor_test', 's5_flow_test',
                   's5_feedback_test', 's5_pet_regression_test', 's5_polish_test', 's5_window_test', 's5_notice_startup_test']
    if arcade:
        suites += ['s5_arcade_deluxe_test']
    reports = {}
    for name in suites:
        path = ROOT / 'tmp/checks' / (name + '.json')
        report = json.loads(path.read_text('utf8'))
        assert not report['failures'], name
        reports[name] = report
    campaign = reports['s5_campaign_test']
    assert campaign['complete'] and campaign['combinations'] == 82 and len(campaign['traces']) == 131
    assert len(reports['s5_multilane_test']['waves']) == 57
    if campaign100:
        assert reports['s5_campaign100_play_test']['complete'] and reports['s5_campaign100_play_test']['levels'] == 100
        assert sum(len(trace['samples']) for trace in reports['s5_campaign100_play_test']['traces']) == 516
        assert '\nOK' in (ROOT / 'tmp/s5_campaign100_python_tests.log').read_text('utf8')
    asset = json.loads((ROOT / 'tmp/checks/asset_check.json').read_text('utf8'))
    assert asset['ok'] and asset['stages']['godot']['frames'] == 689

    release_name = 'garden_guard_s5_arcade' if arcade else 'garden_guard_s5_campaign100' if campaign100 else 'garden_guard_s5_multilane'
    output = ROOT / 'builds' / release_name
    archive = output.with_name(release_name + '_windows.zip')
    assert not output.exists() and not archive.exists(), 'Keep previous published bytes; choose a new release name'
    frozen = {}
    for path in (ROOT / 'builds').glob('*.zip'):
        sidecar = path.with_suffix('.zip.sha256')
        if sidecar.exists():
            digest = sidecar.read_text('ascii').split()[0]
            assert sha(path) == digest, path.name
            frozen[path.name] = digest

    native = ROOT / 'tmp' / ('s5_multilane_native_' + str(time.time_ns()))
    native.mkdir(parents=True)
    env = dict(os.environ)
    for key in ['APPDATA', 'LOCALAPPDATA']:
        folder = native / key.lower()
        folder.mkdir()
        env[key] = str(folder)
    music.require_inputs()
    snapshot = sources(project)
    command = [GODOT, '--headless', '--path', str(project), '--export-release', 'Windows S5', str(native / 'GardenGuard.exe')]
    result = subprocess.run(command, env=env, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=240)
    log = result.stdout + result.stderr
    (native / 'export.log').write_text(log, 'utf8')
    fatal, _ = engine_errors(log)
    assert result.returncode == 0 and not fatal, log[-4000:]
    assert sources(project) == snapshot, 'Source changed during export'
    binaries = runtime_binaries(native, snapshot)
    revision = 'S5-arcade-20261118' if arcade else 'S5-campaign100-20261117' if campaign100 else 'S5-multilane-20261117'
    receipt = {'revision': revision, 'sources': snapshot, 'binaries': binaries}
    output.mkdir(parents=True)
    stage_licenses(output)
    for name in binaries:
        shutil.copy2(native / name, output / name)
    music.check_pack(output / "GardenGuard.pck")
    dump(output / 'export_receipt.json', receipt)

    validation = output / 'validation'
    validation.mkdir()
    for name in suites:
        shutil.copy2(ROOT / 'tmp/checks' / (name + '.json'), validation / (name + '.json'))
    shutil.copy2(ROOT / 'tmp/checks/asset_check.json', validation / 'asset_check.json')
    dump(validation / 'test_sources.json', {
        'source_receipt': snapshot,
        'test_scripts': {name: sha(project / 'tests' / (name + '.gd')) for name in suites},
        'reports': {name: sha(validation / (name + '.json')) for name in suites},
    })
    screenshots = output / 'screenshots'
    screenshots.mkdir()
    shutil.copy2(ROOT / 'tmp/checks/s5_multilane_main.png', screenshots / 'main.png')
    if campaign100:
        for pattern in ['s5_editor_*.png', 's5_flow_*.png', 's5_notice_*.png']:
            for path in (ROOT / 'tmp/checks').glob(pattern):
                shutil.copy2(path, screenshots / path.name)
    if arcade:
        for path in (ROOT / 'tmp/checks').glob('s5_arcade_*.png'):
            shutil.copy2(path, screenshots / path.name)
    for source, target in [
        ('S5-操作说明.md', '操作说明.md'),
        ('S5-流程与百关修订.md' if campaign100 else 'S5-多路防守修订.md', '本次修订.md'),
        ('S5-许可与制作名单.md', '许可与制作名单.md'),
    ]:
        shutil.copy2(ROOT / 'design/garden-guard' / source, output / target)
    if campaign100:
        for name in ['S5-流程审查与100关总表.html', 'S5-地图编辑器操作说明.md', 's5_flow_review.json']:
            shutil.copy2(ROOT / 'design/garden-guard' / name, output / name)
        shutil.copytree(project / 'data/campaign100', output / 'maps')
        assert len(list((output / 'maps').glob('g*.json'))) == 100
        for path in (output / 'maps').glob('*.json'):
            assert sha(path) == sha(project / 'data/campaign100' / path.name)
        shutil.copy2(ROOT / 'tmp/s5_campaign100_python_tests.log', validation / 'python_tests.log')
    if arcade:
        shutil.copy2(ROOT / 'design/garden-guard/S5-小游戏与守卫操作修订.md', output / '小游戏与守卫操作修订.md')
    licenses = output / 'licenses'
    licenses.mkdir(exist_ok=True)
    if arcade:
        shutil.copytree(ROOT / 'research/garden-guard/s5/arcade_sources', licenses / 'arcade_sources')
    for source, target in [
        ('research/shared-assets/fonts/OFL.txt', 'Noto-CJK-OFL.txt'),
        ('research/brown-bunny/SOURCE.md', 'Brown-Bunny-original-registration.md'),
        ('research/garden-guard/s5/art_direction.md', 'S5-character-direction.md'),
        ('tools/policy_garden_guard_s5.json', 'policy_garden_guard_s5.json'),
    ]:
        shutil.copy2(ROOT / source, licenses / target)
    for name in ['catalog_garden_guard_s5.json', 'generated_art_manifest_s5.json', 'audio_manifest_s5.json']:
        shutil.copy2(ROOT / 'research/garden-guard' / name, licenses / name)
    execute([GODOT, '--headless', '--path', str(project), '--script', 'res://tests/engine_licenses.gd', '--', str(licenses / 'Godot-and-third-party.txt')], env, native / 'licenses.log')
    dump(output / 'version.json', {
        'version': '1.4.1-arcade' if arcade else '1.4.0-campaign100' if campaign100 else '1.3.6-multilane', 'content_version': 'GG1.3.0-s5', 'schema': 5,
        'lane_rules': 'simultaneous_v1', 'layout_switching': False,
        'levels': 100 if campaign100 else 12, 'waves': 516 if campaign100 else 57,
        'legacy_levels': 12 if campaign100 else 0, 'route_recipes': 100 if campaign100 else 12, 'lanes': [2, 3, 4] if campaign100 else 2,
        'binaries': binaries,
    })
    checks = independent(output, 'multilane_directory')
    dump(validation / 'standalone_checks.json', checks)
    finalize_release(project, output, native, archive, receipt, frozen, checks, reports, campaign100, arcade)


def finalize_release(project, output, native, archive, receipt, frozen, checks, reports, campaign100, arcade):
    snapshot = receipt['sources']
    binaries = receipt['binaries']
    validation = output / 'validation'
    assert not archive.exists()
    assert sources(project) == snapshot
    assert all(sha(output / name) == digest for name, digest in binaries.items())
    if campaign100:
        from run_s5_startup_checks import run as startup_checks
        startup = startup_checks(output / 'GardenGuard.exe', project)
        assert startup['ok'] and len(startup['cases']) == 15 and len(startup['native_release_cases']) == 10
        assert startup['sources'] == snapshot and startup['executable_sha256'] == binaries['GardenGuard.exe'] and startup['pck_sha256'] == binaries['GardenGuard.pck']
        dump(validation / 'standalone_startup_checks.json', startup)
    assert sources(project) == snapshot, 'Source changed before packaging'
    with zipfile.ZipFile(archive, 'w', zipfile.ZIP_DEFLATED, compresslevel=6) as package:
        for path in sorted(output.rglob('*')):
            if path.is_file():
                package.write(path, path.relative_to(output.parent))
    extracted = native / 'extracted'
    with zipfile.ZipFile(archive) as package:
        assert package.testzip() is None
        for entry in package.infolist():
            assert not entry.filename.startswith('/') and '..' not in entry.filename.split('/')
            assert (extracted / entry.filename).resolve().is_relative_to(extracted.resolve())
        package.extractall(extracted)
    folder = extracted / output.name
    for name, digest in binaries.items():
        assert sha(folder / name) == digest
    runtime = independent(folder, 'multilane_zip')
    assert sources(project) == snapshot, 'Source changed during verification'
    assert all(sha(ROOT / 'builds' / name) == digest for name, digest in frozen.items())
    report = {
        'ok': True, 'revision': receipt['revision'], 'zip_crc': True,
        'zip_sha256': sha(archive), 'binaries': binaries,
        'source_receipt_matches': True, 'extracted_runtime': runtime,
        'standalone_runtime': checks, 'frozen_archives': frozen,
        'frozen_archives_unchanged': True, 'manual_play_performed': False,
        'user_acceptance_claimed': False,
        'assertions': sum(report['assertions'] for report in reports.values()),
    }
    dump(archive.with_suffix('.verification.json'), report)
    validation_name = 's5_arcade_release_checks.json' if arcade else 's5_campaign100_release_checks.json' if campaign100 else 's5_multilane_release_checks.json'
    dump(ROOT / 'design/garden-guard/validation' / validation_name, report)
    archive.with_suffix('.zip.sha256').write_text(report['zip_sha256'] + '  ' + archive.name + '\n', 'ascii')
    print(json.dumps(report, ensure_ascii=False, indent=2))


if __name__ == '__main__':
    main()
