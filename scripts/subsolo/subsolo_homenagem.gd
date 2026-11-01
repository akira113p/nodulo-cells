extends Node2D
## A homenagem ao estagiário: os personagens principais dos jogos extraídos via REA ficam em silêncio e cada um faz o gesto
## do seu jogo quando ele passa. Três modos: "corredor" (corredor de honra, dois lados, antes da despedida), "despedida" (do
## lado de fora da porta do Núcleo, voltados para ele) e "epilogo". Nada fica depois de DOOR_X - MARGEM_PORTA: dentro da
## câmara do Núcleo só existe o estagiário.

const Elenco := preload("res://scripts/subsolo/subsolo_elenco.gd")
const Assets := preload("res://scripts/world/dc_assets.gd")
const Celulas := preload("res://scripts/andares/celulas_logica.gd")

## espelham dc_sacrificio.gd (o teste confere)
const DOOR_X := 2480.0
const MARGEM_PORTA := 60.0
const HONRA_X0 := 900.0
const HONRA_X1 := 1700.0
const DESPEDIDA_X0 := 1700.0
const DESPEDIDA_X1 := 2250.0
const EPILOGO_X0 := 1760.0
const EPILOGO_X1 := 2300.0
const DISTANCIA_GESTO := 120.0
const DISTANCIA_REARMA := 200.0
const APARECE_ANTES := 560.0
const FRIO := Color(0.92, 0.97, 1.0)

## o Mestre Forja já está no corredor (NPC do jogo) e, junto com o Colecionador e a Guilhermina, no epílogo
const FORA_DO_CORREDOR := ["mestre_forja"]
const FORA_DO_EPILOGO := ["colecionador", "guilhermina", "mestre_forja"]
const ORDEM_JOGOS := ["Super Smash Flash 2", "GTA San Andreas", "Minecraft", "ULTRAKILL"]
const DISCUSSAO := "res://data/subsolo_discussao.json"
const FALA_DURACAO := 3.6

## altura de palco (px na tela, do pé à cabeça): humanos ~150-175, os pequenos do Smash 80-90, os gigantes acima. Uma
## tabela só, para a hierarquia visual não depender do tamanho do quadro de cada jogo.
const ALTURAS := {
	"mario": 92.0, "luigi": 104.0, "link": 104.0, "samus": 114.0, "kirby": 54.0, "pikachu": 58.0, "donkey_kong": 140.0, "meta_knight": 62.0,
	"ganondorf": 136.0, "sonic": 84.0, "fox": 96.0, "falco": 106.0, "bowser": 150.0, "steve": 105.0, "v2": 120.0, "gabriel": 140.0,
	"minos_prime": 190.0, "cj": 108.0, "sweet": 108.0, "smoke": 124.0,
}
const ALTURA_PADRAO := 105.0
## fração da altura que o corpo ocupa em largura (para o espaçamento)
const CORPO := 0.42
## fileiras por modo: [deslocamento y, escala de profundidade]
const FILEIRAS := {
	"corredor": [[-4.0, 1.0], [-22.0, 0.93], [-40.0, 0.86]],
	"despedida": [[0.0, 1.0], [-12.0, 0.95], [-24.0, 0.9], [-36.0, 0.85], [-48.0, 0.8]],
	"epilogo": [[-34.0, 0.9], [-52.0, 0.84], [-70.0, 0.78]],
}
const FAIXA := {
	"corredor": [HONRA_X0, HONRA_X1], "despedida": [DESPEDIDA_X0, DESPEDIDA_X1], "epilogo": [EPILOGO_X0, EPILOGO_X1],
}

signal gesto_iniciado(id: String)
signal fala_dita(id: String)

var chao_y := 570.0
## As cores das células conquistadas nos andares: na despedida elas giram em volta do estagiário.
var celulas: Array = []
var modo_atual := ""
var _membros := {}  # id -> estado
var _ordem: Array = []
var _t := 0.0
var _player_x := 0.0
var _discussao := {}
var _falas: Array = []   # [{id, texto, t}]
var _agenda: Array = []  # [{t, id}] respostas marcadas


