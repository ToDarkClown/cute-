extends SceneTree
## A synthetic scancode enters the same anonymous event dispatcher as the native
## Raw Input hook. No global key injection, listening to users, or key logging.
const App = preload("res://scenes/garden_guard/app.tscn")
const Model = preload("res://scripts/garden_guard/model.gd")
const Tones = preload("res://scripts/garden_guard/s6_typing_tones.gd")
const SaveStore = preload("res://scripts/garden_guard/m14/save_store.gd")
const BankActor = preload("res://tests/m14_save_probe.gd").Actor

var rows: Array = []
var failures: Array = []
var app
var report := ""

func check(label: String, passed: bool) -> void:
	rows.append({"case": label, "ok": passed})
	if not passed:
		failures.append(label)
		push_error(label)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args:
		quit(2)
		return
	report = args[0]
	run.call_deferred()

func bgm_parked() -> bool:
	for p in app.audio.music_players():
		if p.has_stream_playback() or p.volume_db > -79.0:
			return false
	return true

func drain_click() -> void:
	if is_instance_valid(app.typing_voice):
		app.typing_voice.stop()
		app.typing_voice.next_at = 0

func try_key(packets: PackedInt32Array) -> bool:
	drain_click()
	app.dispatch_typing_events(packets)
	return is_instance_valid(app.typing_voice) and app.typing_voice.next_at > 0 and app.typing_voice.playing

func run() -> void:
	var old := {"volume": .65, "typing_volume": .65, "typing_tone": "off", "typing_mute": true}
	var bank = SaveStore.new()
	var actor = BankActor.new()
	var snapshot: Dictionary = bank.snapshot(actor, "G001")
	for k in old:
		snapshot.settings[k] = old[k]
	snapshot.settings.erase("typing_click_defaults_applied")
	var original: Dictionary = snapshot.duplicate(true)
	check("formal snapshot accepted",bank.apply_persistent(actor,snapshot))
	check("old stock pair -> one-time mechanical on; original snapshot untouched", actor.state.settings.typing_tone == "keyboard" and not actor.state.settings.typing_mute and snapshot == original)
	actor.state.settings.typing_tone = "off"
	actor.state.settings.typing_mute = true
	var next: Dictionary = bank.snapshot(actor,"G001")
	check("explicit silence survives next formal restore", bank.apply_persistent(actor,next) and actor.state.settings.typing_tone == "off" and actor.state.settings.typing_mute)
	for custom in [{"typing_tone":"paw"},{"typing_mute":false},{"typing_volume":0.0},{"typing_volume":.41}]:
		var settings: Dictionary = old.merged(custom,true)
		var previous := settings.duplicate(true)
		Model.install_typing_click_defaults(settings)
		settings.erase("typing_click_defaults_applied")
		check("custom settings preserved: " + str(custom), settings == previous)
	var globally_muted := old.merged({"global_mute":true},true)
	Model.install_typing_click_defaults(globally_muted)
	check("global mute untouched",globally_muted.global_mute)
	var clip := Tones.build("keyboard")
	var peak := 0
	var energy := 0.0
	for i in clip.data.size()/2:
		var sample := clip.data.decode_s16(i*2)
		peak = maxi(peak,absi(sample))
		energy += float(sample)*sample
	check("original 37ms mono 24k non-looping transient, nonzero, no clipping",clip.loop_mode == AudioStreamWAV.LOOP_DISABLED and not clip.stereo and clip.mix_rate == 24000 and clip.data.size() == 1776 and peak > 5000 and peak < 24000 and energy > 10000000.0)
	app = App.instantiate()
	if not app.has_method("switch_mode"):
		check("shared application scene compiled",false)
		app.free()
		finish()
		return
	root.add_child(app)
	var boot_deadline := Time.get_ticks_msec()+16000
	while app.startup_restoring and Time.get_ticks_msec()<boot_deadline:
		await process_frame
	if app.startup_restoring:
		check("shared application finished startup",false)
		finish()
		return
	app.switch_mode("garden")
	app.audio.garden.play() # make an actual Dummy driver voice before entry
	check("garden started before typing",app.audio.garden.has_stream_playback())
	app.switch_mode("typing")
	app.audio._process(1.0)
	check("typing idles silent while submix remains audible",bgm_parked() and not app.audio.playback_muted() and not is_instance_valid(app.typing_voice))
	var settings: Dictionary = app.model.state.settings
	var view: Control = app.desktop_view.typing_view
	var key := 30
	# Only isolated fixtures unlock other supported rigs. Sound never uses actor
	# identity, layout, text, or a saved sequence to choose a clip.
	for actor_id in ["claude","fog","deepseek"]:
		if not app.model.state.profile.unlocked.has(actor_id):
			app.model.state.profile.unlocked.append(actor_id)
		app.select_typing_companion(actor_id)
		app.typing_listening = true
		check(actor_id + ": actual rig entered",view.actor_id == actor_id)
		check(actor_id + ": fresh down -> mechanical key",try_key(PackedInt32Array([key])) and app.typing_voice.prepared == "keyboard" and app.typing_voice.bus == app.audio.WINDOW_BUS)
		check(actor_id + ": held repeat silent",not try_key(PackedInt32Array([key])))
		check(actor_id + ": up and mouse silent",not try_key(PackedInt32Array([key|view.RELEASE,2049])))
	for feedback in [true,false]:
		app.set_typing_key_feedback(feedback)
		app.typing_listening = true
		check("contact in feedback mode "+str(feedback),try_key(PackedInt32Array([key])))
		check("repeat in feedback mode "+str(feedback),not try_key(PackedInt32Array([key])))
		check("release in feedback mode "+str(feedback),not try_key(PackedInt32Array([key|view.RELEASE])))
	app.set_audio_mute("typing_mute",true)
	check("local mute",not try_key(PackedInt32Array([key,key|view.RELEASE])))
	app.set_audio_mute("typing_mute",false)
	app.set_audio_mute("global_mute",true)
	check("global mute",not try_key(PackedInt32Array([key,key|view.RELEASE])))
	app.set_audio_mute("global_mute",false)
	app.set_audio_volume("typing",0.0)
	check("zero gain",not try_key(PackedInt32Array([key,key|view.RELEASE])))
	app.set_audio_volume("typing",.65)
	app.play_typing_tone()
	var count: int = app.typing_voice.key_variant
	for i in 30:
		app.play_typing_tone()
	check("no concurrent pileup from a burst",app.typing_voice.key_variant == count and app.typing_voice.max_polyphony == 1)
	app.switch_mode("main")
	app.audio.select_campaign_music(app.model)
	app.audio._process(1.0)
	check("main region selected and audible after typing",not app.audio.window_bgm_suppressed() and app.audio.main_story_active and app.audio.main_story_music.stream != null and app.audio.main_story_music.volume_db > -79.0 and not app.typing_voice.playing)
	finish()

func finish() -> void:
	var out := FileAccess.open(report, FileAccess.WRITE)
	out.store_string(JSON.stringify({"assertions": rows.size(), "rows": rows, "failures": failures}, "  "))
	out.close()
	quit(0 if failures.is_empty() else 1)
