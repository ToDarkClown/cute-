extends SceneTree
## AudioEffectCapture reads only this test's own typing submix, never the OS.
## Mute this process's Master before instantiating any player.
const View := preload("res://scripts/garden_guard/s5_typing_view.gd")
const Art := preload("res://scripts/garden_guard/art_library.gd")
const Tones := preload("res://scripts/garden_guard/s6_typing_tones.gd")
const VOICES := ["keyboard","paw","bubble","feather"]

class Surface:
	extends "res://scripts/garden_guard/s5_app.gd"

	func _ready() -> void:
		set_process(false)
		set_process_input(false)
		add_child(tooltip_style)
		model.state=model.fresh()
		model.state.mode="typing"
		companion_window=Window.new()
		companion_window.visible=false
		companion_window.force_native=true
		companion_window.unfocusable=true
		companion_window.transient=false
		companion_window.borderless=true
		add_child(companion_window)
		companion_window.position=Vector2i(-4096,-4096)
		companion_window.size=Vector2i(268,282)
		companion_window.unfocusable=true
		companion_window.visible=true
		desktop_view=Companion5.new()
		desktop_view.app=self
		desktop_view.process_mode=Node.PROCESS_MODE_DISABLED
		add_child(desktop_view)
		audio=Audio.new()
		add_child(audio)
		audio.set_process(false)
		audio.stop_all()
		typing_listening=true
		update_audio_mix()

	func _exit_tree() -> void:
		pass

var app: Node
var view: Control
var cap:=AudioEffectCapture.new()
var rate:=0
var checks:=0
var errors: Array=[]
var rows: Dictionary={}
var path: String
var burst:=0
var duration:=0
var hashes: Dictionary={}
var master: int

func _initialize() -> void:
	root.unfocusable=true
	master=AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(master,true)
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok and errors.size()<25:
		errors.append(label)

func pause(seconds: float) -> void:
	await create_timer(seconds,true,false,true).timeout

func packet(events: Array) -> void:
	app.dispatch_typing_events(PackedInt32Array(events))

func tap() -> void:
	packet([28,28|View.RELEASE])

func mix(tone: String,gain: float,quiet:=false,global_mute:=false) -> void:
	var prefs: Dictionary=app.model.state.settings
	prefs.typing_tone=tone
	prefs.typing_mute=quiet
	prefs.typing_volume=gain
	prefs.global_mute=global_mute
	app.update_audio_mix()
	cap.clear_buffer()

func digest(pcm: PackedByteArray) -> String:
	var h:=HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(pcm)
	return h.finish().hex_encode()

