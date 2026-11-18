"""Build an active S2 save through nine genuine frozen-model clears and legal inputs."""
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def main():
    s=(ROOT/'game/tests/full_model_test.gd').read_text('utf8').split('func run() -> void:')[0]
    s=s.replace('res://scripts/garden_guard/model.gd','res://scripts/garden_guard/s2_frozen/model.gd').replace('res://scripts/garden_guard/save_store.gd','res://scripts/garden_guard/s2_frozen/save_store.gd')
    s+='''func run() -> void:
	var m=Model.new()
	for l in m.data.levels:
		var t=play(m,l.id)
		check(t.phase=="victory","fixture legitimate progression "+l.id)
	check(m.start_mission(false,"L04"),"fixture starts replay")
	m.farm(0);grow_and_spend(m,false);m.start_wave()
	for i in range(220):m.tick()
	m.state.camp.guardian="fog";m.state.camp.decor="camp_decor_02";m.state.mode="desktop";m.camp_farm("leafy");m.camp_tick(1.0);m.water();m.state.mode="main"
	check(m.state.battle.phase=="battle" and Store.new().valid(m.state),"real frozen S2 active fixture valid")
	var args=OS.get_cmdline_user_args()
	var f=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify(m.state,"\\t",true,true));f.close()
	print(JSON.stringify({"assertions":assertions,"failures":failures}));quit(0 if failures.is_empty() else 1)
'''
    (ROOT/'game/tests/s2_migration_fixture.gd').write_text(s,'utf8')
if __name__=='__main__':main()
