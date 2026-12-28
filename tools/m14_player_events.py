"""Build-time split of a live cue from analytical observers. No change of combat, control,
healing, target or timing. New-game G003 alone consumes outcomes for real teaching.
"""
def promote(name,s,fn):
    if name=='m10_combat.gd':
        # The opt-in source observer always dispatches to super in ordinary play.
        # Retain the real, independent eta memo/target comparator.
        h=s.split('var evidence_on:')[0]
        return h+s[s.index('var _eta_query'):s.index('func _m10_enabled')].rstrip()+'\n'
    if name=='rework_route_combat_base.gd':
        s=s.replace('var _m67_book\n', '''var _m67_book
var _m14_observer:RefCounted
func install_combat_observer(observer:RefCounted)->void:
	_m14_observer=observer
''')
        s=fn(s,'m67_recording','''func m67_recording()->bool:
	if _m14_observer!=null:return true
	var b:Dictionary=m.state.battle
	return b.get("level","")=="G003" and not "G003" in m.state.profile.cleared and m.state.settings.get("tutorial",true)''')
        s=s.replace('if _m67_book==null:_m67_book=M67Effects.new()','if _m14_observer!=null:return _m14_observer\n\tif _m67_book==null:_m67_book=M67Effects.new()')
        s=s.replace('if m67_recording() and not m.route_events.is_empty():_m67_log().annotate(m,m.route_events.back(),details)','''if not m.route_events.is_empty():
		if m67_recording():_m67_log().annotate(m,m.route_events.back(),details)
		else:M67Effects.emit_player_cue(m,m.route_events.back(),details)''')
    if name=='m67_evolution_evidence.gd':
        # Keep complete cue schema. A unit animation/guide consumes the actual paid branch,
        # not mere gain of a tier. Do not synthesize events if no branch fired.
        s=s[:s.index('var battle_ref:')]+'''var battle_ref:Dictionary={}
var by_wave:Dictionary={}
var pending_push:Dictionary={}
'''+s[s.index('func bind(m)'):]
        s=fn(s,'bind','''func bind(m)->void:
	if is_same(battle_ref,m.state.battle):return
	battle_ref=m.state.battle;by_wave.clear();pending_push.clear()''')
        s=fn(s,'annotate','''static func emit_player_cue(m,event:Dictionary,details:Dictionary={})->Dictionary:
	var row:=definition(event,details)
	if row.is_empty():return {}
	if m.m8_enabled:row.schema=M8_VERSION
	event["m67_evidence"]=row
	return row
func annotate(m,event:Dictionary,details:Dictionary={})->void:
	bind(m)
	var row:=emit_player_cue(m,event,details)
	if not row.is_empty():_ingest(m,event,row)''')
        s=fn(s,'_ingest','''func _ingest(_m,event:Dictionary,row:Dictionary)->void:
	if row.required_tier<1 or row.observed_tier<row.required_tier or row.proof!="realized" or row.value<=0.0:return
	if float(row.get("master_extra",0.0))>row.value+0.000001 or (row.has("master_extra") and row.observed_tier<2):return
	if row.unit not in ["pixels","guard_hp","enemy_hp","interrupts"]:return
	var key:String="%s/E%d/%s/%s/R%d"%[event.route,row.observed_tier,row.effect,row.proof,row.required_tier]
	var wave:Dictionary=by_wave.get_or_add(str(event.wave),{})
	_add(wave,key,row)''')
        s=fn(s,'native','func native(_m,_g:Dictionary,_action:String,_unit:String,_value:int)->void:pass')
        s=fn(s,'observe_living','func observe_living(_m)->void:pass')
        s=s.replace('pending_canceled+=1;continue','continue')
        s=fn(s,'report','''func report(m)->Dictionary:
	bind(m)
	return {"by_wave":by_wave.duplicate(true)}''')
        s=s.replace('const REQUESTED:=true\n','').replace('static var asked:bool=true or false\n','')
    if name=='m45_catalog.gd':
        s=fn(s,'record','static func record(_q:String)->Dictionary:return {}')
    return s
