"""Audit the unencrypted standalone Godot 4.7.2 PCK we built; no compiler or source access."""
import hashlib, json, re, struct
from pathlib import Path, PurePosixPath
BAD_DIRS={'tests','test','tools','design','tmp','qa','evidence','.git','__pycache__','m45_frozen','m67_frozen','m9_waves'}
BAD_FILE={'demo.tscn','card_preview.gd','build_fruit_audio.gd','result_blank.png'}
def forbidden(path):
    s=path.lower();parts=PurePosixPath(s).parts
    if set(parts)&BAD_DIRS or s.startswith(('data/m13/','scripts/garden_guard/m13/')):return True
    if any((x in BAD_FILE or any(x==f+ext for f in BAD_FILE for ext in ('.remap','.import','.gdc')) or x.endswith(('.py','.pyc','.ps1','.cmd','.cpp','.zip','.mdmp','.bak')) or 'journey_probe' in x or x in ('card_preview.gdc','build_fruit_audio.gdc')) for x in parts):return True
    if any(n in s for n in ('-demo.scn','result_blank.png-')):return True
    return False
def exact(f,n):
    d=f.read(n)
    if len(d)!=n:raise ValueError('truncated PCK')
    return d
def directory(path,hash_content=True):
    size=path.stat().st_size;out={};ranges=[]
    with path.open('rb') as f:
        magic,fmt,maj,minor,patch,flags,base,toc=struct.unpack('<4s5I2Q',exact(f,40))
        if (magic,fmt,maj,minor,patch,flags)!=(b'GDPC',4,4,7,2,2) or not 40<=base<=toc<size:raise ValueError('Not the expected plain standalone 4.7.2 format-4 PCK')
        f.seek(toc);count=struct.unpack('<I',exact(f,4))[0]
        if not 1<=count<=200000:raise ValueError('directory count')
        seen=set()
        for _ in range(count):
            n=struct.unpack('<I',exact(f,4))[0]
            if not 1<=n<=4096:raise ValueError('invalid path length')
            key=exact(f,n).rstrip(b'\0').decode('utf8')
            if not key or key.casefold() in seen or '\\' in key or key.startswith('/') or ':' in key or '..' in key.split('/') or str(PurePosixPath(key))!=key:raise ValueError('unsafe/nonunique PCK name: '+key)
            seen.add(key.casefold())
            off,length,md5,ff=struct.unpack('<QQ16sI',exact(f,36)); a=off+base
            if ff!=0 or not base<=a<=a+length<=toc:raise ValueError('invalid PCK bounds/flags: '+key)
            out[key]={'offset':a,'bytes':length,'md5':md5.hex()}
            if length:ranges.append((a,a+length,key))
        ordered=sorted(ranges)
        if any(l[1]>r[0] and l[:2]!=r[:2] for l,r in zip(ordered,ordered[1:])):raise ValueError('overlapping PCK members')
        if hash_content:
            for k,r in out.items():
                f.seek(r['offset']); md=hashlib.md5(usedforsecurity=False); sh=hashlib.sha256();left=r['bytes']
                while left:
                    b=exact(f,min(1048576,left));left-=len(b);md.update(b);sh.update(b)
                if md.hexdigest()!=r['md5']:raise ValueError('stored file digest mismatch '+k)
                r['sha256']=sh.hexdigest()
    return out
def extract(path,rows,key):
    r=rows[key]
    with path.open('rb') as src:
        src.seek(r['offset']);return exact(src,r['bytes'])
def audit(path,inputs):
    rows=directory(path);missing=[];leaks=[];unexpected=[];seen={'project.binary'};expected_raw={}
    for item in inputs:
        s=item['path'];ext=PurePosixPath(s).suffix.lower()
        if ext in ('.uid','.gdextension','.dll'):continue
        # Importer sidecars map to current actual internal targets; don't accept just a suffix hit.
        if s.endswith('.import'):continue
        if s.lower().endswith('.mp3') and s in rows:leaks.append(s)
        choices=[x for x in (s,s+'.remap',s+'.import') if x in rows]
        if not choices:missing.append(s);continue
        for x in choices:
            seen.add(x)
            if x.endswith(('.import','.remap')):
                contents=extract(path,rows,x).decode('utf8')
                refs=set(re.findall(r'(?m)^path(?:\.[\w.-]+)?\s*=\s*"res://([^"]+)"',contents))
                if not refs:missing.append(x+' => no current target')
                for target in refs:
                    seen.add(target)
                    if target not in rows:missing.append(x+' => '+target)
            elif ext in ('.json','.bin','.txt','.md') and rows[x]['sha256']!=item['sha256']:missing.append('content mismatch '+x)
    for x in rows:
        if forbidden(x):leaks.append(x)
        elif x not in seen and x not in ('.godot/extension_list.cfg','.godot/uid_cache.bin','.godot/global_script_class_cache.cfg','native/windows/typing_capture.gdextension'):
            unexpected.append(x)
    return {'ok':not(missing or leaks or unexpected),'format':4,'engine':'4.7.2','member_count':len(rows),'missing':missing,'forbidden':leaks,'unexpected':unexpected,'entries':rows}
