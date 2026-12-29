"""Independent M14 registry/stage negative tests in tiny isolated fixtures."""
import json
import shutil
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import m14_asset_registration as reg
import m9_art_policy as m9
from m14_deployment_stamp import stage_stamp
from m14_pck_inventory import directory
from m14_verify_final_candidate import verify_deployed_media
from test_m14_candidate_tools import fixture

ROOT=Path(__file__).resolve().parents[2]
NAME="m9_fire/fire_atlas.svg"
SOURCE="tests/"+NAME
DEST=reg.PREFIX[6:]+NAME

class M14Registration(unittest.TestCase):
    def write(self,path,data):
        p=self.root/path
        p.parent.mkdir(parents=True,exist_ok=True)
        p.write_bytes(data)
    def write_json(self,path,data):
        self.write(path,json.dumps(data,sort_keys=True).encode())
    def row(self,path,kind):
        data=(self.root/"game"/path).read_bytes()
        return dict(path="res://"+path,kind=kind,bytes=len(data),sha256=reg.sha(data))
    def seal(self):
        # Recompute ONLY the candidate's self-asserted records, not the old approvals.
        image=self.row(DEST,"effect-resource")
        self.write_json("game/"+reg.INDEX,dict(schema="garden-guard.player-resources/1",
                                              runtime={NAME:image}))
        index=(self.root/"game"/reg.INDEX).read_bytes()
        self.write("game/"+reg.RESOURCE_STAMP,
                   ('extends RefCounted\nconst SIZE := %d\nconst SHA := "%s"\n'%(len(index),reg.sha(index))).encode())
        side=self.row(DEST+".import","import")
        text=(self.root/"game"/(DEST+".import")).read_text("utf8")
        side.update(uid=text.split('uid="',1)[1].split('"',1)[0],
                    params_sha256=reg.sha(text[text.index("[params]"):].encode()))
        self.allow=dict(schema="m14.release-resource-inputs/1",
                        files=[image]+[self.row(s,"signed") for s in
                                      (reg.INDEX,reg.RESOURCE_STAMP,reg.DEPLOYMENT_STAMP,reg.CATALOG)],
                        import_inputs=[side])
        self.prov=dict(schema="m14.development-resource-disposition/1",
                       sources={image["path"]:dict(file="game/"+SOURCE,sha256=image["sha256"])})
        self.write_json(reg.REVIEW+"M14-resource-allowlist.json",self.allow)
        self.write_json(reg.REVIEW+"M14-resource-provenance.json",self.prov)
    def setUp(self):
        t=tempfile.TemporaryDirectory()
        self.addCleanup(t.cleanup)
        self.root=Path(t.name)
        for name in (SOURCE,SOURCE+".import",DEST,DEST+".import",reg.CATALOG,reg.DEPLOYMENT_STAMP):
            self.write("game/"+name,(ROOT/"game"/name).read_bytes())
        count=patch.object(reg,"EXPECTED_KINDS",{"effect-resource":1})
        count.start()
        self.addCleanup(count.stop)
        sealed=patch.object(reg,"EXPECTED_IMAGE_SET_SHA",reg.image_set_sha({DEST:m9.ART_HASH}))
        sealed.start()
        self.addCleanup(sealed.stop)
        self.seal()
    def verify(self):
        return reg.registration(self.root,{SOURCE:m9.ART_HASH})
    def reject(self,fragment):
        a,s,e=self.verify()
        self.assertFalse(a)
        self.assertFalse(s)
        self.assertTrue(any(fragment in msg for msg in e),e)
    def test_exact_independent_asset(self):
        a,s,e=self.verify()
        self.assertEqual(a,{DEST:m9.ART_HASH})
        self.assertEqual(s,{(reg.CATALOG,reg.DEPLOYED)})
        self.assertFalse(e)
    def test_same_count_but_different_approved_set_is_not_accepted(self):
        with patch.object(reg,"EXPECTED_IMAGE_SET_SHA",reg.image_set_sha(
                {"data/m14/runtime/another.svg":m9.ART_HASH})):
            self.reject("exact approved image set changed")
    def test_no_prior_approval(self):
        a,s,e=reg.registration(self.root,{})
        self.assertFalse(a)
        self.assertTrue(e)
    def test_self_sealed_forged_image_even_if_source_also_changed(self):
        # A new "approved" index, witnesses and bytes are NOT an old approval.
        b=(self.root/"game"/SOURCE).read_bytes()+b" "
        self.write("game/"+SOURCE,b)
        self.write("game/"+DEST,b)
        self.seal()
        self.reject("independent prior approval")
    def test_self_sealed_changed_import_options(self):
        p=self.root/"game"/(DEST+".import")
        p.write_bytes(p.read_bytes()+b"\nextra_import_option=true\n")
        self.seal()
        self.reject("importer differs")
    def test_wrong_original_binding(self):
        self.prov["sources"][reg.PREFIX+NAME]["file"]="game/tests/other.svg"
        self.write_json(reg.REVIEW+"M14-resource-provenance.json",self.prov)
        self.reject("independent prior approval")
    def test_extra_media(self):
        self.write("game/data/m14/unregistered.svg",b"<svg/>")
        self.reject("undeclared/missing")
    def test_duplicate_manifest_entry(self):
        self.allow["files"].append(self.allow["files"][0])
        self.write_json(reg.REVIEW+"M14-resource-allowlist.json",self.allow)
        self.reject("duplicate media path")
    def test_source_only_must_not_have_fake_generated_file(self):
        self.write("game/"+reg.DEPLOYED[6:],b"{}")
        self.reject("source checkout must not")
    def test_self_sealed_wrong_source_template(self):
        p=self.root/"game"/reg.DEPLOYMENT_STAMP
        p.write_bytes(p.read_bytes().replace(b"false",b"true"))
        self.seal()
        self.reject("source-only deployment template")
    def test_self_sealed_changed_deployment_guard(self):
        p=self.root/"game"/reg.CATALOG
        p.write_bytes(p.read_bytes().replace(b"if not Deployment.BUILT:",b"if false:"))
        self.seal()
        self.reject("validation branch changed")
    def test_missing_required_source_template(self):
        (self.root/"game"/reg.DEPLOYMENT_STAMP).unlink()
        self.reject("Missing path")
    def test_old_fixture_has_no_candidate(self):
        with tempfile.TemporaryDirectory() as old:
            self.assertEqual(reg.registration(Path(old),{}),({},set(),[]))

