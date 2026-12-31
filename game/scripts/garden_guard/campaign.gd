extends "res://scripts/garden_guard/m14/player.gd"
## The single normal player entry. Gameplay, navigation, economy and save IO are
## shared with the approved runtime; no developer-level selection is linked.
const GraduationShow = preload("res://scripts/garden_guard/m20/graduation_show.gd")
const M21GiftRules=preload("res://scripts/garden_guard/m21/gift_rules.gd")
var _m21_gift
var _graduation_run:=""
# Presentation-only. Never written to the profile; a fresh load cannot trigger this.
var _graduation_result_seen:=false
var _graduation_wait_frame:=0
func uses_player_profile()->bool:return true

func _enter_tree()->void:
	super._enter_tree()
	Engine.set_meta("garden_guard_player",true)
	campaign_ready.connect(_restore_native_title)
	campaign_ready.connect(_listen_for_graduation)
	campaign_ready.connect(_m21_capture_intro)
	campaign_ready.connect(_m21_mount_gift)
	set_process(false)

func _ready()->void:
	# The consent window appears before campaign_ready (or any save access).
	# Set real OS chrome too: source/editor builds append a debug suffix when
	# Window.title is assigned through the usual editor path.
	_set_gate_native_title()
	call_deferred("_set_gate_native_title")
	super._ready()

func _set_gate_native_title()->void:
	if not opened and DisplayServer.get_name()!="headless":
		var label:=str(ProjectSettings.get_setting("application/config/name","守住萝卜田"))
		DisplayServer.window_set_title(label,get_window().get_window_id())

func _exit_tree()->void:
	_m21_release_intro()
	Engine.remove_meta("garden_guard_player")
	super._exit_tree()

func _restore_or_seed(model,snapshot:Dictionary,gid:String)->bool:
	if not super._restore_or_seed(model,snapshot,gid):return false
	# Formal settings UI indexes this optional M18 key directly. Its established
	# renderer fallback is false. Keep explicit choices from every saved account.
	model.state.settings.get_or_add("battle_cosmetic_fx_compact",false)
	return true

func _m21_mount_gift(_gid:String)->void:
	# A separate clock belongs to the mounted formal app, not the graduation process loop.
	_m21_gift=preload("res://scripts/garden_guard/m21/online_gift.gd").new()
	_m21_gift.install(self,app)

func _flush_queued()->void:
	# The inherited shell requests a checkpoint every five seconds even while
	# idle. Never publish an entire bank at that cadence for the clock alone.
	# All direct commits (receipts, normal exit, travel and gift maturity) still
	# use the original save_checkpoint. Do not coalesce any other state change.
	if scheduled and opened and not loading and not blocked and not store.blocked and is_instance_valid(app):
		var key:=M21GiftRules.KEY
		var now:Dictionary=app.model.state.profile.get(key,{})
		var last:Dictionary=_last_snapshot.get("profile",{}).get(key,{})
		if not now.is_empty() and not last.is_empty():
			var delta_ms:=int(now.elapsed_ms)-int(last.elapsed_ms)
			if delta_ms>=0 and delta_ms<M21GiftRules.SAVE_EVERY_MS and (delta_ms==0 or int(now.elapsed_ms)<M21GiftRules.PERIOD_MS):
				# Compare the same real continue destination as player.save_checkpoint,
				# including the next unlocked level while the result sheet is open.
				var resume_gid:=current
				var battle:Dictionary=app.model.state.battle
				if battle.get("phase","")=="victory" and current in app.model.state.profile.get("cleared",[]) and battle.get("id","") in app.model.state.profile.get("settled",[]):
					var next:=int(current.substr(1))+1
					var successor:="G%03d"%next
					if next<=300 and successor not in app.model.state.profile.cleared and app.model.available_level(successor):resume_gid=successor
				var probe:Dictionary=store.snapshot(app.model,resume_gid)
				probe.profile[key].elapsed_ms=last.elapsed_ms
				if probe==_last_snapshot:
					scheduled=false;_m19_after_honor_commit();return
	super._flush_queued()

func _restore_native_title(_gid:String)->void:
	# Godot editor builds append "(DEBUG)" in native window chrome; use the
	# same public title for source play and templates, without touching the UI.
	if DisplayServer.get_name()!="headless":
		DisplayServer.window_set_title(get_window().title,get_window().get_window_id())


# Only a fresh, successfully committed transition can schedule the automatic
# performance; merely loading a graduated save or reopening a result cannot.
func _listen_for_graduation(_gid:String)->void:
	_graduation_run=""
	set_process(false)
	if is_instance_valid(app) and app.model.has_signal("graduation_committed"):
		app.model.graduation_committed.connect(_queue_graduation)
func _queue_graduation(run_id:String)->void:
	_graduation_run=run_id
	_graduation_result_seen=false
	_graduation_wait_frame=0
	set_process(not run_id.is_empty())
