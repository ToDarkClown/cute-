"""Derive S4's trace runner from the preserved S3 strategy (no rule stubs)."""
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def main():
    text=(ROOT/'game/tests/s3_campaign_test.gd').read_text('utf8')
    text=text.replace('var strategy_name="original"','var strategy_name="original"\nvar modifier=""\nvar elite=false')
    text=text.replace('check(m.start_mission(false,level_id),','check(m.start_mission(false,level_id,modifier,elite),')
    text=text.replace('b.level in ["C02","C03"]','b.level in ["C01","C02","C03"]')
    text=text.replace('b.level in ["C02","C03"]','b.level in ["C01","C02","C03"]')
    text=text.replace('check(Store.new().valid(m.state),"saved model valid "+level_id+"/"+str(wave+1))','var validation=Store.new();var valid=validation.valid(m.state);check(valid,"saved model valid "+level_id+"/"+str(wave+1)+" "+validation.error)')
    text=text.replace('"zero-supply clear "+l.id','"zero-supply/talent/command clear "+l.id')
    text=text.replace('if b.phase=="reward":','while b.phase=="reward":')
    text=text.replace('var id=choice(m);check(m.choose_upgrade(id) and not m.choose_upgrade(id),"upgrade once "+id)','var id=choice(m);var source=b.reward_queue[0].source;check(m.choose_upgrade(id,source) and not m.choose_upgrade(id,source),"upgrade once "+id)')
    text=text.replace('for id in ["thick_hide"','for id in ["field_rations","thick_hide"')
    text=text.replace('"saved model valid "+level_id+"/"+str(wave+1)','"saved model valid "+level_id+"/"+str(wave+1)+" "+Store.new().error')
    text=text.replace('"level":level_id,"strategy":strategy','"level":level_id,"modifier":modifier,"elite":elite,"strategy":strategy')
    start=text.index('\tfor strategy in ["mushroom","bell"]:')
    end=text.index('\tvar args=OS.get_cmdline_user_args()',start)
    text=text[:start]+'''\tfor variant in ["lean","rich","dual"]:
\t\tmodifier=variant
\t\tfor l in m.data.levels:
\t\t\tvar t=play(m,l.id)
\t\t\tcheck(t.phase=="victory","modifier clear "+l.id+" "+variant)
\tmodifier="";elite=true
\tfor id in ["L03","L06","L09","C01","C02","C03"]:
\t\tvar t=play(m,id);check(t.phase=="victory","elite clear "+id)
'''+text[end:]
    (ROOT/'game/tests/s4_campaign_test.gd').write_text(text,'utf8')
if __name__=='__main__':main()
