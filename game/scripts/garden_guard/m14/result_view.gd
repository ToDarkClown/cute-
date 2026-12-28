extends RefCounted
## Existing battle result sheet, not a standalone wallet or a second claim button.
static func install(app,body:VBoxContainer,b:Dictionary)->void:
	var r:Dictionary=b.get("m14_reward_receipt",{})
	if r.is_empty():return
	var parts:=PackedStringArray()
	var f:Callable=func(n:int)->String:return app.model.Economy.format(n)
	if int(r.treasure_quoted)>0:parts.append("寻宝实际到账 %s"%f.call(int(r.treasure_applied)))
	if int(r.pending)>0:parts.append("本局待领 %s"%f.call(int(r.pending)))
	var pending:int=app.model.m14_pending()
	var title:="本局实际到账 %s"%f.call(int(r.applied))
	var box:=body.find_child("ResultSummary",true,false) as VBoxContainer
	if not is_instance_valid(box):box=body
	elif box.get_child_count()>0 and box.get_child(0).get_child_count()>0:
		# Native banner retains the actual balance and its own theme.
		var row=box.get_child(0)
		for n in row.get_children():
			if n is Label and not str(n.text).begins_with("余额"):
				n.text=title
				break
	if not parts.is_empty():app.s4_menu.text(box," · ".join(parts),15).name="M14Payout"
	if pending>0:
		var line="待领合计 %s · 钱包有空位时自动补发"%f.call(pending)
		app.s4_menu.text(box,line,15).name="M14Pending"
