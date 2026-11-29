import sys
import tempfile
import unittest
from fnmatch import fnmatchcase
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from s5_sky_notices import IN_GAME, NOTICE_FILES, ROOT, stage_notices


class RadishSkyNoticeTests(unittest.TestCase):
    def test_windows_export_manifest_includes_notice(self):
        preset = (ROOT / 'game/export_presets.cfg').read_text('utf8')
        statement = next(line for line in preset.splitlines() if line.startswith('include_filter='))
        patterns = statement.split('"')[1].split(',')
        self.assertTrue(any(fnmatchcase(IN_GAME.as_posix(), pattern) for pattern in patterns))
        self.assertIn('assets/fonts/OFL.txt', patterns)

    def test_release_staging_preserves_notice_bytes(self):
        with tempfile.TemporaryDirectory() as folder:
            output = Path(folder)
            stage_notices(output)
            for source, destination in NOTICE_FILES.items():
                self.assertEqual((ROOT / source).read_bytes(), (output / destination).read_bytes())
