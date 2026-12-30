"""M4/M5 read-only art catalogue and local authoring service (stdlib only)."""
from __future__ import annotations
import argparse, gzip, hashlib, json, mimetypes, re, secrets, threading, time, webbrowser
from collections import OrderedDict
from concurrent.futures import ThreadPoolExecutor
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit, unquote, parse_qs
ROOT=Path(__file__).resolve().parents[1]; GAME=ROOT/'game'
UI=ROOT/'tools/m45_review_ui'; FROZEN=GAME/'tests/m45_frozen'; DERIVED=GAME/'tests/m45_derived'
SAVES=ROOT/'tmp/checks/m45-reviewed'
from m45_contract import BRIEFS, frozen_index
from m45_trial_v4 import project_trial_v4, view_as_candidate_v4
from m45_receipts_v4 import receipts_for_candidate
from m45_live_v5 import prepare_v5, view_v5
from m45_reward_v5 import sample as reward_sample
from functools import lru_cache

@lru_cache(maxsize=1)
def _v5_qa_index(path,stamp):
    return data(path)

def crop_fraction_v5(candidate):
    # Same append-only recipe and old-count/new-count expression as r2_crop_fraction.
    from fractions import Fraction
    source=(GAME/"tests/t10_wave_overlay.gd").read_text("utf-8-sig")
    plan=json.loads(source.split("const PLAN := ",1)[1].split("const IDS",1)[0])
    steps=plan.get(candidate["brief"]["source"],[])
    before=Fraction(max(1,max((int(p[0]) for p in steps),default=1)),max(1,len(steps)-1)) if steps else Fraction(1)
    after=(before+1)/2 if before<1 else before
    return {"first":[1,1],"v4":[before.numerator,before.denominator],"v5":[after.numerator,after.denominator],"rule":"main_crop_only_bonus_full"}


def v5_receipts(c,p,exp_id=None,v4_ids=(),old_exp_ids=()):
    loc=ROOT/"tmp/checks/m45-v5-qa-index.json"
    if not loc.is_file():return {"status":"unverified"}
    snapshot=_v5_qa_index(loc,loc.stat().st_mtime_ns)
    row=snapshot.get("maps",{}).get(c["id"],{})
    # Comparison runs must not contribute to the primary normal-grain totals.
    # Require both the frozen candidate identity and the relevant effective rule hash.
    parallel={k:v for k,v in snapshot.get("versions",{}).get(c["id"],{}).items()
              if v.get("candidate_id")==c["candidate_id"] and v.get("effective_id") in {p["effective_id"],exp_id}
              and v.get("variant")!="orig"}
    archived={k:v for k,v in snapshot.get("versions",{}).get(c["id"],{}).items() if v.get("candidate_id")==c["candidate_id"] and v.get("effective_id") in old_exp_ids and v.get("variant")=="exp"}
    history={k:v for k,v in snapshot.get("historical",{}).get(c["id"],{}).items()
             if v.get("candidate_id")==c["candidate_id"] and v.get("effective_id") in v4_ids}
    if row.get("effective_id")!=p["effective_id"] or row.get("candidate_id")!=c["candidate_id"]:
        return {"status":"missing_or_stale","expected":p["effective_id"]}
    return {**row,"status":"matched","source":str(loc.relative_to(ROOT)),"comparisons":parallel,"historical":history,"superseded_experiments":archived}

from m45_waves_v4 import BLUEPRINTS as EXP_BLUEPRINTS
QIDS=tuple(BRIEFS); REGIONS=('spring','summer','autumn','forest','snow','ancient')
SAFE=re.compile(r'[A-Za-z0-9_-]{1,75}\Z')
def pack(x): return json.dumps(x,ensure_ascii=False,sort_keys=True,separators=(',',':')).encode('utf-8')
def digest(x): return hashlib.sha256(pack(x)).hexdigest()
def safe(x):
    if not isinstance(x,str) or not SAFE.fullmatch(x): raise ValueError('未知或不合法的候选标识')
    return x
