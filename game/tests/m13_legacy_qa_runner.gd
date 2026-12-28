extends "res://tests/m12_qa_runner.gd"
## Test-only observer. The candidate factory is loaded at runtime and may never
## fall back to M12. The control arm has its own source/model signatures.
const ROUTE_ACTORS={
 "fog_corridor":["fog","bigmouth","longneck","healer","fog","mushroom"],
 "fog_runner":["fog","bigmouth","longneck","healer","fog","deepseek"],
 "bell_duet":["longneck","bell","deepseek","bigmouth","longneck","bell"],
 "deepseek_pool":["deepseek","bigmouth","healer","fog","deepseek","longneck"],
 "claude_trap":["claude","bigmouth","healer","fog","claude","longneck"],
 "bigmouth_bump":["bigmouth","healer","longneck","bigmouth","fog","healer"],
 "mushroom_mat":["mushroom","bigmouth","healer","mushroom","fog","longneck"]}
var candidate_factory:Script
var candidate_maps:Script
var candidate_arm:=false
func isolated()->bool:
 var base:=""
 for k:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
  var p:=OS.get_environment(k).replace("\\","/").simplify_path();var root_dir:=p.get_base_dir()
  if not DirAccess.dir_exists_absolute(p) or p.get_file().to_upper()!=k or root_dir.get_base_dir().nocasecmp_to(workspace_tmp())!=0 or not root_dir.get_file().begins_with("s5_m13_legacy_qa_runner_") or (not base.is_empty() and base!=root_dir):return false
  base=root_dir
 return true

func model_for(sample:String,band:String):
 if not candidate_arm:return super.model_for(sample,band)
 if candidate_factory==null:return null
 QInput.effective=current_effective
 var m=candidate_factory.model(current_candidate,current_effective)
 if m==null:
  verify(false,"candidate session refused signed inputs");return null
 var path:String=m.get_script().resource_path
 verify(path.begins_with("res://scripts/garden_guard/m13/"),"real M13 candidate, not QA/control session: "+path)
 m.state.settings.tutorial=false # Only in this test policy; no player settings.
 last_model=m
 var b:Dictionary=m.state.battle
 model_opening={"food":int(b.food),"warehouse":int(b.hp),"unlocked":m.state.profile.unlocked.duplicate(true),"coins":int(m.state.profile.coins),"ranks":m.state.profile.growth_ranks.duplicate(true),"cleared":m.state.profile.cleared.duplicate(true),"model_script":path}
 return m

func focus(r:String)->Dictionary:
 var p:Dictionary=Rosters.PROFILES[1].duplicate(true)
 p.name="natural_target_"+r;p.roster=ROUTE_ACTORS[r].duplicate()
 p.routes=[r];p.focus_only=true;p.budget_policy="each_wave";p.opening_cap=3
 p.evo_reserve=0;p.field_tools=true
 return p

func run()->void:
 var a:=OS.get_cmdline_user_args()
 if a.size()==0 or DisplayServer.get_name()!="headless" or not isolated():quit(2);return
 for flag:String in ["--test-user","--preview","--m12","--m11","--m10","--m9","--m8","--m67","--m45-v5","--m67-evolution-evidence"]:
  if flag not in a:quit(2);return
 candidate_arm="--m13" in a
 if candidate_arm:
  candidate_factory=load("res://scripts/garden_guard/m13/packet.gd")
  candidate_maps=load("res://scripts/garden_guard/m13/maps.gd")
  if candidate_factory==null or candidate_maps==null:quit(2);return
 report_path=a[0].replace("\\","/").simplify_path()
 var md:="";var scope_root:=workspace_tmp()+"/checks/m67-qa/"
 for s:String in a:
  if s.begins_with("--manifest="):md=s.trim_prefix("--manifest=").replace("\\","/").simplify_path()
 if md.get_base_dir()!=report_path.get_base_dir() or not report_path.to_lower().begins_with(scope_root.to_lower()) or report_path.get_file()!="m13_legacy_qa_runner.json":quit(2);return
 manifest=read_dict(md);M67=load("res://tests/m67_input.gd")
 if manifest.get("schema")!="m13.legacy-manifest/1" or manifest.jobs.is_empty() or (manifest.arm=="m13")!=candidate_arm:quit(2);return
 for job:Dictionary in manifest.jobs:
  current_checks=[];current_job=job;last_model=null
  var row:Dictionary=job.duplicate(true);row.erase("candidate_path");row.erase("effective_path")
  if not load_job(job):verify(false,"invalid manifest packets")
  else:
   if candidate_arm:
    var native_map:Dictionary=candidate_maps.read_map(str(job.level),str(job.candidate_sha))
    verify(not native_map.is_empty() and native_map.get("candidate_id")==current_candidate.get("candidate_id"),"real native map resource and immutable canonical SHA match")
    current_candidate=QCatalog.integers(native_map)
   var m=model_for("","N") if not current_candidate.is_empty() else null
   if m!=null:
    var b:Dictionary=m.state.battle;var lv:Dictionary=m.level()
    row.loaded=true;row.opening=model_opening.duplicate(true)
    verify(m.m12_active() and b.level==current_candidate.id,"candidate level and M12 behavior")
    verify(b.phase=="prep" and int(b.wave)==0,"actual first prep")
    verify(m.m3_free_army() and m.m2_fixed_formation(),"free army and fixed placement")
    verify(lv.waves.size()==current_candidate.wave.waves.size() and lv.region_id==m.m1_layout().region,"actual wave length and theme")
    row.goal=current_candidate.goal.kind;row.waves=lv.waves.size();row.actual_actor_costs={}
    row.wave_counts=lv.waves.map(func(w):return w.spawns.size());row.actual_goal=b.goal.kind;row.theme=m.m1_layout().region
    for actor:String in ["bigmouth","healer","fog","bell","deepseek","claude","longneck","mushroom"]:
     var actual_cost:int=int(m.definition(actor).cost);row.actual_actor_costs[actor]=actual_cost
     verify(actual_cost==int(current_effective.native.actors[actor].cost),"actual actor price "+actor)
    if job.focus!="load":
     var p:Dictionary=compare_profile(job) if job.focus=="reference" else focus(job.focus)
     var result:Dictionary=normal_attempt(p);row.result=result
     for e:Array in result.get("evolutions",[]):verify(int(e[4])==4,"paid stages cost four real grain")
  row.assertion_count=current_checks.size();row.gate_failures=current_checks.filter(func(x):return not x.ok).map(func(x):return x.check)
  row.technical_pass=row.get("loaded",false) and row.gate_failures.is_empty()
  rows.append(row);save_receipt(false)
  print("M13 QA ",manifest.arm," ",job.tag," gates=",row.gate_failures.size()," phase=",row.get("result",{}).get("outcome","load"))
  await process_frame
 save_receipt(true)
 # The test runner holds both the historical QA scripts and the dynamic candidate factory.
 # Release probe-owned references before SceneTree teardown, not application gameplay.
 last_model=null;M67=null;candidate_factory=null;candidate_maps=null
 QInput.effective={}
 current_candidate={};current_effective={};current_job={};model_opening={};manifest={};rows=[]
 await process_frame;await process_frame
 quit(0)

func save_receipt(done:bool)->void:
 var f:=FileAccess.open(report_path,FileAccess.WRITE)
 if f==null:return
 f.store_string(JSON.stringify({"schema":"m13.legacy-engine/1","arm":manifest.arm,"complete":done,"jobs_total":manifest.jobs.size(),"jobs_done":rows.size(),"results":rows,"failures":fatal,"classification":"headless real model; natural grain/elected cards or load only; never independent QA or human play"}));f.close()
