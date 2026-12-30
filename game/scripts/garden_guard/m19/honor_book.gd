extends "res://scripts/garden_guard/m19/honor_components.gd"
## Campaign's read-only keepsake cabinet. The host owns modal, pause & return route.
signal close_requested
signal codex_requested(tab:int, id:String)
signal level_requested(gid:String)
signal album_requested
signal graduation_requested
const Discovery=preload("res://scripts/garden_guard/s7_campaign_discovery.gd")
const BossArt=preload("res://scripts/garden_guard/s7_5b_regional_boss.gd")
const ORDER:=["regions","partners","bosses","treasure","games","graduation"]
const LABELS:=["六地印章","伙伴足迹","讨伐手记","寻宝地图","游园留影","毕业纪念"]
const INTRO:={
	"regions":["六地印章","每走完一片土地，就为这只绒布匣添上一枚珐琅章。"],
	"partners":["伙伴足迹","这里记着你亲自选过的方向，以及伙伴真正进化的那一刻。"],
	"bosses":["讨伐手记","发现、遇见、击败和守住仓库，是四件不同的事。"],
	"treasure":["寻宝地图","没来得及打开的宝物还在原地，挑一关，改天再去。"],
	"games":["游园留影","留下自己的拿手成绩，不必和任何人比。"],
	"graduation":["毕业纪念","一趟主线旅程的终点，不是收齐所有东西的起点。"]}
var snapshot_data:Dictionary={}
var catalog:Variant
var tab_id:="regions"
var detail:=""
var partner_id:=""
var branch_id:=""
var stage:=0
var boss_gid:=""
var treasure_area:=""
var treasure_page:=0
var region_page:=0
var pane:VBoxContainer
var animations:SpriteFrames
var frame_image:TextureRect
var pose:=&"idle"
var index_frame:=0
var elapsed:=0.0
var flash_tween:Tween
var subject_focus:=""
var _ready_ui:=false

func configure(data:Dictionary,art_catalog:Variant=null,large:bool=false,reduce:bool=false)->void:
	snapshot_data=data.duplicate(true);catalog=art_catalog;large_type=large;reduced_motion=reduce
	if _ready_ui:_build()
func _ready()->void:
	name="M19HonorBook";size_flags_horizontal=SIZE_EXPAND_FILL;mouse_filter=MOUSE_FILTER_STOP
	theme=Theme.new();theme.default_font=FACE
	add_theme_stylebox_override("panel",_surface(Color("e9dac0"),Color("b19871"),7,12))
	pane=_col(self,7);resized.connect(_resize_grids)
	_ready_ui=true
	_build()
func select_section(section:String)->void:
	if section not in ORDER:return
	tab_id=section;detail="";subject_focus=""
	if _ready_ui:_build()
func _build()->void:
	if flash_tween!=null:flash_tween.kill()
	set_process(false);animations=null;frame_image=null;grids.clear()
	_drop_children(pane)
	var linen:=_col(_well(pane,Color("395b4e"),Color("29493b"),9),2)
	var bar:=_row(linen,4);var header:=_label(bar,"萝卜田  /  旅途纪念匣",22,CREAM,true)
	header.name="M19HonorHeading"
	_button(bar,"返回",_back,false,"M19HonorBack")
	var tabs:=_flow(linen)
	for i in ORDER.size():
		_button(tabs,LABELS[i],select_section.bind(ORDER[i]),tab_id==ORDER[i],"M19HonorTab"+str(ORDER[i]))
	var sheet:=_col(_well(pane,Color("fbf2dc"),Color("c9ab7d"),10),7)
	var titlebar:=_row(sheet)
	_label(titlebar,str(INTRO[tab_id][0]),22,MOSS,true)
	var no:=_label(titlebar,"手记  "+_roman(ORDER.find(tab_id)),13,SOFT)
	no.autowrap_mode=TextServer.AUTOWRAP_OFF;no.custom_minimum_size.x=86 if large_type else 72
	no.size_flags_horizontal=SIZE_SHRINK_END;no.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_wrap_tip(sheet,str(INTRO[tab_id][1]))
	match tab_id:
		"regions":_regions(sheet)
		"partners":_partners(sheet)
		"bosses":_bosses(sheet)
		"treasure":_treasure(sheet)
		"games":_games(sheet)
		"graduation":_graduation(sheet)
	_resize_grids()
