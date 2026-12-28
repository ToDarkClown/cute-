extends RefCounted
## Actual window review for M12 display projection. No injected food, wallet,
## forced victory/defeat or change to the actual battle/goal.
const Theme12=preload("res://tests/m12_theme.gd")
const Copy=preload("res://tests/m11_copy.gd")

static func text_of(node:Node)->String:
	var result:=PackedStringArray()
	if node is Label or node is Button or node is RichTextLabel:
		if node.is_visible_in_tree():result.append(str(node.text))
	for child in node.get_children():result.append(text_of(child))
	return "\n".join(result)

static func talent_sizes(t)->void:
	var app=t.app
	var m=app.model
	var old_size:Vector2i=t.root.size
	var old_large:bool=m.state.settings.large_text
	for arm in [{"size":Vector2i(1280,720),"large":false},{"size":Vector2i(960,540),"large":false},{"size":Vector2i(960,540),"large":true}]:
		t.root.size=arm.size
		m.state.settings.large_text=arm.large
		await t.frames(8)
		var button:Control=app.main_view.find_child("TalentButton",true,false)
		if not is_instance_valid(button):t.verify(false,"real talent menu absent");continue
		await t.click_control(button);await t.frames(8)
		var ack:Button=app.modal.find_child("M11TalentAcknowledge",true,false)
		var words:Label=app.modal.find_child("M11TalentInstruction",true,false)
		var suffix:="%s-%s"%[str(arm.size.x),"large" if arm.large else "normal"]
		if not is_instance_valid(ack) or not is_instance_valid(words):
			t.verify(false,"G003 coach needs unlearned isolated first lesson "+suffix)
			app.close_modal()
			continue
		var rect:Rect2=ack.get_global_rect()
		var vp:Rect2=app.get_viewport().get_visible_rect()
		var width:float=ack.get_theme_font("font").get_string_size(ack.text,HORIZONTAL_ALIGNMENT_LEFT,-1,ack.get_theme_font_size("font_size")).x
		var margins:float=ack.get_theme_stylebox("normal").get_minimum_size().x
		t.verify(ack.text=="知道了" and ack.autowrap_mode==TextServer.AUTOWRAP_OFF and ack.size.x>=width+margins and vp.grow(2).encloses(rect),suffix+" acknowledgement is fully visible in one line")
		t.verify(vp.grow(2).encloses(words.get_global_rect()),"coach instructions remain inside "+suffix)
		await t.shot("m12-talent-"+suffix)
		app.close_modal()
	t.root.size=old_size;m.state.settings.large_text=old_large
	await t.frames(8)

static func run(t)->void:
	var app=t.app;var m=app.model;var b:Dictionary=m.state.battle
	var gid:String=b.level
	if not Theme12.on(m) or not "--test-user" in OS.get_cmdline_user_args():
		t.verify(false,"requires signed isolated M12");return
	var row:=Theme12.entry(gid,str(m.held_candidate.candidate_id))
	var title:=Theme12.heading(gid)
	var purse:int=m.state.profile.coins
	var food:int=b.food
	var waves:int=m.level().waves.size()
	t.verify(Theme12.levels().size()==300 and not row.is_empty(),"theme indexes stable 300 candidates")
	t.verify(Theme12.entry(gid,"malformed").is_empty(),"mismatched candidate id rejected")
	t.verify(m.level().name==title and str(m.campaign.entries[gid].name)==title,"live stage and campaign entry names aligned")
	t.verify(app.main_view.level_name.text==title,"real battle HUD uses new name")
	t.verify(Theme12.intro(gid) in app.main_view.level_name.get_parent().tooltip_text,"battle sign offers brief on demand")
	for i in waves:
		var wave:Dictionary=m.level().waves[i]
		var expected:=Theme12.actual_label(m.held_candidate.wave.waves[i],m.held_candidate.route.mouths,m.held_candidate.brief.region)
		t.verify(wave.name==expected,"display-only wave name %s W%d"%[gid,i+1])
	if row.kind=="dual":
		var names:=Theme12.dual_names(gid)
		var message:=Copy.mission(m,gid,app.m67_plan[gid])
		t.verify(names.has("左筐") and names.has("右筐"),"current candidate endpoints are horizontally arranged")
		t.verify(str(b.mechanics.dual.names)==str(names) and names[0] in message and names[1] in message,"dual goal, expedition and live targets use identical names")
	await t.shot("m12-"+gid+"-battle-title")
	app.show_levels()
	await t.frames(8)
	var card:Control=app.modal.find_child("CampaignLevel_"+gid,true,false)
	t.verify(is_instance_valid(card) and title in card.tooltip_text,"original campaign picker displays reviewed title")
	if is_instance_valid(card):await t.shot("m12-"+gid+"-selection")
	# In the actual campaign catalog, compare G291's preview against the known
	# immutable occurrence rows instead of using old M9 spawns.
	var preview:Dictionary=m.campaign.level("G291")
	var ranged:Dictionary={}
	if not preview.is_empty() and preview.waves.size()>=7:
		for enemy:Dictionary in preview.waves[6].spawns:
			ranged[enemy.enemy]=int(ranged.get(enemy.enemy,0))+1
	if not "--m11-m10-waves" in OS.get_cmdline_user_args():
		t.verify(ranged.get("shell_thrower",0)==3 and ranged.get("chestnut_slinger",0)==2,"actual G291 preview uses current W7 ranged roster")
	app.close_modal()
	app.show_codex()
	await t.frames(8)
	var book=app.modal.get_node_or_null("AdventureHandbook")
	if not is_instance_valid(book):
		t.verify(false,"normal handbook mounted");return
	t.verify(book.catalog.is_m12 and book.catalog.level_caption("G291")==Theme12.heading("G291"),"handbook uses same stable level headings")
	book._open(0)
	t.verify(book.catalog.tabs[0][0].name=="菜叶柯基" or book.catalog.lookup(book.catalog.tabs[0],"bigmouth").name=="菜叶柯基","handbook player-facing corgi name")
	book._open(1)
	var term:String=Theme12.entry("G291").name
	book.finder.text=term
	book._filter(term)
	for enemy in ["shell_thrower","chestnut_slinger"]:
		for i in book.catalog.tabs[1].size():
			if book.catalog.tabs[1][i].id!=enemy:continue
			book._select(i);await t.frames(5)
			var named_index:Control=book.paper.find_child("M12LevelIndex",true,false)
			t.verify(is_instance_valid(named_index) and Theme12.heading("G291") in named_index.text,"handbook searchable map name "+enemy)
			t.verify(book.entries[i].visible and book.catalog.level_query(term)=="G291","name search resolves current map")
			await t.shot("m12-"+gid+"-"+enemy+"-index")
	app.close_modal()
	if gid=="G003":await talent_sizes(t)
	t.verify(m.state.profile.coins==purse and int(b.food)==food and b.phase=="prep","display inspection did not debit or start battle")
	t.opening.m12_theme={"map":gid,"title":title,"wave_count":waves,"ranged_G291_W7":ranged,"mode":DisplayServer.get_name(),"scope":"native visible interaction when non-headless; no victory/defeat injected"}
