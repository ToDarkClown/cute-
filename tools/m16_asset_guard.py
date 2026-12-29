"""Independent M16 source art approval. Old approved hash sets remain immutable."""
from pathlib import Path
import json, struct, hashlib
from xml.etree import ElementTree
from check_assets import exact_file

FILE="tools/policy_m16_assets.json"
def sha(b):return hashlib.sha256(b).hexdigest()
def registration(root):
    root=Path(root)
    if not (root/FILE).is_file():
        return {}, []
    try:
        policy=json.loads((root/FILE).read_bytes())
        if policy.get("schema")!="gg.m16-original-art/1":raise ValueError("M16 art approval schema")
        approved={}
        expected={"tests/m16_corgi_life/life_default.png","tests/m16_corgi_life/life_bigmouth_garden.png",
                  "tests/m16_corgi_life/life_leaf_mask.png",
                  "assets/garden_guard_m16_wardrobe/folded_leaf_cuff.svg",
                  "assets/garden_guard_m16_wardrobe/paper_moth.svg"}
        for row in policy["images"]:
            path=row["path"]
            if path not in expected or path in approved or not row.get("source") or not row.get("method"):
                raise ValueError("Unreviewed M16 art "+path)
            b=exact_file(root/"game",path).read_bytes()
            if sha(b)!=row["sha256"]:raise ValueError("M16 art changed "+path)
            if path.endswith(".png"):
                if b[:8]!=b"\x89PNG\r\n\x1a\n" or list(struct.unpack(">II",b[16:24]))!=row["canvas"]:
                    raise ValueError("M16 life PNG canvas "+path)
            else:
                doc=ElementTree.fromstring(b)
                if not doc.tag.endswith("svg") or any(x.tag.endswith("image") or x.tag.endswith("script") for x in doc.iter()):
                    raise ValueError("M16 accessory SVG unexpected external image/script "+path)
            approved[path]=row["sha256"]
        if set(approved)!=expected:raise ValueError("Incomplete M16 independent asset roster")
        return approved, []
    except (OSError,KeyError,TypeError,ValueError,ElementTree.ParseError) as error:
        return {},[str(error)]
