extends Node2D
## Generated M13 runtime projection; source of truth: tests/m9_evolution_fx.gd
## A receipt paints once, AFTER the regular model/store transaction. Never calls
## train(), changes resources, moves a pad, or invents a hit/heal/branch event.
const Ink=preload("res://scripts/garden_guard/m13/generated/core/m9_evolution_ink.gd")
const Form=preload("res://tests/m8_form_view.gd")
const WIPE=preload("res://tests/m9_evolution_wipe.gdshader")
const DISPLAY:=1.76
const GROUP:=&"M9PaidGuardianReveals"
const SHORT={
	"bigmouth_bump":["拦咬攒劲，撞开后队","反撞更远，每波可再撞一次"],"bigmouth_cover":["替后排挡投掷时减伤","代挡架势更久，可再保护一次"],
	"healer_relay":["第二段治疗更强，可向圈外接力","接力可再传第三位伙伴"],"healer_leaf":["实疗存叶，遇险时护住伙伴","急救护盾增强，可再救一次"],
	"fog_corridor":["长雨带覆盖更远","首段阵雨后还有追加雨带"],"fog_runner":["追赶领跑者，可接棒一次","接棒后留出更长的追雨时间"],
	"bell_duet":["两位伙伴合奏，提早出手","合奏提速更强，可再次合奏"],"bell_watch":["队友受击或耗盾让护铃提早","下一拍更早，危急伙伴护盾更厚"],
	"deepseek_rebound":["篮板回场，可再补一拍","回场补拍伤害提高"],"deepseek_pool":["减速球印可滚向后队","球印滚得更远、停得更久"],
	"claude_fold":["火垄沿路向后烧","火垄可以分段再次点燃"],"claude_trap":["走出火垄，余烬继续烧","余烬可以跳给另一只来客"],
	"longneck_pierce":["叶刃可以多穿一只","第二个穿透目标伤害提高"],"longneck_snipe":["抓住远程出手前摇打断","每波可以再拦一次投掷"],
	"mushroom_burst":["拦截处再炸一次","第二次爆炸打出全额伤害"],"mushroom_mat":["成熟菌毯会主动孢爆","后来者踏入还会触发余震"]}
const SOUNDS={"bigmouth":"s5_hedge","healer":"root_rustle","fog":"s5_tide","bell":"bell_chime","deepseek":"pod_snap","claude":"s5_bean_burst","longneck":"root_rustle","mushroom":"spore_pop"}
var app
var body
var board:Control
var run:Dictionary={}
var old_pose:Dictionary={}
var new_pose:Dictionary={}
var source:Sprite2D
var dest:Sprite2D
var under
var over
var id:=-1
var paid:=0
var wave:=-1
var pad:=-1
var actor:=""
var rid:=""
var delta_line:=""
var ability:=""
var age:=0.
var span:=1.06
var restored:=false
var original_visibility:=true
var completed:=false
var calm:=false
var swapped:=false
var landed:=false
var showing_receipt:=false
var receipt_rect:=Rect2()
var size_stamp:=Vector2.ZERO
var tip_stamp:=Rect2()
var large_text:=false
var receipt_style:StyleBoxFlat
var registered_key:=""
var receipt_font:Font
var title_font_px:=16
var line_font_px:=14
var note_font_px:=12

static func picture(a,board_node:Control)->Dictionary:
	if not is_instance_valid(a) or not is_instance_valid(a.sprite):return {}
	var s:AnimatedSprite2D=a.sprite
	if s.sprite_frames==null or not s.sprite_frames.has_animation(s.animation):return {}
	var img:=s.sprite_frames.get_frame_texture(s.animation,s.frame)
	if img==null:return {}
	# Convert both anchors to board space, including M2 scaling/foot alignment.
	var bt:=board_node.get_global_transform_with_canvas().affine_inverse()
	var foot:Vector2=bt*a.get_global_transform_with_canvas()*Vector2(0,a.ground_y)
	var xf:=bt*s.get_global_transform_with_canvas()
	xf.origin-=foot
	return {"texture":img,"transform":xf,"foot":foot,"centered":s.centered,"offset":s.offset,
		"flip_h":s.flip_h,"flip_v":s.flip_v,"frames":s.sprite_frames,"pose":str(s.animation)}

static func capture(game,g:Dictionary)->Dictionary:
	if not is_instance_valid(game) or not game.model.has_method("m9_active") or not game.model.m9_active() or g.is_empty():return {}
	var m=game.model;var v=game.main_view
	if not is_instance_valid(v.board):return {}
	var pose:=picture(v.nodes.get(g.id),v.board)
	if pose.is_empty():return {}
	return {"id":int(g.id),"pad":int(g.pad),"actor":str(g.actor),"route":str(m.route_for(g.id)),
		"battle":m.state.battle,"wave":int(m.state.battle.wave),"tier":int(m.tier(g.id)),
		"receipts":m.training_receipts.size(),"stats":m.guardian_stats(g).duplicate(true),"pose":pose}

