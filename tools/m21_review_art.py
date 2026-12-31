"""Join explicitly reviewed producer receipts, not directory listings. No export or game launch.
Create-only: refuses to overwrite an earlier review when producer bytes change.
"""
from pathlib import Path
import argparse,json
import m21_player_delta as m

BASE="design/garden-guard/m21/"
NEON=BASE+"neon-assets-v1.json"
HOME=BASE+"evidence/home-production/authored-panes.json"
SHARED=BASE+"art_source/shared-first-origins.json"
# Earlier artwork never reached this workspace. Retain those receipts as history, not authority.
HISTORICAL_UNIMPORTED_GIFT={"closed":"ae0d46feb476a8e63a0c7152d7b1f685e799ba5e74f79af320d552516679b6c2",
             "ready":"9ba9c0d1e8fc0f5b1b882d4230c3f8d38a1b6679b5007c631318e1d12e140776"}
# December 31 reauthorization: first independent true PNG generation, then same-box edit.
GIFT_INPUTS={"closed":"22df0462184bb5996065e2ad7c75f7d182be24da19bde0456e7ad401343ac799",
             "ready":"a1ce2e9a76c69f1d156b149b9167795c27d2936241e97a67657ffbb673b55a0f"}
GIFT_OUTPUTS={"closed":"bf2117c25367c96f59a5a64f0aa305f05519a6aa8aae59ea2c5a589ca27e5b24",
              "ready":"6ffcfe576153db6c2566487c747753c6663eeac56e1dba593974316ecd38dcc1"}

def build(cabinet_orig,cabinet_runtime,gift_runtime=None):
    root=m.ROOT
    rows={}
    def add(n,src,source_sha,after,origin):
        m.require(n not in rows and len(source_sha)==len(after)==64,"Duplicate/unverified submitted asset "+n)
        rows[n]=dict(source=src,source_sha256=source_sha,sha256=after,origin=origin)
    for r in m.read(root,NEON)["assets"]:
        add(r["path"].removeprefix("game/"),r["original"],r["original_sha256"],r["sha256"],
            "Project original M18 SKU art; project-authored frame-isolated M21 emission bake.")
    for r in m.read(root,HOME):
        add(r["path"].removeprefix("game/"),r["source"],r["source_sha256"],r["sha256"],
            "Project original M18 warehouse; custom depth glass with fixed original geometry.")
    add(m.HONOR,BASE+"art_source/honor/cabinet_original.png",cabinet_orig,cabinet_runtime,
        "Project original; new OpenAI-generated image, authored honor cabinet, scaled to WebP.")
    if gift_runtime:
        m.require(gift_runtime==GIFT_OUTPUTS,"Unreviewed December 31 gift rendition")
        for role in ("closed","ready"):
            add(m.GIFT+role+".png",BASE+"art_source/gift/"+role+".png",GIFT_INPUTS[role],gift_runtime[role],
                "Project original (2026-12-31); OpenAI-generated RGBA art, ready uses closed to match. Alpha-bounded crop and proportional premultiplied Lanczos downsample, common bottom anchor (96,250).")
    art=dict(schema="gg.m21-art-origins/1",images=rows,
             sources={p:m.sha(root/p) for p in (NEON,HOME)})
    images=m.expected(root)[0]
    subset=images if gift_runtime else images-{m.GIFT+k+".png" for k in ("closed","ready")}
    m.audit_rows(root,subset,art)
    return art
def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--honor-original",required=True);parser.add_argument("--honor-webp",required=True)
    parser.add_argument("--closed");parser.add_argument("--ready")
    parser.add_argument("--record",action="store_true",help="Creates a new exact source-origin review; never overwrites.")
    a=parser.parse_args()
    if bool(a.closed)!=bool(a.ready):parser.error("Both independently reviewed gift outputs are required")
    gifts={"closed":a.closed,"ready":a.ready} if a.closed else None
    art=build(a.honor_original,a.honor_webp,gifts)
    path=m.ROOT/(m.ART_MANIFEST if gifts else SHARED)
    data=(json.dumps(art,indent=2,sort_keys=True)+"\n").encode()
    if a.record:
        if path.exists():m.require(path.read_bytes()==data,"Existing snapshot differs; preserve it and re-review the changes")
        else:
            with path.open("xb") as f:f.write(data)
    print(json.dumps({"image_sources_checked":len(art["images"]),"recorded":path.exists() and path.read_bytes()==data}))
if __name__=="__main__":main()