func _back()->void:
	if not detail.is_empty():
		var previous:=detail
		detail=""
		_build()
		var target:=find_child("M19Region"+previous,true,false) as Button
		if target:target.grab_focus()
	else:close_requested.emit()
## Let outer menu own Escape except while looking closely at a pin.
func _input(event:InputEvent)->void:
	if not detail.is_empty() and is_visible_in_tree() and event is InputEventKey and event.keycode==KEY_ESCAPE and event.pressed and not event.echo:
		get_viewport().set_input_as_handled();_back()
func handle_back()->bool:
	if detail.is_empty():return false
	_back();return true
func _rows(key:String)->Array:
	var v:Variant=snapshot_data.get(key,[])
	return v if v is Array else []
func _lookup(rows:Array,k:String,v:String)->Dictionary:
	for r in rows:
		if r is Dictionary and str(r.get(k,""))==v:return r
	return {}
func _first_id(rows:Array,key:String,requested:String)->String:
	if not _lookup(rows,key,requested).is_empty():return requested
	return "" if rows.is_empty() else str(rows[0].get(key,""))
func _regions(p:Control)->void:
	var regions:=_rows("regions")
	var chosen:=_lookup(regions,"id",detail)
	if not chosen.is_empty():
		_pin_detail(p,chosen);return
	var complete:=0
	for r in regions:complete+=int(bool(r.get("complete",false)))
	_label(p,"已珍藏 %d 枚  ·  全部 %d 枚"%[complete,regions.size()],15,MOSS,true)
	var grid:=_grid(p,240,3)
	for i in regions.size():
		var reg:Dictionary=regions[i];var key:=str(reg.get("id",""))
		var earned:=bool(reg.get("complete",false))
		var tile:=_button(grid,"",_show_pin.bind(key),false,"M19Region"+key);tile.tooltip_text="欣赏"+str(Pins.TITLES.get(key,key))
		tile.size_flags_horizontal=SIZE_EXPAND_FILL;tile.custom_minimum_size.y=128 if large_type else 118
		var surf:=_surface(Color("e8edd9") if earned else Color("f3e6cb"),Color("a78a55") if earned else Color("c8ad83"),5,12)
		tile.add_theme_stylebox_override("normal",surf)
		var h:=_row(tile,5);h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left=6;h.offset_right=-6;h.offset_top=5;h.offset_bottom=-5
		var side:=98 if large_type else 90
		var mount:=Control.new();mount.custom_minimum_size=Vector2(side,side);mount.size_flags_vertical=SIZE_SHRINK_CENTER
		mount.mouse_filter=MOUSE_FILTER_IGNORE;h.add_child(mount);mount.draw.connect(_pin_mount.bind(mount,key,earned))
		var medal:=_picture(mount,Pins.texture(key),side);medal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if not earned:medal.modulate=Color("bfb3a3")
		var v:=_col(h,1);v.alignment=BoxContainer.ALIGNMENT_CENTER
		_label(v,str(Pins.TITLES.get(key,key)),17,INK,true)
		_label(v,str(reg.get("name",key)),13,SOFT)
		_progress(v,int(reg.get("cleared",0)),int(reg.get("total",0)))
		_label(v,("已珍藏" if earned else "守护中")+"  "+_count(int(reg.get("cleared",0)),int(reg.get("total",0))),13,MOSS)
## Recessed, stitched linen mount, drawn behind the actual enamel artwork.
func _pin_mount(c:Control,key:String,earned:bool)->void:
	var face:=Color(str(Pins.PALETTES.get(key,Pins.PALETTES.spring)[3]))
	var ink:=Color("96805e");ink.a=.49
	var recess:=Color("f3e5c9").lerp(face,.14 if earned else .06)
	var r:=Rect2(Vector2(2,2),c.size-Vector2(4,4))
	c.draw_rect(r,recess,true)
	# Four bookbinder's corners leave the outline open, so the card doesn't look like another button.
	for x:int in [0,1]:
		for y:int in [0,1]:
			var origin:=Vector2(r.position.x if x==0 else r.end.x,r.position.y if y==0 else r.end.y)
			var dx:=Vector2.RIGHT if x==0 else Vector2.LEFT
			var dy:=Vector2.DOWN if y==0 else Vector2.UP
			c.draw_line(origin+dx,origin+dx*9,ink,1,true);c.draw_line(origin+dy,origin+dy*9,ink,1,true)
			c.draw_circle(origin+dx*4+dy*4,1.1,ink,true,-1,true)
