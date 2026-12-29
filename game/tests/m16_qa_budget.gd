extends RefCounted
## Isolated affordability boundary, never a natural economy claim, save has four fresh OS paths.
const Wallet=preload("res://scripts/garden_guard/economy/wallet.gd")
static func fund(t,amount:int,what:String)->bool:
	var m=t.app.model
	if not t.require_("--test-user" in OS.get_cmdline_user_args() and OS.get_environment("GG_M16_QA").is_absolute_path(),"cost fixture is isolated"):return false
	var before:int=m.state.profile.coins
	var delta:=maxi(0,amount-before)
	if delta:
		var snapshot:Dictionary=m.state.duplicate(true)
		var tx:Dictionary=Wallet.credit(m.state.profile,delta,"legacy","m16-controlled-qa-"+what)
		if not t.require_(tx.ok and int(m.state.profile.coins)==before+delta and m.commit_economy(snapshot),"actual isolated ledger credit and persistent QA transaction: "+what):return false
	t.log_.get_or_add("controlled_affordability",{})[what]={"natural_start":before,"test_credit":delta,"actual_price":amount,"funded":int(m.state.profile.coins),"scope":"QA boundary ONLY: credited exact shortage; no free ownership; actual storefront purchase required. Not a new-player earning claim."}
	return true

static func buy_cushion(t,life,ui)->bool:
	var m=t.app.model
	var price:int=m.Economy.shop_price(life.Profiles.FURNITURE.cushion.price)
	if not fund(t,price,"cushion"):return false
	ui.furniture();await t.frames(6)
	var win:Window=t.app.companion_menu
	var purchase:Button
	for b in win.find_children("*","Button",true,false):
		if b.tooltip_text==life.Profiles.FURNITURE.cushion.hint and b.is_visible_in_tree():
			purchase=b;break
	if not t.require_(is_instance_valid(purchase) and not purchase.disabled,"real live cushion purchase row"):return false
	var ancestor:Node=purchase.get_parent()
	while is_instance_valid(ancestor) and not (ancestor is ScrollContainer):ancestor=ancestor.get_parent()
	if ancestor is ScrollContainer:ancestor.ensure_control_visible(purchase);await t.frames(4)
	var before:int=m.state.profile.coins
	await t.click_control(purchase);await t.frames(12)
	t.log_["cushion_purchase"]={"before":before,"after":int(m.state.profile.coins),"price":price,"inventory":life.life.furniture.has("cushion"),"placed":t.app.desk_furniture.placed("cushion"),"save_failure":t.app.save_failure,"note":str(t.app.toast.text)}
	return t.require_(before-int(m.state.profile.coins)==price and life.life.furniture.has("cushion"),"clicking actual purchase row charged exactly the cushion price and recorded ownership")
