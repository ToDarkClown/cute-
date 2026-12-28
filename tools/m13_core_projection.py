"""Link *only* M13-reachable campaign business modules into one distributable namespace.
Upstream sources are the sole authored implementations. Never imports/performs a Godot export.
Explicitly keeps a small shared renderer/normal engine telemetry boundary; no screenshot/QA drivers in output."""
import argparse,hashlib,json,re
from pathlib import Path
from m45_contract import canonical
from m13_maps import verify_or_write
R=Path(__file__).resolve().parents[1];G=R/'game';T=G/'tests';BASE=G/'scripts/garden_guard/m13/generated'
PREFIX='res://scripts/garden_guard/m13/generated/core/'
REF=re.compile(r'(["\'])res://tests/([A-Za-z0-9_/.-]+\.gd)\1')
# Only these script instances must retain common static caches used by engine/native QA/effect counters.
EXTERNAL={'m12_corgi_library.gd','m12_form_view.gd','m8_form_view.gd','m32_perf_clock.gd'}
ROOTS={'m67_app.gd','rework_ui.gd','m45_catalog.gd','m45_effective.gd','m12_theme.gd','m12_perf_flowers.gd','m67_session.gd'}
DENY=re.compile(r'(?:^|_)(?:qa|runner|probe|gallery|test|capture)(?:_|$)')
def leaf(n):return 'session.gd' if n=='m67_session.gd' else 'core/'+n
def uid(n):return 'uid://m'+''.join(chr(97+b%24) for b in hashlib.sha256(('m13/candidate/'+n).encode()).digest()[:10])
def h(b):return hashlib.sha256(b).hexdigest()
def one(s,old,new,src):
    if s.count(old)!=1:raise ValueError('review changed upstream edge: '+src+' '+old[:60])
    return s.replace(old,new)
def source(n):
    s=(T/n).read_text('utf8')
    if n=='m67_session.gd':
        s=one(s,'extends "res://tests/m45_qa_session.gd"','extends "res://tests/m45_session.gd"',n)
        if any(k in s for k in ('q_impact','q_contacts','q_recoveries')):raise ValueError('QA inherited by candidate')
    if n=='m11_attack_layer.gd':
        s=one(s,'const Capture=preload("res://tests/m11_attack_capture.gd")\n','',n)
        s=one(s,'\tif not manual and not OS.get_environment("M11_CAPTURE_ATTACK").is_empty():\n\t\tobserver=Capture.new();observer.setup(self)\n','',n)
    if n=='m67_combat.gd':
        s=one(s,'const M10SpacingMetrics=preload("res://tests/m10_spacing_metrics.gd")\n','',n)
        s=one(s,'if _m10_metrics==null:_m10_metrics=M10SpacingMetrics.new()','if _m10_metrics==null and "--test-user" in OS.get_cmdline_user_args() and "--m10-spacing-probe" in OS.get_cmdline_user_args():\n\t\tvar hook=ResourceLoader.load("res://tests/"+"m10_spacing_metrics.gd")\n\t\tif hook!=null:_m10_metrics=hook.new()',n)
    return s
def build(write=False):
    todo=list(ROOTS);raw={};deps={};exts={}
    while todo:
        n=todo.pop()
        if n in raw:continue
        if n in EXTERNAL or DENY.search(Path(n).stem):raise ValueError('QA/unsupported runtime source rejected: '+n)
        s=source(n);raw[n]=s
        direct={m[2] for m in REF.finditer(s)}
        deps[n]=sorted(direct-EXTERNAL);exts[n]=sorted(direct&EXTERNAL)
        todo.extend(deps[n])
    rows={};uids=set()
    for n,s in sorted(raw.items()):
        def ref(m):
            dest=m[2]
            if dest not in raw:return m[0]
            return m[1]+('res://scripts/garden_guard/m13/generated/session.gd' if dest=='m67_session.gd' else PREFIX+dest)+m[1]
        # Source hash checks against retained authoring files are intentional; no rewriting of string keys or numeric constants.
        out=REF.sub(ref,s).splitlines(keepends=True);out.insert(1,'## Generated M13 runtime projection; source of truth: tests/'+n+'\n')
        blob=''.join(out).encode();fn=BASE/leaf(n);verify_or_write(fn,blob,write)
        tag=uid(n)
        if tag in uids:raise ValueError('duplicate projected UID')
        uids.add(tag);verify_or_write(Path(str(fn)+'.uid'),(tag+'\n').encode(),write)
        rows[n]={'source_sha256':h((T/n).read_bytes()),'candidate':fn.relative_to(G).as_posix(),'candidate_sha256':h(blob),'uid':tag,'uses':deps[n],'shared_editions':exts[n]}
    # An unexpected or obsolete generated script must be reviewed, not silently included.
    extras={x.relative_to(BASE/'core').as_posix() for x in (BASE/'core').rglob('*.gd')} - (set(raw)-{'m67_session.gd'})
    if extras:raise ValueError('stale candidate scripts: '+str(sorted(extras)))
    index={'schema':'m13.runtime-modules/1','modules':rows,'shared_identity_or_clocks':sorted(EXTERNAL),'removed_from_play':['m45_qa_session','m11_attack_capture'],'optional_diagnostics_not_shipped':['m10_spacing_metrics']}
    verify_or_write(BASE/'index.json',canonical(index),write)
    return {'scripts':len(rows),'sha256':h(canonical(index)),'session':rows['m67_session.gd']['candidate_sha256']}
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--write',action='store_true');print(build(p.parse_args().write))
