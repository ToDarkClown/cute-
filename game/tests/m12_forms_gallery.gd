extends SceneTree
## M12 controlled art inspection. No live combat/transactions or profile loading.
const Art=preload("res://tests/m12_corgi_library.gd")
const Wardrobe=preload("res://scripts/garden_guard/s5_cosmetic_visuals.gd")
const KINDS=["bigmouth","bell","fog","mushroom"]
const NAMES=["菜叶柯基","铃铛团子","雾团守护","蘑菇投手"]
const ROUTES=[["bigmouth_bump","bigmouth_cover"],["bell_duet","bell_watch"],["fog_corridor","fog_runner"],["mushroom_burst","mushroom_mat"]]
const LABELS=[["反撞护田","替身护卫"],["双铃乐师","守望铃骑"],["绵雨精灵","疾风精灵"],["爆破菇","森林菌灵"]]
const OTHER_KINDS=["healer","longneck","deepseek","claude"]
const OTHER_NAMES=["叶帽医师","长颈哨兵","鸡太美","萝卜猫"]
const OTHER_ROUTES=[["healer_relay","healer_leaf"],["longneck_pierce","longneck_snipe"],["deepseek_rebound","deepseek_pool"],["claude_fold","claude_trap"]]
const OTHER_LABELS=[["接力治疗","留叶护盾"],["穿垄","狙投"],["篮板","减速球印"],["火垄","余烬"]]
const M8=preload("res://tests/m8_form_view.gd")
const CurrentForms=preload("res://tests/m12_form_view.gd")
const POSES=["idle","attack","hurt","death"]
const LIFE=["idle","walk","eat","sleep_loop","pet_loop","play"]
var report:=""
var board:Control
var grid:Control
var tools:HBoxContainer
var status:Label
var pose_control:OptionButton
var renderer
var cosmetic
var framesets:Array=[]
var sprites:Array[AnimatedSprite2D]=[]
var life_mode:=false
var second_page:=false
var v2:=true
var normal_scale:=false
var failures:Array=[]
var pictures:Array=[]
var closed:=false
var capture_mode:=false

func _initialize()->void:call_deferred("setup")
func box(parent:Node,at:Vector2,sz:Vector2,color:Color)->ColorRect:
 var c:=ColorRect.new();c.position=at;c.size=sz;c.color=color;c.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(c);return c
func text(parent:Node,msg:String,at:Vector2,sz:Vector2,px:int=14)->Label:
 var l:=Label.new();l.text=msg;l.position=at;l.size=sz;l.add_theme_font_size_override("font_size",px);l.add_theme_color_override("font_color",Color("624b36"));l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;l.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(l);return l
func setup()->void:
 var args:=OS.get_cmdline_user_args()
 if args.is_empty() or not "--test-user" in args:quit(2);return
 report=args[0];capture_mode="--capture" in args
 v2=not ("--m12-art-v1" in args)
 renderer=Art.new();cosmetic=Wardrobe.new(renderer);renderer.install_wardrobe(cosmetic)
 if not FileAccess.file_exists("res://tests/m12_forms/manifest.json") or not ResourceLoader.exists("res://tests/m12_form_view.gd"):failures.append("M12 complete independent forms not installed");finish();return
 root.size=Vector2i(1280,720);root.content_scale_size=Vector2i(1280,720);root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 root.title="守住萝卜田 · M12 成长形态与生活画册（隔离）";auto_accept_quit=false;root.close_requested.connect(finish)
 board=Control.new();board.size=Vector2(1280,720);root.add_child(board)
 box(board,Vector2.ZERO,board.size,Color("eae0cb"))
 text(board,"M12 · 伙伴成长画册",Vector2(15,10),Vector2(1250,40),29)
 text(board,"八位伙伴 · 点击换页查看全部路线 · 实际图集，非实战" if v2 else "四位新进化伙伴 · 同屏真实图集 · 受控展示，非战斗/付粮",Vector2(15,51),Vector2(1250,26),15)
 tools=HBoxContainer.new();tools.position=Vector2(36,82);board.add_child(tools)
 pose_control=OptionButton.new();tools.add_child(pose_control)
 pose_control.item_selected.connect(func(_i:int):apply_pose())
 add_button("重播",func():apply_pose())
 add_button("身体形态 / 柯基生活衣柜",func():life_mode=not life_mode;rebuild())
 add_button("实景体量 / 放大查看",func():normal_scale=not normal_scale;rebuild())
 if v2:add_button("换页 · 另四位守卫",func():life_mode=false;second_page=not second_page;rebuild())
 add_button("退出",finish)
 status=text(board,"",Vector2(29,682),Vector2(1222,28),13)
 rebuild()
 if capture_mode:await capture()
