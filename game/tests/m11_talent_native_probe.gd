extends RefCounted
## Actual pointer input only. Run from a real newly progressed G003, not a
## wallet-seeded preview. This helper never invokes purchase(), buy_growth(),
## guide_mark(), give(), or presses the tutorial button for the player.
const Policy=preload("res://tests/m11_skill_rules.gd")
const Bought:="m11.talent.help.purchased"
static func click(t,pos:Vector2,double_:bool)->void:
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;e.double_click=double_ and down
		e.position=pos;e.global_position=pos
		t.root.push_input(e,true)
		await t.process_frame
	await t.frames(2)
static func run(t)->void:
	var app=t.app
	var m=app.model
	var b:Dictionary=m.state.battle
	if not m.has_method("m11_active") or not m.m11_active() or b.level!="G003" or b.phase!="prep" or "G003" in m.state.profile.cleared:
		t.verify(false,"requires newly arrived M11 G003 preparation");return
	# An isolated early-level quick launch is useful for visual diagnosis but
	# cannot substitute for a live progression through the real first two levels.
	var continued:bool=not m.m67_quick and "G001" in m.state.profile.cleared and "G002" in m.state.profile.cleared
	t.opening["m11_talent_provenance"]={"continued":continued,"quick":m.m67_quick}
	var recommended:Dictionary=Policy.talent_recommendation(m)
	t.verify(not recommended.is_empty() and recommended.get("id","")=="roots" and recommended.get("affordable",false),"unbought real first purchase candidate")
	if recommended.is_empty() or not recommended.affordable:return
	var key:String=recommended.id
	var purse:int=m.state.profile.coins
	var rank:int=m.growth_offer(key).rank
	var button:Button=app.main_view.find_child("TalentButton",true,false)
	t.verify(is_instance_valid(button) and button.is_visible_in_tree(),"real talent entry reachable")
	if not is_instance_valid(button):return
	await t.click_control(button);await t.frames(6)
	var tree:Control=app.modal.find_child("TalentTree",true,false)
	var words:Label=app.modal.find_child("M11TalentInstruction",true,false)
	var ring:Control=app.modal.find_child("M11TalentTargetRing",true,false)
	var ack:Button=app.modal.find_child("M11TalentAcknowledge",true,false)
	if not is_instance_valid(tree) or not is_instance_valid(words) or not is_instance_valid(ring) or not is_instance_valid(ack):
		t.verify(false,"missing native G003 coach/ring");return
	var target:Control=tree.buttons[key]
	t.verify(ring.get_parent()==target and ring.mouse_filter==Control.MOUSE_FILTER_IGNORE,"real node highlighted; overlay cannot intercept")
	t.verify(ack.text=="知道了" and words.text.contains(str(purse)) and words.text.contains(str(recommended.cost)) and words.text.contains(str(recommended.gain)),"real quote/balance/effect and one teaching acknowledgment")
	t.verify(m.state.profile.coins==purse and not m.read_lessons.has(Bought),"opening not a purchase")
	await t.shot("m11_g003_talent_before")
	var mouse:Vector2=target.get_global_transform_with_canvas()*(target.size*.5)
	await click(t,mouse,false)
	t.verify(m.state.profile.coins==purse and m.growth_offer(key).rank==rank,"single click only inspects")
	await click(t,mouse,true)
	t.verify(m.state.profile.coins==purse-int(recommended.cost) and m.growth_offer(key).rank==rank+1 and m.read_lessons.has(Bought),"real double-click paid once and unlocked")
	t.verify(words.text.contains("学会") and words.text.contains(str(recommended.gain)),"positive feedback includes actual benefit")
	await t.shot("m11_g003_talent_bought")
	await t.click_control(ack);await t.frames(5)
	t.verify(not app.modal_open and m.state.battle.phase=="prep","returns to preparation without starting wave")
	button=app.main_view.find_child("TalentButton",true,false)
	await t.click_control(button);await t.frames(4)
	t.verify(app.modal.find_child("M11TalentTargetRing",true,false)==null,"already purchased learner not prompted or debited again")
	app.close_modal()
	t.opening["m11_talent"]={"scope":("native live G001/G002-cleared progression" if continued else "controlled quick native UI; not continued progression")+"; not project owner QA","id":key,"price":recommended.cost,"coins_before":purse,"coins_after":m.state.profile.coins,"rank_before":rank,"rank_after":m.growth_offer(key).rank}

