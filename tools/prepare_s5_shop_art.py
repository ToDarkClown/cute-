"""Import reviewed shop imagegen strips, retaining each original animation contract.

Does not approve assets or update any frozen policy. Research masters stay intact.
"""
import argparse, hashlib, json
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
RESEARCH = ROOT / 'research/garden-guard/shop'
GAME = ROOT / 'game'
ACTORS = ['bigmouth', 'claude', 'slime', 'armadillo']

def read(path):
    return json.loads(path.read_text('utf8'))

def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + '\n', 'utf8')

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def contracts():
    policy = read(ROOT / 'tools/policy_garden_guard_s5.json')
    library = read(GAME / 'data/art_library.json')
    result = []
    for actor in ACTORS:
        for context in ['battle', 'life'] if actor in ACTORS[:2] else ['battle']:
            row = next(x for x in policy['actors'] if x['id'] == ('life_' if context == 'life' else '') + actor)
            clips = []
            for c in row['clips']:
                clip = dict(c)
                clip['source'] = library.get('life_hd', {}).get(actor, {}).get(c['name'], library['textures'][c['source_alias']]) if context == 'life' else library['textures'][c['source_alias']]
                clip['cell'] = [512, 512] if '/life_hd/' in clip['source'] else [128, 128]
                candidate = RESEARCH / actor / context / ('garden_' + c['name'] + '_candidate.png')
                if not candidate.exists() and context == 'life': candidate = RESEARCH / actor / ('garden_' + c['name'] + '_candidate.png')
                clip['candidate'] = candidate.relative_to(ROOT).as_posix()
                clips.append(clip)
            result.append({'actor': actor, 'context': context, 'base_resource': row['resource'], 'clips': clips})
    return result

def review_sources():
    for r in contracts():
        sheet = Image.new('RGB', (900, len(r['clips']) * 148), '#f5edda')
        draw = ImageDraw.Draw(sheet)
        for n, clip in enumerate(r['clips']):
            image = Image.open(GAME / clip['source'][6:]).convert('RGBA')
            cell = clip['cell'][0]
            draw.text((3, n*148 + 12), clip['name'], fill='#493326')
            for i in range(clip['frames']):
                piece = image.crop((i*cell, 0, (i+1)*cell, cell)).resize((128,128))
                sheet.paste(piece, (100+i*132, n*148), piece)
                draw.text((100+i*132,n*148+129), str(i), fill='#493326')
        sheet.save(RESEARCH / (r['actor']+'_'+r['context']+'_base_review.png'))
    write(RESEARCH / 'animation_contracts.json', contracts())

def normalize():
    """Registration only: equal cells, existing pose footprint, actual alpha.

    Retains generated artwork; does not paint clothing or synthesize frames.
    Rejects images with opaque backgrounds. Matte repairs must be imagegen edits.
    """
    log, missing = [], []
    for r in contracts():
        sheet = Image.new('RGB', (900, len(r['clips'])*148), '#f5edda')
        draw = ImageDraw.Draw(sheet)
        for n, clip in enumerate(r['clips']):
            source = ROOT / clip['candidate']
            if not source.exists():
                missing.append(clip['candidate']); continue
            master = Image.open(source).convert('RGBA')
            if master.getchannel('A').getextrema()[0] > 8:
                missing.append(clip['candidate'] + ': matte repair required'); continue
            base = Image.open(GAME / clip['source'][6:]).convert('RGBA')
            cell, count = clip['cell'][0], clip['frames']
            strip = Image.new('RGBA', (cell*count, cell))
            registrations = []
            for i in range(count):
                piece = master.crop((round(i*master.width/count),0,round((i+1)*master.width/count),master.height))
                bounds = piece.getchannel('A').point(lambda a: 255 if a > 150 else 0).getbbox()
                if not bounds: raise ValueError(f'Empty pose {source}:{i}')
                original = base.crop((cell*i,0,cell*(i+1),cell))
                footprint = original.getchannel('A').point(lambda a:255 if a > 96 else 0).getbbox()
                if not footprint: raise ValueError('Empty original')
                piece = piece.crop(bounds)
                # Per-pose registration keeps the original ground/air trajectory.
                factor = min((footprint[2]-footprint[0])/piece.width, (footprint[3]-footprint[1])/piece.height)
                piece = piece.resize((max(1,round(piece.width*factor)),max(1,round(piece.height*factor))), Image.Resampling.LANCZOS)
                x = round((footprint[0]+footprint[2]-piece.width)/2)
                y = footprint[3]-piece.height
                strip.alpha_composite(piece, (cell*i+x,y))
                registrations.append({'master_bounds':list(bounds),'base_footprint':list(footprint),'position':[x,y],'size':list(piece.size)})
                small = strip.crop((cell*i,0,cell*(i+1),cell)).resize((128,128))
                sheet.paste(small,(100+i*132,n*148),small)
                draw.text((100+i*132,n*148+129),str(i),fill='#493326')
            draw.text((3,n*148+12),clip['name'],fill='#493326')
            target = RESEARCH / 'normalized' / r['actor'] / r['context'] / (clip['name']+'.png')
            target.parent.mkdir(parents=True,exist_ok=True)
            strip.save(target)
            log.append({'actor':r['actor'],'context':r['context'],'clip':clip['name'],'source':clip['candidate'],'source_sha256':digest(source),'target':target.relative_to(ROOT).as_posix(),'sha256':digest(target),'canvas':list(strip.size),'frames':count,'frame_order':list(range(count)),'registrations':registrations})
        sheet.save(RESEARCH / (r['actor']+'_'+r['context']+'_skin_review.png'))
    write(RESEARCH / 'skin_processing.json', log)
    write(RESEARCH / 'skin_pending.json', missing)
    print(f'Normalized {len(log)}/48 skin clips; pending {len(missing)}. No policy changes.')

if __name__ == '__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--normalize',action='store_true')
    args=parser.parse_args()
    if args.normalize: normalize()
    else:
        review_sources()
        print('Recorded six animation contracts and base pose review sheets; no imports or approvals.')
