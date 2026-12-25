"""Source-art regressions: the body measure must not come from a canvas bbox."""
import importlib.util
import math
from pathlib import Path
import unittest

PATH=Path(__file__).resolve().parents[1]/'measure_m45_v5_guard_body.py'
spec=importlib.util.spec_from_file_location('guard_body_probe',PATH)
M=importlib.util.module_from_spec(spec)
spec.loader.exec_module(M)

class GuardBodyTest(unittest.TestCase):
    def test_measurement_uses_opaque_main_component(self):
        rows=[bytearray(12*4) for _ in range(8)]
        for y in range(2,5):
            for x in range(3,7): rows[y][4*x+3]=255
        for x in range(12): rows[5][4*x+3]=95
        rows[0][3]=255
        self.assertEqual(M.primary_component(rows,(0,0,12,8)),(12,[3,2,7,5]))

    def test_current_original_art_reproduces_calibration(self):
        saved=M.json.loads(M.PROFILE.read_text(encoding='utf8'))
        actual=M.measure()
        self.assertEqual(actual,saved)
        self.assertEqual(saved['tier_scale'],[1,1.08,1.15])
        ref=saved['actors']['deepseek']
        self.assertEqual(ref['ratio'],1)
        for actor,r in saved['actors'].items():
            with self.subTest(actor=actor):
                self.assertGreater(r['frames'],0)
                self.assertLessEqual(abs(r['after_equivalent_px']/ref['before_equivalent_px']-1),.10)
                self.assertAlmostEqual(r['ratio']*r['before_equivalent_px'],r['after_equivalent_px'],places=2)
                for t in (1,2):
                    self.assertGreaterEqual(r['area']*(r['ratio']*saved['tier_scale'][t])**2,r['area']*r['ratio']**2)