## Prepara os membros (sem carregar texturas: só quando um modo é ligado).
func montar(elenco: Array) -> void:
	_membros.clear()
	for it in elenco:
		var id := String(it["id"])
		_membros[id] = {
			"item": it, "x": 0.0, "y": 0.0, "lado": "", "prof": 1.0, "alfa": 0.0, "alfa_alvo": 0.0, "atraso": 0.0,
			"tempo": randf() * 3.0, "gesto_t": -1.0, "armado": true, "olha": 1, "tex": {},
		}
	_discussao = JSON.parse_string(FileAccess.get_file_as_string(DISCUSSAO)) if FileAccess.file_exists(DISCUSSAO) else {}
	_ordem = _membros.keys()
	_ordem.sort_custom(func(a, b): return _chave(a) < _chave(b))


func _chave(id: String) -> int:
	var j: int = ORDEM_JOGOS.find(String(_membros[id]["item"]["jogo"]))
	return (j if j >= 0 else ORDEM_JOGOS.size()) * 1000 + _ordem_no_jogo(id)


func _ordem_no_jogo(id: String) -> int:
	var i := 0
	for k in _membros:
		if k == id:
			return i
		if _membros[k]["item"]["jogo"] == _membros[id]["item"]["jogo"]:
			i += 1
	return i


static func altura(id: String) -> float:
	return float(ALTURAS.get(id, ALTURA_PADRAO))


static func largura_corpo(id: String) -> float:
	return altura(id) * CORPO


## Quem participa em cada modo, na ordem em que aparece (por jogo).
func participantes(nome_modo: String) -> Array:
	var r := []
	for id in _ordem:
		if nome_modo == "corredor" and id in FORA_DO_CORREDOR:
			continue
		if nome_modo == "epilogo" and id in FORA_DO_EPILOGO:
			continue
		r.append(id)
	return r


## Posições de cada um no modo: [{id, x, lado, y, prof}]. Função pura do modo e do elenco montado.
func posicoes(nome_modo := "") -> Array:
	var m := nome_modo if nome_modo != "" else modo_atual
	if not FILEIRAS.has(m):
		return []
	var fil: Array = FILEIRAS[m]
	var faixa: Array = FAIXA[m]
	var ids := participantes(m)
	var por_fila: Array = []
	for _i in fil.size():
		por_fila.append([])
	for i in ids.size():
		por_fila[i % fil.size()].append(ids[i])
	var r := []
	for f in fil.size():
		var linha: Array = por_fila[f]
		if linha.is_empty():
			continue
		if f % 2 == 1:
			linha.reverse()  # fila sim, fila não, em sentido contrário: os grandes não se juntam num canto
		# distribui ao longo da faixa, cada fila deslocada meio passo da anterior
		var passo := (float(faixa[1]) - float(faixa[0])) / (float(maxi(linha.size(), 2) - 1) + 0.5 * float(mini(f, 1)))
		for k in linha.size():
			var x := float(faixa[0]) + passo * (float(k) + 0.5 * float(f % 2))
			r.append({"id": linha[k], "x": minf(x, float(faixa[1])), "lado": "f%d" % f, "y": float(fil[f][0]), "prof": float(fil[f][1])})
	return r