func add_button(name_:String,action:Callable)->void:
 var b:=Button.new();b.text=name_;b.pressed.connect(action);tools.add_child(b)
func rebuild()->void:
 if is_instance_valid(grid):grid.free()
 grid=Control.new();grid.size=Vector2(1250,550);grid.position=Vector2(15,130);board.add_child(grid)
 sprites.clear();framesets.clear();pose_control.clear()
 if life_mode:
  for p in LIFE:pose_control.add_item({"idle":"待机","walk":"散步","eat":"吃东西","sleep_loop":"睡觉","pet_loop":"抚摸","play":"玩耍"}[p])
  for i in 4:
   var skin:String="bigmouth_garden" if i%2 else "default"
   var cap:bool=i>=2
   var frames:=Art.frame_set("life",skin)
   var s:=create_cell(Rect2(8+i*308,35,292,440),("巡田造型" if skin!="default" else "原装叶披风")+(" · 帽子+染色" if cap else ""),frames,1.6)
   if s!=null and cap:cosmetic.apply(s,"bigmouth","life",{"skin":skin,"head":"night_cap","color":"bigmouth_palette"},false)
  status.text="实际M12生活图集及既有衣柜穿戴服务 · 仅展示，不购买、不改存档"
 else:
  for p in POSES:pose_control.add_item({"idle":"待机","attack":"攻击/施法","hurt":"受击","death":"倒地"}[p])
  var actors:Array=OTHER_KINDS if second_page else KINDS
  var names:Array=OTHER_NAMES if second_page else NAMES
  var branches:Array=OTHER_ROUTES if second_page else ROUTES
  var labels:Array=OTHER_LABELS if second_page else LABELS
  for r in actors.size():
   var k:String=actors[r]
   for col in 5:
    var tier:int=0 if col==0 else 1+(col-1)%2
    var route:String="" if col==0 else str(branches[r][(col-1)/2])
    var key:=route+":"+str(tier)
    var frames:SpriteFrames=renderer.battle_frames(k) if tier==0 else M8.clips(key) if second_page else CurrentForms.clips(key)
    var title:String=names[r] if tier==0 else labels[r][(col-1)/2]+" · E"+str(tier)
    if k=="fog" and CurrentForms.is_v2_key(key):
     title=("云中雨龙" if route=="fog_corridor" else "御风白虎")+" · E"+str(tier)
    var specimen:=create_cell(Rect2(8+col*249,r*136,237,129),title,frames,0.62 if normal_scale else 1.05)
    if specimen!=null:specimen.set_meta("unchanged_base",tier==0 and k!="bigmouth")
  status.text="从左到右：基础、路线一E1/E2、路线二E1/E2 · 实际图集动画，无虚构战斗伤害"
 apply_pose()
func create_cell(rect:Rect2,title:String,frames:SpriteFrames,factor:float)->AnimatedSprite2D:
 var p:=box(grid,rect.position,rect.size,Color("f9f3e4"))
 box(p,Vector2(8,8),rect.size-Vector2(16,34),Color("d5e0bf"))
 text(p,title,Vector2(4,rect.size.y-26),Vector2(rect.size.x-8,25),14)
 if frames==null:
  failures.append("missing independent sprite frames: "+title);return null
 var s:=AnimatedSprite2D.new();s.sprite_frames=frames;s.position=Vector2(rect.size.x*.5,(rect.size.y-25)*.5);s.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
 p.add_child(s)
 var t:Texture2D=frames.get_frame_texture("idle",0)
 var fit:float=minf((rect.size.x-25)/maxf(1,t.get_width()),(rect.size.y-32)/maxf(1,t.get_height()))
 s.scale=Vector2.ONE*minf(factor,fit);sprites.append(s);framesets.append(frames);return s
