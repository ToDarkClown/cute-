extends RefCounted
## Candidate profile, not the developer checkpoint or legacy production store.
## Every bank is a complete typed state: wallet, settlement keys, inventory,
## progress, inventory arrivals and camp cannot be published independently.
const RewardBook=preload("res://scripts/garden_guard/m14/reward_book.gd")
const Paths=preload("res://scripts/garden_guard/m14/save_path.gd")
const NativeIO=preload("res://scripts/garden_guard/m14/save_io.gd")
const MAGIC:="GGM14SAV"
const PLAYER_MAGIC:="GGPLAYER"
const FORMAT:=1
const SCHEMA:="garden-guard.player/1"
const LIMIT:=32*1024*1024
const BANKS:=["state.a","state.b"]
# Host-selected identity, never selected by the command line or an imported account.
var player_profile:bool=false
var io=NativeIO.new()
var error:String=""
var warning:String=""
var folder:String=""
var slot_id:String=""
var revision:int=0
var blocked:=true
var _live:int=-1
var _saved:Dictionary={}
var _listener:TCPServer
var _writing:=false

static func _gid(id:Variant)->bool:
	if not id is String or id.length()!=4 or id[0]!="G":return false
	var i:=int(id.substr(1))
	return i>=1 and i<=300 and id=="G%03d"%i

static func valid(p:Variant)->bool:
	if not p is Dictionary or p.get("schema")!=SCHEMA or not _gid(p.get("current")):return false
	for key in ["profile","settings","camp","read_lessons","treasure_book"]:
		if not p.get(key) is Dictionary:return false
	var profile:Dictionary=p.profile
	if not profile.get("coins") is int or profile.coins<0 or profile.coins>1000000000:return false
	if not profile.get("economy") is Dictionary or not profile.economy.get("recent") is Array or not profile.economy.get("totals") is Dictionary or not profile.economy.get("watermarks") is Dictionary:return false
	for key in ["unlocked","cleared","settled"]:
		if not profile.get(key) is Array:return false
	if not profile.get("growth_ranks") is Dictionary or not p.camp.get("pet_life") is Dictionary or not p.camp.get("friendship") is Dictionary:return false
	if not p.settings.get("tutorial") is bool or not p.get("tools") is Array or not p.get("mission_counter") is int or p.mission_counter<0:return false
	for key in p.treasure_book:
		if not _gid(key) or not p.treasure_book[key] is Dictionary:return false
	return RewardBook.valid(profile) and preload("res://scripts/garden_guard/m21/gift_rules.gd").valid(profile)

static func _hash(data:PackedByteArray)->PackedByteArray:
	var h:=HashingContext.new()
	if h.start(HashingContext.HASH_SHA256)!=OK or h.update(data)!=OK:return PackedByteArray()
	return h.finish()

func _encode(p:Dictionary,seq:int)->PackedByteArray:
	var body:=var_to_bytes({"slot":slot_id,"revision":seq,"payload":p})
	if body.is_empty() or body.size()+44>LIMIT:return PackedByteArray()
	var data:PackedByteArray=(PLAYER_MAGIC if player_profile else MAGIC).to_ascii_buffer()
	data.resize(12)
	data.encode_u32(8,FORMAT)
	var digest:=_hash(body)
	if digest.size()!=32:return PackedByteArray()
	data.append_array(digest)
	data.append_array(body)
	return data

func _read(path:String)->Dictionary:
	if not FileAccess.file_exists(path):return {"kind":"missing"}
	var f:=FileAccess.open(path,FileAccess.READ)
	if not f:return {"kind":"unreadable"}
	var size:=f.get_length()
	if size<45 or size>LIMIT:return {"kind":"corrupt"}
	var data:=f.get_buffer(size)
	f.close()
	if data.size()!=size or data.slice(0,8).get_string_from_ascii()!=(PLAYER_MAGIC if player_profile else MAGIC):return {"kind":"corrupt"}
	var version:=data.decode_u32(8)
	if version!=FORMAT:return {"kind":"future" if version>FORMAT else "corrupt"}
	var body:=data.slice(44)
	if data.slice(12,44)!=_hash(body):return {"kind":"corrupt"}
	# Never allow object deserialization. Preserve integer IDs, numeric keys and
	# native vector types rather than round-tripping them through JSON floats.
	var row:Variant=bytes_to_var(body)
	if not row is Dictionary or row.get("slot")!=slot_id or not row.get("revision") is int or row.revision<1 or not valid(row.get("payload")):return {"kind":"corrupt"}
	return {"kind":"valid","revision":row.revision,"payload":row.payload,"digest":data.slice(12,44)}

func _scan()->Dictionary:
	var best:Dictionary={}
	var best_bank:=-1
	var damaged:=false
	for i in BANKS.size():
		var row:=_read(folder.path_join(BANKS[i]))
		if row.kind=="future":return {"error":"存档来自更新版本。请使用兼容版本打开；未覆盖存档。"}
		if row.kind=="unreadable":return {"error":"暂时无法读取存档，请检查目录权限；未覆盖存档。"}
		if row.kind=="corrupt":damaged=true;continue
		if row.kind!="valid":continue
		if best_bank>=0 and row.revision==best.revision and row.digest!=best.digest:
			return {"error":"存档的两个副本版本冲突；请保留文件并联系支持。"}
		if best_bank<0 or row.revision>best.revision:best=row;best_bank=i
	if best_bank<0 and damaged:return {"error":"主存档和备用副本均无法验证。未创建新档，原文件已保留。"}
	return {"bank":best_bank,"data":best.get("payload",{}),"seq":best.get("revision",0),"damaged":damaged}

