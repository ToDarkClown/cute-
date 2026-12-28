extends "res://scripts/garden_guard/s5_talent_tree.gd"
## Generated M13 runtime projection; source of truth: tests/m8_talent_tree.gd
const M13Id = preload("res://scripts/garden_guard/m13_identity.gd")
## Display projection only, mounted exclusively by the M8 menu. Never mutates
## Growth.items(), offers or formal purchase records.
const NAMES_M8:=M13Id.PERK_NAMES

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
	return M13Id.perk_benefit(id, rank)
