"""Small mechanical self-test for the difficulty metric. Pure Python; no writes."""
from copy import deepcopy
from audit_s7_campaign_ease import score,annotate,roles,directory,static_rows
def case(h=10,objective=None,cap=None,phase='victory',**kw):
    return dict(hp=h,hp_max=10,goal_hp=objective if objective is not None else [h],goal_hp_max=cap or [10],
                phase=phase,goal='survive',guard_deaths=0,peak_progress=0.30,danger_ticks=0,waves=[],**kw)
def main():
    easy=case()
    assert score(easy)==10 and score(case(h=1))<6 and score(case(phase='defeat'))==0
    dual=case(10,[6,1],[6,6]);dual['goal']='dual'
    cart=case(10,[1],[6]);cart['goal']='escort'
    assert abs(score(dual)-score(cart))<.001 and abs(score(case(10,[6,6],[6,6]))-10)<.001
    assert score(dict(easy,level="G001"))==score(dict(easy,level="G300"))
    assert score(dict(easy,guard_deaths=3))<score(easy)
    assert score(dict(easy,peak_progress=.98,danger_ticks=160))<score(easy)
    meta={'id':'G135','normal_target':7,'normal_target_lo':6.2,'normal_target_hi':7.8}
    single=annotate(meta,{('C','0'):easy,('C','1'):case(phase='defeat')})
    assert single['C_wins']==1 and single['C_ease']==10 and single['C_screen']=='one_tactic_only'
    assert 'C_ease'not in annotate(meta,{('C','0'):easy})
    data=directory();r=roles(data)
    assert len(r)==300 and all(r[n]=='tutorial'for n in (1,2,3))
    assert all(r[n]=='boss_peak' for n in (50,100,150,156,200,250,266,300))
    assert all(r[n+1]=='recovery' for n in range(1,300) if 'peak'in r[n])
    assert all('peak'not in r[n+1] for n in range(1,300) if 'peak'in r[n])
    assert sum(z['waves']for z in static_rows(data,r))==sum(len(q['waves'])for _,q,_ in data.values())
    print('13 metric & cadence invariants passed (Python only, no combat).')
if __name__=='__main__':main()