static func changes(kind:String,a:Dictionary,b:Dictionary)->String:
	var labels:Array=[]
	for pair in [["heal","治疗"],["damage","攻击"],["radius","范围"]]:
		var key:String=pair[0]
		if key=="heal" and kind!="healer":continue
		if key=="damage" and kind in ["healer","bell"]:continue
		if not a.has(key) or not b.has(key):continue
		var diff:=int(b[key])-int(a[key])
		if diff!=0:labels.append("%s %+d"%[("辅助范围" if kind in ["bell","healer"] and key=="radius" else ("射程" if key=="radius" else pair[1])),diff])
	return "   ".join(labels)

static func present(game,guard_id:int,before:Dictionary):
	if before.is_empty() or not is_instance_valid(game) or not game.model.m9_active():return null
	var m=game.model;var b:Dictionary=m.state.battle
	if not is_same(b,before.battle) or b.wave!=before.wave or b.phase!="prep" or guard_id!=before.id:return null
	var g:Dictionary=m.unit(guard_id)
	if g.is_empty() or g.hp<=0 or int(g.pad)!=before.pad or str(g.actor)!=before.actor or str(m.route_for(guard_id))!=before.route:return null
	if m.training_receipts.size()!=int(before.receipts)+1:return null
	var proof:Dictionary=m.training_receipts[-1]
	var next:int=m.tier(guard_id)
	if not next in [1,2] or next!=int(before.tier)+1 or proof.id!=guard_id or int(proof.tier)!=next or int(proof.from_tier)!=before.tier or str(proof.route)!=before.route or proof.run!=b.id or int(proof.food)!=m.PRICE:return null
	if int(proof.balance_before)-int(proof.balance_after)!=m.PRICE:return null
	var v=game.main_view;var a=v.nodes.get(guard_id)
	if not is_instance_valid(a):return null
	var key:="%s:%d"%[before.route,next]
	var frames:=Form.actual_clips(m,key)
	if frames==null:return null # Never pretend the old picture is a new form.
	if a.sprite.sprite_frames!=frames:
		v.sync_actors()
		a=v.nodes.get(guard_id)
	if not is_instance_valid(a) or a.sprite.sprite_frames!=frames or not a.get_meta("m8_art_ready",false):return null
	if a.has_method("apply_guard_facing"):a.apply_guard_facing() # M8 art-ready flag is now authoritative.
	var fresh:=picture(a,v.board)
	if fresh.is_empty() or before.pose.frames==fresh.frames:return null
	var token:="%s:%s:%s:%s"%[b.id,b.wave,proof.revision,next]
	# A retry can reuse a revision; a new real purchase has a freshly supplied
	# before snapshot and receipt object. Reject duplicate presentation of THIS receipt.
	if a.has_meta(&"m9_paid_visual_proof") and is_same(a.get_meta(&"m9_paid_visual_proof"),proof):return null
	a.set_meta(&"m9_paid_visual_proof",proof)
	for prior in game.get_tree().get_nodes_in_group(GROUP):
		if prior.board==v.board and prior.id==guard_id:prior.finish()
	var fx=new()
	fx.name="M9PaidEvolution_%d_%d"%[guard_id,next];fx.app=game;fx.body=a;fx.board=v.board;fx.run=b
	fx.old_pose=before.pose;fx.new_pose=fresh;fx.id=guard_id;fx.paid=next;fx.wave=b.wave
	fx.pad=g.pad;fx.actor=g.actor;fx.rid=before.route;fx.registered_key=token;fx.span=1.28 if next==2 else 1.06
	fx.delta_line=changes(str(g.actor),before.stats,m.guardian_stats(g))
	var info:Dictionary=m.route_info(before.route)
	fx.ability=str(SHORT[before.route][next-1]) if SHORT.has(before.route) else str(info.get("up" if next==1 else "up2","")).get_slice("。",0)
	if m.has_method("m11_active") and m.m11_active():
		var approved:Dictionary={"bigmouth_bump":["拦咬积力，撞开后队","反撞推得更远，每波可推两次"],"bell_watch":["两位队友接连受击可催铃","护铃提前，危急伙伴护盾更厚"],"deepseek_pool":["球印跟着来客向前滚","球印滚得更远、停得更久"],"claude_trap":["离开燃烧的火路可多烧一跳","余烬可以跳给另一只来客"],"fog_runner":["追赶普通来客，可接棒一次","接棒后至少还能追雨1秒"]}
		if approved.has(before.route):fx.ability=approved[before.route][next-1]
		if before.route=="longneck_snipe":fx.ability=str(info.get("up" if next==1 else "up2","")).get_slice("。",0)
	if bool(Engine.get_meta("garden_guard_player",false)):
		var words:Dictionary=preload("res://scripts/garden_guard/campaign_player_words.gd").CORGI_ROUTES
		if words.has(before.route):fx.ability=words[before.route].pulse[next-1]
	fx.position=fresh.foot;fx.z_index=19
	v.board.add_child(fx)
	return fx

