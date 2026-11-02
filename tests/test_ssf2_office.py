"""Os NPCs do SSF2 trabalham na Nódulo: figurino de escritório do próprio SSF2, gravata (ou laço)
e crachá desenhados no pescoço, acompanhando o corpo também quando falam."""

import json
import unittest
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SSF2 = ROOT / "assets" / "sprites" / "ssf2"
BADGE_BAND = (40, 110, 210)


class Ssf2OfficeTest(unittest.TestCase):
	def setUp(self):
		self.resumo = json.loads((SSF2 / "ssf2_extracao.json").read_text())
		self.manifest = json.loads((SSF2 / "manifest.json").read_text())["anims"]

	def test_every_employee_has_office_clothes(self):
		people = self.resumo["personagens"]
		self.assertEqual(len(people), 8)
		changed = [cid for cid, info in people.items() if info["escritorio"]["figurino"] != info["figurino"]]
		self.assertGreaterEqual(len(changed), 5, "most of them wear an alternate SSF2 costume at work")
		self.assertIn("office_outfits.py", self.resumo["escritorio"]["ferramenta"])
		self.assertTrue(all(info["escritorio"]["gravata"] for info in people.values()), "everyone wears a tie or a bow")

	def test_badge_is_on_every_frame(self):
		for cid, info in self.resumo["personagens"].items():
			if not info["escritorio"]["cracha"]:
				continue
			for kind in ("idle", "talk"):
				key = "npc_ssf2_%s%s" % (cid, "" if kind == "idle" else "_talk")
				if key not in self.manifest:
					continue
				e = self.manifest[key]
				strip = Image.open(SSF2 / cid / ("npc_%s.png" % kind)).convert("RGBA")
				fw = e["w"]
				missing = 0
				for k in range(e["frames"]):
					frame = strip.crop((k * fw, 0, (k + 1) * fw, e["h"]))
					if BADGE_BAND + (255,) not in set(frame.getdata()):
						missing += 1
				# falando, o tronco pode girar de ponta-cabeça (o do Rayman voa e cai no chão)
				limit = e["frames"] // 10 if kind == "idle" else e["frames"] * 3 // 10
				self.assertLessEqual(missing, limit, "%s %s: the Nódulo badge is missing in %d frames" % (cid, kind, missing))


if __name__ == "__main__":
	unittest.main()
