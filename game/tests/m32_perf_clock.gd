extends RefCounted
## Probe counters, never a frame limiter. P maps opt in via their isolated CLI.
static var enabled:bool="--m32-opt" in OS.get_cmdline_user_args() and "--test-user" in OS.get_cmdline_user_args()
static var measured:bool=false
static var bins:Dictionary={}
static func clock()->int:
	return Time.get_ticks_usec() if measured else 0
static func count(key:String,at:int)->void:
	if at>0:bins[key]=int(bins.get(key,0))+Time.get_ticks_usec()-at
static func reset()->void:
	bins.clear()