## Liga um modo ("" desliga): reposiciona e faz cada um aparecer (aos poucos, na ordem do elenco).
func modo(nome: String) -> void:
	modo_atual = nome
	visible = nome != ""
	for id in _membros:
		var m: Dictionary = _membros[id]
		m["alfa_alvo"] = 0.0
		m["armado"] = true
		m["gesto_t"] = -1.0
		m["atraso"] = 0.0
		m.erase("gesto_espera")
	if nome == "":
		for id in _membros:
			_membros[id]["alfa"] = 0.0
		return
	var n := 0
	for p in posicoes(nome):
		var m: Dictionary = _membros[p["id"]]
		_carregar(String(p["id"]))
		m["x"] = float(p["x"])
		m["y"] = float(p["y"])
		m["lado"] = String(p["lado"])
		m["prof"] = float(p["prof"])
		m["olha"] = 1
		m["alfa"] = 0.0
		if nome != "corredor":
			m["atraso"] = 0.12 * float(n)
			m["alfa_alvo"] = 1.0
		n += 1
	queue_redraw()


## Faz um personagem aparecer (fade); `atraso` em segundos.
func aparecer(id: String, atraso := 0.0) -> void:
	if _membros.has(id):
		_membros[id]["alfa_alvo"] = 1.0
		_membros[id]["atraso"] = atraso


## Mostra todos na hora (testes e cortes secos).
func mostrar_todos() -> void:
	for id in participantes(modo_atual):
		_membros[id]["alfa"] = 1.0
		_membros[id]["alfa_alvo"] = 1.0
		_membros[id]["atraso"] = 0.0


## Dispara o gesto do personagem; falso se já está no meio de um.
func gesto(id: String) -> bool:
	if not _membros.has(id) or float(_membros[id]["gesto_t"]) >= 0.0:
		return false
	_membros[id]["gesto_t"] = 0.0
	gesto_iniciado.emit(id)
	return true


## Todos fazem o gesto, em sequência curta (a despedida e o epílogo).
func todos_gesto(passo := 0.12) -> void:
	var n := 0
	for id in participantes(modo_atual):
		_membros[id]["gesto_espera"] = passo * float(n)
		n += 1


func membro(id: String) -> Dictionary:
	return _membros.get(id, {})


## O estagiário na posição `px`: quem estiver a DISTANCIA_GESTO faz o gesto, uma vez por passagem (rearma ao se afastar).
func passar(px: float) -> Array:
	var iniciou := []
	for id in participantes(modo_atual):
		var m: Dictionary = _membros[id]
		if float(m["alfa"]) < 0.5:
			continue
		var d := absf(px - float(m["x"]))
		if d <= DISTANCIA_GESTO and bool(m["armado"]):
			m["armado"] = false
			if gesto(id):
				iniciou.append(id)
				falar(id)
		elif d > DISTANCIA_REARMA:
			m["armado"] = true
	return iniciou


## O personagem fala a sua frase da discussão (balão + a voz real do SSF2, se ele tiver); a "resposta" vem 1,8 s depois.
func falar(id: String) -> bool:
	if not _discussao.has(id) or not _membros.has(id):
		return false
	for f in _falas:
		if f["id"] == id:
			return false
	var d: Dictionary = _discussao[id]
	_falas.append({"id": id, "texto": String(d["texto"]), "t": 0.0})
	if _falas.size() > 3:
		_falas.remove_at(0)
	var vozes: Array = _membros[id]["item"].get("vozes", [])
	var i := int(d.get("voz", -1))
	if i >= 0 and i < vozes.size():
		_tocar(String(vozes[i]), float(d.get("pitch", 1.0)))
	if d.has("resposta") and _membros.has(String(d["resposta"])):
		_agenda.append({"t": 1.8, "id": String(d["resposta"])})
	fala_dita.emit(id)
	return true


func falando(id: String) -> bool:
	for f in _falas:
		if f["id"] == id:
			return true
	return false


func _tocar(arquivo: String, pitch := 1.0) -> void:
	var st := load(arquivo) as AudioStream
	if st == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.volume_db = -5.0
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## Todos olham para o estagiário (a despedida): -1 esquerda, 1 direita.
func olhar_para(px: float) -> void:
	for id in _membros:
		var m: Dictionary = _membros[id]
		if absf(px - float(m["x"])) > 20.0:
			m["olha"] = 1 if px > float(m["x"]) else -1


