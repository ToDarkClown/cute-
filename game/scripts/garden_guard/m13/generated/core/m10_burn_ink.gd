extends Node2D
## Generated M13 runtime projection; source of truth: tests/m10_burn_ink.gd
## One actor-adjacent canvas for M10. The ground canvas remains underneath actors.
## Read the actual visible ActorView anchor each frame (including spacing, hopping
## and knock offsets). Multiple sources share the SAME lower-body treatment.
const Art=preload("res://scripts/garden_guard/m13/generated/core/m9_fire_ink.gd")
const Shape=preload("res://scripts/garden_guard/m13/generated/core/m10_spacing.gd")
var terrain
var capture_mode:=false
var last_drawn:Dictionary={} # Only populated during the dedicated native witness.

func _ready()->void:
	capture_mode="--check=m10-fire" in OS.get_cmdline_user_args()

func _process(_dt:float)->void:
	if is_instance_valid(terrain) and not terrain.burn_states.rows.is_empty() and not terrain.app.paused:queue_redraw()

static func geometry(view,row:Dictionary)->Vector2:
	var natural:Vector2=Shape.body(str(row.actor),bool(row.boss))
	var native:=maxf(.01,float(view.sprite_factor))
	return Vector2(clampf(natural.x*absf(view.sprite.scale.x)/native,24.,112.),
		clampf(natural.y*absf(view.sprite.scale.y)/native,24.,112.))

func _draw()->void:
	if capture_mode:last_drawn.clear()
	if not is_instance_valid(terrain) or not is_instance_valid(terrain.app.main_view):return
	var app=terrain.app
	var m=app.model
	if m.state.battle.get("phase","")!="battle" or app.main_view.presentation_hidden():return
	var calm:bool=m.state.settings.reduced_motion
	var tick:int=terrain.burn_states.old_tick
	for id in terrain.burn_states.rows:
		var row:Dictionary=terrain.burn_states.rows[id]
		var view=app.main_view.nodes.get(id)
		if not is_instance_valid(view) or not view.visible or view.underground or not is_instance_valid(view.sprite):continue
		var foot:Vector2=view.position+view.hare_ground_shift+view.knock_shift-Vector2(0,view.knock_air+view.hare_air)+Vector2(0,view.ground_y)
		var size:=geometry(view,row)
		var edge:=size.x*.43
		# Even a small slime keeps its central face and all of its lower health bar.
		# Tile tips stay within the bottom ~44% of the actual scaled body.
		var h:=clampf(size.y*.39,12.,27.)
		var w:=clampf(size.x*.40,17.,24.)
		var clock:=0. if calm else float(tick)
		var facing:= -1. if view.sprite.flip_h else 1.
		if row.burn:
			paired_burn(foot,edge,h,w,clock,int(id),calm)
			if row.ember:ember_accent(foot,edge,w,clock,int(id),facing,calm)
		elif row.ember:
			# The bright, single trailing tongue differs from the two darker
			# ground-contact side tongues. It follows only a live real carrier.
			var aft:=foot+Vector2(facing*edge,-4.)
			Art.flame(self,aft,h*1.06,w,clock,int(id)+4,true,.98)
			ember_accent(foot,edge,w,clock,int(id),facing,calm)
		var pulse_age:=tick-int(row.pulse_tick)
		if pulse_age>=0 and pulse_age<=5:injury(foot,edge,h,w,pulse_age,row.pulse_leg=="fire_afterburn" or row.pulse_leg=="fire_spark",calm)
		if capture_mode:
			last_drawn[id]={"foot":foot,"body_size":size,"mode":row.mode,
				"persistent_sources":row.source_ids.size(),"pulse_age":pulse_age if pulse_age<=5 else -1,
				"pulse_leg":row.pulse_leg,"band_top":foot.y-(h*1.06*.86+4.),
				"band_bottom":foot.y+1.}

func paired_burn(foot:Vector2,edge:float,h:float,w:float,clock:float,seed_id:int,calm:bool)->void:
	for side in [-1.,1.]:
		var p:=foot+Vector2(side*edge,-3.8)
		# Short translucent rim along the lower outside of the body, never a
		# silhouette-wide modulate and never a complete ring around the monster.
		var rim:=PackedVector2Array([foot+Vector2(side*edge*.72,-2.2),
			foot+Vector2(side*edge*1.03,-4.8),foot+Vector2(side*(edge+1.4),-h*.56)])
		draw_polyline(rim,Color(.91,.38,.14,.74),2.1,true)
		var flicker:=1. if calm else .88+.12*sin(clock*.43+float(seed_id)*.31+side*2.4)
		var height:=h*flicker*(1. if side>0 else .86)
		Art.flame(self,p,height,w,clock+(3. if side>0 else 0.),seed_id+int(side*5.),side>0,.96)

func ember_accent(foot:Vector2,edge:float,w:float,clock:float,seed_id:int,side:float,calm:bool)->void:
	# Golden, sparse drifting sparks follow the same side of the body.
	# No second continuous overlay when two cats hit the same victim.
	for i in (1 if calm else 2):
		var u:=.32 if calm else fposmod(clock*.16+float(seed_id)*.121+float(i)*.49,1.)
		var at:=foot+Vector2(side*(edge+1.5+5.5*u),-4.-7.*u)
		Art.tile(self,3,2,at,Vector2(maxf(6.,w*.34),10.-3.*u),.88-.38*u,side*.40)

func injury(foot:Vector2,edge:float,h:float,w:float,age:int,after:bool,calm:bool)->void:
	var q:=clampf(float(age)/5.,0.,1.)
	var alpha:=1.-q
	# Actual HP receipt only. On a new hit the orange outline flashes
	# into two/three short sparks, and then clears without adding damage.
	for side in [-1.,1.]:
		var p:=foot+Vector2(side*(edge+1.+q*5.),-3.5-q*4.)
		Art.tile(self,3,2,p,Vector2(w*.55,10.8 if after else 8.6),alpha,side*.44)
		draw_line(p+Vector2(-side*2.6,2.),p+Vector2(side*1.4,-1.4),Color(1.,.82,.35,alpha),1.8,true)
		if after and not calm:
			var p2:=p+Vector2(side*3.5,-h*.24)
			Art.tile(self,3,2,p2,Vector2(5.5,7.5),alpha*.78,side*.30)

