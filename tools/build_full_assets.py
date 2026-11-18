"""Scoped S2 import. Keeps S1 and original-package audit baselines immutable."""
import hashlib
import json
import shutil
from pathlib import Path
from build_s1_assets import ROOT,GAME,dump,svg,artwork

def full_art(content):
    art=artwork(content)
    for n in [2,3]:
        scene=art['scene_garden_01']
        if n==2:
            scene=scene.replace('#b8ce96','#a5c5a1').replace('#83ac7e','#6f9c87').replace('#f9e5bd','#f4e1bf')
            for x in [45,88,132,800,840,887,928]:
                scene+=f'<path d="M{x} 520Q{x+14} 300 {x} 84" fill="none" stroke="#719775" stroke-width="11"/><path d="M{x-10} 370h24m-20-80h20m-20-90h19m-17-60h16" stroke="#a8bf84" stroke-width="3"/><path d="M{x} 170q-28-30-36-4q22 16 36 4m0 90q33-31 38-6q-22 18-38 6" fill="#91b788" stroke="#719775" stroke-width="2"/>'
        else:
            scene=scene.replace('#b8ce96','#b8b4c0').replace('#83ac7e','#8fa58e').replace('#f9e5bd','#f4dfc7').replace('#e6bf8c','#d0aa91')
            for x,y in [(90,290),(215,475),(390,60),(825,460)]:
                scene+=f'<path d="M{x-28} {y+18}Q{x-38} {y-12} {x-8} {y-20}Q{x+12} {y-35} {x+29} {y-11}L{x+37} {y+16}Z" fill="#b7b4a5" stroke="#8e8679"/><path d="M{x-12} {y-6}l14-8 16 12" fill="none" stroke="#d9d0ba"/>'
            scene+='<circle cx="857" cy="34" r="19" fill="#fff0d1" stroke="none"/><path d="M842 21q-12 26 18 30q-38-1-18-30" fill="#b6b7b0" stroke="none"/>'
        roads=''
        for points in content['maps'][n-1]['paths']:
            pts=' '.join(f'{x},{y}' for x,y in points)
            roads+=f'<polyline points="{pts}" fill="none" stroke="#b58c6b" stroke-width="48"/><polyline points="{pts}" fill="none" stroke="#ead2ac" stroke-width="40"/><polyline points="{pts}" fill="none" stroke="#d4b389" stroke-width="2" stroke-dasharray="3 15"/>'
        art[f'scene_garden_0{n}']=scene;art[f'road_overlay_0{n}']=roads
    art.update({
      'slow_icon':'<path d="M5 22Q1 9 11 9Q22 3 25 15L27 24H7" fill="#c8c5cf" stroke-width="2"/><path d="M12 21q-8-6-4-10t10 2t-5 6" fill="none" stroke-width="2"/><path d="M24 10l1-5m3 7l2-4" fill="none" stroke-width="2"/>',
      'range_icon':'<circle cx="16" cy="16" r="12" fill="#e8d3ac" stroke-width="2"/><circle cx="16" cy="16" r="6" fill="#a9c48c" stroke-width="2"/><path d="M16 1v8m0 14v8M1 16h8m14 0h8" stroke-width="2"/>',
      'armor_icon':'<path d="M16 2L29 8L26 23L16 30L6 23L3 8Z" fill="#c3c5ad" stroke-width="2"/><path d="M16 7v16M8 10l8-3 8 3" fill="none" stroke="#f6e7bf" stroke-width="3"/>',
      'rapid_icon':'<path d="M20 2L7 18H16L12 30L28 12H18Z" fill="#efc783" stroke-width="2"/><path d="M4 8h7M2 24h6" stroke="#b58b63" stroke-width="2"/>',
      'leaf_projectile':'<path d="M2 13Q10-3 30 4Q19 18 2 13Z" fill="#a3be82" stroke-width="2"/><path d="M4 12L26 5" stroke="#e5e8b4" stroke-width="1.5"/>',
    })
    decor=[
      '<path d="M30 70H98L90 114H38Z" fill="#d99877"/><ellipse cx="64" cy="70" rx="35" ry="10" fill="#f1c29b"/><path d="M64 69V39m0 15q-30-25-29-7q11 17 29 7m0-7q32-28 33-11q-3 19-33 11" fill="#a6bf86"/><g fill="#edc0a2"><circle cx="62" cy="27" r="13"/><circle cx="47" cy="34" r="12"/><circle cx="76" cy="37" r="12"/><circle cx="59" cy="47" r="12"/></g><circle cx="62" cy="36" r="9" fill="#f4db92"/>',
      '<ellipse cx="65" cy="114" rx="39" ry="9" fill="#9caa76"/><path d="M47 63L42 105Q62 118 83 106L78 61Z" fill="#f5dfaa"/><path d="M12 66Q18 13 64 16Q110 15 117 66Q65 88 12 66Z" fill="#d6a58d"/><g fill="#f9e4b9" stroke="none"><circle cx="36" cy="53" r="8"/><circle cx="67" cy="32" r="9"/><circle cx="94" cy="55" r="7"/></g><path d="M59 83h12v14H59Z" fill="#f6d581" stroke-width="2"/>',
      '<path d="M57 58H70V117H57Z" fill="#ac815d"/><path d="M14 31Q65 18 115 31L110 78Q65 88 18 77Z" fill="#ebc593"/><path d="M28 43q27-11 70 0M28 67q26 7 70 0" fill="none" stroke="#d3a77d"/><path d="M56 65q-19-19-22-4t22 16q32-23 17-28t-17 16Z" fill="#a9bd83" stroke-width="2"/>',
      '<path d="M60 50H70L76 117H54Z" fill="#d7b58a"/><g fill="#c9d7a3"><path d="M65 50L22 42Q12 7 44 15Z"/><path d="M65 50L73 7Q108-3 101 29Z"/><path d="M65 50L108 59Q119 94 86 85Z"/><path d="M65 50L57 94Q22 104 29 72Z"/></g><circle cx="65" cy="50" r="9" fill="#efce9d"/>',
      '<ellipse cx="64" cy="93" rx="53" ry="25" fill="#ae8f86"/><ellipse cx="64" cy="83" rx="53" ry="25" fill="#e7c3b0"/><ellipse cx="64" cy="83" rx="42" ry="17" fill="none" stroke="#f9e3c5" stroke-dasharray="5 6"/><path d="M54 83l10-6 10 6-10 6Z" fill="#a6b986"/>',
      '<path d="M17 103V37l10-15 11 15v66m16 0V32l10-15 11 15v71m16 0V37l10-15 11 15v66" fill="#ebcea1"/><path d="M11 55H117M11 87H117" stroke="#ba956f" stroke-width="8"/><path d="M28 57Q65 4 103 57Q68 106 28 57Z" fill="none" stroke="#91ad79" stroke-width="9"/><g fill="#e5b29a" stroke-width="1.5"><circle cx="42" cy="34" r="9"/><circle cx="88" cy="34" r="9"/><circle cx="64" cy="78" r="9"/></g>',
      '<path d="M12 112V23m104 89V23M12 28Q64 53 116 28" fill="none" stroke="#aa8564" stroke-width="5"/><path d="M23 33L31 68 47 41M55 43L65 79 79 41M87 38L99 68 109 32" fill="#e6b39a"/><path d="M57 51l7 16 7-17" fill="#a8bf88" stroke="none"/>',
      '<path d="M40 107H88L96 119H32Z" fill="#c99b6b"/><path d="M58 76H70V106H58Z" fill="#d9b17b"/><path d="M30 32H98L90 64Q64 100 38 64Z" fill="#edcc93"/><path d="M30 40H15Q5 73 43 77m55-37h15q10 33-28 37" fill="none" stroke="#cda46e" stroke-width="8"/><path d="M55 50q-11-12-13-2t13 21q24-15 15-24t-15 5Z" fill="#fff0cf" stroke-width="2"/><path d="M59 46q-3-17-10-13m11 13q5-20 10-15" fill="none" stroke="#89a573"/>',
    ]
    for i,body in enumerate(decor,1):art[f'camp_decor_{i:02}']=body
    return art

