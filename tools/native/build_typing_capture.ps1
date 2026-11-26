param(
    [Parameter(Mandatory)][string]$Godot,
    [Parameter(Mandatory)][string]$Zig
)

$ErrorActionPreference = 'Stop'
$engine = (Resolve-Path -LiteralPath $Godot).Path
$compiler = (Resolve-Path -LiteralPath $Zig).Path
$workspace = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$staging = Join-Path $workspace 'tmp/native-typing'
New-Item -ItemType Directory -Force $staging | Out-Null

Push-Location $staging
try {
    & $engine --headless --dump-gdextension-interface --quit
    if ($LASTEXITCODE -ne 0) { throw "Godot interface generation failed ($LASTEXITCODE)" }
    $source = Join-Path $PSScriptRoot 'typing_capture.c'
    & $compiler cc -target x86_64-windows-gnu -O2 -Wall -Wextra -Wno-cast-function-type-mismatch -shared -s -I . $source -o typing_capture.dll -luser32
    if ($LASTEXITCODE -ne 0) { throw "Typing DLL compilation failed ($LASTEXITCODE)" }
    $destination = Join-Path $workspace 'game/native/windows/typing_capture.dll'
    Copy-Item -LiteralPath 'typing_capture.dll' -Destination $destination -Force
} finally {
    Pop-Location
}
