param(
    [switch]$RequireGame,
    [ValidateSet('garden_guard','legacy')][string]$Profile = 'garden_guard',
    [ValidateSet('S1','S2','S3','S4','S5')][string]$Stage = 'S5',
    [string]$Godot = $env:GODOT_BIN,
    [string]$Python = $env:PYTHON_BIN,
    [string]$Report = (Join-Path (Split-Path -Parent $PSScriptRoot) 'tmp\checks\asset_check.json')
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
    '--report', $Report, '--profile', $Profile, '--stage', $Stage)
if ($RequireGame) { $checkerArgs += '--require-game' }
if ($Godot) { $checkerArgs += @('--godot', $Godot) }
& $Python @checkerArgs
$assetCheckExitCode = $LASTEXITCODE
if ($assetCheckExitCode -ne 0) { exit $assetCheckExitCode }
$licenseReportPath = Join-Path (Split-Path -Parent $Report) 'license_check.json'
& $Python '-X' 'utf8' (Join-Path $PSScriptRoot 'check_licenses.py') '--allow-blocked' '--report' $licenseReportPath
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
if ($Profile -eq 'garden_guard' -and $Stage -eq 'S5') {
    $balanceReportPath = Join-Path (Split-Path -Parent $Report) 's5_balance_data.json'
    & $Python '-X' 'utf8' (Join-Path $PSScriptRoot 'check_s5_balance.py') '--report' $balanceReportPath
    exit $LASTEXITCODE
}
exit 0

