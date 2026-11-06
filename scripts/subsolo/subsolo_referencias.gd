extends Node2D
## Referências de outros universos espalhadas pelas áreas do Subsolo (data/subsolo_referencias.json): props (blocos do
## Minecraft, itens do Smash), mensagens de chão no estilo do Dark Souls e telas de terminal, aparições curtas dos
## personagens extraídos (surgem, fazem o gesto do jogo deles e somem) e sons. Só assets do REA; Dark Souls é só texto.

const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")
const Limpo := preload("res://scripts/subsolo/subsolo_limpo.gd")
const Elenco := preload("res://scripts/subsolo/subsolo_elenco.gd")
const Homenagem := preload("res://scripts/subsolo/subsolo_homenagem.gd")
const CAMINHO := "res://data/subsolo_referencias.json"
const MC := "res://assets/rea/subsolo_minecraft/"
const SKIN_ESCALA := 3.3   # px do jogo por pixel da skin (o Steve fica com ~105 px, a altura do estagiário)
const GATE_TOPO := 0.3     # o portal do chão é visto de cima, achatado
const SONS_MC := "res://assets/rea/subsolo_minecraft/sons/"
const DS := "res://assets/rea/subsolo_darksouls/"
const FRASES_HEROBRINE := ["mundo 'Steve_01' alterado por: <null>", "bloco removido em (x,y,z): ninguém estava aqui", "jogador 'Herobrine' entrou no servidor", "backup restaurado... com um visitante a mais", "você não está sozinho neste andar", "chunk descarregado: olhe para trás"]
const DOOR_X := 2480.0
const DISTANCIA_GESTO := 160.0
const DISTANCIA_SOME := 250.0
const MORTE_ENTRA := 0.6
const MORTE_FICA := 1.6
const MORTE_SAI := 0.8

signal som_tocado(id: String)

var _dados := {}
var _itens: Array = []
var _area := {}
var _elenco := {}
var _tex := {}
var _t := 0.0
var _jogador := Vector2.ZERO
var _morte_t := -1.0
var vfx: Node2D          # SubsoloVfx (explosões e faíscas das referências)
var sub: Node            # DcSubsolo (sons do catálogo)
var sacrificio: Node     # letterbox e câmera lenta do aceno do Steve
var jogador_no: Node     # o estagiário (o bumper o empurra)
var chuva: Node2D        # a gravidade invertida da alavanca
var fx: Node2D           # efeitos pixel animados (SubsoloFx)
var _lenta_ate := 0
var _lenta_ativa := false
var _camada: CanvasLayer
var _overlay: Node2D


static func carregar() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(CAMINHO))


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dados = carregar()
	for p in Elenco.carregar():
		_elenco[String(p["id"])] = p
	_camada = CanvasLayer.new()
	_camada.layer = 57
	add_child(_camada)
	_overlay = Node2D.new()
	_overlay.draw.connect(_desenhar_morte)
	_camada.add_child(_overlay)


## Monta as referências da área ("" limpa).
func area(id: String) -> void:
	_itens.clear()
	_area = Mapa.area(id) if id != "" else {}
	if _area.is_empty():
		queue_redraw()
		return
	for r in _dados["referencias"]:
		if String(r["area"]) != id or String(r["tipo"]) in Limpo.tipos_barrados(id):
			continue
		var it := {"r": r, "alfa": 1.0 if String(r["tipo"]) in ["prop", "portal_end", "bloco_some", "piramide"] else 0.0, "seq": -1.0, "feito": false, "x": float(r["x"]), "gestos": 0, "gesto_t": -1.0, "tocado": false, "sumiu": false, "tempo": randf() * 2.0, "olha": 1}
		if String(r["tipo"]) == "aparicao":
			_carregar_personagem(it)
		match String(r["tipo"]):
			"bloco_some":
				it["visto"] = false
				it["falta"] = 0
			"enderman":
				it["pontos"] = (r["pontos"] as Array).duplicate()
				it["ponto"] = 0
				it["espera"] = 1.0
			"bumper":
				it["alfa"] = 1.0
				it["pulso"] = 0.0
			"armadilha":
				it["alfa"] = 1.0
				it["armada"] = true
				it["preso"] = 0.0
			"alavanca":
				it["alfa"] = 1.0
				it["ligada"] = false
			"herobrine":
				it["aparicoes"] = 0
				it["frase"] = ""
				it["espera"] = 0.0
		_itens.append(it)
	_restaurar_lenta()
	queue_redraw()


func _carregar_personagem(it: Dictionary) -> void:
	var p: Dictionary = _elenco[String(it["r"]["personagem"])]
	it["p"] = p
	for tipo in ["idle", "gesto"]:
		var arq := String(p["arquivos"][tipo]["arquivo"])
		if not _tex.has(arq):
			_tex[arq] = load(arq) as Texture2D


func _item(id: String) -> Dictionary:
	for it in _itens:
		if String(it["r"]["id"]) == id:
			return it
	return {}


func alfa_de(id: String) -> float:
	return float(_item(id).get("alfa", 0.0))


func gestos_de(id: String) -> int:
	return int(_item(id).get("gestos", 0))


func morreu() -> void:
	_morte_t = 0.0
	_overlay.queue_redraw()


func morrendo() -> bool:
	return _morte_t >= 0.0


func _base_y(r: Dictionary) -> float:
	if r.has("plataforma"):
		return float(_area["plataformas"][int(r["plataforma"])]["top_y"])
	return float(_area["ground_y"])


func _pos(r: Dictionary) -> Vector2:
	return Vector2(float(r["x"]), _base_y(r))


