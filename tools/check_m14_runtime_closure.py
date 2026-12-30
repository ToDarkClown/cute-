"""Audit literals and classify the M13 source-witness and dynamic review rows.
This is a static inventory, not an execution trace or a licensing approval.
"""
from pathlib import Path
import argparse,re,json,csv,hashlib,collections
R=Path(__file__).resolve().parents[1];G=R/"game";D=R/"design/garden-guard"
OLD=D/"m13-review";NEW=D/"m14/evidence/runtime"
def run(out=NEW,formal=False):
    out.mkdir(exist_ok=True,parents=True)
    entry='scenes/garden_guard/m14_candidate.tscn'
    if formal:
        settings=(G/'project.godot').read_text('utf8')
        [actual]=re.findall(r'(?m)^run/main_scene="res://([^"]+)"$',settings)
        if actual!='scenes/garden_guard/campaign.tscn':
            raise ValueError('unexpected formal main_scene: '+actual)
        entry=actual
    stack=[entry];seen=set();forbidden=[];missing=[]
    while stack:
        f=stack.pop()
        if f in seen:continue
        seen.add(f)
        file=G/f
        if not file.exists():missing.append(f);continue
        for i,raw in enumerate(file.read_text(encoding='utf-8').splitlines(),1):
            line=raw.split('#',1)[0]
            for s in ['res://tests/','res://tools/','res://design/','res://scripts/garden_guard/m13/','globalize_path("res://..','globalize_path("res://tools','globalize_path("res://design','FileAccess.get_sha256("res://scripts/']:
                if s in line:forbidden.append([f,i,s])
            for child in re.findall(r"""['"]res://([^"']+\.(?:gd|tscn|gdshader))['"]""",line):
                if not (G/child).exists():missing.append(f+' -> '+child)
                else:stack.append(child)
    with (OLD/"M13-runtime.csv").open(encoding='utf-8-sig') as fp:records=list(csv.reader(fp))[1:]
    outrows=[]
    registered=json.loads((G/"data/m14/index.json").read_bytes())["runtime"]
    for p,reachable,sig in records:
        rel=p.removeprefix('tests/');path='data/m14/runtime/'+rel;src='scripts/garden_guard/m14/generated/core/'+rel
        if rel in registered:status="内置批准素材或业务数据（当前资源登记路径）";dest=registered[rel]["path"].removeprefix("res://")
        elif (G/path).is_file():status='内置批准素材或业务数据';dest=path
        elif (G/src).is_file():status='离线复产GDScript';dest=src
        elif rel.startswith(('m12_forms/','m8_forms/')) and re.search(r'/(?:bigmouth_(?:cover|bump)|fog_(?:corridor|runner)|mushroom_(?:mat|burst))_[12]_',rel):status='已确认V2本体替换，禁止打包旧版本/回退';dest='data/m14/runtime/m12_forms_v2/manifest.json'
        elif rel.startswith(('m8_forms/bell_duet_','m8_forms/bell_watch_')):status='铃铛四形使用仍然获批的M12版本而非旧M8';dest='data/m14/runtime/m12_forms/manifest.json'
        elif rel=='m45_batch3_briefs.json':status='历史Q组注册；M14只读取300个G关注册';dest='data/m14/index.json'
        elif rel.startswith('m45_reference/'):status='历史Q波表对照；M14使用新打包关卡波表';dest='data/m14/levels/'
        elif rel=='m67_session.gd':status='离线复产战役模型';dest='scripts/garden_guard/m14/generated/session.gd'
        elif rel=='s5_map_editor.gd':status='开发工具；候选不装载';dest=''
        elif rel.startswith(('m9_waves/','m11_waves/','m67_frozen/')):status='关卡/波表已离线定型';dest='data/m14/levels/'
        elif reachable=='否':status='历史签名见证；非随包运行依赖';dest=''
        else:status='非随包路径；见专项分类/源枝';dest=''
        outrows.append([p,reachable,sig,status,dest])
    with (out/'runtime-witness.csv').open('w',encoding='utf-8-sig',newline='') as f:csv.writer(f).writerows([['M13来源','旧字面可达','旧签名','M14去向（非许可）','实物/新入口']]+outrows)
    with (OLD/"M13-dynamic.csv").open(encoding='utf-8-sig') as f:rows=list(csv.reader(f))[1:]
    ds=[]
    for group,path,lineno,call in rows:
        orig=path
        if path.startswith('scripts/garden_guard/m13/generated/'):path=path.replace('/m13/','/m14/')
        elif path=='scripts/garden_guard/m13/player.gd':path='scripts/garden_guard/m14/player.gd'
        elif path.startswith('tests/'):path='scripts/garden_guard/m14/generated/core/'+path[6:]
        elif path in ('scripts/garden_guard/s4_app_base.gd','scripts/garden_guard/s5_app.gd'):
            path='scripts/garden_guard/m14/generated/core/'+('candidate_base.gd' if path.endswith('s5_app.gd') else 'candidate_canvas.gd')
        present=(G/path).exists();txt=(G/path).read_text(encoding='utf8') if present else ''
        status='同库同调用；需入口实测' if call.strip() in txt else '源调用已改变；按新代码/数据服务处理'
        if '同名方法' in group:status='不是文件IO；普通方法'
        elif '开发工具' in group:status='不从玩家入口装配开发工具；测试宿主独立'
        elif '存档' in group:status='新战役入口只绑定 M14 SaveStore；旧存档与迁移不装配'
        elif '隔离启动' in group:status='包内Catalog + 新槽，无外部启动数据'
        elif '哈希' in group:status='历史源哈希不在运行期重算；Catalog/Stamps验证实际文件'
        ds.append([group,orig,lineno,call,path if present else '',path in seen,status])
    with (out/'dynamic-register.csv').open('w',encoding='utf-8-sig',newline='') as f:csv.writer(f).writerows([['M13分类','原文件','行','原调用','新路径','新字面闭包','迁移处置（非行为证据）']]+ds)
    summary=dict(schema=('gg.formal.literal-audit/1' if formal else 'gg.m14.literal-audit/1'),entry=entry,count=len(seen),forbidden=forbidden,missing=missing,old_source_witness=len(outrows),dynamic_reviewed=len(ds),dynamic_classes=dict(collections.Counter(x[0] for x in ds)),excluded_or_unresolved=[r[0] for r in outrows if r[3].startswith('非随包路径')],files={s:hashlib.sha256((G/s).read_bytes()).hexdigest() for s in sorted(seen) if (G/s).exists()})
    (out/'closure.json').write_text(json.dumps(summary,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    print({k:v for k,v in summary.items() if k not in ('files','dynamic_classes','excluded_or_unresolved')});print('residual:',summary['excluded_or_unresolved'])
    return int(bool(forbidden or missing))
if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--formal',action='store_true',help='start from current normal game scene; writes only M15 receipts')
    parser.add_argument('--m16',action='store_true',help='M16 formal current source receipts');parser.add_argument('--m16r',action='store_true');args=parser.parse_args()
    if sum((args.m16,args.formal,args.m16r))>1:parser.error('Choose one receipt revision')
    raise SystemExit(run(D/'m16/revision/evidence/runtime' if args.m16r else D/'m16/evidence/runtime' if args.m16 else D/'m15/evidence/runtime' if args.formal else NEW,formal=args.formal or args.m16 or args.m16r))