func apply_pose()->void:
 if pose_control.selected<0:return
 var pose:String=(LIFE if life_mode else POSES)[pose_control.selected]
 if not life_mode and second_page:status.text="第二页：其他四位守卫及既有两条路线，沿用原动作。"
 elif not life_mode and pose=="death":status.text="16套新形态独立倒地动作；铃铛、雾团、蘑菇基础旧图仅原有受击对照，不冒充新倒地"
 elif not life_mode:status.text="从左到右：基础、路线一E1/E2、路线二E1/E2 · 实际图集动画，无虚构战斗伤害"
 for i in sprites.size():
  var sprite:=sprites[i];var frames:SpriteFrames=framesets[i]
  var fallback:String=pose
  if not frames.has_animation(pose):
   if second_page and sprite.get_meta("unchanged_base",false) and pose=="attack":
    for alternate in ["heal","skill","support_cast","aura"]:
     if frames.has_animation(alternate):fallback=alternate;break
    if fallback==pose:failures.append("missing base action "+pose);continue
   elif pose=="death" and sprite.get_meta("unchanged_base",false) and frames.has_animation("hurt"):fallback="hurt"
   else:failures.append("missing pose: "+pose);continue
  sprite.stop();sprite.play(fallback)
func snap(name_:String)->void:
 await process_frame;await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 if img==null or img.is_empty():failures.append("empty capture");return
 if img.save_png(report.get_base_dir().path_join(name_+".png"))!=OK:failures.append("save failed "+name_)
 else:pictures.append(name_+".png")
func capture()->void:
 if DisplayServer.get_name()=="headless":failures.append("native capture required");finish();return
 for index:int in range(4):
  pose_control.select(index);apply_pose()
  for sample:int in range(3):
   for s in sprites:
    s.pause()
    var n:=s.sprite_frames.get_frame_count(s.animation)
    s.set_frame_and_progress(clampi(roundi((n-1)*[0.,.50,.90][sample]),0,n-1),0.)
   await snap("M12-forms-"+POSES[index]+"-"+str(sample))
 if v2:
  second_page=true;rebuild()
  for index:int in range(4):
   pose_control.select(index);apply_pose()
   for sample:int in range(3):
    for s in sprites:
     s.pause()
     var n:=s.sprite_frames.get_frame_count(s.animation)
     s.set_frame_and_progress(clampi(roundi((n-1)*[0.,.50,.90][sample]),0,n-1),0.)
    await snap("M12-forms-page2-"+POSES[index]+"-"+str(sample))
  second_page=false
 life_mode=true;rebuild()
 for i in LIFE.size():
  pose_control.select(i);apply_pose()
  for s in sprites:
   s.pause();s.set_frame_and_progress(maxi(0,s.sprite_frames.get_frame_count(s.animation)/2),0.)
  await snap("M12-F1-life-"+LIFE[i])
 finish()
func _process(_dt:float)->bool:
 if Input.is_key_pressed(KEY_ESCAPE):finish()
 return false
func finish()->void:
 if closed:return
 closed=true
 if not report.is_empty():
  var f:=FileAccess.open(report,FileAccess.WRITE)
  if f!=null:f.store_string(JSON.stringify({"scope":"controlled native gallery; no combat, saves or purchases","complete":failures.is_empty(),"failures":failures,"pictures":pictures,"four_actors":KINDS,"eight_routes":ROUTES,"actors":(KINDS+OTHER_KINDS if v2 else KINDS),"routes":(ROUTES+OTHER_ROUTES if v2 else ROUTES),"states":40 if v2 else 20,"v2":v2},"	"));f.close()
 quit(0 if failures.is_empty() else 1)
