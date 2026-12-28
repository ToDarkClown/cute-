param([Parameter(Mandatory=$true)][string]$Run)
# Assemble from actual, completed native windows, never from the reference HTML or atlas.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$root=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$checkdir=(Resolve-Path (Join-Path $root 'tmp/checks')).Path
$runDir=(Resolve-Path -LiteralPath $Run).Path
if (-not $runDir.StartsWith($checkdir+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){throw 'Not a project native test receipt'}
$r=Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $runDir 'm67_play.json')|ConvertFrom-Json
$l=$r.ready.m12_corgi_live
if(-not $r.complete -or $r.failures.Count -gt 0 -or $l.shots.Count -ne 6){throw 'An incomplete or failed six-frame run is not publishable'}
$output=Join-Path $root 'design/garden-guard/m12/evidence/corgi/native-receipts'
$null=New-Item -ItemType Directory -Path $output -Force
$canvas=New-Object Drawing.Bitmap(688,666)
$g=[Drawing.Graphics]::FromImage($canvas)
$g.Clear([Drawing.ColorTranslator]::FromHtml('#f7efda'))
$brush=New-Object Drawing.SolidBrush([Drawing.ColorTranslator]::FromHtml('#493324'))
$font=New-Object Drawing.Font('Microsoft YaHei UI',16)
$small=New-Object Drawing.Font('Microsoft YaHei UI',10)
$g.DrawString('G143  菜叶柯基 · 同一局正常粮战斗', $font,$brush,14,6)
$g.DrawString('真实窗口连续推进；每一格只裁切、等比放大，未补画动作。', $small,$brush,15,40)
$g.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode=[Drawing.Drawing2D.PixelOffsetMode]::Half
for($row=0;$row -lt 3;$row++){
 $rate=$row+1
 for($col=0;$col -lt 2;$col++){
  $move=@('bite','paw')[$col]
  $shot=@($l.shots|Where-Object {$_.file -like "*-$($rate)x-$move-t*.png"})[0]
  if(-not $shot){throw "Missing actual $rate $move"}
  $source=Join-Path $runDir $shot.file
  $im=[Drawing.Image]::FromFile($source)
  try {
   if($im.Width -ne 1280 -or $im.Height -ne 720){throw 'Native G143 crop must be rechecked for this canvas'}
   $dx=14+$col*338;$dy=75+$row*197
   $label=if($move -eq 'bite'){'扑咬'}else{'拍爪'}
   $g.DrawString(("{0}×  {1}    t{2} · f{3}" -f $rate,$label,$shot.tick,$shot.sprite_frame),$small,$brush,$dx,$dy)
   $g.DrawImage($im,[Drawing.Rectangle]::new($dx,$dy+25,308,160),[Drawing.Rectangle]::new(86,166,154,80),[Drawing.GraphicsUnit]::Pixel)
  }finally{$im.Dispose()}
  Copy-Item -LiteralPath $source -Destination (Join-Path $output $shot.file)
 }
}
foreach($fn in @('m67_play.json','m67_play.engine.log')){Copy-Item -LiteralPath (Join-Path $runDir $fn) -Destination (Join-Path $output ('G143-live-'+$fn))}
$canvas.Save((Join-Path $output 'M12-F1-live-1x-2x-3x.png'),[Drawing.Imaging.ImageFormat]::Png)
$small.Dispose();$font.Dispose();$brush.Dispose();$g.Dispose();$canvas.Dispose()
Write-Output ($l.runs|ForEach-Object { "rate=$($_.rate) casts=$($_.casts.Count) contacts=$($_.hits.Count)" })