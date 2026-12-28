extends "res://scripts/garden_guard/m13/generated/core/t10_wave_overlay.gd"
## Generated M13 runtime projection; source of truth: tests/m1_g134_catalog.gd
## One-level in-memory view layered above the unmodified R2 wave overlay. Neither
## the original catalog nor the campaign's shipped/cached dictionaries are changed.
const Layout = preload("res://scripts/garden_guard/m13/generated/core/m1_g134_layout.gd")
var m1_mode:=""
var layout:Dictionary={}

func level(id:String)->Dictionary:
	var source:Dictionary=super.level(id)
	if id!="G134" or m1_mode not in ["original-road","new-road"] or source.is_empty():return source
	if layout.is_empty():layout=Layout.build(source,m1_mode)
	return layout.level