def data(p): return json.loads(p.read_text(encoding='utf-8-sig'))
def save_fixed(p,blob):
    p.parent.mkdir(parents=True,exist_ok=True)
    if p.exists():
        if p.read_bytes()!=blob: raise ValueError('已有不同内容的快照；已保留原文件')
        return
    with p.open('xb') as f: f.write(blob)
def image_file(ref):
    if not isinstance(ref,str) or not ref.startswith('res://') or '\\' in ref or '..' in ref.split('/'):return None
    path=(GAME/ref[6:]).resolve()
    if path.suffix.lower() not in ('.png','.webp','.jpg','.jpeg'):return None
    if not any(path.is_relative_to((GAME/p).resolve()) for p in ('assets','tests/m3c_art','tests/m32_home_art')):return None
    return path if path.is_file() else None
class Studio:
    """History contains immutable roots/edits. Only server-generated or saved snapshots are accepted."""
    def __init__(self):
        self.entries=OrderedDict();self.jobs=OrderedDict();self.logs={};self.lock=threading.RLock()
        self.worker=ThreadPoolExecutor(max_workers=1,thread_name_prefix='m45-author')
    def add(self,c,why,parent='',revision=0):
        key=digest(c)[:32];self.entries.setdefault(key,c)
        self.logs.setdefault(key,{'key':key,'why':why,'parent':parent,'revision':revision,'label':c.get('id',c.get('qid',''))})
        return key
    def keys(self):
        b={}; f=FROZEN/'index.json'
        if f.is_file():
            j=frozen_index(FROZEN)
            for q,info in j.get('briefs',{}).items():
                if q in BRIEFS: b[q]=info
        return b
    def openset(self,q,view="effective"):
        if q not in BRIEFS: raise ValueError('未知需求：'+str(q))
        if not (FROZEN/'index.json').is_file():raise ValueError('尚没有冻结目录，请先使用“生成并筛选候选”。')
        i=frozen_index(FROZEN);info=i.get('briefs',{}).get(q)
        if not info:raise ValueError(q+' 尚无已定稿的三优；可以先生成，不使用其他需求代替。')
        top=[]
        for label in info['top']:
            name=i['files'][label]
            if not isinstance(name,str) or Path(name).name!=name or not re.fullmatch(r'[A-Za-z0-9_-]+\.json',name):raise ValueError('注册表的冻结文件名不合法')
            top.append(data(FROZEN/name))
        report={'brief':top[0]['brief'] if top else {},'recommended':info.get('recommended'),'rejections':[],'statistics':{}}
        if top:
            b=top[0]['brief']
            if b['region'] in REGIONS and type(b['seed'])==int:
                log=ROOT/'tmp/checks/m45-production'/q/(b['region']+'-'+str(b['seed']))/'selection.json'
                if log.is_file():
                    rec=data(log)
                    if rec.get('versions',{}).get('build')==top[0].get('versions',{}).get('build') and rec.get('brief',{}).get('seed')==b['seed']:
                        report.update({k:rec[k] for k in ('rejections','statistics','versions') if k in rec})
        return self.retain({**report,'top':top,'frozen':True},view)
    def effective(self,c,original=False,legacy_labels=False,profile=None,legacy_boss=False,legacy_escort=False,wave_variant='orig'):
        if profile=="trial_v5":
            if original or legacy_boss or legacy_escort:raise ValueError("For legacy comparisons use an explicit historic profile")
            return prepare_v5(c,wave_variant=wave_variant,legacy_labels=legacy_labels)[1]
        if profile is not None or wave_variant!='orig' or legacy_boss or legacy_escort:
            prof=profile or ('original' if original else 'trial_v4')
            return project_trial_v4(c,profile=prof,legacy_boss=legacy_boss,legacy_escort=legacy_escort,wave_variant=wave_variant,legacy_labels=legacy_labels)
        from m45_target_words import project_candidate
        return project_candidate(c,original_range=original,legacy_labels=legacy_labels)
    def presented(self,c,key,view='effective'):
        if view not in ('raw','effective','trial_v4','trial_v5'):raise ValueError('Unknown candidate view')
        from m45_target_words import view_as_candidate
        e=self.effective(c)
        tv4=project_trial_v4(c,profile='trial_v4')
        rec=receipts_for_candidate(c,tv4)
        exp_meta=None
        if c.get('id') in EXP_BLUEPRINTS:
            tv4_exp=project_trial_v4(c,profile='trial_v4',wave_variant='exp')
            exp_meta={'theme':tv4_exp['trial_v4']['wave_variant']['theme'],'intent':tv4_exp['trial_v4']['wave_variant']['intent'],'waves':tv4_exp['wave']['waves']}
        live={}
        if view=='trial_v5':
            playable,v5=prepare_v5(c)
            shown=view_v5(playable,v5)
            vault_source=data(FROZEN/'Q18-A.json') if c['id'].upper()=='Q18-A-LONG' else c
            live={'trial_v5':v5,'v5_awards':reward_sample(vault_source,playable),'v5_crop':crop_fraction_v5(playable)}
            if c.get('id') in EXP_BLUEPRINTS:
                _,p_exp=prepare_v5(c,wave_variant='exp')
                exp_meta={'theme':p_exp['trial_v4']['wave_variant']['theme'],'intent':p_exp['trial_v4']['wave_variant']['intent'],'waves':p_exp['wave']['waves'],'effective_id':p_exp['effective_id'],'burn_stagger':p_exp['trial_v5'].get('burn_stagger',[]),'wave_experiment':p_exp['trial_v5'].get('wave_experiment')}
            live['receipts_v5']=v5_receipts(playable,v5,exp_meta.get('effective_id') if exp_meta else None,
                (tv4['effective_id'],tv4_exp['effective_id']) if c.get('id') in EXP_BLUEPRINTS else (tv4['effective_id'],),
                tuple(v for k,v in ((exp_meta or {}).get('wave_experiment') or {}).items() if k in ('first_experiment_id','previous_effective_id')))
        elif view=='trial_v4':
            shown=view_as_candidate_v4(c,tv4)
        elif view=='effective':
            shown=view_as_candidate(c,e)
        else:
            shown=c
        return {**live,'key':key,'data':shown,'raw':c,'effective':e,'trial_v4':tv4,'trial_v4_data':view_as_candidate_v4(c,tv4),
                'receipts':rec,'exp_waves':exp_meta,'view':view,'source_candidate_id':c['candidate_id']}
    def derived_items(self):
        out=[]
        if DERIVED.is_dir():
            for p in sorted(DERIVED.glob('*.json')):
                c=data(p);k=self.add(c,'Trial v4 派生对照图')
                out.append(self.presented(c,k,'trial_v4'))
        return out
    def retain(self,run,view="effective"):
        res=dict(run)
        res['top']=[self.presented(c,self.add(c,'自动生成' if not run.get('frozen') else '项目冻结推荐'),view) for c in run['top']]
        return res
    def generate(self,arg):
        q=arg.get('qid');region=arg.get('region') or None
        if q not in BRIEFS or (region and region not in REGIONS):raise ValueError('未知的地图需求或地区')
        seed=arg.get('seed')
        if isinstance(seed,bool) or seed is not None and (not isinstance(seed,int) or not (0<=seed<=4294967295)):raise ValueError('固定种子须为 0–4294967295 的整数')
        from m45_generate import generate_set
        view=arg.get('view','effective')
        if view!='trial_v5' or BRIEFS[q]['goal_kind'] not in ('boss','escort'):
            return self.retain(generate_set(q,seed,region=region),view)
        # Pre-filter the existing bounded production pool BEFORE tactical winners are ranked.
        # Never regenerate an easier seed or re-label an invalid route as a playable result.
        from m45_maps_v5 import evaluate_map,goal_metrics
        rejected=[]
        def screen(pool,brief):
            kept=[]
            for item in pool:
                try:goal_metrics(item,evaluate_map(item)['seals'])
                except ValueError as exc:
                    rejected.append({'stage':'V5 special','code':str(exc).split()[0],
                                     'reason':str(exc),'route_id':item['route']['fingerprint'],'candidate_id':item['candidate_id']})
                else:kept.append(item)
            pool[:]=kept
        result=generate_set(q,seed,region=region,pool_sink=screen)
        result['rejections'].extend(rejected);result['statistics']['v5_special_rejected']=len(rejected)
        return self.retain(result,view)
    def newjob(self,fn,arg):
        with self.lock:
            if any(not f.done() for f in self.jobs.values()):raise ValueError('上一项生成尚未完成，请等待结果')
            if len(self.jobs)>=12: self.jobs.popitem(last=False)
            jid=secrets.token_hex(7);self.jobs[jid]=self.worker.submit(fn,arg);return {'job':jid}
    def poll(self,key):
        f=self.jobs.get(key)
        if not f:raise ValueError('任务不存在，请重新生成')
        if not f.done():return {'status':'running'}
        try:return {'status':'done','result':f.result()}
        except Exception as err:return {'status':'failed','message':str(err)}
    def edit(self,arg):
        import copy
        from m45_generate import revise
        k=safe(arg.get('key')); c=self.entries[k]; layer=arg.get('layer')
        if layer not in ('scene','treasure','seal','atmosphere'):raise ValueError('没有该图层')
        groups=arg.get('locks',[])
        if not isinstance(groups,list) or len(groups)>80:raise ValueError('景群锁枚举无效')
        known={str(g['id']):g['id'] for g in c['scene']['groups']}
        if any(str(g) not in known for g in groups):raise ValueError('此景群不属于当前版本；锁定未移动')
        if layer=='scene' and known and set(map(str,groups))==set(known):raise ValueError('所有景群都已锁定；请至少释放一个景群。原图保持不变。')
        iteration=arg.get('iteration',1)
        if type(iteration)!=int or not 1<=iteration<=999999:raise ValueError('重抽轮次无效')
        old_digest=digest(c)
        d=revise(copy.deepcopy(c),layer,iteration,locked_groups=[known[str(g)] for g in groups])
        if digest(c)!=old_digest:raise RuntimeError('源候选被意外改变')
        if c['route']!=d['route'] or c['wave']!=d['wave']:raise ValueError('新布局将改变道路或怪潮；已拒绝，此次没有替换')
        if c['goal'].get('special')!=d['goal'].get('special'):raise ValueError('局部修改将改变特殊目标或事件；已拒绝')
        for field in ('boxes','seals'):
            if (field=='boxes' and layer!='treasure' or field=='seals' and layer!='seal') and c['goal'].get(field)!=d['goal'].get(field):raise ValueError('其他未选寻宝/封格图层将漂移，已拒绝')
        def group_rows(x,g):
            return [[row for row in x.get(t,[]) if len(row)>4 and str(row[4])==str(g)] for t in ('props','low')]
        if layer=='scene' and any(group_rows(c['scene'],g)!=group_rows(d['scene'],g) for g in groups):raise ValueError('被锁景群的资源或位置变动，修改未采用')
        if layer in ('treasure','seal') and any(c['scene'].get(s)!=d['scene'].get(s) for s in ('objects','props','low','accents','edges')):raise ValueError('抽箱/封格影响了未选景群，修改未采用')
        labels={'scene':'锁路重排景群','treasure':'仅重抽宝箱','seal':'仅重抽封格','atmosphere':'仅重抽氛围'}
        x=self.add(d,labels[layer]+' · '+str(iteration),k,iteration)
        return {**self.presented(d,x,arg.get('view','effective')),'history':self.trail(x)}
    def trail(self,k):
        out=[]; seen=set()
        while k and k in self.logs and k not in seen:
            seen.add(k);out.append(self.logs[k]);k=out[-1]['parent']
        return out[::-1]
    def save(self,k):
        k=safe(k);c=self.entries[k];qid=safe(c['qid'])
        slug=qid+'-'+k[:16]; p=SAVES/(slug+'.json')
        save_fixed(p,pack(c))
        chain=self.trail(k)
        for row in chain:
            if row['key'] in self.entries:
                save_fixed(SAVES/'history'/(row['key']+'.json'),pack(self.entries[row['key']]))
        save_fixed(SAVES/'history'/(slug+'.lineage.json'),pack(chain))
        exploratory=bool(c.get('exploratory') or c.get('brief',{}).get('exploratory') or c['brief'].get('region')!=BRIEFS.get(qid,{}).get('region'))
        return {'slug':slug,'path':p.relative_to(ROOT).as_posix(),'hash':digest(c),'history':len(chain),'play':None if exploratory else 'python -B -X utf8 tools/play_m45.py --legacy-test --candidate-file tmp\\checks\\m45-reviewed\\'+slug+'.json'}
    def restore(self,slug,view='effective'):
        p=SAVES/(safe(slug)+'.json');c=data(p)
        from m45_contract import verify
        if c.get('qid') not in BRIEFS:raise ValueError('保存快照所属需求已不存在')
        verify(c)
        k=self.add(c,'恢复保存的快照')
        if slug!=c['qid']+'-'+k[:16]:raise ValueError('磁盘候选内容与文件指纹不符')
        side=SAVES/'history'/(slug+'.lineage.json')
        if side.is_file():
            for row in data(side):
                rk=safe(row['key']);rc=data(SAVES/'history'/(rk+'.json'))
                if digest(rc)[:32]!=rk:raise ValueError('磁盘历史指纹不符，请保留现场')
                self.entries[rk]=rc;self.logs[rk]=dict(row)
        return {**self.presented(c,k,view),'history':self.trail(k)}

