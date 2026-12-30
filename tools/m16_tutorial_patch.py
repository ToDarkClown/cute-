"""Only the formal M16R G003 course gets four waves of 5/5/5/7 retained arrivals."""
from collections import Counter
from copy import deepcopy
from m45_contract import digest
from m11_wave_production import capacity, shape_setup
SOURCE_SIZES=(8,10,9,13,11)
KEEP=((0,1,2,5,7),(0,1,5,7,9),(0,1,3,6,8),(0,1,4,5,8,9,12))

def project(c,p):
    if c['id']!='G003' or p['id']!='G003':raise ValueError('not the G003 course')
    old=c['wave']['waves']; original=[w['spawns'] for w in old]
    if tuple(map(len,original))!=SOURCE_SIZES or p['native']['wave_spawns']!=original or p['wave']['waves']!=old:raise ValueError('G003 predecessor no longer matches')
    ws=deepcopy(old[:len(KEEP)]);ctx=shape_setup(c)
    counts_by_wave=list(map(len,KEEP))
    p['m9']['rhythm']=p['m9']['rhythm'][:len(ws)]
    for w,keep,src,rhythm in zip(ws,KEEP,old,p['m9']['rhythm']):
        w['spawns']=[src['spawns'][i] for i in keep];w['source_order']=[src['source_order'][i] for i in keep]
        if {r['enemy'] for r in src['spawns']}!={r['enemy'] for r in w['spawns']}:raise ValueError('lost enemy class')
        capacity(w,ctx);counts=Counter(str(r['lane']) for r in w['spawns'])
        if len(counts)!=2 or w['spawns'][-1]['at_tick']!=src['effective_tail_tick']:raise ValueError('lost entrance or source timing')
        rhythm.update(direct=len(keep),lane_direct=dict(counts),tail_tick=w['effective_tail_tick'])
    q=[w['spawns'] for w in ws]
    ev={'revision':'m16.double-corgi/2','original_effective_id':p['effective_id'],'source_counts':list(SOURCE_SIZES),'counts':counts_by_wave,'source_indices':list(map(list,KEEP)),'source_queue_sha256':digest(original),'queue_sha256':digest(q)}
    c['wave'].update(revision=ev['revision'],source_digest=digest(original),waves=ws,scope='G003 course only: four waves on two real lanes; original stats and times.')
    c['hashes']['wave']=digest(c['wave'])
    p['wave']['waves']=ws;p['native']['wave_spawns']=q;p['trial_v5']['wave_counts']=counts_by_wave;p['m16_tutorial']=ev
    p['m11']['waves']=dict(p['m11']['waves'],waves=len(ws),direct=sum(counts_by_wave),queue_sha256=ev['queue_sha256'],wave_sha256=c['hashes']['wave'],revision=ev['revision'],source_wave_sha256=p['m11']['waves']['wave_sha256'])
    p['source_candidate_digest']=p['trial_v5']['source_digest']=digest(c)
    del p['effective_id']
    p['effective_id']=digest(p)
    return ev
