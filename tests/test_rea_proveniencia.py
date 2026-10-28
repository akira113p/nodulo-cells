"""Tudo o que veio de outros jogos tem origem provada pelo REA: cada arquivo de assets/rea/<jogo>/
bate com o SHA-256 da proveniência, que cita evidências exportadas pelo REA em docs/rea/, e nada
desenhado à mão (os fundos e fragmentos "multiverso" da primeira tentativa) sobrevive no projeto."""

import gzip
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def sha256_of(path: Path) -> str:
	h = hashlib.sha256()
	with open(path, "rb") as f:
		for chunk in iter(lambda: f.read(1 << 20), b""):
			h.update(chunk)
	return h.hexdigest()


def all_evidence_ids(folder: Path) -> set:
	"""IDs de evidência (records[].evidence_id) de todo pacote do REA na pasta: .json.gz ou qualquer
	arquivo que seja JSON (os pacotes antigos do SSF2 não têm extensão)."""
	ids = set()
	for path in folder.iterdir():
		if not path.is_file():
			continue
		try:
			opener = gzip.open if path.suffix == ".gz" else open
			with opener(path, "rt") as f:
				bundle = json.load(f)
		except (ValueError, UnicodeDecodeError, OSError):
			continue
		if isinstance(bundle, dict):
			ids.update(r["evidence_id"] for r in bundle.get("records", []) if "evidence_id" in r)
	return ids


class ReaProvenienciaTest(unittest.TestCase):
	def test_no_hand_drawn_worlds(self):
		self.assertFalse((ROOT / "assets/sprites/multiverso").exists())
		self.assertFalse((ROOT / "tools/multiverso").exists())
		self.assertEqual(list((ROOT / "assets/audio/dc_sfx/voice").glob("mc_*.ogg")), [])

	def test_every_rea_file_matches_its_hash(self):
		provs = list((ROOT / "assets/rea").glob("*/REA_PROVENIENCIA.json"))
		self.assertTrue(provs)
		for prov in provs:
			data = json.loads(prov.read_text())
			for rel, sha in data["arquivos"].items():
				self.assertEqual(sha256_of(prov.parent / rel), sha, rel)

	def test_every_provenance_cites_exported_rea_evidence(self):
		exported = all_evidence_ids(ROOT / "docs/rea")
		for prov in (ROOT / "assets/rea").glob("*/REA_PROVENIENCIA.json"):
			ids = json.loads(prov.read_text())["evidencias"]
			self.assertTrue(ids, prov)
			for ev in ids:
				self.assertIn(ev, exported, f"{prov}: {ev}")


if __name__ == "__main__":
	unittest.main()
