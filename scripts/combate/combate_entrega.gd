extends Node2D
## A cena em que os NPCs do Subsolo (Mestre Forja, O Colecionador e Guilhermina, do Dead Cells) entregam o equipamento: o Abridor de Cartas
## Enferrujado, o Estilingue de Elásticos e o Café do RH. Roteiro e textos em data/combate.json ("entrega"). Acontece na antecâmara, que não
## tem monstros, uma vez por partida.
##
## Como corre: o estagiário perde o controle ao passar do gatilho e anda sozinho até o ponto da cena; barras de cinema e câmera enquadram o
## grupo; cada fala aparece num balão sobre a cabeça de quem fala, letra a letra; quando um NPC entrega um item ele voa até o estagiário,
## que o ergue, e um cartão mostra o que é. Enter completa o texto e depois avança; Esc pula a cena inteira (o equipamento vem igual).

const Arquivos := preload("res://scripts/sistema/arquivos.gd")
const Assets := preload("res://scripts/world/dc_assets.gd")
const ELENCO := "res://assets/rea/subsolo_elenco/"
const ICONES := "res://assets/sprites/combate/itens/"
const NOME_DO_NPC := {"Mestre Forja": "mestre_forja", "O Colecionador": "colecionador", "Guilhermina": "guilhermina"}
const TOM_DA_VOZ := {"Mestre Forja": 0.75, "O Colecionador": 1.0, "Guilhermina": 1.35, "Estagiário": 1.15}
const VEL_TEXTO := 45.0  ## letras por segundo
const LARG_BALAO := 360.0
const TEMPO_VOO := 0.6
const TEMPO_ERGUIDO := 1.0
const PASSO_NPC := 16.0
const BARRA := 40.0  ## altura de uma barra de cinema cheia (dc_sacrificio.gd)
const AMARELO := Color(1.0, 0.85, 0.3)

var combate: Node
var ativa := false
var concluida := false
var _cfg := {}
var _area := ""
var _passo := -1
var _t := 0.0  ## tempo desde que o texto da fala ficou completo (e o item, se houver, foi entregue)
var _relogio := 0.0
var _npcs: Array = []
var _fala_de := ""
var _fase := ""  ## "" | "andar" | "fala"
var _t_andar := 0.0

# fala atual
var _quem := ""
var _linhas: Array[String] = []
var _balao := Vector2.ZERO
var _rev := 0.0  ## letras reveladas
var _total := 0
var _bip_ult := -1
var _bip: AudioStreamPlayer
var _t_fala := 0.0

# item
var _item := ""
var _item_estado := ""  ## "" | "voo" | "erguido" | "feito"
var _item_t := 0.0
var _item_de := Vector2.ZERO
var _cartao_t := -1.0
var _flash := 0.0
var _texturas := {}

var _ui: Control


func _ready() -> void:
	set_process_input(true)
	var camada := CanvasLayer.new()
	camada.layer = 31
	add_child(camada)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ui.draw.connect(_desenhar_ui)
	camada.add_child(_ui)
	_bip = AudioStreamPlayer.new()
	_bip.stream = _criar_bip()
	_bip.volume_db = -15.0
	add_child(_bip)


func _config() -> Dictionary:
	if _cfg.is_empty() and combate != null:
		_cfg = combate.dados.get("entrega", {})
	return _cfg


func resetar() -> void:
	if ativa:
		_limpar_cena()
	ativa = false
	concluida = false
	_passo = -1
	_fala_de = ""
	_fase = ""


## O Combate avisa a área em que o estagiário entrou.
func area(id: String) -> void:
	_area = id
	if ativa and id != String(_config().get("area", "")):
		_terminar(false)
	_npcs.clear()
	if id != String(_config().get("area", "")):
		queue_redraw()
		return
	var tudo = JSON.parse_string(FileAccess.get_file_as_string(ELENCO + "elenco.json"))
	for n in _config().get("npcs", []):
		for it in tudo if tudo is Array else []:
			if String(it["id"]) != String(n["id"]):
				continue
			var idle: Dictionary = it["arquivos"]["idle"]
			_npcs.append({
				"id": it["id"], "x": float(n["x"]), "tex": Arquivos.textura(ELENCO + String(idle["arquivo"])),
				"frames": int(idle["frames"]), "fps": float(idle["fps"]), "w": float(idle["w"]), "h": float(idle["h"]),
				"pe": it["pe"], "escala": float(it.get("escala", 2.0)), "off": 0.0, "pulo": 9.0,
			})
	queue_redraw()


