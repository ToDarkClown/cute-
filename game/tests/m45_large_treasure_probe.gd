extends RefCounted
## Player input first; exact break/retry/payout/endpoint boundaries are isolated model fixtures.
const G=preload("res://tests/m1_g134_gallery.gd")
const Shop=preload("res://tests/m3_play_gallery.gd")
const Coin=preload("res://tests/m45_treasure_reward.gd")
static func run(t)->void:
	var m=t.app.model;var b:Dictionary=m.state.battle;var v=t.app.main_view
	var h=t.app.get_node("ReworkPresentation").hunt
	var lay:Dictionary=m.m1_layout()
	var key:="";var feet:Array=[]
	for k:String in lay.boxes:
		var f:Array=m.m1_box_feet(k)
		t.verify(f.size() in [1,4] and m.left[k]==m.treasure_life(k),"one logical life per item "+k)
		if f.size()==4:key=k;feet=f
	if key.is_empty():
		t.verify(false,"choose a candidate with a real four-cell cache for this probe");return
	var prize:int=m.treasure_coin(key)
	var v5:bool=m.has_method("v5_reward_active") and m.v5_reward_active()
	var start_hp:int=m.left[key];var formal_coins:int=m.state.profile.coins
	t.verify(start_hp==maxi(50,2*int(m.LIFE[key])) and prize>=(100 if v5 else 200) and prize<=9999,"size-derived life and bounded per-UID award")
	var counts:=[0,0,0,0]
	for i in 10000:
		var n:=Coin.sample(i,121,v5)
		counts[0 if n<=(600 if v5 else 300) else (1 if n<=1000 else (2 if n<=5000 else 3))]+=1
	t.verify(counts==[9500,400,90,10],"all 10000 tickets classified")
	# Both endpoints in every tier, for both rules. Keep old exact checks even when testing V5.
	for legacy_or_v5:bool in [false,true]:
		var bounds:Array=[[0,9499,100,600],[9500,9899,601,1000],[9900,9989,1001,5000],[9990,9999,5001,9999]] if legacy_or_v5 else [[0,9499,200,300],[9500,9899,301,1000],[9900,9989,1001,5000],[9990,9999,5001,9999]]
		for band:Array in bounds:
			for edge:int in [int(band[0]),int(band[1])]:
				t.verify(Coin.sample(edge,0,legacy_or_v5)==band[2] and Coin.sample(edge,int(band[3])-int(band[2]),legacy_or_v5)==band[3],"inclusive boundaries at ticket %d (v5=%s)"%[edge,legacy_or_v5])
	for c:int in feet:
		t.verify(m.m1_cell_state(c)=="treasure" and not m.placement_error("bigmouth",lay.cell_to_pad[c]).is_empty(),"real closed foot "+str(c))
		await G.tap(t,c)
		t.verify(h.preview_key==key and h.at_point(G.p(c))==key,"four real mouse positions select the same UID "+str(c))
	await t.shot("treasure-01-four-feet")
	for i in b.plots.size():
		if m.mature(i):await t.click_control(v.plot_buttons[i])
	var best:=-1;var score:=-INF;var radius:float=m.stats("longneck").radius
	for c:int in Shop.free_ids(m):
		var d:float=m.treasure_distance(key,G.p(c))
		if d>radius-1:continue
		var entrant:=INF
		for lane in lay.lane_meta:entrant=minf(entrant,G.p(c).distance_to(G.p(lane.start_cell.x+15*lane.start_cell.y)))
		var rank:=entrant-d*.45
		if rank>score:score=rank;best=c
	if best<0 or await Shop.buy(t,"longneck",best)<0:t.verify(false,"affordable normal archer near large target");return
	var g:Dictionary=b.guardians.back()
	await t.click_control(v.start)
	await G.tap(t,int(feet[-1]))
	t.verify(b.phase=="battle" and m.order==key,"last covered foot issues real hunt order")
	var now:=Time.get_ticks_msec()
	while Time.get_ticks_msec()-now<8500 and b.phase=="battle" and int(h.display_durability(key))==start_hp:await t.frames(2)
	var actual_hit:bool=int(h.display_durability(key))<start_hp
	t.verify(actual_hit,"real arrow visibly strikes the shared HP");await t.shot("treasure-02-hit")
	# Deliberately control final-hit boundary, not a claim that the archer alone opened it.
	var baseline:int=m.m3_free_cells();var pre:int=m.pending()
	for i in int(m.left[key]):m.chip(key,g,"splash",m.points[key])
	m.chip(key,g,"splash",m.points[key])
	await t.frames(2)
	for c:int in feet:t.verify(m.m1_cell_state(c)=="free" and h.at_point(G.p(c))!=key,"all four freed exactly once: "+str(c))
	t.verify(m.m3_free_cells()==baseline+4 and m.pending()==pre+prize and m.paid==0,"one pending prize, four available feet, no instant money")
	await t.shot("treasure-03-four-open")
	# Simulate explicit loss at the exact boundary, then use the genuine rollback/retry.
	b.phase="defeat";m.settle_trial()
	t.verify(m.paid==0 and m.claimed.is_empty() and m.retry_wave(),"defeat does not pay; native retry accepted")
	b=m.state.battle
	for c:int in feet:t.verify(m.m1_cell_state(c)=="treasure","failed-wave rollback covers "+str(c))
	t.verify(m.left[key]==start_hp and m.treasure_coin(key)==prize,"retry restores same HP / same roll")
	for i in int(m.left[key]):m.chip(key,g,"splash",m.points[key])
	b.phase="victory";m.settle_trial();m.settle_trial()
	t.verify(m.paid==prize and m.session_coins()==prize and m.pending()==0 and m.state.profile.coins==formal_coins,"idempotent simulated wallet only")
	t.verify(m.restart_campaign(),"genuine fresh challenge after fixture settlement")
	t.verify(m.treasure_coin(key)==prize and m.left[key]==start_hp and m.claimed.has(m.mission+"/"+key),"replay restores the object, not a new reward")
	for i in int(m.left[key]):m.chip(key,g,"splash",m.points[key])
	t.verify(m.pending()==0,"rebreaking the same large item makes no payable balance")
	t.opening["large_treasure"]={"kind":key,"feet":feet,"hp":start_hp,"normal_coin_proportion":"95%","coin":prize,"real_arrow":actual_hit,"rates_out_of_10000":counts,"mode":"GUI paid archer and genuine order; controlled final-hit, loss and victory boundaries, not a natural clear"}
