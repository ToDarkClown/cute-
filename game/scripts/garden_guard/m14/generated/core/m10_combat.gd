extends "res://scripts/garden_guard/m14/generated/core/m67_combat.gd"

## Read-only normal-grain evidence. Never run these counters in a player's battle
## or the native pressure benchmark: explicit --m10-metrics is required.
var _eta_query:=false
var _eta_values:Dictionary={}

func valid_enemies(g:Dictionary)->Array:
	_eta_values.clear()
	_eta_query=true
	var result:Array=super.valid_enemies(g)
	_eta_query=false
	_eta_values.clear()
	return result

func eta(e:Dictionary)->float:
	if not _eta_query or not e.has("id"):return super.eta(e)
	var id:int=e.id
	if not _eta_values.has(id):_eta_values[id]=super.eta(e)
	return _eta_values[id]
