"""Explicit source-only, two-pass review. Never exports, builds or packages a game."""
import argparse,hashlib,json,re
from pathlib import Path
from unittest.mock import patch
import m21_player_delta as p, m16_player_delta as history, m15_export_policy as preset

def digest(b):return hashlib.sha256(b).hexdigest()

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--stage",required=True,choices=[p.PHASE_SHARED,p.PHASE_FULL])
    ap.add_argument("--revision",action="append",default=[],help="Exact reviewed path, relative to game/.")
    ap.add_argument("--native-receipt",required=True,help="Relative path to a successful real native M21 import")
    ap.add_argument("--record-verified-sha",help="Explicit digest from a separately inspected preview")
    a=ap.parse_args();root=p.ROOT
    receipt=p.read(root,a.native_receipt)
    pics,expected,code,_=p.selected(root,a.stage)
    p.require(a.native_receipt.startswith("design/garden-guard/m21/evidence/import-") and
              receipt["schema"]=="gg.m21.native-import/1" and receipt["passed"] is True and
              receipt["exited"] is True and receipt["errors"]==[] and not receipt["input_drift"] and
              bool(receipt["partial_81"])==(a.stage==p.PHASE_SHARED) and
              set(receipt["products"])==pics,"Not the real import for this precise stage")
    p.require(len(set(a.revision))==len(a.revision),"Duplicate reviewed script")
    draft=p.actual(root,set(a.revision),a.stage)
    if a.stage==p.PHASE_FULL:
        previous=p.followup_rows(p.read(root,p.SHARED_POLICY),p.verify_followup(root))
        p.gift_successor(previous,draft)
    p.require(set(receipt["inputs_before"])==set(receipt["inputs_after"])==pics|code and
              receipt["inputs_before"]==receipt["inputs_after"] and
              all(draft["inputs"][n]==v for n,v in receipt["inputs_after"].items()),
              "Reviewed source has drifted since this native import; preserve the receipt and run a fresh import")
    for n,item in receipt["products"].items():
        p.require(draft["inputs"][n]==receipt["inputs_after"][n] and
                  draft["imports"].get(item["path"])==item["sha256"],"Native evidence drift: "+n)
    p.require(set(receipt["uid_inputs"])=={n+".uid" for n in code} and
              all(draft["inputs"][n]==d for n,d in receipt["uid_inputs"].items()),"UID import evidence drift")
    # Preview is an explicit hypothetical composition and is never reported as a deployed approval.
    with patch.object(p,"active",return_value=True), patch.object(p,"approval",return_value=draft):
        prior=history.historical_m20_names(root)
        current=p.extend(root,prior); edges=p.m20.strict_literals(root/"game",current)
        res,raw=preset.split(current)
    manifest=(json.dumps(draft,indent=2,ensure_ascii=False,sort_keys=True)+"\n").encode()
    path,token,old=(p.SHARED_POLICY,"SHARED_APPROVAL","pending-shared-source-freeze") if a.stage==p.PHASE_SHARED else (p.POLICY,"APPROVAL","pending-native-import")
    pre=prior
    if a.stage==p.PHASE_FULL and (root/p.SHARED_POLICY).is_file():
        p.require(p.sha(p.regular(root,p.SHARED_POLICY))==p.SHARED_APPROVAL,"M21.0 predecessor changed")
        pre=sorted(set(prior)|set(p.read(root,p.SHARED_POLICY)["inputs"]))
    original=preset.PRESET.read_bytes();oldtext=original.decode("utf8")
    p.require(b"\r" not in original,"Unexpected preset line-ending change")
    pres,prraw=preset.split(pre)
    p.require(oldtext==preset.source_preset(oldtext,pres,prraw),"Preset is not exactly the approved previous stage")
    updated=preset.source_preset(oldtext,res,raw).encode()
    oldset=set(oldtext.splitlines());newset=set(updated.decode().splitlines())
    p.require(len(oldset-newset)==len(newset-oldset)==1 and (newset-oldset).pop().startswith("export_files="),
              "Expected one changed formal-resource row, not a packaging operation")
    summary=dict(scope=a.stage,reviewed_sha256=digest(manifest),expected_sources=len(expected),
              imported_images=len(pics),approved_revisions=len(a.revision),inherited=len(prior),
              current=len(current),listed_resources=len(res),listed_raw=len(raw),all_literal_edges=edges,
              classification="source allowlist only; no release, package or gameplay result",recorded=False)
    if a.record_verified_sha:
        p.require(a.record_verified_sha==digest(manifest),"Source differs from separately reviewed preview")
        f=root/path;module=root/"tools/m21_player_delta.py";src=module.read_bytes()
        before=(token+'="'+old+'"').encode();after=(token+'="'+a.record_verified_sha+'"').encode()
        p.require(src.count(before)==1 and not f.exists() and original==preset.PRESET.read_bytes(),
                  "Do not overwrite an approval or someone else's update")
        with f.open("xb") as out:out.write(manifest)
        module.write_bytes(src.replace(before,after));preset.PRESET.write_bytes(updated)
        summary["recorded"]=True
    print(json.dumps(summary,indent=2))
if __name__=="__main__":main()