func _show_pin(key:String)->void:
	detail=key;region_page=0;_build()
func _pin_detail(p:Control,r:Dictionary)->void:
	var key:=str(r.id);var earned:=bool(r.get("complete",false));var n:=int(r.get("cleared",0));var total:=int(r.get("total",0))
	var stage_row:=_row(_well(p,Color("e5e8cf") if earned else Color("ede3cc"),THREAD,12),12)
	var medal:=_picture(stage_row,Pins.texture(key),128 if size.x<600 else 170)
	_medal_entrance(medal,earned)
	var text:=_col(stage_row,6);text.alignment=BoxContainer.ALIGNMENT_CENTER
	_label(text,"珍藏印记" if earned else "印章图样 · 尚未获得",14,MOSS)
	_label(text,str(Pins.TITLES.get(key,key)),24,INK,true)
	_wrap_tip(text,str(Pins.STORIES.get(key,"")))
	_label(text,("%s的足迹已收齐。" % str(r.get("name",key))) if earned else ("再守住 %d 关，就能点亮本章。"%maxi(0,total-n)),15,SOFT)
	_progress(text,n,total);_label(text,"已守住 "+_count(n,total),14,MOSS)
	var actions:=_flow(p);_button(actions,"放回印章匣",_back,true,"M19PinReturn")
	_button(actions,"查看本区寻宝",_open_area.bind(key))
	var pending:Array=r.get("missing_clears",[])
	if not pending.is_empty():
		var pages:=ceili(pending.size()/8.0)
		region_page=clampi(region_page,0,pages-1)
		_label(p,"还等着你守护的地方",16,MOSS,true)
		var markers:=_flow(p)
		for i in range(region_page*8,mini(region_page*8+8,pending.size())):
			var gid:=str(pending[i])
			_button(markers,gid,func():level_requested.emit(gid),false,"M19Uncleared"+gid)
		if pages>1:
			var pg:=_flow(p)
			var prev:=_button(pg,"上一组",_turn_regions.bind(-1));prev.disabled=region_page==0
			_label(pg,"%d / %d"%[region_page+1,pages],14,SOFT).autowrap_mode=TextServer.AUTOWRAP_OFF
			var next:=_button(pg,"下一组",_turn_regions.bind(1));next.disabled=region_page>=pages-1
func _turn_regions(by:int)->void:region_page+=by;_build()
func _medal_entrance(image:Control,earned:bool)->void:
	if reduced_motion or not earned:return
	image.pivot_offset=image.custom_minimum_size*.5;image.scale=Vector2.ONE*.89;image.modulate.a=.55
	flash_tween=create_tween().set_parallel(true)
	flash_tween.tween_property(image,"scale",Vector2.ONE,.33).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	flash_tween.tween_property(image,"modulate:a",1.0,.26)
func _open_area(key:String)->void:
	treasure_area=key;treasure_page=0;select_section("treasure")
func _treasure(p:Control)->void:
	var total:Dictionary=snapshot_data.get("treasure",{})
	var owned:=int(total.get("owned",0));var all:=int(total.get("total",0))
	var intro:=_col(_well(p,Color("e8edd9"),Color("acbb91"),8),3)
	_label(intro,"田野里的旧木箱   "+_count(owned,all),19,MOSS,true);_progress(intro,owned,all)
	var regs:=_rows("regions");treasure_area=_first_id(regs,"id",treasure_area)
	var picks:=_flow(p)
	for reg:Dictionary in regs:
		var n:=int(reg.get("treasure_owned",0));var count:=int(reg.get("treasure_total",0))
		_button(picks,str(reg.get("name",""))+" "+_count(n,count),_open_area.bind(str(reg.id)),str(reg.id)==treasure_area)
	var sel:=_lookup(regs,"id",treasure_area)
	if sel.is_empty():return
	var missing:Array=sel.get("missing_levels",[])
	var n:=int(sel.get("treasure_owned",0));var count:=int(sel.get("treasure_total",0))
	var found:=count>0 and n>=count
	_label(p,("已集齐 · 本区寻宝纪念" if found else "还有宝物的关卡")+"   /   "+str(sel.get("name","")),17,MOSS,true)
	if found:
		_wrap_tip(p,"这里的宝物已全部入账。再次回来，也不会重复领奖。");return
	var pages:=maxi(1,ceili(missing.size()/8.0));treasure_page=clampi(treasure_page,0,pages-1)
	_wrap_tip(p,"胜利后才记入寻宝册。四格大箱也只算一份；点关号可在选关页找到它。")
	var routes:=_grid(p,140,4)
	for i in range(treasure_page*8,mini(treasure_page*8+8,missing.size())):
		var raw:Variant=missing[i]
		var gid:=str(raw.get("gid","") if raw is Dictionary else raw)
		var caption:=str(catalog.level_caption(gid)) if catalog!=null and catalog.has_method("level_caption") else gid
		var b:=_button(routes,caption,func():level_requested.emit(gid),false,"M19Treasure"+gid);b.size_flags_horizontal=SIZE_EXPAND_FILL
		b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;b.tooltip_text=caption
	var pager:=_flow(p)
	var prev:=_button(pager,"上一页",_turn_treasure.bind(-1));prev.disabled=treasure_page<=0
	_label(pager,"%d / %d"%[treasure_page+1,pages],14,SOFT).autowrap_mode=TextServer.AUTOWRAP_OFF
	var next:=_button(pager,"下一页",_turn_treasure.bind(1));next.disabled=treasure_page>=pages-1
