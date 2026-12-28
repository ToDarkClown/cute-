extends RefCounted
## Production file IO. Interruption before publication can only leave slot.new;
## the reader never interprets a temporary file as committed game state.

func write_temp(path:String, data:PackedByteArray)->Error:
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if not f:return FileAccess.get_open_error()
	f.store_buffer(data)
	f.flush()
	var result:=f.get_error()
	f.close()
	return result

func publish_verified(temp:String, destination:String)->Error:
	# Same directory/volume. On Windows the engine uses the replace-existing
	# rename operation. If blocked (ACL/locking/read-only), do not delete either bank.
	return DirAccess.rename_absolute(temp,destination)
