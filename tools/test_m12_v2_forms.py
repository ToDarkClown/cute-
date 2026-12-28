"""Real-image M12 V2 acceptance and rejection cases, no Godot and no user profile."""
import copy,io,json,sys,unittest
from pathlib import Path
from unittest.mock import patch
import m12_v2_asset_guard as gate
from m8_asset_guard import AssetGuardError

class CurrentRevision(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.actual,cls.images=gate.build()
        cls.index=gate.source_index(gate.ROOT)

    def test_live_all_12_hd_and_all_64_actions(self):
        passed=gate.verify()
        self.assertEqual((passed['forms'],passed['hd_portraits'],passed['atlases'],len(passed['images'])),(12,12,64,76))
        self.assertEqual(len(set(passed['images'].values())),76)

    def test_protected_original_generations(self):
        old=gate.original_registration(gate.ROOT)
        self.assertEqual((old['forms'],old['atlases'],old['manifest_sha256']),(16,80,'8c2f5ce8612f20d2f5ee507924796bb642e3894e7c2880d69f54912f0bf4f44c'))
        self.assertFalse(set(old['images']) & set(self.images))
        self.assertTrue(all('bell_' not in p for p in self.images))
        self.assertTrue(all(f['tier'] in (1,2) for f in self.actual['forms'].values()))
        self.assertEqual(sum(k.startswith('fog_') for k in self.actual['forms']),4)

    def test_source_and_result_integrity_fail_closed(self):
        realread=gate.read
        keys=('approved_portrait','approved_sprite','approved_original','portrait_texture')
        f=self.actual['forms']['fog_runner:2']
        for k in keys:
            target=f[k] if k!='portrait_texture' else 'game/'+f[k][6:]
            def tamper(root,p):
                raw=realread(root,p)
                return raw[:-1]+bytes([raw[-1]^1]) if p==target else raw
            with self.subTest(key=k), patch.object(gate,'read',side_effect=tamper):
                with self.assertRaises(AssetGuardError):gate.build()

    def test_other_fog_variant_cannot_replace_C(self):
        def foreign(root,p):
            raw=gate_read(root,p)
            if p!=gate.DIR+'contrib/spirit.json':return raw
            doc=json.loads(raw);f=doc['forms']['fog_runner:2']
            f['approved_portrait']=self.actual['forms']['fog_runner:2']['approved_portrait'].replace('spirit_fog','lotus_fog')
            return json.dumps(doc).encode()
        gate_read=gate.read
        with patch.object(gate,'read',side_effect=foreign):
            with self.assertRaises(AssetGuardError):gate.build()

    def test_source_facing_and_waveforms(self):
        for k,f in self.actual['forms'].items():
            self.assertIs(type(f['native_right']),bool,k)
            self.assertEqual(f['foot_anchor'],[64,116],k)
            self.assertEqual(f['approved_portrait_sha256'],f['portrait_texture_sha256'],k)
            self.assertEqual(self.index[f['approved_sprite']],f['approved_sprite_sha256'],k)
            if k.startswith('bigmouth_'):self.assertEqual(set(f['clips']),set(gate.POSES)|set(gate.EXTRAS))
if __name__=='__main__':unittest.main()
