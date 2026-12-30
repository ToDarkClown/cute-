"""Build one offline, read-only M17 HTML from the four verified research extracts. No external packages."""
from pathlib import Path
import hashlib,json,subprocess,datetime,sys
from collections import Counter
BASE=Path(__file__).resolve().parent
M17=BASE.parent
DATA=M17/'data'
ROOT=M17.parents[2]
def read(path): return json.loads(path.read_text(encoding='utf-8-sig'))
def sig(path): return hashlib.sha256(path.read_bytes()).hexdigest()
def require(cond,hint):
    if not cond: raise ValueError(hint)
def assemble():
    names=['campaign','growth','modes','simulation']
    files={n:DATA/(n+'.json') for n in names}
    for n,p in files.items():
        if not p.is_file():raise FileNotFoundError(f'Missing verified input {p}. Nothing generated; no fabricated baseline.')
    d={n:read(p) for n,p in files.items()}
    campaign=d['campaign'];growth=d['growth'];modes=d['modes'];sim=d.pop('simulation')
    levels=campaign['levels']
    require(len(levels)==300 and sorted(int(x['level']) for x in levels)==list(range(1,301)),'300 signed distinct maps required.')
    require(len(set(x['id'] for x in growth['talents']))==len(growth['talents'])>0,'Duplicate or missing talent ids.')
    require(len(set(x['id'] for x in growth['shop']))==len(growth['shop'])>0,'Expected unique shop SKU ids.')
    require(len(modes['minigames'])==9,'Nine minigames required.')
    require(set(sim['plans'])=={'0','A','B','C'} and set(sim['personas'])==set('ABCDEFG'),'Incomplete scenarios.')
    idx=[(str(r['plan']),r['persona'],r['node'],r['q']) for r in sim['rows']]
    require(len(set(idx))==len(idx),'Duplicate simulation slices.')
    require(('0','B','h10','p50') in idx,'No baselined casual profile.')
    require(('0','A','g300','p50') in idx,'No main-path completion profile.')
    d['sim']=sim
    d['identity']=subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip()
    d['checksums']={p.name:sig(p) for p in files.values()}
    choices=DATA/'dashboard_decisions.json'
    if choices.exists():
        d['decisions']=read(choices);d['checksums'][choices.name]=sig(choices)
    else:
        d['decisions']=[
          {'title':'先看哪项收益真的到账','text':'先分清永久金币、临时粮食与仅展示的提示，再决定是调整收益还是只解释奖励。'},
          {'title':'用同一预算比较天赋和外观','text':'从混合与外观型玩家的购买节点比较挤出效应；不能以全收集标价代替第一次消费体验。'},
          {'title':'不要把收益最高当作唯一目标','text':'小游戏技能门槛、主动时长、后台陪伴和随机回收各不相同；不能把大奖或素材数量当作平均收益。'},
          {'title':'正式规则等待项目方确认','text':'最终有取舍的决定和优先级，以 M17-项目方待确认重大决策.md 与推荐实施总案为准。'}
        ]
    for filename, key, subdir in [('m18_shop_overlay.json','shopOverlay',DATA),('simulation-longterm.json','longterm',DATA),('card-collector.json','cardResearch',M17/'evidence')]:
        p=subdir/filename
        if p.exists():
            d[key]=read(p); d['checksums'][p.name]=sig(p)
    if 'shopOverlay' in d:
        add=d['shopOverlay']; require(add['base_growth_sha256']==sig(files['growth']),'M18 overlay uses a different base')
        extra=[r['id'] for r in add['items']]; require(len(extra)==len(set(extra)) and not set(extra).intersection({r['id'] for r in growth['shop']}),'Duplicate overlay ids')
    for n in ('campaign','growth','modes'):
        require(sim['meta']['identity'][n+'.json']==sig(files[n]),'Simulation stale: '+n)
    return d
def build():
    d=assemble(); packed=json.dumps(d,ensure_ascii=False,separators=(',',':'),allow_nan=False).replace('<',r'\u003c').replace('\u2028',r'\u2028').replace('\u2029',r'\u2029')
    t=(BASE/'page.html').read_text('utf-8');css=(BASE/'ledger.css').read_text('utf-8')
    js='\n'.join((BASE/f).read_text('utf-8') for f in ('ledger.js','pages.js','insights.js','lab.js'))
    for key,val in [('@@CSS@@',css),('@@JS@@',js),('@@DATA@@',packed)]:
        require(t.count(key)==1,'Invalid page template placeholder '+key);t=t.replace(key,val)
    dest=BASE/'index.html';dest.write_bytes(t.encode('utf-8'))
    print(f'{dest.name}: {dest.stat().st_size:,} bytes; {len(d["campaign"]["levels"])} maps; {len(d["sim"]["rows"])} simulation rows; sha256 {sig(dest)}')
if __name__=='__main__': build()
