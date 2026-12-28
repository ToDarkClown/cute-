extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m3c_hunt_sprites.gd
## Active biome only: all paths are stable Gemini V2 manifest keys, not bare actor IDs.
const Art=preload("res://scripts/garden_guard/m13/generated/core/m3c_art.gd")
const FRAGMENTS={"box":["wood_splinter_1","wood_splinter_2","wood_splinter_3"],"hay":["hay_straw_1","hay_straw_2"],"vault":["brass_shard_1","brass_shard_2"]}
var bodies:Dictionary={}
var ui:Dictionary={}
var fx:Dictionary={}
var broken:Dictionary={}
var confirm:Array=[]
var dust:Array=[]
var glint:Array=[]
var missing:Array=[]

func fetch(id:String)->Texture2D:
	var value:=Art.tex(id)
	if value==null:missing.append(id)
	return value

func film(id:String,n:int)->Array:
	var result:Array=[]
	for i in n:
		var image:=Art.frame(id,i)
		if image==null:missing.append("%s#%d"%[id,i])
		result.append(image)
	return result

func prepare(region:String):
	for kind in ["box","hay","vault"]:
		var prefix="01_treasure/%s/treasure_%s_%s_"%[region,kind,region]
		var states:Dictionary={}
		for state in ["intact","damaged_light","damaged_heavy","breaking"]:states[state]=fetch(prefix+state)
		bodies[kind]=states
		broken[kind]=film(prefix+"break_sheet",8)
	for key in ["hp_bg","hp_fill","hp_frame","hp_hit_flash","hp_low_fill","hp_low_glow","claimed_badge","coin_plate","focus_frame"]:
		ui[key]=fetch("06_treasure_ui/treasure_"+key)
	confirm=film("06_treasure_ui/treasure_focus_confirm_sheet",6)
	for key in ["wood_splinter_1","wood_splinter_2","wood_splinter_3","brass_shard_1","brass_shard_2","hay_straw_1","hay_straw_2","break_dust_puff","coin_small","coin_sparkle","hit_star"]:
		fx[key]=fetch("09_effects/fx_"+key)
	dust=film("09_effects/fx_break_dust_sheet",6)
	glint=film("09_effects/fx_coin_glint_sheet",8)

static func blit(canvas:Control,tex:Texture2D,center:Vector2,size:Vector2,alpha:float=1.0):
	if tex!=null and alpha>0:canvas.draw_texture_rect(tex,Rect2(center-size*.5,size),false,Color(1,1,1,clampf(alpha,0,1)))

func hp(canvas:Control,p:Vector2,r:float,hit:float):
	var dim:=Vector2(44,10)
	var low:=r<=.35
	# The natural paper border disappears against the autumn floor without this fine backing.
	canvas.draw_line(p+Vector2(-17.5,.7),p+Vector2(17.5,.7),Color("#55392cc7"),7,true)
	canvas.draw_circle(p+Vector2(-17.5,.7),3.5,Color("#55392cc7"),true,-1,true)
	canvas.draw_circle(p+Vector2(17.5,.7),3.5,Color("#55392cc7"),true,-1,true)
	if low:blit(canvas,ui.hp_low_glow,p,dim+Vector2(5,4),.72)
	blit(canvas,ui.hp_bg,p,dim)
	var fill:Texture2D=ui.hp_low_fill if low else ui.hp_fill
	if fill!=null and r>0:
		var full:=Vector2(39,6)
		var portion:=Vector2(r,1)
		canvas.draw_texture_rect_region(fill,Rect2(p-full*.5,full*portion),Rect2(Vector2.ZERO,fill.get_size()*portion))
	blit(canvas,ui.hp_frame,p,dim)
	if hit>0:blit(canvas,ui.hp_hit_flash,p,dim,hit)

func puff(canvas,kind:String,p:Vector2,age:float,quiet:bool,credit:int,visual_size:float=1.0):
	# No tween callbacks, reward calls or cells here. A bounded read-only flourish.
	var body_size:=Vector2(48,48)*visual_size
	var body_center:=p+Vector2(0,-2)
	if age<.055 or (quiet and age<.19):
		blit(canvas,bodies[kind].breaking,body_center,body_size)
	elif not quiet and age<.72:
		blit(canvas,broken[kind][mini(7,floori((age-.055)*12))],body_center,body_size)
	if quiet:
		if age<.25:blit(canvas,fx.break_dust_puff,p,Vector2(28,19),.72-age*2)
	else:
		if age<.51:blit(canvas,dust[mini(5,floori(age*12))],p+Vector2(0,3),Vector2(44,35)*visual_size,.86)
		if age<.46:
			var parts:Array=FRAGMENTS[kind]
			var progress:=age/.46
			for i in parts.size():
				var delta:=Vector2((-1 if i%2==0 else 1)*(8+i*4)*progress,-24*sin(PI*progress)+7*progress)
				blit(canvas,fx[parts[i]],p+delta,Vector2(11,10),1.0-progress)
	if credit<=0 or age<.09:return
	var rise:=0.0 if quiet else minf(1.0,(age-.09)/.42)*9
	var label:=p+Vector2(0,-26*visual_size-rise)
	var fade:=clampf((1.15-age)/.20,0,1)
	blit(canvas,ui.coin_plate,label,Vector2(78,21),fade) # the engraved coin on the plate is already part of its PNG
	if not quiet and age<.75:
		blit(canvas,glint[mini(7,floori((age-.09)*12))],label+Vector2(-28,0),Vector2(19,19),fade)
		blit(canvas,fx.coin_sparkle,label+Vector2(30,-6),Vector2(8,8),fade)
	var pos:=label+Vector2(-20,4)
	var font:Font=canvas.get_theme_default_font()
	if canvas.app.ui_theme.default_font!=null:font=canvas.app.ui_theme.default_font
	canvas.draw_string(font,pos,"+%d 待结算"%credit,HORIZONTAL_ALIGNMENT_CENTER,56,10,Color(.26,.15,.08,fade))

