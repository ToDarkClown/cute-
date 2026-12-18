# Combine the original pinball art without any resampling. Destination cells:
# 4 states across x 3 families down; the narrow tool cell has 8px right padding.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$project = Split-Path $PSScriptRoot -Parent
$source = Join-Path $project 'design/cute-ui-design-kit/07-art/pinball/png/@2x'
$dest = Join-Path $project 'game/assets/garden_guard/ui/cute_kit/scene/pinball/pin_footer_keys_hd.png'
$families = @('ivory', 'gold', 'tool')
$states = @('normal', 'hover', 'pressed', 'disabled')
$sheet = [Drawing.Bitmap]::new(352, 180, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
try {
    # Copy straight-alpha RGBA samples, not DrawImageUnscaled: GDI+ can
    # premultiply soft ink edges and silently change their RGB values.
    for ($row=0; $row -lt 3; $row++) {
        for ($col=0; $col -lt 4; $col++) {
            $name = "pin_key_$($families[$row])_$($states[$col]).png"
            $im = [Drawing.Bitmap]::FromFile((Join-Path $source $name))
            try {
                if ($im.Height -ne 60 -or $im.Width -ne @(88,88,80)[$row]) {
                    throw "Unexpected source dimensions: $name"
                }
                for ($y=0; $y -lt $im.Height; $y++) {
                    for ($x=0; $x -lt $im.Width; $x++) {
                        $sheet.SetPixel(88*$col+$x,60*$row+$y,$im.GetPixel($x,$y))
                    }
                }
            } finally { $im.Dispose() }
        }
    }
    $sheet.Save($dest, [Drawing.Imaging.ImageFormat]::Png)
} finally { $sheet.Dispose() }
