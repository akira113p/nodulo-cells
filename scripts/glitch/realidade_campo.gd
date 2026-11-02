extends RefCounted
## O campo de instabilidade da realidade (contas puras, testadas; o desenho fica em realidade.gd). Um evento nasce num ponto do mundo e se
## espalha como uma frente: cada objeto do cenário (peça de decoração, parede, chão, personagem, prédio ou céu que se vê pela janela) é
## alcançado quando a frente chega (distância / velocidade) mais um atraso da sua categoria, então a ordem é a da direção de arte: a mesa,
## os objetos e os personagens, a parede, o chão, e por último o exterior. Quando alcançado, o objeto passa por operadores sorteados por
## quadro preso (12 por segundo) e por uma semente: deslocar, duplicar (outra versão da realidade), escorrer (faixas verticais de tinta),
## placas (cacos poligonais), inclinar, inverter, trocar a paleta e sumir. Nada é guardado nem alterado no objeto: a distorção só existe
## na hora de desenhar, então quando o evento acaba o objeto volta ao que era sem precisar de restauração.

const Aranha := preload("res://scripts/glitch/glitch_aranhaverso.gd")
const CAMINHO := "res://data/instabilidade.json"
const SUBIDA := 0.25  # tempo que um objeto leva para chegar à força total depois de alcançado
const QUEDA := 0.6  # o evento some em tantos segundos antes do fim
const FUNDO_DO_FIM := Vector2(0.5, 1.4)  # janela (s antes do fim) em que parte dos objetos some e volta


static func carregar(caminho := CAMINHO) -> Dictionary:
	if not FileAccess.file_exists(caminho):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	return d if d is Dictionary else {}


## A categoria de um objeto pela camada do dc_world em que ele é desenhado.
static func categoria(camada: String) -> String:
	match camada:
		"wall":
			return "parede"
		"floor":
			return "chao"
		"actors", "actors_fx":
			return "ator"
		"backdrop", "backdrop_fx":
			return "exterior"
		"foreground", "foreground_fx":
			return "frente"
	return "prop"


static func quadro(t: float, fps: float = 12.0) -> int:
	return int(floor(t * maxf(fps, 1.0)))


static func sorteio(a: int, b: int) -> float:
	return fposmod(sin(float(a) * 12.9898 + float(b) * 78.233) * 43758.5453, 1.0)


## Um evento novo do preset `nome` (data/instabilidade.json), começando em `t0` (s do relógio de quem o guarda).
static func novo(cfg: Dictionary, nome: String, origem: Vector2, forca: float, semente: int, t0: float) -> Dictionary:
	var p: Dictionary = cfg.get("presets", {}).get(nome, {})
	if p.is_empty():
		return {}
	return {"preset": nome, "origem": origem, "forca": clampf(forca, 0.0, 1.0), "semente": semente, "t0": t0, "dur": float(p["dur"]), "vel": float(p["vel"]),
		"cats": p["categorias"]}


## Quando (s desde o começo do evento) a frente alcança um objeto de centro `centro` e categoria `cat`.
static func chegada(ev: Dictionary, cfg: Dictionary, centro: Vector2, cat: String) -> float:
	return centro.distance_to(ev["origem"]) / maxf(float(ev["vel"]), 1.0) + float(cfg.get("atraso", {}).get(cat, 0.0))


## A intensidade (0 a `forca` * peso da categoria) do evento sobre o objeto em `t` s desde o começo dele.
static func intensidade(ev: Dictionary, cfg: Dictionary, centro: Vector2, cat: String, t: float) -> float:
	var desde := t - chegada(ev, cfg, centro, cat)
	if desde < 0.0 or t >= float(ev["dur"]):
		return 0.0
	return float(ev["forca"]) * clampf(desde / SUBIDA, 0.0, 1.0) * clampf((float(ev["dur"]) - t) / QUEDA, 0.0, 1.0) * float(cfg.get("peso", {}).get(cat, 1.0))


## No fim do evento parte dos objetos some e volta, antes de tudo se curar.
static func sumindo(ev: Dictionary, id: int, t: float, cfg: Dictionary) -> bool:
	var resta := float(ev["dur"]) - t
	return resta > FUNDO_DO_FIM.x and resta < FUNDO_DO_FIM.y and sorteio(int(ev["semente"]) + id, quadro(t, float(cfg.get("fps", 12))) * 5 + 4) < 0.45


