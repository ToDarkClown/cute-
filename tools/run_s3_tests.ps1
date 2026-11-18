param([string]$Godot = 'E:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe')
$ErrorActionPreference = 'Stop'
$s3ProjectRoot = Split-Path -Parent $PSScriptRoot
& python -m unittest discover -s (Join-Path $PSScriptRoot 'tests') -v
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& python (Join-Path $PSScriptRoot 'test_godot_checker.py') --godot $Godot
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& python (Join-Path $PSScriptRoot 'test_godot_checker_s3.py') --godot $Godot
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& python (Join-Path $PSScriptRoot 'run_frozen_s2_tests.py') --godot $Godot
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& python (Join-Path $PSScriptRoot 'run_s3_runtime_tests.py') --godot $Godot
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& powershell -NoProfile -File (Join-Path $PSScriptRoot 'check.ps1') -RequireGame -Godot $Godot
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& python (Join-Path $s3ProjectRoot 'design/garden-guard/validate_plan.py')
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& python -X utf8 (Join-Path $s3ProjectRoot 'design/garden-guard/build_s3_documents.py') --check
exit $LASTEXITCODE