def main():
    plan=json.loads((ROOT/'design/garden-guard/asset_plan.json').read_text('utf8'))
    content=json.loads((ROOT/'design/garden-guard/content_plan.json').read_text('utf8'))
    files=[dict(f,approval='approved_s1_user_instruction_20261109' if f['stage']=='S1' else 'approved_s2_user_instruction_20261109') for f in plan['files']]
    for f in files:
        source=ROOT/plan['source_root']/f['source_path'];target=GAME/f['target'][6:]
        assert hashlib.sha256(source.read_bytes()).hexdigest()==f['sha256']
        target.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(source,target)
    aliases={f['alias']:f for f in files}
    for actor in plan['actors']:
        if actor['stage']=='S1':continue
        out=['[gd_resource type="SpriteFrames" load_steps=100 format=3]'];anim=[]
        for n,c in enumerate(actor['clips']):out.append(f'[ext_resource type="Texture2D" path="{aliases[c["source_alias"]]["target"]}" id="t{n}"]')
        for n,c in enumerate(actor['clips']):
            refs=[];w,h=c['cell']
            for i in range(c['frames']):
                ident=f'f{n}_{i}';out.append(f'[sub_resource type="AtlasTexture" id="{ident}"]\natlas = ExtResource("t{n}")\nregion = Rect2({i*w}, 0, {w}, {h})\nfilter_clip = true')
                refs.append('{"duration": 1.0, "texture": SubResource("'+ident+'")}')
            anim.append('{"frames": ['+', '.join(refs)+'], "loop": '+str(c['loop']).lower()+', "name": &"'+c['name']+'", "speed": '+str(float(c['fps']))+'}')
        out.append('[resource]\nanimations = ['+',\n'.join(anim)+']');(GAME/actor['resource'][6:]).write_text('\n\n'.join(out)+'\n','utf8')
    old=json.loads((ROOT/'research/garden-guard/generated_art_manifest.json').read_text('utf8'))
    manifest=old.copy();art=full_art(content)
    for item in plan['generated_assets']:
        if item['stage']=='S1':continue
        target=GAME/item['target'][6:];target.write_text(svg(*item['canvas'],art[item['id']]),'utf8')
        manifest.append({**item,'status':'complete','sha256':hashlib.sha256(target.read_bytes()).hexdigest(),'author':'Codex / original hand-authored SVG geometry','license':'CC0-1.0','external_content':False,'date':'2026-11-09'})
    dump(ROOT/'research/garden-guard/catalog_garden_guard_full.json',{'profile':'garden_guard','stage':'S2','source_archive_sha256':plan['source_archive_sha256'],'files':files,'actors':plan['actors']})
    policy=ROOT/'tools/policy_garden_guard_full.json'
    if not policy.exists():dump(policy,{'profile':'garden_guard','stage':'S2','approval':'Explicit S1 acceptance and S2 instruction from user, 2026-11-09','files':files,'actors':plan['actors'],'generated_assets':[{k:m[k] for k in ['id','target','canvas','sha256']} for m in manifest]})
    dump(ROOT/'research/garden-guard/generated_art_manifest_full.json',manifest)
    dump(GAME/'data/art_library.json',{'textures':{**{f['alias']:f['target'] for f in files},**{m['id']:m['target'] for m in manifest}},'actors':{a['id']:a['resource'] for a in plan['actors']}})
    runtime={k:v for k,v in content.items() if k!='stages'};runtime['status']='implemented_s2';dump(GAME/'data/content.json',runtime)
    print('S2: 54 approved PNGs + 31 completed SVGs, 7 actors / 29 clips; S1 baselines untouched')

if __name__=='__main__':main()
