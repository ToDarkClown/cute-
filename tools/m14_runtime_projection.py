"""Deterministic, build-time promotion of settled game logic; never shipped with the game.
Produces an isolated source tree. Check mode recomputes every byte without editing.
"""
from pathlib import Path
import argparse, hashlib, re
from m14_player_events import promote
R=Path(__file__).resolve().parents[1]
B=R/'game/scripts/garden_guard'
OLD=B/'m13/generated'
OUT=B/'m14/generated'
CORE='res://scripts/garden_guard/m14/generated/core/'
CAT='res://scripts/garden_guard/m14/resource_catalog.gd'
DATA='res://data/m14/runtime/'
EXTRA=['m8_form_view','m12_form_view','m12_corgi_library','m32_perf_clock','m16_corgi_life']
def cut(s,start,end,new):
    a=s.index(start);b=s.index(end,a+len(start));return s[:a]+new+s[b:]
def fn(s,n,new):
    pattern=r'(?ms)^(?:static )?func '+re.escape(n)+r'\(.*?(?=^(?:static |class |const |var |func |enum |signal |@)|\Z)'
    s,c=re.subn(pattern,lambda _:new.rstrip()+'\n\n',s,count=1)
    if c!=1:raise ValueError('missing '+n)
    return s
def edit(name,s):
    def between(a,b,r):
        nonlocal s
        s=cut(s,a,b,r)
    def fun(n,r):
        nonlocal s
        s=fn(s,n,r)
    if name=='candidate_base.gd':
        s=s.replace('res://scripts/garden_guard/s4_app_base.gd',CORE+'candidate_canvas.gd')
        s=s.replace('const MAP_EDITOR = "res://tests/s5_map_editor.gd"','')
        between('\tvar args=OS.get_cmdline_user_args();preview=', '\tvar legacy_position:', '''\tvar args:=PackedStringArray()
\tvar campaign_id:=""
\tpreview=false
\tmodel.allow_campaign_defeat_rewards=true
\tmodel.economy_persist=persist_economy
\tguide_open_profile(not campaign_host_has_save())
''')
        # Input/config is controlled by the normal UI, not process QA arguments.
        between('\tif not campaign_id.is_empty() and not model.start_campaign_preview','\tif model.state.battle.is_empty()', '')
        between('\tif preview and "--qa-all" in args:', '\tmodern_arcade_view_script()', '')
        between('\tvar editor_arg := args.find("--qa-editor")','func finish_startup()', '')
        fun('_editor_qa_allowed','func _editor_qa_allowed()->bool:return false')
        fun('open_editor','func open_editor(_id:String="")->void:pass')
        between('func _independent_prefix()', 'func if_storage_error()', '''func show_storage_problem()->void:
\tpaused=true
\tvar page=s4_menu.page("无法保存进度",false,false)
\ts4_menu.info_card(page,"原有进度仍保留",str(store.error))
\ts4_menu.menu_button(modal_actions,"重试",func():
\t\tif persist_economy():
\t\t\tsave_failure=false;autosave_error=false;close_modal())
''')
        fun('persist_economy','func persist_economy()->bool:return store.save(model.state)')
        fun('request_save','func request_save()->void:store.queue_write()')
        fun('poll_save','func poll_save()->void:pass')
        fun('flush_save','func flush_save()->bool:return store.save(model.state)')
        s+='\nfunc campaign_host_has_save()->bool:return store.had_save()\n'
    if name=='candidate_canvas.gd':
        s=s.replace('res://scripts/garden_guard/save_store.gd','res://scripts/garden_guard/m14/store_bridge.gd')
        fun('_ready','func _ready()->void:pass')
        fun('show_storage_problem','func show_storage_problem()->void:push_error("无法保存游戏进度")')
    if name=='m67_app.gd':
        s=s.replace('res://scripts/garden_guard/app.gd',CORE+'candidate_base.gd')
        s=s.replace('super.build_battle_result_content(body,b,won,retry_number)','super.build_battle_result_content(body,b,won,retry_number)\n\tpreload("res://scripts/garden_guard/m14/result_view.gd").install(self,body,b)')
        s=s.replace('if ok and campaign_host!=null:campaign_host.save_checkpoint()','if ok and campaign_host!=null and not campaign_host.save_checkpoint():return false')
    if name=='session.gd':
        s=re.sub(r'^(?:const Ledger|const M10Rules|const M11Rules)=.*\n','',s,flags=re.M)
        s=re.sub(r'^var m13_perf_on:bool=.*','var m13_perf_on:bool=true',s,flags=re.M)
        s=s.replace('m13/exact_lane_index.gd','m14/generated/core/exact_lane_index.gd')
        between('\tif "--m67" not in OS.get_cmdline_user_args()', '\tm67_slot=e.m67', '''\tvar key:String=str(c.get("id",""))
\tif key!=str(e.get("id","")) or str(e.get("candidate_id",""))!=str(c.get("candidate_id","")):return false
\tif e.get("m67",{}).get("identity")!=key or e.m67.get("growth_profile")!="live" or e.m67.get("progress")!=null:return false
\tvar eight:Dictionary=e.get("m8",{})
\tif eight.get("schema")!="m8.rules/1" or eight.get("mode")!="full" or not eight.get("fx",false) or int(eight.get("mat_limit",0)) not in [1,2]:return false
\tm8_trial=true;m8_enabled=true;m8_cards=true;m8_fx=true;m8_mat_limit=int(eight.mat_limit)
\tfor n in [9,10,11,12]:
\t\tvar block:Dictionary=e.get("m%d"%n,{})
\t\tif block.get("schema")!="m%d.runtime/1"%n or block.get("id")!=key:return false
\tm9_packet=e.m9;m10_packet=e.m10;m11_packet=e.m11;m12_packet=e.m12
\tvar early:bool=m9_packet.get("early_dual",false)
\tif int(m9_packet.get("route_capacity",0))!=M9Rules.capacity(key,early) or m9_packet.get("offer_waves",[])!=M9Rules.schedule(key,c.wave.waves.size(),early):return false
\tif m10_packet.get("old_spacing",true) or m11_packet.get("no_fx",true) or m11_packet.get("m10_waves",true) or m12_packet.get("no_perf",true):return false
\tif m11_packet.get("economy",{})!={"longneck_cost":4,"cat_cost":5,"evolution":[4,4],"active_cost":2,"commands_first_cost":1}:return false
\tm9_enabled=true;m10_enabled=true;m11_enabled=true;m12_enabled=true
\tm10_old_spacing=false;m11_fx_enabled=true;m12_performance=true
''')
        between('\tvar progress:Variant=m67_slot.get("progress")','\tstate.settings.tutorial=', '')
        s=s.replace('m67_quick:=true','m67_quick:=false')
        s+='\nfunc m14_active()->bool:return true\n'
    if name=='rework_trial_session.gd':
        fun('enable_trial_session','''func enable_trial_session()->bool:
\tsession_configured=true
\treturn configure_t10(true,true,true,"replace",-1,false,{"density":true,"escort":true,"food":true,"ui":true,"fx":true,"hunt":true})''')
    if name=='m45_catalog.gd':
        between('\t\t\tvar expanded:', '\t\t\tpreviews[id]=catalog.level(id)', '''\t\t\tvar c:Dictionary=preload("'''+CAT+'''").read_map(id)
\t\t\tvar effective:Dictionary=preload("'''+CAT+'''").read_packet(id)
\t\t\tif c.is_empty() or effective.is_empty():return {}
\t\t\tvar catalog=get_script().new()
\t\t\tcatalog.candidate=integers(c);catalog.effective_snap=integers(effective)
\t\t\tcatalog.sample=str(c.qid);catalog.free_army=true;catalog.band="N";catalog.scenery="B2"
''')
        between('\telif ADAPTERS.has(origin):','\tvar err:String=', '\telse:return fail("关卡身份不属于主线")\n')
        between('\tvar reference:Dictionary={}', '\tvar wv_meta:', '')
        between('\t\tif not mainline() and not exp_waves:', '\t\tvar last:', '')
    if name=='m32_directional_homes.gd':
        between('\tif "--m13" in OS.get_cmdline_user_args()', '\tvar a:Variant=m.get', '''\tvar picked:Dictionary=preload("'''+CAT+'''").home(spec,word)
\tif picked.is_empty():return {}
\tm=picked.measure;im=picked.image;approved_size=picked.accepted
''')
    if name=='m12_theme.gd':
        s=re.sub(r'^\s*if source\.get\("frozen_index_sha256".*$', '\n\t\tif not preload("'+CAT+'").verify_registry():return {}',s,flags=re.M)
        # The sealed historical theme has five names. The formal course retains W1-W4.
        marker='\t\tregistry=source.levels'
        if s.count(marker)!=1:raise ValueError("unexpected M12 theme loader")
        s=s.replace(marker, (
            '\t\tvar course:Dictionary=preload("'+CAT+'").read_map("G003").get("wave",{})\n'
            '\t\tif course.get("revision")=="m16.double-corgi/2":\n'
            '\t\t\tif course.waves.size()!=4 or source.levels.G003.wave_names.size()!=5:return {}\n'
            '\t\t\tsource.levels.G003.intro="两路合到温室旁的田里，四波里试试让同一位守卫进化两次。"\n'
            '\t\t\tsource.levels.G003.wave_names=source.levels.G003.wave_names.slice(0,4)\n'
        )+marker)
    if name=="book.gd" and "signal close_requested" in s and "var ribbon: HBoxContainer" in s:
        s=s.replace("signal close_requested","signal close_requested\nsignal m19_honors_requested\nsignal m19_album_requested\nvar m19_album_profile:Dictionary={}")
        old='\t_button(ribbon, "合上", func(): close_requested.emit())'
        if s.count(old)!=1:raise ValueError("M19 handbook ribbon changed")
        s=s.replace(old,'\tif Engine.has_meta("garden_guard_player"):\n\t\t_button(ribbon, "收藏荣誉", func(): m19_honors_requested.emit())\n'+old)
        marker='\tlist = _column(directory)'
        if s.count(marker)!=1:raise ValueError("M19R handbook sidebar changed")
        s=s.replace(marker,marker+"\n"+'\tif Engine.has_meta("garden_guard_player"):\n\t\tvar shelf = load("res://scripts/card_pack/m19_album_entry.gd").new()\n\t\tshelf.name = "M19HandbookAlbum"\n\t\tshelf.size_flags_horizontal = Control.SIZE_EXPAND_FILL\n\t\tindex_page.add_child(shelf)\n\t\tshelf.setup(m19_album_profile, large_type)\n\t\tshelf.pressed.connect(func(): m19_album_requested.emit())')
    if name=="m11_codex_bridge.gd":
        s=s.replace("static func open(app, back:Callable=Callable())->void:",'static func open(app, back:Callable=Callable(), target_tab:int=-1, target_id:String="")->void:')
        marker="\tbook.catalog.bind_m11(session)"
        if s.count(marker)!=1:raise ValueError("M19 handbook bridge changed")
        s=s.replace(marker,marker+'\n\tif target_tab>=0 and target_tab<book.catalog.tabs.size() and not book.catalog.tabs[target_tab].is_empty():\n\t\tbook.tab=target_tab\n\t\tfor i in book.catalog.tabs[target_tab].size():\n\t\t\tif str(book.catalog.tabs[target_tab][i].id)==target_id:book.selected[target_tab]=i;break')
        marker="\tapp.modal.add_child(book)"
        if s.count(marker)!=1:raise ValueError("M19 handbook mount changed")
        s=s.replace(marker,'\tif Engine.has_meta("garden_guard_player"):\n\t\tbook.m19_honors_requested.connect(func():\n\t\t\tvar old_tab:int=book.tab\n\t\t\tvar old_id:String=str(book.catalog.tabs[old_tab][book.selected[old_tab]].id)\n\t\t\tload("res://scripts/garden_guard/m19/collection_navigation.gd").open_honors(app, open.bind(app, back, old_tab, old_id)))\n'+marker)
        s=s.replace(marker,'\tif Engine.has_meta("garden_guard_player"):\n\t\tbook.m19_album_profile=session.state.profile\n\t\tbook.m19_album_requested.connect(func():\n\t\t\tif back.is_valid() and back.get_object()==app.s4_menu and back.get_method()==&"_restore_card_dex_reference":\n\t\t\t\tback.call();return\n\t\t\tvar old_tab:int=book.tab\n\t\t\tvar old_id:String=str(book.catalog.tabs[old_tab][book.selected[old_tab]].id)\n\t\t\tapp.s4_menu.card_dex(open.bind(app, back, old_tab, old_id)))\n'+marker)
    if name=='catalog.gd':
        s=s.replace('fresh.get("wave_index_sha256")==FileAccess.get_sha256("res://tests/m11_waves/index.json")','preload("'+CAT+'").verify_registry()')
        # Build the handbook entry from the same signed queue used for combat.
        marker='\t\tcampaign_index=fresh'
        if s.count(marker)!=1:raise ValueError("unexpected M11 handbook loader")
        s=s.replace(marker, (
            '\t\tvar course:Dictionary=preload("'+CAT+'").read_map("G003").get("wave",{})\n'
            '\t\tif course.get("revision")=="m16.double-corgi/2":\n'
            '\t\t\tvar entry:Dictionary={"waves":[],"by_actor":{},"branch_waves":[]}\n'
            '\t\t\tfor wave:Dictionary in course.waves:\n'
            '\t\t\t\tvar counts:Dictionary={}\n'
            '\t\t\t\tfor spawn:Dictionary in wave.spawns:\n'
            '\t\t\t\t\tcounts[spawn.enemy]=counts.get(spawn.enemy,0)+1\n'
            '\t\t\t\tentry.waves.append(counts)\n'
            '\t\t\t\tentry.branch_waves.append({})\n'
            '\t\t\t\tfor actor in counts:entry.by_actor.get_or_add(actor,[]).append(entry.waves.size())\n'
            '\t\t\tfresh.levels.G003=entry\n'
        )+marker)
    if name=='m67_combat.gd':
        fun('_m10_stats_log','func _m10_stats_log():return _m10_metrics')
    if name=='m45_effective.gd':
        fun('cli_range_mode','static func cli_range_mode()->String:return "trial_60"')
        fun('read_snapshot','')
    if name=='catalog.gd' and 'Rules.load_projection(gid)' in s:
        # The handbook must describe the very map the player runs, not an
        # unavailable historical M9 projection. Do not expose a fixture adapter.
        s=s.replace('var projection := Rules.load_projection(gid)', 'var map_data := preload("'+CAT+'").read_map(gid)').replace('if projection.is_empty():','if map_data.is_empty():').replace('projection.candidate.goal.special','map_data.goal.special')
    if name=='m9_campaign_rules.gd':
        s=s[:s.index('static func load_projection')];s=re.sub(r'^const (BASE|WAVES|Effective)=.*\n','',s,flags=re.M)
    if name in ('m10_campaign_rules.gd','m11_campaign_rules.gd','m12_campaign_rules.gd'):
        s=s[s.index('static func profile_tag'):].split('\nstatic func ')[0].strip()
        s='extends RefCounted\n'+s+'\n'
    # Product features selected by the candidate build. Developer arms cannot be enabled by players.
    on={'--m67','--m9','--m45-v5','--m32-opt','--m32-timing','--m3-wave-floor'}
    # Only promoted, previously isolated business modules. Never enable diagnostics in shared S5.
    if name not in ('candidate_base.gd','candidate_canvas.gd'):
        on.update({'--test-user'})
        if name=='treasure_model.gd':on.discard('--test-user')
        s=re.sub(r'"(--[a-zA-Z0-9=-]+)" (not in|in) OS\.get_cmdline_user_args\(\)',lambda m:str((m[1] in on) ^ (m[2]=='not in')).lower(),s)
        s=re.sub(r'OS\.get_cmdline_user_args\(\)\.has\("(--[a-zA-Z0-9=-]+)"\)',lambda m:str(m[1] in on).lower(),s)
    s=s.replace('OS.get_environment("M45_CACHE_ROAD")=="1"','false').replace('OS.get_environment("M45_LEGACY_CAST")!="1"','true')
    # No dead QA/source lookup exposed through the standalone game.
    s=re.sub(r'^\s*## Generated M13 runtime projection[^\n]*\n','\n',s,flags=re.M)
    s=s.replace('res://scripts/garden_guard/m13/generated/','res://scripts/garden_guard/m14/generated/')
    for n in EXTRA:s=s.replace('res://tests/'+n+'.gd',CORE+n+'.gd')
    s=s.replace('res://tests/',DATA)
    return s.rstrip()+'\n'

