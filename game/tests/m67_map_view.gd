extends "res://tests/m45_map_view.gd"
## Campaign sign shows the real five-map region, not the former Q/reference alias.
var m67_sign_stamp:=""
func refresh_level_sign()->void:
	if not m32_active() or not app.model.m67_active() or not is_instance_valid(level_name):
		super.refresh_level_sign();return
	var m=app.model
	var c:Dictionary=m.held_candidate
	var stamp:="%s:%s:%s:%s"%[c.id,m.state.battle.wave,m.state.profile.cleared.size(),level_name.get_instance_id()]
	if stamp==m67_sign_stamp:return
	m67_sign_stamp=stamp
	super.refresh_level_sign()
	var n:=int(str(c.id).substr(1));var first:=((n-1)/5)*5+1
	var caption:="%s · 第 %d–%d 关"%[str(c.brief.region_title),first,first+4]
	var title:=str(c.brief.title)
	if not title.begins_with(str(c.id)):title=str(c.id)+" · "+title
	level_name.text=title
	level_chapter.text=caption
	var sign_button:Button=level_name.get_parent()
	sign_button.tooltip_text=caption+" · "+title
	sign_button.accessibility_description=sign_button.tooltip_text
