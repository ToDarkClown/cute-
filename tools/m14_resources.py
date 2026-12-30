"""Build ONLY signed, offline-derived player data for M14. No Godot/user directory access."""
from pathlib import Path
from hashlib import sha256
import argparse,csv,collections,functools,gzip,io,json,re,struct,zlib,wave
ROOT=Path(__file__).resolve().parents[1]; GAME=ROOT/'game'; OLD=GAME/'tests'; OUT=GAME/'data/m14'
DOC=ROOT/'design/garden-guard/m14/evidence'; M13=GAME/'data/m13'; REVIEW=ROOT/'design/garden-guard/m13-review'
PREFIX='res://data/m14/runtime/'
def canon(x):return json.dumps(x,ensure_ascii=False,sort_keys=True,separators=(',',':'),allow_nan=False).encode()
def read(p):return json.loads(p.read_bytes())
def h(b):return sha256(b).hexdigest()
def gz(b):
    f=io.BytesIO()
    with gzip.GzipFile(fileobj=f,mode='wb',filename='',mtime=0,compresslevel=6) as g:g.write(b)
    return f.getvalue()
def rewrite(o):
    if isinstance(o,str):
        if o.startswith('res://tests/m32_home_art/') and o.endswith('.png'):return o.replace('res://tests/m32_home_art/','res://data/m14/homes/')[:-4]+'.bin'
        return o.replace('res://tests/',PREFIX)
    if isinstance(o,list):return [rewrite(v) for v in o]
    if isinstance(o,dict):return {k:rewrite(v) for k,v in o.items() if k not in {'source_frames'} and not(k=='source_path' and isinstance(v,str) and (v.startswith(('design/','tools/','res://data/campaign_s7/'))))}
    return o