func avancar(dt: float, px: float, chao: float) -> void:
	_t += dt
	_player_x = px
	chao_y = chao
	if modo_atual == "":
		return
	olhar_para(px)
	for i in range(_falas.size() - 1, -1, -1):
		_falas[i]["t"] = float(_falas[i]["t"]) + dt
		if float(_falas[i]["t"]) > FALA_DURACAO:
			_falas.remove_at(i)
	for i in range(_agenda.size() - 1, -1, -1):
		_agenda[i]["t"] = float(_agenda[i]["t"]) - dt
		if float(_agenda[i]["t"]) <= 0.0:
			var alvo := String(_agenda[i]["id"])
			_agenda.remove_at(i)
			gesto(alvo)
			falar(alvo)
	for id in _membros:
		var m: Dictionary = _membros[id]
		m["tempo"] = float(m["tempo"]) + dt
		if modo_atual == "corredor" and float(m["alfa_alvo"]) == 0.0 and float(m["x"]) > 0.0 and id in participantes("corredor"):
			if px >= float(m["x"]) - APARECE_ANTES:
				m["alfa_alvo"] = 1.0
		if float(m["atraso"]) > 0.0:
			m["atraso"] = float(m["atraso"]) - dt
		elif float(m["alfa_alvo"]) != float(m["alfa"]):
			m["alfa"] = move_toward(float(m["alfa"]), float(m["alfa_alvo"]), dt / 1.2)
		if m.has("gesto_espera"):
			m["gesto_espera"] = float(m["gesto_espera"]) - dt
			if float(m["gesto_espera"]) <= 0.0:
				m.erase("gesto_espera")
				gesto(id)
		if float(m["gesto_t"]) >= 0.0:
			m["gesto_t"] = float(m["gesto_t"]) + dt
			var f: Dictionary = m["item"]["arquivos"]["gesto"]
			if float(m["gesto_t"]) >= float(f["frames"]) / maxf(float(f["fps"]), 1.0):
				m["gesto_t"] = -1.0
	if modo_atual == "corredor" or modo_atual == "despedida":
		passar(px)
	queue_redraw()


## Câmera guiada pelo corredor de honra: sem tirar o controle, um pouco mais aberta e à frente dele.
static func camera(px: float, py: float) -> Dictionary:
	var dentro := clampf(inverse_lerp(HONRA_X0 - 260.0, HONRA_X0, px), 0.0, 1.0) * clampf(inverse_lerp(HONRA_X1 + 220.0, HONRA_X1, px), 0.0, 1.0)
	return {"foco": Vector2(px + 130.0 * dentro, py - 120.0 - 14.0 * dentro), "zoom": lerpf(1.0, 0.88, dentro), "letterbox": 0.14 * dentro}


func _carregar(id: String) -> void:
	var m: Dictionary = _membros[id]
	if not (m["tex"] as Dictionary).is_empty():
		return
	for tipo in ["idle", "gesto"]:
		var arq := String(m["item"]["arquivos"][tipo]["arquivo"])
		if not m["tex"].has(arq):
			m["tex"][arq] = load(arq) as Texture2D
		m["tex"][tipo] = m["tex"][arq]


func _pe(m: Dictionary, f: Dictionary) -> Vector2:
	var it: Dictionary = m["item"]
	if String(it["formato"]) == "3d":
		return Vector2(float(f["w"]) * 0.5, float(it.get("pe_y", 354.0)))
	var pe: Array = it.get("pe", [float(f["w"]) * 0.5, float(f["h"])])
	var px := float(pe[0]) if float(pe[0]) <= float(f["w"]) else float(f["w"]) * 0.5
	return Vector2(px, float(f["h"]))


