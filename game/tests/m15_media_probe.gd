extends SceneTree
class QAService extends Node:
	var volume:=0.8
	var arcade_active:=false
	var desktop:=false
	func playback_muted()->bool:return false
	func active_bus()->StringName:return &"Master"
class QAHost extends Node:
	var audio:Node
func _initialize()->void:call_deferred("check")
func check()->void:
	var out=OS.get_environment("GG_M15_MEDIA_PROOF")
	if not "--test-user" in OS.get_cmdline_user_args() or not out.is_absolute_path():quit(3);return
	var spec=JSON.parse_string(FileAccess.get_file_as_string(out.path_join("inputs.json")))
	var data=[]
	var ok:=true
	var player:=AudioStreamPlayer.new()
	root.add_child(player)
	for row in spec.tracks:
		var stream:=ResourceLoader.load(row.file,"AudioStreamMP3",ResourceLoader.CACHE_MODE_IGNORE) as AudioStreamMP3
		var evidence={"id":row.id,"mode":row.mode,"resource":row.file,"identity":false,"progress":0.0,"duration":0.0}
		if stream!=null:
			var digest=HashingContext.new()
			digest.start(HashingContext.HASH_SHA256)
			digest.update(stream.data)
			evidence.identity=digest.finish().hex_encode()==row.sha256
			evidence.duration=stream.get_length()
			player.stream=stream;player.play()
			var at=player.get_playback_position()
			await create_timer(0.32).timeout
			evidence.progress=player.get_playback_position()-at
			ok=ok and evidence.identity and evidence.duration>0.4 and player.playing and evidence.progress>0.05
			player.stop()
		else:ok=false
		data.append(evidence)
	var script=load("res://scripts/garden_guard/m14/generated/core/m11_audio_bank.gd")
	var effects=[]
	if script==null:ok=false
	else:
		var bank=script.new()
		root.add_child(bank)
		ok=ok and bank.ready_bank and bank.clips.size()==spec.expected_pcm.size()
		for key in spec.expected_pcm:
			var clip=bank.clips.get(key)
			var row={"id":key,"valid":false,"frames":0}
			if clip is AudioStreamWAV:
				var digest=HashingContext.new()
				digest.start(HashingContext.HASH_SHA256);digest.update(clip.data)
				row.frames=clip.data.size()/2
				row.valid=clip.mix_rate==24000 and not clip.stereo and clip.format==AudioStreamWAV.FORMAT_16_BITS and row.frames==int(spec.expected_pcm[key].frames) and digest.finish().hex_encode()==spec.expected_pcm[key].sha256
			ok=ok and row.valid
			effects.append(row)
		bank.queue_free()
	var corgi=[]
	var motion_script=load("res://scripts/garden_guard/m14/generated/core/m12_corgi_view.gd")
	if motion_script==null:ok=false
	else:
		var holder=QAHost.new()
		holder.audio=QAService.new();holder.add_child(holder.audio);root.add_child(holder)
		var motion=motion_script.new();root.add_child(motion);motion.app_ref=holder
		for key in spec.corgi_pcm:
			motion.foley(str(key))
			var node=motion.audio_player
			var clip=node.stream if is_instance_valid(node) else null
			var row={"id":key,"frames":0,"valid":false,"playing":false}
			if clip is AudioStreamWAV:
				var digest=HashingContext.new()
				digest.start(HashingContext.HASH_SHA256);digest.update(clip.data)
				row.frames=clip.data.size()/2
				row.playing=node.playing
				row.valid=node.playing and motion.stats["sfx_"+key]==1 and not clip.stereo and clip.mix_rate==24000 and clip.format==AudioStreamWAV.FORMAT_16_BITS and row.frames==int(spec.corgi_pcm[key].frames) and digest.finish().hex_encode()==spec.corgi_pcm[key].sha256
			ok=ok and row.valid
			corgi.append(row)
		motion.queue_free();holder.queue_free()
	var receipt=FileAccess.open(out.path_join("actual.json"),FileAccess.WRITE)
	if receipt==null:quit(5);return
	receipt.store_string(JSON.stringify({"ok":ok,"streams":data,"verified_combat_clips":effects,"actual_corgi_foley":corgi,"driver":AudioServer.call("get_driver_name") if AudioServer.has_method("get_driver_name") else "Dummy (invoked)","scope":"M15 source project stream load, identity and actual transport; no sound captured; not packaged or subjective listening"}, "  "));receipt.close()
	quit(0 if ok else 1)
