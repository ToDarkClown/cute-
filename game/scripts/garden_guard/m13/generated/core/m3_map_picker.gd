extends "res://scripts/garden_guard/s5_campaign_view.gd"
## Generated M13 runtime projection; source of truth: tests/m3_map_picker.gd
## The in-game campaign UI shows the active trial thumbnail only on its source
## level. Other level cards remain official; separate trial startup selects maps.
const Mini=preload("res://scripts/garden_guard/m13/generated/core/m1_g134_picker.gd")
func _init(controller:Node)->void:
	super(controller)

func _level_card(grid:GridContainer,id:String,terminal:bool)->void:
	super._level_card(grid,id,terminal)
	if app.model.has_method("m67_active") and app.model.m67_active():
		var level:Dictionary=app.model.campaign.level(id)
		var button:Button=grid.get_node("CampaignLevel_"+id)
		var goal:String={"boss":"首领","counterraid":"拆窝","outpost":"前哨","sluice":"水闸","multilane":"多路"}.get(level.m67_kind,"")
		button.tooltip_text=button.tooltip_text.replace("%d个入口"%level.recipe.variants[0].paths.size(),"%d个入口"%level.m67_mouths)
		for label in button.get_children():
			if label is Label and "路" in label.text and "波" in label.text:
				label.text=label.text.replace("%d路"%level.recipe.variants[0].paths.size(),"%d路"%level.m67_mouths)
				if not goal.is_empty():label.text=label.text.replace("守仓",goal)
		return
	if not app.model.m1_active() or id!=str(app.model.state.battle.level):return
	var card:Button=grid.get_node_or_null("CampaignLevel_"+id)
	if not card:return
	var old:Control=card.get_node_or_null("CampaignMap")
	if not old:return
	var thumb:=Mini.PlotMap.new();thumb.layout=app.model.m1_layout();thumb.art=app.art
	card.remove_child(old);old.queue_free();thumb.name="CampaignMap"
	thumb.set_meta("m3_revision",thumb.layout.revision)
	thumb.mouse_filter=Control.MOUSE_FILTER_IGNORE
	card.add_child(thumb);thumb.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	thumb.offset_left=10;thumb.offset_right=-10;thumb.offset_top=33;thumb.offset_bottom=119
