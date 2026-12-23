"""Index each B2 test run, segregating AI-driven normal economy, real window clicks and artificial full deployments."""
import json
from pathlib import Path
from play_m3_batch2 import ROWS
from run_s5_runtime import ROOT
def read(p):return json.loads(p.read_text(encoding='utf-8-sig'))
def link(p,label):return '['+label+'](../../'+p.relative_to(ROOT).as_posix()+')'
def main():
    base=ROOT/'tmp/checks'; tables=[];wins=loss=waves=retries=0;passed=0;seen=set()
    for sample,(title,theme,wn) in ROWS.items():
        arrays={}
        for sc,prefix in [('B1','m32-'),('B2','m32b2-')]:
            for d in sorted(base.glob(prefix+sample+'-*')):
                for nm in ['m32_play','m32_battle']:
                    p=d/(nm+'.json')
                    if not p.is_file():continue
                    j=read(p)
                    if j.get('scenery',j.get('ready',{}).get('scenery'))!=sc:continue
                    if not j.get('complete'):continue
                    if nm=='m32_battle':key='model'
                    elif j.get('ready',{}).get('native') and j['ready'].get('terminal'):key='look'
                    elif j.get('ready',{}).get('native') and j['ready'].get('stress'):key='full'
                    else:continue
                    arrays[sc,key]=(p,j)
        pair=[];shape=[];clicks=[]
        for sc in ('B1','B2'):
            got=arrays.get((sc,'look'))
            if not got: pair.append('未测');shape.append('未测');continue
            p,j=got;r=j['ready'];bad=j['failures']
            pair.append(link(p,sc+' '+('失败' if bad else '通过'))+' '+link(p.parent/'01-scene.png','图'))
            shape.append(str(r['initial_free'])+'格/'+str(r['density_solid_cells'])+'占地')
            if sc=='B2':
                passed+=not bad
                for k in j['steps']:
                    if 'terminal_click' in k:
                        clicks.append(f"{k['terminal_click']} 顶距{k['gap']:.1f}px："+('可点击' if k['bounce'] else '未响应'))
        mode=arrays.get(('B2','model'));natural='未测'
        if mode:
            p,j=mode;res=j['natural']
            if any(x['phase']=='victory' for x in res):seen.add(sample)
            wins+=sum(x['phase']=='victory' for x in res);loss+=sum(x['phase']=='defeat' for x in res)
            waves+=sum(len(x['waves']) for x in res);retries+=sum(x.get('retry',{}).get('phase')=='prep' for x in res)
            natural=link(p,'；'.join(x['policy']+(' 胜' if x['phase']=='victory' else ' 败')+str(len(x['waves']))+'波' for x in res))
        stress=arrays.get(('B2','full')); dense='未测'
        if stress:
            q,j=stress
            dense=link(q,('通过' if not j['failures'] else '失败')+' / '+str(j['ready']['deployed'])+'人')+' '+link(q.parent/'03-artificial-full.png','图')
        tables.append('| '+' | '.join([sample+' '+title,shape[0]+' → '+shape[1],pair[0]+' / '+pair[1],'; '.join(clicks) or '未测',natural,dense])+' |')
    page=['# M3第二批 · B2景群与仓体原生验收索引','',
          '这里只索引本轮运行。可用指开场可直接落子的免费脚格。B1、B2比的是同一张图同一输入种子，不要求风、松鼠或降雪的起始帧完全相同。富粮只测容量/显示，不计真实胜利。','',
          '|图|开场免费/实体占格 B1 → B2|1280 原生画面与输入记录|B2目标点击|B2正常经济N，逐波及终局|B2人工满阵|','|---|---|---|---|---|---|',*tables,'',
          f'B2 原生仓顶目标取证 {passed}/12；正常经济 N {len(seen)}/12 张至少一套合法胜局。模型合计 {wins+loss} 局、{wins} 胜 {loss} 败、{waves} 个实战波；{retries} 个败局实际重试。并非人工验收或整条主线平衡结论。','']
    result=ROOT/'design/garden-guard/主线地图重构-M3第二批-B2景群与仓体实测索引.md'
    result.write_text('\n'.join(page),encoding='utf8');print(page[-2])
if __name__=='__main__':main()
