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

	def test_personagem(self):
		# timers do Character.<init> (new FrameTimer(n)), em quadros
		t = self.m["personagem"]["timers"]
		esperado = {"m_ledgeDelay": 15, "m_ledgeHangTimer": 120, "m_multiJumpDelay": 2, "m_jumpSpeedMidairDelay": 1,
			"m_turnTimer": 5, "m_fallthroughTimer": 30, "m_jumpStartup": 0, "m_midAirJumpConstantTime": 0}
		for k, v in esperado.items():
			self.assertEqual(t[k], v, k)
		# o que um personagem não define vem do CharacterData.<init> / InteractiveSpriteStats.<init>
		pd = self.m["personagem"]["estatisticas_padrao"]
		esperado = {"knee_x_offset": 11, "knee_y_offset": -25, "accel_rate_air": 0.7, "decel_rate_air": -0.15,
			"max_jump": 1, "crouchWalkSpeed": 0, "midAirHover": 0, "groundToAirMultiplier": 1, "accel_start_dash": -1}
		for k, v in esperado.items():
			self.assertEqual(pd[k], v, k)
		# literais lidos dentro dos métodos portados, cada um com o método de onde saiu
		lit = self.m["personagem"]["literais"]
		for nome in ("toque_duplo_janela", "freio_minimo", "passo_grande_a_partir", "passos_grandes", "parede_x",
				"parede_y", "borda_espera", "borda_distancia_max", "pulo_ar_sem_direcao", "pulo_subida_max",
				"derrapada_virar_ate", "agachar_da_arrancada_apos"):
			self.assertIn(nome, lit)
			self.assertIn(".", lit[nome]["metodo"])
			self.assertIsInstance(lit[nome]["valor"], (int, float))
		self.assertEqual(lit["toque_duplo_janela"]["valor"], 6)
		# constantes de classe do Character.<cinit> e o decaimento do recuo (InteractiveSprite.<init>)
		cl = self.m["personagem"]["classe"]
		self.assertAlmostEqual(cl["HEAVY_KNOCKBACK_THRESHOLD"], 2.4 * 3.488, places=6)
		self.assertEqual(cl["HEAVY_KNOCKBACK_HITLAG_THRESHOLD"], 16)
		self.assertEqual(cl["CROWD_AWE_KNOCKBACK_THRESHOLD"], 35)
		self.assertAlmostEqual(self.m["personagem"]["weight2"], 3.488 * 0.051, places=6)
		self.assertEqual(lit["freio_minimo"]["valor"], 0.5)
		self.assertEqual(lit["pulo_ar_sem_direcao"]["valor"], 0.3)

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

	def test_gaveta_solida(self):
		# as peças de terreno se sobrepõem (as duas instâncias da gaveta entre y 524 e 568): o chão sólido é a
		# união delas, como o hitTestPoint peça por peça do SSF2, não um preenchimento par/ímpar de tudo junto
		from PIL import Image
		ms = self.p["mascara_solida"]
		with Image.open(LUTA / ms["png"]) as im:
			im = im.convert("L")
			x0, y0 = ms["pos"]
			k = ms["px_por_unidade"]
			for x in (590.0, 620.0, 650.0):
				for y in range(530, 566, 4):
					self.assertGreater(im.getpixel((int((x - x0) * k), int((y - y0) * k))), 127, "vão na gaveta em (%s, %s)" % (x, y))

	def test_espessura_das_plataformas(self):
		# o SSF2 testa a plataforma por ponto no shape: a espessura sai da máscara da própria peça
		for s in self.p["superficies"]:
			if s["tipo"] == "plataforma":
				self.assertGreater(s["espessura"], 1.0, s["peca"])
				self.assertLess(s["espessura"], 40.0, s["peca"])
		p34 = [s for s in self.p["superficies"] if s["peca"] == "platform_34"]
		for s in p34:
			self.assertAlmostEqual(s["espessura"], 12.0, delta=0.6)
		# cada instância de peça é uma plataforma: as 5 prateleiras da estante são uma só, as 2 platform_34 não
		self.assertEqual(len({s["instancia"] for s in p34}), 2)
		self.assertEqual(len({s["instancia"] for s in self.p["superficies"] if s["peca"] == "platform_27"}), 1)

	def test_borda(self):
		self.assertEqual(len(self.p["bordas"]), 1)
		self.assertEqual(self.p["bordas"][0]["lado"], -1)
		# o retângulo do ledge_mc_left (o SSF2 testa a "mão" do lutador contra ele)
		x, y, w, h = self.p["bordas"][0]["caixa"]
		self.assertGreater(w, 0)
		self.assertGreater(h, 0)
		bx, by = self.p["bordas"][0]["pos"]
		self.assertTrue(x - 1 <= bx <= x + w + 1 and y - 1 <= by <= y + h + 1)

	def test_camadas(self):
		self.assertGreaterEqual(len(self.p["camadas"]), 3)
		for c in self.p["camadas"]:
			self.assertTrue((LUTA / c["png"]).exists(), c["png"])

	def camada(self, nome):
		return next(c for c in self.p["camadas"] if c["png"] == "desk/%s.png" % nome)

	def alfa(self, c, x, y):
		from PIL import Image
		with Image.open(LUTA / c["png"]) as im:
			k = c["escala"]
			px = (int((x - c["pos"][0]) * k), int((y - c["pos"][1]) * k))
			if not (0 <= px[0] < im.width and 0 <= px[1] < im.height):
				return 0
			return im.convert("RGBA").getpixel(px)[3]

	def test_camadas_sem_colisao_invisivel(self):
		# drawerTerrainGround_41 e lampSlopeTerrain* têm visible = false no quadro 1 (como desk_terrain_35): o
		# terreno desenhado fica vazio onde só elas estão
		t = self.camada("terreno")
		for x, y in ((600, 540), (650, 450), (600, 600), (335, 100), (485, 100)):
			self.assertEqual(self.alfa(t, x, y), 0, "colisão invisível desenhada em (%s, %s)" % (x, y))

	def test_gavetas_abertas(self):
		# StageData.startGame2 inicializa os inimigos antes do desk.initialize (que destrói o das gavetas com os
		# perigos desligados): o DeskDrawer.initialize já pôs as gavetas em "open", o que bate com o drawersTerrain
		# sólido (os degraus de x 572 a 690)
		self.assertEqual(self.p.get("rotulos_iniciais"), {"background": {"drawers": "open"}, "foreground": {"drawers": "open"}})
		f = self.camada("frente")
		for x, y in ((600, 510), (660, 455)):
			self.assertGreater(self.alfa(f, x, y), 0, "frente da gaveta aberta em (%s, %s)" % (x, y))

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


