extends "res://tests/m45_session.gd"
## Instantiated only by the headless natural-play observer; never installed by the manual launcher.
var q_contacts:Dictionary={}
var q_impact:Dictionary={}
var q_recoveries:Dictionary={}
func tick()->void:
	var b:Dictionary=state.battle;var wi:int=int(b.get("wave",-1));var at:int=int(b.get("tick",-1))
	var fighting:bool=b.get("phase")=="battle";var before:Dictionary=left.duplicate() if fighting else {}
	super.tick()
	if not fighting:return
	for e:Dictionary in events:
		if e.kind not in ["hit","s5_block"]:continue
		var g:Dictionary=unit(int(e.get("from",-1)))
		if g.is_empty() or not g.has("pad"):continue
		var receipt:Dictionary=e.get("t10_receipt",{})
		if e.kind=="hit" and (int(e.get("amount",0))<=0 or (receipt.has("hp") and receipt.hp<=0 and int(receipt.get("shield",0))<=0)):continue
		var who:String=g.actor
		if not q_impact.has(who):q_impact[who]={"hit_events":0,"hit_amount":0,"block_events":0,"first_wave":wi+1,"first_tick":at,"foot":m1_layout().pad_to_cell[g.pad]}
		var row:Dictionary=q_impact[who]
		if e.kind=="hit":
			row.hit_events+=1;row.hit_amount+=int(e.amount)
		else:row.block_events+=1
	if not q_contacts.has(wi):
		for e:Dictionary in events:
			if e.kind!="hit" or int(e.get("amount",0))<=0:continue
			var from:int=int(e.get("from",-1));var g:Dictionary=unit(from)
			if g.is_empty() or not g.has("pad"):continue
			var receipt:Dictionary=e.get("t10_receipt",{})
			if receipt.has("hp") and receipt.hp<=0 and int(receipt.get("shield",0))<=0:continue
			q_contacts[wi]={"tick":at,"id":from,"actor":g.actor,"foot":m1_layout().pad_to_cell[g.pad],"target":e.get("to"),"damage":e.amount,"receipt":receipt.duplicate(true)}
			break
	for key in before:
		if before[key]>0 and int(left.get(key,1))==0:q_recoveries[key]={"wave":wi+1,"tick":at}
