extends SceneTree
## Controlled fixture; use a fresh four-directory sandbox, --test-user, native serial execution.
const Honors=preload("res://scripts/garden_guard/m19/honors.gd")
const Factory=preload("res://scripts/garden_guard/m14/factory.gd")
const Save=preload("res://scripts/garden_guard/m14/save_store.gd")
class NoPublish extends "res://scripts/garden_guard/m14/save_io.gd":
	func publish_verified(_temp:String,_dest:String)->Error:return ERR_FILE_CANT_WRITE

var checks:Array=[]
var failures:Array=[]
var metrics:Dictionary={}
var receipt:=""
var store=Save.new()
var m

func ck(name:String,v:bool)->bool:
	checks.append({"name":name,"pass":v})
	if not v:failures.append(name)
	return v

func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or DisplayServer.get_name()!="headless":quit(2);return
	for a:String in args:
		if a.is_absolute_path():receipt=a;break
	if receipt.is_empty():quit(2);return
	store.player_profile=true
	if store.Paths.roots(true).has("error"):quit(2);return
	Engine.set_meta("garden_guard_player",true)
	Engine.set_meta("garden_guard_m14_campaign",true)
	call_deferred("_run")

func seed(mdl,gid:String)->bool:
	for g in mdl.campaign.predecessors(gid):
		if g not in mdl.state.profile.cleared:mdl.state.profile.cleared.append(g)
		mdl.unlock_clear(g)
	return true

func persist()->bool:
	return store.commit_model(m,str(m.state.battle.level))

func projection()->void:
	var p:Dictionary={"coins":6000,"cleared":["G300","G300","G999","L03"],"card_dex":{}}
	var state:Dictionary={"profile":p,"settings":{"s5_enemy_encounters":["encounter1.boss.iron_shell"]},"camp":{"slot_stats":{"spins":42,"wins":22,"best_lines":2}}}
	var before:=state.duplicate(true)
	var a:=Honors.from_state(state,{})
	ck("history read is pure; no new namespace",state==before and not p.has(Honors.KEY))
	ck("300 exact clear IDs, not furthest G300",a.graduation.total==300 and a.graduation.cleared==1 and not a.graduation.earned)
	ck("891 and 6 real interleaved regions",a.treasure.total==891 and a.regions.size()==6 and a.regions.all(func(r):return r.total==50))
	ck("14 individual boss nodes, no death/encounter fabricated from old clear",a.bosses.size()==14 and a.bosses.back().cleared and not a.bosses.back().defeated and not a.bosses.back().encountered)
	ck("acknowledged boss family is discovered but no node encounter inferred",a.bosses[0].discovered and a.bosses[1].discovered and not a.bosses[0].encountered)
	ck("9 game-appropriate records; slots use lines not stake",a.games.size()==9 and a.games.filter(func(r):return r.id=="play_slots")[0].value==2)
	ck("default empty partner forms, eight times two directions",a.partners.size()==8 and a.partners.all(func(it):return it.routes.size()==2) and a.forms.owned==0)
	for rid:String in Honors.Routes.ROUTES:
		ck("real direction distinct from payment: "+rid,Honors.record(p,"routes",rid,Honors.CHOSEN) and not Honors.record(p,"routes",rid,Honors.CHOSEN))
	ck("16 free selections count zero paid forms",Honors.from_state(state,{}).forms.owned==0)
	for rid:String in Honors.Routes.ROUTES:
		for flag:int in [Honors.FIRST,Honors.SECOND]:
			ck("distinct form + idempotence: "+rid+"/"+str(flag),Honors.record(p,"routes",rid,flag) and not Honors.record(p,"routes",rid,flag))
	ck("32 distinct forms and all partners complete",Honors.from_state(state,{}).forms.owned==32 and Honors.from_state(state,{}).partners.all(func(r):return r.complete))
	ck("bad IDs never written",not Honors.record(p,"routes","debug",1) and not Honors.record(p,"bosses","G018",2))
	var book:Dictionary={}
	for gid:String in Honors.Index.MAPS:
		p.cleared.append(gid)
		book[gid]={}
		for k:String in Honors.Index.MAPS[gid][1]:
			book[gid][gid+"/"+k]=203
	book.G025["G025/decorative_grass"]=1000
	var full:=Honors.from_state(state,book)
	ck("300 clears alone graduate; other collectibles not required",full.graduation.earned and full.graduation.cleared==300)
	ck("full validated boxes 891, no duplicate/unknown object counted",full.treasure.owned==891 and full.regions.all(func(r):return r.complete and r.treasure_complete and r.missing_levels.is_empty()))
	book.G025.erase("G025/box")
	var minus:=Honors.from_state(state,book)
	ck("one missing box locates real region and level",minus.treasure.owned==890 and minus.graduation.earned and minus.regions.filter(func(r):return "G025" in r.missing_levels).size()==1)
	p["m14_rewards"]={"awards":{"treasure/G025/box":{"kind":"treasure","gid":"G025","cache":"box","total":214,"credited":0}}}
	ck("full wallet victory entitlement counted once without redeem",Honors.from_state(state,book).treasure.owned==891 and p.m14_rewards.awards["treasure/G025/box"].credited==0 and p.coins==6000)
	var future:Dictionary={Honors.KEY:{"version":2,"data":"unknown"}}
	var untouched:=future.duplicate(true)
	ck("unknown schema not rewritten",not Honors.record(future,"bosses","G025",1) and future==untouched)

