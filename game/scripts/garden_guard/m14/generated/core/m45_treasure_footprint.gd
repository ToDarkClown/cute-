extends RefCounted

## Isolated geometry helper. Keep UI and warehouse geometry independent of the level builder.
static func treasure_cells(lay:Dictionary)->Array:
	var cells:Array=[]
	for key in lay.get("boxes",{}):cells.append_array(lay.get("box_footprints",{}).get(key,[lay.boxes[key]]))
	return cells