func _passos() -> Array:
	return _config().get("passos", [])


func _npc(id: String) -> Dictionary:
	for n in _npcs:
		if String(n["id"]) == id:
			return n
	return {}


# ---------------------------------------------------------------- quadro a quadro

func _process(delta: float) -> void:
	_relogio += delta
	_flash = maxf(0.0, _flash - delta)
	for n in _npcs:
		var alvo := -PASSO_NPC if ativa and String(n["id"]) == _fala_de else 0.0
		n["off"] = move_toward(float(n["off"]), alvo, 110.0 * delta)
		n["pulo"] = float(n["pulo"]) + delta
	if combate == null or combate.sub == null or not combate.sub.ativo() or _area != String(_config().get("area", "")):
		return
	var pl = combate.game.player
	if not ativa and not concluida and pl.position.x >= float(_config().get("gatilho_x", 1150.0)) and pl.on_ground:
		_comecar()
	if ativa:
		_tique(delta)
		_camera()
	if _ui != null:
		_ui.queue_redraw()
	queue_redraw()


func _comecar() -> void:
	ativa = true
	_passo = -1
	_fase = "andar"
	_t_andar = 0.0
	_cartao_t = -1.0
	var pl = combate.game.player
	pl.facing = 1
	pl.auto_move = 1.0
	combate.sacrificio.letterbox_para(1.0)


func _tique(delta: float) -> void:
	var pl = combate.game.player
	if _fase == "andar":
		_t_andar += delta
		# o estagiário anda sozinho até o ponto da cena (o tempo limite evita travar se algo o segurar no caminho)
		if pl.position.x >= float(_config().get("destino_x", 1300.0)) - 2.0 or _t_andar > 6.0:
			pl.auto_move = 0.0
			pl.velocity.x = 0.0
			pl.facing = 1
			_fase = "fala"
			_proximo()
		return
	if _fase != "fala":
		return
	_t_fala += delta
	if _rev < float(_total):
		_rev = minf(float(_total), _rev + VEL_TEXTO * delta)
		var k := int(_rev) / 3
		if k > _bip_ult:
			_bip_ult = k
			_bip.pitch_scale = TOM_DA_VOZ.get(_quem, 1.0) * randf_range(0.94, 1.06)
			_bip.play()
		if _rev >= float(_total):
			_texto_completo()
	# o item: voa até o estagiário, é erguido e fica
	if _item_estado == "voo":
		_item_t += delta
		if _item_t >= TEMPO_VOO:
			_item_chegou()
	elif _item_estado == "erguido":
		_item_t += delta
		if _item_t >= TEMPO_ERGUIDO:
			_item_estado = "feito"
	if _cartao_t >= 0.0:
		_cartao_t += delta
	if _rev >= float(_total) and (_item == "" or _item_estado == "feito"):
		_t += delta
		if _t >= float((_passos()[_passo] as Dictionary)["dur"]):
			_proximo()


## Camera de cinema: o grupo todo; perto de quem entrega o item; no estagiário quando é a vez dele.
func _camera() -> void:
	var pl = combate.game.player
	var gy: float = combate.game.ground_y
	var modo := "grupo"
	if _passo >= 0 and _passo < _passos().size():
		var p: Dictionary = _passos()[_passo]
		modo = String(p.get("camera", "npc" if p.has("da") else "grupo"))
	var foco := Vector2((pl.position.x + 1620.0) * 0.5 + 10.0, gy - 125.0)
	var zoom := 1.25
	var n := _npc(_fala_de)
	if modo == "npc" and not n.is_empty():
		foco = Vector2((float(n["x"]) + pl.position.x) * 0.5, gy - 125.0)
		zoom = 1.5
	elif modo == "estagiario":
		foco = Vector2(pl.position.x + 70.0, gy - 125.0)
		zoom = 1.45
	elif _fase == "andar":
		foco = Vector2((pl.position.x + 1620.0) * 0.5 + 10.0, gy - 125.0)
	combate.sacrificio.camera_para(foco, zoom, 3.0, 1.0)


# ---------------------------------------------------------------- falas

