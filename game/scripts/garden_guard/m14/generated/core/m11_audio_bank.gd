extends Node

## M11 visible-view only. The single committed event consumer owns calls to cue().
## This object never owns music, changes a user bus, or affects model outcomes.
const WAVE:="res://data/m14/runtime/m11_fx_audio/one_shots.bin"
const REGISTRY:="res://data/m14/runtime/m11_fx_audio/manifest.json"
const GAPS:={"launch":52,"charge":120,"flight":143,"hit":56,"burst":98,"pierce":95,"interrupt":105,"heal":119,"shield":110,"control":140,"fire":125,"rain":150,"buff":150,"super":180,"unlock":240}
const GAINS:={"launch":.15,"charge":.19,"flight":.095,"hit":.18,"burst":.28,"pierce":.24,"interrupt":.27,"heal":.225,"shield":.25,"control":.20,"fire":.18,"rain":.17,"buff":.19,"super":.29,"unlock":.33}
const COMMON:=["launch","flight","hit"]
const TEAM:=["bigmouth","healer","fog","bell","deepseek","claude","longneck","mushroom"]
var voices:Array[AudioStreamPlayer]=[]
var clips:Dictionary={}
var serials:Dictionary={}
var last:Dictionary={}
var counts:Dictionary={}
var skipped:Dictionary={}
var ready_bank:=false
var fixture_tap:StringName=&""
var service:Node
var last_start:=-1
var pending:Array[Dictionary]=[]
var queued_keys:Dictionary={}
var battle_paused:=false
var pending_clock:=0.0

func bind_audio(audio_service:Node)->void:
	service=audio_service

func _ready()->void:
	name="M11FieldAudio"
	# Slots 0..3 ordinary, 4..5 tactical cues, 6 heavy, 7 free unlock.
	# Opening a new choice never steals a playing damage/health/warning voice.
	for i in 8:
		var p:=AudioStreamPlayer.new()
		p.name="FieldVoice%d"%i
		p.max_polyphony=1
		add_child(p)
		voices.append(p)
	ready_bank=_load_pcm()
	set_process(false)

func _load_pcm()->bool:
	var file:=FileAccess.open(REGISTRY,FileAccess.READ)
	if file==null:return _bad_bank("missing manifest")
	var registry=JSON.parse_string(file.get_as_text())
	if typeof(registry)!=TYPE_DICTIONARY or registry.get("version",0)!=1:return _bad_bank("invalid manifest")
	var b:=FileAccess.get_file_as_bytes(WAVE)
	if b.size()<44 or b.slice(0,4).get_string_from_ascii()!="RIFF" or b.slice(8,12).get_string_from_ascii()!="WAVE":
		return _bad_bank("invalid RIFF")
	var cursor:=12
	var start:=-1
	var length:=0
	var sample_rate:=0
	while cursor+8<=b.size():
		var name4:=b.slice(cursor,cursor+4).get_string_from_ascii()
		var qty:=int(b.decode_u32(cursor+4))
		var at:=cursor+8
		if qty<0 or at+qty>b.size():return _bad_bank("truncated RIFF")
		if name4=="fmt " and qty>=16:
			if b.decode_u16(at)!=1 or b.decode_u16(at+2)!=1 or b.decode_u16(at+14)!=16:return _bad_bank("not PCM16 mono")
			sample_rate=int(b.decode_u32(at+4))
		elif name4=="data":
			start=at
			length=qty
		cursor=at+qty+(qty%2)
	if start<0 or sample_rate!=24000 or sample_rate!=int(registry.get("sample_rate",0)):return _bad_bank("missing PCM/rate mismatch")
	var pcm:=b.slice(start,start+length)
	var pcm_digest:=HashingContext.new()
	if pcm_digest.start(HashingContext.HASH_SHA256)!=OK or pcm_digest.update(pcm)!=OK or pcm_digest.finish().hex_encode()!=str(registry.get("pcm_sha256","")):return _bad_bank("PCM digest mismatch")
	var entries:Dictionary=registry.get("clips",{})
	var parsed:Dictionary={}
	for k in entries:
		var x:Dictionary=entries[k]
		var a:=int(x.get("start",-1))*2
		var n:=int(x.get("frames",0))*2
		if a<0 or n<=0 or a+n>length:return _bad_bank("clip out of range "+str(k))
		var w:=AudioStreamWAV.new()
		w.format=AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate=sample_rate
		w.stereo=false
		w.data=b.slice(start+a,start+a+n)
		parsed[k]=w
	for k in GAPS:
		if not parsed.has(k):return _bad_bank("missing "+str(k))
	for k in TEAM:
		if not parsed.has("launch_"+k) or not parsed.has("hit_"+k):return _bad_bank("missing material "+str(k))
	clips=parsed
	return true

func _bad_bank(reason:String)->bool:
	push_error("M11 field audio: "+reason)
	return false

func _drop(reason:String)->bool:
	skipped[reason]=int(skipped.get(reason,0))+1
	return false

func _lane(kind:String)->Array:
	if kind=="unlock":return [7]
	if kind=="super":return [6,4,5]
	if kind in ["burst","interrupt","shield"]:return [4,5,6]
	if kind in COMMON:return [0,1,2,3]
	return [4,5]

