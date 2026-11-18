param(
    [switch]$RequireGame,
    [ValidateSet('garden_guard','legacy')][string]$Profile = 'garden_guard',
    [ValidateSet('S1','S2','S3','S4','S5')][string]$Stage = 'S5',
    [string]$Godot = $env:GODOT_BIN,
    [string]$Python = $env:PYTHON_BIN
)
$ErrorActionPreference = 'Stop'
$projectRootPath = Split-Path -Parent $PSScriptRoot
if (-not $Python) {
    $bundledPythonPath = Join-Path $env:USERPROFILE '.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe'
    if (Test-Path -LiteralPath $bundledPythonPath) {
        $Python = $bundledPythonPath
    } else {
        $pythonCommand = Get-Command python -ErrorAction SilentlyContinue
        if (-not $pythonCommand) { throw 'Python 3.10+ is required. Pass -Python <path>. No extra Python packages are required.' }
        $Python = $pythonCommand.Source
    }
}
$checkerArgs = @('-X', 'utf8', (Join-Path $PSScriptRoot 'check_assets.py'), '--workspace', $projectRootPath,
    '--report', (Join-Path $projectRootPath 'tmp\checks\asset_check.json'), '--profile', $Profile, '--stage', $Stage)
if ($RequireGame) { $checkerArgs += '--require-game' }
if ($Godot) { $checkerArgs += @('--godot', $Godot) }
& $Python @checkerArgs
exit $LASTEXITCODE