func make_image(p:Dictionary,arriving:bool)->Sprite2D:
	var s:=Sprite2D.new()
	s.texture=p.texture;s.centered=p.centered;s.flip_h=p.flip_h;s.flip_v=p.flip_v;s.offset=p.offset
	s.transform=p.transform;s.texture_filter=body.sprite.texture_filter
	var rect:=s.get_rect()
	var mat:=ShaderMaterial.new();mat.shader=WIPE
	mat.set_shader_parameter("top_px",rect.position.y);mat.set_shader_parameter("height_px",rect.size.y)
	mat.set_shader_parameter("arriving",arriving)
	mat.set_shader_parameter("rim",Color("ffe19a") if paid==2 else Color("e4f6c0"))
	mat.set_shader_parameter("progress",-0.12)
	s.material=mat;add_child(s);return s

func _ready()->void:
	add_to_group(GROUP)
	under=Ink.new();under.init(actor,paid,false,rid);add_child(under)
	source=make_image(old_pose,false);dest=make_image(new_pose,true)
	over=Ink.new();over.init(actor,paid,true,rid);add_child(over)
	if is_instance_valid(body.landing):body.end_landing()
	original_visibility=body.sprite.visible;body.sprite.hide()
	receipt_font=app.ui_theme.default_font
	calm=bool(app.model.state.settings.reduced_motion)
	app.audio.sound("root_rustle",true,.92 if paid==1 else .77)
	process_priority=22
	paint()

func restore_body()->void:
	if restored:return
	restored=true
	if is_instance_valid(body) and is_instance_valid(body.sprite) and original_visibility:body.sprite.show()

func finish()->void:
	if completed:return
	completed=true;restore_body();hide();set_process(false);queue_free()

func _exit_tree()->void:
	restore_body()

func _process(dt:float)->void:
	if completed:return
	if not is_instance_valid(app) or not is_instance_valid(body) or not is_instance_valid(board) or not app.model.m9_active() or app.main_view.board!=board or not board.is_visible_in_tree() or not is_same(app.model.state.battle,run) or int(run.wave)!=wave or run.phase!="prep":
		finish();return
	var g:Dictionary=app.model.unit(id)
	if g.is_empty() or g.hp<=0 or g.pad!=pad or app.model.tier(id)!=paid or app.main_view.nodes.get(id)!=body:
		finish();return
	if app.paused:return
	calm=bool(app.model.state.settings.reduced_motion)
	age+=dt # Real presentation seconds, not combat ticks or gameplay speed.
	if age>=span+DISPLAY:finish();return
	paint()

func paint()->void:
	var t:=clampf(age/span,0.,1.)
	if not restored:
		body.sprite.hide()
		var gather:=sin(PI*clampf(t/.28,0.,1.))
		var lift:=smoothstep(.23,.58,t)*(1.-smoothstep(.68,.84,t))
		var settle:=sin(PI*clampf((t-.80)/.20,0.,1.))
		var y:=4.*gather-minf((24. if paid==2 else 17.),maxf(5.,position.y-46.))*lift+2.*settle
		if calm:y*=.21
		var u:=lerpf(-.12,1.12,smoothstep(.41,.67,t))
		for entry:Array in [[source,old_pose],[dest,new_pose]]:
			var spr:Sprite2D=entry[0]
			var xf:Transform2D=entry[1].transform
			# About the logical foot. Does not move the actual actor or right-click target.
			var factor:=Vector2(1.+.038*gather,1.-.052*gather) if not calm else Vector2.ONE
			xf=xf.scaled(factor)
			xf.origin+=Vector2(0,y)
			spr.transform=xf
			spr.material.set_shader_parameter("progress",u)
		for ink in [under,over]:
			ink.t=t;ink.calm=calm;ink.queue_redraw()
		if t>=.51 and not swapped:
			swapped=true
			app.audio.sound(SOUNDS.get(actor,"pod_snap"),true,1.16 if paid==1 else .98)
		if t>=.81 and not landed:
			landed=true
			app.audio.sound("s5_paper_seal",true,1.06 if paid==1 else .84)
		if t>=1.:
			restore_body();source.hide();dest.hide();under.hide();over.hide()
	if age>=span:
		showing_receipt=true
		var tiprect:=Rect2();var tip=app.main_view.guard_tip
		if is_instance_valid(tip) and tip.visible:tiprect=board.get_global_transform_with_canvas().affine_inverse()*tip.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,tip.size)
		if receipt_rect.size==Vector2.ZERO or size_stamp!=board.size or tip_stamp!=tiprect or large_text!=bool(app.model.state.settings.large_text):
			place_receipt(tiprect)
	queue_redraw()

