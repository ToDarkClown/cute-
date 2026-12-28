extends RefCounted
## Native test-only transparent audio tap. It records our own original one-shots
## before the existing game/window bus. Never samples BGM, system audio or mic.
var bank:Node
var bus:StringName=&""
var cap:AudioEffectCapture
var rate:int=0

func start(target:Node)->bool:
	if not OS.get_cmdline_user_args().has("--test-user") or DisplayServer.get_name()=="headless" or not is_instance_valid(target):return false
	if not target.ready_bank:return false
	var send:StringName=&"Master"
	if is_instance_valid(target.service):send=StringName(target.service.call("active_bus"))
	if AudioServer.get_bus_index(send)<0:return false
	bus=StringName("M11EvidenceStem"+str(get_instance_id()))
	if AudioServer.get_bus_index(bus)>=0:return false
	bank=target
	AudioServer.add_bus()
	var idx:=AudioServer.bus_count-1
	AudioServer.set_bus_name(idx,bus)
	AudioServer.set_bus_send(idx,send)
	cap=AudioEffectCapture.new()
	cap.buffer_length=4.0
	AudioServer.add_bus_effect(idx,cap)
	rate=int(AudioServer.get_mix_rate())
	target.fixture_tap=bus
	return true

func finish(filename:String)->Dictionary:
	var report:={"scope":"M11 original in-engine voice stem at unity, before existing game bus; not device output or a listening test","rate":rate,"frames":0,"peak":0.,"rms":0.,"hard_clip_samples":0,"active_stereo_samples":0,"discarded_frames":0,"saved":false}
	if bus==&"" or cap==null:return report
	var n:=cap.get_frames_available()
	var dropped:=cap.get_discarded_frames()
	var v:=cap.get_buffer(n) if n>0 else PackedVector2Array()
	close()
	report.frames=v.size()
	report.discarded_frames=dropped
	if v.is_empty():return report
	var bytes:=PackedByteArray()
	bytes.resize(v.size()*4)
	var peak:=0.
	var square:=0.
	var clipped:=0
	var active:=0
	for i in v.size():
		var s:Vector2=v[i]
		peak=maxf(peak,maxf(absf(s.x),absf(s.y)))
		square+=s.x*s.x+s.y*s.y
		for c in 2:
			var x:=s.x if c==0 else s.y
			if absf(x)>=1.:clipped+=1
			if absf(x)>.00015:active+=1
			bytes.encode_s16(i*4+c*2,clampi(roundi(x*32767),-32768,32767))
	report.peak=peak
	report.rms=sqrt(square/(v.size()*2.))
	report.hard_clip_samples=clipped
	report.active_stereo_samples=active
	var path:=filename.replace("\\","/").simplify_path()
	if not path.contains("/tmp/checks/") or not path.get_file().begins_with("M11-") or path.get_extension()!="wav" or active==0:return report
	var w:=AudioStreamWAV.new()
	w.stereo=true;w.format=AudioStreamWAV.FORMAT_16_BITS;w.mix_rate=rate;w.data=bytes
	report.saved=w.save_to_wav(path)==OK
	return report

func close()->void:
	if is_instance_valid(bank):bank.fixture_tap=&""
	var i:=AudioServer.get_bus_index(bus) if bus!=&"" else -1
	if i>0:AudioServer.remove_bus(i)
	bus=&""
	bank=null

func _notification(what:int)->void:
	if what==NOTIFICATION_PREDELETE and bus!=&"":close()
