"""One-file QA view for actual ease curves; no telemetry, CDNs, network or invented missing scores."""
from pathlib import Path
from html import escape as esc
import argparse,csv,json,statistics
from audit_s7_campaign_ease import OUT
from report_s7_campaign_ease import mk
W,H=1280,436
L,R,T,B=44,1244,40,352
def x(n):return L+(R-L)*(n-1)/299
def y(v):return B-(B-T)*v/10
def pt(n,v):return f"{x(n):.1f},{y(v):.1f}"
def path(items):
    if not items:return ''
    return 'M'+' L'.join(pt(n,v)for n,v in items)
def label(n,v,txt):return f'<text x="{x(n):.1f}" y="{y(v):.1f}">{esc(str(txt))}</text>'
def main(mode):
    mk(mode)
    raw=list(csv.DictReader((OUT/f'curve-{mode}-levels.csv').open(encoding='utf-8-sig')))
    meta=json.loads((OUT/f'curve-{mode}-report.json').read_bytes())
    valid={int(r['id'][1:]):r for r in raw if r['trial_status']=='complete_two_profiles'}
    src=['<svg viewBox="0 0 1280 390" role="img" aria-label="G001–G300 主线难度曲线（向上越容易）">']
    pts=[(1,8.,9.),(60,8.,9.),(100,6.65,8.2),(150,6.,8.),(200,6.,8.),(240,5.,7.),(300,5.,7.)]
    src.append('<path d="'+path([(n,h)for n,l,h in pts]+[(n,l)for n,l,h in reversed(pts)])+' Z" fill="#d2e9cc" opacity=".72"/>')
    for v in (0,2,4,5,6,8,10):
        src.append(f'<path d="M {L} {y(v):.2f}H {R}" stroke="#d2ddd7" stroke-width=".75"/>')
        src.append(f'<text x="{L-12}" y="{y(v)+4:.2f}" text-anchor="end">{v}</text>')
    for n in (1,25,50,75,100,125,150,175,200,225,250,275,300):src.append(f'<text x="{x(n):.1f}" y="{B+22}" text-anchor="middle">{n:03}</text>')
    src.append(f'<path d="{path([(int(r["id"][1:]),float(r["normal_target"])) for r in raw])}" fill="none" stroke="#78aa78" stroke-width="1.1"/>')
    for n,r in valid.items():
        a=float(r['A_ease']);c=float(r['C_ease'])
        info=f"{r['id']} · {r['mode']}, {r['role']} | 正常 {c}/10({r['C_wins']}/2 胜)，零养成 {a}/10({r['A_wins']}/2 胜)，目标 {r['normal_target']}。{r['note']}"
        src.append(f'<g><title>{esc(info)}</title><circle cx="{x(n):.2f}" cy="{y(a):.2f}" r="2.2" fill="#b65b38" opacity=".66"/><circle cx="{x(n):.2f}" cy="{y(c):.2f}" r="2.5" fill="#297d77"/></g>')
    # Smoothing only over windows with at least 7/9 actual consecutive samples; never bridge unknown spans.
    for prof,col in (('A','#b97758'),('C','#197673')):
        series=[]
        for n in range(1,301):
            d=[float(valid[v][prof+'_ease'])for v in range(max(1,n-4),min(301,n+5))if v in valid]
            if n in valid and len(d)>=7:series.append((n,statistics.median(d)))
            elif series:
                src.append(f'<path d="{path(series)}" stroke="{col}" fill="none" stroke-width="2"/>');series=[]
        if series:src.append(f'<path d="{path(series)}" stroke="{col}" fill="none" stroke-width="2"/>')
    src.append('</svg>')
    comp='全量观察完毕' if meta['levels_safely_classified']==300 else '阶段快照（未测关不连线）'
    group=''.join(f"<tr><td>{esc(g['range'])}</td><td>{g['count']}/{g['total']}</td><td>{g['median'] if g['median'] is not None else '—'}</td><td>{g['match']}/{g['count']}</td><td>{g['zero_blocks']}/{g['count']}</td></tr>"for g in meta['score_band_windows'])
    body=''.join(f"<tr><td>{esc(r['id'])}</td><td>{esc(r['role'])}</td><td>{esc(r['normal_target'])}</td><td>{esc(r.get('C_scores','') or '—')}</td><td>{esc(r.get('A_scores','') or '—')}</td><td>{esc(r['note'])}</td></tr>"for r in raw)
    html='''<!doctype html><html lang="zh"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>守住萝卜田 · 主线难度实测</title><style>
    *{box-sizing:border-box}body{background:#faf8f1;color:#2b3831;font:16px/1.56 system-ui,"Microsoft YaHei",sans-serif;margin:2.6rem auto;padding:0 1.4rem;max-width:1360px}
    h1{font-size:clamp(24px,3.8vw,42px);margin:0}h2{font-size:22px;margin:32px 0 6px}.tag,small{color:#596a60}.chart{background:#fffdf6;border:1px solid #d8d6bf;border-radius:12px;padding:8px}svg{display:block;width:100%;min-width:760px}.scroll{overflow-x:auto}svg text{font:13px system-ui;fill:#50625c}
    table{border-collapse:collapse;background:#fffdf6;width:100%}th,td{text-align:left;padding:7px 10px;border-bottom:1px solid #ddded5}th{white-space:nowrap;color:#497365}thead{background:#eff3e8}.small{font-size:13px}.t{color:#197673}.a{color:#a45531}details{margin:24px 0}
    </style><body>'''
    html+=f'<header><small>守住萝卜田 / 开发回归 · {comp}</small><h1>是越来越难，还是只看起来更难？</h1><p>正式关卡 <b>{meta["levels_safely_classified"]}/300</b> 已得到可判定的两种养成、两种布阵对照。数值越高越容易；5 分表示胜了但余量小，0 表示已测方案都败。不是玩家胜率。</p></header>'
    html+='<div class="chart scroll">'+''.join(src)+'</div><small><b class="t">● 正常养成 C</b>　<b class="a">● 零养成 A</b>　绿底为正常目标区间，绿细线为预先制定的逐关目标。粗线是已测相邻关的滚动中位数；指向点查看关卡。</small>'
    html+=f'<h2>分段是否过线</h2><div class="scroll"><table><thead><tr><th>关卡</th><th>已测/总数</th><th>正常养成中位</th><th>落在目标带</th><th>零养成两阵全败</th></tr></thead><tbody>{group}</tbody></table></div>'
    html+='<p>正常养成样本合法花费本阶段以前主线可得金币的最多52%，不是全玩家统计。逐关独立新档只用于测这关；零养成即使能在某张后期图获胜，也不说明能连续抵达。仓、车、双筐均以最弱目标计；前哨奖金不能当主线失败。</p>'
    html+=f'<details><summary>展开 300 关源数据摘要（两数为两套战术分数）</summary><div class="scroll"><table class="small"><thead><tr><th>关卡</th><th>节奏角色</th><th>目标</th><th>正常两阵</th><th>零养成两阵</th><th>注意</th></tr></thead><tbody>{body}</tbody></table></div></details></body></html>'
    (OUT/f'curve-{mode}-visual.html').write_text(html,encoding='utf8')
if __name__=='__main__':
    ap=argparse.ArgumentParser();ap.add_argument('--mode',choices=('baseline','combined'),default='baseline');main(ap.parse_args().mode)
