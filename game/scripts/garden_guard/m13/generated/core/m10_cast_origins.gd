extends "res://scripts/garden_guard/s7_cast_origins.gd"
## Generated M13 runtime projection; source of truth: tests/m10_cast_origins.gd
## Keep authoritative role/cast cues. Their original placement checks now
## reserve the relocated M10 health bars and already-laid-out status icons.
var enemy_hud:Node2D

func _draw()->void:
	if not is_instance_valid(enemy_hud):
		super._draw()
		return
	var original:Array[Rect2]=protected
	protected=protected.duplicate()
	protected.append_array(enemy_hud.protected_rows)
	var ordinary:Array=[]
	for node in enemy_hud.bar_nodes.values():
		if is_instance_valid(node) and not node.show_bar:
			ordinary.append(node)
			node.show_bar=true
	# The original badge placer interprets show_bar=false as a boss; expose
	# ordinary bars only during this synchronous read, restore before returning.
	super._draw()
	for node in ordinary:
		if is_instance_valid(node):node.show_bar=false
	protected=original
