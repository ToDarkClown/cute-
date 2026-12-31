extends "res://tests/m20_battle_probe.gd"
## M21-only observer. The real formal campaign, transactions and combat clock are inherited.
## A probe-only origin meta, never an option in the normal player.
const STICK := {
	"bigmouth":"m18_skin_corgi_stickdog","healer":"m18_skin_healer_neon",
	"fog":"m18_skin_fog_neon","bell":"m18_skin_bell_neon",
	"deepseek":"m18_skin_chicken_neon","claude":"m18_skin_cat_neon",
	"longneck":"m18_skin_longneck_neon","mushroom":"m18_skin_mushroom_neon",
}
var m21_loadout:=""
var m21_neon_witness:Array=[]
var m21_combat_witness:Array=[]
var m21_geometry:=""

func _initialize()->void:
	m21_loadout=OS.get_environment("GG_M21_G143_LOADOUT")
	m21_geometry=OS.get_environment("GG_M21_G143_GEOMETRY")
	if m21_geometry not in ["original","cache"]:
		quit(2);return
	if m21_loadout not in ["plain","before","after"] or "--test-user" not in OS.get_cmdline_user_args():
		quit(2);return
	if m21_loadout=="before":Engine.set_meta(&"m21_neon_before",true)
	super._initialize()

func prep_level(gid:String)->bool:
	if not await super.prep_level(gid):return false
	var v=app.main_view
	# Compare just this one exact, independently invalidated cache. Never flip
	# the M14 rendering bundle, M20 outfits flag, target search or player settings.
	v.m14_actor_measure=Callable(v,"m14_measure_head") if m21_geometry=="cache" else Callable()
	for unit in v.nodes.values():
		if is_instance_valid(unit):unit.m14_head_metric=v.m14_actor_measure
	probe["m21_metric"]=m21_geometry
	return true

func shot(name_:String)->void:
	if name_.begins_with("pressure-") and m21_loadout!="plain":
		# Leave M20's original 32 paid-body safety assertions strict and intact.
		# Once that preflight verifies the canonical E1/E2 bodies, equip the real
		# shop loadout here BEFORE the fight, before clock/monitors start. Shop
		# bodies deliberately clear m8_art_ready; only actual bound M18 atlases
		# are valid evidence of the substituted art in the timed fight.
		var prep:=name_.ends_with("-prep")
		if prep:
			for wearer:String in STICK:
				if not await outfit(wearer,{"skin":STICK[wearer]}):return
		# Outside live measurement: check the actual displayed SpriteFrames of EVERY wearer.
		# An owned SKU or successful shop response alone is not proof of the visual load.
		var m=app.model;var view=app.main_view
		for g:Dictionary in m.state.battle.guardians:
			var unit=view.nodes.get(g.id)
			if not require_(is_instance_valid(unit) and is_instance_valid(unit.sprite),"actual M21 unit on board"):return
			var frames_:SpriteFrames=unit.sprite.sprite_frames
			if not require_(frames_!=null,"live M21 SpriteFrames"):return
			var form:String=str(frames_.get_meta(&"m18_form",""))
			var stage:int=m.tier(g.id)
			var route:String=str(m.chosen_routes.get(g.actor,""))
			var expected_form:="" if stage==0 else "%s_%d"%[route,stage]
			var row:Dictionary={"id":g.id,"actor":g.actor,"skin":str(frames_.get_meta(&"m18_skin","")),"tier":stage,
				"form":form,"neon_version":int(frames_.get_meta(&"m21_neon_version",0)),
				"light_asset":str(frames_.get_meta(&"m21_neon_path",""))}
			if prep:m21_neon_witness.append(row)
			else:m21_combat_witness.append(row)
			var official_frames:SpriteFrames=Skin18.build_actor_frames(str(g.actor),STICK[g.actor],"battle",app.art,route if stage>0 else "",stage)
			verify(official_frames==frames_ and frames_.has_animation(&"idle") and frames_.has_animation(&"attack") and frames_.get_frame_texture(&"idle",0)!=null,"same official renderer SpriteFrames, not a purchase flag "+str(g.id))
			verify(row.skin==STICK[g.actor] and form==expected_form,"actual equipped combat atlas and stage "+str(g.id))
			verify(row.neon_version==(1 if m21_loadout=="after" else 0),"actual before/after rendered atlas version "+str(g.id))
			if m21_loadout=="after":verify(not row.light_asset.is_empty(),"actual authored light path "+str(g.id))
	probe["m21_loadout"]=m21_loadout
	probe["m21_wearers"]=m21_neon_witness
	probe["m21_combat_wearers"]=m21_combat_witness
	await super.shot(name_)

func observe_game()->void:
	await super.observe_game()
	if not failures.is_empty() or not is_instance_valid(app) or not is_instance_valid(app.main_view):return
	var v=app.main_view
	var reads_before:int=v.m14_head_reads
	var hits_before:int=v.m14_head_hits
	probe["m21_head_metric"]={"variant":m21_geometry,"reads_through_cache_prior_to_audit":reads_before,"same_tex_hits_prior_to_audit":hits_before}
	# Post-sampling only: compare each live native atlas frame geometry to its
	# own uncached original. Never substitute this frozen check for live timing.
	var seen:Dictionary={}
	for unit in v.nodes.values():
		if not is_instance_valid(unit) or not is_instance_valid(unit.sprite):continue
		var f:SpriteFrames=unit.sprite.sprite_frames
		if f==null or not f.has_animation(&"idle") or f.get_frame_count(&"idle")<=0:continue
		var tx:Texture2D=f.get_frame_texture(&"idle",0)
		if tx==null or seen.has(tx.get_instance_id()):continue
		seen[tx.get_instance_id()]=true
		var old:float=preload("res://scripts/garden_guard/actor_view.gd").actual_idle_head_offset(tx)
		var exact:float=v.m14_measure_head(tx)
		verify(exact==old,"exact cached v. direct opaque-head metric "+str(tx.get_instance_id()))
	if m21_loadout!="plain":
		var retained:=0
		for g:Dictionary in app.model.state.battle.guardians:
			var actor=v.nodes.get(g.id)
			if not require_(is_instance_valid(actor) and is_instance_valid(actor.sprite),"postcombat equipped unit retained"):return
			var current:SpriteFrames=actor.sprite.sprite_frames
			var tier:int=app.model.tier(g.id)
			var expected:="" if tier==0 else str(app.model.route_for(int(g.id)))+"_"+str(tier)
			verify(current!=null and current.get_meta(&"m18_skin","")==STICK[g.actor] and current.get_meta(&"m18_form","")==expected and int(current.get_meta(&"m21_neon_version",0))==(1 if m21_loadout=="after" else 0),"actual same equipped tier retained after pressure "+str(g.id))
			retained+=1
		probe["m21_postfight_wearers"]=retained
	probe["m21_head_metric"]["unique_atlases_compared_after_sample"]=seen.size()
	verify(not seen.is_empty(),"compared actual post-combat atlas head geometry")
