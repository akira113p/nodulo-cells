"""Dados das lutas do SSF2 nos andares 3 e 4 (docs/superpowers/specs/2026-10-29-lutas-ssf2-andares-3-4-design.md):
tudo tirado do .tar real do jogo (e do res.pak do Dead Cells, só para o estagiário), com evidência do REA."""

import json
import re
import sys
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


ROTULOS = ["stand", "entrance", "revival", "win", "lose", "walk", "run", "skid", "jump", "jump_midair", "fall", "helpless",
	"land", "heavyland", "crouch", "crouch_attack", "a", "a_forward", "a_forward_tilt", "a_forwardsmash", "a_up_tilt",
	"a_up", "a_down", "a_air", "a_air_up", "a_air_forward", "a_air_backward", "a_air_down", "b", "b_air", "b_up",
	"b_up_air", "b_forward", "b_forward_air", "b_down", "b_down_air", "grab", "throw_up", "throw_forward",
	"throw_down", "throw_back", "defend", "dodgeroll", "sidestep", "airdodge", "hurt", "flying", "falling", "crash",
	"roll", "getup_attack", "dizzy", "stunned", "hang", "climbup", "rollup", "ledge_attack", "tech_ground", "tech_roll",
	"taunt", "starko", "screenko", "edgelean"]


def quadros_com_atk(anim: dict) -> list:
	return [i for i, c in enumerate(anim["caixas"]) if c.get("atk")]