def sons_dos_scripts(animacoes: dict, chave: str = None) -> set:
	"""Sons tocados pelos scripts de quadro (playSound com nome literal)."""
	out = set()
	for a in animacoes.values():
		linha = a.get(chave, a) if chave else a
		listas = list((linha or {}).get("scripts", {}).values()) + list((linha or {}).get("rotinas", {}).values())
		while listas:
			for c in listas.pop():
				if c[0] == "playSound" and len(c) > 1 and isinstance(c[1], str):
					out.add(c[1])
				elif c[0] == "se":  # os dois caminhos de uma condição
					listas += [c[2], c[3]]
	return out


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

	def test_maos(self):
		# a caixa "hand" de cada quadro (o SSF2 agarra a borda com ela)
		for i, d in self.l.items():
			for r in ("jump", "fall"):
				maos = [c["mao"] for c in d["animacoes"][r]["caixas"] if c.get("mao")]
				self.assertTrue(maos, "%s %s sem mão" % (i, r))
				for m in maos:
					self.assertEqual(len(m), 4)
					self.assertGreater(m[2], 0)

	def test_agarre(self):
		# o agarrão do SSF2 pega com o grabBox e segura o adversário no touchBox
		for i, d in self.l.items():
			cx = d["animacoes"]["grab"]["caixas"]
			self.assertTrue(any("agarre" in c for c in cx), "%s sem grabBox" % i)
			self.assertTrue(any("toque" in c for c in cx), "%s sem touchBox" % i)

	def test_linha_do_tempo(self):
		# sub-rótulos e scripts de quadro de cada stance (o motor decide estados por eles)
		mk = self.l["meta_knight"]["animacoes"]
		self.assertEqual(mk["fall"]["rotulos"], {"capeLoop": 1, "wingsLoop": 14})
		self.assertEqual(mk["fall"]["scripts"]["13"], [["stancePlayFrame", "capeLoop"]])
		self.assertEqual(mk["land"]["scripts"]["3"], [["endAttack"]])
		for i, d in self.l.items():
			for r, a in d["animacoes"].items():
				self.assertIn("rotulos", a, "%s %s" % (i, r))
				for q, cmds in a["scripts"].items():
					self.assertLess(int(q), a["quadros"], "%s %s" % (i, r))
					for c in cmds:
						if c[0] == "stancePlayFrame" and isinstance(c[1], str):
							self.assertIn(c[1], a["rotulos"], "%s %s quadro %s" % (i, r, q))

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
			citados |= sons_dos_scripts(d["animacoes"])  # passos, pouso, pulo, arrancada…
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
			if "fonte" in g:
				continue  # golpe de outro lutador (GolpesNovos)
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

	def test_maos_do_mario(self):
		# o estagiário agarra a borda com a caixa "hand" do Mario no mesmo rótulo (números do Mario)
		for r in ("jump", "fall"):
			maos = [c["mao"] for c in self.d["animacoes"][r]["caixas"] if c.get("mao")]
			self.assertTrue(maos, r)
			self.assertEqual(len(maos[0]), 4)

	def test_toque_do_mario(self):
		# o estagiário segura o agarrado no touchBox do Mario (quadro "grabbed")
		t = self.d["toque_agarre"]
		self.assertEqual(len(t), 4)

	def test_linha_do_mario(self):
		# a lógica dos estados de movimento do estagiário segue a linha do tempo do Mario no mesmo rótulo
		run = self.d["animacoes"]["run"]["linha_mario"]
		self.assertEqual(run["quadros"], 31)
		self.assertEqual(run["rotulos"], {"run": 0, "dash": 15, "turn": 21})
		self.assertEqual(run["scripts"]["20"], [["stancePlayFrame", "run"]])
		self.assertEqual(self.d["animacoes"]["land"]["linha_mario"]["scripts"]["2"], [["endAttack"]])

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


