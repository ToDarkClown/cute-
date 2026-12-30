"""Purely offline identity, registry and geometry audit. Does not launch Godot or read player data."""
from pathlib import Path
import json,hashlib,struct,xml.etree.ElementTree as ET,re,sys
BASE=Path(__file__).resolve().parents[4]; HERE=Path(__file__).resolve().parent
sys.dont_write_bytecode=True
from draw_album import face,back
rows=json.loads((HERE/'album_plates_manifest.json').read_text('utf8'))+[json.loads((HERE/'binding_manifest.json').read_text('utf8'))]
assert len(rows)==7 and len({r['sha256'] for r in rows})==7
result=[]
def check(ok,msg,details=None):
    result.append({'ok':bool(ok),'assertion':msg,'details':details})
def sha(b):return hashlib.sha256(b).hexdigest()
evidence=[]
for i,row in enumerate(rows):
    f=BASE/'game'/row['file'].removeprefix('res://')
    b=f.read_bytes();dom=ET.fromstring(b);attrs=' '.join(' '.join(e.attrib.values()) for e in dom.iter())
    check(sha(b)==row['sha256'],'registered SHA: '+f.name)
    if i<6:check(b==(face(i+1) if i<5 else back()).encode('utf8'),'byte-identical independent rerender: '+f.name)
    w,h=(int(dom.attrib[n]) for n in ['width','height'])
    check((w,h)==tuple(row['canvas']),'logical canvas: '+f.name)
    check(not re.search(r'https?://|data:|file:|javascript:',attrs) and not any(e.tag.split('}')[-1] in ['text','image','script'] for e in dom.iter()), 'no external image/text/JS references: '+f.name)
    defs={n.attrib['id'] for n in dom.iter() if 'id' in n.attrib}
    uses=set(re.findall(r'url\(#([^)]+)\)',attrs))
    check(uses<=defs,'all gradient references resolve: '+f.name)
    paths=[n.attrib.get('d','') for n in dom.iter() if n.tag.endswith('}path')]
    evidence.append({'name':f.name,'size':len(b),'paths':len(paths),'geometry_sha':sha(('|'.join(paths)).encode())})
    check(len(paths)>55,'authored vector engraved/illustrated paths: '+f.name,len(paths))
check(len({e['geometry_sha'] for e in evidence[:5]})==5,'five different vector plate geometries, not recolors',evidence[:5])
v2=BASE/'game/data/m14/runtime/m12_forms_v2/manifest.json'
forms=json.loads(v2.read_text('utf8'))['forms']
plates=[]
for key,spec in forms.items():
    if spec['actor'] not in ['bigmouth','fog','mushroom']:continue
    name=spec['portrait_texture']
    data=(BASE/'game'/name.removeprefix('res://')).read_bytes()
    w,h=struct.unpack('>II',data[16:24])
    check(w>=300 and h>=300,'HD approved registered portrait '+key,[w,h])
    plates.append({'actor':spec['actor'],'route':key,'path':name,'sha256':sha(data),'dimensions':[w,h]})
check(len(plates)==12 and len({q['sha256'] for q in plates})==12,'twelve distinct course illustrations, three same-owner guard IDs only')
art=(BASE/'game/scripts/garden_guard/m19/card_face.gd').read_text('utf8')
book=(BASE/'game/scripts/garden_guard/m19/collection_book.gd').read_text('utf8')
check('album_print' not in art+book and 's4_photo_bigmouth' not in art+book,'no obsolete portrait print in the formal album')
check('ApprovedForms.approved_portrait' in art and all('"'+q['route']+'"' in art for q in plates),'print choice resolves through approved form registry')
check('Collection.dex_pages()' in book and 'Collection.sort_page' in book and 'Collection.has_cell(' in book,'business identity never inferred from visual grid')
check(all(a not in book for a in ['Wallet.','commit_economy(','.purchase_card_pack(','.collect(','flush_save(']),'new album component never purchases, credits, rolls or saves')
check('completed_pages_viewed.emit(indices)' in book and 'cells_viewed.emit(viewed)' in book,'page reward and new-marker notifications remain separate')
for role in ['healer','fog','longneck','mushroom','bell']:
    rel='res://assets/garden_guard_s4/album/'+role+'.png'
    data=(BASE/'game'/rel.removeprefix('res://')).read_bytes()
    check(rel in art and struct.unpack('>II',data[16:24])==(384,256),'verified mounted painting '+role,{'source':rel,'sha256':sha(data)})
check('res://assets/garden_guard_s4/album/bigmouth.png' not in art,'never substitute the superseded puff for the approved F1 Corgi')
out={'scope':'offline static identity, not rendering/purchase/human QA','assertions':result,'checks':len(result),'failures':[q for q in result if not q['ok']],'artwork':evidence,'approved_hd':plates}
dest=HERE.parent/'evidence'/'album-art-static.json';dest.parent.mkdir(parents=True,exist_ok=True)
dest.write_text(json.dumps(out,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
print(str(len(result))+' checks / '+str(len(out['failures']))+' failed')
raise SystemExit(bool(out['failures']))

