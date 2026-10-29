"""Dados das lutas do SSF2 nos andares 3 e 4 (docs/superpowers/specs/2026-10-29-lutas-ssf2-andares-3-4-design.md):
tudo tirado do .tar real do jogo (e do res.pak do Dead Cells, só para o estagiário), com evidência do REA."""

import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LUTA = ROOT / "assets" / "rea" / "ssf2" / "luta"
EVIDENCIAS = ROOT / "tools" / "ssf2" / "evidencias_luta.json"


def carregar(rel: str) -> dict:
	return json.loads((LUTA / rel).read_text(encoding="utf-8"))


class Motor(unittest.TestCase):
	def setUp(self):
		self.m = carregar("motor.json")

	def test_constantes(self):
		self.assertEqual(self.m["framerate"], 30)
		self.assertEqual(self.m["largura"], 640)
		self.assertEqual(self.m["altura"], 360)
		self.assertEqual(self.m["velocity_scale"], 3.488)
		self.assertEqual(self.m["weight2_base"], 0.051)

	def test_stale(self):
		self.assertEqual(self.m["fila_stale"], [0.1, 0.09, 0.08, 0.07, 0.06, 0.05, 0.04, 0.03, 0.02])
		self.assertEqual(self.m["stale_novo"], 1.05)

	def test_ataque_padrao(self):
		p = self.m["ataque_padrao"]
		self.assertEqual(p["kbConstant"], 100)
		self.assertEqual(p["hitStun"], -1)
		self.assertEqual(p["hitLag"], -1)
		self.assertEqual(p["staleMultiplier"], 1.05)

	def test_fontes(self):
		for nome in ("Utils.calculateKnockback", "Utils.calculateHitStun", "Utils.calculateHitlag",
				"Utils.calculateVelocity", "Character.totalMoveDecay", "Character.queueMove", "AttackDamage.<init>"):
			self.assertIn(nome, self.m["fontes"])
			self.assertRegex(self.m["fontes"][nome]["sha256"], r"^[0-9a-f]{64}$")
			self.assertGreater(self.m["fontes"][nome]["bytes"], 0)

	def test_evidencia(self):
		ev = json.loads(EVIDENCIAS.read_text(encoding="utf-8"))
		self.assertTrue(ev.get("motor"))
		for i in ev["motor"]:
			self.assertRegex(i, r"^ev_[0-9a-f]{64}$")
		self.assertTrue((ROOT / "docs" / "rea" / "ssf2_luta_motor_evidence.json").exists())


if __name__ == "__main__":
	unittest.main()
