import hashlib
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import opentracks_release as music
import license_registry as licenses


class MusicTests(unittest.TestCase):
    def test_policy_and_wildcard_exclusions(self):
        manifest = licenses.load_manifest()
        self.assertEqual([], music.problems(manifest))
        self.assertEqual(11, len(music.tracks()))
        with patch.object(music, "filters", return_value=["assets/audio/music/*.mp3", music.TERMS]):
            self.assertTrue(any("export exclusion" in x for x in music.problems(manifest)))
        with patch.object(music, "tracks", return_value=music.tracks()[1:]):
            self.assertIn("OpenTracks registry mismatch", music.problems(manifest))

    def test_smoke_receipt_isolated(self):
        with self.assertRaises(ValueError):
            music.seed_smoke_receipt(music.ROOT / "GardenGuardS1")
        with tempfile.TemporaryDirectory(dir=music.ROOT / "tmp") as temp:
            profile = Path(temp) / "GardenGuardS1"
            music.seed_smoke_receipt(profile)
            self.assertEqual(64, len((profile / "audio_terms.sha256").read_text()))
            with self.assertRaises(FileExistsError):
                music.seed_smoke_receipt(profile)

    def test_terms_tamper(self):
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp)
            licenses.stage_licenses(output)
            (output / "AUDIO-TERMS.txt").write_bytes(b"")
            (output / "licenses/OpenTracks-21845.md").write_bytes(b"changed")
            (output / "loose.mp3").write_bytes(b"fixture")
            errors = licenses.check_staged(output)["errors"]
            for reason in ("terms missing", "music license differs", "loose soundtrack"):
                self.assertTrue(any(reason in x for x in errors))

    def test_stream_audit(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(music, "GAME", Path(tmp)):
            path = "song.mp3"
            source = b"test content"
            (Path(tmp) / path).write_bytes(source)
            row = dict(file="res://" + path, sha256=hashlib.sha256(source).hexdigest())
            side = path + ".import"
            target = ".godot/imported/song.mp3-id.mp3str"
            files = {side: f'path="res://{target}"'.encode(), target: b"RSRC" + source}
            def audit(items):
                return music.audit_music(items, items.__getitem__, [row])
            self.assertEqual([], audit(files))
            for bad in [{}, {side: files[side]}, files | {path: source},
                        files | {target: b"RSRCwrong"}, files | {"extra.mp3str": source}]:
                self.assertTrue(audit(bad))


if __name__ == "__main__":
    unittest.main()
