"""Package source-bound S5 and verify fresh/S4 saves in extracted standalone EXE."""
import opentracks_release as music
import argparse,json,os,shutil,subprocess,time,zipfile
from pathlib import Path
from export_s3 import ROOT,sources,sha
from run_s5_runtime import GODOT
from check_assets import engine_errors
from license_registry import stage_licenses
def dump(p,v):p.parent.mkdir(parents=True,exist_ok=True);p.write_text(json.dumps(v,ensure_ascii=False,indent=2)+'\n','utf8')
def execute(cmd,env,log,cwd=None):
 r=subprocess.run(cmd,env=env,cwd=cwd,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=90);out=r.stdout+r.stderr;log.write_text(out,'utf8');fatal,notes=engine_errors(out);assert not r.returncode and not fatal,(cmd,out[-4000:]);return notes
def independent(folder,tag):
 root=ROOT/'tmp'/('s5_independent_'+tag+'_'+str(time.time_ns()));root.mkdir(parents=True);env=dict(os.environ)
 checks={}
 for case in ['fresh','s4_migration']:
  for key in ['APPDATA','LOCALAPPDATA','TEMP','TMP']:
   p=root/case/key.lower();p.mkdir(parents=True);env[key]=str(p)
  save=root/case/'appdata/GardenGuardS1/test_garden_guard_s5/save.json'
  music.seed_smoke_receipt(save.parent.parent)
  save.parent.mkdir()
  if case=='s4_migration':original=(ROOT/'tmp/checks/s4_migration_fixture.json').read_bytes();save.write_bytes(original);before=json.loads(original)
  execute([str(folder/'GardenGuard.exe'),'--log-file',str(root/(case+'.log')),'--','--smoke-test','--test-user'],env,root/(case+'_console.log'),folder)
  fatal,notes=engine_errors((root/(case+'.log')).read_text('utf8'));assert not fatal,fatal
  state=json.loads(save.read_text('utf8'));assert state['schema_version']==5 and state['save_sequence']>=1
  if case=='fresh':assert state['battle']['ruleset']=='S5' and state['settings']['main_speed_index']==0
  else:
   assert (save.parent/'save.s4-original.json').read_bytes()==original
   assert state['battle']==before['battle'],'S4 business frame changed during upgrade'
   for key in ['supply','cleared','crops','decor']:assert state['profile'][key]==before['profile'][key],key
   for key in ['crop','crop_id','remaining','watered','materials','wishes','claimed','collections','decor_slots']:assert state['camp'][key]==before['camp'][key],key
   assert sum(state['camp']['meals'].values())==0 and not state['camp']['tastes']
  checks[case]={'passed':True,'schema':5,'ruleset':state['battle']['ruleset'],'save_sequence':state['save_sequence'],'s4_original_preserved':case=='s4_migration','environment_notes':notes}
 return checks
