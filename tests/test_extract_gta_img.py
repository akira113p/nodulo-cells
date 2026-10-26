import struct
import tempfile
import unittest
from pathlib import Path

from tools.extract_gta_img import extract_selected, read_directory


SECTOR_SIZE = 2048


def _entry(offset_sectors: int, size_sectors: int, name: str) -> bytes:
    encoded = name.encode("ascii")
    if len(encoded) > 23:
        raise ValueError("fixture name too long")
    return struct.pack("<II24s", offset_sectors, size_sectors, encoded)


def _write_img(path: Path, entries: list[tuple[int, int, str, bytes]]) -> None:
    last_sector = max(offset + size for offset, size, _, _ in entries)
    image = bytearray(last_sector * SECTOR_SIZE)
    image[:8] = struct.pack("<4sI", b"VER2", len(entries))
    cursor = 8
    for offset, size, name, payload in entries:
        image[cursor : cursor + 32] = _entry(offset, size, name)
        cursor += 32
        start = offset * SECTOR_SIZE
        image[start : start + len(payload)] = payload
    path.write_bytes(image)


class GtaImgExtractorTests(unittest.TestCase):
    def test_reads_directory_and_extracts_exact_names_case_insensitively(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            root = Path(temp_dir)
            archive = root / "gta3.img"
            _write_img(
                archive,
                [
                    (1, 1, "player.dff", b"DFF"),
                    (2, 1, "PLAYER.TXD", b"TXD"),
                ],
            )

            entries = read_directory(archive)

            self.assertEqual(
                [(e.name, e.offset_sectors, e.size_sectors) for e in entries],
                [("player.dff", 1, 1), ("PLAYER.TXD", 2, 1)],
            )

            output = root / "selected"
            extracted = extract_selected(
                archive,
                output,
                {"PLAYER.DFF", "player.txd"},
            )

            self.assertEqual([p.name for p in extracted], ["player.dff", "PLAYER.TXD"])
            self.assertEqual((output / "player.dff").read_bytes()[:3], b"DFF")
            self.assertEqual((output / "PLAYER.TXD").read_bytes()[:3], b"TXD")
            self.assertEqual((output / "player.dff").stat().st_size, SECTOR_SIZE)

    def test_does_not_overwrite_an_existing_file_by_default(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            root = Path(temp_dir)
            archive = root / "player.img"
            _write_img(archive, [(1, 1, "head.dff", b"DFF")])
            output = root / "selected"
            output.mkdir()
            (output / "head.dff").write_bytes(b"keep")

            with self.assertRaises(FileExistsError):
                extract_selected(archive, output, {"head.dff"})

            self.assertEqual((output / "head.dff").read_bytes(), b"keep")

    def test_rejects_an_entry_that_would_escape_the_output_directory(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            root = Path(temp_dir)
            archive = root / "unsafe.img"
            _write_img(archive, [(1, 1, "../evil.dff", b"bad")])

            with self.assertRaisesRegex(ValueError, "unsafe IMG entry name"):
                extract_selected(archive, root / "selected", {"../evil.dff"})


if __name__ == "__main__":
    unittest.main()
