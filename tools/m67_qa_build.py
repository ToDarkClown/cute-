"""Exact Godot model closure and fixture identity for M67 native model test receipts."""
from hashlib import sha256
from pathlib import Path
import re
ROOT=Path(__file__).resolve().parents[1]
REF=re.compile(rb'res://([^"\'\r\n]+?\.gd)(?:["\'])')
_CACHE={}
def model_build(*extra):
    game=ROOT/"game"
    todo=[game/"tests/m67_qa_runner.gd",game/"tests/m67_input.gd",*(game/r for r in extra)]
    files={}
    while todo:
        p=todo.pop()
        if p in files or not p.is_file():continue
        stat=p.stat(); key=(stat.st_mtime_ns,stat.st_size)
        saved=_CACHE.get(p)
        if not saved or saved[0]!=key:
            data=p.read_bytes()
            refs=tuple(game/m.decode("utf-8") for m in REF.findall(data) if b"%" not in m)
            saved=(key,sha256(data).hexdigest(),refs);_CACHE[p]=saved
        files[p]=saved[1]
        todo.extend(saved[2])
    h=sha256()
    for p,d in sorted(files.items()):
        h.update((p.relative_to(game).as_posix()+"="+d+"\n").encode())
    return {"schema":"m67.godot-model-build/1","files":len(files),"sha256":h.hexdigest()}