def main(fix1=False,fix2=False,fix3=False,fix4=False,fix5=False,fix6=False):
 patched=fix1 or fix2 or fix3 or fix4 or fix5 or fix6
 revision='fix6' if fix6 else 'fix5' if fix5 else 'fix4' if fix4 else 'fix3' if fix3 else 'fix2' if fix2 else 'fix1'
 version='1.3.6' if fix6 else '1.3.5' if fix5 else '1.3.4' if fix4 else '1.3.3' if fix3 else '1.3.2' if fix2 else '1.3.1' if fix1 else '1.3.0'
 release_name='garden_guard_s5_'+revision if patched else 'garden_guard_s5'
 native=ROOT/'tmp/s5_native';receipt=json.loads((native/'export_receipt.json').read_text('utf8'));assert receipt['sources']==sources(),'Source changed since export'
 for name,digest in receipt['binaries'].items():assert sha(native/name)==digest
 suites=['s5_model_test','s5_rules_test','s5_compatibility_test','s5_campaign_test','s5_app_test']
 if patched:suites.append('s5_feedback_test')
 if fix2 or fix3 or fix4 or fix5 or fix6:suites.append('s5_pet_regression_test')
 if fix3 or fix4 or fix5 or fix6:suites.append('s5_usability_test')
 if fix4 or fix5 or fix6:suites.append('s5_window_test')
 if fix5 or fix6:suites.append('s5_polish_test')
 if fix6:suites+=['s5_notice_startup_test','s5_multilane_test']
 if fix6:
  for name in ['s5_startup_checks.json','s5_standalone_startup_checks.json']:
   d=json.loads((ROOT/'tmp/checks'/name).read_text('utf8'));assert d['ok'] and len(d['cases'])==15 and d['sources']==receipt['sources'],name
  assert d['executable_sha256']==receipt['binaries']['GardenGuard.exe']
  assert d['pck_sha256']==receipt['binaries']['GardenGuard.pck']
  assert len(d['native_release_cases'])==10 and all(c['passed'] for c in d['native_release_cases'])
 if fix2:assert json.loads((ROOT/'tmp/checks/s5_native_pet_checks.json').read_text('utf8'))['ok']
 if fix3 or fix4 or fix5 or fix6:assert json.loads((ROOT/'tmp/checks/s5_native_usability_checks.json').read_text('utf8'))['ok']
 if fix5 or fix6:assert json.loads((ROOT/'tmp/checks/s5_native_polish_checks.json').read_text('utf8'))['ok']
 for name in suites:
  d=json.loads((ROOT/'tmp/checks'/(name+'.json')).read_text('utf8'));assert not d['failures'],name
  if name=='s5_campaign_test':assert d['complete'] and d['combinations']==82 and len(d['traces'])==131
 asset=json.loads((ROOT/'tmp/checks/asset_check.json').read_text('utf8'));assert asset['ok'] and asset['stages']['godot']['frames']==689
 assert '\nOK' in (ROOT/'tmp/s5_python_tests.log').read_text('utf8')
 assert 'PASS: rejected life wrong loop' in (ROOT/'tmp/s5_engine_fault_tests.log').read_text('utf8')
 assert 'PASS: rejected S2 wrong loop' in (ROOT/'tmp/s5_legacy_engine_fault_tests.log').read_text('utf8')
 for file in ['s5_frozen_s4_checks.json','s5_frozen_s3_checks.json']:
  assert json.loads((ROOT/'design/garden-guard/validation'/file).read_text('utf8'))
 for name in ['s2_model_regression','s2_app_regression']:assert not json.loads((ROOT/'tmp/checks'/(name+'.json')).read_text('utf8'))['failures']
 frozen={}
 for name in ['garden_guard_s1_windows.zip','garden_guard_full_windows.zip','garden_guard_s3_windows.zip','garden_guard_s4_windows.zip']:
  p=ROOT/'builds'/name;digest=p.with_suffix('.zip.sha256').read_text('ascii').split()[0];assert sha(p)==digest;frozen[name]=digest
 if patched:
  p=ROOT/'builds/garden_guard_s5_windows.zip';digest=p.with_suffix('.zip.sha256').read_text('ascii').split()[0];assert sha(p)==digest;frozen[p.name]=digest
 if fix2 or fix3 or fix4 or fix5 or fix6:
  p=ROOT/'builds/garden_guard_s5_fix1_windows.zip';digest=p.with_suffix('.zip.sha256').read_text('ascii').split()[0];assert sha(p)==digest;frozen[p.name]=digest
 if fix3 or fix4 or fix5 or fix6:
  p=ROOT/'builds/garden_guard_s5_fix2_windows.zip';digest=p.with_suffix('.zip.sha256').read_text('ascii').split()[0];assert sha(p)==digest;frozen[p.name]=digest
 if fix4 or fix5 or fix6:
  p=ROOT/'builds/garden_guard_s5_fix3_windows.zip';digest=p.with_suffix('.zip.sha256').read_text('ascii').split()[0];assert sha(p)==digest;frozen[p.name]=digest
 if fix5 or fix6:
  p=ROOT/'builds/garden_guard_s5_fix4_windows.zip';digest=p.with_suffix('.zip.sha256').read_text('ascii').split()[0];assert sha(p)==digest;frozen[p.name]=digest
 if fix6:
  p=ROOT/'builds/garden_guard_s5_fix5_windows.zip';digest=p.with_suffix('.zip.sha256').read_text('ascii').split()[0];assert sha(p)==digest;frozen[p.name]=digest
 output=ROOT/'builds'/release_name;output.mkdir(parents=True,exist_ok=True)
 music.require_inputs()
 stage_licenses(output)
 for name in receipt['binaries']:shutil.copy2(native/name,output/name)
 music.check_pack(output/'GardenGuard.pck')
 shutil.copy2(native/'export_receipt.json',output/'export_receipt.json')
 licenses=output/'licenses';licenses.mkdir(exist_ok=True)
 for src,name in [('research/shared-assets/fonts/OFL.txt','Noto-CJK-OFL.txt'),('research/brown-bunny/SOURCE.md','Brown-Bunny-original-registration.md'),('research/garden-guard/s5/art_direction.md','S5-character-direction.md'),('tools/policy_garden_guard_s5.json','policy_garden_guard_s5.json')]:shutil.copy2(ROOT/src,licenses/name)
 for name in ['catalog_garden_guard_s5.json','generated_art_manifest_s5.json','audio_manifest_s5.json']:shutil.copy2(ROOT/'research/garden-guard'/name,licenses/name)
 env=dict(os.environ)
 execute([GODOT,'--headless','--path',str(ROOT/'game'),'--script','res://tests/engine_licenses.gd','--',str(licenses/'Godot-and-third-party.txt')],env,ROOT/'tmp/s5_engine_licenses.log')
 for name in ['操作说明','许可与制作名单','交付报告']:shutil.copy2(ROOT/f'design/garden-guard/S5-{name}.md',output/(name+'.md'))
 if patched:shutil.copy2(ROOT/f'design/garden-guard/S5-{revision}-修复报告.md',output/'本次修复.md')
 validation=output/'validation';validation.mkdir(exist_ok=True)
 for name in suites:shutil.copy2(ROOT/'tmp/checks'/(name+'.json'),validation/(name+'.json'))
 if fix2:shutil.copy2(ROOT/'tmp/checks/s5_native_pet_checks.json',validation/'s5_native_pet_checks.json')
 if fix3 or fix4 or fix5 or fix6:
  for name in ['s5_native_usability_checks.json','s5_performance_probe.json']:shutil.copy2(ROOT/'tmp/checks'/name,validation/name)
  shutil.copy2(ROOT/'tmp/s5_fix3_python_tests.log',validation/'s5_fix3_python_tests.log')
 if fix5 or fix6:shutil.copy2(ROOT/'tmp/checks/s5_native_polish_checks.json',validation/'s5_native_polish_checks.json')
 if fix6:
  for name in ['s5_startup_checks.json','s5_standalone_startup_checks.json','s5_fix6_baseline_checks.json']:shutil.copy2(ROOT/'tmp/checks'/name,validation/name)
 shutil.copy2(ROOT/'tmp/checks/asset_check.json',validation/'asset_check.json')
 for p in (ROOT/'design/garden-guard/validation').glob('s5_*.json'):
  if p.name!='s5_archive_checks.json':shutil.copy2(p,validation/p.name)
 for name in ['s5_python_tests.log','s5_engine_fault_tests.log','s5_legacy_engine_fault_tests.log','s5_frozen_s4_views.log','s5_frozen_s3.log','s5_frozen_s2.log']:shutil.copy2(ROOT/'tmp'/name,validation/name)
 shutil.copytree(ROOT/'tmp/checks/s5_screenshots',output/'screenshots',dirs_exist_ok=True)
 if patched:
  for p in (ROOT/'tmp/checks').glob('s5_feedback_*.png'):shutil.copy2(p,output/'screenshots'/p.name)
 if fix3 or fix4 or fix5 or fix6:
  for p in (ROOT/'tmp/checks').glob('s5_usability_*.png'):shutil.copy2(p,output/'screenshots'/p.name)
 if fix4 or fix5 or fix6:
  for p in (ROOT/'tmp/checks').glob('s5_window_*.png'):shutil.copy2(p,output/'screenshots'/p.name)
 if fix5 or fix6:
  for p in (ROOT/'tmp/checks').glob('s5_polish_*.png'):shutil.copy2(p,output/'screenshots'/p.name)
 if fix6:
  for p in (ROOT/'tmp/checks').glob('s5_notice_*.png'):shutil.copy2(p,output/'screenshots'/p.name)
 dump(output/'version.json',{'version':version,'content_version':'GG1.3.0-s5','engine':'Godot 4.7.2 Standard / GDScript / Compatibility','schema':5,'modes':3,'levels':12,'waves':57,'route_recipes':12,'guardians':8,'tools':5,'forms':10,'upgrades':22,'wishes':24,'recipes':4,'tastes':32,'images':400,'resources':35,'animations':191,'frames':689,'audio':34,'binaries':receipt['binaries']})
 checks=independent(output,'prezip')
 release={'ok':True,'version':'GG1.3.0-s5','independent_exe_pck':checks,'frozen_archives':frozen,'manual_play_performed':False,'user_acceptance_claimed':False,'unverified':['New-player comprehension study','Physical second PC','Hardware sleep/resume, DPI changes and monitor removal','Manual native mouse/passthrough acceptance','Human audio preference']}
 dump(ROOT/(f'design/garden-guard/validation/s5_{revision}_release_checks.json' if patched else 'design/garden-guard/validation/s5_release_checks.json'),release);dump(validation/'s5_release_checks.json',release)
 archive=ROOT/'builds'/(release_name+'_windows.zip')
 with zipfile.ZipFile(archive,'w',zipfile.ZIP_DEFLATED,compresslevel=6) as z:
  for p in sorted(output.rglob('*')):
   if p.is_file():z.write(p,p.relative_to(output.parent))
 extracted=ROOT/'tmp'/('s5_final_zip_'+str(time.time_ns()));extracted.mkdir()
 with zipfile.ZipFile(archive) as z:
  assert z.testzip() is None
  for info in z.infolist():assert not info.filename.startswith('/') and '..' not in info.filename.split('/') and (extracted/info.filename).resolve().is_relative_to(extracted.resolve())
  z.extractall(extracted)
 folder=extracted/release_name
 for name,digest in receipt['binaries'].items():assert sha(folder/name)==digest
 runtime=independent(folder,'zip')
 result={'ok':True,'zip_crc':True,'zip_sha256':sha(archive),'bytes':archive.stat().st_size,'extracted_binary_sha256':receipt['binaries'],'source_receipt_matches':receipt['sources']==sources(),'extracted_runtime':runtime,'frozen_archives_unchanged':all(sha(ROOT/'builds'/n)==h for n,h in frozen.items())}
 assert result['source_receipt_matches'] and result['frozen_archives_unchanged'];dump(ROOT/'builds'/(release_name+'_windows.verification.json'),result);dump(ROOT/(f'design/garden-guard/validation/s5_{revision}_archive_checks.json' if patched else 'design/garden-guard/validation/s5_archive_checks.json'),result);archive.with_suffix('.zip.sha256').write_text(result['zip_sha256']+'  '+archive.name+'\n','ascii');print(json.dumps(result,ensure_ascii=False,indent=2))
if __name__=='__main__':
 p=argparse.ArgumentParser();g=p.add_mutually_exclusive_group();g.add_argument('--fix1',action='store_true');g.add_argument('--fix2',action='store_true');g.add_argument('--fix3',action='store_true');g.add_argument('--fix4',action='store_true');g.add_argument('--fix5',action='store_true');g.add_argument('--fix6',action='store_true');a=p.parse_args();main(a.fix1,a.fix2,a.fix3,a.fix4,a.fix5,a.fix6)
