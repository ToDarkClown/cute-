param([string]$Gallery = 'tmp/checks/M3-first-batch-evidence')
# Reproducible excerpts of the running game viewport. No desktop captures or drawn stand-ins.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$root=Split-Path -Parent $PSScriptRoot
$d=(Resolve-Path (Join-Path $root $Gallery)).Path
$checks=(Resolve-Path (Join-Path $root 'tmp/checks')).Path+[IO.Path]::DirectorySeparatorChar
if (-not $d.StartsWith($checks,[StringComparison]::OrdinalIgnoreCase)){throw 'Output must be an existing folder in tmp/checks'}
$index=Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $d 'sources.json')|ConvertFrom-Json
$bg=[Drawing.ColorTranslator]::FromHtml('#f5efdf')
$ink=[Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml('#3d4638'))
$sub=[Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml('#625746'))
$accent=[Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml('#4b6c51'))
$white=[Drawing.SolidBrush]::new([Drawing.Color]::White)
$font=[Drawing.Font]::new('Microsoft YaHei',19,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
$small=[Drawing.Font]::new('Microsoft YaHei',17,[Drawing.FontStyle]::Regular,[Drawing.GraphicsUnit]::Pixel)
$big=[Drawing.Font]::new('Microsoft YaHei',34,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
function writeSheet($name,$title,$caption,$cards){
 $sheet=[Drawing.Bitmap]::new(2060,1002);$gr=[Drawing.Graphics]::FromImage($sheet)
 $gr.Clear($bg);$gr.TextRenderingHint='AntiAliasGridFit';$gr.InterpolationMode='HighQualityBicubic'
 $gr.DrawString($title,$big,$ink,24,12);$gr.DrawString($caption,$small,$sub,26,62)
 foreach($i in 0..($cards.Count-1)){
  $row=$cards[$i];$x=24+($i%3)*677;$y=100+[Math]::Floor($i/3)*446
  $gr.FillRectangle($white,$x,$y,659,422)
  $gr.DrawString($row[2],$font,$accent,$x+10,$y+6)
  $gr.DrawString($row[3],$small,$sub,$x+10,$y+367)
  $src=$index.PSObject.Properties[$row[0]]
  if(!$src){throw ('Missing validated evidence: '+$row[0])}
  $rec=Join-Path $root $src.Value
  $file=Join-Path (Split-Path -Parent $rec) $row[1]
  $image=[Drawing.Image]::FromFile($file)
  # Native game board. Include HUD edge where the warehouse is shown; never synthesize images.
  $crop=[Drawing.Rectangle]::new(7,72,969,558)
  $dest=[Drawing.Rectangle]::new($x+10,$y+38,639,324)
  # Keep the actual pixel aspect ratio with letterboxing, not stretched sprites.
  $scale=[Math]::Min($dest.Width/$crop.Width,$dest.Height/$crop.Height)
  $w=[int]($crop.Width*$scale);$h=[int]($crop.Height*$scale)
  $dest=[Drawing.Rectangle]::new([int]($dest.X+($dest.Width-$w)/2),$dest.Y,$w,$h)
  $gr.DrawImage($image,$dest,$crop,[Drawing.GraphicsUnit]::Pixel);$image.Dispose()
 }
 $path=Join-Path $d $name
 $sheet.Save($path,[Drawing.Imaging.ImageFormat]::Jpeg);$gr.Dispose();$sheet.Dispose()
 Write-Host $path
}
$maps=@(
 ,@('S0','01-scene.png','S0  坡地秤盘 · 原图对照','西侧两口，同图保留旧路线与秋景。')
 ,@('S1-mixed','01-scene.png','S1  折返谷 · G105','一条路反向回弯、再折向东仓，长 35 格。')
 ,@('S2','01-scene.png','S2  双湾回仓','分别从北、南入场，共同向西。')
 ,@('S3','01-scene.png','S3  四面护仓','中央仓，四个编号入口分批启用。')
 ,@('S3i','01-scene.png','S3i  地洞护仓','西侧入口改从场内出现，不补通向外沿的假路。')
 ,@('S3i','02-paths.png','S3i  实机路线预览','这是同一窗口的只读预览；不是第六张样板。')
)
$ops=@(
 ,@('S1-mixed','02-paths.png','S1  大折返','逐段按真实行进方向画箭头。')
 ,@('S2','02-paths.png','S2  西仓双湾','两条进攻线上长 22 格、下长 17 格。')
 ,@('S3','02-paths.png','S3  汇入中央','同一关四个入口不是开场同时放怪。')
 ,@('S3-N-natural-18','pressure-w06-02.png','自然粮 · 18 名实战','不赠粮，S3 第六波。与富粮压力分开看。')
 ,@('S3-H-mixed-24','pressure-w05-02.png','富粮技术验证 · 24 名','H 第五波，八类伙伴混编。')
 ,@('mixed','05-army-63.png','富粮极限 · 初始 63 格全满','具体帧耗另见密集验证；这不是自然局阵容。')
)
try {
 writeSheet 'M3-五图实景.jpg' '守住萝卜田  /  M3 第一批 · 五图实景' '实际 Godot 单窗口，均为隐藏格线的备战图，最后一格附真实分路预览。' $maps
 writeSheet 'M3-路线与扩军.jpg' '守住萝卜田  /  M3 第一批 · 路线与扩军' '上排为玩家可打开的路线预览；下排依次是自然扩军、富粮战斗与极限脚格。' $ops
} finally {$ink.Dispose();$sub.Dispose();$accent.Dispose();$white.Dispose();$font.Dispose();$small.Dispose();$big.Dispose()}
