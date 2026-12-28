"""Actual M13 launcher and candidate host, genuine durable slot + UI course.
Only tests/driver changes: replace observer --script, fresh evidence-only slot, bound session time.
Never changes wallet, food, map, combat AI, unlocks or human settings. --generate-only is offline."""
from pathlib import Path
import argparse,json,os,time
import play_m13 as P
from m13_maps import verify_or_write
from m45_contract import canonical
G=P.R/'game'
DEST=G/'tests/m13_journey.gd'
def source():
    s=(G/'tests/m67_journey.gd').read_text('utf8')
    chunks=s[s.index('func require_('):s.index('func run()->')]+s[s.index('func acknowledge()'):]
    # Reuse tested UI actions, never the old model, old app construction or old stored receipts.
    chunks=chunks.replace('if option_("--journey=","")!="extended":','if option_("--journey=","")!="extended":')
    return ('''extends "res://tests/m13_play.gd"
## GENERATED acceptance driver from m67_journey UI primitives, never a runtime dependency.
const M9GuideQA=preload("res://tests/m9_guide_probe.gd")
const Teaching=preload("res://scripts/garden_guard/s5_onboarding.gd")
var m9_course:=true
func write_report(complete:bool)->void:
	opening['checks']=observations.duplicate()
	super.write_report(complete)
func on_player_ready()->void:
	var m=app.model
	var id:String=m.m3_level_id()
	opening["wallet"]=m.state.profile.coins
	opening["cleared"]=m.state.profile.cleared.duplicate()
	verify(m.get_script().resource_path=="res://scripts/garden_guard/m13/generated/session.gd" and not m.m67_quick,"real live M13, not a predecessor grant")
	if option_("--journey=","")=="m13-resume":
		var snap:Dictionary=m.m67_slot.progress
		verify(id=="G004" and m.state.profile.cleared==snap.profile.cleared and m.state.profile.coins==snap.profile.coins,"real resume retains wallet/progress")
		verify(m.read_lessons.has("m11.talent.help.purchased") and m.read_lessons.has("m9.pay1") and m.read_lessons.has("m9.pay2"),"paid and learned through the preceding 3 actual wins")
		app.show_levels();await frames(5)
		var current:=app.modal.find_child("CampaignLevel_G004",true,false) as Button
		var locked:=app.modal.find_child("CampaignLevel_G005",true,false) as Button
		verify(is_instance_valid(current) and not current.disabled and is_instance_valid(locked) and locked.disabled,"G004 unlocked/G005 locked")
		await shot("m13-continued-selector");app.close_modal();await frames(4)
		var active_b:Dictionary=m.state.battle
		for idx in active_b.plots.size():
			if m.mature(idx):await click_control(app.main_view.plot_buttons[idx])
		for idx in 3:
			if active_b.food<2:break
			await recruit(app.main_view,m,"bigmouth")
		app.clear_notice()
		if not require_(not active_b.guardians.is_empty() and m.can_start(),"G004 real ordinary deployment"):return
		await click_control(app.main_view.start);await frames(5)
		if not require_(active_b.phase=="battle","G004 began normal combat before retry"):return
		await wait_for_ready(0)
		verify(active_b.phase in ["prep","defeat","victory"],"G004 real first wave resolved")
		opening["g004_combat"]={"phase":active_b.phase,"wave":active_b.wave,"hp":active_b.hp,"food":active_b.food}
		await shot("m13-g004-after-wave")
		var before:int=m.state.profile.coins
		await preload("res://tests/m10_guide_probe.gd").restart(self)
		verify(m.state.profile.coins==before and m.state.battle.level=="G004" and m.state.battle.wave==0,"native restart kept earlier settlement; zero old units")
		app.show_codex();await frames(5)
		verify(app.modal_open,"normal campaign handbook opened");await shot("m13-handbook");app.close_modal()
		await app.open_shop();await frames(6)
		verify(app.shop_open(),"real owned-cosmetics shop reachable");await shot("m13-shop")
		if app.shop_open():app.close_modal()
		for mode:String in ["garden","pet"]:
			app.switch_mode(mode);await frames(8)
			verify(m.state.mode==mode and is_instance_valid(app.companion_window),"actual companion mode "+mode)
			var image:Image=app.companion_window.get_texture().get_image()
			verify(image!=null and not image.is_empty() and image.save_png(report_path.get_base_dir().path_join("m13-"+mode+".png"))==OK,"companion viewport "+mode)
		app.switch_mode("main");await frames(6)
		app.open_arcade_hub();await frames(6)
		verify(is_instance_valid(app.arcade_hub) and app.arcade_hub.is_visible_in_tree(),"arcade hub reachable without purchase/wager")
		await shot("m13-arcade")
		var pea:Button=app.arcade_hub.find_child("Arcade_play_pea",true,false)
		verify(is_instance_valid(pea) and not pea.disabled,"seed catching card is available")
		if is_instance_valid(pea) and not pea.disabled:
			await click_control(pea);await frames(12)
			verify(app.desktop_view.activity_open(),"seed catching actually entered")
			if app.desktop_view.activity_open():app.desktop_view.exit_activity()
			await frames(8);verify(app.arcade_hub_open,"exit minigame returned to its real hub")
		app.close_arcade_hub();await frames(6)
		verify(m.state.mode=="main" and m.state.profile.coins==before,"returned from modes with unchanged wallet")
		opening["resumed"]=true
		save_checkpoint();write_report(failures.is_empty());quit(0 if failures.is_empty() else 1);return
	await course(m,app.main_view,m.state.battle)
'''+chunks).encode()
def main(argv=None):
    a=argparse.ArgumentParser();a.add_argument('--generate-only',action='store_true');q=a.parse_args(argv)
    verify_or_write(DEST,source(),q.generate_only)
    if q.generate_only:return
    if not P.play_m3.idle():raise RuntimeError('Godot busy, no start')
    work=P.R/'tmp/checks'/('m13-native-course-'+str(time.time_ns()));work.mkdir()
    saved_dir=P.STORE;saved_ptr=P.PTR;saved_rt=P.rt.run_guarded;oldrun=P.rt.run
    runs=[]
    def guarded(cmd,**kwargs):
        args=list(cmd);i=args.index('--script')+1
        if args[i]!='res://tests/m13_play.gd' or '--test-user' not in args or '--m13' not in args:raise RuntimeError('Unexpected command')
        args[i]='res://tests/m13_journey.gd'
        return saved_rt(args,**kwargs)
    def drive(name,**k):
        if len(runs)>4 or name!='m13_play' or not k['visible']:raise RuntimeError('Unexpected case')
        k['extra']=list(k['extra'])+['--journey='+('m13-resume' if len(runs)==4 else 'm11-course')]
        k['timeout']=210
        try:
            return oldrun(name,**k)
        finally:
            file=Path(os.environ['GARDEN_GUARD_REPORT_DIR'])/'m13_play.json'
            runs.append({'dir':file.parent.relative_to(P.R).as_posix(),'receipt':P.read(file) if file.is_file() else None})
            if not P.play_m3.idle():raise RuntimeError('Godot did not exit; stopped')
    try:
        P.STORE=work/'slots';P.PTR=P.STORE/'current.json'
        P.rt.run_guarded=guarded;P.rt.run=drive
        assert P.main(['--new'])==0 and len(runs)==4
        assert P.main(['--continue'])==0 and len(runs)==5
        r=[x['receipt'] for x in runs]
        assert all(x and x['complete'] and not x['failures'] for x in r)
        assert [x['ready']['id'] for x in r]==['G001','G002','G003','G004','G004']
        for a,b in zip(r[:3],r[1:4]):
            assert a['ready']['next_sample']==b['ready']['id'] and a['ready']['settled_coins']==b['ready']['wallet']
        assert r[-1]['ready']['resumed'] and r[2]['ready']['m11_talent_provenance']['continued']
        print('M13 checked actual G001->G004 continued slot and normal UI')
    finally:
        P.STORE=saved_dir;P.PTR=saved_ptr;P.rt.run_guarded=saved_rt;P.rt.run=oldrun
        (work/'journey.json').write_bytes(canonical(runs));print(work)
if __name__=='__main__':main()
