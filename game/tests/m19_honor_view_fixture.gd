extends RefCounted
## A gallery-only projection copy; never a Model, Wallet, SaveStore or live state.
## All 300 authoritative map IDs and cache IDs come from the actual production index.
const Index=preload("res://scripts/garden_guard/m19/honor_index.gd")
static func decorate(base:Dictionary,mode:String)->Dictionary:
	if not "--test-user" in OS.get_cmdline_user_args() or mode not in ["empty","partial","full"]:return {}
	var view:=base.duplicate(true)
	var all_cleared:=0;var all_found:=0;var all_forms:=0
	for i in view.regions.size():
		var r:Dictionary=view.regions[i];var n:=0;var tcount:=0;var nboxes:=0
		var remaining:Array[String]=[];var missing_clears:Array[String]=[]
		var target:=int(r.total) if mode=="full" else (mini(int(r.total),[50,35,50,18,8,5][i]) if mode=="partial" else 0)
		for gid:String in Index.MAPS:
			var map:Array=Index.MAPS[gid]
			if map[0]!=r.id:continue
			var done:=n<target
			if done:n+=1
			else:missing_clears.append(gid)
			var slots:int=map[1].size();tcount+=slots
			var opened:int=slots if mode=="full" or (done and i==0) else (mini(slots,1) if mode=="partial" and done else 0)
			nboxes+=opened
			if opened<slots:remaining.append(gid)
		r.cleared=n;r.complete=n==int(r.total);r.missing_clears=missing_clears
		r.treasure_total=tcount;r.treasure_owned=nboxes;r.treasure_complete=tcount>0 and nboxes==tcount;r.missing_levels=remaining
		all_cleared+=n;all_found+=nboxes
	for i in view.partners.size():
		var buddy:Dictionary=view.partners[i];var earned:=0
		for j in buddy.routes.size():
			var branch:Dictionary=buddy.routes[j]
			branch.chosen=mode=="full" or (mode=="partial" and (i<3 or j==0))
			branch.e1=mode=="full" or (mode=="partial" and (i<2 or (i%2==0 and j==0)))
			branch.e2=mode=="full" or (mode=="partial" and (i==0 or (i==1 and j==1)))
			earned+=int(branch.e1)+int(branch.e2)
		buddy.complete=earned==4;buddy.earned=earned;all_forms+=earned
	for i in view.bosses.size():
		var boss:Dictionary=view.bosses[i]
		boss.discovered=mode=="full" or (mode=="partial" and i<=5)
		boss.encountered=mode=="full" or (mode=="partial" and i<=3)
		boss.defeated=mode=="full" or (mode=="partial" and i<=1)
		boss.cleared=mode=="full" or (mode=="partial" and i<=2)
	for i in view.games.size():
		var game:Dictionary=view.games[i]
		var values:={"play_pack":75,"play_slots":3,"play_fruit":6,"play_pea":438,"play_pinball":277,"play_ball":9,"play_marble":7,"play_bubble":6,"play_sky":12}
		game.value=int(values.get(game.id,1)) if mode=="full" else (mini(5,int(values.get(game.id,1))) if mode=="partial" else 0)
	view.graduation.cleared=all_cleared;view.graduation.earned=all_cleared==int(view.graduation.total)
	view.treasure.owned=all_found;view.forms.owned=all_forms
	return view