class Builder:
    def __init__(self,write,m16=False,m16r=False):
        self.m16=m16 or m16r;self.m16r=m16r;self.write=write;self.whitelist={};self.witness={};self.runtime={};self.maps={};self.homes={};self.world_edges=set();self.options={}
    def sync(self,p,b):
        if p.is_file() and p.read_bytes()==b:return
        if not self.write:raise ValueError('resource absent or differs: '+str(p))
        p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(b)
    def emit(self,p,b,kind,src=None):
        self.sync(p,b);path='res://'+p.relative_to(GAME).as_posix()
        meta={'path':path,'sha256':h(b),'bytes':len(b),'kind':kind}
        if path in self.whitelist and self.whitelist[path]!=meta:raise ValueError(path)
        self.whitelist[path]=meta
        if src is not None:self.witness[path]={'file':src.relative_to(ROOT).as_posix(),'sha256':h(src.read_bytes())}
        return meta
    def asset(self,name,data=None,kind='runtime'):
        p=OLD/name
        if '..' in Path(name).parts or p.resolve().is_relative_to(OLD.resolve()) is False:raise ValueError(name)
        b=p.read_bytes() if data is None else data
        meta=self.emit(OUT/'runtime'/name,b,kind,p);self.runtime[name]=meta
        # Retain accepted import settings verbatim; change only resource path + UID.
        # These sidecars are IMPORT inputs, not development files to ship inside the pack.
        side=p.with_suffix(p.suffix+'.import')
        if side.is_file() and p.suffix in ('.png','.svg','.wav','.ogg','.mp3'):
            from hashlib import md5
            src='res://tests/'+name;dst=meta['path']
            a=side.read_text('utf-8'); u='uid://'+''.join(chr(97+int(x,16)) for x in ('1'+h(dst.encode())[:10]))
            old=md5(src.encode()).hexdigest();new=md5(dst.encode()).hexdigest()
            out=re.sub(r'(?m)^uid="uid://[a-z0-9]+"$', 'uid="'+u+'"',a.replace(src,dst).replace(old,new))
            if '[params]' not in out or ('.godot/imported/' in out and new not in out) or src in out:raise ValueError(('import remap',name))
            fp=OUT/'runtime'/(name+'.import');self.sync(fp,out.encode('utf8'))
            self.options[dst]={'path':dst+'.import','sha256':h(fp.read_bytes()),'bytes':fp.stat().st_size,'uid':u,'params_sha256':h(out[out.index('[params]'):].encode())}
    def raw_wav(self,name,kind):
        # Player loaders need original PCM frames; Godot import normally replaces
        # a WAV with a compressed .sample. Preserve the accepted bytes under a
        # transport-only extension and sign them like every other player file.
        p=OLD/name
        if '..' in Path(name).parts or not p.resolve().is_relative_to(OLD.resolve()) or p.suffix!='.wav':raise ValueError(name)
        b=p.read_bytes()
        with wave.open(io.BytesIO(b),'rb') as f:
            if (f.getnchannels(),f.getsampwidth(),f.getframerate(),f.getcomptype())!=(1,2,24000,'NONE'):raise ValueError('invalid original PCM '+name)
            pcm=f.readframes(f.getnframes())
        if name=='m11_fx_audio/one_shots.wav':
            manifest=read(p.with_name('manifest.json'))
            if manifest['pcm_sha256']!=h(pcm) or manifest['sample_rate']!=24000 or len(manifest['clips'])!=31:raise ValueError('original bank did not match M11 manifest')
            if any(int(c['start'])<0 or int(c['frames'])<=0 or 2*(int(c['start'])+int(c['frames']))>len(pcm) for c in manifest['clips'].values()):raise ValueError('bank clip bounds')
        self.runtime[name]=self.emit((OUT/'runtime'/name).with_suffix('.bin'),b,kind,p)
    def make_forms(self):
        groups={'m8_forms':16,'m12_forms':4,'m12_forms_v2':12}
        sources={g:read(OLD/g/'manifest.json') for g in groups}
        observed=collections.Counter();self.formlog={}; kept={g:{} for g in groups}
        for key,base in sorted(sources['m8_forms']['forms'].items()):
            actor=base['actor'];folder='m12_forms_v2' if actor in {'bigmouth','fog','mushroom'} else 'm12_forms' if actor=='bell' else 'm8_forms'
            entry=sources[folder]['forms'][key];observed[folder]+=1
            # Only gameplay and approved pose geometry, not creator work paths or scripts.
            shape={k:v for k,v in entry.items() if k in {'actor','tier','clips','cell','route','name','attack_origin','foot','foot_anchor','hit_anchor','idle_alpha_bounds','idle_opaque_pixels','native_right','pose_destination_boxes','portrait_texture','pose_labels'}}
            clips=entry['clips'];self.formlog[key]={'folder':folder,'clips':{}}
            if not {'idle','attack','death'}<=set(clips):raise ValueError(key)
            for pose,x in clips.items():
                n=x['path'].removeprefix('res://tests/');b=(OLD/n).read_bytes()
                if not n.startswith(folder+'/') or h(b)!=x['sha256'] or struct.unpack('>II',b[16:24])!=(entry['cell'][0]*x['frames'],entry['cell'][1]):raise ValueError((key,pose))
                self.asset(n,b,'form-atlas');self.formlog[key]['clips'][pose]=h(b)
            if entry.get('portrait_texture'):
                n=entry['portrait_texture'].removeprefix('res://tests/');b=(OLD/n).read_bytes()
                if entry.get('portrait_texture_sha256',h(b))!=h(b):raise ValueError(n)
                self.asset(n,b,'form-portrait')
            kept[folder][key]=rewrite(shape)
        if dict(observed)!=groups:raise ValueError(observed)
        for folder, forms in kept.items():
            m=sources[folder];root={k:v for k,v in m.items() if k in ('schema','version')};root['forms']=forms
            self.asset(folder+'/manifest.json',canon(root),'form-registry')
    def make_runtime(self):
        self.make_forms()
        # Enumerate each approved atlas name in B2 business metadata; no folder wildcard.
        art=read(OLD/'m3c_art/index.json')
        for key in sorted(art['assets']):
            n='m3c_art/'+key+'.png';p=OLD/n; b=p.read_bytes();r=art['assets'][key]
            if struct.unpack('>II',b[16:24])!=(r['width'],r['height']):raise ValueError(n)
            self.asset(n,b,'B2-render')
        self.asset('m3c_art/index.json',canon(rewrite(art)),'B2-registry')
        for name in ('campaign_codex/index.json','campaign_codex/m11_index.json','campaign_codex/notes.json','m11_fx_audio/manifest.json','m12_theme_index.json','m67_growth.json','m67_plan.json','m45_effective_rules.json','m45_trial_v4_rules.json','m45_v5_growth_rules.json','m45_v5_guard_scale.json','m45_v5_reward_rules.json','m32_home_body_sizes.json'):
            self.asset(name,canon(rewrite(read(OLD/name))),'business-table')
        for name in ('m10_badges/route_badges.svg','m11_fx/attack_atlas.svg','m2_g134_outline.gdshader','m9_evolution_wipe.gdshader','m9_fire/fire_atlas.svg'):
            self.asset(name,kind='effect-resource')
        for name in ('battle_default.png','life_default.png','battle_leaf_mask.png','life_leaf_mask.png','battle_bigmouth_garden.png','life_bigmouth_garden.png','f1_album.png','f1_idle_source.png'):
            self.asset('m12_corgi/'+name,kind='F1-business')
        if self.m16:
            # Explicit M16 user-approved independent life art and wardrobe (old M12 art unchanged).
            for name in ('life_default.png','life_bigmouth_garden.png','life_leaf_mask.png'):
                self.asset('m16_corgi_life/'+name,kind='m16-HD-life')
            for name in ('folded_leaf_cuff.svg','paper_moth.svg'):
                p=GAME/'assets/garden_guard_m16_wardrobe'/name
                b=p.read_bytes()
                meta=self.emit(p,b,'m16-original-wardrobe',p)
                self.runtime['m16_wardrobe/'+name]=meta
                side=p.with_suffix(p.suffix+'.import')
                a=side.read_text('utf8')
                uid=re.search(r'(?m)^uid="(uid://[a-z0-9]+)"$',a)
                if not uid or '[params]' not in a or f'source_file="{meta["path"]}"' not in a:raise ValueError('M16 wardrobe import mismatch '+name)
                self.options[meta['path']]={'path':meta['path']+'.import','sha256':h(side.read_bytes()),'bytes':side.stat().st_size,'uid':uid[1],'params_sha256':h(a[a.index('[params]'):].encode())}
        if self.m16r:
            from m16r_player_delta import art_registration, IMAGES
            approved,errors=art_registration(ROOT)
            if errors or set(approved)!=IMAGES:raise ValueError(('revision art approval',errors))
            folder='m16r_corgi';reg=read(OLD/folder/'manifest.json')
            expected={f'bigmouth_{branch}:{tier}' for branch in ('bump','cover') for tier in (1,2)}
            if set(reg['forms'])!=expected:raise ValueError('M16R exactly four evolved corgi forms')
            observed=set();self.revision_formlog={}
            for key,form in sorted(reg['forms'].items()):
                self.revision_formlog[key]={'folder':folder,'clips':{}}
                if set(form['clips'])!={'idle','strike'}:raise ValueError('M16R dedicated idle/strike clips only')
                for pose,clip in sorted(form['clips'].items()):
                    path=clip['path'].removeprefix('res://tests/');src=OLD/path
                    if src.relative_to(GAME).as_posix() not in approved or path in observed:raise ValueError(('M16R clip outside roster',key,pose,path))
                    b=src.read_bytes();w,k=struct.unpack('>II',b[16:24]);n=int(clip['frames'])
                    if n<2 or w!=128*n or k!=128 or not (0<float(clip['fps'])<=60):raise ValueError(('M16R clip size/count/fps',key,pose))
                    self.asset(path,b,'m16r-corgi-atlas');observed.add(path);self.revision_formlog[key]['clips'][pose]=h(b)
            if {'tests/'+n for n in observed}!=IMAGES:raise ValueError('M16R incomplete atlas registration')
            self.asset(folder+'/manifest.json',canon(rewrite(reg)),'m16r-corgi-registry')
        self.raw_wav('m11_fx_audio/one_shots.wav','raw-effect-wav')
        for name in ('bite.wav','paw.wav'):self.raw_wav('m12_corgi/'+name,'raw-effect-wav')
    def make_homes(self):
        idx=read(M13/'homes/index.json')['inputs'];sizes=read(OLD/'m32_home_body_sizes.json')['skins']
        for n,r in sorted(idx.items()):
            area,skin,face_ext=n.split('/');face=face_ext.split('.')[0];id='s74_landmark_home_'+area+'_'+skin
            source=GAME/r['source'];b=source.read_bytes();meta=read(source.with_name('anchors.json'))[face];dims=sizes[id][face]
            if h(b)!=r['sha256'] or dims!=r['accepted_size'] or h(canon(meta))!=r['anchor_sha256'] or h((M13/'homes'/n).read_bytes())!=r['resource_sha256']:raise ValueError(n)
            tag=self.emit(OUT/'homes'/area/skin/(face+'.bin'),b,'warehouse-png-bytes',source)
            self.homes.setdefault(id,{})[face]={**tag,'measure':meta,'accepted':dims,'area':area,'skin':skin}
        if len(self.homes)!=31 or sum(map(len,self.homes.values()))!=124:raise ValueError('home count')
    def make_maps(self):
        import m12_effective,m11_effective,m10_effective,m9_effective
        # Stable snapshot per invocation. Cache their complete exact witness, not dummy values.
        for mod in (m9_effective,m10_effective,m11_effective,m12_effective):mod._modules=functools.lru_cache(1)(mod._modules)
        from m45_contract import canonical
        catalog=read(M13/'catalog.json')['maps']
        for ix,(gid,reg) in enumerate(sorted(catalog.items()),1):
            old=OLD/'m67_frozen'/(gid+'.json')
            c,p=m12_effective.prepare(read(old),'live',None)
            b=canonical(c);m=M13/'maps'/(gid+'.map.gz')
            if h(b)!=reg['map_sha256'] or gzip.decompress(m.read_bytes())!=b:raise ValueError('map mismatch '+gid)
            if p['m67']['growth_profile']!='live' or p['m67']['progress'] is not None:raise ValueError('non-live '+gid)
            derived=None
            if self.m16r and gid=='G003':
                from m16_tutorial_patch import project
                derived=project(c,p)
            # Remove ONLY prelaunch/developer evidence. Keep every business field and event.
            script_evidence={k:h(canon(p[k]['scripts'])) for k in ('m8','m9','m10','m11','m12')}
            for k in script_evidence:p[k].pop('scripts')
            # Report contains developer C simulations, not part of player's map / inventory.
            p.pop('report',None)
            for section in ('m8','m9','m10','m11','m12'):p[section].pop('producer_sha256',None)
            c['report']={'advantages':c['report']['advantages']}
            # Resolve every literal current map art and BGM to a concrete existing asset.
            for path in set(re.findall(r'res://assets/[^"]+',canon(c).decode())):
                if not (GAME/path[6:]).is_file():raise ValueError(('missing world resource',gid,path))
                self.world_edges.add(path)
            def encoded(obj):
                s=canon(rewrite(obj))
                if b'res://tests/' in s or b'design/garden-guard/' in s or b'tools/' in s or b':\\\\' in s:raise ValueError('unbound test asset or absolute source '+gid)
                return gz(s),len(s)
            cb,cl=encoded(c);pb,pl=encoded(p)
            cm=self.emit(OUT/'levels'/(gid+'.map.bin'),cb,'map-gzip',m)
            pm=self.emit(OUT/'levels'/(gid+'.packet.bin'),pb,'packet-gzip')
            self.witness[pm['path']]={'original_effective_id':p['effective_id'],'script_sets':script_evidence,'map_sha256':reg['map_sha256']}
            self.maps[gid]={'map':dict(cm,expanded=cl),'packet':dict(pm,expanded=pl),'id':gid,'candidate_id':reg['candidate_id'],'name':reg['name'],'kind':reg['kind'],'region':reg['region'],'bgm':reg['bgm'],'waves':reg['waves'],'direct_before_choices':reg['direct_before_choices']}
            if derived is not None:
                self.maps[gid]['waves']=len(derived['counts'])
                self.maps[gid]['direct_before_choices']=sum(derived['counts'])
                self.witness[pm['path']].update(original_effective_id=derived['original_effective_id'],tutorial_derived_id=p['effective_id'],tutorial_queue_sha256=derived['queue_sha256'])
            if ix%25==0:print('compiled',ix,flush=True)
        if len(catalog)!=300:raise ValueError('maps count')
