"""Lista de filtros do PlaceObject3 (tools/ssf2/swf.py): cada filtro tem o tamanho da especificação
do SWF, então o que vem depois dele (o modo de mistura) é lido no lugar certo."""

import struct
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools" / "ssf2"))

import swf as S  # noqa: E402

GLOW = bytes([2]) + bytes([255, 255, 255, 255]) + struct.pack("<ii", 4 << 16, 4 << 16) + struct.pack("<H", 1 << 8) + bytes([0x20])


def place3_with_filters(filters: bytes, n: int, blend: int) -> bytes:
	flags = 0x02  # HasCharacter
	flags2 = 0x01 | 0x02  # HasFilterList | HasBlendMode
	return bytes([flags, flags2]) + struct.pack("<HH", 1, 7) + bytes([n]) + filters + bytes([blend])


class SwfFiltrosTest(unittest.TestCase):
	def test_glow_filter_is_15_bytes(self):
		self.assertEqual(len(GLOW), 1 + 15)
		data = place3_with_filters(GLOW, 1, 12)
		pl = S.parse_place(70, data, 0, len(data))
		self.assertEqual([fid for fid, _ in pl.filters], [2])
		self.assertEqual(pl.blend, 12)

	def test_two_glows_then_blend(self):
		data = place3_with_filters(GLOW + GLOW, 2, 3)
		pl = S.parse_place(70, data, 0, len(data))
		self.assertEqual(len(pl.filters), 2)
		self.assertEqual(pl.blend, 3)


if __name__ == "__main__":
	unittest.main()