def extras(name,s):
    if name=='candidate_canvas.gd':
        s=fn(s,'capture_evidence','func capture_evidence()->void:pass')
    if name=='candidate_base.gd':
        s=fn(s,'guide_open_profile','func guide_open_profile(_created:bool)->void:pass')
    if name=='m11_copy.gd':
        s=cut(s,'\tvar raw:Variant=','\tmatch kind:', '\tvar raw:Dictionary=m.campaign.shipped_level(gid) if kind=="harvest" else {}\n\tvar spec_map:Dictionary=preload("res://scripts/garden_guard/m14/resource_catalog.gd").read_map(gid) if kind in ["escort","boss"] else {}\n\tvar special:Dictionary=spec_map.get("goal",{}).get("special",{})\n\tvar count:int=spec_map.get("wave",{}).get("waves",[]).size()\n')
    if name=='m45_q07.gd':
        # Q07 fixture finish is never the mainline finish path. M67 validates at its own adapter.
        s=fn(s,'finish','static func finish(_stage:Dictionary,_layout:Dictionary,_special:Dictionary)->String:return "非主线护送适配器"')
    if name=='m32_directional_homes.gd':
        s=s.replace('"res://data/m14/runtime/m32_home_art/"','"res://data/m14/homes/"').replace('prefix+word+".png"','prefix+word+".bin"')
    if name=="m8_form_view.gd":
        s=s.replace("or not FileAccess.file_exists(path):","or not (ResourceLoader.exists(path) or FileAccess.file_exists(path)):")
    if name=='m11_audio_bank.gd':
        # This bank slices original PCM frames, not Godot's imported compressed resource.
        s=s.replace('m11_fx_audio/one_shots.wav','m11_fx_audio/one_shots.bin')
        s=s.replace('var entries:Dictionary=registry.get("clips",{})','''var pcm:=b.slice(start,start+length)
\tvar pcm_digest:=HashingContext.new()
\tif pcm_digest.start(HashingContext.HASH_SHA256)!=OK or pcm_digest.update(pcm)!=OK or pcm_digest.finish().hex_encode()!=str(registry.get("pcm_sha256","")):return _bad_bank("PCM digest mismatch")
\tvar entries:Dictionary=registry.get("clips",{})''')
    if name=='m12_corgi_view.gd':
        s=s.replace('Art.BASE+k+".wav"','Art.BASE+k+".bin"')
        s=s.replace('AudioStreamWAV.load_from_file(path)','AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes(path))')
        s=s.replace('if stream==null:return','if stream==null or stream.mix_rate!=24000 or stream.stereo or stream.format!=AudioStreamWAV.FORMAT_16_BITS:\n   push_error("M14 F1 foley: invalid PCM "+k);return')
    if name=="m67_app.gd":
        s+='\nfunc result_coins(battle:Dictionary)->int:\n\tif battle.has("m14_reward_receipt"):return int(battle.m14_reward_receipt.get("applied",0))\n\treturn super.result_coins(battle)\n'
    if name=="session.gd":
        s=s.replace("m14/generated/core/m67_map_view.gd","m14/render_view.gd")
    return s
