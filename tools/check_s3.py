"""Independent S3 approval profile; S1 and S2 checks remain unchanged."""
import json
import os
import re
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path
from check_garden_guard import GardenChecker
from studio_guard import ImportStalled, run_guarded
from check_assets import IMAGE_SUFFIXES, TEXT_SUFFIXES, exact_file, image_metadata, sha, engine_errors

class S3Checker(GardenChecker):
    def __init__(self,root): super().__init__(root,'S3')

    def check_profile(self):
        # Reuse the frozen S2 audit against its source facts before adding anything.
        self.stage='S2';approved=super().check_profile();self.stage='S3'
        base=self.policy
        policy=self.load('tools/policy_garden_guard_s3.json')
        catalog=self.load('research/garden-guard/catalog_garden_guard_s3.json')
        manifest=self.load('research/garden-guard/generated_art_manifest_s3.json')
        plan=self.load('design/garden-guard/s3_plan.json')
        self.require(policy['files']==base['files'] and policy['actors'][:7]==base['actors'],'s2_inheritance','S2 files/actors must be inherited exactly')
        self.require(policy['files']==catalog['files'] and policy['actors']==catalog['actors'] and policy['effects']==catalog['effects'],'profile_drift','S3 catalog differs from sealed policy')
        frozen={x['id']:x for x in policy['generated_assets']}
        self.require(len(manifest)==56 and len(policy['actors'])==9 and len(policy['effects'])==2,'counts','S3 must have 54 source PNG + 56 original assets, 9 actors and 2 effects')
        old_manifest=self.load('research/garden-guard/generated_art_manifest_full.json')
        self.require(manifest[:31]==old_manifest,'s2_inheritance','S2 art manifest must remain exact')
        planned={x['id']:x for x in plan['images_added']}
        self.require({x['id'] for x in manifest[31:]}==set(planned),'unplanned','S3 image IDs mismatch')
        pngs=0
        for item in manifest:
            self.require(item.get('status')=='complete' and bool(item.get('sha256')),'unfinished_art',item['id'])
            self.require({k:item[k] for k in ['id','target','canvas','sha256']}==frozen.get(item['id']),'art_drift',item['id'])
            p=exact_file(self.root/'game',item['target'][6:]);raw=p.read_bytes()
            self.require(sha(raw)==item['sha256'],'generated_hash',item['id'])
            if item['id'] in planned:
                for key in ['target','canvas']:self.require(item[key]==planned[item['id']][key],'approval_fact',item['id']+' '+key)
                self.require(bool(item.get('provenance')) and bool(item.get('license')),'art_provenance',item['id'])
            if p.suffix=='.svg':
                root=ET.fromstring(raw);size=[int(root.attrib['width']),int(root.attrib['height'])]
                self.require(not any(e.tag.endswith('text') for e in root.iter()),'art_placeholder',item['id'])
            else:
                pngs+=1;w,h,frames=image_metadata(raw);size=[w,h];self.require(frames==1,'preview_import',item['id'])
            self.require(size==item['canvas'],'generated_canvas',item['id'])
            approved[item['target'][6:]]=item['sha256']
        self.require(pngs==14 and len(approved)==110,'counts','14 new PNG + 11 new SVG required')
        self.require(policy['actors'][7:]==plan['actors_added'],'animation_mapping','New actor spec differs from plan')
        self.require(policy['effects']==plan['effects_added'],'effect_mapping','Effect spec differs from plan')
        for path,digest in policy['inherited_audit_sha256'].items():
            self.require(sha(exact_file(self.root,path).read_bytes())==digest,'s2_audit_drift',path)
        for path,digest in policy['frozen_s2_runtime'].items():
            self.require(sha(exact_file(self.root,path).read_bytes())==digest,'s2_runtime_drift',path)
        for entry in policy['provenance_files']:
            self.require(sha(exact_file(self.root,entry['path']).read_bytes())==entry['sha256'],'provenance_drift',entry['path'])
        self.policy=policy
        self.stages['garden_guard_profile']={'status':'checked','source_pngs':54,'original_pngs':14,'original_svgs':42,'images':110,'actors':9,'effects':2,'animations':39,'frames':115}
        return approved

    def check_new_game(self,approved,require_game,godot):
        game=self.root/'game'
        if not (game/'project.godot').is_file():
            self.stages['game']={'status':'not_checked','reason':'No project'}
            if require_game:self.error('game_missing','S3 project required')
            return
        refs=set();files=[p for p in game.rglob('*') if p.is_file() and '.godot' not in p.relative_to(game).parts]
        for p in files:
            relative=p.relative_to(game).as_posix()
            if p.suffix.lower() in IMAGE_SUFFIXES:
                self.require(relative in approved,'unregistered_image',relative)
                if relative in approved:self.require(sha(p.read_bytes())==approved[relative],'deployed_hash',relative)
            if p.suffix.lower() in TEXT_SUFFIXES|{'.json'}:
                text=p.read_text('utf-8-sig')
                self.require(not re.search(r'(?:["\s][A-Za-z]:[\\/]|research/|\.\./)',text),'external_path',relative)
                for path in re.findall(r'"(res://[^"\n]+)"',text):
                    if '%' in path or path in ['res://assets/audio/'] or path.endswith(('.png/','.wav/','/s3/','/garden_guard/')):continue
                    try:exact_file(game,path[6:])
                    except ValueError as exc:self.error('missing_reference',str(exc))
                    refs.add(path[6:])
        for path in approved:self.require(path in refs,'missing_art_reference',path)
        library=self.load('game/data/art_library.json')
        aliases={f['alias']:f['target'] for f in self.policy['files']}
        aliases.update({f['id']:f['target'] for f in self.policy['generated_assets']})
        self.require(library['textures']==aliases,'alias_mapping','S3 textures differ from approval')
        self.require(library['actors']=={a['id']:a['resource'] for a in self.policy['actors']},'actor_mapping','S3 actors mismatch')
        self.require(library['effects']=={Path(e['resource']).stem:e['resource'] for e in self.policy['effects']},'effect_mapping','S3 effect resource mismatch')
        self.require(sha((game/'data/content.json').read_bytes())==self.policy['runtime_content_sha256'],'content_drift','S3 runtime content differs from reviewed build')
        source='\n'.join(p.read_text('utf-8-sig') for p in files if p.suffix=='.gd')
        for marker in ['s3_spore_projectile','s3_haste_mark','s3_root_ready','s3_pod_ready','s3_facility_socket','s3_desktop_island','fx_spore_burst','fx_bell_wave','s3_badge_c01']:
            self.require('"'+marker+'"' in source,'unused_alias',marker)
        for sound in self.load('research/garden-guard/audio_manifest_s3.json'):
            self.require(sha(exact_file(game,sound['path'][6:]).read_bytes())==sound['sha256'],'audio_hash',sound['path'])
        self.require(len(list((game/'assets/audio').rglob('*.wav')))==15,'audio_count','15 WAV required')
        self.require(exact_file(game,'assets/fonts/noto_sans_cjk_sc_regular.otf').read_bytes()==exact_file(self.root,'research/shared-assets/fonts/noto_sans_cjk_sc_regular.otf').read_bytes(),'font_hash','Font changed')
        self.stages['game']={'status':'checked','images':len(approved),'literal_references':len(refs)}
        if self.errors:return
        self.inspect_s3(godot or os.environ.get('GODOT_BIN') or shutil.which('godot'),game)

    def inspect_s3(self,binary,game):
        if not binary:self.error('godot_missing','Godot resource check required');return
        scratch_root=self.root/'tmp/checks/s3_assets';scratch_root.mkdir(parents=True,exist_ok=True)
        scratch=Path(tempfile.mkdtemp(prefix='run-',dir=scratch_root))
        aliases={x['alias']:x['target'] for x in self.policy['files']}
        aliases.update({x['id']:x['target'] for x in self.policy['generated_assets']})
        expected=[]
        for actor in self.policy['actors']:
            for clip in actor['clips']:
                w,h=clip['cell']
                order=clip.get('playback_cells', range(clip['frames']))
                durations=clip.get('frame_durations', [1.0]*clip['frames'])
                columns=clip.get('columns',max(order,default=0)+1)
                frames=[{'source':aliases[clip['source_alias']],'region':[cell%columns*w,cell//columns*h,w,h],'duration':duration}
                        for cell,duration in zip(order,durations,strict=True)]
                expected.append({'resource':actor['resource'],'name':clip['name'],'fps_initial':clip['fps'],'loop':clip['loop'],'frames':frames})
        for clip in self.policy['effects']:
            w,h=clip['cell']
            expected.append({'resource':clip['resource'],'name':clip['clip'],'fps_initial':clip['fps'],'loop':clip['loop'],'frames':[{'source':aliases[clip['source_alias']],'region':[i*w,0,w,h]} for i in range(clip['frames'])]})
        config=scratch/'expected.json';report=scratch/'godot.json';config.write_text(json.dumps(expected),'utf8');report.unlink(missing_ok=True)
        notes=[]
        for stage,args in [
            ('import',['--editor','--import','--','--test-user']),
            ('inspect',['--script',str(self.root/'tools/check_godot_assets.gd'),'--',str(config),str(report),'--test-user']),
            ('startup',['--quit-after','8','--','--preview','--qa-all','--test-user'])]:
            env=dict(os.environ)
            for key in ['APPDATA','LOCALAPPDATA','TEMP','TMP']:
                folder=scratch/stage/key.lower();folder.mkdir(parents=True);env[key]=str(folder)
            log_path=scratch/(stage+'.log')
            command=[binary,'--headless','--path',str(game),*args]
            try:
                if stage=='import':
                    # Slow cold scans may outlast a minute; neither a frozen
                    # importer nor endlessly changing log output may run forever.
                    code=run_guarded(command,env=env,logfile=log_path,timeout=300,import_idle=90)
                else:
                    with log_path.open('w',encoding='utf8') as log:
                        code=subprocess.run(command,env=env,stdout=log,stderr=subprocess.STDOUT,timeout=90).returncode
            except ImportStalled as exc:
                self.error('godot_import_stalled',f'{exc}; see {log_path}')
                return
            except subprocess.TimeoutExpired as exc:
                reason='godot_import_hard_timeout' if stage=='import' else 'godot_execution'
                self.error(reason,f'{stage}: {exc}; see {log_path}')
                return
            except (OSError,RuntimeError) as exc:
                self.error('godot_execution',f'{stage}: {exc}; see {log_path}')
                return
            fatal,environment=engine_errors(log_path.read_text('utf8',errors='replace'));notes+=environment
            for error in fatal:self.error('godot_execution',error)
            if code:self.error('godot_exit',code)
            if fatal or code:
                if stage=='inspect' and report.is_file():break
                return
        if not report.exists():self.error('godot_report','No fresh report');return
        result=json.loads(report.read_text('utf8'))
        for error in result['errors']:self.error('godot_resource',error)
        self.stages['godot']={'status':'checked','animations':result['animations_checked'],'frames':result['frames_checked'],'environment_notes':list(set(notes))}
