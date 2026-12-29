"""M9 original fire atlas trial registration. Does not join formal ArtLibrary."""
from hashlib import sha256
from pathlib import Path
from xml.etree import ElementTree as ET
from check_assets import exact_file, IMAGE_SUFFIXES

REL="tests/m9_fire/fire_atlas.svg"
SOURCE="tools/m9_fire_atlas.py"
ART_HASH="7e89582cb11befe4ed79800c1413dc4300cd4a68c689b3e5cdea24cfe907d791"
SOURCE_HASH="6a73f8a228808956a8fcf7030ce9f19314bca649d1e44847db20fd6dd073d01b"
# b2d8ae8a removed exactly one final LF from the authored generator.
# Both identities are fixed; no generic newline/whitespace normalization.
MERGED_SOURCE_HASH="96951a325840b98f5adc715a71e8fec5f129bae840fdacfdf948dd02d9d4f0e6"

def valid_source(gen):
    digest=sha256(gen).hexdigest()
    return digest==SOURCE_HASH or (digest==MERGED_SOURCE_HASH and sha256(gen+b"\n").hexdigest()==SOURCE_HASH)

def registration(root):
    root=Path(root);game=root/"game";folder=game/"tests/m9_fire"
    if not folder.exists() and not (game/"tests/m9_fire_ink.gd").exists():
        return {},[]
    try:
        raw=exact_file(game,REL).read_bytes()
        gen=exact_file(root,SOURCE).read_bytes()
        if sha256(raw).hexdigest()!=ART_HASH or not valid_source(gen):
            raise ValueError("M9 isolated original atlas or authoring source hash changed")
        svg=ET.fromstring(raw)
        if svg.tag!="{http://www.w3.org/2000/svg}svg" or svg.attrib.get("width")!="512" or svg.attrib.get("height")!="192" or svg.attrib.get("viewBox")!="0 0 512 192":
            raise ValueError("M9 SVG atlas dimensions or format wrong")
        for node in svg.iter():
            if node.tag.rsplit("}",1)[-1] in ("image","script","foreignObject"):
                raise ValueError("M9 atlas must be self-contained original vector art")
            for attr,value in node.attrib.items():
                if attr.rsplit("}",1)[-1]=="href" and not value.startswith("#"):
                    raise ValueError("M9 atlas external dependency")
        images={p.relative_to(game).as_posix() for p in folder.rglob("*") if p.is_file() and p.suffix.lower() in IMAGE_SUFFIXES}
        if images!={REL}:raise ValueError("M9 isolated fire directory contains extra/missing images")
        return {REL:ART_HASH},[]
    except (OSError, ValueError, ET.ParseError) as exc:
        return {},[str(exc)]
