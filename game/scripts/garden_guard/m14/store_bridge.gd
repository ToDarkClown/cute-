extends RefCounted
## The existing window shell uses these four calls. No legacy profile IO here.
var host
var error:String:
	get:return str(host.store.error) if is_instance_valid(host) else "存档尚未打开"
var blocked:bool:
	get:return not is_instance_valid(host) or host.blocked
var folder:=""
func save(_state:Dictionary)->bool:return is_instance_valid(host) and host.save_checkpoint()
func queue_write()->void:
	if is_instance_valid(host):host.queue_save()
func had_save()->bool:return is_instance_valid(host) and host.had_save
