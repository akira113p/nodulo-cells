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


def y_da_superficie(s: dict, x: float):
	"""y da superfície no x (ou None se o x está fora dela)."""
	(ax, ay), (bx, by) = s["a"], s["b"]
	if not (min(ax, bx) - 0.5 <= x <= max(ax, bx) + 0.5):
		return None
	if bx == ax:
		return min(ay, by)
	return ay + (by - ay) * (x - ax) / (bx - ax)


class Palco(unittest.TestCase):
	def setUp(self):
		self.p = carregar("palco_desk.json")

	def dentro(self, ret, x, y):
		rx, ry, rw, rh = ret
		return rx <= x <= rx + rw and ry <= y <= ry + rh

	def test_limites(self):
		ko = self.p["limite_ko"]
		for s in self.p["superficies"]:
			# o tampo do Desk passa do limite à direita (sair andando é KO), então basta uma ponta dentro
			self.assertTrue(self.dentro(ko, *s["a"]) or self.dentro(ko, *s["b"]), "superfície fora do limite de KO: %r" % s)
		cx, cy, cw, ch = self.p["limite_camera"]
		self.assertTrue(self.dentro(ko, cx, cy) and self.dentro(ko, cx + cw, cy + ch))

	def test_entradas_no_chao(self):
		for chave in ("p1", "p2"):
			x, y = self.p["entradas"][chave]
			ys = [y_da_superficie(s, x) for s in self.p["superficies"]]
			# os marcadores pN_Start do Desk ficam ~23 px acima do chão; o lutador cai até ele no "pronto"
			self.assertTrue(any(v is not None and 0 <= v - y <= 30 for v in ys), "%s não tem chão logo abaixo" % chave)
			self.assertIn(chave, self.p["renascer"])

	def test_tipos(self):
		tipos = [s["tipo"] for s in self.p["superficies"]]
		self.assertGreaterEqual(tipos.count("solido"), 1)
		self.assertGreaterEqual(tipos.count("plataforma"), 3)

	def test_borda(self):
		self.assertEqual(len(self.p["bordas"]), 1)
		self.assertEqual(self.p["bordas"][0]["lado"], -1)

	def test_camadas(self):
		self.assertGreaterEqual(len(self.p["camadas"]), 3)
		for c in self.p["camadas"]:
			self.assertTrue((LUTA / c["png"]).exists(), c["png"])

	def test_evidencia(self):
		ev = json.loads(EVIDENCIAS.read_text(encoding="utf-8"))
		self.assertTrue(ev.get("desk"))
		self.assertTrue((ROOT / "docs" / "rea" / "ssf2_luta_desk_evidence.json").exists())


if __name__ == "__main__":
	unittest.main()
