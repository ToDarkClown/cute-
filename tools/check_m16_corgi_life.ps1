# Validate actual HD geometry and pixel uniqueness, not just frame IDs.
$ErrorActionPreference='Stop'; Add-Type -AssemblyName System.Drawing
$root=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$source=Get-Content -Raw -Encoding UTF8 (Join-Path $root 'design/garden-guard/m16/corgi-backup/anchor-source.json')|ConvertFrom-Json
$gd=Get-Content -Raw -Encoding UTF8 (Join-Path $root 'game/tests/m16_corgi_life.gd')
$seq=([regex]::Match($gd,'const SEQUENCES := (\{[^\r\n]*\})')).Groups[1].Value|ConvertFrom-Json -AsHashtable
$files=@('life_default.png','life_bigmouth_garden.png','life_leaf_mask.png')
$bitmaps=@();foreach($f in $files){ $bitmaps+=[Drawing.Bitmap]::new((Join-Path $root ('game/tests/m16_corgi_life/'+$f)))}
$cell=$source.cell;$poses=@();$hashes=@{}
$alg=[System.Security.Cryptography.SHA256]::Create()
for($i=0;$i -lt $source.count;$i++){
 $x=($i%$source.cols)*$cell;$y=[int][Math]::Floor($i/$source.cols)*$cell
 $a=$source.poses[$i]
 $row=@{id=$i;source=$a.source;anchors=@{};body=$a.body}
 for($j=0;$j -lt 2;$j++){
  $frame=$bitmaps[$j].Clone([Drawing.Rectangle]::new($x,$y,$cell,$cell),[Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $ms=[IO.MemoryStream]::new();$frame.Save($ms,[Drawing.Imaging.ImageFormat]::Png)
  $h=[Convert]::ToHexString($alg.ComputeHash($ms.ToArray())).ToLower()
  $ms.Dispose()
  $kind=if($j -eq 0){'default'}else{'garden'}
  if($j -eq 0){if($hashes.Contains($h)){throw "duplicate raster $i"};$hashes[$h]=$i}
  $row[$kind+'_hash']=$h
  foreach($mark in @('mouth','ear_root')){
   $v=$a.$mark; $px=[int](($v[0]+64)*$cell/128);$py=[int](($v[1]+64)*$cell/128)
   $alpha=$frame.GetPixel($px,$py).A
   if($alpha -lt 90){throw "off body anchor $i $kind $mark $px $py alpha=$alpha"}
   $row.anchors[$kind+'_'+$mark]=$alpha
  }
  # Confirm the declared bottom of the authored ground/contact silhouette.
  $footY=[int](($a.foot[1]+64)*$cell/128);$near=[int]0
  for($r=[Math]::Max(0,$footY-9);$r -lt [Math]::Min($cell,$footY+3);$r++){
   for($c=0;$c -lt $cell;$c++){if($frame.GetPixel($c,$r).A -gt 120){$near++}}
  }
  if($near -lt 5){throw "no opaque foot/contact near $i $kind"}
  $row[$kind+'_foot_ink']=$near
  $frame.Dispose()
 }
 $poses+=$row
}
$clips=@();foreach($n in @('idle','walk','pet_start','pet_loop','pet_end','eat','play','held','land','drowsy','sleep_start','sleep_loop','wake','celebrate')){
 $a=@($seq[$n]);if($a.Count -lt 2 -or @($a|Sort-Object -Unique).Count -lt 2){throw "nonanimated required clip $n"}
 if(@($a|Where-Object{$_ -lt 0 -or $_ -ge $source.count}).Count -ne 0){throw "out of bounds clip $n"}
 $clips+=@{clip=$n;poses=$a;distinct=@($a|Sort-Object -Unique).Count}
}
if(-not ( $seq['walk'].Count -eq 4 -and ($seq['walk']|ForEach-Object{$_ -ge 10 -and $_ -le 13}) -notcontains $false)){throw 'walk not sourced from four genuine walking drawings'}
if(($seq['sleep_loop']|ForEach-Object{$_ -ge 14 -and $_ -le 17}) -contains $false){throw 'sleep not sourced from actual four lie poses'}
foreach($bm in $bitmaps){$bm.Dispose()}
$alg.Dispose()
@{scope='offline actual 384px frame rasters/landmark registration, not native game window, human QA or gameplay';unique_default_rasters=$hashes.Count;actors=$poses;clips=$clips;assets=@($files|ForEach-Object{@{path=$_;sha=(Get-FileHash -Algorithm SHA256 (Join-Path $root ('game/tests/m16_corgi_life/'+$_))).Hash.ToLower()}})}|ConvertTo-Json -Depth 8|Set-Content -Encoding utf8 (Join-Path $root 'design/garden-guard/m16/evidence/corgi-hd-source-qa.json')
Write-Output ('M16 HD life: '+$poses.Count+' distinct source rasters; '+$clips.Count+' animated life clips; default+garden mouth/ear/foot registration.')