## O que fazer com o objeto `id` (estável por objeto) de tamanho `tam` neste quadro: {off, copias[{off, cor}], escorrer (colunas), comp, placas,
## rot, esc, skew, inverter, paleta, sumir}. Determinístico por (semente, objeto, quadro). `reduzido` corta placas, escorrer e inverter.
static func operador(ev: Dictionary, cfg: Dictionary, id: int, cat: String, inten: float, t: float, tam: Vector2, reduzido := false) -> Dictionary:
	var op := {"off": Vector2.ZERO, "copias": [], "escorrer": 0, "comp": 0.0, "placas": 0, "rot": 0.0, "esc": Vector2.ONE, "skew": 0.0, "inverter": false,
		"paleta": Color.WHITE, "sumir": false}
	if inten <= 0.01:
		return op
	var f := quadro(t, float(cfg.get("fps", 12)))
	var sem := int(ev["semente"]) + id
	if sumindo(ev, id, t, cfg):
		op["sumir"] = true
		return op
	if sorteio(sem, f * 11 + 1) < lerpf(0.35, 0.08, clampf(inten, 0.0, 1.0)):
		return op  # quadro limpo: o efeito vem em rajadas e volta ao normal
	var w: Dictionary = (ev["cats"] as Dictionary).get(cat, {})
	var amp := float(cfg.get("amplitude", {}).get(cat, 20)) * inten
	var ang := sorteio(sem, f * 11 + 2) * TAU
	if sorteio(sem, f * 11 + 3) < float(w.get("deslocar", 0.0)) * (0.5 + 0.5 * inten):
		op["off"] = (Vector2(cos(ang), sin(ang) * 0.35) * amp * (0.4 + 0.6 * sorteio(sem, f * 11 + 4))).round()
	if sorteio(sem, f * 11 + 5) < float(w.get("duplo", 0.0)) * (0.35 + 0.65 * inten):
		var n := 1 + int(sorteio(sem, f * 11 + 6) * (1.0 + 2.0 * inten))
		var cores := Aranha.cores_copias(f + sem, mini(n, 3))
		for k in cores.size():
			var a2 := sorteio(sem, f * 11 + 7 + k) * TAU
			op["copias"].append({"off": (Vector2(cos(a2), sin(a2) * 0.35) * amp * (0.5 + 0.7 * sorteio(sem, f * 11 + 9 + k))).round(), "cor": Color(cores[k], 0.5)})
	if not reduzido:
		if sorteio(sem, f * 11 + 8) < float(w.get("escorrer", 0.0)) * (0.4 + 0.6 * inten):
			op["escorrer"] = clampi(int(tam.x / 6.0), 6, 28)
			op["comp"] = tam.y * (0.12 + 0.5 * inten)
		if sorteio(sem, f * 11 + 10) < float(w.get("placas", 0.0)) * inten:
			op["placas"] = 1 + int(sorteio(sem, f * 11 + 12) * (1.0 + 4.0 * inten))
		if sorteio(sem, f * 11 + 13) < float(w.get("inverter", 0.0)) * inten * 0.6:
			op["inverter"] = true
	if sorteio(sem, f * 11 + 14) < float(w.get("inclinar", 0.0)) * inten:
		op["rot"] = snappedf((sorteio(sem, f * 11 + 15) - 0.5) * 0.18 * inten, 0.0125)
		op["skew"] = snappedf((sorteio(sem, f * 11 + 16) - 0.5) * 0.2 * inten, 0.0125)
		op["esc"] = Vector2(snappedf(1.0 + (sorteio(sem, f * 11 + 17) - 0.5) * 0.12 * inten, 0.0625), snappedf(1.0 + (sorteio(sem, f * 11 + 18) - 0.5) * 0.12 * inten, 0.0625))
	if sorteio(sem, f * 11 + 19) < float(w.get("paleta", 0.0)) * inten:
		var cor: Color = Aranha.PALETA[int(sorteio(sem, f * 11 + 20) * float(Aranha.PALETA.size())) % Aranha.PALETA.size()]
		op["paleta"] = Color.WHITE.lerp(cor, 0.55)
	return op


## Os vértices de uma placa (polígono de 3 a 5 lados) dentro do retângulo de tamanho `tam`, em px a partir do canto de cima à esquerda.
static func placa(sem: int, k: int, tam: Vector2) -> PackedVector2Array:
	var c := Vector2(sorteio(sem, k * 7 + 1), sorteio(sem, k * 7 + 2)) * tam
	var n := 3 + int(sorteio(sem, k * 7 + 3) * 3.0)
	var raio := minf(tam.x, tam.y) * lerpf(0.15, 0.4, sorteio(sem, k * 7 + 4))
	var pts := PackedVector2Array()
	var base := sorteio(sem, k * 7 + 5) * TAU
	for v in n:
		var ang := base + TAU * float(v) / float(n) + (sorteio(sem, k * 7 + 6 + v) - 0.5) * 0.5
		var p := c + Vector2(cos(ang), sin(ang)) * raio
		pts.append(Vector2(clampf(p.x, 0.0, tam.x), clampf(p.y, 0.0, tam.y)).round())
	return pts