class Handler(BaseHTTPRequestHandler):
    server_version='M45-local/1'
    def reply(self,code,payload,typ='application/json; charset=utf-8',cache=False):
        b=pack(payload) if isinstance(payload,(dict,list)) else payload
        self.send_response(code);self.send_header('Content-Type',typ)
        self.send_header('Cache-Control','private, max-age=86400' if cache else 'no-store')
        self.send_header('X-Content-Type-Options','nosniff');self.send_header('Referrer-Policy','no-referrer')
        self.send_header('Content-Security-Policy',"default-src 'self'; img-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; connect-src 'self'; object-src 'none'; frame-ancestors 'none'")
        if 'gzip' in self.headers.get('Accept-Encoding','') and len(b)>8000 and not typ.startswith('image/'):
            b=gzip.compress(b,compresslevel=2,mtime=0);self.send_header('Content-Encoding','gzip')
        self.send_header('Content-Length',str(len(b)));self.end_headers()
        try:self.wfile.write(b)
        except (ConnectionResetError,BrokenPipeError,ConnectionAbortedError):pass
    def checked(self):
        expected='127.0.0.1:'+str(self.server.server_port)
        if self.headers.get('Host')!=expected:raise ValueError('仅可使用打印出的 127.0.0.1 本机地址')
        return 'http://'+expected
    def do_GET(self):
        try:
            self.checked(); u=urlsplit(self.path);path=unquote(u.path)
            if path in ('/','/review.js','/review.css'):
                f=UI/('index.html' if path=='/' else path[1:]);return self.reply(200,f.read_bytes(),mimetypes.guess_type(f.name)[0]+'; charset=utf-8')
            if path=='/api/session':return self.reply(200,{'token':self.server.token,'frozen':self.server.studio.keys(),'derived':[{'id':x['raw']['id'],'qid':x['raw']['qid'],'key':x['key'],'title':x['raw']['brief'].get('title','')} for x in self.server.studio.derived_items()],'art':self.server.art,'saves':self.list_saves()})
            if path=='/api/m67/list':return self.reply(200,self.server.m67.manifest())
            if path=='/api/m67/thumb':
                query=parse_qs(u.query);g=query.get('g',[''])[0];rev=query.get('revision',[None])[0]
                return self.reply(200,{'data':self.server.m67.raw(g,rev)})
            if path=='/api/derived':return self.reply(200,{'items':self.server.studio.derived_items()})
            if path.startswith('/api/palette/'):
                region=path.split('/')[-1]
                if region not in REGIONS:raise ValueError('未知美术地区')
                cat=self.server.catalog['regions'][region];rows=[]
                for key,kind in [('path','地表'),('road','道路'),('edge','路缘')]:
                    rows.append({'name':kind,'path':cat['background'][key],'type':'地面'})
                for alias,item in sorted(cat['art'].items()):
                    rows.append({'name':alias,'path':item['path'],'type':{'main':'主景','small':'小景','tree':'树林','low':'底饰'}.get(item.get('b2_role'),'陪景')})
                for aid,title in [('01_treasure/'+region+'/treasure_'+k+'_'+region+'_intact',t) for k,t in [('box','金币箱'),('hay','藏金草堆'),('vault','宝库')]]+[
                        ('03_locked_cell/'+region+'/locked_cell_'+region+'_body','花粮封格'),
                        ('02_spawn/edge/'+region+'/spawn_edge_'+region+'_west','边界出生口'),
                        ('02_spawn/interior/spawn_interior_'+region,'内部出生口')]:
                    if aid in self.server.art['items']:rows.append({'name':title,'path':'res://tests/m3c_art/'+aid+'.png','type':'功能物件'})
                for id,home in self.server.catalog['homes'].items():
                    if home['region']==region:rows.append({'name':self.server.art['skin_names'].get(id,id),'path':home['views']['west']['path'],'type':'仓库'})
                return self.reply(200,{'region':region,'assets':rows})
            if path=='/api/saves':return self.reply(200,{'saves':self.list_saves()})
            if path.startswith('/api/job/'):return self.reply(200,self.server.studio.poll(safe(path.split('/')[-1])))
            if path.startswith('/api/item/'):
                st=self.server.studio;k=safe(path.split('/')[-1]);return self.reply(200,{**st.presented(st.entries[k],k,parse_qs(u.query).get('view',['effective'])[0]),'history':st.trail(k)})
            if path=='/api/image':
                f=image_file(parse_qs(u.query).get('p',[''])[0])
                if not f:return self.reply(404,{'message':'没有登记的图像路径'})
                return self.reply(200,f.read_bytes(),mimetypes.guess_type(f.name)[0],True)
            return self.reply(404,{'message':'不存在该资源'})
        except (ValueError,KeyError,OSError) as e:return self.reply(400,{'message':str(e)})
    def list_saves(self):
        if not SAVES.is_dir():return []
        return [f.stem for f in sorted(SAVES.glob('Q*-*.json'),key=lambda p:p.stat().st_mtime,reverse=True) if re.fullmatch(r'Q[0-9]{2,}-[0-9a-f]{16}',f.stem) and f.stem.split('-',1)[0] in BRIEFS]
    def do_POST(self):
        try:
            origin=self.checked()
            if self.headers.get('Origin') not in (None,origin) or not secrets.compare_digest(self.headers.get('X-Review-Token',''),self.server.token):return self.reply(403,{'message':'请求来源失效；请刷新本机页面'})
            n=int(self.headers.get('Content-Length',0))
            if n>12000:return self.reply(413,{'message':'输入过长'})
            if n<1 or self.headers.get_content_type()!='application/json':raise ValueError('需要 JSON 输入')
            d=json.loads(self.rfile.read(n));st=self.server.studio
            if not isinstance(d,dict):raise ValueError('请求格式有误')
            p=urlsplit(self.path).path
            if p=='/api/m9/item':out=__import__('m9_review').item(d.get('level'),d.get('profile','C'),d.get('early_dual',False))
            elif p=='/api/m67/item':out=self.server.m67.item(d.get('level'),d.get('profile','C'),d.get('revision'))
            elif p=='/api/m67/note':out=self.server.m67.note(d.get('level'),d.get('revision'),d.get('verdict'),d.get('comment',''),d.get('profile','C'),d.get('expected_sha'),d.get('expected_effective'))
            elif p=='/api/m67/select':out=self.server.m67.select(d.get('level'),d.get('revision'))
            elif p=='/api/m67/checkpoint':out=self.server.m67.checkpoint(d.get('label'))
            elif p=='/api/m67/rollback':out=self.server.m67.rollback(d.get('event_id'))
            elif p=='/api/m67/generate':out=st.newjob(lambda a:self.server.m67.generate(a.get('level'),a.get('revision'),a.get('layer'),a.get('iteration'),a.get('expected_sha')),d)
            elif p=='/api/frozen':out=st.openset(d.get('qid'),d.get('view','effective'))
            elif p=='/api/effective':out=st.effective(st.entries[safe(d.get('key'))],bool(d.get('original_range',False)),bool(d.get('legacy_labels',False)),profile=d.get('profile'),legacy_boss=bool(d.get('legacy_boss',False)),legacy_escort=bool(d.get('legacy_escort',False)),wave_variant=str(d.get('wave_variant','orig')))
            elif p=='/api/generate':out=st.newjob(st.generate,d)
            elif p=='/api/edit':out=st.newjob(st.edit,d)
            elif p=='/api/save':
                out=st.save(d.get('key'))
                if out.get('play') and d.get('view')=='trial_v4':out['play']+=' --v4'
                if out.get('play') and d.get('view')=='effective':out['play']+=' --legacy-90-range'
            elif p=='/api/restore':out=st.restore(d.get('slug'),d.get('view','effective'))
            else:return self.reply(404,{'message':'没有这个操作'})
            return self.reply(200,out)
        except (KeyError,OSError,ValueError,ImportError) as e:return self.reply(400,{'message':str(e)})
    def log_message(self,fmt,*args):pass
