"""Compatibility entry for the M13 candidate projection; one canonical generator."""
from pathlib import Path
from m13_core_projection import build, source, h, BASE
def ensure(write=False):
    if write:return build(True)['session']
    import json
    index=json.loads((BASE/'index.json').read_bytes())['modules']
    for name,row in index.items():
        src=BASE.parents[3]/'tests'/name
        dest=BASE.parents[3]/row['candidate']
        if not src.is_file() or not dest.is_file() or h(src.read_bytes())!=row['source_sha256'] or h(dest.read_bytes())!=row['candidate_sha256']:
            raise ValueError('M13 linked runtime stale at '+name+'; re-generate and retain previous evidence')
    return index['m67_session.gd']['candidate_sha256']
if __name__=='__main__':
    import argparse
    p=argparse.ArgumentParser();p.add_argument('--write',action='store_true');print(ensure(p.parse_args().write))