func cue(kind:String,source:String="",tier:int=0,gain:float=1.0)->bool:
	if not GAPS.has(kind):return _drop("unknown")
	if not ready_bank:return _drop("bank")
	var level:=clampf(gain,0.,1.)
	var bus:StringName=&"Master"
	if is_instance_valid(service):
		if service.call("playback_muted") or bool(service.get("arcade_active")) or bool(service.get("desktop")):
			return _drop("muted")
		level=minf(level,clampf(float(service.get("volume")),0.,1.))
		bus=StringName(service.call("active_bus"))
	if level<=0.:return _drop("muted")
	if DisplayServer.get_name()=="headless":return _drop("headless")
	var key:=kind+"_"+source if kind in ["launch","hit"] and source in TEAM else kind
	var now:=Time.get_ticks_msec()
	if now-int(last.get(key,-10000))<int(GAPS[kind]):return _drop("family_gap")
	var target:AudioStreamPlayer=null
	var busy:=0
	var committed_gain:=0.
	for p in voices:
		if p.playing:
			busy+=1
			committed_gain+=float(p.get_meta("m11_linear_gain",0.))
	for j:int in _lane(kind):
		if not voices[j].playing:
			target=voices[j]
			break
	if target==null:return _drop("full_lane")
	var n:=int(serials.get(key,0))
	var pitch:float=[1.0,.984,1.023,.994,1.014][n%5]
	var velocity:float=[1.0,.97,1.018,.982][n%4]
	# Density compensation is per newly admitted voice. Master, music and
	# other systems' volume/settings remain untouched. UI/unlock = one sound.
	var density:=1./sqrt(1.+busy*.30)
	# A native evidence harness may tap ONLY this bank at unity and relay to
	# the very same game bus. Music and other apps never enter the tap.
	target.bus=fixture_tap if fixture_tap!=&"" and AudioServer.get_bus_index(fixture_tap)>=0 else bus
	target.stream=clips[key]
	target.pitch_scale=pitch*(1.0-.012*clampi(tier,0,2) if kind!="unlock" else 1.0)
	var requested:=float(GAINS[kind])*level*velocity*density
	# Bound this bank's sum of voice gains, not the output of the whole game.
	# Reserve transient room for ONE direction prompt over the densest combat.
	var ceiling:=1.38 if kind=="unlock" else 1.14
	var local_gain:=minf(requested,maxf(0.,ceiling-committed_gain))
	if local_gain<.003:return _drop("mix_reserve")
	target.set_meta("m11_linear_gain",local_gain)
	target.volume_db=linear_to_db(local_gain)
	target.play()
	last[key]=now
	last_start=now
	serials[key]=n+1
	counts[key]=int(counts.get(key,0))+1
	return true

func set_battle_paused(value:bool)->void:
	battle_paused=value

func _post(kind:String,source:String,rank:int,delay:float,gain:float)->void:
	if delay<=.005:
		cue(kind,source,rank,gain)
		return
	# Collapse matching foley from 24 attacks before allocating pending systems.
	var key:=kind+"|"+source
	if queued_keys.has(key) and absf(float(queued_keys[key])-(pending_clock+delay))<.045:return
	if pending.size()>=32:
		_drop("overlap_queue")
		return
	var when:=pending_clock+delay
	pending.append({"due":when,"kind":kind,"source":source,"rank":rank,"gain":gain,"key":key})
	queued_keys[key]=when
	set_process(true)

func _process(delta:float)->void:
	if battle_paused:return
	pending_clock+=maxf(delta,0.)
	for i in range(pending.size()-1,-1,-1):
		var item:Dictionary=pending[i]
		if float(item.due)>pending_clock:continue
		pending.remove_at(i)
		if is_equal_approx(float(queued_keys.get(item.key,-2.)),float(item.due)):queued_keys.erase(item.key)
		cue(str(item.kind),str(item.source),int(item.rank),float(item.gain))
	if pending.is_empty():set_process(false)

func battle_cue(phase:String,actor:String,rank:int,leg:String="",delay:float=0.,duration:float=.23,gain:float=1.)->void:
	# A cast is only a declaration. Never play heal, absorption or interruption
	# in anticipation. Their dedicated material comes from a committed receipt.
	var when:=clampf(delay,0.,.9)
	match phase:
		"cast":
			_post("charge" if leg.contains("snipe") else "launch",actor,rank,when,gain)
			if actor in ["mushroom","longneck","claude"]:
				_post("flight",actor,rank,when+clampf(duration*.46,.047,.13),gain*.80)
		"hit":_post("burst" if actor=="mushroom" else "hit",actor,rank,when,gain)
		"secondary":_post("pierce" if actor=="longneck" else "burst" if actor=="mushroom" else "fire" if actor=="claude" else "hit",actor,rank,when,gain)
		"heal":_post("heal",actor,rank,when,gain)
		"shield":_post("buff",actor,rank,when,gain*.82)
		"absorb":_post("shield",actor,rank,when,gain)
		"zone":_post("rain" if actor=="fog" else "fire" if actor=="claude" else "control",actor,rank,when,gain)
		"buff":_post("buff",actor,rank,when,gain)
		"control":_post("interrupt" if leg.contains("interrupt") else "control",actor,rank,when,gain)
	if rank>=2 and (phase in ["secondary","absorb"] or (leg not in ["","normal"] and phase in ["zone","control","heal","buff"])):
		_post("super",actor,rank,when+.025,gain*.78)

func silence()->void:
	pending.clear()
	queued_keys.clear()
	set_process(false)
	for player in voices:player.stop()
	last.clear()

func snapshot()->Dictionary:
	var playing:=0
	for p in voices:
		if p.playing:playing+=1
	return {"loaded":ready_bank,"clips":clips.size(),"voices":voices.size(),"playing":playing,"played":counts.duplicate(),"dropped":skipped.duplicate(),"last_start_ms":last_start}
