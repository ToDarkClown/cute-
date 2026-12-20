from pathlib import Path
import json
from hashlib import sha256

def digest(path):
    return sha256(path.read_bytes()).hexdigest()

def require_catalog_for_shadow(project, ids, files, work, original):
    if project.resolve()==original.resolve():
        return {}
    reference={}
    for cert in sorted(work.glob('*/s7_curve_catalog_audit.json')):
        record=json.loads(cert.read_text('utf-8-sig'))
        if len(record.get('rows',[]))!=record.get('checks',-1) or record.get('failures')!=[]:
            continue
        for row in record['rows']:
            if not row['error']:
                reference[(row['id'],row['sha'])]=str(cert.relative_to(work))
    proofs={}
    for id in ids:
        key=(id,digest(files[id]))
        if key not in reference:
            raise ValueError(f'Unofficial or unvalidated candidate {id} {key[1]}: run the Godot catalog audit first; do not use unsupported rules.')
        proofs[id]=reference[key]
    return proofs