func place_receipt(tiprect:Rect2)->void:
	size_stamp=board.size;tip_stamp=tiprect;large_text=bool(app.model.state.settings.large_text)
	title_font_px=19 if large_text else 16;line_font_px=18 if large_text else 15;note_font_px=14 if large_text else 12
	var width:=maxf(receipt_font.get_string_size(delta_line,HORIZONTAL_ALIGNMENT_LEFT,-1,line_font_px).x,receipt_font.get_string_size(ability,HORIZONTAL_ALIGNMENT_LEFT,-1,note_font_px).x)+30.
	width=minf(maxf(122.,width),board.size.x-8.)
	var h:=float(title_font_px+note_font_px+(line_font_px+4 if delta_line!="" else 0)+20)
	var wh:=Vector2(width,h);var obstacles:Array=[]
	if tiprect.has_area():obstacles.append([tiprect,80.])
	for peer in get_tree().get_nodes_in_group(GROUP):
		if peer!=self and peer.board==board and peer.showing_receipt and not peer.completed:obstacles.append([peer.receipt_rect.grow(4.),45.])
	var view=app.main_view
	for node in [view.phase_title.get_parent() if is_instance_valid(view.phase_title) else null,view.objective_hud]:
		if is_instance_valid(node) and node is Control and node.is_visible_in_tree():
			var r:Rect2=board.get_global_transform_with_canvas().affine_inverse()*node.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,node.size)
			if r.has_area() and r.get_area()<board.size.x*board.size.y*.5:obstacles.append([r,18.])
	for g:Dictionary in run.guardians:
		if g.hp<=0:continue
		var p:Vector2=app.model.pad_position(g.pad)
		obstacles.append([Rect2(p-Vector2(22,45),Vector2(44,49)),8. if int(g.id)==id else 3.])
	var best:=INF
	for offset:Vector2 in [Vector2(0,-64.-h*.5),Vector2(-width*.53,-45.-h*.5),Vector2(width*.53,-45.-h*.5),Vector2(0,16.+h*.5),Vector2(-width*.7,-h),Vector2(width*.7,-h),Vector2(-width*.55,24.),Vector2(width*.55,24.)]:
		var point:Vector2=(position+offset-wh*.5).clamp(Vector2(4.,7.),(board.size-wh-Vector2(4.,4.)).max(Vector2(4.,7.)))
		var rect:=Rect2(point,wh)
		var score:=rect.get_center().distance_to(position+Vector2(0,-64.-h*.5))*.57
		for o in obstacles:score+=rect.intersection(o[0]).get_area()*float(o[1])
		if score<best:best=score;receipt_rect=rect
	receipt_style=StyleBoxFlat.new()
	receipt_style.bg_color=Color("3c514d") if paid==1 else Color("634a36")
	receipt_style.border_color=Color("c9dfb2") if paid==1 else Color("ecc077")
	receipt_style.set_border_width_all(1);receipt_style.set_corner_radius_all(9)
	receipt_style.shadow_color=Color(0.11,.10,.08,.28);receipt_style.shadow_size=2;receipt_style.shadow_offset=Vector2(0,2)

func _draw()->void:
	if completed or not showing_receipt or not receipt_rect.has_area() or receipt_style==null:return
	var elapsed:=age-span
	var fade:=1.-smoothstep(DISPLAY-.26,DISPLAY,elapsed)
	self_modulate.a=clampf(fade,0.,1.)
	var drift:=0. if calm else -2.*smoothstep(0.,DISPLAY,elapsed)
	var rect:=Rect2(receipt_rect.position-position+Vector2(0,drift),receipt_rect.size)
	draw_style_box(receipt_style,rect)
	var at:=rect.position+Vector2(10,6+title_font_px)
	draw_string(receipt_font,at,"进化成功！" if paid==1 else ("超级进化成功！" if app.model.has_method("m11_active") and app.model.m11_active() else "二次进化！"),HORIZONTAL_ALIGNMENT_LEFT,rect.size.x-18,title_font_px,Color("d9f6b8") if paid==1 else Color("ffe1a0"))
	if delta_line!="":
		at.y+=line_font_px+4;draw_string(receipt_font,at,delta_line,HORIZONTAL_ALIGNMENT_LEFT,rect.size.x-18,line_font_px,Color("e4ffc2") if paid==1 else Color("fff3a7"))
	at.y+=note_font_px+4
	draw_string(receipt_font,at,ability,HORIZONTAL_ALIGNMENT_LEFT,rect.size.x-18,note_font_px,Color("d9e6d9") if paid==1 else Color("f4e2ce"))
