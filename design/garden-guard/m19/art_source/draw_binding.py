"""Original nine-slice linen binding and hand-stitched herbarium paper for the formal M19 book."""
from pathlib import Path
from hashlib import sha256
import json,random
from draw_album import path,rect,circ,leaf,sprig,star,grains,grad,g
ROOT=Path(__file__).resolve().parents[4]
out=ROOT/'game/assets/garden_guard/m19_album/linen_folio.svg'
art=rect(2,2,692,290,10,'url(#board)','#78684e',2)
art+=rect(6,5,685,284,8,'none','#cab486',1.5)
art+=path('M9 15H686V278H9Z','none','#d3c19b',1,'stroke-dasharray="4 5"')
art+=rect(20,10,660,274,7,'#beab88','#927e63',1)
art+=rect(18,8,660,274,7,'#dfd0ad','#a08b6e',1)
art+=rect(16,6,660,274,7,'url(#paper)','#d8c6a2',1.1)
art+=path('M41 10V276','none','#ded0aa',1.3)
art+=grains(random.Random(1189),'#a38a60',420,(39,12,627,255))
for y in [57,143,232]:
    art+=circ(30,y,4.8,'#a18d6b')+circ(30,y,3.3,'#756d57')+path(f'M9 {y+2} Q17 {y-9} 30 {y-1}','none','#8a7554',5)+path(f'M10 {y} Q18 {y-6} 28 {y-1}','none','#f8e8b4',2.4)
art+=g('translate(627 32) rotate(68)',sprig(0,0,.3,1,'#bbac87','#d3cba6','#dcd3b3'))
art+=path('M649 27q9 0 17 -8v17','none','#c9b999',1.2)
art+=g('translate(72 258) rotate(-90)',sprig(0,0,.3,1,'#c4b592','#e0d9b8','#d0caa9'))
art+=path('M45 254v13h17','none','#c9b999',1.2)
art+=path('M634 270q14 -2 24 -11l15 1q-11 13 -39 10Z','#dfcda6','#c3b089',1)
defs=grad('paper','#fff8e6','#fff3d8','#efe1bf')+grad('board','#695f4d','#ac916e','#847350')
s='<svg xmlns="http://www.w3.org/2000/svg" width="696" height="294" viewBox="0 0 696 294"><defs>'+defs+'</defs>'+art+'</svg>\n'
out.write_bytes(s.encode('utf8'))
row={'file':'res://assets/garden_guard/m19_album/linen_folio.svg','sha256':sha256(out.read_bytes()).hexdigest(),'canvas':[696,294],'author':'M19 original vector artwork','source':'design/garden-guard/m19/art_source/draw_binding.py','license':'Project-original, no third-party assets'}
(Path(__file__).parent/'binding_manifest.json').write_text(json.dumps(row,ensure_ascii=False,indent=2)+'\n',encoding='utf8')