func _draw() -> void:
	if modo_atual == "":
		return
	var vis := []
	for id in _membros:
		var m: Dictionary = _membros[id]
		if float(m["alfa"]) > 0.01 and not (m["tex"] as Dictionary).is_empty():
			vis.append(m)
	vis.sort_custom(func(a, b): return float(a["y"]) < float(b["y"]))
	for m in vis:
		_desenhar_membro(m)
	_desenhar_poeira()
	_desenhar_celulas()
	var ocupadas: Array[Rect2] = []
	for f in _falas:
		_desenhar_balao(f, ocupadas)


## As células dos andares concluídos orbitam a cabeça do estagiário enquanto ele se despede.
func _desenhar_celulas() -> void:
	if modo_atual != "despedida" or celulas.is_empty():
		return
	var tex := Assets.prop("cell", false)
	var brilho := Assets.tex("fx", "glow_yellow")
	var pos: Array = Celulas.orbita(Vector2(_player_x, chao_y - 150.0), _t, celulas.size())
	for k in pos.size():
		var cor: Color = celulas[k]
		var p: Vector2 = pos[k]
		if brilho != null:
			draw_texture_rect(brilho, Rect2(p - Vector2(30, 30), Vector2(60, 60)), false, Color(cor.r, cor.g, cor.b, 0.55))
		if tex != null:
			var tam := Vector2(tex.get_width(), tex.get_height()) * 0.9
			draw_texture_rect(tex, Rect2(p - tam * 0.5, tam), false, Color(cor.r * 1.5, cor.g * 1.5, cor.b * 1.5, 1.0))
		else:
			draw_circle(p, 7.0, cor)


func _desenhar_membro(m: Dictionary) -> void:
	var gesto_ativo := float(m["gesto_t"]) >= 0.0
	var tipo := "gesto" if gesto_ativo else "idle"
	var f: Dictionary = m["item"]["arquivos"][tipo]
	var n := maxi(int(f["frames"]), 1)
	var fps := maxf(float(f["fps"]), 1.0)
	var quadro := mini(int(float(m["gesto_t"]) * fps), n - 1) if gesto_ativo else int(float(m["tempo"]) * fps) % n
	var w := float(f["w"])
	var h := float(f["h"])
	var id := String(m["item"]["id"])
	var conteudo := float(m["item"].get("conteudo_h", h))
	var esc := altura(id) / conteudo * float(m["prof"])
	var pe := _pe(m, f)
	var base := Vector2(float(m["x"]), chao_y + float(m["y"]))
	var dir := int(m["olha"])
	# luz fria do corredor: quem está mais ao fundo escurece um pouco
	var cor := FRIO.lerp(Color(0.7, 0.8, 0.95), (1.0 - float(m["prof"])) * 1.2)
	cor.a = float(m["alfa"])
	# sombra de contato sob os pés, com uma poça de luz fria ao redor
	draw_set_transform(base, 0.0, Vector2(1.0, 0.22))
	draw_circle(Vector2.ZERO, altura(id) * 0.42 * float(m["prof"]), Color(0.45, 0.8, 0.9, 0.10 * float(m["alfa"])))
	draw_circle(Vector2.ZERO, altura(id) * 0.26 * float(m["prof"]), Color(0.0, 0.0, 0.0, 0.38 * float(m["alfa"])))
	draw_set_transform(base, 0.0, Vector2(float(dir), 1.0))
	var dest := Rect2(-pe.x * esc, -pe.y * esc, w * esc, h * esc)
	var tex: Texture2D = m["tex"][tipo]
	var recorte := Rect2(float(quadro) * w, 0.0, w, h)
	# luz de contorno: o corpo desenhado duas vezes, deslocado 2 px para cada lado, em azul frio (some a "colagem" sobre o cenário)
	var contorno := Color(0.35, 0.6, 1.0, 0.30 * float(m["alfa"]))
	draw_texture_rect_region(tex, Rect2(dest.position + Vector2(-2.0, 0.0), dest.size), recorte, contorno)
	draw_texture_rect_region(tex, Rect2(dest.position + Vector2(2.0, 0.0), dest.size), recorte, Color(1.0, 0.7, 0.4, 0.22 * float(m["alfa"])))
	draw_texture_rect_region(tex, dest, recorte, cor)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## poeira parada no ar, só para o corredor ter atmosfera (pontos baratos, sem partículas)