func _turn_treasure(by:int)->void:
	treasure_page+=by;_build()
func _partners(p:Control)->void:
	var form_summary:Dictionary=snapshot_data.get("forms",{})
	_label(p,"亲手完成的进化   "+_count(int(form_summary.get("owned",0)),int(form_summary.get("total",32))),15,MOSS,true)
	var rows:=_rows("partners");partner_id=_first_id(rows,"id",partner_id)
	var select:=_flow(p)
	for buddy:Dictionary in rows:
		var tags:=""
		if bool(buddy.get("complete",false)):tags=" · 满册"
		_button(select,str(buddy.get("name",buddy.id))+tags,_choose_buddy.bind(str(buddy.id)),str(buddy.id)==partner_id,"M19Buddy"+str(buddy.id))
	var entry:=_lookup(rows,"id",partner_id)
	if entry.is_empty():return
	var routes:Array=entry.get("routes",[]);branch_id=_first_id(routes,"id",branch_id)
	var step:=_lookup(routes,"id",branch_id)
	if step.is_empty():return
	var badge_area:=_col(_well(p,Color("e7ead4"),Color("a8b48a"),8),5)
	var line:=_row(badge_area)
	_label(line,str(entry.get("name",partner_id)) + (" · 双枝圆满" if bool(entry.get("complete",false)) else " · 双枝成长"),19,MOSS,true)
	var route_row:=_flow(badge_area)
	for route:Dictionary in routes:
		var route_name:=_route_name(route)
		var branch:=_button(route_row,route_name+(" · 已选过" if bool(route.get("chosen",false)) else " · 未记录"),_pick_stage.bind(str(route.id),0),str(route.id)==branch_id,"M19Branch"+str(route.id))
		if catalog!=null and catalog.has_method("badge"):
			branch.icon=catalog.badge(str(route.id));branch.add_theme_constant_override("icon_max_width",23)
	var steps:=_flow(badge_area)
	for i in 3:
		var step_name:String=["原形","一进","二进"][i]
		if i>0:step_name+=" · "+("已达成" if bool(step.get("e%d"%i,false)) else "未记录")
		_button(steps,step_name,_pick_stage.bind(branch_id,i),i==stage,"M19Stage"+str(i))
	var scene:=_row(p,8)
	var vignette:=_col(_well(scene,Color("d6dfce"),Color("a7b39a"),3),1)
	vignette.size_flags_horizontal=SIZE_SHRINK_CENTER
	frame_image=_picture(vignette,null,112 if size.x<600 else 144);frame_image.name="M19BuddyMotion"
	var info:=_col(scene,4);info.alignment=BoxContainer.ALIGNMENT_CENTER
	_label(info,_route_name(step) + "   /   " + ["原形","首次进化","超级进化"][stage],18,INK,true)
	var held:=stage==0 or bool(step.get("e%d"%stage,false))
	_wrap_tip(info,("这只伙伴已经走完两条进化路线。" if entry.get("complete",false) else "免费选定方向不会点亮进化纪念。每次实际花粮进化，才会在这里留下记录。") if held else "这是形态预览，不是获得记录。备战时实际花粮完成进化后，才会点亮。")
	animations=null
	if catalog!=null and catalog.has_method("clips"):
		animations=catalog.clips(partner_id,branch_id,stage)
	if animations==null:
		_wrap_tip(info,"本次没有载入动作图。收藏状态不受影响。")
	else:
		var actions:=_flow(info)
		var played:=false
		# Production atlases alias one ordinary attack to heal/skill/aura to share the battle player.
		# Show that strip only once, with this partner's actual role, never label a corgi as a healer.
		var act_name:String={"healer":"施治","fog":"唤雾","bell":"摇铃"}.get(partner_id,"出手")
		var moves:Array=[["idle","待机"],["attack",act_name]]
		if partner_id=="bigmouth":
			moves.append(["m16_strike","护盾猛击" if branch_id=="bigmouth_cover" else "蓄力肩撞"])
			moves.append(["m12_bite","扑咬"]);moves.append(["m12_paw","挥爪"])
		moves.append(["hurt","受击"]);moves.append(["death","倒地"])
		for spec in moves:
			if not animations.has_animation(spec[0]) or animations.get_frame_count(spec[0])<=0:continue
			_button(actions,str(spec[1]),_play.bind(StringName(spec[0])),false,"M19Pose"+str(spec[0]))
			if not played:_play(StringName(spec[0]));played=true
	if bool(entry.get("complete",false)) and catalog!=null and catalog.has_method("clips"):
		var memento:=_row(_well(p,Color("e6e8cf"),Color("aba575"),6),5)
		for route:Dictionary in routes:
			var pair:SpriteFrames=catalog.clips(partner_id,str(route.id),2)
			if pair!=null and pair.has_animation("idle") and pair.get_frame_count("idle")>0:
				_picture(memento,pair.get_frame_texture("idle",0),48)
		var inscription:=_col(memento,1)
		_label(inscription,"双枝同芳  ·  "+str(entry.name),16,MOSS,true)
		_label(inscription,"两种超级进化同框，留作一路成长的纪念。",13,SOFT)
	var links:=_flow(p);_button(links,"去守卫图鉴",func():codex_requested.emit(0,partner_id),false,"M19OpenBuddyDex")