func _process(_dt:float)->void:
	if loading or blocked or not is_instance_valid(app) or _graduation_run!=str(app.model.state.battle.get("id","")):
		_graduation_run="";set_process(false);return
	# Do not cover the last monster, the usual victory effect, a blocking
	# storage error or a different modal. Wait for the *actual* result sheet.
	if app.small_mode() or app.minimized_to_tray:return
	if DisplayServer.get_name()!="headless" and app.current_window().mode==Window.MODE_MINIMIZED:return
	var result:Button
	if app.modal_open and is_instance_valid(app.modal_actions) and app.modal_actions.is_visible_in_tree():
		result=app.modal_actions.get_node_or_null("ResultLevels") as Button
	if not is_instance_valid(result) or not result.is_visible_in_tree():
		# If the player leaves that result (e.g. level select), never interrupt the
		# newly selected screen. The earned photograph remains in the honor book.
		if _graduation_result_seen:_graduation_run="";set_process(false)
		return
	if not _graduation_result_seen:
		_graduation_result_seen=true
		# M20 replaced the result before the regular observer saw the new wallet.
		# Its next refresh then spawned the gold float *inside* the photograph.
		# Move just this outstanding positive presentation forward. Let the real
		# observer acknowledge it on the normal result (where it suppresses the
		# generic overlay); then play the same existing float once on that result.
		# An already-observed/paid-out float is never replayed, even on reopen.
		var profile:Dictionary=app.model.state.profile
		var amount:=int(profile.get("coins",0))-int(app.observed_coins)
		var paid:=int(app.model.state.battle.get("m14_reward_receipt",{}).get("applied",0))
		if is_same(app.observed_profile,profile) and amount>0 and paid>0:
			app.show_resource_changes()
			app.resource_badge("金币",amount)
		_graduation_wait_frame=Engine.get_process_frames()+2
		return
	# Observe actual lifetimes, not an estimated 2s delay. Also give deferred
	# achievement notices their ordinary presentation. No notify/float is cleared.
	if Engine.get_process_frames()<_graduation_wait_frame or scheduled:return
	if is_instance_valid(app.resource_badges) and app.resource_badges.get_child_count()>0:return
	# Global honors can queue for many seconds after long campaigns. These
	# use their ordinary top/bottom rail, and the postcard guards its actual
	# rectangle on every displayed frame. They need not hold the photo hostage.
	if app.notice_priority>=2 and app.toast_time>0.0 and is_instance_valid(app.toast_back) and app.toast_back.is_visible_in_tree():return
	_graduation_run="";set_process(false)
	if app.model.state.battle.get("phase")=="victory" and not app.save_failure and not app.store.blocked:
		GraduationShow.present(app,app.show_result,false)

# One-time authored level introduction, captured from the formal mount only.
# Never inspect/clear unrelated player feedback or touch a frozen runtime projection.
var _m21_intro_view:WeakRef
var _m21_intro_line:=""

func _m21_capture_intro(gid:String)->void:
	_m21_release_intro()
	if not is_instance_valid(app) or not app.has_meta("m12_intro_seen"):return
	var battle:Dictionary=app.model.state.battle
	if app.model.state.mode!="main" or battle.get("level")!=gid or battle.get("phase")!="prep" or int(battle.get("wave",-1))!=0:return
	# player._mount calls ThemeM12.first_prep just before campaign_ready, after
	# mounting the real level. Match that one authored source, not a keyword.
	_m21_intro_line=ThemeM12.player_copy(ThemeM12.intro(gid))
	if _m21_intro_line.is_empty() or not _m21_matches_intro(app):
		_m21_intro_line="";return
	_m21_intro_view=weakref(app)
	get_tree().process_frame.connect(_m21_watch_intro)

func _m21_matches_intro(view)->bool:
	return is_instance_valid(view.toast) and view.toast.visible and view.toast_time>0.0 and view.notice_priority==0 and view.growth_toast.is_empty() and not view.toast.has_meta("battle_failure") and view.toast.text==_m21_intro_line

func _m21_release_intro()->void:
	if get_tree()!=null and get_tree().process_frame.is_connected(_m21_watch_intro):
		get_tree().process_frame.disconnect(_m21_watch_intro)
	_m21_intro_view=null
	_m21_intro_line=""

func _m21_watch_intro()->void:
	var view=_m21_intro_view.get_ref() if _m21_intro_view!=null else null
	# Replacement, expiry or a different mounted app ends this one-shot observer.
	if not is_instance_valid(view) or view!=app or not _m21_matches_intro(view):
		_m21_release_intro();return
	if view.model.state.mode in ["garden","pet","typing"]:
		# Before the new mode's draw. All normal/critical replacement notifications
		# and resource/award floats remain entirely owned by the existing app.
		_m21_release_intro()
		view.clear_notice()
