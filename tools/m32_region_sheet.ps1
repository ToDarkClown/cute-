param([string]$Repo=(Split-Path -Parent $PSScriptRoot))
# Read only genuine 1280x720 game viewport exports; no synthetic artwork and no
# hidden game launch. The sidecar identifies every run and original screenshot.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$repoRoot=(Resolve-Path -LiteralPath $Repo).Path
$checks=Join-Path $repoRoot 'tmp\checks'
$outDir=Join-Path $checks 'M32-region-evidence'
if(-not(Test-Path -LiteralPath $outDir)){New-Item -ItemType Directory -Path $outDir | Out-Null}
$zones=@(
 @('春芽萝卜田','P02','P10'),@('盛夏溪谷','P03','P06'),@('金秋丰收镇','P01','P11'),
 @('萤火幽林','P05','P12'),@('冬雪山谷','P07','P04'),@('远古萝卜之森','P08','P09')
)
function makeSheet([bool]$dense,[string]$name){
 $bmp=New-Object Drawing.Bitmap 1756,798
 $graphics=[Drawing.Graphics]::FromImage($bmp)
 $font=New-Object Drawing.Font('Microsoft YaHei',21,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
 $sm=New-Object Drawing.Font('Microsoft YaHei',16,[Drawing.FontStyle]::Regular,[Drawing.GraphicsUnit]::Pixel)
 $brush=New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(61,71,58))
 try {
  $graphics.Clear([Drawing.Color]::FromArgb(247,243,229));$graphics.TextRenderingHint='AntiAliasGridFit';$graphics.InterpolationMode='HighQualityBicubic'
  $heading=if($dense){'六区实景  /  人工富粮满阵，不是自然经济'}else{'六区实景  /  正常经济开局'}
  $graphics.DrawString($heading,$font,$brush,16,10)
  $sources=@()
  for($i=0;$i -lt $zones.Length;$i++){
   $set=$zones[$i];$chosen=$null
   $shot=if($dense){'03-artificial-full.png'}else{'01-scene.png'}
   foreach($sample in $set[1..2]){
    $candidates=@(Get-ChildItem -Path $checks -Directory -Filter ("m32-"+$sample+"-*") | Sort-Object LastWriteTime -Descending)
    foreach($c in $candidates){
     $r=Join-Path $c.FullName 'm32_play.json';$src=Join-Path $c.FullName $shot
     if(-not(Test-Path -LiteralPath $r) -or -not(Test-Path -LiteralPath $src)){continue}
     try {$d=Get-Content -Raw -Encoding UTF8 -LiteralPath $r | ConvertFrom-Json} catch {continue}
     if($d.complete -and $d.ready.native -and ($d.failures.Count -eq 0) -and ($d.ready.size -eq '(1280, 720)') -and ([bool]$d.ready.stress -eq $dense)){
      $chosen=@{sample=$sample;source=$src;run=$c.Name};break
     }
    }
    if($null -ne $chosen){break}
   }
   if($null -eq $chosen){Write-Output ("尚无已完成的 "+$name+" / "+$set[0]);return}
   $left=16+($i%3)*579;$top=50+[int][Math]::Floor($i/3)*369
   $graphics.DrawString(($chosen.sample+" · "+$set[0]),$sm,$brush,$left,$top)
   $panel=New-Object Drawing.Rectangle $left,($top+27),565,318
   $view=New-Object Drawing.Rectangle 12,90,960,540
   $im=[Drawing.Image]::FromFile($chosen.source)
   try{$graphics.DrawImage($im,$panel,$view,[Drawing.GraphicsUnit]::Pixel)}finally{$im.Dispose()}
   $sources+=@{sample=$chosen.sample;source=($chosen.run+'/'+$shot);crop='board only, 960x540'}
  }
  $bmp.Save((Join-Path $outDir ($name+'.jpg')),[Drawing.Imaging.ImageFormat]::Jpeg)
  $sources|ConvertTo-Json -Depth 4|Set-Content -Encoding utf8 -LiteralPath (Join-Path $outDir ($name+'.sources.json'))
  Write-Output (Join-Path $outDir ($name+'.jpg'))
 }finally{$brush.Dispose();$font.Dispose();$sm.Dispose();$graphics.Dispose();$bmp.Dispose()}
}
makeSheet $false 'six-regions-natural'
makeSheet $true 'six-regions-artificial'