func avancar(dt: float, jogador: Vector2) -> void:
	_t += dt
	_jogador = jogador
	if _morte_t >= 0.0:
		_morte_t += dt
		if _morte_t > MORTE_ENTRA + MORTE_FICA + MORTE_SAI:
			_morte_t = -1.0
		_overlay.queue_redraw()
	if _area.is_empty():
		return
	for it in _itens:
		var r: Dictionary = it["r"]
		var base := _pos(r)
		if String(r["tipo"]) in ["herobrine", "olhos", "enderman"]:
			base.x = float(it["x"])  # estes mudam de lugar
		var d := jogador.distance_to(base)
		it["tempo"] = float(it["tempo"]) + dt
		match String(r["tipo"]):
			"texto":
				var alvo := clampf(1.0 - (absf(jogador.x - base.x) - 300.0) / 350.0, 0.0, 1.0) if absf(jogador.y - base.y) < 400.0 else 0.0
				it["alfa"] = move_toward(float(it["alfa"]), alvo, dt * 3.0)
			"som":
				if not bool(it["tocado"]) and jogador.x >= base.x:
					it["tocado"] = true
					_tocar(String(r["arquivo"]), float(r.get("db", -8.0)))
					som_tocado.emit(String(r["id"]))
			"aparicao":
				_aparicao(it, base, d, dt)
			"prop":
				_prop_vivo(it, base, d, dt)
			"olhos", "herobrine":
				_assombro(it, base, d, dt)
			"corrida":
				_corrida(it, base, d, dt)
			"creeper":
				_creeper(it, base, d, dt)
			"portal_end":
				_portal(it, base, d, dt)
			"bloco_some":
				_bloco_some(it, base, d)
			"enderman":
				_enderman(it, base, d, dt)
			"bumper":
				_bumper(it, base, d, dt)
			"armadilha":
				_armadilha(it, base, dt)
			"fenda":
				_fenda(it, base, dt)
			"monstro":
				var alvo := clampf(1.0 - (absf(jogador.x - base.x) - 300.0) / (float(r.get("ver", 1100.0)) - 300.0), 0.0, 1.0)
				it["alfa"] = move_toward(float(it["alfa"]), alvo, dt * 1.5)
	if _lenta_ativa and Time.get_ticks_msec() >= _lenta_ate:
		_restaurar_lenta()
	queue_redraw()


func _aparicao(it: Dictionary, base: Vector2, d: float, dt: float) -> void:
	if bool(it["sumiu"]):
		return
	var r: Dictionary = it["r"]
	var feito := int(it["gestos"]) > 0 and float(it["gesto_t"]) < 0.0
	var alvo := 1.0 if d < float(r.get("ver", 800.0)) else 0.0
	if feito and d > DISTANCIA_SOME:
		alvo = 0.0
	it["alfa"] = move_toward(float(it["alfa"]), alvo, dt * 1.5)
	if feito and d > DISTANCIA_SOME and float(it["alfa"]) <= 0.0:
		it["sumiu"] = true
	it["olha"] = 1 if _jogador.x >= base.x else -1
	if d < DISTANCIA_GESTO and int(it["gestos"]) == 0 and float(it["alfa"]) > 0.5:
		it["gestos"] = 1
		it["gesto_t"] = 0.0
	if float(it["gesto_t"]) >= 0.0:
		it["gesto_t"] = float(it["gesto_t"]) + dt
		var f: Dictionary = it["p"]["arquivos"]["gesto"]
		if float(it["gesto_t"]) >= float(f["frames"]) / maxf(float(f["fps"]), 1.0):
			it["gesto_t"] = -1.0


## prop vivo: flutua e, se for a Smash Ball, estoura quando o estagiário encosta
func _prop_vivo(it: Dictionary, base: Vector2, d: float, dt: float) -> void:
	var r: Dictionary = it["r"]
	if bool(it["feito"]):
		return
	if String(r.get("toque", "")) == "estoura" and _jogador.distance_to(base + Vector2(0.0, -float(r.get("dy", -40.0)))) < 56.0:
		it["feito"] = true
		it["alfa"] = 0.0
		if vfx != null:
			vfx.faisca(base + Vector2(0.0, float(r.get("dy", -40.0))), 4.0)
			vfx._flash(0.4)
		_fx("acerto_magico", base + Vector2(0.0, -float(r.get("dy", 40.0))), 1.3, Color(0.7, 0.8, 1.0))
		_fx("explosao_b", base + Vector2(0.0, -float(r.get("dy", 40.0))), 0.6)
		_tocar("res://assets/rea/ssf2/sons/starkosound.ogg", -8.0)


## Herobrine (e os olhos dele no escuro): aparece de longe, perfeitamente parado, e some num quadro quando alguém chega perto;
## depois reaparece ainda mais longe (até `max` vezes), com uma frase de terminal diferente a cada aparição
func _assombro(it: Dictionary, base: Vector2, d: float, dt: float) -> void:
	var r: Dictionary = it["r"]
	if float(it.get("espera", 0.0)) > 0.0:
		it["espera"] = float(it["espera"]) - dt
		return
	if bool(it["feito"]):
		return
	var perto := float(r.get("some_em", 380.0))
	if d < perto and float(it["alfa"]) > 0.0:
		it["alfa"] = 0.0
		if String(r["tipo"]) == "herobrine" and int(it["aparicoes"]) < int(r.get("max", 3)):
			# reaparece mais longe, do lado para onde o estagiário está indo
			var dir := 1.0 if _jogador.x >= float(it["x"]) else -1.0
			it["x"] = clampf(_jogador.x + dir * (perto + 420.0 + 160.0 * float(it["aparicoes"])), 40.0, float(_area["largura"]) - 40.0)
			it["espera"] = 3.5
			if not r.has("plataforma"):
				it["alfa"] = 0.0
		else:
			it["feito"] = true
		return
	var alvo := 1.0 if d > perto + 40.0 and d < float(r.get("ver", 950.0)) else 0.0
	if alvo > 0.0 and float(it["alfa"]) <= 0.0 and String(r["tipo"]) == "herobrine":
		it["aparicoes"] = int(it["aparicoes"]) + 1
		it["frase"] = String(FRASES_HEROBRINE[(int(it["aparicoes"]) * 2 + int(float(r["x"]))) % FRASES_HEROBRINE.size()])
		_tocar(SONS_MC + ("caverna_1.ogg" if int(it["aparicoes"]) % 2 == 1 else "caverna_2.ogg"), -9.0)
	it["alfa"] = move_toward(float(it["alfa"]), alvo, dt * 2.5)


## Sonic cruza a tela correndo
func _corrida(it: Dictionary, base: Vector2, d: float, dt: float) -> void:
	if bool(it["feito"]):
		return
	if float(it["seq"]) < 0.0:
		if absf(_jogador.x - base.x) < float(it["r"].get("ver", 1000.0)):
			it["seq"] = 0.0
			it["x"] = _jogador.x - 900.0
			var voz: Array = _elenco["sonic"].get("vozes", [])
			if voz.size() > 2:
				_tocar(String(voz[2]), -5.0)
		return
	it["seq"] = float(it["seq"]) + dt
	it["x"] = float(it["x"]) + 1500.0 * dt
	it["alfa"] = 1.0
	if float(it["seq"]) > 2.4:
		it["feito"] = true
		it["alfa"] = 0.0


