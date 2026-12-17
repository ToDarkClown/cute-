extends RefCounted
## One plot, real visible time, explicit wish and collection transactions.
var model_ref: WeakRef
var m: RefCounted:
	get:return model_ref.get_ref()
func _init(model: RefCounted) -> void:model_ref=weakref(model)

static func install(s: Dictionary) -> void:
	s.camp.materials={"leaf":0,"root":0,"bean":0};s.camp.wishes={};s.camp.active_wish="";s.camp.claimed=[]
	s.camp.friendship={"bigmouth":0,"healer":0,"longneck":0,"fog":0,"mushroom":0,"bell":0}
	s.camp.collections=[];s.camp.theme="";s.camp.auto_care=false;s.camp.auto_mode="wish";s.camp.auto_seed="daikon"
	s.camp.auto_status="托管已关闭";s.camp.visitor="";s.camp.visitor_seen=[];s.camp.visitor_gifted=[];s.camp.visitor_counter=0
	s.camp.guide_seen=false;s.camp.raid_elapsed=-1.0

func wish() -> Dictionary:return m.lookup(m.rules.wishes,m.state.camp.active_wish)
func progress(id: String) -> Dictionary:
	var c=m.state.camp
	if not c.wishes.has(id):c.wishes[id]={"delivered":{"leaf":0,"root":0,"bean":0},"action":false}
	return c.wishes[id]

func available(w: Dictionary) -> bool:return w.actor in m.state.profile.unlocked and (w.parent==null or w.parent in m.state.camp.claimed)

func select_wish(id: String) -> bool:
	var w=m.lookup(m.rules.wishes,id)
	if w.is_empty() or not available(w) or id in m.state.camp.claimed:return false
	m.state.camp.active_wish=id;progress(id);return true

func need(material: String) -> int:
	var w=wish()
	if w.is_empty() or w.id in m.state.camp.claimed:return 0
	return maxi(0,w.materials.get(material,0)-progress(w.id).delivered.get(material,0))

func ready() -> bool:
	var w=wish()
	if w.is_empty() or w.id in m.state.camp.claimed:return false
	for material in w.materials:
		if need(material)>0:return false
	return progress(w.id).action

func deliver() -> bool:
	var c=m.state.camp;var w=wish();var used=0
	if w.is_empty():return false
	for material in w.materials:
		var amount=mini(need(material),c.materials[material]);c.materials[material]-=amount;progress(w.id).delivered[material]+=amount;used+=amount
	return used>0

func action(kind: String) -> void:
	var w=wish()
	if not w.is_empty() and not w.id in m.state.camp.claimed and w.action==kind:progress(w.id).action=true

func claim() -> bool:
	if not ready():return false
	var c=m.state.camp;var w=wish()
	c.claimed.append(w.id);c.collections.append(w.reward_alias);c.friendship[w.actor]=maxi(c.friendship[w.actor],w.tier)
	if w.reward_kind=="hanging" and not w.reward_alias in m.state.profile.decor:m.state.profile.decor.append(w.reward_alias)
	c.active_wish="";return true

func farm(crop_id: String = "daikon", gift: bool = false) -> String:
	var c=m.state.camp
	if not c.crop:
		if not crop_id in m.state.profile.crops:return "这种种子还未解锁"
		c.crop=true;c.crop_id=crop_id;c.remaining=float(m.crop(crop_id).desktop_seconds);c.watered=false;c.cycle+=1
		return "播种了"+m.crop_name(crop_id)
	if c.remaining>0:return m.crop_name(c.crop_id)+"正在慢慢长大"
	if c.cycle in c.harvested:return "已经收下这一株"
	var material=m.rules.camp.crop_materials[c.crop_id];var delivery=need(material)>0
	if not gift and not delivery and c.materials[material]>=3 and m.state.profile.supply>=3:return "材料和补给都满了，成熟作物先留在田里，也可以送给伙伴"
	c.harvested.append(c.cycle);c.crop=false
	# Stable cycles make replayed presentation unable to award twice.
	if c.harvested.size()>128:c.harvested=c.harvested.slice(-128)
	if gift:return "已送给伙伴 · 不增加奖励"
	var message=""
	if delivery:progress(wish().id).delivered[material]+=1;message="已交付当前心愿"
	elif c.materials[material]<3:c.materials[material]+=1;message="材料 +1"
	if m.state.profile.supply<3:m.state.profile.supply+=1;message+=" · 补给 +1"
	return message

