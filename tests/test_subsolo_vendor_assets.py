"""Supply-chain contract for the approved Subsolo vendor assets."""

import hashlib
import importlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
VENDOR = ROOT / "assets" / "vendor" / "subsolo"

EXPECTED = {
    "industrial_punk": {"IndustrialPunk_AssetPack.zip"},
    "0x72_industrial": {"industrial.v1.png", "industrial.v2.png", "particle_example.love"},
    "stealthix_fires": {"Fires.zip", "Fires-Black.zip"},
    "devkidd_fire_v3": set(),
    "ben_hickling_fire": {f"fire{i}_64.png" for i in range(1, 9)},
}

EXPECTED_NORMALIZED = {
    "wall_panel",
    "floor_tile",
    "platform_edge",
    "support_beam",
    "pipe_cluster",
    "vent_unit",
    "server_rack",
    "glass_panel",
    "fire_wall_primary",
    "fire_wall_secondary",
    "fire_embers",
}


class SubsoloVendorAssets(unittest.TestCase):
    def setUp(self):
        self.lock = json.loads((VENDOR / "LOCK.json").read_text(encoding="utf-8"))

    def test_all_approved_free_packages_are_closed_and_documented(self):
        self.assertEqual(set(self.lock["packages"]), set(EXPECTED))
        for package, expected_files in EXPECTED.items():
            directory = VENDOR / package
            self.assertTrue((directory / "SOURCE.md").is_file(), package)
            self.assertTrue((directory / "LICENSE.txt").is_file(), package)
            self.assertNotEqual(self.lock["packages"][package]["license"], "UNKNOWN", package)
            self.assertTrue(
                self.lock["packages"][package]["source_url"].startswith("https://"), package
            )
            self.assertTrue(expected_files.issubset(set(self.lock["packages"][package]["files"])), package)

    def test_lock_hashes_match_every_admitted_byte(self):
        for package, metadata in self.lock["packages"].items():
            for relative, expected_sha in metadata["files"].items():
                path = VENDOR / package / relative
                self.assertTrue(path.is_file(), f"{package}/{relative}")
                actual_sha = hashlib.sha256(path.read_bytes()).hexdigest()
                self.assertEqual(actual_sha, expected_sha, f"{package}/{relative}")

    def test_lock_has_no_unrecorded_payload_files(self):
        ignored = {"SOURCE.md", "LICENSE.txt"}
        for package, metadata in self.lock["packages"].items():
            recorded = set(metadata["files"])
            actual = {
                str(path.relative_to(VENDOR / package))
                for path in (VENDOR / package).rglob("*")
                if path.is_file() and path.name not in ignored
            }
            self.assertEqual(actual, recorded, package)


class SubsoloNormalizedAssets(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.builder = importlib.import_module("tools.subsolo.build_vendor_assets")

    def _build(self, root: Path):
        return self.builder.build(root)

    def test_manifest_schema_and_pixel_contract(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            manifest = self._build(root)
            self.assertEqual(set(manifest["assets"]), EXPECTED_NORMALIZED)
            for asset_id, entry in manifest["assets"].items():
                self.assertTrue(
                    {"path", "w", "h", "frames", "fps", "source", "role"}
                    <= set(entry),
                    asset_id,
                )
                path = root / entry["path"]
                self.assertTrue(path.is_file(), asset_id)
                image = Image.open(path).convert("RGBA")
                self.assertEqual(image.size, (entry["w"] * entry["columns"], entry["h"] * entry["rows"]))
                alpha = set(image.getchannel("A").getdata())
                self.assertLessEqual(alpha, {0, 255}, asset_id)
                colors = image.getcolors(maxcolors=4096)
                self.assertIsNotNone(colors, asset_id)
                self.assertLessEqual(len(colors), 32, asset_id)

    def test_output_is_byte_deterministic(self):
        with tempfile.TemporaryDirectory() as first, tempfile.TemporaryDirectory() as second:
            first_root = Path(first)
            second_root = Path(second)
            first_manifest = self._build(first_root)
            second_manifest = self._build(second_root)
            self.assertEqual(first_manifest, second_manifest)
            first_files = {
                path.relative_to(first_root): hashlib.sha256(path.read_bytes()).hexdigest()
                for path in first_root.rglob("*")
                if path.is_file()
            }
            second_files = {
                path.relative_to(second_root): hashlib.sha256(path.read_bytes()).hexdigest()
                for path in second_root.rglob("*")
                if path.is_file()
            }
            self.assertEqual(first_files, second_files)

    def test_fire_assets_have_enough_animation_frames(self):
        with tempfile.TemporaryDirectory() as temporary:
            manifest = self._build(Path(temporary))
            assets = manifest["assets"]
            self.assertGreaterEqual(assets["fire_wall_primary"]["frames"], 16)
            self.assertGreaterEqual(assets["fire_wall_secondary"]["frames"], 24)
            self.assertGreaterEqual(assets["fire_embers"]["frames"], 24)

    def test_build_rejects_a_tampered_vendor_payload(self):
        with tempfile.TemporaryDirectory() as temporary:
            temporary_root = Path(temporary)
            copied_vendor = temporary_root / "vendor"
            shutil.copytree(VENDOR, copied_vendor)
            tampered = copied_vendor / "0x72_industrial" / "industrial.v1.png"
            tampered.write_bytes(tampered.read_bytes() + b"tampered")
            original_vendor = self.builder.VENDOR
            try:
                self.builder.VENDOR = copied_vendor
                with self.assertRaisesRegex(ValueError, "hash mismatch"):
                    self._build(temporary_root / "output")
            finally:
                self.builder.VENDOR = original_vendor


if __name__ == "__main__":
    unittest.main()
