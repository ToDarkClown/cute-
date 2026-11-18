"""Explicit S1 import and original SVG/audio production. Never touches source art.

Run intentionally when changing assets, then review and freeze the separate policy.
"""
import hashlib
import json
import math
from pathlib import Path
import shutil
import struct
import wave

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / 'game'

def dump(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2)+'\n', encoding='utf-8')

def svg(w, h, body):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}"><g stroke="#795247" stroke-width="3" stroke-linecap="round" stroke-linejoin="round">{body}</g></svg>'

def artwork(content):
    # Hand authored vector art; textured details are deterministic decorative marks.
    ground = '<defs><radialGradient id="soil"><stop stop-color="#f9e5bd"/><stop offset="1" stop-color="#e6bf8c"/></radialGradient><linearGradient id="grass" x2="0" y2="1"><stop stop-color="#b8ce96"/><stop offset="1" stop-color="#83ac7e"/></linearGradient></defs>'
    ground += '<rect width="960" height="540" rx="30" fill="url(#grass)" stroke="none"/><path d="M0 69 Q160 20 310 53 T620 42 T960 56 L960 540 H0Z" fill="url(#soil)" stroke="none"/>'
    for x in range(25,960,47):
        ground += f'<path d="M{x} 72V34q9-18 18 0v38" fill="#f7d7a3"/><path d="M{x+3} 42v22" stroke="#d6ac7a" stroke-width="2"/>'
    ground += '<path d="M10 51H950M10 69H950" fill="none" stroke="#b98c63" stroke-width="8"/>'
    for i in range(140):
        x=(i*113+37)%940+10; y=(i*79+83)%440+85
        ground += f'<path d="M{x} {y}l4 -2m4 5l3 -1" stroke="#d5af81" stroke-width="1.5" opacity=".5"/>'
    for x,y in [(50,80),(180,490),(320,80),(560,475),(800,80),(895,490),(65,470)]:
        ground += f'<path d="M{x-22} {y}q-8-25 8-18q4-28 18-10q25-12 22 12q19 19-14 20Z" fill="#91b981" stroke="#729565" stroke-width="2"/><path d="M{x} {y}l-2-12m5 13l6-10" fill="none" stroke="#c9d49a" stroke-width="2"/>'
    roads=''
    for points in content['maps'][0]['paths']:
        pts=' '.join(f'{x},{y}' for x,y in points)
        roads += f'<polyline points="{pts}" fill="none" stroke="#c89c72" stroke-width="48"/><polyline points="{pts}" fill="none" stroke="#eed5aa" stroke-width="40"/><polyline points="{pts}" fill="none" stroke="#e1bf8f" stroke-width="2" stroke-dasharray="3 15"/>'
    island='<path d="M18 155Q4 114 52 99Q58 62 121 75Q165 35 224 69Q301 35 345 74Q418 56 448 110Q486 132 456 170Q446 219 373 219H99Q27 217 18 155Z" fill="#c3946c"/><path d="M18 139Q4 100 52 85Q58 48 121 61Q165 21 224 55Q301 21 345 60Q418 42 448 96Q486 118 456 156Q446 200 373 201H99Q27 201 18 139Z" fill="#b4ca8b"/><path d="M38 137Q94 94 178 125T340 118T446 135Q444 184 367 185H110Q61 187 38 137Z" fill="#f0d7aa" stroke="#cfb082" stroke-width="2"/>'
    art={
      'scene_garden_01': ground, 'road_overlay_01':roads,
      'granary':'<ellipse cx="65" cy="113" rx="54" ry="10" fill="#795247" opacity=".14" stroke="none"/><path d="M22 54Q62 29 106 54L101 109Q64 123 27 109Z" fill="#f5d39a"/><path d="M14 55Q64 5 114 55Q63 77 14 55Z" fill="#ce8e65"/><path d="M28 48Q65 17 101 49M30 77H101M29 99H101" fill="none" stroke="#b77953"/><path d="M45 111V84Q64 65 82 84V111" fill="#a87253"/><path d="M56 35q-4-13 7-12q14 8 6 18q-6 8-13-6Z" fill="#fff0cd"/><path d="M62 25q-10-17-11-5m12 4q2-22 9-11" fill="none" stroke="#70945f" stroke-width="5"/>',
      'guard_pad':'<ellipse cx="48" cy="37" rx="43" ry="21" fill="#83a974"/><ellipse cx="48" cy="32" rx="43" ry="22" fill="#bed18f"/><ellipse cx="48" cy="32" rx="32" ry="15" fill="none" stroke="#f6e3b2" stroke-dasharray="5 6"/><path d="M38 33l7 6 13-13" fill="none" stroke="#78965f"/>',
      'desktop_island':island,
      'food_bowl':'<ellipse cx="48" cy="52" rx="37" ry="7" opacity=".15" stroke="none"/><path d="M9 26Q48 44 87 26L76 51Q48 63 20 51Z" fill="#df9d7c"/><ellipse cx="48" cy="26" rx="39" ry="14" fill="#f8dfb5"/><ellipse cx="48" cy="27" rx="29" ry="8" fill="#a97c57"/><path d="M42 47q-8-10-10-4t10 10q14-10 11-13t-11 7Z" fill="#fae2bc" stroke-width="1.5"/>',
      'rest_mat':'<ellipse cx="64" cy="35" rx="58" ry="25" fill="#b38378"/><ellipse cx="64" cy="29" rx="58" ry="25" fill="#efd2b2"/><ellipse cx="64" cy="29" rx="47" ry="18" fill="#f8e4c6" stroke="#d5b195" stroke-dasharray="4 5"/><path d="M26 30q12-13 24 0t24 0t24 0" fill="none" stroke="#dfbba1" stroke-width="2"/>',
      'heart_icon':'<path d="M16 28C-5 13 4-1 16 8C28-1 37 13 16 28Z" fill="#eaa297" stroke-width="2.5"/><path d="M7 10q4-3 6 0" fill="none" stroke="#ffe1bf"/>',
      'hand_icon':'<path d="M9 28L3 17Q2 12 6 15L10 18V6Q11 1 14 6V14V3Q18 0 18 6V14V6Q22 2 22 8V16Q26 9 28 14L26 24Q24 30 19 30Z" fill="#ffe4bc" stroke-width="2"/>',
      'shield_icon':'<path d="M16 3L28 8L26 20Q24 26 16 30Q8 26 6 20L4 8Z" fill="#b6c991" stroke-width="2"/><path d="M10 15l4 5 9-10" fill="none" stroke="#fff0c9"/>',
      'attack_icon':'<path d="M5 8Q10 12 16 5Q22 12 27 8L25 22Q16 32 7 22Z" fill="#fff0c8" stroke-width="2"/><path d="M11 13l3 7 3-7" fill="#d99a7d" stroke-width="1.5"/>',
      'heal_icon':'<path d="M11 3H21V11H29V21H21V29H11V21H3V11H11Z" fill="#a9c487" stroke-width="2"/><path d="M15 7v8H7" fill="none" stroke="#e9f1bb" stroke-width="2"/>',
      'supply_satchel':'<path d="M16 23L22 13H43L48 23Q62 49 50 57Q32 65 14 57Q2 48 16 23Z" fill="#e6ba86"/><path d="M17 22Q31 27 48 22M24 16L20 6L30 10L39 5L43 15" fill="#f8d8a7"/><path d="M29 37q-10-8-10 2q7 16 14 12q13-11 5-15Z" fill="#fff0d4" stroke-width="2"/><path d="M32 36q-6-13-9-8m9 8q5-15 9-10" fill="none" stroke="#71966a"/>',
      'retreat_icon':'<path d="M18 4H28V28H18M19 16H3m0 0l7-7M3 16l7 7" fill="none" stroke="#ad7861" stroke-width="3"/>',
    }
    return art

