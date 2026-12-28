param([Parameter(Mandatory=$true)][string]$Run)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$root=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$ck=(Resolve-Path (Join-Path $root 'tmp/checks')).Path
$src=(Resolve-Path -LiteralPath $Run).Path
if (-not $src.StartsWith($ck+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){throw 'Not a native test receipt'}
$r=Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $src 'm67_play.json')|ConvertFrom-Json
if(-not $r.complete -or $r.failures.Count -gt 0 -or -not $r.steps[-1].cross_mode){throw 'Cannot publish this run as passed'}
$o=Join-Path $root 'design/garden-guard/m12/evidence/corgi/native-receipts'
$null=New-Item -ItemType Directory -Path $o -Force
$dest=New-Object Drawing.Bitmap(956,464)
$g=[Drawing.Graphics]::FromImage($dest)
$g.Clear([Drawing.ColorTranslator]::FromHtml('#f7efda'))
$b=New-Object Drawing.SolidBrush([Drawing.ColorTranslator]::FromHtml('#493324'))
$f=New-Object Drawing.Font('Microsoft YaHei UI',16)
$small=New-Object Drawing.Font('Microsoft YaHei UI',11)
$g.DrawString('菜叶柯基 · 真实商城、小院、桌宠', $f,$b,14,7)
$g.DrawString('同一隔离进程的实际窗口；试穿不购买，不装备到个人记录。', $small,$b,15,42)
$g.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.PixelOffsetMode=[Drawing.Drawing2D.PixelOffsetMode]::Half
$items=@(@('shop','商城：巡田装 + 小睡帽', 23,80,310,375),@('garden','小院：站在岛上',595,255,330,260),@('pet','桌宠：默认叶披风',67,115,290,248))
for ($i=0;$i -lt $items.Count;$i++){
 $v=$items[$i];$srcFile=Join-Path $src ("M12-F1-cross-"+$v[0]+".png")
 $im=[Drawing.Image]::FromFile($srcFile)
 try{
  $x=14+$i*312
  $g.DrawString($v[1],$small,$b,$x,72)
  $zoom=[Math]::Min(298.0/[double]$v[4],335.0/[double]$v[5])
  $w=[int]($v[4]*$zoom);$h=[int]($v[5]*$zoom)
  $dstR=[Drawing.Rectangle]::new([int]($x+(298-$w)/2),[int](105+(335-$h)/2),$w,$h)
  $g.DrawImage($im,$dstR,[Drawing.Rectangle]::new($v[2],$v[3],$v[4],$v[5]),[Drawing.GraphicsUnit]::Pixel)
 }finally{$im.Dispose()}
}
Get-ChildItem -LiteralPath $src -File -Filter 'M12-F1-*.png'|ForEach-Object{Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $o $_.Name)}
foreach($n in @('m67_play.json','m67_play.engine.log')){Copy-Item -LiteralPath (Join-Path $src $n) -Destination (Join-Path $o ('G143-cross-'+$n))}
$dest.Save((Join-Path $o 'M12-F1-cross-mode.png'),[Drawing.Imaging.ImageFormat]::Png)
$small.Dispose();$f.Dispose();$b.Dispose();$g.Dispose();$dest.Dispose()
Write-Output "Native screenshot contact + archive: $src"