extends "res://tests/m20_experience_probe.gd"
## Additional observations in the M20 formal mode loop. Synthesised anonymous
## in-game down/repeat/up only; no OS keys, audio capture or new listener.
var checked_audio:=false
var visible_counts:Dictionary={}

func inspect_visible(w:Window,context:String)->void:
	var matched:Array=[]
	var count:=0
	for c in w.find_children("*","Control",true,false):
		if c.get_window()!=w or not c.is_visible_in_tree():continue
		var value:=""
		if c is Label or c is Button:value=c.text
		elif c is RichTextLabel:value=c.get_parsed_text()
		if value.is_empty():continue
		count+=1
		if "大嘴守卫" in value or "大嘴伙伴" in value:matched.append({"node":str(c.get_path()),"word":value})
	visible_counts[context]=count
	check(matched.is_empty(),"visible current role names "+context,matched)

func life()->void:
	inspect_visible(root,"main")
	check(not host._m21_intro_line.is_empty() and app.toast.text==host._m21_intro_line,"actual formal new-level introduction captured before leaving")
	await super.life()
	if not failures.is_empty():return
	check(checked_audio,"typed anonymous beat actually exercised in the live player")
	check(not app.audio.window_bgm_suppressed(),"typing suppression cleared after real tray return")
	var until:=Time.get_ticks_msec()+4500
	while Time.get_ticks_msec()<until:
		if app.audio.main_story_active and app.audio.main_story_music.has_stream_playback() and app.audio.main_story_music.volume_db>-79.:break
		await frames(2)
	check(app.audio.main_story_active and app.audio.main_story_music.stream!=null and app.audio.main_story_music.has_stream_playback() and app.audio.main_story_music.volume_db>-79.,"actual M21 main region BGM resumed after typing")
	check(not is_instance_valid(app.typing_voice) or not app.typing_voice.playing,"no keyboard tail after switching to main")
	samples.append({"main_restored":app.audio.main_story_active,"main_track":app.audio.main_story_music.stream.resource_path if app.audio.main_story_music.stream else "","visible_current_ui_labels":visible_counts})


	await check_intro_notice_isolated()

func shot(w:Window,id:String)->void:
	inspect_visible(w,id)
	check(app.toast.text!=ThemeIntro.player_copy(ThemeIntro.intro(str(host.current))) and host._m21_intro_line.is_empty(),"authored main intro not carried to "+id)
	if id=="life-typing":
		var until:=Time.get_ticks_msec()+4500
		var parked:=false
		while Time.get_ticks_msec()<until:
			parked=true
			for p in app.audio.music_players():
				if p.has_stream_playback() or p.volume_db>-79.:parked=false
			if parked:break
			await frames(2)
		check(parked and app.audio.window_bgm_suppressed(),"no active or audible BGM in typing")
		var v=app.desktop_view.typing_view
		if not check(is_instance_valid(v),"current typing companion"):return
		var old:bool=app.typing_listening
		# Only enables the game's internal synthetic dispatch path in this call;
		# does not start keyboard capture or inject operating-system input.
		app.typing_listening=true
		app.dispatch_typing_events(PackedInt32Array([30]))
		var voice=app.typing_voice
		if not check(is_instance_valid(voice),"mechanical synthetic press created one game voice"):app.typing_listening=old;return
		var variant:int=voice.key_variant
		check(voice.playing and voice.prepared=="keyboard" and voice.max_polyphony==1,"actual mechanical transient in the active bus")
		app.dispatch_typing_events(PackedInt32Array([30]))
		app.dispatch_typing_events(PackedInt32Array([30|v.RELEASE]))
		check(voice.key_variant==variant,"repeat/release do not play a second mechanical sound")
		app.typing_listening=old
		checked_audio=true
	await super.shot(w,id)

const ThemeIntro=preload("res://scripts/garden_guard/m14/generated/core/m12_theme.gd")
func check_intro_notice_isolated()->void:
	var intro:String=ThemeIntro.player_copy(ThemeIntro.intro(str(host.current)))
	# Re-arm the exact authored presentation only, in the fresh isolated fixture.
	# These are notification-only positive/negative test messages, not real awards.
	for row:Array in [["金币 +200","garden",0],["购买成功：试验配饰","pet",0],["待领取金币：200","garden",0],["荣誉手记 · 试验纪念","pet",1],["保存失败，请重试。","garden",2]]:
		app.clear_notice()
		app.remove_meta("m12_intro_seen")
		ThemeIntro.first_prep(app)
		host._m21_capture_intro(str(host.current))
		if not check(host._m21_intro_line==intro and app.toast.text==intro,"controlled authored intro before new feedback"):return
		# Entire replacement + public switch in one frame: must not delete even
		# ordinary positive feedback with no priority exemption.
		app.notify(row[0])
		app.switch_mode(row[1])
		await frames(3)
		if not check(str(app.model.state.mode)==row[1] and app.toast.text==row[0] and app.toast.visible and app.notice_priority==row[2] and host._m21_intro_line.is_empty(),"different feedback preserved across same-frame intro replacement: "+str(row[0])):return
		app.clear_notice()
		app.tray_action("main")
		await frames(4)
