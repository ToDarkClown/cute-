"""Isolated M13 candidate only. No CLI accepts a save pathname or searches user profiles.

The original blob is copied to an append-only rehearsal journal; the active candidate
is a separate revision. A successful import must never be replayed over later play.
"""
from __future__ import annotations
from copy import deepcopy
from pathlib import Path
import hashlib
import json
import re
import sqlite3

ROOT = Path(__file__).resolve().parents[1]
SCHEMA = 'm67.isolated-profile/1'
CASES = ('new', 'tutorial', 'early', 'mid', 'late', 'cleared', 'legacy')
PINNED = {
    's5_model_fresh.json':'71ac5dcc311a91f5212891933b9649d624064ddac4351db2fbe3a6399f025381',
    'm12_tutorial.json':'e88568f78fbb28614aa66542b2fc46498bfd14939ae83a373a9fed4f1781e70f',
}
class Refused(ValueError): pass
class Interrupted(RuntimeError): pass

def blob(obj):
    return json.dumps(obj, ensure_ascii=False, sort_keys=True, separators=(',',':'), allow_nan=False).encode()

def digest(data):
    return hashlib.sha256(data).hexdigest()

def load_fixture(name):
    data = (ROOT/'tools/fixtures/m13'/name).read_bytes() if name in PINNED else b''
    if not data or digest(data) != PINNED[name]: raise Refused('fixture integrity')
    return json.loads(data)

def native_fresh():
    return load_fixture('s5_model_fresh.json')

def synthetic_source(case):
    if case not in CASES: raise Refused('unknown synthetic case')
    if case=='tutorial': return load_fixture('m12_tutorial.json')
    d=native_fresh()
    if case=='new': return d
    n={'early':11,'mid':150,'late':270,'cleared':300,'legacy':0}[case]
    if case=='legacy':
        # Optional/unrecognized fields, *not* a pretend S1 wallet conversion.
        d['profile'].pop('growth_notices'); d['profile']['future_cosmetic_note']='preserve opaque data'
        d['settings'].pop('typing_mute'); return d
    # Synthetic advancement, not a claim of native victory or earned coins.
    d['profile']['cleared']=['G%03d'%i for i in range(1,n+1)]
    d['mission_counter']=n+1; d['save_sequence']=n+1
    p=d['profile']; p['cosmetics']={'owned':['straw_hat','bigmouth_garden','bigmouth_palette'],'equipped':{'bigmouth':{'head':'straw_hat','skin':'bigmouth_garden','color':'bigmouth_palette'}},'version':1}
    p['card_dex']={'bigmouth':{'stars':[1,3],'best_star':3,'count':2}}
    p['card_dex_new']=['bigmouth']; p['card_pity']['normal']=1; p['garden_harvests']=2
    p['arcade_completed']=3; p['arcade_tokens']={'play_ball':1}; d['camp']['friendship']['bigmouth']=2
    d['camp']['materials']['root']=3; d['camp']['companion_affection']['toys']=['bell_ball']
    d['settings']['pet_mute']=False; d['settings']['volume']=.4; d['settings']['reduced_motion']=True
    d['mode']='desktop' if n==270 else 'garden' if n==150 else 'main'
    return d

def validate_profile(p):
    if type(p) is not dict or type(p.get('economy_version')) is not int or p['economy_version']!=3:
        raise Refused('wallet version not normalized by vetted native migration')
    if not isinstance(p.get('cosmetics'),dict) or p['cosmetics'].get('version')!=1:raise Refused('unsupported cosmetic schema')
    if type(p.get('coins')) is not int or not 0<=p['coins']<=1_000_000_000: raise Refused('wallet amount')
    if not isinstance(p.get('economy'),dict) or not isinstance(p.get('cleared'),list): raise Refused('profile')
    if any(not isinstance(x,str) for x in p['cleared']): raise Refused('progress list')
    if p.get('card_pack_pending') or p.get('arcade_pending'): raise Refused('unfinished cross-mode transaction: preserve, do not migrate')
    for k in ('growth_ranks','cosmetics','card_dex'):
        if not isinstance(p.get(k),dict): raise Refused('missing protected field: '+k)

