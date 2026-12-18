param([Parameter(Mandatory = $true)][string]$Report)
# Measures actual ball color in the real rendered socket, not barrel or aim-guide color.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$path = (Resolve-Path -LiteralPath $Report).Path
$meta = (Get-Content -Raw -Encoding utf8 -LiteralPath $path | ConvertFrom-Json).images
$folder = Join-Path (Split-Path -Parent $path) 'native'
foreach ($pose in 'left','center','right') {
    $entry = $meta.($pose + '_0')
    $cx = [int]$entry.center[0]; $cy = [int]$entry.center[1]
    $s = [double]$entry.scale[0] * [double]$entry.scale[1]
    $r = [int][Math]::Ceiling(16 * $s)
    $pics = @()
    try {
        foreach ($i in 0..5) {
            $pics += ,([Drawing.Bitmap]::new((Join-Path $folder ("${pose}_$i.png"))))
        }
        $found = 0
        for ($y=$cy-$r; $y -le $cy+$r; $y++) {
            for ($x=$cx-$r; $x -le $cx+$r; $x++) {
                $r0=$g0=$b0=255; $r1=$g1=$b1=0
                foreach ($pic in $pics) {
                    $c = $pic.GetPixel($x,$y)
                    $r0=[Math]::Min($r0,[int]$c.R); $r1=[Math]::Max($r1,[int]$c.R)
                    $g0=[Math]::Min($g0,[int]$c.G); $g1=[Math]::Max($g1,[int]$c.G)
                    $b0=[Math]::Min($b0,[int]$c.B); $b1=[Math]::Max($b1,[int]$c.B)
                }
                if ($r1-$r0 -ge 35 -or $g1-$g0 -ge 35 -or $b1-$b0 -ge 35) { $found++ }
            }
        }
        $logical = $found / ($s*$s)
        Write-Output ('{0}: responsive pixels {1} ({2:N1} at logical scale)' -f $pose,$found,$logical)
        # Old occluded ball: 286-306 logical pixels; full face: 588.4 at 1.5x.
        if ($logical -lt 460) { throw "$pose loaded ball is missing or occluded" }
    } finally { foreach ($pic in $pics) { $pic.Dispose() } }
}
