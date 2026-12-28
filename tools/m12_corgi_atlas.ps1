# Rebuild from the two approved HTML PNG data-URIs; no third-party assets.
# Outputs restricted to game/tests/m12_corgi; original HTML and frozen assets read only.
$ErrorActionPreference="Stop"
Add-Type -AssemblyName System.Drawing
$root=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$dst=Join-Path $root 'game/tests/m12_corgi'
[IO.Directory]::CreateDirectory($dst)|Out-Null
$html=[IO.File]::ReadAllText((Join-Path $root 'design/garden-guard/guard-f1-combat/index.html'))
$urls=[regex]::Matches($html,"'data:image/png;base64,([^']+)'")
if($urls.Count -ne 5){throw 'F1 original no longer matches reviewed five-source layout'}
$rects=[regex]::Match($html,'const rects=(\[.*?\]);').Groups[1].Value
if(!$rects){throw 'F1 frame rectangles missing'}
$rects=$rects|ConvertFrom-Json
if($rects.Length -ne 10){throw 'F1 needs all ten reviewed frames'}
$src=@()
foreach($i in (0..1)){
 $bytes=[Convert]::FromBase64String($urls[$i].Groups[1].Value)
 $location=Join-Path $dst "source_$i.png"
 [IO.File]::WriteAllBytes($location,$bytes)
 $src+= [Drawing.Bitmap]::new($location)
}
# tuple: HTML frame, x/y shift in authored 128-cell, rotation about footpoint;
# variants not present in owner's 10-key demo are derived only from F1.
$samples=@(@(0,0,0,0),@(1,-1,0,0),@(2,-4,0,-2),@(3,-2,0,-1),@(4,0,0,0),@(5,-4,0,2),@(6,-3,0,1),@(7,0,0,0),@(8,-8,-5,-4),@(9,1,0,0),@(1,2,0,6),@(7,2,0,12),@(7,4,0,25),@(7,5,0,48),@(7,6,0,72),@(7,0,0,0),@(0,0,-2,-2),@(4,-1,-3,1),@(0,1,0,2),@(6,-1,0,3),@(0,0,0,-3),@(7,0,0,3),@(1,0,0,6),@(9,0,0,13),@(0,0,-5,1),@(4,0,-7,-2),@(7,0,-1,2),@(6,0,0,0))
$cell=128;$count=$samples.Count;$cols=7;$rows=[int][Math]::Ceiling($count/$cols)
$crop=@()
foreach($i in 0..9){
 $r=$rects[$i];$b=$src[[int]($i -ge 8)].Clone([Drawing.Rectangle]::new($r[0],$r[1],$r[2],$r[3]),[Drawing.Imaging.PixelFormat]::Format32bppArgb);$crop+=$b
 if($i -eq 0){$b.Save((Join-Path $dst 'f1_idle_source.png'),[Drawing.Imaging.ImageFormat]::Png)}
}
Add-Type -ReferencedAssemblies @([System.Drawing.Bitmap].Assembly.Location,[System.Drawing.Color].Assembly.Location,'System.Runtime') -TypeDefinition @'
using System;
using System.Drawing;
public class F1Dye {
 public static void Mask(Bitmap a,Bitmap m,bool skin){for(int y=0;y<a.Height;y++)for(int x=0;x<a.Width;x++){
 Color c=a.GetPixel(x,y);
 if(c.A>16 && c.G>c.R*.98 && c.G>c.B*1.36 && c.R>45){
 int k=Math.Min(255,Math.Max(0,(int)((c.G-c.B)*3.1)));m.SetPixel(x,y,Color.FromArgb(c.A,k,k,k));
 if(skin){int d=Math.Min(40,Math.Max(12,c.G/6)); a.SetPixel(x,y,Color.FromArgb(c.A,Math.Max(0,c.R-24),Math.Min(255,c.G+d/2),Math.Min(255,c.B+27)));}
 }}}
}
'@
foreach($ctx in @('battle','life')){
 foreach($look in @('default','bigmouth_garden')){
  $atlas=[Drawing.Bitmap]::new($cols*$cell,$rows*$cell);$mask=[Drawing.Bitmap]::new($atlas.Width,$atlas.Height)
  for($j=0;$j -lt $count;$j++){
   $v=$samples[$j];$n=$v[0];$img=$crop[$n]
   $fr=[Drawing.Bitmap]::new($cell,$cell);$g=[Drawing.Graphics]::FromImage($fr)
   $g.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
   $g.PixelOffsetMode=[Drawing.Drawing2D.PixelOffsetMode]::HighQuality
   # Align feet of every original to a common pivot. The large lunge keys are drawn
   # with their real HTML relative scale, not stretched to their neighbours' rectangles.
   $r=[single]$(if($n -ge 8){.242}else{.203})
   if($ctx -eq 'life'){$r*=1.15}
   $w=$img.Width*$r;$h=$img.Height*$r
   $foot=[single]$(if($ctx -eq 'life'){115}else{118})
   $g.TranslateTransform([single](64+$v[1]),[single]($foot+$v[2]))
   # Defeat settles onto the foot; avoid clipping as the body rolls right.
   if($j -ge 11 -and $j -le 14){$g.TranslateTransform([single](-($j-10)*7),[single](-($j-10)*8))}
   $g.RotateTransform([single]$v[3]);$g.DrawImage($img,[Drawing.RectangleF]::new(-$w/2,-$h,$w,$h));$g.Dispose()
   if($ctx -eq 'battle'){$fr.RotateFlip([Drawing.RotateFlipType]::RotateNoneFlipX)}
   $m=[Drawing.Bitmap]::new($cell,$cell)
   [F1Dye]::Mask($fr,$m,($look -ne 'default'))
   # The existing "Garden patrol" SKU: distinct teal cape & a stitched copper radish
   # on the rear of the cape. No item added; this pin moves with the source body.
   if($look -ne 'default'){
    $g=[Drawing.Graphics]::FromImage($fr);$g.SmoothingMode=[Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $px=[int]($cell*.67);if($ctx -eq 'battle'){$px=$cell-$px}
    $py=[int]($foot-$h*.45);$br=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(246,241,162,90))
    if($fr.GetPixel($px,$py).A -gt 100 -and $m.GetPixel($px,$py).A -gt 16){
     $g.FillEllipse($br,$px-2,$py,5,7);$pen=[Drawing.Pen]::new([Drawing.Color]::FromArgb(245,236,222,133),1.2)
     $g.DrawLine($pen,$px,$py+1,$px-2,$py-2);$g.DrawLine($pen,$px+1,$py+1,$px+3,$py-2);$pen.Dispose()}
    $br.Dispose();$g.Dispose()
   }
   $x=($j%$cols)*$cell;$y=([int][Math]::Floor($j/$cols))*$cell
   $ga=[Drawing.Graphics]::FromImage($atlas);$ga.DrawImageUnscaled($fr,$x,$y);$ga.Dispose()
   $gm=[Drawing.Graphics]::FromImage($mask);$gm.DrawImageUnscaled($m,$x,$y);$gm.Dispose();$fr.Dispose();$m.Dispose()
  }
  $atlas.Save((Join-Path $dst "$($ctx)_$look.png"),[Drawing.Imaging.ImageFormat]::Png)
  if($look -eq 'default'){$mask.Save((Join-Path $dst "$($ctx)_leaf_mask.png"),[Drawing.Imaging.ImageFormat]::Png)}
  $atlas.Dispose();$mask.Dispose()
 }
}
# The unlocked album photo remains a full landscape vignette, with the actual F1
# visiting the reviewed HTML meadow rather than a legacy creature or floating portrait.
$stream=[IO.MemoryStream]::new([Convert]::FromBase64String($urls[2].Groups[1].Value))
$bg=[Drawing.Bitmap]::new($stream)
$album=[Drawing.Bitmap]::new(384,256);$pg=[Drawing.Graphics]::FromImage($album)
$pg.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$bgw=[int]($bg.Height*1.5);$bgx=[int](($bg.Width-$bgw)*.54)
$pg.DrawImage($bg,[Drawing.Rectangle]::new(0,0,384,256),[Drawing.Rectangle]::new($bgx,0,$bgw,$bg.Height),[Drawing.GraphicsUnit]::Pixel)
$pg.SmoothingMode=[Drawing.Drawing2D.SmoothingMode]::AntiAlias
$shadow=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(46,105,80,45));$pg.FillEllipse($shadow,127,201,132,19);$shadow.Dispose()
$pg.DrawImage($crop[0],[Drawing.Rectangle]::new(122,62,149,150));$pg.Dispose()
$album.Save((Join-Path $dst 'f1_album.png'),[Drawing.Imaging.ImageFormat]::Png);$album.Dispose();$bg.Dispose();$stream.Dispose()
$src+$crop|ForEach-Object {$_.Dispose()}
Write-Output "M12 corgi: 10 sourced frames; $count sampled cells, battle/life x default/patrol; no original files changed."
