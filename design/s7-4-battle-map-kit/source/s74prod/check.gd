extends SceneTree

func _initialize() -> void:
 var args := OS.get_cmdline_user_args()
 var base: String = args[0]
 var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(base.path_join("data/asset_manifest.json")))
 if doc == null or not doc.has("assets"):
  push_error("Manifest missing or invalid")
  quit(1)
  return
 var count := 0
 for key: String in doc.assets:
  var rec: Dictionary = doc.assets[key]
  var file_path := base.path_join(rec.file)
  var im := Image.load_from_file(file_path)
  if im == null or im.is_empty() or im.get_width() != int(rec.size_px[0]) or im.get_height() != int(rec.size_px[1]):
   push_error("PNG decode or size mismatch: " + key)
   quit(1)
   return
  count += 1
 print("Godot standalone PNG decode: ",count," / ",int(doc.count))
 quit(0 if count == int(doc.count) else 1)