func water() -> bool:
	var c=m.state.camp
	if not c.crop or c.remaining<=0 or c.watered:return false
	c.watered=true;c.remaining=maxf(0,c.remaining-15);action("water");return true

func care(kind: String) -> bool:
	var c=m.state.camp
	if kind=="sleep":c.sleep=not c.sleep;return true
	if not kind in ["pet","feed"] or c.care_in>0:return false
	c.sleep=false;c.care_in=20.0;action(kind);return true

func visitor_interact(kind: String) -> bool:
	var c=m.state.camp;var v=m.lookup(m.rules.visitors,c.visitor)
	if v.is_empty() or not kind in ["hello","gift","later"]:return false
	if kind=="gift":
		if c.materials[v.gift_material]<=0:return false
		c.materials[v.gift_material]-=1
		if not v.id in c.visitor_gifted:c.visitor_gifted.append(v.id)
	if kind!="later":
		if not v.id in c.visitor_seen:c.visitor_seen.append(v.id)
		action("visitor")
	c.visitor="";c.raid_elapsed=-1.0;c.raid_in=120.0;return true

func auto_seed() -> String:
	var c=m.state.camp
	if c.auto_mode=="fixed":return c.auto_seed if c.auto_seed in m.state.profile.crops else ""
	var w=wish()
	if w.is_empty():return ""
	for id in ["leafy","daikon","edamame"]:
		if need(m.rules.camp.crop_materials[id])>0:
			if id in m.state.profile.crops:return id
	return ""

func tick(dt: float, visible: bool = true) -> void:
	if m.state.mode!="desktop" or not visible or dt>2 or dt<0:return
	var c=m.state.camp;c.online+=dt;c.care_in=maxf(0,c.care_in-dt)
	if c.crop:c.remaining=maxf(0,c.remaining-dt)
	if not c.visitor.is_empty():c.raid_elapsed=minf(8,c.raid_elapsed+dt)
	else:
		c.raid_in=maxf(0,c.raid_in-dt)
		if c.raid_in<=0:
			c.visitor=m.rules.visitors[c.visitor_counter%6].id;c.visitor_counter+=1;c.raid_id+=1;c.raid_elapsed=0.0
	if not c.auto_care:c.auto_status="托管已关闭";return
	if ready():c.auto_status="心愿已完成 · 等你领取，托管暂停中";return
	var seed=auto_seed()
	if seed.is_empty():c.auto_status="托管暂停 · 所需材料已齐或种子尚未解锁";return
	var material=m.rules.camp.crop_materials[seed]
	if need(material)<=0 and c.materials[material]>=3:c.auto_status="材料已满 · 托管暂停中";return
	if not c.crop:farm(seed);c.auto_status="已自动播种";return
	if not c.watered and c.remaining>0:water();c.auto_status="已浇水 · 等待成熟";return
	if c.remaining<=0:c.auto_status=farm(c.crop_id)
	else:c.auto_status="正在照料"+m.crop_name(c.crop_id)

func status() -> String:
	var c=m.state.camp;var w=wish()
	if w.is_empty():return "选一条伙伴心愿，收集照片、挂饰和配色"
	if ready():return w.title+" · 已完成，去营地领取收藏"
	var needs=[]
	for material in w.materials:
		if need(material)>0:needs.append({"leaf":"叶菜","root":"萝卜","bean":"毛豆"}[material]+str(need(material))+"份")
	if not progress(w.id).action:needs.append({"pet":"摸摸一次","feed":"喂食一次","water":"浇水一次","visitor":"与访客打招呼"}[w.action])
	return w.title+" · 还差"+"、".join(needs)+" · 奖励："+{"photo":"照片","hanging":"挂饰","theme":"配色"}[w.reward_kind]
