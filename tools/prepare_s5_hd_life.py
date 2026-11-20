"""Recover 4x life sheets from retained masters; never reseal existing approval."""
import hashlib
import json
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def main():
    rows = json.loads((ROOT / 'research/garden-guard/s5/processing.json').read_text('utf8'))
    facts = []
    bindings = {}
    for row in rows:
        if not any(f'/life/{actor}/' in row['target'] for actor in ('deepseek', 'claude')):
            continue
        actor, clip = Path(row['target']).parts[-2:]
        clip = Path(clip).stem
        source = ROOT / row['source']
        assert digest(source) == row['source_sha256']
        image = Image.open(source).convert('RGBA')
        count = row['frames']
        sheet = Image.new('RGBA', (512 * count, 512))
        for i, pose in enumerate(row['frame_order']):
            piece = image.crop((round(image.width * pose / count), 0,
                                round(image.width * (pose + 1) / count), image.height))
            bounds = piece.getchannel('A').point(lambda a: 255 if a > 64 else 0).getbbox()
            x, y, width, height = row['bounds'][i]
            piece = piece.crop(bounds).resize((width * 4, height * 4), Image.Resampling.LANCZOS)
            sheet.alpha_composite(piece, (512 * i + x * 4, y * 4))
        target = f'res://assets/garden_guard_s5/life_hd/{actor}/{clip}.png'
        dest = ROOT / 'game' / target[6:]
        dest.parent.mkdir(parents=True, exist_ok=True)
        sheet.save(dest)
        bindings.setdefault(actor, {})[clip] = target
        facts.append(dict(actor=actor, clip=clip, target=target, canvas=list(sheet.size),
                          sha256=digest(dest), source=row['source'], source_sha256=digest(source),
                          frames=count, frame_order=row['frame_order'], bounds=row['bounds']))
    approval = dict(approval='User requested sharper DeepSeek and Claude life art 2026-11-19',
                    method='Retained imagegen masters, original frame order, 4x recorded bounds and foot baseline; no invented poses',
                    license='Same project-generated art and user character references as S5', files=facts)
    lock = ROOT / 'tools/policy_garden_guard_s5_hd.json'
    if lock.exists():
        assert json.loads(lock.read_text('utf8')) == approval, 'Existing HD approval differs; refusing reseal'
    else:
        lock.write_text(json.dumps(approval, ensure_ascii=False, indent=2) + '\n', 'utf8')
    path = ROOT / 'game/data/art_library.json'
    library = json.loads(path.read_text('utf8'))
    library['life_hd'] = bindings
    path.write_text(json.dumps(library, ensure_ascii=False, indent=2) + '\n', 'utf8')
    print(f'Recovered {len(facts)} HD strips from unchanged masters; original S5 approvals unchanged.')

if __name__ == '__main__':
    main()