func _proximo() -> void:
	_garantir_item()
	_passo += 1
	if _passo >= _passos().size():
		_terminar(true)
		return
	var p: Dictionary = _passos()[_passo]
	_quem = String(p["quem"])
	_fala_de = String(NOME_DO_NPC.get(_quem, ""))
	_t = 0.0
	_t_fala = 0.0
	_rev = 0.0
	_bip_ult = -1
	_item = String(p.get("da", ""))
	_item_estado = ""
	_item_t = 0.0
	_cartao_t = -1.0  # o cartão do item anterior sai quando a próxima fala começa
	var fonte := Assets.font("dosis_18")
	var tam := _tam("dosis_18")
	var texto := String(p["fala"])
	_total = texto.length()
	_linhas = _quebrar(texto, fonte, tam, LARG_BALAO - 28.0)
	var largura := 0.0
	for l in _linhas:
		largura = maxf(largura, fonte.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x)
	var nome_w := Assets.font("adys_18").get_string_size(_quem, HORIZONTAL_ALIGNMENT_LEFT, -1, _tam("adys_18")).x
	_balao = Vector2(maxf(largura, nome_w) + 28.0, 36.0 + fonte.get_height(tam) * _linhas.size() + 8.0)
	var n := _npc(_fala_de)
	if not n.is_empty():
		n["pulo"] = 0.0
	var pl = combate.game.player
	pl.facing = 1
	if _item == "" and p.has("gesto") and pl.has_anim(String(p["gesto"])):
		pl.play_context(String(p["gesto"]))
	else:
		pl.clear_context()


func _texto_completo() -> void:
	if _item != "" and _item_estado == "":
		# o item sai da mão do NPC
		var n := _npc(_fala_de)
		var gy: float = combate.game.ground_y
		_item_de = Vector2(float(n["x"]) - 34.0, gy - float(n["pe"][1]) * float(n["escala"]) * 0.45) if not n.is_empty() else Vector2(1500.0, gy - 80.0)
		_item_estado = "voo"
		_item_t = 0.0


func _item_chegou() -> void:
	_item_estado = "erguido"
	_item_t = 0.0
	_cartao_t = 0.0
	_flash = 0.22
	combate.dar(_item)
	combate._som("item", -3.0)
	var pl = combate.game.player
	var p: Dictionary = _passos()[_passo]
	var gesto := String(p.get("gesto", "show"))
	if pl.has_anim(gesto):
		pl.play_context(gesto)


## Se o jogador pulou a fala antes do item chegar, ele vem na hora.
func _garantir_item() -> void:
	if _item != "" and _item_estado != "erguido" and _item_estado != "feito" and _passo >= 0:
		combate.dar(_item)
		combate._som("item", -3.0)
	_item = ""
	_item_estado = ""


func _terminar(completo: bool) -> void:
	_garantir_item()
	if not completo:
		# pulada: o que ainda não foi entregue vem junto
		combate.dar("espada")
		combate.dar("arco")
		combate.dar("cafe")
	var estava := ativa
	_limpar_cena()
	ativa = false
	concluida = true
	_fala_de = ""
	_passo = -1
	_fase = ""
	if estava:
		combate.brilho_hud = 0.5
		combate.game._show_toast("X golpe · Z estilingue · Q café · Shift rolar", 4.5)


func _limpar_cena() -> void:
	_item = ""
	_item_estado = ""
	_cartao_t = -1.0
	_linhas.clear()
	if combate == null or combate.game == null:
		return
	var pl = combate.game.player
	pl.auto_move = 0.0
	pl.clear_context()
	combate.sacrificio.letterbox_para(0.0)
	# a câmera volta sozinha: o Subsolo reassume o enquadramento normal quando a cena acaba
	combate.sacrificio.camera_para(Vector2(pl.position.x, pl.position.y - 120.0), 1.0, 3.0, 1.0)


func _input(event: InputEvent) -> void:
	if not ativa or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		_terminar(false)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
		get_viewport().set_input_as_handled()
		if _fase != "fala":
			return
		if _rev < float(_total):
			_rev = float(_total)
			_texto_completo()
		else:
			_proximo()


# ---------------------------------------------------------------- texto

func _tam(nome: String) -> int:
	return maxi(Assets.font_size(nome), 14)


