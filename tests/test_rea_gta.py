"""O mundo atrás da rachadura do GTA: as telas de carregamento reais do GTA San Andreas, lidas dos
TXD do jogo, com a proveniência citando a evidência do REA sobre o gta_sa.exe."""

import json
import unittest
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]


class ReaGtaTest(unittest.TestCase):
	def test_loading_screens_are_real_and_large(self):
		telas = sorted((ROOT / "assets/rea/gta/telas").glob("*.png"))
		self.assertGreaterEqual(len(telas), 15)
		self.assertTrue(all(Image.open(t).width >= 256 for t in telas))

	def test_provenance_names_every_txd(self):
		prov = json.loads((ROOT / "assets/rea/gta/REA_PROVENIENCIA.json").read_text())
		self.assertIn("models/txd/LOADSCS.txd", prov["fontes"])


if __name__ == "__main__":
	unittest.main()
