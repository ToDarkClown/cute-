"""Garden Guard's independent, fail-closed S1 asset profile."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET

from check_assets import Checker, IMAGE_SUFFIXES, TEXT_SUFFIXES, exact_file, image_metadata, sha, engine_errors


class GardenChecker(Checker):
    def __init__(self, root, stage='S2'):
        super().__init__(root)
        self.stage = stage

    def check_profile(self):
        suffix='_full' if self.stage=='S2' else ''
        policy = self.load('tools/policy_garden_guard'+suffix+'.json')
        catalog = self.load('research/garden-guard/catalog_garden_guard'+suffix+'.json')
        manifest = self.load('research/garden-guard/generated_art_manifest'+suffix+'.json')
        self.require(policy['files'] == catalog['files'] and policy['actors'] == catalog['actors'], 'profile_drift', 'Actual catalog differs from frozen approval')
        plan = self.load('design/garden-guard/asset_plan.json')
        planned = {f['alias']: f for f in plan['files'] if self.stage=='S2' or f['stage'] == 'S1'}
        pngs,svgs,actors,clips=(54,31,7,29) if self.stage=='S2' else (44,14,5,21)
        self.require(len(policy['files']) == pngs and len(manifest) == svgs, 'counts',f'{self.stage}: expected {pngs} PNG and {svgs} SVG')
        self.require(len(policy['actors']) == actors and sum(len(a['clips']) for a in policy['actors']) == clips, 'animation_count', 'Actor/clip count mismatch')
        approved = {}
        for f in policy['files']:
            target = f['target'][6:]
            self.require(f['alias'] in planned, 'unplanned', f['alias'])
            for key in ['source_path', 'target', 'width', 'height', 'sha256']:
                self.require(f[key] == planned[f['alias']][key], 'approval_fact', f'{f["alias"]}: {key}')
            source = exact_file(self.root, 'research/brown-bunny/assets/BunnyPopulationSprites/' + f['source_path'])
            data = source.read_bytes()
            self.require(sha(data) == f['sha256'], 'source_hash', f['source_path'])
            self.require(image_metadata(data) == (f['width'], f['height'], 1), 'source_canvas', f['source_path'])
            approved[target] = f['sha256']
        frozen_art = {f['id']: f for f in policy['generated_assets']}
        for f in manifest:
            self.require(f['status'] == 'complete' and f['sha256'], 'unfinished_art', f['id'])
            self.require({k:f[k] for k in ['id','target','canvas','sha256']} == frozen_art.get(f['id']), 'art_drift', f['id'])
            target = f['target'][6:]
            source = exact_file(self.root/'game', target)
            self.require(sha(source.read_bytes()) == f['sha256'], 'generated_hash', target)
            element = ET.fromstring(source.read_text('utf8'))
            self.require([int(element.attrib['width']),int(element.attrib['height'])] == f['canvas'], 'generated_canvas', target)
            self.require(not any(e.tag.endswith('text') for e in element.iter()), 'art_placeholder', target)
            approved[target] = f['sha256']
        self.policy = policy
        self.stages['garden_guard_profile'] = {'status':'checked','source_pngs':pngs,'original_svgs':svgs,'actors':actors,'animations':clips}
        return approved

    def check_new_game(self, approved, require_game, godot):
        game = self.root/'game'
        if not (game/'project.godot').is_file():
            self.stages['game'] = {'status':'not_checked','reason':'No game/project.godot'}
            if require_game: self.error('game_missing','game/project.godot is required')
            return
        refs = set()
        files = [p for p in game.rglob('*') if p.is_file() and '.godot' not in p.relative_to(game).parts]
        for p in files:
            relative = p.relative_to(game).as_posix()
            if p.suffix.lower() in IMAGE_SUFFIXES:
                self.require(relative in approved, 'unregistered_image', relative)
                if relative in approved: self.require(sha(p.read_bytes()) == approved[relative], 'deployed_hash',relative)
            if p.suffix.lower() in TEXT_SUFFIXES | {'.json'}:
                text = p.read_text('utf8')
                self.require(not re.search(r'(?:["\s][A-Za-z]:[\\/]|research/|\.\./)',text), 'external_path',relative)
                for path in re.findall(r'"(res://[^"\n]+)"',text):
                    if '%' in path: continue
                    if path.endswith(('.wav/','.png/')): continue
                    # Dynamic audio prefixes are reviewed separately below.
                    if path in ['res://assets/audio/']: continue
                    try: exact_file(game,path[6:])
                    except ValueError as exc: self.error('missing_reference',exc)
                    refs.add(path[6:])
        for path in approved:
            self.require(path in refs, 'missing_art_reference', path)
            self.require((game/path).is_file(), 'missing_deployment',path)
        library = self.load('game/data/art_library.json')
        expected_aliases = {f['alias']: f['target'] for f in self.policy['files']}
        expected_aliases.update({f['id']: f['target'] for f in self.policy['generated_assets']})
        self.require(library['textures'] == expected_aliases, 'alias_mapping','ArtLibrary alias mismatch')
        self.require(library['actors'] == {a['id']:a['resource'] for a in self.policy['actors']},'actor_mapping','Wrong actor resource')
        content=self.load('game/data/content.json')
        plan=self.load('design/garden-guard/content_plan.json')
        for key in ['guardians','enemies','upgrades','crops']:
            self.require(content[key] == [d for d in plan[key] if self.stage=='S2' or d['stage']=='S1'],'content_drift',key)
        self.require(content['maps']==(plan['maps'] if self.stage=='S2' else [plan['maps'][0]]) and content['levels']==(plan['levels'] if self.stage=='S2' else [plan['levels'][0]]),'content_drift','Map/level must match reviewed plan')
        # Every still-image alias must be used by real view code; clips by shared actor view.
        source_code = '\n'.join(p.read_text('utf8') for p in files if p.suffix=='.gd')
        for alias in expected_aliases:
            if alias.startswith('gg_') and alias!='gg_heal_particle': continue
            self.require(('"'+alias+'"') in source_code,'unused_alias',alias)
        for f in self.load('research/garden-guard/audio_manifest.json'):
            self.require(sha(exact_file(game,f['path'][6:]).read_bytes()) == f['sha256'],'audio_hash',f['path'])
        self.require(exact_file(game,'assets/fonts/noto_sans_cjk_sc_regular.otf').read_bytes() == exact_file(self.root,'research/shared-assets/fonts/noto_sans_cjk_sc_regular.otf').read_bytes(),'font_hash','Font changed')
        self.stages['game'] = {'status':'checked','images':len(approved),'literal_references':len(refs)}
        if self.errors: return
        binary = godot or os.environ.get('GODOT_BIN') or shutil.which('godot')
        if not binary: self.error('godot_missing','Engine inspection is required'); return
        scratch_root = self.root/'tmp/checks/garden_guard'; scratch_root.mkdir(parents=True,exist_ok=True)
        scratch = Path(tempfile.mkdtemp(prefix='run-', dir=scratch_root))
        expected = []
        aliases = {f['alias']:f for f in self.policy['files']}
        for actor in self.policy['actors']:
            for clip in actor['clips']:
                w,h = clip['cell']
                expected.append({'resource':actor['resource'],'name':clip['name'],'fps_initial':clip['fps'],'loop':clip['loop'],'frames':[{'source':aliases[clip['source_alias']]['target'],'region':[i*w,0,w,h]} for i in range(clip['frames'])]})
        config = scratch/'expected.json'; report = scratch/'godot.json'
        config.write_text(json.dumps(expected),'utf8')
        for stage, args in [
            ('import',['--editor','--import','--','--test-user']),
            ('inspect',['--script',str(self.root/'tools/check_godot_assets.gd'),'--',str(config),str(report),'--test-user']),
            ('runtime',['--quit-after','8','--','--preview','--test-user'])]:
            engine_env = dict(os.environ)
            for variable in ['APPDATA','LOCALAPPDATA','TEMP','TMP']:
                directory = scratch/stage/variable.lower(); directory.mkdir(parents=True)
                engine_env[variable] = str(directory)
            command = [binary,'--headless','--path',str(game),'--log-file',str(scratch/(stage+'.log')),*args]
            result = subprocess.run(command,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=90,env=engine_env)
            fatal, notes = engine_errors(result.stdout+result.stderr)
            for error in fatal: self.error('godot_execution',error)
            if result.returncode: self.error('godot_exit',result.returncode)
        if not report.exists(): self.error('godot_report','No fresh engine report'); return
        result = json.loads(report.read_text('utf8'))
        for error in result['errors']: self.error('godot_resource',error)
        self.stages['godot'] = {'status':'checked','animations':result['animations_checked'],'frames':result['frames_checked']}

    def run(self, require_game=False, godot=None):
        # Run immutable original-package and legacy audit independently, without pointing
        # the old game checker at the new game's deliberate additional assets.
        try:
            self.check_sources(); self.check_document()
            approved = self.check_profile()
            if not self.errors: self.check_new_game(approved,require_game,godot)
        except (OSError,ValueError,KeyError,TypeError,IndexError,subprocess.TimeoutExpired) as exc:
            self.error('garden_guard',str(exc))
        return {'ok':not self.errors,'profile':'garden_guard','stage':self.stage,'stages':self.stages,'errors':self.errors,'limits':['Literal reference coverage plus code audit; actual visual/input/gameplay/export acceptance is recorded separately.']}
