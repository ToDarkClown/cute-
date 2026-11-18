param([string]$Godot = 'E:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe')
$ErrorActionPreference='Stop'
python -X utf8 design/garden-guard/validate_plan.py
if ($LASTEXITCODE) {throw 'Plan validation failed'}
python -m unittest discover -s tools/tests -v
if ($LASTEXITCODE) {throw 'Python checker tests failed'}
python -X utf8 tools/test_godot_checker.py --godot $Godot
if ($LASTEXITCODE) {throw 'Legacy engine faults failed'}
python -X utf8 tools/test_godot_checker_s4.py
if ($LASTEXITCODE) {throw 'S4 engine faults failed'}
python -X utf8 tools/run_frozen_s3_tests.py
if ($LASTEXITCODE) {throw 'Frozen S3 failed'}
python -X utf8 tools/run_frozen_s2_tests.py --godot $Godot
if ($LASTEXITCODE) {throw 'Frozen S2 failed'}
foreach ($suite in @('s4_model_test','s4_campaign_test','s4_legacy_save_test','s4_app_test','s4_bugfix_test')) {
    if ($suite -in @('s4_app_test','s4_bugfix_test')) {python -X utf8 tools/run_s4_runtime.py $suite --visible}
    else {python -X utf8 tools/run_s4_runtime.py $suite --timeout 600}
    if ($LASTEXITCODE) {throw "$suite failed"}
}
powershell -NoProfile -File tools/check.ps1 -RequireGame -Godot $Godot
if ($LASTEXITCODE) {throw 'Strict S4 asset and startup checks failed'}