def canonical_clears(values):
    """Ignore old milestone aliases in the canonical counter; preserve them in profile."""
    result=set()
    for item in values:
        if isinstance(item,str) and re.fullmatch(r'G(?:00[1-9]|0[1-9]\d|[12]\d\d|300)',item): result.add(item)
    return result

def project_synthetic(source, profile_tag='m12'):
    if profile_tag not in ('m12','m13'): raise Refused('experiment namespace')
    if not isinstance(source,dict):raise Refused('non-object')
    old=deepcopy(source); fresh=native_fresh(); warnings=[]; added=[]
    if 'schema' in old:
        if old.get('schema')!=SCHEMA or old.get('experiment')!='m12':raise Refused('not recognized isolated checkpoint')
        if 'm13_context' in old:raise Refused('candidate is not a legacy input')
        kind='m12-checkpoint'; camp=fresh['camp']; mode='main'
        warnings.append('M12 checkpoint never contained camp or previous mode: initialized pristine fixture camp; not recovered.')
        current=old.get('current'); tools=old.get('tools'); book=old.get('treasure_book'); lessons=old.get('read_lessons')
    else:
        if old.get('schema_version')!=5 or old.get('content_version')!='GG1.3.0-s5':raise Refused('unsupported schema/content; no downgrade')
        if old.get('battle') not in ({},None):raise Refused('active battle held for compatible engine; no migration or settlement')
        kind='schema5';camp=old.get('camp');mode=old.get('mode')
        if mode not in ('main','desktop','typing','pet','garden'):raise Refused('unknown mode')
        current=None; tools=['',''];book={};lessons={}
        if old.get('profile',{}).get('cleared'):
            warnings.append('No isolated treasure book in schema5. No old reward is retroactively credited.')
    p=old.get('profile');validate_profile(p)
    if isinstance(camp,dict) and camp.get('activity'):raise Refused('open minigame/cabinet round held; do not settle or abandon')
    settings=old.get('settings')
    if not isinstance(settings,dict) or not isinstance(camp,dict) or not isinstance(camp.get('pet_life'),dict) or not isinstance(camp.get('friendship'),dict):
        raise Refused('settings or camp incomplete')
    if type(old.get('mission_counter'))!=int or old['mission_counter']<0:raise Refused('mission cursor')
    if int(p['economy'].get('watermarks',{}).get('campaign',0))>old['mission_counter']:raise Refused('mission counter older than paid history')
    if not isinstance(lessons,dict) or not isinstance(book,dict) or not isinstance(tools,list) or len(tools)!=2:raise Refused('malformed checkpoint payload')
    for obj, defaults, key in ((p,fresh['profile'],'growth_notices'),(settings,fresh['settings'],'typing_mute')):
        if key not in obj: obj[key]=deepcopy(defaults[key]);added.append(key)
    completed=canonical_clears(p['cleared'])
    # Earlier campaigns store exact Gids on win; L aliases are not silently expanded.
    if not completed and any(re.fullmatch('L[0-9]+',e) for e in p['cleared']):
        raise Refused('legacy-only level IDs need native alias review; no speculative awards')
    nxt=next(('G%03d'%i for i in range(1,301) if 'G%03d'%i not in completed),'G300')
    if current is None: current=nxt
    if not isinstance(current,str) or (current not in completed and current!=nxt):raise Refused('non-contiguous or invalid selected stage')
    provenance={'source_schema':kind,'source_sha256':digest(blob(source)),'legacy_mode':mode,'optional_defaults':added,'warnings':warnings}
    target={'schema':SCHEMA,'experiment':profile_tag,'profile':p,'settings':settings,'current':current,'tools':tools,
            'treasure_book':book,'read_lessons':lessons,'mission_counter':old['mission_counter'],
            'm13_context':{'schema':'m13.carry/1','camp':deepcopy(camp),'provenance':provenance}}
    receipt={'scope':'isolated-authorized-fixture-only','current':current,'source':kind,'source_sha256':provenance['source_sha256'],
             'target_sha256':digest(blob(target)),'wallet_before':source['profile']['coins'],'wallet_after':p['coins'],
             'old_mode_retained_not_auto_launched':mode,'mapped_clear_count':len(completed),
             'treasure_scopes':len(book),'optional_defaults':added,'warnings':warnings}
    return target,receipt

