"""Match planned challenge beats to real adjacent levels; never relabel the measured difficulty score."""
from statistics import median
def match(rows):
    by={int(r['id'][1:]):r for r in rows if 'C_ease' in r and r.get('trial_status','complete_two_profiles')=='complete_two_profiles'}
    allrow={int(r['id'][1:]):r for r in rows}
    used=set(); result={}
    for n,stage in allrow.items():
        if stage['role']not in ('peak','boss_peak'):continue
        fixed=stage['role']=='boss_peak'
        opt=[n]if fixed else [v for v in range(max(4,n-2),min(299,n+2)+1) if allrow[v]['role']!='boss_peak']
        if not any(i in by for i in opt):continue
        eligible=[]
        for k in opt:
            if k in used or k not in by or k+1 not in by or k-1 not in by or not by[k]['C_wins']:continue
            # No picking an easy-but-minutely-less-easy level to call a spike. Demand
            # a concrete tactical/HP margin change with a known recovery after it.
            cur=by[k]['C_ease'];following=by[k+1]['C_ease']
            prev=[by[i]['C_ease']for i in (k-2,k-1)if i in by]
            upcoming=[by[i]['C_ease']for i in (k+1,k+2)if i in by]
            if not upcoming or not prev:continue
            after=following-cur;relative=median(prev+upcoming)-cur
            if cur>stage['normal_target']+.6 or after<.35 or relative<.35:continue
            eligible.append((.65*relative+.35*after-.10*abs(n-k),k,round(after,2),round(relative,2)))
        if eligible:
            _,k,after,rel=max(eligible);used.add(k)
            result[n]=dict(planned=stage['id'],observed=allrow[k]['id'],recovery=by[k+1]['id'],change=after,vs_neighbors=rel,status='matched nearby natural beat')
        elif fixed and n==300 and n in by:
            result[n]=dict(planned=stage['id'],observed='',recovery='',status='final boss; no next level to recover into')
        else:
            complete=all(i in by for k in opt for i in (k-1,k,k+1) if 1<=i<=300)
            result[n]=dict(planned=stage['id'],observed='',recovery='',status='no verified local beat' if complete else 'partial around window')
    return result
