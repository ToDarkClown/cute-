extends RefCounted

## Drive the same single range picker as a player; never bypass the card or touch a save.
static func select_for(app: Node, level_id: String) -> bool:
	var selector := app.modal.find_child("CampaignChapterSelector",true,false) as OptionButton
	var catalog = app.model.campaign
	if selector == null or not catalog.visit_index.has(level_id):
		return false
	var sheet: int = catalog.journey_pages[catalog.visit_index[level_id]].chapter_index
	var row := selector.get_item_index(sheet)
	if row < 0:
		return false
	selector.select(row)
	selector.item_selected.emit(row)
	return true