func _desenhar_poeira() -> void:
	var faixa: Array = FAIXA[modo_atual]
	var x0 := float(faixa[0]) - 120.0
	var larg := float(faixa[1]) - float(faixa[0]) + 240.0
	for i in 46:
		var s := float(i) * 12.9898
		var fx := fposmod(sin(s) * 43758.5453, 1.0)
		var fy := fposmod(sin(s * 1.7) * 24634.6345, 1.0)
		var x := x0 + fx * larg + sin(_t * 0.25 + s) * 14.0
		var y := chao_y - 20.0 - fy * 260.0 - fposmod(_t * (4.0 + fx * 6.0), 18.0)
		draw_rect(Rect2(x, y, 2.0, 2.0), Color(0.75, 0.9, 1.0, 0.16 + 0.12 * sin(_t * 0.8 + s)))


## o retângulo do balão de fala (sem cobrir os já colocados em `ocupadas`)
func caixa_do_balao(f: Dictionary, ocupadas: Array[Rect2]) -> Rect2:
	var m: Dictionary = _membros[f["id"]]
	var fonte := ThemeDB.fallback_font
	var tamanho := fonte.get_multiline_string_size(String(f["texto"]), HORIZONTAL_ALIGNMENT_LEFT, 230.0, 15)
	var topo := Vector2(float(m["x"]), chao_y + float(m["y"]) - altura(String(f["id"])) * float(m["prof"]) - 26.0)
	var caixa := Rect2(topo + Vector2(-tamanho.x * 0.5 - 8.0, -tamanho.y - 12.0), tamanho + Vector2(16.0, 12.0))
	# um balão nunca cobre outro: se bater, sobe acima do que já está lá
	var mexeu := true
	while mexeu:
		mexeu = false
		for o in ocupadas:
			if o.grow(4.0).intersects(caixa):
				caixa.position.y = o.position.y - caixa.size.y - 6.0
				mexeu = true
	return caixa


## balão de fala sobre a cabeça do personagem
func _desenhar_balao(f: Dictionary, ocupadas: Array[Rect2]) -> void:
	var m: Dictionary = _membros[f["id"]]
	if float(m["alfa"]) < 0.3:
		return
	var fonte := ThemeDB.fallback_font
	var tam := 15
	var t := float(f["t"])
	var a := clampf(minf(t / 0.2, (FALA_DURACAO - t) / 0.4), 0.0, 1.0)
	var texto := String(f["texto"])
	var caixa := caixa_do_balao(f, ocupadas)
	ocupadas.append(caixa)
	var ponta_x := float(m["x"])
	var ponta_y := caixa.end.y
	draw_rect(caixa, Color(0.96, 0.97, 1.0, 0.92 * a))
	draw_rect(caixa, Color(0.1, 0.12, 0.2, a), false, 2.0)
	# o rabinho aponta para quem fala, mesmo que o balão tenha subido
	var alvo := Vector2(ponta_x, chao_y + float(m["y"]) - altura(String(f["id"])) * float(m["prof"]) - 18.0)
	draw_line(Vector2(ponta_x, ponta_y), alvo, Color(0.1, 0.12, 0.2, 0.8 * a), 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(ponta_x - 6.0, ponta_y - 1.0), Vector2(ponta_x + 6.0, ponta_y - 1.0), Vector2(ponta_x, ponta_y + 9.0)]), Color(0.96, 0.97, 1.0, 0.92 * a))
	draw_multiline_string(fonte, caixa.position + Vector2(8.0, tam + 2.0), texto, HORIZONTAL_ALIGNMENT_LEFT, 230.0, tam, -1, Color(0.08, 0.1, 0.18, a))
