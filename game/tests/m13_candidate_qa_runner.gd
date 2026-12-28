extends SceneTree
## Candidate-only headless fixture. Do not preload the M12 QA SceneTree, its
## QA model, or its static inputs in this process. Both arms use identical
## legal roster actions, but each has its own script and process lifetime.
const Rosters=preload("res://tests/m45_roster_trial.gd")
const QCatalog=preload("res://scripts/garden_guard/m13/generated/core/m45_catalog.gd")
const RetryWitness=preload("res://tests/m10_retry_witness.gd")
var report_path:=""
var current_checks:Array=[]
var current_candidate:Dictionary={}
var current_effective:Dictionary={}
var current_job:Dictionary={}
var model_opening:Dictionary={}
var manifest:Dictionary={}
var rows:Array=[]
var fatal:Array=[]
var last_model
func _initialize()->void:run.call_deferred()
func workspace_tmp()->String:return ProjectSettings.globalize_path("res://").replace("\\","/").trim_suffix("/").get_base_dir()+"/tmp"
func verify(ok:bool,label:String)->void:current_checks.append({"ok":ok,"check":label})
func read_dict(path:String)->Dictionary:
 var v:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
 return QCatalog.integers(v) if v is Dictionary else {}
func load_job(job:Dictionary)->bool:
 var cp:String=str(job.candidate_path).replace("\\","/").simplify_path()
 var ep:String=str(job.effective_path).replace("\\","/").simplify_path()
 if not cp.to_lower().begins_with((workspace_tmp()+"/checks/m67-qa/").to_lower()) or cp.get_base_dir()!=ep.get_base_dir():return false
 if FileAccess.get_sha256(cp)!=job.candidate_sha or FileAccess.get_sha256(ep)!=job.effective_sha:return false
 current_candidate=read_dict(cp);current_effective=read_dict(ep)
 return current_candidate.get("id")==job.level and current_candidate.get("candidate_id")==job.candidate_id and current_effective.get("effective_id")==job.effective_id and current_effective.get("m67",{}).get("identity")==job.level
func compare_profile(j:Dictionary)->Dictionary:
 var k:String=current_candidate.goal.kind
 var p:Dictionary=Rosters.PROFILES[7 if k=="dual" else 8 if k=="boss" else 0].duplicate(true)
 p.name="early_reference";p.field_tools=true;p.budget_policy="each_wave"
 if int(str(j.level).trim_prefix("G"))<=3:p.roster=["bigmouth","bigmouth","healer","bigmouth","bigmouth","healer"];p.opening_cap=3;p.field_tools=false
 elif int(str(j.level).trim_prefix("G"))<=10:p.roster=["longneck","bigmouth","bigmouth","healer","longneck","bigmouth","healer"]
 return p
func normal_attempt(policy:Dictionary)->Dictionary:
 var r:Dictionary=Rosters.run_profile(self,current_candidate,policy)
 if last_model==null or r.has("error"):verify(false,"runtime refused profile");return r
 r.category="normal-grain-model";r.outcome=r.phase;r.opening=model_opening.duplicate(true)
 verify(r.outcome in ["victory","defeat"],"actual terminal")
 var pr:Dictionary=last_model.combat.m67_contribution_report()
 verify(pr.get("violations",[]).is_empty(),"native evolution attribution")
 r.evolution_contributions=pr
 if r.outcome=="defeat":
  var w:Dictionary=r.waves.back() if not r.waves.is_empty() else {}
  r.retry=RetryWitness.capture(last_model,w)
  verify(r.retry.valid_terminal and r.retry.checkpoint_bound and r.retry.expected_native and r.retry.exact_boundary and r.retry.same_snapshot and r.retry.profile_safe and r.retry.pass,"real signed defeat/retry readback")
 return r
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
  if not DirAccess.dir_exists_absolute(p) or p.get_file().to_upper()!=k or root_dir.get_base_dir().nocasecmp_to(workspace_tmp())!=0 or not root_dir.get_file().begins_with("s5_m13_candidate_qa_runner_") or (not base.is_empty() and base!=root_dir):return false
  base=root_dir
 return true

func model_for(sample:String,band:String):
 if candidate_factory==null:return null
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
 if not candidate_arm:quit(2);return
 if candidate_arm:
  candidate_factory=load("res://scripts/garden_guard/m13/packet.gd")
  candidate_maps=load("res://scripts/garden_guard/m13/maps.gd")
  if candidate_factory==null or candidate_maps==null:quit(2);return
 report_path=a[0].replace("\\","/").simplify_path()
 var md:="";var scope_root:=workspace_tmp()+"/checks/m67-qa/"
 for s:String in a:
  if s.begins_with("--manifest="):md=s.trim_prefix("--manifest=").replace("\\","/").simplify_path()
 if md.get_base_dir()!=report_path.get_base_dir() or not report_path.to_lower().begins_with(scope_root.to_lower()) or report_path.get_file()!="m13_candidate_qa_runner.json":quit(2);return
 manifest=read_dict(md)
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
 last_model=null;candidate_factory=null;candidate_maps=null
 current_candidate={};current_effective={};current_job={};model_opening={};manifest={};rows=[]
 await process_frame;await process_frame
 quit(0)

func save_receipt(done:bool)->void:
 var f:=FileAccess.open(report_path,FileAccess.WRITE)
 if f==null:return
 f.store_string(JSON.stringify({"schema":"m13.legacy-engine/1","arm":manifest.arm,"complete":done,"jobs_total":manifest.jobs.size(),"jobs_done":rows.size(),"results":rows,"failures":fatal,"classification":"headless real model; natural grain/elected cards or load only; never independent QA or human play"}));f.close()