## Creeper: aparece, chega perto, incha e explode (de mentira: só o efeito)
func _creeper(it: Dictionary, base: Vector2, d: float, dt: float) -> void:
	if bool(it["feito"]):
		return
	if float(it["seq"]) < 0.0:
		it["alfa"] = move_toward(float(it["alfa"]), 1.0 if d < float(it["r"].get("ver", 900.0)) else 0.0, dt * 2.0)
		if float(it["alfa"]) > 0.02 and not bool(it["tocado"]):
			it["tocado"] = true
			_tocar(SONS_MC + "creeper_chiado.ogg", -8.0)  # o aviso: o chiado vem antes de ele aparecer por inteiro
		if d < 280.0 and float(it["alfa"]) > 0.5:
			it["seq"] = 0.0
			_tocar(SONS_MC + "creeper_pavio.ogg", -5.0)
		return
	it["seq"] = float(it["seq"]) + dt
	if float(it["seq"]) >= 1.5:
		it["feito"] = true
		it["alfa"] = 0.0
		if vfx != null:
			vfx.faisca(base + Vector2(0.0, -30.0), 4.0)
			vfx._flash(0.4)
		_fx("expl_4", base + Vector2(0.0, -70.0), 1.3, Color(0.8, 1.0, 0.8))
		_fx("explosao_a", base + Vector2(0.0, -50.0), 0.4)
		_tocar(SONS_MC + "explosao.ogg", -5.0)
		if jogador_no != null and _jogador.distance_to(base) < 150.0 and sub != null and sub.has_method("dano"):
			sub.dano(18.0, base)


## Portal do End 2D: os olhos de Ender entram um a um, o portal acende e o Steve sai dele andando
func _portal(it: Dictionary, base: Vector2, d: float, dt: float) -> void:
	var dx := absf(_jogador.x - base.x)
	if float(it["seq"]) < 0.0:
		if dx < float(it["r"].get("ver", 760.0)):
			it["seq"] = 0.0
		return
	var antes := float(it["seq"])
	it["seq"] = antes + dt
	var depois := float(it["seq"])
	# um olho de Ender a cada 0,5 s; o portal acende; passos na grama enquanto o Steve anda; o sino quando ele acena
	for k in 8:
		var te := 0.5 * float(k)
		if antes < te and depois >= te:
			_tocar(SONS_MC + "olho_ender_%d.ogg" % (1 + k % 3), -8.0)
	if antes < 3.6 and depois >= 3.6:
		_tocar(SONS_MC + "portal_ativa.ogg", -6.0)
	if depois >= 5.6 and depois < 9.0 and int(depois * 2.2) != int(antes * 2.2):
		_tocar(SONS_MC + "passo_grama_%d.ogg" % (1 + int(depois * 2.2) % 2), -10.0)
	if antes < 8.2 and depois >= 8.2:
		_tocar(SONS_MC + "sino.ogg", -9.0)
		_cinema_aceno()
	if antes < 4.8 and float(it["seq"]) >= 4.8 and vfx != null:
		vfx.faisca(base + Vector2(0.0, -20.0), 3.0)


func _fx(nome: String, pos: Vector2, escala := 1.0, cor := Color.WHITE, laco := false, aditivo := true, base := false, vida := -1.0) -> int:
	return fx.tocar(nome, pos, escala, cor, laco, aditivo, base, vida) if fx != null else -1


## o Steve acena: letterbox e câmera lenta por uns 2,4 s (tempo real)
func _cinema_aceno() -> void:
	if sacrificio != null and sacrificio.has_method("letterbox_para"):
		sacrificio.letterbox_para(0.55)
	Engine.time_scale = 0.55
	_lenta_ativa = true
	_lenta_ate = Time.get_ticks_msec() + 2400


func _restaurar_lenta() -> void:
	if not _lenta_ativa:
		return
	_lenta_ativa = false
	Engine.time_scale = 1.0
	if sacrificio != null and sacrificio.has_method("letterbox_para"):
		sacrificio.letterbox_para(0.0)


func lenta_ativa() -> bool:
	return _lenta_ativa


## Blocos que somem: só depois de se afastar o estagiário percebe que um sumiu
func _bloco_some(it: Dictionary, base: Vector2, d: float) -> void:
	if d < 380.0:
		it["visto"] = true
	elif bool(it["visto"]) and d > 900.0 and int(it["falta"]) < int(it["r"].get("n", 3)) - 1:
		it["falta"] = int(it["falta"]) + 1
		it["visto"] = false


## Enderman: teletransporta entre os pontos; se o estagiário olha para ele, some (e volta depois, em outro ponto)
func _enderman(it: Dictionary, base: Vector2, d: float, dt: float) -> void:
	if float(it["espera"]) > 0.0:
		it["espera"] = float(it["espera"]) - dt
		it["alfa"] = move_toward(float(it["alfa"]), 0.0, dt * 6.0)
		return
	var pontos: Array = it["pontos"]
	var x := float(pontos[int(it["ponto"]) % pontos.size()])
	it["x"] = x
	var dist := absf(_jogador.x - x)
	var olhando := false
	if jogador_no != null and dist < 750.0:
		olhando = (float(jogador_no.get("facing")) > 0.0) == (x > _jogador.x)
	it["alfa"] = move_toward(float(it["alfa"]), 1.0 if dist < 1000.0 else 0.0, dt * 4.0)
	it["tempo"] = float(it["tempo"]) + dt
	it["olha"] = 1 if _jogador.x >= x else -1
	if float(it["alfa"]) > 0.9 and olhando:
		it["olhado"] = float(it.get("olhado", 0.0)) + dt
	else:
		it["olhado"] = 0.0
	if float(it.get("olhado", 0.0)) > 0.5 or (float(it["alfa"]) > 0.9 and int(float(it["tempo"]) * 0.3) != int(float(it["tempo"] - dt) * 0.3) and not olhando):
		# teletransporte: faíscas roxas onde estava
		if vfx != null:
			vfx.faisca(Vector2(x, base.y - 60.0), 2.0)
		_tocar(SONS_MC + "enderman_teleporte.ogg", -9.0)
		it["ponto"] = int(it["ponto"]) + 1
		it["espera"] = 2.2 if float(it.get("olhado", 0.0)) > 0.5 else 1.0
		it["olhado"] = 0.0


## Bumper do Smash: empurra o estagiário (sem dano)
func _bumper(it: Dictionary, base: Vector2, d: float, dt: float) -> void:
	it["pulso"] = maxf(0.0, float(it["pulso"]) - dt * 4.0)
	var centro := base + Vector2(0.0, -26.0)
	if jogador_no != null and _jogador.distance_to(centro) < 54.0 and float(it["pulso"]) <= 0.0:
		it["pulso"] = 1.0
		var dir := 1.0 if _jogador.x >= base.x else -1.0
		jogador_no.set("velocity", Vector2(dir * 430.0, -300.0))
		_tocar("res://assets/rea/ssf2/sons/ssb_hit2.ogg", -8.0)
		if vfx != null:
			vfx.faisca(centro, 2.0)