func _route_name(row:Dictionary)->String:
	if catalog!=null and catalog.paths.has(str(row.id)):return str(catalog.paths[str(row.id)].get("name",row.get("name",row.id)))
	return str(row.get("name",row.id))
func _choose_buddy(id:String)->void:partner_id=id;branch_id="";stage=0;_build()
func _pick_stage(rid:String,which:int)->void:branch_id=rid;stage=which;_build()
func _play(action:StringName)->void:
	if animations==null or not animations.has_animation(action) or animations.get_frame_count(action)<=0:return
	pose=action;index_frame=0;elapsed=0.0
	frame_image.texture=animations.get_frame_texture(action,0)
	set_process(animations.get_frame_count(action)>1 and not (reduced_motion and action==&"idle"))
func _process(delta:float)->void:
	if animations==null or not is_instance_valid(frame_image) or not frame_image.is_visible_in_tree():return
	if not frame_image.get_global_rect().intersects(get_viewport_rect()):return
	var speed:=maxf(.01,animations.get_animation_speed(pose))
	elapsed+=minf(delta,.2)
	var dur:=animations.get_frame_duration(pose,index_frame)/speed
	if elapsed<dur:return
	elapsed-=dur;index_frame+=1
	if index_frame>=animations.get_frame_count(pose):
		if not animations.get_animation_loop(pose) or (reduced_motion and pose!=&"idle"):
			if pose!=&"idle" and animations.has_animation(&"idle"):_play(&"idle")
			else:set_process(false)
			return
		index_frame=0
	frame_image.texture=animations.get_frame_texture(pose,index_frame)
