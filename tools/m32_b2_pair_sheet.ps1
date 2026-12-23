param([string]$Repo=(Split-Path -Parent $PSScriptRoot))
# Pair the real native viewport captures after both B1 and B2 receive the terminal repair.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$r=(Resolve-Path -LiteralPath $Repo).Path
$c=Join-Path $r 'tmp\checks'
$out=Join-Path $c 'M32-B2-feedback'
if(!(Test-Path -LiteralPath $out)){New-Item -ItemType Directory -Path $out|Out-Null}
function takeShot([string]$key,[string]$scene) {
 $prefix=if($scene -eq 'B2'){'m32b2-'}else{'m32-'}
 foreach($dir in @(Get-ChildItem -LiteralPath $c -Directory -Filter ($prefix+$key+'-*')|Sort-Object Name -Descending)){
  $file=Join-Path $dir.FullName 'm32_play.json';$shot=Join-Path $dir.FullName '01-scene.png'
  if(!(Test-Path -LiteralPath $file) -or !(Test-Path -LiteralPath $shot)){continue}
  $j=Get-Content -Raw -Encoding UTF8 -LiteralPath $file|ConvertFrom-Json
  if($j.complete -and !$j.failures.Count -and $j.ready.native -and !$j.ready.stress -and $j.ready.size -eq '(1280, 720)' -and $j.ready.terminal -and $j.ready.scenery -eq $scene){
   return @{source=$shot;record=$file;free=$j.ready.initial_free;count=$j.ready.structures}
  }
 }
 throw "Missing comparable native pair: $key/$scene"
}
foreach($first in @(1,7)){
 $bmp=New-Object Drawing.Bitmap 1536,751;$g=[Drawing.Graphics]::FromImage($bmp);$font=New-Object Drawing.Font('Microsoft YaHei',20,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
 $brush=New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(63,58,45))
 try{
  $g.Clear([Drawing.Color]::FromArgb(250,246,233));$g.InterpolationMode='HighQualityBicubic';$g.TextRenderingHint='AntiAliasGridFit'
  $src=@()
  for($i=0;$i -lt 6;$i++){
   $sample='P{0:d2}' -f ($first+$i)
   $x=14+($i%2)*768;$y=8+[Math]::Floor($i/2)*248
   foreach($sc in @('B1','B2')){
    $s=takeShot $sample $sc
    $x2=$x + $(if ($sc -eq 'B2'){373}else{0});$y2=$y
    $g.DrawString(("$sample  $sc  ·  可用 "+$s.free+" 格"),$font,$brush,[single]$x2,[single]$y2)
    $im=[Drawing.Image]::FromFile($s.source)
    try{
      $g.DrawImage($im,(New-Object Drawing.Rectangle ($x2),($y2+27),364,205),(New-Object Drawing.Rectangle 12,90,960,540),[Drawing.GraphicsUnit]::Pixel)
    }finally{$im.Dispose()}
    $src+=@{sample=$sample;scene=$sc;source=$s.source;free=$s.free}
   }
  }
  $name='P{0:d2}-P{1:d2}-B1-B2' -f $first,($first+5)
  $bmp.Save((Join-Path $out ($name+'.jpg')),[Drawing.Imaging.ImageFormat]::Jpeg)
  $src|ConvertTo-Json -Depth 3|Set-Content -Encoding utf8 -LiteralPath (Join-Path $out ($name+'.json'))
 }finally{$brush.Dispose();$font.Dispose();$g.Dispose();$bmp.Dispose()}
}