func paid_and_boss()->void:
	var open:Dictionary=store.open_slot("m19-honor")
	if not ck("isolated fresh slot",open.ok and not open.exists):return
	m=Factory.build("G025",seed)
	if not ck("real factory installed formal honor model",m!=null and m.has_method("m19_honor_snapshot")):return
	m.economy_persist=persist
	var b:Dictionary=m.state.battle
	var opening:int=m.state.profile.coins
	var wallet:Dictionary=m.state.profile.economy.duplicate(true)
	var owned:Dictionary=m.state.profile.cosmetics.duplicate(true)
	var old_p:Dictionary=m.state.profile.duplicate(true)
	ck("old no-field player accepted and saved",not old_p.has(Honors.KEY) and persist())
	b.food=20 # controlled fixture; not reported as an earned-grain playthrough
	var g:Dictionary={}
	for i in range(120):
		if m.place("bigmouth",i):
			g=b.guardians.back()
			break
	if not ck("real recruitment on a legal cell",not g.is_empty()):return
	# Seed selection only, then exercise both genuine paid transactions and stale ticket rejection.
	m.chosen_routes["bigmouth"]="bigmouth_bump"
	var initial:int=b.food
	var first:Array=m.quote(g.id)
	b.food=0
	ck("insufficient food records no paid form",not m.train(first) and not m.state.profile.has(Honors.KEY))
	b.food=initial
	if not ck("E1 exact paid receipt",m.train(m.quote(g.id)) and b.food==initial-4 and m.tier(g.id)==1):return
	var row:Dictionary=m.m19_honor_snapshot().partners[0].routes[0]
	ck("paid E1 is not E2 or inferred free selection",row.e1 and not row.e2 and not row.chosen)
	var messages:Array=m.m19_take_new_honors()
	ck("single local unlock feedback",messages.size()==1 and m.m19_take_new_honors().is_empty())
	ck("stale paid ticket cannot re-fire",not m.train(first) and m.m19_take_new_honors().is_empty())
	ck("E2 costs a separate four, two unique forms",m.train(m.quote(g.id)) and b.food==initial-8 and m.m19_honor_snapshot().forms.owned==2)
	ck("read-only cross-page visit and no side effects",m.m19_honor_snapshot()==m.m19_honor_snapshot() and m.state.profile.coins==opening and m.state.profile.economy==wallet and m.state.profile.cosmetics==owned)
	var native_io=store.io
	store.io=NoPublish.new()
	ck("failed publish rejected",not persist())
	store.close_slot()
	store.io=native_io
	open=store.open_slot("m19-honor")
	ck("failed publish leaves verified old bank, assets untouched",open.exists and open.payload.profile==old_p)
	ck("same unsaved honor can be checkpointed on recovery",persist())
	var disk_profile:Dictionary=m.state.profile.duplicate(true)
	store.close_slot()
	open=store.open_slot("m19-honor")
	ck("cold slot reopen preserves paid forms and all original assets",open.exists and open.payload.profile==disk_profile)
	# Set actual node at its actual configured boss wave. Spawn/departures are the real production code.
	b.wave=int(Honors.Index.BOSSES.G025[2])-1
	b.phase="battle"
	var source:Dictionary={}
	for spawn:Dictionary in m.wave_queue():
		if spawn.get("boss",false):source=spawn;break
	if not ck("actual authoritative boss row",not source.is_empty()):return
	m.combat.spawn(source)
	var e:Dictionary={}
	for it:Dictionary in b.enemies:
		if it.has("boss"):e=it;break
	if not ck("actual boss spawned",not e.is_empty()):return
	var boss:Dictionary=m.m19_honor_snapshot().bosses[0]
	ck("real spawn not defeat or completion",boss.encountered and not boss.defeated and not boss.cleared)
	e.hp=0 # controlled lethal HP; actual departures and boss-death ownership are not simulated
	m.combat.departures()
	boss=m.m19_honor_snapshot().bosses[0]
	ck("real death distinct from later level clear",boss.defeated and not boss.cleared)
	ck("non-economic event changed no currency/ownership",m.state.profile.economy==wallet and m.state.profile.coins==opening and m.state.profile.cosmetics==owned)
	b.phase="defeat"
	ck("failure pays no box and does not grant clear",not m.settle() and m.m19_honor_snapshot().treasure.owned==0 and not m.m19_honor_snapshot().bosses[0].cleared)
	ck("defeat/return/cold reopening keeps actual defeat",persist())
	store.close_slot()
	open=store.open_slot("m19-honor")
	if ck("disk ready for rebind",open.ok and open.exists):
		var m2=Factory.build("G025",func(next,_gid):return store.apply_persistent(next,open.payload))
		if ck("new real map/model instance accepts old checkpoint",m2!=null):
			var oldboss:Dictionary=m2.m19_honor_snapshot().bosses[0]
			ck("same profile across new model, no first-win invention",oldboss.defeated and not oldboss.cleared and m2.m19_honor_snapshot().forms.owned==2 and m2.m19_take_new_honors().is_empty())
	metrics={"case":"synthetic advancement, seeded branch/food, real recruit+train/real boss spawn+departures and atomic persistence","real_food_spent":initial-int(b.food),"coins_before":opening,"coins_after":m.state.profile.coins}

func _run()->void:
	projection()
	paid_and_boss()
	store.close_slot()
	var f:=FileAccess.open(receipt,FileAccess.WRITE)
	if not f:quit(3);return
	f.store_string(JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,"metrics":metrics},"  "));f.close()
	print("M19 HONORS ",checks.size()," checks; failures: ",failures)
	quit(0 if failures.is_empty() else 1)
