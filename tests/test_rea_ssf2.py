"""Assets do Super Smash Flash 2 para a colisão de mundos: lidos do .tar real do jogo, com os DATs
apontados pelo manifesto do próprio motor e os SWF dos chefes iguais aos que o REA analisou."""

import json
import sys
import unittest
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools" / "ssf2"))

import extract_ssf2 as X  # noqa: E402

TAR = X.TAR_DEFAULT


@unittest.skipUnless(TAR.exists(), "precisa do %s" % TAR)
class ReaSsf2Test(unittest.TestCase):
	@classmethod
	def setUpClass(cls):
		import rea_ssf2
		cls.rea = rea_ssf2

	def test_resources_match_engine_manifest(self):
		with self.rea.abrir_tar() as tar:
			man = X.engine_manifest(tar)
		self.assertEqual(man["misc"]["items"]["file_pub"], self.rea.RECURSOS["itens"])
		self.assertEqual(man["misc"]["pokemon"]["file_pub"], self.rea.RECURSOS["pokemon"])
		self.assertEqual(man["misc"]["effects"]["file_pub"], self.rea.RECURSOS["efeitos"])
		self.assertEqual(man["audio"]["audio"]["file_pub"], self.rea.RECURSOS["audio"])
		self.assertEqual(man["misc"]["misc"]["file_pub"], self.rea.RECURSOS["misc"])
		self.assertEqual(man["menu"]["menu_backgrounds"]["file_pub"], self.rea.RECURSOS["fundos"])

	def test_missing_tar_names_the_path(self):
		with self.assertRaises(SystemExit) as cm:
			self.rea.abrir_tar(Path("/nao/existe.tar"))
		self.assertIn("/nao/existe.tar", str(cm.exception))

	def test_boss_swfs_are_the_ones_rea_already_analyzed(self):
		with self.rea.abrir_tar() as tar:
			self.assertTrue(self.rea.carregar(tar, "meta_knight")[1]["swf_sha256"].startswith("de0ecf9a24ef"))
			self.assertTrue(self.rea.carregar(tar, "ganondorf")[1]["swf_sha256"].startswith("b6b9531f36f1"))

	def test_rea_evidence_is_about_the_swfs_we_read(self):
		"""Cada ID em evidencias_colisao.json foi exportado pelo REA sobre o mesmo SWF que carregar() lê."""
		import json
		por_id = {}
		for path in (ROOT / "docs/rea").iterdir():
			try:
				bundle = json.loads(path.read_text())
			except (ValueError, UnicodeDecodeError):
				continue
			for r in bundle.get("records", []) if isinstance(bundle, dict) else []:
				por_id[r["evidence_id"]] = r["subject"]["digest"]["sha256"]
		evid = json.loads(self.rea.EVIDENCIAS.read_text())
		self.assertEqual(set(evid), set(self.rea.RECURSOS))
		with self.rea.abrir_tar() as tar:
			for recurso, ids in evid.items():
				sha = self.rea.carregar(tar, recurso)[1]["swf_sha256"]
				for ev in ids:
					self.assertEqual(por_id.get(ev), sha, f"{recurso}: {ev}")

	def test_items_and_pokemon_are_real_and_not_empty(self):
		for pasta, nomes in (("itens", self.rea.ITENS), ("pokemon", self.rea.POKEMON)):
			for nome in nomes:
				img = Image.open(self.rea.OUT / pasta / f"{nome}.png")
				self.assertIsNotNone(img.getbbox(), nome)
				self.assertLessEqual(max(img.size), 256, nome)
		self.assertEqual(len(list((self.rea.OUT / "pokemon").glob("*.png"))), 8)

	def test_match_pieces_are_strips(self):
		for nome in self.rea.PARTIDA:
			meta = json.loads((self.rea.OUT / "partida" / f"{nome}.json").read_text())
			img = Image.open(self.rea.OUT / "partida" / f"{nome}_strip.png")
			self.assertEqual(img.size, (meta["w"] * meta["frames"], meta["h"]))

	def test_collision_only_symbol_is_an_error(self):
		with self.rea.abrir_tar() as tar:
			w, _ = self.rea.carregar(tar, "misc")
		with self.assertRaises(ValueError):
			self.rea.renderizar_simbolo(w, "blankmc")  # o MovieClip vazio do próprio misc

	def test_ssf2_backgrounds_exist(self):
		fundos = list((self.rea.OUT / "fundos").glob("*.png"))
		self.assertTrue(fundos)
		self.assertTrue(all(Image.open(f).width >= 480 for f in fundos))


if __name__ == "__main__":
	unittest.main()