class ActualDeploymentGate(unittest.TestCase):
    def setUp(self):
        t=tempfile.TemporaryDirectory()
        self.addCleanup(t.cleanup)
        root=Path(t.name)
        self.stage=root/"cold"
        self.stage.mkdir()
        (self.stage/"project.godot").write_text("[application]\n","utf8")
        self.payload="data/m14/runtime/business.json"
        self.media="data/m14/runtime/fixture.svg"
        self.remap=".godot/imported/fixture.svg-"+("0"*32)+".ctex"
        # Self-contained parser/stage unit fixture: synthetic source+remap+target,
        # never a release input or claim that Godot imported this sample.
        # Real importer bytes are verified separately in the native engineering gate.
        for name in (self.payload,self.media,self.remap,"data/m14/index.json",reg.DEPLOYMENT_STAMP):
            (self.stage/name).parent.mkdir(parents=True,exist_ok=True)
        (self.stage/self.payload).write_bytes(b'{"business":1}')
        (self.stage/self.media).write_bytes(b'<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"/>')
        (self.stage/(self.media+".import")).write_text('[remap]\npath="res://'+self.remap+'"\n[deps]\nsource_file="res://'+self.media+'"\n',"utf8")
        (self.stage/self.remap).write_bytes(b"test fixture imported media payload")
        (self.stage/"data/m14/index.json").write_text(json.dumps(
            {"runtime":{"sample":{"path":"res://"+self.payload},"image":{"path":"res://"+self.media}}}),"utf8")
        self.identity=stage_stamp(self.stage,write=True)
        self.pack=root/"stage.pck"
        self.entries={k:(self.stage/k).read_bytes() for k in (reg.DEPLOYED[6:],self.payload,self.remap)}
    def check(self,entries):
        fixture(self.pack,entries)
        return verify_deployed_media(self.stage,self.pack,directory(self.pack,True))
    def test_real_recomputed_stage_matches_pack(self):
        self.assertEqual(self.check(self.entries),self.identity)
        self.assertEqual(self.identity["imported_logical_resources"],1)
        self.assertEqual(self.identity["actual_packed_items"],2)
    def test_raw_only_stage_is_rejected(self):
        (self.stage/"data/m14/index.json").write_text(json.dumps(
            {"runtime":{"sample":{"path":"res://"+self.payload}}}),"utf8")
        with self.assertRaisesRegex(ValueError,"No imported deployment media"):
            stage_stamp(self.stage,write=True)
    def test_missing_import_remap_and_target_are_rejected(self):
        side=self.stage/(self.media+".import")
        original=side.read_bytes()
        side.unlink()
        with self.assertRaisesRegex(ValueError,"missing required registered asset"):
            stage_stamp(self.stage,write=True)
        side.write_bytes(original)
        (self.stage/self.remap).unlink()
        with self.assertRaisesRegex(ValueError,"missing required registered asset"):
            stage_stamp(self.stage,write=True)
    def test_changed_imported_media_is_rejected_inside_pck(self):
        with self.assertRaisesRegex(ValueError,"payload differs"):
            self.check(self.entries|{self.remap:b"not the registered imported payload"})
    def test_changed_payload_inside_valid_pck(self):
        with self.assertRaisesRegex(ValueError,"payload differs"):
            self.check(self.entries|{self.payload:b'{"business":2}'})
    def test_forged_deployment_manifest_inside_valid_pck(self):
        with self.assertRaisesRegex(ValueError,"manifest differs"):
            self.check(self.entries|{reg.DEPLOYED[6:]:b"{}"})
    def test_missing_payload_inside_valid_pck(self):
        with self.assertRaisesRegex(ValueError,"payload differs"):
            self.check({reg.DEPLOYED[6:]:self.entries[reg.DEPLOYED[6:]]})
    def test_staged_manifest_stamp_tampering(self):
        (self.stage/reg.DEPLOYMENT_STAMP).write_text("not the staged stamp","utf8")
        with self.assertRaises(ValueError):
            self.check(self.entries)

if __name__=="__main__":unittest.main()
