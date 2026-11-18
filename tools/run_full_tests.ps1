param([string]$Godot = 'E:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe')
$ErrorActionPreference = 'Stop'
$projectRootPath = Split-Path -Parent $PSScriptRoot
$runtimePath = Join-Path $projectRootPath 'tmp/full_tests_runtime'
New-Item -ItemType Directory -Force -Path "$runtimePath/appdata", "$runtimePath/local", "$projectRootPath/tmp/checks" | Out-Null
$env:APPDATA = "$runtimePath/appdata"
$env:LOCALAPPDATA = "$runtimePath/local"
$env:PYTHONIOENCODING = 'utf-8'
& python -m unittest discover -s (Join-Path $PSScriptRoot 'tests') -v
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& python (Join-Path $PSScriptRoot 'test_godot_checker.py') --godot $Godot
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& python (Join-Path $PSScriptRoot 'run_full_runtime_tests.py') --godot $Godot
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& powershell -NoProfile -File (Join-Path $PSScriptRoot 'check.ps1') -RequireGame -Stage S2 -Godot $Godot
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& python (Join-Path $projectRootPath 'design/garden-guard/validate_plan.py')
exit $LASTEXITCODE
