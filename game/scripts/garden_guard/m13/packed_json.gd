extends Resource
## Versioned portable binary archive. Standard hexadecimal serialization in text;
## decompress only exact registered gzip bytes, then validate canonical JSON independently.
@export var payload_format:int=0
@export var gzip_hex:String=""
@export var gzip_length:int=0
@export var gzip_sha256:String=""
@export var length:int=0
@export var payload_sha256:String=""
func read_verified(expected:String,expected_gzip:String)->Dictionary:
	if payload_format!=2 or length<=0 or length>4*1024*1024 or expected.length()!=64 or payload_sha256!=expected:return {}
	if gzip_length<=0 or gzip_length>4*1024*1024 or gzip_hex.length()!=gzip_length*2 or expected_gzip.length()!=64 or gzip_sha256!=expected_gzip:return {}
	var compressed:=gzip_hex.hex_decode()
	var ctx:=HashingContext.new()
	if compressed.size()!=gzip_length or ctx.start(HashingContext.HASH_SHA256)!=OK or ctx.update(compressed)!=OK or ctx.finish().hex_encode()!=expected_gzip:return {}
	var data:=compressed.decompress(length,FileAccess.COMPRESSION_GZIP)
	if data.size()!=length or ctx.start(HashingContext.HASH_SHA256)!=OK or ctx.update(data)!=OK or ctx.finish().hex_encode()!=expected:return {}
	var v:Variant=JSON.parse_string(data.get_string_from_utf8())
	return v if v is Dictionary else {}