def main():
    p=json.loads((ROOT/'design/garden-guard/asset_plan.json').read_text('utf-8'))
    content=json.loads((ROOT/'design/garden-guard/content_plan.json').read_text('utf-8'))
    files=[dict(f,approval='approved_s1_user_instruction_20261109') for f in p['files'] if f['stage']=='S1']
    actors=[a for a in p['actors'] if a['stage']=='S1']
    for f in files:
        source=ROOT/p['source_root']/f['source_path']; target=GAME/f['target'][6:]
        assert hashlib.sha256(source.read_bytes()).hexdigest()==f['sha256']
        target.parent.mkdir(parents=True,exist_ok=True); shutil.copyfile(source,target)
    aliases={f['alias']:f for f in files}
    for actor in actors:
        out=['[gd_resource type="SpriteFrames" load_steps=100 format=3]']
        for n,c in enumerate(actor['clips']):
            out.append(f'[ext_resource type="Texture2D" path="{aliases[c["source_alias"]]["target"]}" id="t{n}"]')
        anim=[]
        for n,c in enumerate(actor['clips']):
            refs=[]; w,h=c['cell']
            for i in range(c['frames']):
                ident=f'f{n}_{i}'
                out.append(f'[sub_resource type="AtlasTexture" id="{ident}"]\natlas = ExtResource("t{n}")\nregion = Rect2({i*w}, 0, {w}, {h})\nfilter_clip = true')
                refs.append('{"duration": 1.0, "texture": SubResource("'+ident+'")}')
            anim.append('{"frames": ['+', '.join(refs)+'], "loop": '+str(c['loop']).lower()+', "name": &"'+c['name']+'", "speed": '+str(float(c['fps']))+'}')
        out.append('[resource]\nanimations = ['+',\n'.join(anim)+']')
        target=GAME/actor['resource'][6:]; target.parent.mkdir(parents=True,exist_ok=True); target.write_text('\n\n'.join(out)+'\n','utf-8')
    manifest=[]
    art=artwork(content)
    for item in p['generated_assets']:
        if item['stage']!='S1': continue
        target=GAME/item['target'][6:]; target.parent.mkdir(parents=True,exist_ok=True)
        target.write_text(svg(*item['canvas'],art[item['id']]),'utf-8')
        manifest.append({**item,'status':'complete','sha256':hashlib.sha256(target.read_bytes()).hexdigest(),'author':'Codex / original hand-authored SVG geometry','license':'CC0-1.0','external_content':False,'date':'2026-11-09'})
    for folder in ['fonts','audio']:
        target=GAME/'assets'/folder; target.mkdir(parents=True,exist_ok=True)
        for f in (ROOT/'research/shared-assets'/folder).iterdir():
            if f.is_file(): shutil.copyfile(f,target/f.name)
    samples=[]; sr=22050
    melody=[392,494,587,659,587,494,440,494,392,440,494,587,494,440,392,330,349,440,523,587,523,440,392,440,330,392,440,494,440,392,330,294]
    for beat,f in enumerate(melody*2):
        for i in range(sr//2):
            t=i/sr; env=min(1,t*60)*math.exp(-t*7)
            bass=[98,98,87.307,82.407][beat//8%4]
            value=2100*env*(math.sin(math.tau*f*t)+.22*math.sin(math.tau*2*f*t))+850*math.sin(math.tau*bass*(beat*.5+t))*math.exp(-t*5)+500*math.sin(math.tau*170*t)*math.exp(-t*45)
            samples.append(int(value))
    with wave.open(str(GAME/'assets/audio/battle_loop.wav'),'wb') as wav:
        wav.setparams((1,2,sr,0,'NONE','not compressed')); wav.writeframes(struct.pack('<'+'h'*len(samples),*samples))
    dump(ROOT/'research/garden-guard/catalog_garden_guard.json',{'profile':'garden_guard','stage':'S1','source_archive_sha256':p['source_archive_sha256'],'files':files,'actors':actors})
    policy=ROOT/'tools/policy_garden_guard.json'
    if not policy.exists(): dump(policy,{'profile':'garden_guard','stage':'S1','approval':'S1 explicit user instruction, 2026-11-09; individually scoped aliases','files':files,'actors':actors,'generated_assets':[{k:m[k] for k in ['id','target','canvas','sha256']} for m in manifest]})
    dump(ROOT/'research/garden-guard/generated_art_manifest.json',manifest)
    dump(GAME/'data/art_library.json',{'textures':{**{f['alias']:f['target'] for f in files},**{m['id']:m['target'] for m in manifest}},'actors':{a['id']:a['resource'] for a in actors}})
    runtime={k:v for k,v in content.items() if k not in ['levels','maps','guardians','enemies','upgrades','stages']}
    runtime.update({'levels':[content['levels'][0]],'maps':[content['maps'][0]],'guardians':[g for g in content['guardians'] if g['stage']=='S1'],'enemies':[e for e in content['enemies'] if e['stage']=='S1'],'upgrades':[u for u in content['upgrades'] if u['stage']=='S1']})
    runtime['crops']=[c for c in content['crops'] if c['stage']=='S1']
    runtime['status']='implemented_s1'
    dump(GAME/'data/content.json',runtime)
    audio=[{'path':'res://'+str(f.relative_to(GAME)).replace('\\','/'),'sha256':hashlib.sha256(f.read_bytes()).hexdigest(),'source':'research/shared-assets/audio' if f.name!='battle_loop.wav' else 'tools/build_s1_assets.py; 32s pentatonic bells, bass, soft sine percussion; no external samples','license':'CC0-1.0'} for f in (GAME/'assets/audio').glob('*.wav')]
    dump(ROOT/'research/garden-guard/audio_manifest.json',audio)
    print(f'Imported {len(files)} approved PNGs, {len(manifest)} original SVGs, {sum(len(a["clips"]) for a in actors)} clips, {len(audio)} WAVs')

if __name__=='__main__': main()