func _bosses(p:Control)->void:
	var entries:=_rows("bosses");boss_gid=_first_id(entries,"gid",boss_gid)
	var groups:=_grid(p,112,7)
	for row:Dictionary in entries:
		var gid:=str(row.get("gid",""));var label:=gid
		if row.get("defeated",false):label+=" · 胜"
		var chip:=_button(groups,label,_pick_boss.bind(gid),boss_gid==gid,"M19Boss"+gid)
		chip.tooltip_text=str(row.get("name",gid));chip.size_flags_horizontal=SIZE_EXPAND_FILL
	var r:=_lookup(entries,"gid",boss_gid)
	if r.is_empty():return
	var content:=_row(_well(p,Color("ede6cc"),Color("b8a079"),9))
	var source:=""
	for key in BossArt.PROFILES:
		if str(BossArt.PROFILES[key][0])==str(r.get("id","")):source=str(key)
	if catalog!=null and (not source.is_empty() or str(r.get("id",""))=="frost_ram"):
		var portrait:=_picture(content,null,96);portrait.name="M19BossPortrait"
		Discovery.portrait(portrait,catalog.art,{"id":source,"actor":str(r.get("id","")),"boss":true})
	var data:=_col(content,4);var display_name:=str(r.get("name",boss_gid))
	_label(data,"%s   /   %s"%[display_name,boss_gid],20,INK,true)
	_label(data,str(r.get("area",""))+"  ·  第 %d 波"%int(r.get("wave",0)),15,SOFT)
	if not str(r.get("tactic","")).is_empty():_label(data,str(r.tactic),16,MOSS,true)
	var known:=false
	var statuses:=PackedStringArray()
	for spec in [["discovered","已发现"],["encountered","曾遭遇"],["defeated","已击败"],["cleared","关卡已过"]]:
		if bool(r.get(spec[0],false)):statuses.append(spec[1]);known=true
	_label(data,"  ·  ".join(statuses) if known else "此页尚无个人战绩",15,MOSS,true)
	if bool(r.get("cleared",false)) and not bool(r.get("defeated",false)):
		_wrap_tip(data,"有通关记录，没有可核实的击败记录。")
	if catalog!=null and catalog.tabs.size()>2:
		var entry:=_lookup(catalog.tabs[2],"id",boss_gid)
		if not entry.is_empty():_wrap_tip(data,str(entry.get("warn",""))+(" · "+str(entry.get("effect","")) if entry.has("effect") else ""))
	_button(_flow(p),"翻到首领图鉴",func():codex_requested.emit(2,boss_gid),false,"M19BossCodex")
func _pick_boss(gid:String)->void:boss_gid=gid;_build()
func _games(p:Control)->void:
	var entries:=_rows("games");var grid:=_grid(p,230,3)
	for i in entries.size():
		var r:Dictionary=entries[i];var id:=str(r.get("id",""))
		var note:=_col(_well(grid,Color("f7ebd0") if i%2==0 else Color("eaf0da"),THREAD,8),3)
		_label(note,"游园票根  /  %02d"%(i+1),12,SOFT)
		_label(note,str(r.get("name",id)),17,INK,true)
		var value:=int(r.get("value",0))
		var caption:=str(r.get("record","个人纪录"))+"   "+str(value)+str(r.get("unit","")) if value>0 else "暂未留下纪录"
		var record_label:=_label(note,caption,14,MOSS);record_label.name="M19Record"+id
	_button(_flow(p),"翻开我的卡册",func():album_requested.emit(),true,"M19GamesAlbum")
func _graduation(p:Control)->void:
	var gr:Dictionary=snapshot_data.get("graduation",{});var n:=int(gr.get("cleared",0));var count:=int(gr.get("total",0));var earned:=bool(gr.get("earned",false))
	var cabinet:=_col(_well(p,Color("3a594a"),Color("ab966b"),12),4)
	var line:=_row(cabinet,12)
	var item:=_picture(line,Pins.texture("graduation"),135 if size.x<580 else 174);item.name="M19GraduationPin"
	if not earned:item.modulate=Color("b6b8a4")
	_medal_entrance(item,earned)
	var poem:=_col(line,5);poem.alignment=BoxContainer.ALIGNMENT_CENTER
	_label(poem,"守护之旅  /  毕业纪念",14,GOLD)
	_label(poem,"花园守护者",26,CREAM,true)
	_label(poem,str(Pins.STORIES.graduation) if earned else "再小的一片田，也值得有人一路守到底。",16,CREAM)
	_label(poem,"已完成 · 可随时回来欣赏" if earned else "纪念章图样 · 主线全部通关后获得",14,GOLD)
	var gallery:=_flow(cabinet)
	for r:Dictionary in _rows("regions"):
		var pin:=_picture(gallery,Pins.texture(str(r.id)),42)
		if not r.get("complete",false):pin.modulate=Color("b5b8a9")
		pin.tooltip_text=str(r.get("name",r.id))
	if earned:
		_button(p,"回看毕业合影",func():graduation_requested.emit(),true,"M20GraduationReplay")
	_progress(p,n,count)
	_label(p,"守住的关卡    "+_count(n,count),16,MOSS,true)
	_wrap_tip(p,"只看主线通关足迹。不需要收齐宝物、伙伴形态、装扮或游园纪录；这枚纪念章也不会发放金币。")