static func _quebrar(texto: String, fonte: Font, tam: int, larg: float) -> Array[String]:
	var linhas: Array[String] = []
	var atual := ""
	for palavra in texto.split(" "):
		var tent: String = palavra if atual == "" else atual + " " + palavra
		if atual != "" and fonte.get_string_size(tent, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > larg:
			linhas.append(atual)
			atual = palavra
		else:
			atual = tent
	if atual != "":
		linhas.append(atual)
	return linhas


## Um bipe curto de "voz" (onda quadrada que decai), gerado na hora para não depender de arquivo.
func _criar_bip() -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	w.stereo = false
	var n := 720
	var d := PackedByteArray()
	d.resize(n * 2)
	for i in n:
		var env := 1.0 - float(i) / float(n)
		var f := float(i) / 22050.0
		var v := signf(sin(TAU * 440.0 * f)) * 0.45 + sin(TAU * 880.0 * f) * 0.3
		d.encode_s16(i * 2, int(v * env * 9000.0))
	w.data = d
	return w


func _icone(id: String) -> Texture2D:
	if not _texturas.has(id):
		_texturas[id] = Arquivos.textura(ICONES + id + ".png")
	return _texturas[id]


# ---------------------------------------------------------------- desenho no mundo (os NPCs)

func _draw() -> void:
	if combate == null or combate.game == null:
		return
	var gy: float = combate.game.ground_y
	for n in _npcs:
		var tex: Texture2D = n["tex"]
		if tex == null:
			continue
		var s: float = n["escala"]
		var q := int(_relogio * float(n["fps"])) % int(n["frames"])
		var pe: Array = n["pe"]
		var salto := -sin(PI * minf(float(n["pulo"]) / 0.3, 1.0)) * 10.0 if float(n["pulo"]) < 0.3 else 0.0
		# eles olham para a esquerda, para quem chega
		draw_set_transform(Vector2(float(n["x"]) + float(n["off"]), gy + salto), 0.0, Vector2(-1.0, 1.0))
		draw_texture_rect_region(tex, Rect2(Vector2(-float(pe[0]) * s, -float(pe[1]) * s), Vector2(float(n["w"]) * s, float(n["h"]) * s)), Rect2(q * float(n["w"]), 0.0, float(n["w"]), float(n["h"])))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------- desenho na tela (balão, item, cartão, dica)

## Um ponto do mundo na tela.
func _na_tela(p: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * p


func _desenhar_ui() -> void:
	if combate == null or combate.game == null:
		return
	if _flash > 0.0:
		_ui.draw_rect(Rect2(Vector2.ZERO, _ui.size), Color(1.0, 1.0, 0.92, 0.6 * _flash / 0.22))
	if not ativa:
		return
	var zoom: float = get_viewport().get_canvas_transform().get_scale().x
	_desenhar_item(zoom)
	if _cartao_t >= 0.0:
		_desenhar_cartao()
	if _fase == "fala":
		_desenhar_balao()
	var fonte := Assets.font("dosis_18")
	var dica := "Enter: avançar · Esc: pular"
	var tam := _tam("dosis_18")
	var dw := fonte.get_string_size(dica, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var pos := Vector2(_ui.size.x - dw - 18.0, _ui.size.y - BARRA - 12.0)
	_ui.draw_string(fonte, pos + Vector2(1, 1), dica, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(0, 0, 0, 0.8))
	_ui.draw_string(fonte, pos, dica, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(1, 1, 1, 0.55))


func _desenhar_balao() -> void:
	var pl = combate.game.player
	var gy: float = combate.game.ground_y
	var n := _npc(_fala_de)
	var ancora: Vector2
	if n.is_empty():
		ancora = pl.position + Vector2(0.0, -128.0)
	else:
		ancora = Vector2(float(n["x"]) + float(n["off"]), gy - float(n["pe"][1]) * float(n["escala"]) - 4.0)
	var a := _na_tela(ancora)
	var margem := 12.0
	var topo: float = BARRA * combate.sacrificio.letterbox + 10.0
	var pos := Vector2(clampf(a.x - _balao.x * 0.5, margem, _ui.size.x - _balao.x - margem), maxf(topo, a.y - 16.0 - _balao.y))
	# se o balão subiria demais, cai para a altura da barra (a cauda continua apontando para o falante)
	var r := Rect2(pos, _balao)
	_ui.draw_rect(Rect2(r.position + Vector2(3, 3), r.size), Color(0, 0, 0, 0.35))
	_ui.draw_rect(r, Color(0.05, 0.06, 0.1, 0.86))
	_ui.draw_rect(r, Color(0.88, 0.9, 0.95, 0.95), false, 2.0)
	var cx := clampf(a.x, r.position.x + 18.0, r.end.x - 18.0)
	var base_y := r.end.y
	if a.y - 4.0 > base_y:
		_ui.draw_colored_polygon(PackedVector2Array([Vector2(cx - 8, base_y - 1), Vector2(cx + 8, base_y - 1), Vector2(cx, minf(base_y + 12.0, a.y - 2.0))]), Color(0.05, 0.06, 0.1, 0.9))
		_ui.draw_polyline(PackedVector2Array([Vector2(cx - 8, base_y), Vector2(cx, minf(base_y + 12.0, a.y - 2.0)), Vector2(cx + 8, base_y)]), Color(0.88, 0.9, 0.95, 0.95), 2.0)
	var fn := Assets.font("adys_18")
	var f := Assets.font("dosis_18")
	var tam := _tam("dosis_18")
	var cor_nome := AMARELO
	_ui.draw_string(fn, r.position + Vector2(14.0, 24.0) + Vector2(1, 1), _quem, HORIZONTAL_ALIGNMENT_LEFT, -1, _tam("adys_18"), Color(0, 0, 0, 0.8))
	_ui.draw_string(fn, r.position + Vector2(14.0, 24.0), _quem, HORIZONTAL_ALIGNMENT_LEFT, -1, _tam("adys_18"), cor_nome)
	var lh := f.get_height(tam)
	var restante := int(_rev)
	for i in _linhas.size():
		var l := _linhas[i]
		var mostrar := l.substr(0, clampi(restante, 0, l.length()))
		restante -= l.length() + 1
		_ui.draw_string(f, r.position + Vector2(14.0, 36.0 + lh * float(i) + f.get_ascent(tam)), mostrar, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(1, 1, 1))
	if _rev >= float(_total):
		# setinha piscando: dá para avançar
		if int(_relogio * 2.5) % 2 == 0:
			_ui.draw_colored_polygon(PackedVector2Array([r.end + Vector2(-22, -14), r.end + Vector2(-10, -14), r.end + Vector2(-16, -7)]), Color(1, 1, 1, 0.75))


func _desenhar_item(zoom: float) -> void:
	if _item == "" or (_item_estado != "voo" and _item_estado != "erguido"):
		return
	var tex := _icone(String((_config().get("itens", {}) as Dictionary).get(_item, {}).get("icone", "")))
	if tex == null:
		return
	var pl = combate.game.player
	var alto: Vector2 = pl.position + Vector2(0.0, -158.0)
	if _item_estado == "voo":
		var k := clampf(_item_t / TEMPO_VOO, 0.0, 1.0)
		var ctrl := Vector2((_item_de.x + alto.x) * 0.5, minf(_item_de.y, alto.y) - 140.0)
		# rastro de brilho: posições do item nos instantes anteriores
		for j in range(8, 0, -1):
			var kj := maxf(0.0, k - float(j) * 0.045)
			var pj := _na_tela(_bezier(_item_de, ctrl, alto, kj))
			var af := 1.0 - float(j) / 9.0
			var tamj := (7.0 * af + 2.0) * zoom
			_ui.draw_rect(Rect2(pj - Vector2(tamj, tamj) * 0.5, Vector2(tamj, tamj)), Color(1.0, 0.9, 0.5, 0.55 * af))
		var p := _na_tela(_bezier(_item_de, ctrl, alto, k))
		var lado := 44.0 * zoom
		_ui.draw_set_transform(p, k * TAU * 2.0, Vector2.ONE)
		_ui.draw_texture_rect(tex, Rect2(Vector2(-lado, -lado) * 0.5, Vector2(lado, lado)), false)
		_ui.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		var p := _na_tela(alto + Vector2(0.0, sin(_relogio * 4.0) * 4.0))
		var lado := 66.0 * zoom
		# halo e raios, como o "item obtido" dos jogos antigos
		_ui.draw_circle(p, lado * 0.62, Color(1.0, 0.92, 0.55, 0.18))
		_ui.draw_circle(p, lado * 0.45, Color(1.0, 0.95, 0.7, 0.18))
		for i in 8:
			var ang := _relogio * 1.4 + float(i) * TAU / 8.0
			_ui.draw_line(p + Vector2(cos(ang), sin(ang)) * lado * 0.5, p + Vector2(cos(ang), sin(ang)) * lado * (0.72 + 0.1 * sin(_relogio * 6.0 + float(i))), Color(1.0, 0.95, 0.6, 0.7), 2.0)
		_ui.draw_texture_rect(tex, Rect2(p - Vector2(lado, lado) * 0.5, Vector2(lado, lado)), false)


static func _bezier(a: Vector2, c: Vector2, b: Vector2, t: float) -> Vector2:
	return a.lerp(c, t).lerp(c.lerp(b, t), t)


func _desenhar_cartao() -> void:
	var def: Dictionary = (_config().get("itens", {}) as Dictionary).get(_item_id_do_cartao(), {})
	if def.is_empty():
		return
	var k := clampf(_cartao_t / 0.28, 0.0, 1.0)
	var ease_k := 1.0 - pow(1.0 - k, 3.0)
	var tamanho := Vector2(640.0, 152.0)
	var pos := Vector2((_ui.size.x - tamanho.x) * 0.5, _ui.size.y - BARRA * combate.sacrificio.letterbox - tamanho.y - 14.0)
	var centro := pos + tamanho * 0.5
	var esc := 0.86 + 0.14 * ease_k
	var desloc := (1.0 - ease_k) * 18.0
	var alfa := ease_k
	_ui.draw_set_transform(centro + Vector2(0.0, desloc), 0.0, Vector2(esc, esc))
	var r := Rect2(-tamanho * 0.5, tamanho)
	_ui.draw_rect(Rect2(r.position + Vector2(4, 4), r.size), Color(0, 0, 0, 0.4 * alfa))
	_ui.draw_rect(r, Color(0.05, 0.06, 0.1, 0.9 * alfa))
	_ui.draw_rect(r, Color(1.0, 0.85, 0.35, 0.95 * alfa), false, 2.0)
	var tex := _icone(String(def.get("icone", "")))
	var caixa := Rect2(r.position + Vector2(18.0, 30.0), Vector2(96.0, 96.0))
	_ui.draw_rect(caixa, Color(0.13, 0.15, 0.22, alfa))
	_ui.draw_rect(caixa, Color(0.5, 0.55, 0.7, alfa), false, 2.0)
	if tex != null:
		_ui.draw_texture_rect(tex, caixa, false, Color(1, 1, 1, alfa))
	var f := Assets.font("dosis_18")
	var tam := _tam("dosis_18")
	var lh := float(tam) + 6.0
	var x := r.position.x + 134.0
	var larg := r.size.x - 134.0 - 16.0
	var y := r.position.y + 20.0
	_texto_ui(Assets.font("adys_12"), Vector2(x, y), "ITEM OBTIDO", _tam("adys_12"), Color(0.45, 0.9, 0.9, alfa))
	# nome: cabe em uma linha com a adys_18; se não couber, usa a dosis
	var fn := Assets.font("adys_18")
	var nome := String(def.get("nome", ""))
	var tn := _tam("adys_18")
	if fn.get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1, tn).x > larg:
		fn = f
		tn = tam
	y += float(tn) + 6.0
	_texto_ui(fn, Vector2(x, y), nome, tn, Color(AMARELO.r, AMARELO.g, AMARELO.b, alfa))
	y += lh
	_texto_ui(f, Vector2(x, y), "era: " + String(def.get("era", "")), tam, Color(0.62, 0.64, 0.7, alfa))
	for l in _quebrar(_descricao_do_cartao(), f, tam, larg):
		y += lh
		_texto_ui(f, Vector2(x, y), l, tam, Color(1, 1, 1, alfa))
	# números à esquerda, tecla à direita, na última linha do cartão
	y = r.end.y - 14.0
	var tecla := "[" + String(def.get("tecla", "")) + "]"
	_texto_ui(f, Vector2(x, y), String(def.get("numeros", "")), tam, Color(0.55, 1.0, 0.8, alfa))
	_texto_ui(f, Vector2(r.end.x - 16.0 - f.get_string_size(tecla, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x, y), tecla, tam, Color(AMARELO.r, AMARELO.g, AMARELO.b, alfa))
	_ui.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _texto_ui(f: Font, pos: Vector2, s: String, tam: int, cor: Color) -> void:
	_ui.draw_string(f, pos + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(0, 0, 0, cor.a * 0.8))
	_ui.draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor)


func _item_id_do_cartao() -> String:
	return _item


func _descricao_do_cartao() -> String:
	if _passo >= 0 and _passo < _passos().size():
		return String((_passos()[_passo] as Dictionary).get("descricao", ""))
	return ""
