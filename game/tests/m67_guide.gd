extends "res://scripts/garden_guard/s5_field_guide.gd"
## No relocation in the G campaign. Old production / Q lesson IDs stay intact.
var inspected:bool=false

func encounter_allowed(b:Dictionary)->bool:
	return app.model.m67_active() and not garden and app.model.state.settings.tutorial and not app.guide_seen("skip.main") and app.model.is_balance_v2() and app.model.campaign.positions.has(b.get("level","")) and app.economy_dev==null and not app.save_failure and not app.store.blocked and app.editor_test_backup.is_empty() and not app.model.terminal_payment_pending

func finished(key:String)->bool:
	if key=="shift":return true
	return super.finished(key)

func select_hint(b:Dictionary)->Dictionary:
	# Foot-only inspection changes the view, not the board state in the
	# original tutorial's cached preparation stamp.
	if not inspected and b.level=="G002" and app.main_view.m3_inspect_id>=0:
		inspected=true
		last_prep_frame=-1
	return super.select_hint(b)

func preparation(b:Dictionary,selected:String)->Dictionary:
	var h:=super.preparation(b,selected)
	if b.level=="G002" and b.level not in app.model.state.profile.cleared and not b.guardians.is_empty() and selected.is_empty():
		if app.main_view.m3_inspect_id>=0:inspected=true
		if not inspected and not collapsed.has("range.foot") and h.get("id","") in ["recall","shift","M03","lanes",""]:
			for guard:Dictionary in b.guardians:
				if guard.hp>0:return Rules.hint("range.foot","guard","左键点守卫脚下，看它能打到哪。",guard.pad,"落地后位置固定；右键看属性，也可以撤回。")
	return h

func in_modal(b:Dictionary)->Dictionary:
	var h:=super.in_modal(b)
	if h.get("id","")=="route.pick":
		h.copy="选一张卡，解锁这个伙伴的进化方向。"
		h.extra="整局共享方向，每只分别花 4 粮进化。"
	if h.get("id","")=="M07":h.copy="可以从这里再试一次。下一次把守卫部署在路旁。"
	return h
