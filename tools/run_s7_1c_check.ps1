param(
    [Parameter(Mandatory)][string]$Test,
    [string]$Evidence = 'tmp/s7-1c-checks',
    [string]$Project,
    [string]$Godot = $env:GODOT_BIN,
    [string[]]$Extra = @(),
    [int]$TimeoutSeconds = 100,
    [switch]$Visible,
    [switch]$EngineVerbose
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if (-not $Project) { $Project = Join-Path $root 'game' }
if (-not $Godot) { $Godot = 'D:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe' }
if ($Visible -and (Get-Process '*Godot*' -ErrorAction SilentlyContinue | Where-Object MainWindowHandle -NE 0)) {
    throw '已有可见 Godot 窗口，跳过本项可见测试。'
}
$runtime = Join-Path $root ('tmp/s7-1c-' + [guid]::NewGuid().ToString('N'))
$reportDir = [IO.Path]::GetFullPath((Join-Path $root $Evidence))
$null = New-Item -ItemType Directory -Force $runtime, $reportDir
$start = [Diagnostics.ProcessStartInfo]::new($Godot)
$start.UseShellExecute = $false
$start.CreateNoWindow = -not $Visible
$start.RedirectStandardOutput = $true
$start.RedirectStandardError = $true
foreach ($key in @('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP')) {
    $start.Environment[$key] = (New-Item -ItemType Directory (Join-Path $runtime $key)).FullName
}
$reportPath = Join-Path $reportDir ($Test + '.json')
if (Test-Path -LiteralPath $reportPath) { Remove-Item -LiteralPath $reportPath }
$arguments = @('--path', (Resolve-Path $Project).Path, '--accessibility', 'disabled')
if (-not $Visible) { $arguments += '--headless' }
if ($EngineVerbose) { $arguments += '--verbose' }
$arguments += @('--script', "res://tests/$Test.gd", '--', $reportPath, '--test-user') + $Extra
foreach ($arg in $arguments) { $start.ArgumentList.Add($arg) }
$process = [Diagnostics.Process]::Start($start)
$stdout = $process.StandardOutput.ReadToEndAsync()
$stderr = $process.StandardError.ReadToEndAsync()
$exited = $process.WaitForExit(1000 * $TimeoutSeconds)
if (-not $exited) { $process.Kill($true); $process.WaitForExit() }
$log = $stdout.GetAwaiter().GetResult() + $stderr.GetAwaiter().GetResult()
$log | Set-Content -Encoding utf8 (Join-Path $reportDir ($Test + '.engine.log'))
$log
if (-not $exited) { throw "$Test timed out. Godot exited and its final log was retained." }
if ($process.ExitCode -ne 0 -or $log -match 'SCRIPT ERROR|Parse Error|Failed to load script' -or -not (Test-Path -LiteralPath $reportPath)) {
    throw "$Test failed. Godot exited with code $($process.ExitCode)."
}
