param([string]$Repo=(Split-Path -Parent $PSScriptRoot))
# Assemble real native screenshots. Cropping and labels only; no AI/redraw, no Godot.
$ErrorActionPreference='Stop';Add-Type -AssemblyName System.Drawing
$root=(Resolve-Path -LiteralPath $Repo).Path
$checks=Join-Path $root 'tmp\checks'
$outDir=Join-Path $checks 'M32B2-visual-evidence'
[void][IO.Directory]::CreateDirectory($outDir)
$font=New-Object Drawing.Font('Microsoft YaHei',21,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
$small=New-Object Drawing.Font('Microsoft YaHei',16,[Drawing.FontStyle]::Regular,[Drawing.GraphicsUnit]::Pixel)
$ink=New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(52,71,54))
function shot([string]$id,[bool]$new,[bool]$legacyHome=$false,[string]$ribbon='any'){
 $prefix=if($new){'m32b2'}else{'m32'}
 $set=Get-ChildItem -LiteralPath $checks -Directory -Filter ($prefix+'-'+$id+'-*')|Sort-Object Name -Descending
 foreach($d in $set){
  $report=Join-Path $d.FullName 'm32_play.json';$file=Join-Path $d.FullName '01-scene.png'
  if(!(Test-Path -LiteralPath $report) -or !(Test-Path -LiteralPath $file)){continue}
  $j=Get-Content -Raw -Encoding UTF8 -LiteralPath $report|ConvertFrom-Json
  if(!$j.complete -or !$j.ready.native -or $j.ready.stress -or $j.failures.Count){continue}
  $hasCap=[bool]$j.ready.terminal.cap_mesh
  if(($ribbon -eq 'exact' -and !$hasCap) -or ($ribbon -eq 'legacy' -and $hasCap)){continue}
  if(!$new -and $legacyHome -and $j.ready.terminal.scenery){continue}
  if(!$new -and !$legacyHome -and $j.ready.terminal.scenery -ne 'B1'){continue}
  if($new -and ($j.ready.terminal.scenery -ne 'B2' -or $j.ready.atmosphere.underpainting_shadows -le 0)){continue}
  return @{src=$file;folder=$d.Name;data=$j}
 }
 throw ('No verified original window: '+$prefix+'-'+$id)
}
function metrics($bmp){
 $g=[Drawing.Graphics]::FromImage($bmp);$g.Clear([Drawing.Color]::FromArgb(249,245,232))
 $g.TextRenderingHint='AntiAliasGridFit';$g.InterpolationMode='HighQualityBicubic'
 return $g
}
function pane($g,$x,$y,$w,$h,$src,$boardCrop){
 $im=[Drawing.Image]::FromFile($src)
 try {
  $ratio=$im.Width/1280.0
  $source=New-Object Drawing.RectangleF ([float]($ratio*$boardCrop[0])),([float]($ratio*$boardCrop[1])),([float]($ratio*$boardCrop[2])),([float]($ratio*$boardCrop[3]))
  $dst=New-Object Drawing.RectangleF ([float]$x),([float]$y),([float]$w),([float]$h)
  $g.DrawImage($im,$dst,$source,[Drawing.GraphicsUnit]::Pixel)
 }finally{$im.Dispose()}
}
function numeric($s){return @([regex]::Matches([string]$s,'-?\d+(?:\.\d+)?')|ForEach-Object{[double]::Parse($_.Value,[Globalization.CultureInfo]::InvariantCulture)})}
function save($bmp,$key,$sources){
 $file=Join-Path $outDir ($key+'.jpg');$bmp.Save($file,[Drawing.Imaging.ImageFormat]::Jpeg)
 $tw=[Math]::Min($bmp.Width,1040);$th=[int]($bmp.Height*$tw/[double]$bmp.Width)
 $tb=New-Object Drawing.Bitmap $tw,$th;$tg=[Drawing.Graphics]::FromImage($tb)
 try{$tg.InterpolationMode='HighQualityBicubic';$tg.DrawImage($bmp,0,0,$tw,$th);$tb.Save((Join-Path $outDir ($key+'-review.jpg')),[Drawing.Imaging.ImageFormat]::Jpeg)}finally{$tg.Dispose();$tb.Dispose()}
 $sources|ConvertTo-Json -Depth 4|Set-Content -Encoding UTF8 -LiteralPath (Join-Path $outDir ($key+'.sources.json'))
 Write-Output $file
}
function pairSheet($rows,$key,$title,[int]$columns){
 $actualRows=[int][Math]::Ceiling($rows.Count/[double]$columns)
 $pw=490;$ph=276;$cw=1012;$rh=321
 $bmp=New-Object Drawing.Bitmap ($cw*$columns+20),($rh*$actualRows+76)
 $g=metrics $bmp;$sources=@()
 try{
  $g.DrawString($title,$font,$ink,15,10)
  $legend=if($key -eq 'homes-before-after'){'左为改前旧实机，右为改后新实机；同一关卡的准备阶段，不是逐帧配准。'}else{'同路同初始局的 B1 与 B2；仅裁去地图外 HUD，保留真实场内标牌。'}
  $g.DrawString($legend,$small,$ink,17,40)
  for($i=0;$i -lt $rows.Count;$i++){
   $entry=$rows[$i];$x=15+($i%$columns)*$cw;$y=68+[int][Math]::Floor($i/[double]$columns)*$rh
   $r=shot $entry[0] $true
   if($key -eq 'homes-before-after'){$l=shot $entry[0] $false $true}
   else{
    $ribbon=if($r.data.ready.terminal.cap_mesh){'exact'}else{'legacy'}
    $l=shot $entry[0] $false $false $ribbon
   }
   $g.DrawString(($entry[0]+' '+$entry[1]+'  |  B1'),$small,$ink,$x,$y)
   $g.DrawString(($entry[0]+' '+$entry[1]+'  |  B2'),$small,$ink,($x+$pw+10),$y)
   pane $g $x ($y+24) $pw $ph $l.src @(12,90,960,540)
   pane $g ($x+$pw+10) ($y+24) $pw $ph $r.src @(12,90,960,540)
   $sources+=@{sample=$entry[0];before=($l.folder+'/01-scene.png');after=($r.folder+'/01-scene.png');crop='normalized from 1280x720: 12,90,960,540'}
  }
  save $bmp $key $sources
 }finally{$g.Dispose();$bmp.Dispose()}
}
try{
 $six=@(@('P02','春芽 · 梨园'),@('P03','盛夏 · 柳湾'),@('P01','金秋 · 归仓'),@('P05','萤火 · 双卷'),@('P07','冬雪 · 兔耳'),@('P09','古森 · 三围'))
 pairSheet $six 'B1-B2-six-real-scenes' '六区同路线实景  /  B1 与 B2' 2
 $three=@(@('P02','中央梨仓'),@('P10','上下双筐'),@('P11','护送车与仓库'))
 pairSheet $three 'homes-before-after' '仓库与粮筐  /  旧梯子、旧血条位置与修订后的实景' 1
 $targets=@(@('P02',0,'中央梨仓'),@('P10',0,'上方粮筐'),@('P10',1,'下方粮筐'),@('P11',0,'护送终点（不替代菜车血条）'))
 $bmp=New-Object Drawing.Bitmap 958,584;$g=metrics $bmp;$sources=@()
 try{
  $g.DrawString('四个目标近看  /  原生截屏局部放大',$font,$ink,15,9)
  for($i=0;$i -lt $targets.Count;$i++){
   $t=$targets[$i];$r=shot $t[0] $true;$m=$r.data.ready.terminal.targets[$t[1]]
   $n=numeric $m.body;$bar=numeric $m.bar
   $lx=[Math]::Max(12,[Math]::Min(12+960-232,12+$bar[0]-116))
   $mid=(($bar[1]-18)+($n[1]+$n[3]))/2
   $ly=[Math]::Max(76,[Math]::Min(90+540-120,90+$mid-60))
   $x=16+($i%2)*474;$y=50+[int][Math]::Floor($i/2)*264
   $g.DrawString(($t[0]+' · '+$t[2]),$small,$ink,$x,$y)
   pane $g $x ($y+24) 449 232 $r.src @($lx,$ly,232,120)
   $sources+=@{sample=$t[0];target=$t[1];source=($r.folder+'/01-scene.png');crop=@($lx,$ly,232,120)}
  }
  save $bmp 'home-roof-closeups' $sources
 }finally{$g.Dispose();$bmp.Dispose()}
}finally{$small.Dispose();$font.Dispose();$ink.Dispose()}
