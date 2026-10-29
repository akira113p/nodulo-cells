"""Assets do Super Smash Flash 2 para a colisão de mundos: lidos do .tar real do jogo, com os DATs
apontados pelo manifesto do próprio motor e os SWF dos chefes iguais aos que o REA analisou."""

import contextlib
import io
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools" / "ssf2"))

import extract_ssf2 as X  # noqa: E402

TAR = X.TAR_DEFAULT


def all_numbers_under_key(node, key: str) -> list:
	"""Todos os números guardados sob `key` (sem diferenciar maiúsculas) em dicts/listas aninhados."""
	out = []
	if isinstance(node, dict):
		for k, v in node.items():
			if k.lower() == key and isinstance(v, (int, float)) and not isinstance(v, bool):
				out.append(v)
			out += all_numbers_under_key(v, key)
	elif isinstance(node, list):
		for v in node:
			out += all_numbers_under_key(v, key)
	return out


def ffprobe_duration(path: Path) -> float:
	out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(path)],
		check=True, capture_output=True, text=True).stdout.strip()
	return float(out)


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

	def test_hit_effects_are_animated(self):
		for nome in self.rea.EFEITOS:
			meta = json.loads((self.rea.OUT / "efeitos" / f"{nome}.json").read_text())
			self.assertGreaterEqual(meta["frames"], 2, nome)

	def test_match_sounds_have_audio(self):
		for nome in self.rea.SONS:
			dur = ffprobe_duration(self.rea.OUT / "sons" / f"{nome}.ogg")
			self.assertGreater(dur, 0.05, nome)

	def test_unknown_sound_is_an_error(self):
		with self.rea.abrir_tar() as tar:
			w, _ = self.rea.carregar(tar, "audio")
		with self.assertRaises(ValueError), contextlib.redirect_stdout(io.StringIO()):
			self.rea.exportar_som(w, "nao_existe", Path(tempfile.mkdtemp()) / "x.ogg")

	def test_hud_font_has_every_digit_from_the_game(self):
		fnt = (self.rea.OUT / "fonte_hud/nimbus_black_cond_48.fnt").read_text()
		for ch in "0123456789%P":
			self.assertIn(f"char id={ord(ch)} ", fnt, ch)

	def test_glyphs_come_from_the_swf_font(self):
		import fonte_swf
		with self.rea.abrir_tar() as tar:
			w, _ = self.rea.carregar(tar, "misc")
		glifos = fonte_swf.glifos_definefont3(w, "Nimbus Sans T Black Condensed")
		self.assertTrue(all(glifos[c] for c in "0123456789%"))
		with self.assertRaises(KeyError):
			fonte_swf.glifos_definefont3(w, "Arial")

	def test_sound_export_is_deterministic(self):
		import hashlib
		with self.rea.abrir_tar() as tar:
			w, _ = self.rea.carregar(tar, "audio")
		pasta = Path(tempfile.mkdtemp())
		shas = []
		for i in range(2):
			self.rea.exportar_som(w, "narrator_go", pasta / f"{i}.ogg")
			shas.append(hashlib.sha256((pasta / f"{i}.ogg").read_bytes()).hexdigest())
		self.assertEqual(shas[0], shas[1])

	def _damages(self, chefe):
		data = json.loads((self.rea.OUT / "chefes" / f"{chefe}.json").read_text())
		return set(all_numbers_under_key(data["ataques"], "damage"))

	def test_ganondorf_has_warlock_punch_damage(self):
		self.assertIn(32, self._damages("ganondorf"))

	def test_meta_knight_has_shuttle_loop_and_cape_damage(self):
		self.assertTrue({9, 11} <= self._damages("meta_knight"))

	def test_warlock_punch_is_the_real_clip(self):
		meta = json.loads((self.rea.OUT / "soco" / "ganondorf_b.json").read_text())
		self.assertEqual(meta["clipe"], "b")
		self.assertGreaterEqual(meta["frames"], 40)
		f = meta["fases"]
		self.assertLess(f["windup"][1], f["hold"])
		self.assertLess(f["hold"], meta["frames"] - 1)
		self.assertTrue(0 <= meta["punho"][0] <= meta["w"] and 0 <= meta["punho"][1] <= meta["h"])
		self.assertEqual(meta["ataque"]["attackBoxes"]["attackBox"]["damage"], 32)
		with Image.open(self.rea.OUT / "soco" / "ganondorf_b_strip.png") as strip:
			self.assertEqual(strip.size, (meta["w"] * meta["frames"], meta["h"]))

	def test_warlock_punch_sounds_have_audio(self):
		for nome in self.rea.SOCO["sons"]:
			self.assertGreater(ffprobe_duration(self.rea.OUT / "soco" / f"{nome}.ogg"), 0.05, nome)

	def test_punch_files_are_in_provenance(self):
		prov = json.loads((self.rea.OUT / "REA_PROVENIENCIA.json").read_text())
		for rel in ("soco/ganondorf_b_strip.png", "soco/ganondorf_b.json", "soco/effect_darkhit_strip.png"):
			self.assertIn(rel, prov["arquivos"])

	def test_stats_have_weight(self):
		for chefe in ("meta_knight", "ganondorf"):
			stats = json.loads((self.rea.OUT / "chefes" / f"{chefe}.json").read_text())["stats"]
			self.assertTrue(any(k.lower().startswith("weight") for k in stats), chefe)


if __name__ == "__main__":
	unittest.main()
