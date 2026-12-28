extends "res://scripts/garden_guard/s5_talent_tree.gd"
## Display projection only, mounted exclusively by the M8 menu. Never mutates
## Growth.items(), offers or formal purchase records.
const NAMES_M8:={"paper_reach":"掷远","paper_guard":"添薪","paper_damage":"烈果","paper_health":"耐火绒","spec_claude":"绵延火垄","spec_fog":"雨势延留"}

func refresh_nodes()->void:
	super.refresh_nodes()
	for id:String in NAMES_M8:
		if captions.has(id):
			captions[id].text=NAMES_M8[id]
			buttons[id].accessibility_name=str(buttons[id].accessibility_name).replace(str(Growth.items()[id].name),str(NAMES_M8[id]))

func update_selection()->void:
	super.update_selection()
	if not is_instance_valid(tip) or inspected.is_empty() or inspected not in NAMES_M8:return
	var id:=inspected
	var offer:Dictionary=app.model.growth_offer(id)
	tip.title.text=category(id)+" · "+str(NAMES_M8[id])
	var dep:String=str(Growth.items()[id].get("parent",""))
	if dep in NAMES_M8:tip.prerequisite.text=tip.prerequisite.text.replace(str(Growth.items()[dep].name),str(NAMES_M8[dep]))
	if id not in ["paper_guard","paper_reach","spec_claude","spec_fog"]:return
	var step:int=int(offer.rank)
	tip.total.text=benefit(id,step)
	if not offer.maxed:
		tip.future.text=benefit(id,step+1)
		tip.effect.text=benefit(id,1)
	if tip.ladder.visible:
		for rank in range(1,1+int(offer.maximum)):
			var index:int=rank*tip.ladder.columns+3
			if index<tip.ranks.size():tip.ranks[index].text=benefit(id,rank)

func benefit(id:String,rank:int)->String:
	if rank==0:return "尚未解锁"
	match id:
		"paper_reach":return "火萝卜基础投掷距离 +12；左键查看实战射程。"
		"spec_fog":return "强雨时间 +%.1f 秒；减速只取最强。"%(float(rank)*0.2)
		_:return "同路火区总长 +%d；同类加成合计最多 +16。"%(4*rank)