func _fail_open(message:String)->Dictionary:
	close_slot();error=message
	return {"ok":false,"exists":false,"payload":{},"revision":0,"recovered":false,"warning":"","error":message}

func open_slot(slot:String="main")->Dictionary:
	close_slot();error="";warning=""
	var override_slot:=OS.get_environment("GG_M14_SLOT")
	if not player_profile and slot=="main" and not override_slot.is_empty() and "--test-user" in OS.get_cmdline_user_args():slot=override_slot
	if not Paths.named_slot(slot):return _fail_open("无效的玩家档位。")
	var root:Dictionary=Paths.roots(player_profile)
	if root.has("error"):return _fail_open(root.error)
	slot_id=slot;folder=str(root.path).path_join("players").path_join("slot-"+slot)
	if Paths.redirected(folder) or DirAccess.make_dir_recursive_absolute(folder)!=OK:return _fail_open("无法创建独立玩家目录。")
	if not DirAccess.open(folder):return _fail_open("无法读取独立玩家目录。")
	for name in ["state.a","state.b","slot.new"]:
		if Paths.redirected(folder.path_join(name)):return _fail_open("档位文件被重定向；原文件未更改。")
	_listener=TCPServer.new()
	if _listener.listen(49152+posmod(folder.to_lower().hash(),16384),"127.0.0.1")!=OK:
		return _fail_open("无法独占档位。请关闭使用此档位的另一个游戏后重试。")
	var found:=_scan()
	if found.has("error"):return _fail_open(found.error)
	blocked=false;_live=found.bank;revision=found.seq;_saved=found.data
	if found.damaged:warning="一个存档副本损坏，已载入最近的有效副本。原损坏文件在下次成功保存前保留。"
	return {"ok":true,"exists":_live>=0,"payload":_saved.duplicate(true),"revision":revision,"recovered":bool(found.damaged),"warning":warning,"error":""}

func close_slot()->void:
	if _listener:_listener.stop()
	_listener=null;blocked=true;revision=0;_live=-1;_saved={};folder="";slot_id="";_writing=false

func commit_payload(payload:Dictionary)->bool:
	error=""
	if blocked or _writing or not _listener or not _listener.is_listening():return _reject("存档未就绪。")
	if not valid(payload):return _reject("游戏资料校验失败，本次更改未写入。")
	if _live>=0 and payload==_saved:return true
	_writing=true
	var ok:=_commit(payload)
	_writing=false
	return ok

func _commit(p:Dictionary)->bool:
	var before:=_scan()
	if before.has("error") or before.seq!=revision or before.data!=_saved:
		blocked=true
		return _reject("档位在游戏外发生改变或不可读；停止写入，请重新打开。")
	var seq:=revision+1
	var data:=_encode(p,seq)
	if data.is_empty():return _reject("存档过大或无法编码。")
	var dest:=0 if _live<0 else 1-_live
	var tmp:=folder.path_join("slot.new")
	var target:=folder.path_join(BANKS[dest])
	if Paths.redirected(tmp) or Paths.redirected(target):return _reject("检测到档位路径异常，本次未写入。")
	if io.write_temp(tmp,data)!=OK:return _reject("存档暂存写入失败，请检查磁盘空间；先前进度未更改。")
	var check:=_read(tmp)
	if check.get("kind")!="valid" or check.revision!=seq or check.payload!=p:return _reject("新存档未通过回读校验，先前进度未更改。")
	if io.publish_verified(tmp,target)!=OK:return _reject("暂存文件未能发布，先前进度未更改。")
	# The rename is the single commit point. Never report business rollback after
	# this point. The other bank still contains the previous successful version.
	_live=dest;revision=seq;_saved=p.duplicate(true)
	return true

func _reject(message:String)->bool:error=message;return false

func snapshot(model,current_gid:String)->Dictionary:
	var s:Dictionary=model.state
	var tools:Array=s.get("battle",{}).get("tools",model.m67_travel_tools).duplicate(true)
	return {"schema":SCHEMA,"current":current_gid,"profile":s.profile.duplicate(true),"camp":s.camp.duplicate(true),
		"settings":s.settings.duplicate(true),"mission_counter":s.mission_counter,"tools":tools,
		"read_lessons":model.read_lessons.duplicate(true),"treasure_book":model.m67_treasure_book.duplicate(true)}

func commit_model(model,current_gid:String)->bool:
	return commit_payload(snapshot(model,current_gid))

func apply_persistent(model,payload:Dictionary)->bool:
	if not valid(payload):return _reject("无法还原玩家资料。")
	model.state.profile=payload.profile.duplicate(true)
	model.state.settings=payload.settings.duplicate(true)
	# This host restores snapshots directly rather than via the S5 migrator.
	preload("res://scripts/garden_guard/model.gd").install_typing_click_defaults(model.state.settings)
	model.state.camp=payload.camp.duplicate(true)
	model.state.mission_counter=payload.mission_counter
	model.read_lessons=payload.read_lessons.duplicate(true)
	model.m67_treasure_book=payload.treasure_book.duplicate(true)
	model.m67_travel_tools=payload.tools.duplicate(true)
	var gid:String=model.m3_level_id()
	if not _gid(gid):gid=payload.current
	model.session_ledger=model.m67_treasure_book.get_or_add(gid,{})
	return true
