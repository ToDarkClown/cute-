extends "res://scripts/garden_guard/s5_campaign_view.gd"
## The in-game campaign UI shows the active trial thumbnail only on its source
## level. Other level cards remain official; separate trial startup selects maps.
const Mini=preload("res://tests/m1_g134_picker.gd")
func _init(controller:Node)->void:
	super(controller)

func _level_card(grid:GridContainer,id:String,terminal:bool)->void:
	super._level_card(grid,id,terminal)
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