## Pit-fall do SSF2 escondido no chão: quem pisa fica enterrado por 1,2 s e perde 8 de vida, uma vez por passagem
## (a armadilha se rearma quando ele se afasta). Pular por cima não ativa.
func _armadilha(it: Dictionary, base: Vector2, dt: float) -> void:
	it["preso"] = maxf(0.0, float(it["preso"]) - dt)
	var dx := absf(_jogador.x - base.x)
	if not bool(it["armada"]):
		if dx > 140.0:
			it["armada"] = true
		return
	if jogador_no != null and dx < 22.0 and absf(_jogador.y - base.y) < 36.0:
		it["armada"] = false
		it["preso"] = 1.2
		_tocar("res://assets/rea/subsolo_minecraft/sons/pedra_quebra.ogg", -6.0)
		_fx("poeira_estrelas", base + Vector2(0.0, -24.0), 1.1, Color(0.8, 0.7, 0.5, 0.9), false, false, false, 1.0)
		if sub != null and sub.has_method("prender"):
			sub.prender(1.2)
		if sub != null and sub.has_method("dano"):
			sub.dano(8.0, base)


## Rachadura que mostra outro mundo por 2 s quando o estagiário passa
func _fenda(it: Dictionary, base: Vector2, dt: float) -> void:
	if float(it["seq"]) < 0.0:
		if not bool(it["feito"]) and _jogador.x >= float(it["r"]["x"]):
			it["seq"] = 0.0
			_tocar("res://assets/rea/subsolo_ultrakill/sons/explosao_funda.wav", -8.0)
			var centro := Vector2(float(it["r"]["x"]) + 420.0, _pos(it["r"]).y - 190.0)
			_fx("vortice", centro, 1.1, Color(0.85, 0.6, 1.0, 0.9), false, true, false, 2.2)
			_fx("anel_elden", centro, 1.0, Color(0.7, 0.5, 1.0, 0.7), false, true, false, 2.0)
			_fx("anima", centro, 0.75, Color(0.8, 0.7, 1.0, 0.8), false, true, false, 2.0)
			if sacrificio != null and sacrificio.get("shake") != null:
				sacrificio.shake = maxf(float(sacrificio.get("shake")), 0.6)
		return
	it["seq"] = float(it["seq"]) + dt
	if float(it["seq"]) > 2.2:
		it["seq"] = -1.0
		it["feito"] = true


## Alavanca do hub: [E] inverte a gravidade da chuva por 6 s. Devolve true se consumiu o [E].
func interagir(pos: Vector2) -> bool:
	for it in _itens:
		if String(it["r"]["tipo"]) == "alavanca" and pos.distance_to(_pos(it["r"])) < 90.0:
			it["ligada"] = true
			it["tempo"] = 0.0
			if chuva != null and chuva.has_method("inverter"):
				chuva.inverter(6.0)
			_tocar("res://assets/rea/ssf2/sons/shieldhit.ogg", -8.0)
			return true
	return false


func _tocar(arquivo: String, db: float) -> void:
	var s := load(arquivo) as AudioStream
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _textura(arq: String) -> Texture2D:
	if not _tex.has(arq):
		_tex[arq] = load(arq) as Texture2D
	return _tex[arq]


func _draw() -> void:
	for it in _itens:
		var r: Dictionary = it["r"]
		if float(it["alfa"]) <= 0.01 and not (String(r["tipo"]) in ["bloco_some", "piramide", "bumper", "alavanca", "fenda"]):
			continue
		match String(r["tipo"]):
			"prop":
				_desenhar_prop(r, it)
			"texto":
				_desenhar_texto(r, float(it["alfa"]))
			"aparicao":
				_desenhar_aparicao(it)
			"olhos":
				_desenhar_olhos(it)
			"herobrine":
				_desenhar_herobrine(it)
			"corrida":
				_desenhar_corrida(it)
			"creeper":
				_desenhar_creeper(it)
			"bloco_some":
				_desenhar_blocos(it)
			"piramide":
				_desenhar_piramide(it)
			"enderman":
				_desenhar_enderman(it)
			"bumper":
				_desenhar_bumper(it)
			"armadilha":
				_desenhar_armadilha(it)
			"alavanca":
				_desenhar_alavanca(it)
			"monstro":
				_desenhar_monstro(it)
	for it in _itens:
		if String(it["r"]["tipo"]) == "fenda":
			_desenhar_fenda(it)
	for it in _itens:
		if String(it["r"]["tipo"]) == "portal_end":
			_desenhar_portal(it)


func _desenhar_prop(r: Dictionary, it: Dictionary = {}) -> void:
	if bool(it.get("feito", false)):
		return
	var tex := _textura(String(r["arquivo"]))
	if tex == null:
		return
	var esc := float(r.get("escala", 2.0))
	var quadros := int(r.get("quadros", 1))
	var tam := Vector2(tex.get_width() / float(quadros), tex.get_height()) * esc
	var base := _pos(r)
	var q := int(_t * 6.0) % quadros
	var bob := sin(_t * 2.2 + float(r["x"])) * float(r.get("flutua", 0.0))
	draw_set_transform(base + Vector2(0.0, bob - float(r.get("dy", 0.0))), deg_to_rad(float(r.get("rot", 0.0))), Vector2.ONE)
	if float(r.get("flutua", 0.0)) > 0.0:
		draw_circle(Vector2(0.0, -tam.y * 0.5), tam.x * 0.9, Color(0.6, 0.8, 1.0, 0.12 + 0.06 * sin(_t * 3.0)))
	for k in int(r.get("n", 1)):
		draw_texture_rect_region(tex, Rect2(-tam.x * 0.5, -tam.y * float(k + 1), tam.x, tam.y), Rect2(float(q) * tex.get_width() / float(quadros), 0.0, tex.get_width() / float(quadros), tex.get_height()), Color(0.82, 0.9, 1.0, 0.96))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _desenhar_texto(r: Dictionary, alfa: float) -> void:
	var fonte := ThemeDB.fallback_font
	var tam := 17
	var texto := String(r["texto"])
	var largura := fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var base := _pos(r)
	if String(r.get("estilo", "mensagem")) == "terminal":
		var p := base + Vector2(-largura * 0.5, float(r.get("dy", -60.0)))
		draw_rect(Rect2(p + Vector2(-8.0, -tam - 2.0), Vector2(largura + 16.0, tam + 12.0)), Color(0.0, 0.05, 0.03, 0.7 * alfa))
		draw_string(fonte, p, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(0.45, 1.0, 0.6, alfa))
		return
	# mensagem de chão: o texto laranja com uma poça de luz sob ele
	var p := base + Vector2(-largura * 0.5, float(r.get("dy", -34.0)))
	draw_set_transform(base + Vector2(0.0, -4.0), 0.0, Vector2(1.0, 0.22))
	draw_circle(Vector2.ZERO, largura * 0.45, Color(1.0, 0.62, 0.2, 0.2 * alfa))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_string_outline(fonte, p, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 4, Color(0.1, 0.04, 0.0, 0.85 * alfa))
	draw_string(fonte, p, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(1.0, 0.8, 0.4, alfa))


