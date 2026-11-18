param([string]$Godot = 'E:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe')
$ErrorActionPreference = 'Stop'
$projectRootPath = Split-Path -Parent $PSScriptRoot
$runtimePath = Join-Path $projectRootPath 'tmp/runtime'
New-Item -ItemType Directory -Force -Path "$runtimePath/appdata", "$runtimePath/local" | Out-Null
$env:APPDATA = "$runtimePath/appdata"
$env:LOCALAPPDATA = "$runtimePath/local"
$env:PYTHONIOENCODING = 'utf-8'
if ((Get-Content -Raw -LiteralPath (Join-Path $projectRootPath 'game/data/content.json') | ConvertFrom-Json).status -eq 'implemented_s2') {
    & python (Join-Path $PSScriptRoot 'test_godot_checker.py') --godot $Godot
    exit $LASTEXITCODE
}
& python -m unittest discover -s (Join-Path $PSScriptRoot 'tests') -v
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& python (Join-Path $PSScriptRoot 'test_godot_checker.py') --godot $Godot
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& $Godot --headless --path (Join-Path $projectRootPath 'game') --script res://tests/model_test.gd --quit-after 500 -- (Join-Path $projectRootPath 'tmp/checks/model_tests.json')
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& $Godot --path (Join-Path $projectRootPath 'game') --script res://tests/app_test.gd --quit-after 500 -- --preview --report (Join-Path $projectRootPath 'tmp/checks/app_tests.json')
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& powershell -NoProfile -File (Join-Path $PSScriptRoot 'check.ps1') -RequireGame -Godot $Godot
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& python (Join-Path $projectRootPath 'design/garden-guard/validate_plan.py')
exit $LASTEXITCODE
