# M16 HD life atlas from newly authored genuine walk/sleep/eat art and approved F1 poses.
# Read-only source images and existing HTML. Writes only M16 production images and evidence.
$ErrorActionPreference="Stop"
Add-Type -AssemblyName System.Drawing
$root=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$out=Join-Path $root 'game/tests/m16_corgi_life'
$evidence=Join-Path $root 'design/garden-guard/m16/corgi-backup'
[IO.Directory]::CreateDirectory($out)|Out-Null
Add-Type -ReferencedAssemblies @([System.Drawing.Bitmap].Assembly.Location,[System.Drawing.Color].Assembly.Location,'System.Runtime') -TypeDefinition @'
using System;
using System.Drawing;
public static class M16Crop {
 public static Bitmap Main(Bitmap full,Rectangle box,out Rectangle original){
   Bitmap src=full.Clone(box,System.Drawing.Imaging.PixelFormat.Format32bppArgb);
   int w=src.Width,h=src.Height,n=w*h;
   byte[] a=new byte[n];int[] marks=new int[n];int[] q=new int[n];
   for(int y=0;y<h;y++)for(int x=0;x<w;x++)a[y*w+x]=src.GetPixel(x,y).A;
   int id=0,best=0,bestCount=0;
   for(int i=0;i<n;i++){
     if(a[i]<85||marks[i]!=0)continue;
     ++id;int head=0,tail=0;q[tail++]=i;marks[i]=id;
     while(head<tail){
       int t=q[head++],x=t%w,y=t/w;
       for(int d=0;d<4;d++){
         int k=d==0?(x==0?-1:t-1):d==1?(x+1==w?-1:t+1):d==2?(y==0?-1:t-w):(y+1==h?-1:t+w);
         if(k>=0 && marks[k]==0 && a[k]>=85){marks[k]=id;q[tail++]=k;}
       }
     }
     if(tail>bestCount){bestCount=tail;best=id;}
   }
   if(bestCount<500)throw new ArgumentException("No principal body in "+box);
   bool[] mask=new bool[n];for(int i=0;i<n;i++)if(marks[i]==best)mask[i]=true;
   for(int pass=0;pass<3;pass++){
    bool[] dil=(bool[])mask.Clone();
    for(int y=0;y<h;y++)for(int x=0;x<w;x++)if(mask[y*w+x])
      for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){int nx=x+i,ny=y+j;if(nx>=0&&ny>=0&&nx<w&&ny<h)dil[ny*w+nx]=true;}
    mask=dil;
   }
   int loX=w,loY=h,hiX=-1,hiY=-1;
   for(int y=0;y<h;y++)for(int x=0;x<w;x++){
    int i=y*w+x;
    if(!mask[i]||a[i]<13){src.SetPixel(x,y,Color.Transparent);continue;}
    if(x<loX)loX=x;if(x>hiX)hiX=x;if(y<loY)loY=y;if(y>hiY)hiY=y;
   }
   Rectangle r=Rectangle.FromLTRB(loX,loY,hiX+1,hiY+1);
   original=new Rectangle(box.X+loX,box.Y+loY,r.Width,r.Height);
   Bitmap cleaned=src.Clone(r,System.Drawing.Imaging.PixelFormat.Format32bppArgb);src.Dispose();return cleaned;
 }
 public static void Dye(Bitmap a,Bitmap m){for(int y=0;y<a.Height;y++)for(int x=0;x<a.Width;x++){
 Color c=a.GetPixel(x,y);
 if(c.A>16 && c.G>c.R*.98 && c.G>c.B*1.36 && c.R>45){
 int k=Math.Min(255,Math.Max(0,(int)((c.G-c.B)*3.1)));m.SetPixel(x,y,Color.FromArgb(c.A,k,k,k));
 int d=Math.Min(40,Math.Max(12,c.G/6));a.SetPixel(x,y,Color.FromArgb(c.A,Math.Max(0,c.R-24),Math.Min(255,c.G+d/2),Math.Min(255,c.B+27)));
 }}}
}
'@
$files=@('game/tests/m12_corgi/source_0.png','game/tests/m12_corgi/source_1.png','design/garden-guard/m16/corgi-backup/walk-sleep-eat-12-original.png')
$src=@();foreach($f in $files){$src+=[Drawing.Bitmap]::new((Join-Path $root $f))}
# Global original-pixel mouth and visible ear-root landmarks, manually read from each source drawing.
$old=@(@(55,31,365,366,128,213,240,128),@(477,110,374,288,540,292,647,207),@(907,79,413,318,965,244,1099,157),@(1358,94,379,303,1415,263,1550,172),@(52,481,362,360,127,665,231,568),@(448,496,415,346,542,685,649,590),@(902,549,391,291,986,782,1090,630),@(1369,487,368,355,1433,674,1540,579),@(785,52,355,238,822,163,954,115),@(423,98,306,228,491,246,581,186))
$new=@(@(83,162,183,106),@(448,162,545,106),@(810,162,908,106),@(1173,162,1270,106),@(79,553,177,484),@(441,560,539,496),@(803,556,901,498),@(1165,558,1263,498),@(95,975,169,864),@(443,898,545,837),@(798,894,904,832),@(1164,899,1268,840))
$poses=@()
for($i=0;$i -lt 22;$i++){
 if($i -lt 10){$v=$old[$i];$sheet=[int]($i -ge 8);$box=[Drawing.Rectangle]::new($v[0],$v[1],$v[2],$v[3]);$mouth=[Drawing.PointF]::new($v[4],$v[5]);$ear=[Drawing.PointF]::new($v[6],$v[7])}
 else{$j=$i-10;$v=$new[$j];$sheet=2;$col=$j%4;$row=[int][Math]::Floor($j/4);$box=[Drawing.Rectangle]::new($col*362,$row*362,362,362);$mouth=[Drawing.PointF]::new($v[0],$v[1]);$ear=[Drawing.PointF]::new($v[2],$v[3])}
 $bb=[Drawing.Rectangle]::Empty;$obj=[M16Crop]::Main($src[$sheet],$box,[ref]$bb)
 $poses+=@{obj=$obj;source=$sheet;bb=$bb;mouth=$mouth;ear=$ear}
}
$cell=384;$cols=7;$rows=4;$plane=$cell/128.0;$foot=115.0*$plane
# Single scale for all generated frames: no per-pose squash, no 128px intermediate.
# Keep the precise original idle visible body scale. Match the walk head and
# width to that same body, then retain different natural lying/extended outlines.
$scale_old=[double](252.0/[Math]::Max($poses[0].bb.Width,$poses[0].bb.Height))
$scale_new=[double](252.0/[Math]::Max($poses[11].bb.Width,$poses[11].bb.Height))
$d=[Drawing.Bitmap]::new($cols*$cell,$rows*$cell)
$gdn=[Drawing.Bitmap]::new($d.Width,$d.Height);$mask=[Drawing.Bitmap]::new($d.Width,$d.Height)
$gd=[Drawing.Graphics]::FromImage($d);$gg=[Drawing.Graphics]::FromImage($gdn);$gm=[Drawing.Graphics]::FromImage($mask)
$report=@()
for($i=0;$i -lt 22;$i++){
 $r=$poses[$i];$b=$r.bb;$q=if($i -ge 10){$scale_new}elseif($i -ge 8){$scale_old*1.10}else{$scale_old}
 $ww=$b.Width*$q;$hh=$b.Height*$q
 $x=($cell-$ww)*.5;$baseline=$foot
 if($i -eq 8){$baseline-=7*$plane} # authored airborne leap/held, intentional no grounded lock
 $y=$baseline-$hh
 $fr=[Drawing.Bitmap]::new($cell,$cell);$ink=[Drawing.Graphics]::FromImage($fr)
 $ink.CompositingMode=[Drawing.Drawing2D.CompositingMode]::SourceCopy
 $ink.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
 $ink.PixelOffsetMode=[Drawing.Drawing2D.PixelOffsetMode]::HighQuality
 $ink.DrawImage($r.obj,[Drawing.RectangleF]::new($x,$y,$ww,$hh))
 $ink.Dispose()
 $m=[Drawing.Bitmap]::new($cell,$cell)
 $posX=($i%$cols)*$cell;$posY=[int][Math]::Floor($i/$cols)*$cell
 $gd.DrawImageUnscaled($fr,$posX,$posY)
 [M16Crop]::Dye($fr,$m)
 # Reproduce old Garden Patrol's copper radish sewn onto dyed leaf cape.
 $px=[int]($cell*.67);$py=[int]($baseline-$hh*.45)
 if($fr.GetPixel($px,$py).A -gt 100 -and $m.GetPixel($px,$py).A -gt 16){
  $a=[Drawing.Graphics]::FromImage($fr);$a.SmoothingMode=[Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $br=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(246,241,162,90));$pen=[Drawing.Pen]::new([Drawing.Color]::FromArgb(245,236,222,133),[single](1.2*$plane))
  $a.FillEllipse($br,[single]($px-2*$plane),[single]($py-0*$plane),[single](5*$plane),[single](7*$plane))
  $a.DrawLine($pen,[single]$px,[single]($py+1*$plane),[single]($px-2*$plane),[single]($py-2*$plane));$a.DrawLine($pen,[single]($px+1*$plane),[single]($py+1*$plane),[single]($px+3*$plane),[single]($py-2*$plane))
  $pen.Dispose();$br.Dispose();$a.Dispose()
 }
 $gg.DrawImageUnscaled($fr,$posX,$posY);$gm.DrawImageUnscaled($m,$posX,$posY)
 $ear=@([Math]::Round(($x+($r.ear.X-$b.X)*$q)/$plane-64,2),[Math]::Round(($y+($r.ear.Y-$b.Y)*$q)/$plane-64,2))
 $mouth=@([Math]::Round(($x+($r.mouth.X-$b.X)*$q)/$plane-64,2),[Math]::Round(($y+($r.mouth.Y-$b.Y)*$q)/$plane-64,2))
 $report+=@{id=$i;source=$files[$r.source];crop=@($b.X,$b.Y,$b.Width,$b.Height);scale=$q;ear_root=$ear;mouth=$mouth;foot=@(0,[Math]::Round($baseline/$plane-64,2));body=@([Math]::Round($ww/$plane,2),[Math]::Round($hh/$plane,2))}
 $fr.Dispose();$m.Dispose();$r.obj.Dispose()
}
$gd.Dispose();$gg.Dispose();$gm.Dispose()
$d.Save((Join-Path $out 'life_default.png'),[Drawing.Imaging.ImageFormat]::Png);$gdn.Save((Join-Path $out 'life_bigmouth_garden.png'),[Drawing.Imaging.ImageFormat]::Png);$mask.Save((Join-Path $out 'life_leaf_mask.png'),[Drawing.Imaging.ImageFormat]::Png)
# Evidence: sample the actual HD cells over light, white and dark backgrounds.
foreach($bkg in @('faf3e3','ffffff','343139')){
 $sheet=[Drawing.Bitmap]::new(7*152,4*152);$screen=[Drawing.Graphics]::FromImage($sheet)
 $screen.Clear([Drawing.ColorTranslator]::FromHtml('#'+$bkg));$screen.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
 for($i=0;$i -lt 22;$i++){
   $u=$i%7;$v=[int][Math]::Floor($i/7)
   $screen.DrawImage($d,[Drawing.Rectangle]::new($u*152+4,$v*152+4,144,144),[Drawing.Rectangle]::new($u*$cell,$v*$cell,$cell,$cell),[Drawing.GraphicsUnit]::Pixel)
 }
 $screen.Dispose();$sheet.Save((Join-Path $evidence ("atlas-on-"+$bkg+".png")),[Drawing.Imaging.ImageFormat]::Png);$sheet.Dispose()
}
$doc=@{cell=$cell;cols=$cols;rows=$rows;count=22;poses=$report;method="M16 independent ImageGen 12 poses and ten HD F1 authored source pose crops. Keep principal connected alpha body + 3px edge; preserve body and shape; common scale and grounded foot; no rotation/scaling of low-res stand to fabricate actions.";new_source_sha=(Get-FileHash -Algorithm SHA256 (Join-Path $root $files[2])).Hash.ToLower()}
$doc|ConvertTo-Json -Depth 8|Set-Content -Encoding utf8 (Join-Path $evidence 'anchor-source.json')
$d.Dispose();$gdn.Dispose();$mask.Dispose();foreach($s in $src){$s.Dispose()}
Write-Output "M16: 22 distinct HD source poses packed, default / garden / aligned mask; 12 newly drawn genuine action poses."
