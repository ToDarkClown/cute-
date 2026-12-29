"""M15 tests use synthetic path strings, no real files/audio/engine or release package."""
import json
import sys
import unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import opentracks_release as p

def fixture(paths, include=None, mode="resources"):
    return ('[preset.0]\nname="Windows"\nexport_filter='+json.dumps(mode)
            +'\nexport_files=PackedStringArray('+', '.join(json.dumps(x) for x in paths)+')\n'
            +'include_filter="'+(p.TERMS if include is None else include)+'"\n'
            +'exclude_filter="tests/*"\n[preset.0.options]\n')

class FormalMusicSelection(unittest.TestCase):
    def setUp(self):
        self.names={'audio/a.mp3','audio/b.mp3'}
        self.selected=['res://'+s for s in sorted(self.names|{p.GATE})]
    def errors(self, t):return p.music_preset_errors(t,self.names)
    def test_exact(self):self.assertEqual([],self.errors(fixture(self.selected)))
    def test_loss_of_one_song_is_not_fixed_by_second_preset(self):
        t=fixture(self.selected[1:])+fixture(self.selected).replace('preset.0','preset.1')
        self.assertTrue(any('not selected' in x for x in self.errors(t)))
    def test_missing_gate(self):
        self.assertTrue(self.errors(fixture(['res://'+s for s in self.names])))
    def test_no_raw_music_loose(self):
        for tail in ('audio/a.mp3','x.mp3str','x.import'):
            with self.subTest(tail=tail):self.assertTrue(self.errors(fixture(self.selected,p.TERMS+','+tail)))
    def test_malformed_paths_and_wildcards(self):
        for x in ('res://','audio/a.mp3','res://a/../b','res://*.mp3','res:///abs','res://a\\b','res://x:y'):
            with self.subTest(x=x):self.assertTrue(self.errors(fixture(self.selected+[x])))
    def test_duplicate_key_or_case_alias(self):
        x=fixture(self.selected)
        self.assertTrue(self.errors(x.replace('export_files=','export_files=PackedStringArray()\nexport_files=')))
        self.assertTrue(self.errors(fixture(self.selected+[self.selected[0].upper().replace('RES://','res://')])))
    def test_no_wildcard_raw(self):
        for x in ('*.json','assets/*','data/??'):
            self.assertTrue(self.errors(fixture(self.selected,p.TERMS+','+x)))
    def test_bad_mode_or_no_terms(self):
        self.assertTrue(self.errors(fixture(self.selected,mode='unknown')))
        self.assertTrue(self.errors(fixture(self.selected,include='data/other.txt')))
    def test_legacy_historical_preset(self):
        self.assertEqual([],self.errors(fixture([],mode="all_resources")))

