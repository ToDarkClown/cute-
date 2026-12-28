"""Original M10 guard-route badge atlas: isolated, not an approved shipping asset."""
from hashlib import sha256
from pathlib import Path
from xml.etree import ElementTree as ET
from check_assets import exact_file, IMAGE_SUFFIXES

REL = "tests/m10_badges/route_badges.svg"
SOURCE = "tools/m10_badges_atlas.py"
ART_HASH = "7f78c5c775336cafd94d5d72a30fb8ce29c621b02d52799e3558309b7dc98973"
SOURCE_HASH = "4ac911d36d402a9970dcb533a4f707d317e94a59fa298ca62c353f9725d0d7e2"
EXPECTED = ["bigmouth_bump","bigmouth_cover","healer_relay","healer_leaf",
            "fog_corridor","fog_runner","bell_duet","bell_watch",
            "deepseek_rebound","deepseek_pool","claude_fold","claude_trap",
            "longneck_pierce","longneck_snipe","mushroom_burst","mushroom_mat"]

def registration(root):
    root=Path(root); game=root/"game"; folder=game/"tests/m10_badges"
    if not folder.exists() and not (game/"tests/m10_route_badge.gd").exists():
        return {},[]
    try:
        raw=exact_file(game,REL).read_bytes()
        author=exact_file(root,SOURCE).read_bytes()
        if sha256(raw).hexdigest()!=ART_HASH or sha256(author).hexdigest()!=SOURCE_HASH:
            raise ValueError("M10 isolated route badge atlas or authoring source hash changed")
        svg=ET.fromstring(raw)
        if svg.tag!="{http://www.w3.org/2000/svg}svg" or svg.attrib.get("width")!="512" or svg.attrib.get("height")!="128" or svg.attrib.get("viewBox")!="0 0 512 128":
            raise ValueError("M10 route badge atlas dimensions wrong")
        groups=[e for e in svg if e.tag.rsplit("}",1)[-1]=="g"]
        if [e.get("id") for e in groups]!=EXPECTED:
            raise ValueError("M10 atlas route mapping lost or reordered")
        for i,e in enumerate(groups):
            if e.get("transform")!=f"translate({(i%8)*64} {(i//8)*64})":
                raise ValueError("M10 atlas has wrong tile position")
            if len(list(e.iter("{http://www.w3.org/2000/svg}path")))<5:
                raise ValueError("M10 badge has no independent painted silhouette")
        for node in svg.iter():
            if node.tag.rsplit("}",1)[-1] in ("image","script","foreignObject"):
                raise ValueError("M10 atlas must be original native vector art without embedded art")
            for attr,value in node.attrib.items():
                if attr.rsplit("}",1)[-1]=="href" and not value.startswith("#"):
                    raise ValueError("M10 atlas external dependency")
        images={p.relative_to(game).as_posix() for p in folder.rglob("*") if p.is_file() and p.suffix.lower() in IMAGE_SUFFIXES}
        if images!={REL}:raise ValueError("M10 route badge directory contains extra or missing images")
        return {REL:ART_HASH},[]
    except (OSError,ValueError,ET.ParseError) as exc:
        return {},[str(exc)]