def build_rehearsal(case='tutorial',profile_tag='m12'):
    """Launcher API: accept an enumerated fixture id; never search a real save."""
    progress,receipt=project_synthetic(synthetic_source(case),profile_tag)
    receipt['case']=case
    return progress,receipt

class Journal:
    """ACID rehearsal. Storage deliberately limited to isolated M13 tmp/checks dirs.
    Originals never change. Rollback returns exact input bytes; it does not overwrite a file.
    """
    def __init__(self,folder=None):
        name=':memory:'
        if folder is not None:
            root=(ROOT/'tmp/checks').resolve(); target=Path(folder).resolve()
            if target.parent!=root or not re.fullmatch(r'm13-save-[a-zA-Z0-9_-]+',target.name):
                raise Refused('not an isolated rehearsal directory')
            target.mkdir(exist_ok=True)
            name=target/'rehearsal.sqlite3'
            if name.exists() and (name.is_symlink() or name.resolve().parent!=target):raise Refused('unsafe journal path')
        self.db=sqlite3.connect(name)
        self.db.executescript('PRAGMA synchronous=FULL; CREATE TABLE IF NOT EXISTS original (k TEXT PRIMARY KEY, data BLOB NOT NULL); CREATE TABLE IF NOT EXISTS slots(slot TEXT PRIMARY KEY, src TEXT NOT NULL, state BLOB NOT NULL, proof TEXT NOT NULL, spare BLOB NOT NULL, spare_proof TEXT NOT NULL);')
    def import_bytes(self,slot,raw,fail=''):
        if not re.fullmatch('[a-z0-9-]{1,40}',slot):raise Refused('slot')
        k=digest(raw); existing=self.db.execute('select src from slots where slot=?',(slot,)).fetchone()
        if existing:
            if existing[0]!=k:raise Refused('different original in same slot')
            return self.read(slot)
        try: doc=json.loads(raw)
        except (UnicodeDecodeError,ValueError) as e:raise Refused('unreadable source; retain bytes') from e
        target,_=project_synthetic(doc); b=blob(target)
        with self.db:
            self.db.execute('insert or ignore into original values(?,?)',(k,raw))
            self.db.execute('insert into slots values(?,?,?,?,?,?)',(slot,k,b,digest(b),b,digest(b)))
            if fail=='before_commit':raise Interrupted('before_commit')
        if fail=='after_commit':raise Interrupted('after_commit')
        return target
    def read(self,slot):
        r=self.db.execute('select state,proof,spare,spare_proof from slots where slot=?',(slot,)).fetchone()
        if not r:raise Refused('unknown rehearsal')
        for data,proof in ((r[0],r[1]),(r[2],r[3])):
            if digest(data)==proof:
                p=json.loads(data);validate_profile(p['profile']);return p
        raise Refused('both copies invalid; never create a new wallet')
    def checkpoint(self,slot,p,fail=''):
        prior=self.read(slot);validate_profile(p['profile'])
        if p.get('schema')!=prior['schema'] or p.get('experiment')!=prior['experiment'] or p.get('m13_context',{}).get('provenance')!=prior['m13_context']['provenance']:
            raise Refused('checkpoint identity mismatch')
        if p.get('mission_counter',-1)<prior['mission_counter']:raise Refused('out-of-date checkpoint')
        b=blob(p)
        with self.db:
            self.db.execute('update slots set state=?,proof=?,spare=?,spare_proof=? where slot=?',(b,digest(b),b,digest(b),slot))
            if fail=='before_commit':raise Interrupted('before_commit')
    def rollback_bytes(self,slot):
        k,raw=self.db.execute('select src,data from slots join original on slots.src=original.k where slot=?',(slot,)).fetchone()
        if digest(raw)!=k:raise Refused('original integrity')
        return raw
    def close(self):self.db.close()
