"""Read-only M12 source/art coverage and reproducibility check. Optional M12-only evidence.
No Godot, git writes, user files or fake confidence about natural play.
"""
from pathlib import Path
import argparse, base64, csv, hashlib, io, json, re, struct, wave, zlib
ROOT=Path(__file__).resolve().parents[1]
ASSETS=ROOT/'game/tests/m12_corgi'
REPORT=ROOT/'design/garden-guard/m12'
def sha(s):return hashlib.sha256(s).hexdigest()
def nums(p):return list(struct.unpack(">II",p.read_bytes()[16:24]))
def main():
    ap=argparse.ArgumentParser();ap.add_argument('--write-evidence',action='store_true');o=ap.parse_args()
    html=ROOT/'design/garden-guard/guard-f1-combat/index.html'
    h=html.read_bytes()
    png=re.findall(rb"'data:image/png;base64,([^']+)'",h)
    assert len(png)==5
    crops=json.loads(re.search(rb'const rects=(\[.*?\]);',h)[1])
    assert len(crops)==10 and crops[0]==[55,31,365,366]
    hashes={p.name:sha(p.read_bytes()) for p in ASSETS.iterdir() if p.suffix in ('.wav','.png')}
    assert all(sha(base64.b64decode(x,validate=True))==hashes[f'source_{i}.png'] for i,x in enumerate(png[:2]))
    assert nums(ASSETS/'f1_idle_source.png')==crops[0][2:]
    assert nums(ASSETS/'f1_album.png')==[384,256]
    atlas=[f'{c}_{k}.png' for c in ('life','battle') for k in ('default','bigmouth_garden','leaf_mask')]
    assert all(nums(ASSETS/n)==[896,512] for n in atlas)
    assert len({hashes[n] for n in atlas})==6
    costs={}
    for k in ('paw','bite'):
        with wave.open(str(ASSETS/(k+'.wav')),'rb') as inp:
            assert (inp.getsampwidth(),inp.getnchannels(),inp.getframerate())==(2,1,24000)
            costs[k]=inp.getnframes()/24000
    assert costs['paw']!=costs['bite']
    lib=(ROOT/'game/tests/m12_corgi_library.gd').read_text(encoding='utf8')
    life=json.loads(re.search(r'const LIFE_SEQS:=(\{[^\n]+\})',lib)[1]); fps=json.loads(re.search(r'const LIFE_FPS:=(\{[^\n]+\})',lib)[1].replace('.,','.0,').replace('.}', '.0}'))
    frozen=(ROOT/'game/assets/animations/garden_guard/s5/life/bigmouth.tres').read_text(encoding='utf8')
    original={k:(frames.count('"texture"'),float(rate),loop=='true') for frames,loop,k,rate in re.findall(r'"frames": \[(.*?)\],\s*"loop": (\w+),\s*"name": &"([^"]+)",\s*"speed": ([\d.]+)',frozen,re.S)}
    assert set(life)==set(original) and all((len(life[k]),fps[k],k in ['idle','walk','pet_loop','play','held','drowsy','sleep_loop'])==v for k,v in original.items())
    live_types=('actor_frames','card_portrait','battle_frames','life_frames','portrait','item_texture','cosmetic_visuals','m8_form_view','route_badge')
    listing=[];totals={}
    def scan(p):
        rel=p.relative_to(ROOT).as_posix()
        if p.name.startswith('m12_') or '/m12_' in rel:return
        lines=p.read_text(encoding='utf-8-sig',errors='replace').splitlines()
        ids=[];apis=set()
        for n,l in enumerate(lines,1):
            if re.search('bigmouth|大嘴',l,re.I):ids.append(n)
            for token in live_types:
                if token in l:apis.add(token)
        if not ids and not apis:return
        kind='data' if p.suffix=='.json' else 'production script' if rel.startswith('game/scripts/') else 'historical/isolated script'
        listing.append([rel,kind,';'.join(map(str,ids)),','.join(sorted(apis))])
        totals[kind]=totals.get(kind,0)+1
    for p in (ROOT/'game/scripts').rglob('*.gd'):scan(p)
    for p in (ROOT/'game/tests').rglob('*.gd'):scan(p)
    for p in (ROOT/'game/data').glob('*.json'):scan(p)
    result={'status':'offline_contract_pass','assumptions':'no claim of actual native gameplay, hats, natural win or performance; runtime tests are separate','approved_demo_sha256':sha(h),'history_demo_sha256':sha((ROOT/'design/garden-guard/guard-af-preview/index.html').read_bytes()),'source_png_dimensions':[nums(ASSETS/k) for k in ('source_0.png','source_1.png')],'source_rectangles':crops,'file_sha256':hashes,'life_motion_compatibility':original,'foley_seconds':costs,'reference_files_by_scope':totals,'references':'includes stable identifier references and generic sprite API callsites in all production scripts / isolated scripts / top-level data. Frozen per-level data not repeated; ancestor paths do not imply a menu was played.'}
    if o.write_evidence:
        REPORT.mkdir(parents=True,exist_ok=True)
        (REPORT/'M12-F1-素材与接口离线回执.json').write_text(json.dumps(result,ensure_ascii=False,indent=2),encoding='utf8')
        with (REPORT/'M12-F1-源码及动态素材入口清单.csv').open('w',encoding='utf-8-sig',newline='') as f:
            out=csv.writer(f);out.writerow(['project_relative_path','scope','bigmouth_or_大嘴_source_lines','generic_visual_APIs']);out.writerows(sorted(listing))
    print('M12 F1 offline:',len(hashes),'hashed PNG/WAV;',len(original),'legacy life timings identical;',len(listing),'source/data/visual-API files;',costs)
if __name__=='__main__':main()
