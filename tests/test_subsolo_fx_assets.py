"""Contrato de procedência e normalização do passe final de VFX/SFX."""

import hashlib
import importlib
import json
import tempfile
import unittest
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
RECEIPT = ROOT / "assets" / "vendor" / "subsolo_fx" / "LOCK.json"
OUTPUT = ROOT / "assets" / "sprites" / "subsolo" / "fx"
AUDIO = ROOT / "assets" / "audio" / "subsolo_fx"
SHADERS = ROOT / "assets" / "shaders" / "subsolo_fx"

SOURCES = {
    "plume",
    "pyrecast",
}

VISUALS = {
    "smoke_wisp",
    "grinder_sparks",
    "plume_rock_shatter",
    "plume_wood_splinters",
    "pyre_firestorm_wall",
    "pyre_siege_detonation",
}

AUDIO_IDS = set()

SHADER_IDS = set()


class SubsoloFxSupplyChain(unittest.TestCase):
    def setUp(self):
        self.lock = json.loads(RECEIPT.read_text(encoding="utf-8"))

    def test_every_source_has_explicit_receipt(self):
        self.assertEqual(set(self.lock["sources"]), SOURCES)
        for source, meta in self.lock["sources"].items():
            self.assertTrue(meta["url"].startswith("https://"), source)
            self.assertNotEqual(meta["license"], "UNKNOWN", source)
            self.assertRegex(meta["sha256"], r"^[0-9a-f]{64}$", source)

    def test_runtime_manifest_is_closed_and_hashed(self):
        manifest = json.loads((OUTPUT / "manifest.json").read_text(encoding="utf-8"))
        self.assertEqual(set(manifest["assets"]), VISUALS)
        self.assertEqual(set(manifest["audio"]), AUDIO_IDS)
        self.assertEqual(set(manifest["shaders"]), SHADER_IDS)
        for asset_id, entry in manifest["assets"].items():
            path = OUTPUT / entry["path"]
            self.assertTrue(path.is_file(), asset_id)
            self.assertEqual(hashlib.sha256(path.read_bytes()).hexdigest(), entry["sha256"], asset_id)
            image = Image.open(path).convert("RGBA")
            self.assertEqual(image.size, (entry["w"] * entry["columns"], entry["h"] * entry["rows"]), asset_id)
            self.assertLessEqual(entry["w"], 128, asset_id)
            self.assertLessEqual(entry["h"], 128, asset_id)
        for audio_id, entry in manifest["audio"].items():
            path = AUDIO / entry["path"]
            self.assertTrue(path.is_file(), audio_id)
            self.assertEqual(hashlib.sha256(path.read_bytes()).hexdigest(), entry["sha256"], audio_id)
        for shader_id, entry in manifest["shaders"].items():
            path = SHADERS / entry["path"]
            self.assertTrue(path.is_file(), shader_id)
            self.assertEqual(hashlib.sha256(path.read_bytes()).hexdigest(), entry["sha256"], shader_id)


class SubsoloFxBuilder(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.builder = importlib.import_module("tools.subsolo.build_fx_assets")

    def test_build_is_deterministic(self):
        with tempfile.TemporaryDirectory() as first, tempfile.TemporaryDirectory() as second:
            froot, sroot = Path(first), Path(second)
            fm = self.builder.build(froot / "sprites", froot / "audio", froot / "shaders")
            sm = self.builder.build(sroot / "sprites", sroot / "audio", sroot / "shaders")
            self.assertEqual(fm, sm)
            fhash = {p.relative_to(froot): hashlib.sha256(p.read_bytes()).hexdigest() for p in froot.rglob("*") if p.is_file()}
            shash = {p.relative_to(sroot): hashlib.sha256(p.read_bytes()).hexdigest() for p in sroot.rglob("*") if p.is_file()}
            self.assertEqual(fhash, shash)

    def test_build_rejects_wrong_source_hash_before_extraction(self):
        original = dict(self.builder.SOURCE_ARCHIVES)
        try:
            broken = dict(original)
            path, _sha = broken["plume"]
            broken["plume"] = (path, "0" * 64)
            self.builder.SOURCE_ARCHIVES = broken
            with tempfile.TemporaryDirectory() as temporary:
                with self.assertRaisesRegex(ValueError, "source hash mismatch"):
                    self.builder.build(Path(temporary) / "sprites", Path(temporary) / "audio", Path(temporary) / "shaders")
        finally:
            self.builder.SOURCE_ARCHIVES = original


if __name__ == "__main__":
    unittest.main()