func _desenhar_aparicao(it: Dictionary) -> void:
	var gesto_ativo := float(it["gesto_t"]) >= 0.0
	var tipo := "gesto" if gesto_ativo else "idle"
	var p: Dictionary = it["p"]
	var f: Dictionary = p["arquivos"][tipo]
	var n := maxi(int(f["frames"]), 1)
	var fps := maxf(float(f["fps"]), 1.0)
	var q := mini(int(float(it["gesto_t"]) * fps), n - 1) if gesto_ativo else int(float(it["tempo"]) * fps) % n
	var w := float(f["w"])
	var h := float(f["h"])
	var id := String(p["id"])
	var esc := Homenagem.altura(id) / float(p.get("conteudo_h", h))
	var pe := Vector2(w * 0.5, float(p.get("pe_y", h)))
	var tex := _tex[String(f["arquivo"])] as Texture2D
	var alfa := float(it["alfa"])
	var base := _pos(it["r"])
	# um traço de luz fria ao surgir e sumir (a aparição "pisca" para dentro do mundo)
	draw_set_transform(base, 0.0, Vector2(float(it["olha"]), 1.0))
	draw_texture_rect_region(tex, Rect2(-pe.x * esc, -pe.y * esc, w * esc, h * esc), Rect2(float(q) * w, 0.0, w, h), Color(0.8, 0.92, 1.0, alfa * 0.95))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _desenhar_morte() -> void:
	if _morte_t < 0.0:
		return
	var tela := get_viewport().get_visible_rect().size
	var a := clampf(_morte_t / MORTE_ENTRA, 0.0, 1.0) if _morte_t < MORTE_ENTRA + MORTE_FICA else clampf(1.0 - (_morte_t - MORTE_ENTRA - MORTE_FICA) / MORTE_SAI, 0.0, 1.0)
	_overlay.draw_rect(Rect2(0.0, tela.y * 0.4, tela.x, tela.y * 0.2), Color(0.0, 0.0, 0.0, 0.72 * a))
	var fonte := ThemeDB.fallback_font
	var texto := String(_dados["morte"]["texto"])
	var tam := 72
	var larg := fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	_overlay.draw_string(fonte, Vector2((tela.x - larg) * 0.5, tela.y * 0.5 + tam * 0.3), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(0.72, 0.1, 0.08, a))


# ---------------------------------------------------------------- Minecraft: Steve, Herobrine, Creeper e o portal

## uma parte da skin: `src` na skin (px), `pos`/`tam` e `pivo` em px de skin relativos ao pé; gira em torno do pivô
func _parte(skin: Texture2D, base: Vector2, dir: int, esc: float, src: Rect2, pos: Vector2, pivo: Vector2, ang: float, cor: Color) -> void:
	var t := Transform2D(0.0, Vector2(float(dir) * esc, esc), 0.0, base) * Transform2D(ang, pivo)
	draw_set_transform_matrix(t)
	draw_texture_rect_region(skin, Rect2(pos - pivo, src.size), src, cor)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Steve (ou Herobrine) de lado, andando para a direita: braços e pernas balançam
func _skin_de_lado(skin: Texture2D, base: Vector2, dir: int, tempo: float, andando: bool, cor: Color) -> void:
	var sw := sin(tempo * 8.0) * 0.7 if andando else 0.0
	var b := Vector2(0.0, -32.0)  # a skin tem 32 px; a origem fica no pé
	_parte(skin, base, dir, SKIN_ESCALA, Rect2(48, 52, 4, 12), b + Vector2(-2.0, 8.0), b + Vector2(0.0, 10.0), -sw, cor)   # braço de trás
	_parte(skin, base, dir, SKIN_ESCALA, Rect2(16, 52, 4, 12), b + Vector2(-2.0, 20.0), b + Vector2(0.0, 20.0), sw, cor)   # perna de trás
	_parte(skin, base, dir, SKIN_ESCALA, Rect2(16, 20, 4, 12), b + Vector2(-2.0, 8.0), b + Vector2(0.0, 8.0), 0.0, cor)    # corpo
	_parte(skin, base, dir, SKIN_ESCALA, Rect2(0, 8, 8, 8), b + Vector2(-4.0, 0.0), b + Vector2(0.0, 8.0), sin(tempo * 4.0) * 0.03, cor)  # cabeça
	_parte(skin, base, dir, SKIN_ESCALA, Rect2(0, 20, 4, 12), b + Vector2(-2.0, 20.0), b + Vector2(0.0, 20.0), -sw, cor)  # perna da frente
	_parte(skin, base, dir, SKIN_ESCALA, Rect2(40, 20, 4, 12), b + Vector2(-2.0, 8.0), b + Vector2(0.0, 10.0), sw, cor)    # braço da frente


## de frente; `braco` levanta o braço direito (aceno)
func _skin_de_frente(skin: Texture2D, base: Vector2, braco: float, cor: Color) -> void:
	var b := Vector2(0.0, -32.0)
	_parte(skin, base, 1, SKIN_ESCALA, Rect2(36, 52, 4, 12), b + Vector2(4.0, 8.0), b + Vector2(6.0, 10.0), 0.0, cor)
	_parte(skin, base, 1, SKIN_ESCALA, Rect2(4, 20, 4, 12), b + Vector2(-4.0, 20.0), b + Vector2(-2.0, 20.0), 0.0, cor)
	_parte(skin, base, 1, SKIN_ESCALA, Rect2(20, 52, 4, 12), b + Vector2(0.0, 20.0), b + Vector2(2.0, 20.0), 0.0, cor)
	_parte(skin, base, 1, SKIN_ESCALA, Rect2(20, 20, 8, 12), b + Vector2(-4.0, 8.0), b + Vector2(0.0, 8.0), 0.0, cor)
	_parte(skin, base, 1, SKIN_ESCALA, Rect2(8, 8, 8, 8), b + Vector2(-4.0, 0.0), b + Vector2(0.0, 8.0), 0.0, cor)
	_parte(skin, base, 1, SKIN_ESCALA, Rect2(44, 20, 4, 12), b + Vector2(-8.0, 8.0), b + Vector2(-6.0, 10.0), -braco, cor)