# golpe novo do estagiário -> (DAT, símbolo, rótulo no SWF da fonte, chargetime_max)
FONTES_NOVAS = {
	"a_rajada": ("DAT162", "meta_knight", "a", None),
	"b_carregado": ("DAT114", "dkong", "b", 60),
	"b_carregado_air": ("DAT114", "dkong", "b_air", 60),
	"b_forward_carregado": ("DAT362", "pikachu", "b_forward", 45),
	"b_forward_carregado_air": ("DAT362", "pikachu", "b_forward_air", 45),
	"b_down_carregado": ("DAT144", "ichigo", "b_down", 12),
}
EVIDENCIA_DAS_FONTES = {"DAT114": "donkey_kong", "DAT362": "pikachu", "DAT144": "ichigo"}


def chamadas(x, out: list) -> list:
	"""Todas as chamadas ([nome, args…]) de scripts/rotinas, inclusive dentro de "se"."""
	if isinstance(x, list):
		if x and isinstance(x[0], str):
			out.append(x)
		for y in x:
			chamadas(y, out)
	elif isinstance(x, dict):
		for y in x.values():
			chamadas(y, out)
	return out


class GolpesNovos(unittest.TestCase):
	def setUp(self):
		self.d = carregar("estagiario/lutador.json")

	def test_golpes_carregados_do_ssf2(self):
		for r, (dat, simbolo, rotulo, carga) in FONTES_NOVAS.items():
			g = self.d["golpes"].get(r)
			self.assertIsNotNone(g, r)
			self.assertEqual(g["fonte"], {"dat": dat, "simbolo": simbolo, "rotulo": rotulo}, r)
			at = self.d["ataques"][g["ataque"]]
			self.assertIn(g["caixa"], at["attackBoxes"], r)
			a = self.d["animacoes"][r]
			if carga is not None:
				self.assertEqual(at["chargetime_max"], carga, r)
				self.assertIn("charging", a["rotulos"], r)
			# sem a voz de outro lutador
			self.assertEqual([k for k in at if k.startswith("attackVoice")], [], r)
			cs = chamadas([a.get("scripts", {}), a.get("rotinas", {})], [])
			self.assertEqual([c for c in cs if c[0] == "playVoiceSound"], [], r)

	def test_rajada_do_meta_knight(self):
		a = self.d["animacoes"]["a_rajada"]
		self.assertEqual(a["rotulos"], {"again": 1, "finish": 14})
		# Jab_26.frame15: `this.jabFinishStats = {…}` antes dos updateAttackBoxStats (o extrator perdia objetos)
		fim = [c for c in a["scripts"]["14"] if c[0] == "set" and c[1] == "jabFinishStats"]
		self.assertEqual(len(fim), 1)
		self.assertEqual((fim[0][2]["damage"], fim[0][2]["direction"], fim[0][2]["power"], fim[0][2]["kbConstant"]),
			(3, 45, 55, 115))

	def test_sons_e_efeitos_dos_golpes_novos(self):
		# os golpes novos vêm com os sons e efeitos deles no SSF2 (exportados de verdade, não omitidos)
		c = carregar("comum/comum.json")
		sons, efeitos = set(), set()
		for r in FONTES_NOVAS:
			at = self.d["ataques"][self.d["golpes"][r]["ataque"]]
			sons |= {v for k, v in at.items() if k.startswith("attackSound") and k.endswith("_id")}
			sons |= {b["effectSound"] for b in at["attackBoxes"].values() if isinstance(b.get("effectSound"), str)}
			a = self.d["animacoes"][r]
			for ch in chamadas([a.get("scripts", {}), a.get("rotinas", {})], []):
				if ch[0] in ("playSound", "attachEffect") and len(ch) > 1 and isinstance(ch[1], str):
					(sons if ch[0] == "playSound" else efeitos).add(ch[1])
		self.assertTrue(sons and efeitos)
		self.assertEqual(sons - set(c["sons"]), set())
		self.assertEqual(efeitos - set(c["efeitos"]) - set(c["misc"]), set())

	def test_brilho_da_carga(self):
		# o Soco Gigante não usa a barra (useChargeBar false no DAT114): carrega com o brilho de carga do motor
		# (charge_glow, o mesmo do smash), que o script tira com removeChargeEffect
		self.assertFalse(self.d["ataques"][self.d["golpes"]["b_carregado"]["ataque"]]["useChargeBar"])
		a = self.d["animacoes"]["b_carregado"]
		self.assertIn(["removeChargeEffect"], chamadas([a["scripts"]], []))
		self.assertIn("charge_glow", carregar("comum/comum.json")["misc"])

	def test_animacao_propria_por_golpe(self):
		# cada golpe de ataque tem a sua animação do atlas (a variante _air de um carregado conta como o mesmo golpe)
		ataques = set(self.d["golpes"]) | {"b", "grab", "pummel"}
		dono = {}
		for r in sorted(ataques):
			g = r[:-4] if r.endswith("_carregado_air") else r
			for prefixo in self.d["animacoes"][r]["atlas"]:
				self.assertIn(dono.setdefault(prefixo, g), (g,), "%s e %s usam %s" % (dono[prefixo], g, prefixo))

	def test_sem_arma_desenhada(self):
		# animações em que o Dead Cells desenha a arma junto do corpo (florete, tesoura, faca, adaga, incensário):
		# o material é o da pele, então o indices.json não as pega
		armas = re.compile(r"^(atkRapier|rapierCombo|scissorsAtk|atkKnife|atkBackStabber|AtkShamanicIncense)")
		for r, a in self.d["animacoes"].items():
			self.assertEqual([p for p in a.get("atlas", []) if armas.match(p)], [], r)

	def test_carregados_cobrem_a_fonte(self):
		for r in FONTES_NOVAS:
			a = self.d["animacoes"][r]
			self.assertTrue(all(0 <= q < a["quadros"] for q in a["rotulos"].values()), r)
			self.assertTrue(all(int(q) < a["quadros"] for q in a["scripts"]), r)

	def test_evidencia_das_fontes_novas(self):
		ev = json.loads(EVIDENCIAS.read_text(encoding="utf-8"))
		for ident in EVIDENCIA_DAS_FONTES.values():
			self.assertTrue(ev.get(ident), ident)
			texto = (ROOT / "docs" / "rea" / ("ssf2_luta_%s_evidence.json" % ident)).read_text(encoding="utf-8")
			for e in ev[ident]:
				self.assertIn(e, texto, ident)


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

	def test_placar(self):
		# DamageCounter do DAT55: o número no damageMC_holder (o pulso é o rótulo "throb" até o fim), o "%", 5 ícones de
		# vida; e os números do InteractiveSprite.setDamage e do HudMenu.spaceHealthBoxes, conferidos na ABC
		p = self.c["hud"]["placar"]
		self.assertEqual(len(p["vidas"]), 5)
		self.assertEqual(len(p["pulso"]), 13)
		self.assertAlmostEqual(p["pulso"][0][0], 1.5, places=2)
		self.assertEqual(p["pulso"][-1][6:], [1.0, 1.0, 1.0, 0, 0, 0])
		for campo in ("dano", "porcento"):
			self.assertGreater(p[campo]["texto"]["altura"], 0)
			self.assertEqual(len(p[campo]["texto"]["limites"]), 4)
		self.assertEqual(p["numeros"], {"teto": 999, "um_abaixo_de": 1.5, "cor_escala": 300, "cor_vermelho": 0.6,
			"cor_escurece": 128, "x0": -275, "passo": 150, "y": 133.5})
		for ident in ("meta_knight", "ganondorf", "estagiario"):
			self.assertEqual(len(self.c["hud"]["estoque_origem"][ident]), 2)

	def test_efeitos_dos_scripts(self):
		# todo efeito que os scripts de quadro dos lutadores pedem (attachEffect, nos dois caminhos das condições e nas
		# rotinas) foi exportado, ou está em efeitos_omitidos (não existe no DAT75 nem no SWF do próprio lutador)
		tem = set(self.c["efeitos"]) | set(self.c["misc"]) | set(self.c.get("efeitos_omitidos", []))
		faltam = set()
		for ident in ("meta_knight", "ganondorf", "estagiario"):
			d = carregar("%s/lutador.json" % ident)
			for a in d["animacoes"].values():
				for ln in [a] + ([a["linha_mario"]] if isinstance(a.get("linha_mario"), dict) else []):
					pilha = list((ln.get("scripts") or {}).values()) + list((ln.get("rotinas") or {}).values())
					while pilha:
						for c in pilha.pop():
							if not isinstance(c, list) or not c:
								continue
							if c[0] == "attachEffect" and len(c) > 1 and isinstance(c[1], str) and c[1] not in tem:
								faltam.add(c[1])
							elif c[0] == "se" and len(c) > 3:
								pilha += [c[2], c[3]]
		self.assertEqual(faltam, set())

	def test_fonte_texto(self):
		# a Nimbus Sans T Black Condensed do placar, inteira (DAT67), para legendas e telas em português
		rel = self.c["fonte_texto"].replace("res://assets/rea/ssf2/luta/", "")
		fnt = (LUTA / rel).read_text(encoding="utf-8")
		ids = {int(m) for m in re.findall(r"^char id=(\d+)", fnt, re.M)}
		for c in "AZaz09%!?çãõáéíóúâêôÁÉÇ":
			self.assertIn(ord(c), ids, c)
		self.assertTrue((LUTA / rel).with_suffix(".png").exists())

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

	def test_sons_dos_scripts_do_estagiario(self):
		# os scripts da linha do tempo do Mario tocam sons; os do banco comum entram, os do Mario ficam de fora
		e = carregar("estagiario/lutador.json")
		for som in sons_dos_scripts(e["animacoes"], "linha_mario"):
			self.assertTrue(som in self.c["sons"] or som in self.c["sons_omitidos"], som)
		self.assertIn("grab_swing4", self.c["sons"])  # do banco comum (DAT141); jump_common é do SWF do Mario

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

	def test_importacao_em_dia(self):
		# o Godot rodando o jogo direto (godot --path .) não reimporta PNG alterado: sem isto a cena desenha a arte
		# velha (as gavetas fechadas e as peças de colisão do palco antigo). source_md5 do .godot/imported = md5 do PNG
		import hashlib
		velhos = []
		for imp in sorted(LUTA.rglob("*.import")):
			achado = re.search(r'^path(?:\.\w+)?="res://([^"]+)"', imp.read_text(encoding="utf-8"), re.M)
			if achado is None:
				continue
			md5 = ROOT / (achado.group(1).rsplit(".", 1)[0] + ".md5")
			if not md5.exists():
				continue  # nunca importado: a cena lê o PNG direto
			fonte = imp.with_suffix("")
			esperado = hashlib.md5(fonte.read_bytes()).hexdigest()
			if ('source_md5="%s"' % esperado) not in md5.read_text(encoding="utf-8"):
				velhos.append(str(fonte.relative_to(LUTA)))
		self.assertEqual(velhos, [], "importação desatualizada: rode godot --headless --path . --import")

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
