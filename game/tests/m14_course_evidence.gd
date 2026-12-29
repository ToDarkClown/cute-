extends RefCounted
## Only the source-window observer, never an exported game dependency.
const Legacy=preload("res://tests/m9_guide_probe.gd")
const Promoted=preload("res://scripts/garden_guard/m14/generated/core/m8_form_view.gd")
const Events=preload("res://tests/m67_evolution_evidence.gd")
static func listen(m)->void:
	m.combat.install_combat_observer(Events.new())
static func paid(t,uid:int,before:int,old:int,route:String)->void:
	var m=t.app.model
	var b:Dictionary=m.state.battle
	await t.frames(8)
	var now:int=m.tier(uid)
	var body=t.app.main_view.nodes.get(uid)
	var art=body.get_node_or_null("M8EvolutionBody") if is_instance_valid(body) else null
	var expected:=route+":"+str(now)
	var fitted:bool=is_instance_valid(art) and str(art.form_key)==expected and body.get_meta("m8_art_ready",false) and body.sprite.sprite_frames==Promoted.actual_clips(m,expected)
	var reference:Dictionary=Promoted.actual_spec(m,expected)
	var paths:Dictionary={}
	if fitted:
		for pair:Array in [["idle","idle"],["attack","attack"],["death","death"]]:
			var frame=body.sprite.sprite_frames.get_frame_texture(pair[0],0) as AtlasTexture
			var expected_path:String=str(reference.get("clips",{}).get(pair[1],{}).get("path",""))
			paths[pair[0]]=frame.atlas.resource_path if frame and frame.atlas else ""
			fitted=fitted and expected_path.begins_with("res://data/m14/runtime/") and paths[pair[0]]==expected_path
	var g:Dictionary=m.unit(uid)
	var q:Dictionary={"before_wave":b.wave+1,"uid":uid,"actor":g.actor,"route":route,"tier_before":old,"tier_after":now,"food_before":before,"food_after":b.food,"visible_form":expected,"verified_sprite":fitted,"actual_atlases":paths}
	t.verify(old+1==now and before-b.food==4 and m.route_for(uid)==route,"same individual paid exactly four; direction unchanged")
	t.verify(fitted,"rendered matching independently produced form "+expected)
	Legacy.book(t).payments.append(q)

