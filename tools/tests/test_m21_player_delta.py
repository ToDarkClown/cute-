"""Independent M21 source and native import denials; no game launch, export or player save."""
import hashlib,json,struct,sys,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"tools"))
import m20_player_delta as old
import m21_player_delta as new
import m16_player_delta as active

class M21Selection(unittest.TestCase):
    def test_intake_does_not_mistake_historical_green_for_current_m18(self):
        d=new.intake(ROOT);old_files=old.read(ROOT,d["historic_receipt"])["files"]
        self.assertEqual(old.sha(ROOT/d["historic_receipt"]),d["historic_receipt_sha256"])
        evo=old.pinned(ROOT,old.EV)["files"]
        self.assertEqual(len(evo),72)
        self.assertEqual((sum(n.endswith(".png") for n in d["upstream"]),
                          sum(n.endswith(".gd") for n in d["upstream"]),
                          sum(n.startswith("tools/") for n in d["upstream"])),(72,5,3))
        for n,x in d["upstream"].items():
            self.assertEqual(x["m20_receipt"],old_files[n],n)
            self.assertNotEqual(x["at_m21_intake"],x["m20_receipt"],n)
            if n in evo:
                self.assertEqual((x["at_m21_intake"],old.sha(ROOT/n)),(evo[n]["sha256"],)*2,n)

    def test_exact_selection_not_directory_prefix(self):
        images,names=new.expected(ROOT);origins,h=new.historical_art(ROOT)
        self.assertEqual((len(images),len(origins)),(83,80))
        self.assertEqual(set(origins.values())&{n for n in h if "/evo_" in n},
                         {n for n in h if "/evo_" in n and any("/"+s+"/" in n for s in new.STICK)})
        self.assertEqual(sum("/evo_" in n for n in origins),36)
        self.assertNotIn(new.NEON+"skins/m18_unrelated_neon/battle.png",images)
        self.assertNotIn(new.NEON+"icons/m18_finish_holo.png",images)
        self.assertNotIn(new.HOME+"unreviewed.png",images)
        self.assertFalse(any(n.startswith("tests/") for n in names))

    def test_two_approved_scopes_are_explicit_not_fallback_on_missing_asset(self):
        a,an,ac,_=new.selected(ROOT,new.PHASE_SHARED);b,bn,bc,_=new.selected(ROOT,new.PHASE_FULL)
        self.assertEqual((len(a),len(b),len(an),len(bn),len(ac),len(bc)),(81,83,164,172,1,3))
        self.assertEqual(b-a,{new.GIFT+"closed.png",new.GIFT+"ready.png"})
        self.assertEqual(bc-ac,{old.PREFIX+"m21/gift_rules.gd",old.PREFIX+"m21/online_gift.gd"})
        with self.assertRaisesRegex(ValueError,"Unrecognized"):new.selected(ROOT,"whatever-happens-to-exist")

    def test_followup_preserves_whole_signed_source_and_exact_scope(self):
        from copy import deepcopy
        base=new.read(ROOT,new.SHARED_POLICY);delta=new.verify_followup(ROOT)
        merged=new.followup_rows(base,delta)
        self.assertEqual(old.sha(ROOT/new.SHARED_POLICY),new.SHARED_APPROVAL)
        self.assertEqual(set(k for k in merged if merged[k]!=base[k]),{"runtime_scripts","revisions"})
        self.assertEqual({k for k in merged["revisions"] if merged["revisions"][k]!=base["revisions"][k]}, {new.FOLLOWUP_SCRIPT})
        self.assertEqual(merged["revisions"][new.FOLLOWUP_SCRIPT]["before"],
                         base["revisions"][new.FOLLOWUP_SCRIPT]["before"])
        # Preserve the exact pre-gift production identity even after a full-stage hot-path edit.
        n=new.FOLLOWUP_SCRIPT; signed_followup=merged["revisions"][n]["after"]
        self.assertEqual(signed_followup,"2f80762a7a5e99f57617d852dad381028a5a4b9f40eb51af6c0cebc9a2b68635")
        live=new.approval(ROOT)
        self.assertEqual(live["revisions"][n]["after"],old.sha(ROOT/"game"/n))
        if live["stage"]==new.PHASE_FULL:
            self.assertNotEqual(live["revisions"][n]["after"],signed_followup)
            self.assertEqual(live,new.gift_successor(merged,live))
        else:self.assertEqual(live,merged)
        self.assertEqual(merged["inputs"],base["inputs"])
        self.assertEqual(merged["imports"],base["imports"])
        for kind in ("extra","origin","closure","previous"):
            x=deepcopy(delta)
            if kind=="extra":x["revision"]["extra.gd"]={"before":"1"*64,"after":"2"*64}
            if kind=="origin":x["revision"][new.FOLLOWUP_SCRIPT]["before"]="f"*64
            if kind=="closure":x["runtime_scripts"]["after"]["count"]=605
            if kind=="previous":x["previous"]="e"*64
            with self.subTest(kind=kind),self.assertRaises(ValueError):new.followup_rows(base,x)

    def test_gift_transition_denies_hidden_replacements_even_with_self_consistent_new_hashes(self):
        from copy import deepcopy
        old_stage=new.followup_rows(new.read(ROOT,new.SHARED_POLICY),new.verify_followup(ROOT))
        full=deepcopy(old_stage);full["stage"]=new.PHASE_FULL
        images={new.GIFT+role+".png" for role in ("closed","ready")}
        code={old.PREFIX+"m21/"+role+".gd" for role in ("gift_rules","online_gift")}
        for n in images|code|{n+".import" for n in images}|{n+".uid" for n in code}:full["inputs"][n]="a"*64
        for n in images:
            rel=".godot/imported/"+Path(n).name+"-"+new._md5(("res://"+n).encode())+".ctex"
            full["imports"][rel]="b"*64
        full["runtime_scripts"]["count"]=608
        for n in (new.FOLLOWUP_SCRIPT,old.PREFIX+"economy/wallet.gd",old.PREFIX+"m14/save_store.gd"):
            full["revisions"][n]={"before":new.allowed_edits(ROOT)[n],"after":"c"*64}
        self.assertEqual(new.gift_successor(old_stage,full),full)
        for kind in ("formal-art","native","unrelated-script","missing-host","wrong-origin","wrong-count","extra"):
            x=deepcopy(full)
            if kind=="formal-art":x["inputs"][new.HONOR]="f"*64
            if kind=="native":x["imports"][next(iter(old_stage["imports"]))]="f"*64
            if kind=="unrelated-script":x["revisions"][old.PREFIX+"m19/honor_book.gd"]["after"]="e"*64
            if kind=="missing-host":x["revisions"].pop(old.PREFIX+"economy/wallet.gd")
            if kind=="wrong-origin":x["revisions"][new.FOLLOWUP_SCRIPT]["before"]="0"*64
            if kind=="wrong-count":x["runtime_scripts"]["count"]=609
            if kind=="extra":x["inputs"][new.GIFT+"unknown.png"]="1"*64
            with self.subTest(kind=kind),self.assertRaises(ValueError):new.gift_successor(old_stage,x)

    def test_gift_source_roles_and_true_transparent_renditions_not_substitutable(self):
        from copy import deepcopy
        import m21_review_art as art
        full=new.read(ROOT,new.ART_MANIFEST);pics=new.expected(ROOT)[0]
        keys=[new.GIFT+k+".png" for k in ("closed","ready")]
        self.assertEqual({k:full["images"][new.GIFT+k+".png"]["sha256"] for k in art.GIFT_OUTPUTS},art.GIFT_OUTPUTS)
        for n in keys:
            row=full["images"][n];name=Path(n).stem
            self.assertEqual(row["source_sha256"],art.GIFT_INPUTS[name])
            self.assertEqual(new.original_png(ROOT/row["source"],True),(1254,1254))
            self.assertEqual(new.original_png(ROOT/"game"/n,True),(192,256))
            self.assertNotEqual(row["source_sha256"],row["sha256"])
        swapped=deepcopy(full)
        a,b=(swapped["images"][k] for k in keys)
        # Even a byte-valid, hash-consistent source PNG for the other role is not applicable.
        for field in ("source","source_sha256"):a[field],b[field]=b[field],a[field]
        with self.assertRaisesRegex(ValueError,"original gift role"):
            new.audit_rows(ROOT,pics,swapped)

    def test_joint_identity_includes_originals_not_screenshots(self):
        import m21_joint_acceptance as joint
        from unittest.mock import patch
        with tempfile.TemporaryDirectory() as t:
            r=Path(t)
            auth="design/garden-guard/m21/M21-\u6700\u7ec8\u6388\u6743\u5b9e\u65bd\u539f\u6587.txt"
            orig="design/garden-guard/m21/art_source/honor/cabinet_original.png"
            derived="game/assets/original.png"
            capture="design/garden-guard/m21/evidence/just-a-screen.png"
            for n in (auth,orig,derived,capture,new.SHARED_POLICY,new.SHARED_ART):
                f=r/n;f.parent.mkdir(parents=True,exist_ok=True);f.write_bytes(n.encode())
            names=(capture+"\0"+new.SHARED_POLICY+"\0").encode("utf8")
            def git(*args):return names if args[0]=="ls-files" else b"example\n"
            with patch.object(joint,"ROOT",r),patch.object(joint,"git",side_effect=git),\
                    patch.object(new,"historical_art",return_value=({"new":"assets/original.png"},{})):
                a=joint.identity()
                self.assertIn(auth,a["files"]);self.assertIn(orig,a["files"]);self.assertIn(derived,a["files"])
                self.assertNotIn(capture,a["files"])
                (r/capture).write_bytes(b"changed screenshot")
                self.assertEqual(a["sha256"],joint.identity()["sha256"])
                (r/orig).write_bytes(b"changed original")
                self.assertNotEqual(a["sha256"],joint.identity()["sha256"])

    def test_all_runtime_scripts_fail_on_unsanctioned_edit_or_extra_helper(self):
        with tempfile.TemporaryDirectory() as t:
            g=Path(t);f=g/"scripts/road.gd";f.parent.mkdir();f.write_bytes(b"original")
            n="scripts/road.gd";before={n:old.sha(f)}
            self.assertEqual(new.code_inventory(g,before,{},set())["count"],1)
            f.write_bytes(b"edited")
            with self.assertRaisesRegex(ValueError,"Unapproved change"):new.code_inventory(g,before,{},set())
            delta={n:{"before":before[n],"after":old.sha(f)}}
            self.assertEqual(new.code_inventory(g,before,delta,set())["count"],1)
            (g/"scripts/extra.gd").write_text("extends Node","utf8")
            with self.assertRaisesRegex(ValueError,"Unregistered"):new.code_inventory(g,before,delta,set())

    def test_new_namespace_refuses_unregistered_even_when_not_referenced(self):
        with tempfile.TemporaryDirectory() as t:
            game=Path(t);g=game/"assets/m21/gift";g.mkdir(parents=True)
            file=g/"closed.png";file.write_bytes(b"illustration");expected={"assets/m21/gift/closed.png"}
            new.check_new_namespace(game,expected)
            extra=g/"hidden.png";extra.write_bytes(b"not reviewed")
            with self.assertRaisesRegex(ValueError,"Unregistered"):new.check_new_namespace(game,expected)
            extra.unlink();file.unlink()
            with self.assertRaisesRegex(ValueError,"missing"):new.check_new_namespace(game,expected)

    def test_latest_approval_and_formal_projection(self):
        d=new.approval(ROOT);prior=active.historical_m20_names(ROOT);current=active.current_names(ROOT)
        self.assertEqual((len(prior),old.namesig(prior)),(8256,new.M20_NAME_SHA))
        self.assertEqual(set(current)-set(prior),new.selected(ROOT,d["stage"])[1])
        self.assertFalse(set(prior)-set(current))
        self.assertEqual(len(d["imports"]),len(new.selected(ROOT,d["stage"])[0]))
        art,errors=new.art_registration(ROOT)
        self.assertFalse(errors)
        self.assertEqual(set(art),new.selected(ROOT,d["stage"])[0])
        actual=old.strict_literals(ROOT/"game",current)
        self.assertGreater(actual,0)

    def test_denies_wrong_revision_origin_added_key_and_tamper(self):
        a,b,c="1"*64,"2"*64,"3"*64
        r={"x.gd":{"before":a,"after":b}}
        self.assertEqual(new.reverse_rows({"x.gd":b},r,{"x.gd":a}),{"x.gd":a})
        for live,allowed in (({"x.gd":c},{"x.gd":a}),({"x.gd":b},{"x.gd":c}),({"x.gd":b},{})):
            with self.subTest(live=live,allow=allowed),self.assertRaises(ValueError):
                new.reverse_rows(live,r,allowed)

    def test_denies_absent_wrong_remap_stale_native_and_mutated_image(self):
        # Synthetic fixture tests validation branches. Not an actual Godot import.
        with tempfile.TemporaryDirectory() as t:
            game=Path(t);n="test.png";uri="res://"+n
            p=game/n;r=game/(".godot/imported/"+n+"-"+new._md5(uri.encode())+".ctex")
            r.parent.mkdir(parents=True);p.write_bytes(b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR"+struct.pack(">II",3,5)+b"X"*16)
            native=b"GST2"+b"\0"*4+struct.pack("<II",3,5)+b"X"*16;r.write_bytes(native)
            side=game/(n+".import");rel=r.relative_to(game).as_posix()
            text='importer="texture"\ntype="CompressedTexture2D"\nuid="uid://abc"\npath="res://'+rel+'"\nsource_file="'+uri+'"\ndest_files=["res://'+rel+'"]\n[params]\n'
            side.write_text(text,"ascii");stamp=r.with_suffix(".md5")
            stamp.write_text('source_md5="'+new._md5(p.read_bytes())+'"\ndest_md5="'+new._md5(native)+'"\n',"ascii")
            self.assertEqual(new.native_texture(game,n),(rel,hashlib.sha256(native).hexdigest()))
            with self.assertRaisesRegex(ValueError,"Missing"):
                new.native_texture(game,"absent.png")
            side.write_text(text.replace(uri,'res://fake.png'),"ascii")
            with self.assertRaisesRegex(ValueError,"remap"):new.native_texture(game,n)
            side.write_text(text,"ascii");r.write_bytes(native+b"bad")
            with self.assertRaisesRegex(ValueError,"Stale native"):new.native_texture(game,n)
            r.write_bytes(native);p.write_bytes(p.read_bytes()+b"same size header different art")
            with self.assertRaisesRegex(ValueError,"Stale native"):new.native_texture(game,n)
            for name in ("../outside.png","assets/unlisted*.png","res://hack.png"):
                with self.assertRaises(ValueError):new.regular(game,name)

if __name__=="__main__":unittest.main()

