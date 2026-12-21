extends "res://tests/s5_campaign_test.gd"
## 300 reward quotes per policy, NOT 300 simulated battles. Defenses/treasures are conditional assumptions.
const GrowthProfiles=preload("res://scripts/garden_guard/s7_growth_profiles.gd")
const Spending=preload("res://scripts/garden_guard/s7_3_growth_ledger.gd")
const T=preload("res://tests/treasure_model.gd")
func project(mode:String):
	var m=Model.new()
	var opening:int=m.state.profile.coins
	var spent=0
	var partner_spent=0
	var income=0
	var box_income=0
	var purchases=[]
	var chapters=[]
	var accounts=[]
	var affordable={}
	var ids=m.campaign.ids()
	var source=""
	for n in range(ids.size()+1):
		var bxt:=0
		var normal:=0
		if n>0:
			var id=ids[n-1]
			var q=m.Economy.battle_quote(id,true,m.level(id).get("economy",{}))
			normal=int(q.base)+int(q.chapter)
			bxt=(T.GOLD.box if mode=="near" else (T.GOLD.box+T.GOLD.hay+T.GOLD.vault if mode=="all" else 0)) if n>=4 else 0
			m.state.profile.cleared.append(id);m.unlock_clear(id)
			m.add_coins(normal+bxt);income+=normal;box_income+=bxt
		var budget=floori((opening+income+box_income)*0.52)
		if n>=2:
			for t in range(1,4):
				for key in GrowthProfiles.PARTNER_PRIORITIES.balanced:
					var price=Spending.purchase(m,key,t,mini(budget-spent,floori(budget*.32)-partner_spent),n,purchases)
					spent+=price;partner_spent+=price
			for t in range(1,7):
				for key in GrowthProfiles.PRIORITIES.balanced:
					spent+=Spending.purchase(m,key,t,budget-spent,n,purchases)
		for k in { "田园浇水壶":6000,"迷你草帽":5400,"园艺皮肤":30000}:
			var price={"田园浇水壶":6000,"迷你草帽":5400,"园艺皮肤":30000}[k]
			if not affordable.has(k) and m.state.profile.coins>=price:affordable[k]=n
		check(m.state.profile.coins==opening+income+box_income-spent,"legitimate cumulative spending "+mode+" "+str(n))
		if n>0 and n%10==0:
			chapters.append({"end":ids[n-1],"first_and_chapter":income,"boxes":box_income,"spent":spent,"stars_spend":partner_spent,"balance":m.state.profile.coins,"purchase_count":purchases.size()})
	return {"policy":mode,"chapters":chapters,"purchase_log":purchases,"affordable_if_not_bought_elsewhere":affordable,"remaining":m.state.profile.coins}
func run():
	var args=OS.get_cmdline_user_args()
	if "--test-user" not in args:quit(2);return
	for mode in ["none","near","all"]:traces.append(project(mode))
	var f=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"method":"three continuous ledgers; authored first/chapters and actual unlock_clear, public growth offers/purchases, C 52% strategy with 32% star reserve. No actual battle or profile persistence. Only treasure income assumed: no hunting 0 / nearest 10 / all 60 starting G004. No replay, idle, gardens, outpost, failures, or dailies.","failures":failures,"assertions":assertions,"paths":traces},"  "))
	f.close();quit(int(not failures.is_empty()))