class Chefes(unittest.TestCase):
	def setUp(self):
		self.l = {i: carregar("%s/lutador.json" % i) for i in ("meta_knight", "ganondorf")}

	def test_rotulos_e_grades(self):
		from PIL import Image
		for i, d in self.l.items():
			for r in ROTULOS:
				self.assertIn(r, d["animacoes"], "%s sem %s" % (i, r))
				a = d["animacoes"][r]
				self.assertEqual(len(a["indices"]), a["quadros"])
				self.assertEqual(len(a["caixas"]), a["quadros"])
				self.assertLess(max(a["indices"]), a["unicos"])
				with Image.open(LUTA / a["tira"]) as im:
					self.assertEqual(im.width, min(a["unicos"], a["colunas"]) * a["w"], "%s %s" % (i, r))
					self.assertEqual(im.height, -(-a["unicos"] // a["colunas"]) * a["h"], "%s %s" % (i, r))
					self.assertLessEqual(max(im.size), 16384)
				self.assertEqual(a["px_por_unidade"], 2.0)

	def test_caixas_de_dano_no_stand(self):
		for i, d in self.l.items():
			for c in d["animacoes"]["stand"]["caixas"]:
				self.assertGreaterEqual(len(c["hurt"]), 1, i)

	def test_quadros_de_acerto(self):
		mk, gd = self.l["meta_knight"]["animacoes"], self.l["ganondorf"]["animacoes"]
		self.assertEqual(quadros_com_atk(mk["b"]), [6, 8, 10, 12, 14, 16, 41, 64, 66, 68, 70, 72, 74, 91])
		self.assertEqual(quadros_com_atk(mk["a_forwardsmash"]), [48])
		self.assertEqual(quadros_com_atk(gd["b"]), [32, 33])
		self.assertEqual(quadros_com_atk(gd["a"]), [2, 3, 4, 5])

	def test_stats(self):
		self.assertEqual(self.l["meta_knight"]["stats"]["max_jump"], 5)
		self.assertEqual(self.l["ganondorf"]["stats"]["max_jump"], 1)

	def test_sons(self):
		for i, d in self.l.items():
			citados = set()
			for nome, atk in d["ataques"].items():
				for k, v in atk.items():
					if k.endswith("_id") and ("Sound" in k or "Voice" in k) and isinstance(v, str):
						citados.add(v)
				for caixa in (atk.get("attackBoxes") or {}).values():
					if isinstance(caixa.get("effectSound"), str):
						citados.add(caixa["effectSound"])
			for v in (d["stats"].get("sounds") or {}).values():
				if isinstance(v, str):
					citados.add(v)
			ausentes = set(d.get("sons_ausentes", []))
			for som in sorted(citados):
				if som in ausentes:  # citado pelo jogo, mas não existe em nenhum DAT (o exportador varre o .tar)
					continue
				self.assertIn(som, d["sons"], "%s: som %s" % (i, som))
				self.assertTrue((LUTA / d["sons"][som]).exists(), d["sons"][som])
			if ausentes:
				# o motor só carrega os sons do próprio SWF e do banco comum: os ausentes não podem estar em nenhum dos dois
				import sys
				import tarfile
				sys.path.insert(0, str(ROOT / "tools" / "ssf2"))
				import extract_ssf2 as X
				import swf as S
				dat = {"meta_knight": "DAT162", "ganondorf": "DAT230"}[i]
				with tarfile.open(X.TAR_DEFAULT) as tar:
					for nome_dat in (dat, "DAT141"):
						w = S.SWF(S.ssf_to_swf(X.read_member(tar, "./data/data/%s.ssf" % nome_dat)))
						for som in ausentes:
							cid = w.symbols.get(som)
							self.assertFalse(cid is not None and w.kind(cid) == "sound", "%s existe em %s" % (som, nome_dat))

	def test_evidencia(self):
		ev = json.loads(EVIDENCIAS.read_text(encoding="utf-8"))
		for i in ("meta_knight", "ganondorf"):
			self.assertTrue(ev.get(i))
			self.assertTrue((ROOT / "docs" / "rea" / ("ssf2_luta_%s_evidence.json" % i)).exists())


ROTULOS_ESTAGIARIO = ["stand", "walk", "run", "skid", "jump", "jump_midair", "fall", "land", "heavyland", "crouch", "defend",
	"helpless", "edgelean", "a", "a2", "a3", "a_forward_tilt", "a_up_tilt", "crouch_attack", "a_forward", "a_forwardsmash",
	"a_up", "a_down", "a_air", "a_air_forward", "a_air_backward", "a_air_up", "a_air_down", "b", "b_forward", "b_up",
	"b_down", "grab", "pummel", "throw_forward", "throw_back", "throw_up", "throw_down", "dodgeroll", "sidestep", "airdodge",
	"hurt", "flying", "falling", "crash", "getup", "getup_attack", "dizzy", "hang", "climbup", "rollup", "ledge_attack",
	"taunt", "win", "lose", "entrance", "revival", "starko", "screenko"]
GOLPES_ESTAGIARIO = ["a", "a2", "a3", "a_forward_tilt", "a_up_tilt", "crouch_attack", "a_forward", "a_forwardsmash", "a_up",
	"a_down", "a_air", "a_air_forward", "a_air_backward", "a_air_up", "a_air_down", "b_forward", "b_up", "b_down",
	"ledge_attack", "getup_attack", "grab"]


class Estagiario(unittest.TestCase):
	def setUp(self):
		self.d = carregar("estagiario/lutador.json")

	def test_rotulos_e_quadros(self):
		from PIL import Image
		for r in ROTULOS_ESTAGIARIO:
			self.assertIn(r, self.d["animacoes"], r)
			a = self.d["animacoes"][r]
			self.assertEqual((a["w"], a["h"]), (150, 150), r)
			self.assertEqual(len(a["indices"]), a["quadros"])
			self.assertEqual(len(a["caixas"]), a["quadros"])
			self.assertEqual(len(a["tie"]), a["quadros"])
			with Image.open(LUTA / a["tira"]) as im:
				self.assertEqual(im.width, min(a["unicos"], a["colunas"]) * 150, r)
				self.assertEqual(im.height, -(-a["unicos"] // a["colunas"]) * 150, r)
			self.assertEqual(a["origem"], [75, 76])

	def test_numeros_do_mario(self):
		mario = json.loads((ROOT / "assets" / "rea" / "ssf2" / "luta" / "estagiario" / "mario_fonte.json").read_text(encoding="utf-8"))
		for k in ("weight1", "gravity", "max_jump", "jumpSpeed", "height", "max_xSpeed", "norm_xSpeed", "fastFallSpeed"):
			self.assertEqual(self.d["stats"][k], mario["stats"][k], k)
		for rotulo, g in self.d["golpes"].items():
			self.assertIn(g["ataque"], mario["ataques"], rotulo)
			self.assertIn(g["caixa"], mario["ataques"][g["ataque"]]["attackBoxes"], rotulo)
		self.assertEqual(self.d["projeteis"]["caneca"]["fonte"], "mario_fireball")

	def test_caixas_medidas(self):
		for r in GOLPES_ESTAGIARIO:
			a = self.d["animacoes"][r]
			self.assertTrue(any(c["atk"] for c in a["caixas"]), "%s sem quadro ativo" % r)
		for r in ROTULOS_ESTAGIARIO:
			for c in self.d["animacoes"][r]["caixas"]:
				self.assertGreaterEqual(len(c["hurt"]), 1, r)

	def test_so_a_roupa_social(self):
		ind = carregar("estagiario/indices.json")
		for r, fora in ind["fora_da_skin"].items():
			self.assertEqual(fora, 0, "%s usa material que não é da roupa social" % r)

	def test_escala_do_mario(self):
		a = self.d["animacoes"]["stand"]
		altura_px = carregar("estagiario/indices.json")["altura_stand_px"]
		altura = altura_px / a["px_por_unidade"]
		self.assertAlmostEqual(altura, self.d["stats"]["height"], delta=self.d["stats"]["height"] * 0.10)

	def test_evidencia(self):
		ev = json.loads(EVIDENCIAS.read_text(encoding="utf-8"))
		self.assertTrue(ev.get("mario"))
		self.assertTrue((ROOT / "docs" / "rea" / "ssf2_luta_mario_evidence.json").exists())


class Extras(unittest.TestCase):
	def setUp(self):
		self.c = carregar("comum/comum.json")

	def _arquivos(self, no):
		if isinstance(no, dict):
			for k, v in no.items():
				if k == "tira" or (isinstance(v, str) and v.endswith((".png", ".ogg"))):
					yield v if k != "tira" else v
				else:
					yield from self._arquivos(v)

	def test_arquivos_existem(self):
		for rel in self._arquivos(self.c):
			self.assertTrue((LUTA / rel).exists(), rel)

	def test_grades(self):
		from PIL import Image
		for grupo in ("efeitos", "misc"):
			for nome, a in self.c[grupo].items():
				with Image.open(LUTA / a["tira"]) as im:
					self.assertEqual(im.width, min(a["unicos"], a["colunas"]) * a["w"], nome)
					self.assertEqual(len(a["indices"]), a["quadros"], nome)

	def test_conteudo(self):
		for e in ("effect_hit1", "effect_heavyHit", "effect_doublejump", "effect_jump", "effect_land", "effect_fastFall",
				"effect_swordSlash", "effect_elechit_light", "effect_darkhit", "effect_firehit_light", "star_mc"):
			self.assertIn(e, self.c["efeitos"])
		for m in ("shield1", "shield1_hit", "shieldcpu", "shieldcpu_hit", "deathMC_p1", "deathMC_p2",
				"charge_glow", "contagem", "vai", "game"):
			self.assertIn(m, self.c["misc"])
		for s in ("narrator_countdown3", "narrator_countdown2", "narrator_countdown1", "narrator_go", "narrator_game",
				"deathExplosion", "shield_brawl", "shieldhit", "shieldbreak", "crowd_cheer", "starkosound", "glassbreak"):
			self.assertIn(s, self.c["sons"])
		self.assertEqual(set(self.c["hud"]["estoque"]), {"meta_knight", "ganondorf", "estagiario"})

	def test_sons_do_estagiario(self):
		# os sons de impacto citados pelos golpes do estagiário (números do Mario) existem no banco comum
		e = carregar("estagiario/lutador.json")
		for rotulo, g in e["golpes"].items():
			caixa = e["ataques"][g["ataque"]]["attackBoxes"][g["caixa"]]
			som = caixa.get("effectSound")
			if isinstance(som, str):
				# os do próprio Mario ficam de fora (o estagiário usa os números, não a voz nem os efeitos dele)
				self.assertTrue(som in self.c["sons"] or (som in self.c["sons_omitidos"] and som.startswith("mario_")), som)

	def test_musicas(self):
		import subprocess
		for chave in ("luta", "resultado"):
			saida = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0",
				str(LUTA / self.c["musica"][chave])], capture_output=True, text=True, check=True).stdout
			self.assertGreaterEqual(float(saida), 30.0, chave)


class Proveniencia(unittest.TestCase):
	def test_todo_arquivo_com_hash(self):
		import hashlib
		prov = carregar("REA_PROVENIENCIA.json")
		self.assertEqual(prov["origem_sha256"], "187dd35b521ec4815fd276664d5dcd5eb17157120b6099a98daf3d67ea6548d0")
		no_disco = {str(p.relative_to(LUTA)) for p in LUTA.rglob("*") if p.is_file() and p.suffix != ".import"
			and p.name != "REA_PROVENIENCIA.json"}
		self.assertEqual(set(prov["arquivos"]), no_disco)
		for rel, h in prov["arquivos"].items():
			self.assertEqual(hashlib.sha256((LUTA / rel).read_bytes()).hexdigest(), h, rel)

	def test_evidencias(self):
		ev = json.loads(EVIDENCIAS.read_text(encoding="utf-8"))
		for chave in ("motor", "desk", "meta_knight", "ganondorf", "mario", "musica", "hud", "misc", "estoques",
				"efeitos", "audio", "dead_cells"):
			self.assertTrue(ev.get(chave), chave)

	@unittest.skipUnless(__import__("os").environ.get("SSF2_DETERMINISMO") == "1", "rodar com SSF2_DETERMINISMO=1 (lento)")
	def test_determinismo(self):
		import subprocess
		antes = carregar("REA_PROVENIENCIA.json")["arquivos"]
		for ferramenta in ("luta_motor.py", "luta_palco.py", "luta_estagiario.py", "luta_extras.py"):
			subprocess.run([sys.executable, str(ROOT / "tools" / "ssf2" / ferramenta)], check=True, capture_output=True)
		depois = carregar("REA_PROVENIENCIA.json")["arquivos"]
		self.assertEqual(antes, depois)


if __name__ == "__main__":
	unittest.main()