def sources():
    result={p.relative_to(OLD):p for p in OLD.rglob('*.gd')}
    for n in EXTRA:result[Path('core/'+n+'.gd')]=R/'game/tests'/(n+'.gd')
    result[Path('core/exact_lane_index.gd')]=B/'m13/exact_lane_index.gd'
    for target,source in [('core/candidate_base.gd','s5_app.gd'),('core/candidate_canvas.gd','s4_app_base.gd')]:
        result[Path(target)]=B/source
    return result
def run(check):
    out=[];diff=[]
    for rel,src in sorted(sources().items()):
        dest=OUT/rel
        result=(promote(rel.name,extras(rel.name,edit(rel.name,src.read_text(encoding='utf-8'))),fn).rstrip()+'\n').encode('utf-8')
        if not dest.exists() or dest.read_bytes()!=result:
            if check:diff.append(str(rel))
            else:
                dest.parent.mkdir(parents=True,exist_ok=True);dest.write_bytes(result)
        out.append((rel.as_posix(),hashlib.sha256(result).hexdigest()))
    print(f'{len(out)} modules; projection identity {hashlib.sha256(repr(out).encode()).hexdigest()}; mismatches={len(diff)}', *diff[:20])
    return int(bool(diff))
if __name__=='__main__':
    ap=argparse.ArgumentParser();ap.add_argument('--check',action='store_true');raise SystemExit(run(ap.parse_args().check))
