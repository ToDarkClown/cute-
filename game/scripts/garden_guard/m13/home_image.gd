extends Resource
## The exact approved PNG bytes use hexadecimal serialization, not a redraw or re-encode.
## No file-system PNG reads or importer-dependent decompression/alpha-edge changes.
@export var payload_format:int=0
@export var art_sha256:String=""
@export var png_hex:String=""
@export var png_length:int=0
@export var anchor_info:String=""
@export var accepted_size:Vector2=Vector2.ZERO
func decoded()->Dictionary:
	if payload_format!=2 or png_length<=0 or png_length>4*1024*1024 or png_hex.length()!=png_length*2 or art_sha256.length()!=64:return {}
	var bytes:=png_hex.hex_decode()
	var digest:=HashingContext.new()
	if bytes.size()!=png_length or digest.start(HashingContext.HASH_SHA256)!=OK or digest.update(bytes)!=OK or digest.finish().hex_encode()!=art_sha256:return {}
	var art:=Image.new()
	if art.load_png_from_buffer(bytes)!=OK:return {}
	var measure:Variant=JSON.parse_string(anchor_info)
	if not measure is Dictionary or not measure.has_all(["a","b"]) or accepted_size.x<=0 or accepted_size.y<=0:return {}
	return {"image":art,"measure":measure,"accepted":accepted_size}