func record(label: String,wanted: bool,save:=false) -> float:
	var count:=cap.get_frames_available()
	check(count>0 and cap.get_discarded_frames()==0,"buffer "+label)
	var samples:=cap.get_buffer(count) if count>0 else PackedVector2Array()
	var pcm:=PackedByteArray()
	var peak:=0.0
	var energy:=0.0
	var first: int=-1
	var last: int=-1
	var lr:=0.0
	pcm.resize(count*2)
	for i in samples.size():
		var value:=samples[i]
		lr=maxf(lr,absf(value.x-value.y))
		var a: float=.5*(value.x+value.y)
		peak=maxf(peak,absf(a))
		energy+=a*a
		pcm.encode_s16(i*2,roundi(clampf(a,-1.0,1.0)*32767.0))
		if absf(a)>.00005:
			if first<0:
				first=i
			last=i
	check(lr<.00001 and peak<.30,"mono headroom "+label)
	check(peak>.001 if wanted else peak<.00001,"level "+label+":"+str(peak))
	rows[label]={"frames":count,"peak":peak,"rms":sqrt(energy/maxi(count,1)),"start":first,"end":last,"left_right":lr}
	if save:
		var clip:=AudioStreamWAV.new()
		clip.format=AudioStreamWAV.FORMAT_16_BITS
		clip.mix_rate=rate
		clip.stereo=false
		clip.data=pcm
		check(clip.save_to_wav(path.path_join(label+".wav"))==OK,"wav "+label)
	return peak

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not args.has("--test-user") or not "S6-T15c-" in ProjectSettings.globalize_path("user://") or DisplayServer.get_name()=="headless" or not AudioServer.is_bus_mute(master):
		quit(2)
		return
	path=args[0]
	root.mode=Window.MODE_MINIMIZED
	Engine.max_fps=60
	app=Surface.new()
	root.add_child(app)
	view=View.new()
	app.companion_window.add_child(view)
	view.setup(Art.new(),true,false,ThemeDB.fallback_font)
	app.desktop_view.typing_view=view
	var prefs: Dictionary=app.model.state.settings
	rate=roundi(AudioServer.get_mix_rate())
	cap.buffer_length=3.0
	var output:=AudioServer.get_bus_index(app.audio.OUTPUT_BUS)
	AudioServer.add_bus_effect(output,cap)
	await pause(.20)
	check(app.typing_input.worker==null and app.companion_window.unfocusable and not app.companion_window.has_focus(),"window")
	check(prefs.typing_tone=="off" and prefs.typing_mute,"fresh mute")
	mix("off",1.0)
	tap()
	await pause(.16)
	record("off",false)
	check(not is_instance_valid(app.typing_voice),"no allocation")
	for name in VOICES:
		mix(name,1.0)
		tap()
		await pause(.19)
		var peak:=record(name,true,true)
		if not is_instance_valid(app.typing_voice):
			push_error("No voice")
			quit(1)
			return
		var player: AudioStreamPlayer=app.typing_voice
		check(player.bus==app.audio.WINDOW_BUS and player.max_polyphony==1 and not player.playing,"bus "+name)
		var source:=player.stream as AudioStreamWAV
		var sha:=digest(source.data)
		check(not hashes.values().has(sha) and sha==digest(Tones.build(name).data),"unique "+name)
		hashes[name]=sha
		check(source.mix_rate==24000 and not source.stereo and source.loop_mode==AudioStreamWAV.LOOP_DISABLED and source.get_length()<.08,"short "+name)
		check(source.data.decode_s16(0)==0 and source.data.decode_s16(source.data.size()-2)==0,"edges "+name)
		mix(name,.25)
		packet([14,14|View.RELEASE])
		await pause(.18)
		var quarter:=record(name+"-quarter",true)
		check(absf(quarter/peak-.25)<.015 if peak>0 else false,"one gain "+name)
		mix(name,1.0,true)
		tap()
		await pause(.135)
		record(name+"-muted",false)
	mix("keyboard",1.0,false,true)
	tap()
	await pause(.14)
	record("global",false)
	mix("keyboard",0.0)
	tap()
	await pause(.14)
	record("zero",false)
	mix("paw",1.0)
	for state in ["modal_open","minimized_to_tray","overlay_hidden"]:
		app.set(state,true)
		tap()
		app.set(state,false)
	app.typing_listening=false
	tap()
	app.typing_listening=true
	prefs.typing_tone="off"
	tap()
	await pause(.18)
	record("blocked",false)
	mix("keyboard",1.0)
	var mouse: int=app.TypingInput.MOUSE_PACKET
	for i in 60:
		packet([mouse|64,mouse|128,mouse|1,mouse|2])
	await pause(.16)
	record("pointer",false)
	var player: AudioStreamPlayer=app.typing_voice
	for exact in [true,false]:
		view.set_key_feedback(exact)
		prefs.typing_key_feedback=exact
		app.clear_typing_feedback()
		view.advance(.05,Vector2(120,90),true)
		mix("bubble",1.0)
		packet([14])
		var before: int=player.next_at
		check(player.playing,"fresh "+str(exact))
		await pause(.18)
		record("hit-"+str(exact),true)
		cap.clear_buffer()
		for i in 80:
			packet([14])
		packet([14|View.RELEASE])
		await pause(.16)
		record("held-"+str(exact),false)
		check(before==player.next_at and digest(player.stream.data)==hashes.bubble,"same tone")
		if not exact:
			check(view.held.is_empty() and view.held_keycaps.is_empty() and view.bubbles.is_empty() and view.key_cue.kind==0,"anonymous")
	view.advance(.05,Vector2(120,90),false)
	mix("feather",1.0)
	var stamp:=Time.get_ticks_msec()
	var last: int=-1
	var packets:=0
	var gaps_ok:=true
	for i in 24:
		for k in 40:
			tap()
			packets+=1
			if player.next_at!=last:
				gaps_ok=gaps_ok and (last<0 or player.next_at-last>=Tones.MIN_GAP_MS)
				last=player.next_at
				burst+=1
		await process_frame
	duration=Time.get_ticks_msec()-stamp
	check(gaps_ok,"voice cooldown")
	check(burst>0 and burst<=1+floori(float(duration)/Tones.MIN_GAP_MS) and packets==960,"burst")
	await pause(.24)
	record("fast",true,true)
	check(not player.playing and app.typing_input.worker==null,"no backlog")
	cap.clear_buffer()
	await pause(.16)
	record("tail",false)
	mix("keyboard",1.0)
	tap()
	app.clear_typing_feedback()
	check(not player.playing,"stop on clear")
	await pause(.16)
	mix("paw",1.0)
	tap()
	prefs.typing_mute=true
	app.update_audio_mix()
	check(not player.playing,"stop on mute")
	await pause(.16)
	mix("paw",1.0)
	tap()
	app.model.state.mode="pet"
	app.update_audio_mix()
	check(not player.playing,"stop on mode switch")
	check(AudioServer.is_bus_mute(master) and not app.companion_window.has_focus(),"private master")
	var driver: String=str(AudioServer.call("get_driver_name")) if AudioServer.has_method("get_driver_name") else "unreported"
	var f:=FileAccess.open(path.path_join("result.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"driver":driver,"rate":rate,"assertions":checks,"failures":errors,"mix":rows,"source_sha":hashes,"accepted":burst,"elapsed_ms":duration},"\t"))
	f.close()
	print("T15c ",driver," ",rate," checks ",checks," accepted ",burst," duration ",duration," errors ",errors)
	AudioServer.remove_bus_effect(output,0)
	quit(0 if errors.is_empty() else 1)