def main(argv=None):
    ap=argparse.ArgumentParser(description='M4/M5 本机离线审图台')
    ap.add_argument('--qa-root',help=argparse.SUPPRESS);ap.add_argument('--port',type=int,default=0);ap.add_argument('--no-browser',action='store_true');a=ap.parse_args(argv)
    if a.qa_root:
        global SAVES
        if not re.fullmatch(r'm45-review-qa-[0-9A-Za-z_-]{1,50}',a.qa_root):raise ValueError('诊断目录不合法')
        SAVES=ROOT/'tmp/checks'/a.qa_root/'m45-reviewed'
    server=ThreadingHTTPServer(('127.0.0.1',a.port),Handler);server.studio=Studio();server.m67=__import__('m67_review').Review(SAVES.parent/'m67-reviewed');server.token=secrets.token_urlsafe(32)
    index=data(GAME/'tests/m3c_art/index.json')['assets'];homes=data(GAME/'tests/m32_home_body_sizes.json')['skins']
    anchors={r:data(GAME/'tests/m32_home_art'/r/'default/anchors.json') for r in REGIONS}
    server.catalog=data(ROOT/'tools/m45_scene_catalog.json')
    server.art={'skin_names':{s['skin_id']:s['name'] for s in data(GAME/'data/s7_4_landmark_homes.json')['skins']},'items':{k:{'display':v['display'],'anchor':v['anchor']} for k,v in index.items() if k.startswith(('01_','02_','03_','04_','05_','07_')) and v.get('frames',1)==1},
                'homes':{r:{'anchors':{k:{p:t[p] for p in ('a','b')} for k,t in anchors[r].items()},'boxes':homes['s74_landmark_home_'+r+'_default']} for r in REGIONS}}
    link='http://127.0.0.1:'+str(server.server_port)+'/';print('M4/M5 offline review: '+link,flush=True)
    print('Close this console (or Ctrl+C) to stop. No Godot instance is started.',flush=True)
    if not a.no_browser:webbrowser.open(link)
    try:server.serve_forever()
    except KeyboardInterrupt:pass
    finally:server.server_close();server.studio.worker.shutdown(cancel_futures=True)
if __name__=='__main__':main()
