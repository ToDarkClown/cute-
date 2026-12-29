import fnmatch
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from license_registry import (  # noqa: E402
    PRESET_PATH,
    ROOT,
    check_staged,
    load_manifest,
    stage_licenses,
    validate_manifest,
)


class LicenseRegistryTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.manifest = load_manifest()
        cls.report = validate_manifest(cls.manifest)

    def test_manifest_is_structurally_valid(self):
        self.assertEqual([], self.report['errors'])
        self.assertEqual(len({c['id'] for c in self.manifest['components']}), self.report['components'])
        self.assertEqual(0, self.report['blockers'])

    def test_optional_music_with_source_requires_godot_import(self):
        source = ROOT / 'game/assets/audio/music/sweet_shade_in_summer_noon.mp3'
        sidecar = source.with_suffix('.mp3.import')
        real_is_file = Path.is_file

        def source_without_import(path):
            if path == source:
                return True
            if path == sidecar:
                return False
            return real_is_file(path)

        with patch.object(Path, 'is_file', source_without_import):
            report = validate_manifest(self.manifest)
        self.assertTrue(any('run Godot import for optional audio' in error for error in report['errors']))

    def test_every_in_pck_license_is_exported(self):
        patterns = self.report['export_patterns']
        self.assertIn('assets/fonts/OFL.txt', patterns)
        for component in self.manifest['components']:
            pck = component.get('pck_path')
            if pck:
                self.assertTrue(
                    any(fnmatch.fnmatchcase(pck, pattern) for pattern in patterns),
                    f"{component['id']} missing from include_filter",
                )

    def test_notices_mention_every_cleared_component(self):
        notices = (ROOT / 'THIRD-PARTY-NOTICES.txt').read_text('utf8')
        for component in self.manifest['components']:
            token = component['name'].split('（')[0].split('—')[0].strip()
            self.assertIn(token, notices)

    def test_strict_staging_allows_cleared_manifest(self):
        with tempfile.TemporaryDirectory() as folder:
            output = Path(folder) / 'release'
            result = stage_licenses(output)
            self.assertEqual(len({c['id'] for c in self.manifest['components']}), result['components'])
            for track in (23973, 24095, 23958):
                self.assertTrue((output / 'licenses' / f'OpenTracks-{track}.md').exists())
            self.assertTrue((output / 'licenses' / 'OpenTracks-24105.md').exists())
            self.assertTrue((output / 'licenses' / 'OpenTracks-24146.md').exists())
            self.assertTrue((output / 'licenses' / 'OpenTracks-Becoming.md').exists())
            self.assertTrue((output / 'THIRD-PARTY-NOTICES.txt').exists())
            self.assertTrue((output / 'THIRD-PARTY-REFERENCES.md').exists())
            self.assertTrue((output / 'licenses' / 'COMPONENTS.txt').exists())
            self.assertTrue((output / 'licenses' / 'Kokoro-Apache-2.0.txt').exists())
            self.assertFalse((output / 'licenses' / 'UNRESOLVED-RIGHTS.md').exists())
            self.assertFalse((output / 'licenses' / 'manifest.json').exists())
            self.assertTrue(check_staged(output, commercial=True)['ok'])

    def test_commercial_staging_rejects_unresolved_file(self):
        with tempfile.TemporaryDirectory() as folder:
            output = Path(folder) / 'release'
            stage_licenses(output)
            (output / 'licenses' / 'UNRESOLVED-RIGHTS.md').write_text('test', 'utf8')
            report = check_staged(output, commercial=True)
            self.assertFalse(report['ok'])
            self.assertTrue(any('UNRESOLVED-RIGHTS' in error for error in report['errors']))

    def test_pinhead_archived_and_pck_copies_match(self):
        component = next(c for c in self.manifest['components'] if c['id'] == 'pinhead')
        archived = (ROOT / component['license_file']).read_bytes()
        in_pck = (ROOT / 'game' / component['pck_path']).read_bytes()
        self.assertEqual(archived, in_pck)

    def test_export_preset_keeps_notice_filters(self):
        preset = PRESET_PATH.read_text('utf8')
        self.assertIn('scripts/garden_guard/GODOT-SLOT-MACHINE-LICENSE.txt', preset)
        self.assertIn('scripts/garden_guard/PINHEAD-LICENSE.txt', preset)
        self.assertIn('assets/garden_guard_s5_typing/KUROCAT-LICENSE.txt', preset)
        exclude = next(line for line in preset.splitlines() if line.startswith('exclude_filter='))
        self.assertNotIn('assets/audio/music/sweet_shade_in_summer_noon.mp3', exclude)
        self.assertIn('data/opentracks_terms.txt', self.report['export_patterns'])


if __name__ == '__main__':
    unittest.main()
