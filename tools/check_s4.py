"""S4 strict profile, inheriting unchanged S3 source approvals and engine inspection."""
import json,os,re,shutil,xml.etree.ElementTree as ET
from pathlib import Path
from check_s3 import S3Checker
from check_assets import IMAGE_SUFFIXES,TEXT_SUFFIXES,exact_file,image_metadata,sha
class S4Checker(S3Checker):
    def __init__(self,root):super().__init__(root);self.stage='S4'
    def check_profile(self):
        self.stage='S3';approved=super().check_profile();self.stage='S4';base=self.policy
        policy=self.load('tools/policy_garden_guard_s4.json');catalog=self.load('research/garden-guard/catalog_garden_guard_s4.json');manifest=self.load('research/garden-guard/generated_art_manifest_s4.json');plan=self.load('design/garden-guard/s4_plan.json')
        old=self.load('research/garden-guard/generated_art_manifest_s3.json')
        self.require(manifest[:56]==old and len(manifest)==134,'s3_inheritance','S3 manifests must be inherited exactly, then 78 S4 images')
        self.require(policy['files']==base['files'] and policy['actors'][:9]==base['actors'] and policy['effects'][:2]==base['effects'],'s3_inheritance','Frozen S3 actors and effects')
        for k in ['files','actors','effects']:self.require(policy[k]==catalog[k],'profile_drift',k)
        self.require(policy['actors'][9:]==plan['actors_added'] and policy['effects'][2:]==plan['effects_added'],'animation_mapping','S4 clip specs differ from plan')
        facts={x['id']:x for x in policy['generated_assets']};planned={x['id']:x for x in plan['images_added']}
        self.require({x['id'] for x in manifest[56:]}==set(planned),'unplanned','S4 IDs differ')
        pngs=0
        for item in manifest[56:]:
            self.require(item.get('status')=='complete' and bool(item.get('license')) and bool(item.get('provenance')),'unfinished_art',item['id'])
            self.require({k:item[k] for k in ['id','target','canvas','sha256']}==facts.get(item['id']),'art_drift',item['id'])
            for k in ['target','canvas']:self.require(item[k]==planned[item['id']][k],'approval_fact',item['id']+' '+k)
            f=exact_file(self.root/'game',item['target'][6:]);raw=f.read_bytes();self.require(sha(raw)==item['sha256'],'generated_hash',item['id'])
            if f.suffix=='.svg':
                root=ET.fromstring(raw);size=[int(root.attrib['width']),int(root.attrib['height'])];self.require(not any(x.tag.endswith('text') for x in root.iter()),'art_placeholder',item['id'])
            else:
                pngs+=1;w,h,frames=image_metadata(raw);size=[w,h];self.require(frames==1,'preview_import',item['id'])
            self.require(size==item['canvas'],'generated_canvas',item['id']);approved[item['target'][6:]]=item['sha256']
        self.require(pngs==31 and len(approved)==188 and len(policy['actors'])==12 and len(policy['effects'])==7,'counts','188 images; 12 actor+7 effect resources required')
        for group in ['inherited_audit_sha256','frozen_s3_runtime']:
            for path,digest in policy[group].items():self.require(sha(exact_file(self.root,path).read_bytes())==digest,'s3_audit_drift',path)
        for item in policy['provenance_files']:self.require(sha(exact_file(self.root,item['path']).read_bytes())==item['sha256'],'provenance_drift',item['path'])
        self.policy=policy;self.stages['garden_guard_profile']={'status':'checked','images':188,'png':99,'svg':89,'actors':12,'effects':7,'animations':61,'frames':197};return approved
    def check_new_game(self,approved,require_game,godot):
        game=self.root/'game'
        if not (game/'project.godot').is_file():
            self.stages['game']={'status':'not_checked','reason':'No project'}
            if require_game:self.error('game_missing','S4 project required')
            return
        refs=set();files=[p for p in game.rglob('*') if p.is_file() and '.godot' not in p.relative_to(game).parts]
        for p in files:
            relative=p.relative_to(game).as_posix()
            if p.suffix.lower() in IMAGE_SUFFIXES:
                self.require(relative in approved,'unregistered_image',relative)
                if relative in approved:self.require(sha(p.read_bytes())==approved[relative],'deployed_hash',relative)
            if p.suffix.lower() in TEXT_SUFFIXES|{'.json'}:
                text=p.read_text('utf-8-sig');self.require(not re.search(r'(?:["\s][A-Za-z]:[\\/]|research/|\.\./)',text),'external_path',relative)
                for path in re.findall(r'"(res://[^"\n]+)"',text):
                    if '%' in path or path=='res://assets/audio/' or path.endswith(('.png/','.wav/','/s3/','/s4/','/garden_guard/')):continue
                    try:exact_file(game,path[6:])
                    except ValueError as exc:self.error('missing_reference',str(exc))
                    refs.add(path[6:])
        for path in approved:self.require(path in refs,'missing_art_reference',path)
        library=self.load('game/data/art_library.json');aliases={x['alias']:x['target'] for x in self.policy['files']};aliases.update({x['id']:x['target'] for x in self.policy['generated_assets']})
        self.require(library['textures']==aliases,'alias_mapping','S4 textures differ from approval')
        self.require(library['actors']=={a['id']:a['resource'] for a in self.policy['actors']},'actor_mapping','S4 actor mapping')
        self.require(library['effects']=={Path(e['resource']).stem:e['resource'] for e in self.policy['effects']},'effect_mapping','S4 effect mapping')
        self.require(sha((game/'data/content.json').read_bytes())==self.policy['runtime_content_sha256'],'content_drift','S4 runtime content differs')
        self.require(sha((game/'data/s4_rules.json').read_bytes())==self.policy['rules_sha256'],'content_drift','S4 rule data differs')
        rules=self.load('game/data/s4_rules.json');self.require(rules==self.load('design/garden-guard/s4_plan.json'),'rule_drift','Runtime plan does not match frozen design')
        self.require(library['actors'].get('sprout_slime')==self.load('design/garden-guard/s4_plan.json')['actors_added'][0]['resource'],'derived_actor','Parent resource mapping')
        content=self.load('game/data/content.json');slimelet=next(e for e in content['enemies'] if e['id']=='slimelet');self.require(slimelet['actor']=='sprout_slime' and slimelet['render_scale']==.55,'derived_actor','Derived child must use parent identity and .55 scale')
        for audio in self.load('research/garden-guard/audio_manifest_s4.json'):self.require(sha(exact_file(game,audio['path'][6:]).read_bytes())==audio['sha256'],'audio_hash',audio['path'])
        self.require(len(list((game/'assets/audio').rglob('*.wav')))==22,'audio_count','22 WAV required')
        self.require(exact_file(game,'assets/fonts/noto_sans_cjk_sc_regular.otf').read_bytes()==exact_file(self.root,'research/shared-assets/fonts/noto_sans_cjk_sc_regular.otf').read_bytes(),'font_hash','Font differs')
        self.stages['game']={'status':'checked','images':len(approved),'literal_references':len(refs)}
        if not self.errors:self.inspect_s3(godot or os.environ.get('GODOT_BIN') or shutil.which('godot'),game)