func _desenhar_herobrine(it: Dictionary) -> void:
	var a := float(it["alfa"])
	var skin := _textura(MC + "entity/player/wide/herobrine.png")
	if skin == null:
		return
	var base := Vector2(float(it["x"]), _pos(it["r"]).y)
	_skin_de_frente(skin, base, 0.0, Color(0.55, 0.62, 0.7, a))
	if String(it["frase"]) != "":
		var fonte := ThemeDB.fallback_font
		var larg := fonte.get_string_size(String(it["frase"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var p := base + Vector2(-larg * 0.5, -32.0 * SKIN_ESCALA - 18.0)
		draw_rect(Rect2(p + Vector2(-6.0, -15.0), Vector2(larg + 12.0, 21.0)), Color(0.0, 0.05, 0.03, 0.7 * a))
		draw_string(fonte, p, String(it["frase"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.45, 1.0, 0.6, a))
	# os olhos brilham (4 px de skin viram um clarão branco)
	var olho := Vector2(float(base.x), base.y - 32.0 * SKIN_ESCALA + 4.0 * SKIN_ESCALA)
	for sx in [-2.5, 1.5]:
		draw_circle(olho + Vector2(sx * SKIN_ESCALA, 0.5 * SKIN_ESCALA), 11.0, Color(1, 1, 1, 0.22 * a * (0.7 + 0.3 * sin(_t * 5.0))))


func _desenhar_olhos(it: Dictionary) -> void:
	var a := float(it["alfa"]) * (0.5 + 0.5 * absf(sin(_t * 1.3)))
	var p := Vector2(float(it["x"]), _pos(it["r"]).y) + Vector2(0.0, float(it["r"].get("dy", -120.0)))
	for sx in [-9.0, 9.0]:
		draw_circle(p + Vector2(sx, 0.0), 9.0, Color(1, 1, 1, 0.12 * a))
		draw_rect(Rect2(p + Vector2(sx - 3.0, -2.0), Vector2(6.0, 4.0)), Color(1, 1, 1, a))


func _desenhar_corrida(it: Dictionary) -> void:
	if float(it["seq"]) < 0.0 or bool(it["feito"]):
		return
	var f: Dictionary = _elenco["sonic"]["arquivos"]["corrida"]
	var tex := _textura(String(f["arquivo"]))
	if tex == null:
		return
	var w := float(f["w"])
	var h := float(f["h"])
	var esc := Homenagem.altura("sonic") / h
	var q := int(float(it["seq"]) * float(f["fps"])) % int(f["frames"])
	var base := _pos(it["r"])
	for k in range(4, -1, -1):
		var x := float(it["x"]) - float(k) * 46.0
		var a := (0.9 if k == 0 else 0.32 / float(k))
		draw_texture_rect_region(tex, Rect2(x - w * 0.5 * esc, base.y - h * esc, w * esc, h * esc), Rect2(float(q) * w, 0.0, w, h), Color(0.75, 0.88, 1.0, a))
	for k in 5:
		var ly := base.y - 14.0 - float(k) * 18.0
		draw_line(Vector2(float(it["x"]) - 200.0 - float(k) * 30.0, ly), Vector2(float(it["x"]) - 40.0, ly), Color(1, 1, 1, 0.35), 2.0)


func _desenhar_creeper(it: Dictionary) -> void:
	var a := float(it["alfa"])
	var skin := _textura(MC + "entity/creeper/creeper.png")
	if skin == null or a <= 0.01:
		return
	var base := _pos(it["r"])
	var inchar := 1.0 + (0.35 * clampf(float(it["seq"]) / 1.5, 0.0, 1.0) if float(it["seq"]) >= 0.0 else 0.0)
	var piscando := float(it["seq"]) >= 0.0 and int(float(it["seq"]) * 10.0) % 2 == 0
	var cor := Color(2.2, 2.2, 2.2, a) if piscando else Color(0.85, 0.95, 0.85, a)
	var e := SKIN_ESCALA * inchar
	draw_set_transform(base, 0.0, Vector2(e, e))
	draw_texture_rect_region(skin, Rect2(-4.0, -24.0, 8.0, 8.0), Rect2(8, 8, 8, 8), cor)
	draw_texture_rect_region(skin, Rect2(-4.0, -16.0, 8.0, 12.0), Rect2(20, 20, 8, 12), cor)
	draw_texture_rect_region(skin, Rect2(-4.0, -4.0, 4.0, 4.0), Rect2(4, 22, 4, 6), cor)
	draw_texture_rect_region(skin, Rect2(0.0, -4.0, 4.0, 4.0), Rect2(4, 22, 4, 6), cor)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## o portal do chão, visto de cima: 12 blocos de moldura (com os olhos), a superfície estrelada e o Steve saindo
func _desenhar_portal(it: Dictionary) -> void:
	var base := _pos(it["r"])
	var seq := float(it["seq"])
	var bloco := 16.0 * SKIN_ESCALA
	var topo_tex := _textura(MC + "block/end_portal_frame_top.png")
	var olho_tex := _textura(MC + "block/end_portal_frame_eye.png")
	var ender := _textura(MC + "item/ender_eye.png")
	var estrelas := _textura(MC + "entity/end_portal/end_portal.png")
	if topo_tex == null:
		return
	# posições da moldura numa grade 5x5 sem os cantos, achatada para parecer o chão
	var celulas := []
	for cx in 5:
		for cz in 5:
			var borda := cx == 0 or cx == 4 or cz == 0 or cz == 4
			if borda and not ((cx == 0 or cx == 4) and (cz == 0 or cz == 4)):
				celulas.append(Vector2i(cx, cz))
	var largura := bloco * 5.0
	var origem := base + Vector2(-largura * 0.5, -bloco * 5.0 * GATE_TOPO)
	var ativado := seq >= 3.6
	# fundo: de trás para frente (cz crescente)
	var interior := Rect2(origem + Vector2(bloco, bloco * GATE_TOPO), Vector2(bloco * 3.0, bloco * 3.0 * GATE_TOPO))
	for cz in 5:
		if cz == 1:
			_desenhar_interior(interior, estrelas, seq, ativado)
		if cz == 2 and seq >= 4.6:
			_desenhar_steve_do_portal(it, base, seq)
		for i in celulas.size():
			var c: Vector2i = celulas[i]
			if c.y != cz:
				continue
			var r := Rect2(origem + Vector2(float(c.x) * bloco, float(c.y) * bloco * GATE_TOPO), Vector2(bloco, bloco * GATE_TOPO))
			draw_texture_rect(topo_tex, r, false, Color(0.9, 0.98, 1.0))
			var tempo_olho := 0.25 * float(i)
			if seq >= tempo_olho:
				var queda := clampf(1.0 - (seq - tempo_olho) / 0.3, 0.0, 1.0)
				if queda > 0.0 and ender != null:
					draw_texture_rect(ender, Rect2(r.position + Vector2(r.size.x * 0.1, -queda * 60.0 - r.size.y * 0.9), Vector2(bloco * 0.8, bloco * 0.8)), false, Color(1, 1, 1, 1.0 - queda * 0.3))
				elif olho_tex != null:
					draw_texture_rect(olho_tex, r, false, Color(1.0, 1.0, 1.0))
	if ativado:
		# a coluna de luz do portal ativo
		var h := minf((seq - 3.6) * 260.0, 230.0)
		draw_rect(Rect2(interior.position.x, interior.position.y - h, interior.size.x, h), Color(0.3, 1.0, 0.85, 0.12 + 0.05 * sin(_t * 6.0)))
	if seq >= 8.2:
		_desenhar_steve_em_pe(it, base)


func _desenhar_interior(r: Rect2, estrelas: Texture2D, seq: float, ativado: bool) -> void:
	if not ativado:
		draw_rect(r, Color(0.02, 0.04, 0.05))
		return
	var a := clampf((seq - 3.6) / 1.0, 0.0, 1.0)
	draw_rect(r, Color(0.01, 0.07, 0.08, a))
	if estrelas != null:
		var n := float(estrelas.get_width())
		for k in 2:
			var off := fposmod(_t * (14.0 + 9.0 * float(k)), n - 64.0)
			draw_texture_rect_region(estrelas, r, Rect2(off, float(k) * 90.0, 64.0, 64.0 * GATE_TOPO * 1.2), Color(0.3, 1.0, 0.85, 0.42 * a))
	for k in 18:
		var fx := fposmod(sin(float(k) * 12.9898) * 43758.5, 1.0)
		var fy := fposmod(_t * (0.25 + fx * 0.3) + fx * 7.0, 1.0)
		draw_rect(Rect2(r.position + Vector2(fx * r.size.x, (1.0 - fy) * r.size.y - fy * 40.0), Vector2(3.0, 3.0)), Color(0.7, 1.0, 0.95, a * (1.0 - fy)))


func _desenhar_steve_do_portal(it: Dictionary, base: Vector2, seq: float) -> void:
	var skin := _textura(MC + "entity/player/wide/steve.png")
	var t := seq - 4.6
	var sobe := clampf(t / 1.0, 0.0, 1.0)
	var anda := clampf((t - 1.0) / 3.4, 0.0, 1.0)
	if anda >= 1.0:
		return
	var p := base + Vector2(lerpf(0.0, 250.0, anda), (1.0 - sobe) * 50.0 - 6.0)
	_skin_de_lado(skin, p, 1, t, anda > 0.0, Color(1, 1, 1, clampf(t / 0.5, 0.0, 1.0)))


func _desenhar_steve_em_pe(it: Dictionary, base: Vector2) -> void:
	var skin := _textura(MC + "entity/player/wide/steve.png")
	var t := float(it["seq"]) - 8.2
	var aceno := absf(sin(t * 5.0)) * 2.4 if t < 2.6 else 0.0
	_skin_de_frente(skin, base + Vector2(250.0, 0.0), aceno, Color.WHITE)


# ---------------------------------------------------------------- mais Minecraft e Smash

func _desenhar_blocos(it: Dictionary) -> void:
	var r: Dictionary = it["r"]
	var tex := _textura(String(r["arquivo"]))
	if tex == null:
		return
	var tam := tex.get_size() * float(r.get("escala", 3.0))
	var base := _pos(r)
	var n := int(r.get("n", 3)) - int(it["falta"])
	for k in n:
		draw_texture_rect(tex, Rect2(base.x - tam.x * 0.5, base.y - tam.y * float(k + 1), tam.x, tam.y), false, Color(0.85, 0.92, 1.0))


## pirâmide de arenito com uma poça de lava ao lado (a lenda do Herobrine)
func _desenhar_piramide(it: Dictionary) -> void:
	var r: Dictionary = it["r"]
	var areia := _textura(MC + "block/sandstone.png")
	var lava := _textura(MC + "block/lava_still.png")
	if areia == null:
		return
	var b := 16.0 * float(r.get("escala", 3.3))
	var base := _pos(r)
	var larguras := [7, 5, 3, 1]
	for nivel in larguras.size():
		var w: int = larguras[nivel]
		for k in w:
			draw_texture_rect(areia, Rect2(base.x - float(w) * b * 0.5 + float(k) * b, base.y - b * float(nivel + 1), b, b), false, Color(0.82, 0.86, 0.95))
	if lava != null:
		var q := int(_t * 6.0) % maxi(int(lava.get_height() / 16.0), 1)
		for k in 4:
			var x := base.x + 4.2 * b + float(k) * b
			draw_texture_rect_region(lava, Rect2(x, base.y - b * 0.55, b, b * 0.55), Rect2(0.0, float(q) * 16.0, 16.0, 8.0), Color.WHITE)
		draw_circle(Vector2(base.x + 6.0 * b, base.y - b), b * 2.2, Color(1.0, 0.45, 0.1, 0.10 + 0.04 * sin(_t * 3.0)))


func _desenhar_enderman(it: Dictionary) -> void:
	var a := float(it["alfa"])
	var skin := _textura(MC + "entity/enderman/enderman.png")
	var olhos := _textura(MC + "entity/enderman/enderman_eyes.png")
	if skin == null or a <= 0.01:
		return
	var base := Vector2(float(it["x"]), _pos(it["r"]).y)
	var e := 3.3
	var tremor := Vector2(sin(_t * 50.0), cos(_t * 43.0)) * (1.2 if float(it.get("olhado", 0.0)) > 0.0 else 0.0)
	draw_set_transform(base + tremor, 0.0, Vector2(float(it["olha"]) * e, e))
	var cor := Color(0.7, 0.7, 0.8, a)
	draw_texture_rect_region(skin, Rect2(-3.0, -26.0, 2.0, 26.0), Rect2(56, 0, 2, 26), cor)     # pernas
	draw_texture_rect_region(skin, Rect2(1.0, -26.0, 2.0, 26.0), Rect2(56, 0, 2, 26), cor)
	draw_texture_rect_region(skin, Rect2(-5.0, -38.0, 2.0, 26.0), Rect2(56, 0, 2, 26), cor)     # braços
	draw_texture_rect_region(skin, Rect2(3.0, -38.0, 2.0, 26.0), Rect2(56, 0, 2, 26), cor)
	draw_texture_rect_region(skin, Rect2(-4.0, -38.0, 8.0, 12.0), Rect2(20, 20, 8, 12), cor)    # corpo
	draw_texture_rect_region(skin, Rect2(-4.0, -46.0, 8.0, 8.0), Rect2(8, 8, 8, 8), cor)        # cabeça
	if olhos != null:
		draw_texture_rect_region(olhos, Rect2(-4.0, -46.0, 8.0, 8.0), Rect2(8, 8, 8, 8), Color(1, 1, 1, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_circle(base + Vector2(0.0, -140.0), 24.0, Color(0.8, 0.3, 1.0, 0.14 * a))


func _desenhar_armadilha(it: Dictionary) -> void:
	var tex := _textura("res://assets/rea/subsolo_itens/pitfall.png")
	if tex == null:
		return
	var base := _pos(it["r"])
	var lado := float(tex.get_width()) / 3.0
	var quadro := 0 if bool(it["armada"]) else 2
	var tam := Vector2(lado, float(tex.get_height())) * 2.2
	# armada: só uma pontinha acima do chão (escondida); disparada: aparece inteira e treme enquanto prende
	var sobe := 0.0 if not bool(it["armada"]) else tam.y * 0.55
	var tremor := sin(_t * 60.0) * 2.0 if float(it["preso"]) > 0.0 else 0.0
	draw_texture_rect_region(tex, Rect2(base.x - tam.x * 0.5 + tremor, base.y - tam.y + sobe, tam.x, tam.y - sobe), Rect2(lado * float(quadro), 0.0, lado, float(tex.get_height()) * (1.0 - (0.55 if bool(it["armada"]) else 0.0))))


func _desenhar_bumper(it: Dictionary) -> void:
	var tex := _textura("res://assets/rea/ssf2/itens/bumper.png")
	if tex == null:
		return
	var esc := 2.2 * (1.0 + 0.25 * float(it["pulso"]))
	var tam := tex.get_size() * esc
	var base := _pos(it["r"])
	draw_texture_rect(tex, Rect2(base.x - tam.x * 0.5, base.y - tam.y, tam.x, tam.y), false, Color.WHITE)


func _desenhar_alavanca(it: Dictionary) -> void:
	var tex := _textura(MC + "block/lever.png")
	if tex == null:
		return
	var base := _pos(it["r"])
	var tam := tex.get_size() * 3.0
	var lig := bool(it["ligada"]) and float(it["tempo"]) < 6.0
	draw_set_transform(base + Vector2(0.0, -tam.y * 0.5), 0.0, Vector2(-1.0 if lig else 1.0, 1.0))
	draw_texture_rect(tex, Rect2(-tam * 0.5, tam), false, Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _jogador.distance_to(base) < 90.0 and not lig:
		draw_string(ThemeDB.fallback_font, base + Vector2(-60.0, -tam.y - 14.0), "[E] inverter a gravidade", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.85, 0.4))


## a janela rachada que mostra outro mundo (o panorama do menu do Minecraft)
func _desenhar_fenda(it: Dictionary) -> void:
	var seq := float(it["seq"])
	if seq < 0.0 or fx != null:
		return  # com o SubsoloFx o vórtice animado ao longe faz o trabalho
	var tex := _textura(MC + "environment/end_sky.png")
	var estrelas := _textura(MC + "entity/end_portal/end_portal.png")
	var a := clampf(minf(seq / 0.25, (2.2 - seq) / 0.5), 0.0, 1.0)
	var c := _jogador + Vector2(0.0, -120.0)
	var abre := clampf(seq / 0.35, 0.0, 1.0)
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var n := 14
	for k in n:
		var ang := TAU * float(k) / float(n)
		var raio_x := (300.0 + 90.0 * sin(float(k) * 3.7)) * abre
		var raio_y := (190.0 + 60.0 * sin(float(k) * 2.9 + 1.0)) * abre
		var p := c + Vector2(cos(ang) * raio_x, sin(ang) * raio_y)
		pts.append(p)
		uvs.append(Vector2(0.5 + 0.5 * cos(ang) * 0.9, 0.5 + 0.5 * sin(ang) * 0.9) * (tex.get_size() if tex != null else Vector2.ONE))
	if estrelas != null:
		var uv2 := PackedVector2Array()
		for u in uvs:
			uv2.append(u * 2.0 + Vector2(_t * 30.0, _t * 12.0))
		draw_colored_polygon(pts, Color(0.6, 1.0, 0.9, a), uv2, estrelas)
	if tex != null:
		draw_colored_polygon(pts, Color(1, 1, 1, 0.62 * a), uvs, tex)
	var borda := pts.duplicate()
	borda.append(pts[0])
	draw_polyline(borda, Color(1.0, 1.0, 1.0, a), 4.0)
	draw_polyline(borda, Color(0.5, 1.0, 0.8, 0.4 * a), 12.0)


## criatura do Dark Souls ao fundo (modelo do próprio jogo, renderizado em um quadro): dorme na penumbra, respirando, e só aparece
## quando o estagiário chega perto. Decorativa: não ataca.
func _desenhar_monstro(it: Dictionary) -> void:
	var r: Dictionary = it["r"]
	var cat = JSON.parse_string(FileAccess.get_file_as_string(DS + "catalogo_billboards.json"))
	var info: Dictionary = cat[String(r["criatura"])]
	var tex := _textura(DS + String(info["arquivo"]))
	if tex == null:
		return
	var a := float(it["alfa"])
	var h_px := float(r.get("altura_px", 300.0))
	var esc := h_px / float(info["h"])
	var respira := 1.0 + 0.014 * sin(_t * 1.1)
	var tam := Vector2(float(info["w"]), float(info["h"])) * esc
	var base := _pos(r)
	draw_texture_rect(tex, Rect2(base.x - tam.x * 0.5, base.y - tam.y * respira, tam.x, tam.y * respira), false, Color(0.62, 0.64, 0.74, 0.88 * a))
	# os olhos de brasa, no alto da figura
	for sx in [-0.09, 0.09]:
		draw_circle(Vector2(base.x + sx * tam.x, base.y - tam.y * 0.74 * respira), 7.0, Color(1.0, 0.45, 0.1, 0.18 * a * (0.7 + 0.3 * sin(_t * 2.3))))
		draw_rect(Rect2(base.x + sx * tam.x - 2.0, base.y - tam.y * 0.74 * respira - 1.5, 4.0, 3.0), Color(1.0, 0.7, 0.3, 0.9 * a))
