"""Mutation tests of the actual formal whitelist; no regeneration, exports or Godot."""
import sys
from pathlib import Path
from unittest import TestCase
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools'))
import check_m15_formal as gate

class FormalGateMutation(TestCase):
    @classmethod
    def setUpClass(cls):
        cls.rows=(ROOT/'tools/policy_m15_player_inputs.txt').read_text('utf8').splitlines()
        cls.names=set(cls.rows)
        cls.active_names=set(gate.m16.current_names(ROOT))
        cls.preset=(ROOT/'game/export_presets.cfg').read_text('utf8')
        cls.loader=(ROOT/'game/scripts/garden_guard/m14/resource_catalog.gd').read_text('utf8')
        cls.entry=(ROOT/'game/scripts/garden_guard/campaign.gd').read_text('utf8')
    def test_reconstructed_exact_historical_provenance(self):
        self.assertEqual(self.names,gate.positive_names(self.rows))
        self.assertEqual(gate.namesig((self.names-gate.DELTA)|{gate.HIST}),gate.OLD_POSITIVE_NAMES)
    def test_unapproved_same_cardinality(self):
        with self.assertRaises(ValueError):gate.positive_names([s if s!=gate.GATE else 'scripts/garden_guard/bypass.gd' for s in self.rows])
    def test_duplicate_and_case_alias(self):
        for extra in (self.rows[0],self.rows[0].upper()):
            with self.assertRaises(ValueError):gate.positive_names(self.rows+[extra])
    def test_debug_scene_not_selectable(self):
        with self.assertRaises(ValueError):gate.positive_names(self.rows+[gate.HIST])
    def test_preset_actual_passes(self):
        selected,raw=gate.preset_matches(self.preset,self.active_names)
        self.assertIn(gate.GATE,selected);self.assertIn(gate.TERMS,raw)
    def test_extra_loose_include_not_admitted(self):
        with self.assertRaises(ValueError):gate.preset_matches(self.preset.replace('include_filter="','include_filter="assets/*,',1),self.active_names)
    def test_dropped_imported_gate_is_rejected(self):
        with self.assertRaises(ValueError):gate.preset_matches(self.preset.replace('"res://'+gate.GATE+'"','"res://scripts/garden_guard/unreviewed.gd"',1),self.active_names)
    def test_live_formal_and_candidate_have_independent_guards(self):
        gate.active_loaders(self.loader,self.entry)
        for edit in ('_verify_formal_package(v) if', 'OS.has_feature("template")', 'stamp.SIZE,stamp.SHA', 'if not Deployment.BUILT:'):
            self.assertIn(edit,self.loader)
            with self.assertRaises(ValueError):gate.active_loaders(self.loader.replace(edit,edit+'changed',1),self.entry)
    def test_entry_must_activate_guard(self):
        with self.assertRaises(ValueError):gate.active_loaders(self.loader,self.entry.replace('Engine.set_meta("garden_guard_player",true)','pass'))

class WitnessGeneration(TestCase):
    def test_formal_tree_cannot_borrow_archived_witnesses(self):
        import test_m14_asset_registration as archived
        case=archived.M14Registration('test_exact_independent_asset');case.setUp()
        self.addCleanup(case.doCleanups)
        self.assertFalse(case.verify()[-1])
        case.write('game/project.godot',b'[application]\nrun/main_scene="res://scenes/garden_guard/campaign.tscn"\n')
        approved,exceptions,errors=case.verify()
        self.assertFalse(approved);self.assertFalse(exceptions);self.assertTrue(errors)
        for suffix,data in [('allowlist',case.allow),('provenance',case.prov)]:
            case.write_json('design/garden-guard/m15/evidence/resources/M15-resource-'+suffix+'.json',data)
        self.assertFalse(case.verify()[-1])
        case.prov['sources'][archived.reg.PREFIX+archived.NAME]['file']='game/tests/other.svg'
        case.write_json('design/garden-guard/m15/evidence/resources/M15-resource-provenance.json',case.prov)
        case.reject('independent prior approval')

