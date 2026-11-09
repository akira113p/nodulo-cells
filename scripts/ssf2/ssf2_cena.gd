extends CanvasLayer
## Cena da luta do SSF2 (andares 3 e 4): o palco Desk em camadas, os lutadores desenhados das folhas de
## quadros extraídas do jogo, efeitos (VFX) e sons pelos eventos da partida, a música do Desk em laço e a
## câmera que enquadra os dois dentro do limite de câmera do palco, com o tremor dos golpes. Com `opcoes` (o andar 3),
## o palco é outro ("janelas"), há apps que caem (ssf2_apps_caindo), o chefe tem o visual de vírus (shader) e a luta
## começa por uma demonstração (modo "demo": só o palco, o Meta Knight narra e o cenário reage; sem lutadores). A lógica roda a
## 30 passos/s (Main.FRAMERATE) num acumulador de no máximo 4 passos por quadro; o desenho interpola entre o
## passo anterior e o atual. Nada lê a tela inteira (sem hint_screen_texture).

signal terminou(venceu: bool, acertos: Dictionary)
signal pediu_sair
signal pausou(pausado: bool)
signal passou(eventos: Array)  # depois de cada passo da lógica, com os eventos dele (o placar escuta)
signal demo_fala(texto: String)  # a demonstração mostra uma fala nova (o placar desenha a caixa)
signal demo_terminou  # a demonstração acabou (ou foi pulada): a luta começa

const SSF2Dados := preload("res://scripts/ssf2/ssf2_dados.gd")
const SSF2Partida := preload("res://scripts/ssf2/ssf2_partida.gd")
const SSF2Lutador := preload("res://scripts/ssf2/ssf2_lutador.gd")
const SSF2CPU := preload("res://scripts/ssf2/ssf2_cpu.gd")
const SSF2Entrada := preload("res://scripts/ssf2/ssf2_entrada.gd")
const SSF2Palco := preload("res://scripts/ssf2/ssf2_palco.gd")
const SSF2AppsCaindo := preload("res://scripts/ssf2/ssf2_apps_caindo.gd")
const Win11Tema := preload("res://scripts/win11/win11_tema.gd")
const Win11Sons := preload("res://scripts/win11/win11_sons.gd")

const PASSO := 1.0 / 30.0
const MAX_PASSOS := 4
const TELA := Vector2(1280, 720)
const BASE := Vector2(640, 360)  # a tela do SSF2; o desenho é 2× (1280×720)
const RAIZ := "res://assets/rea/ssf2/luta/"
const SONS_SIMULTANEOS := 12
# InteractiveSprite.setBrightness: ColorTransform com offset brilho × 2,55 em r, g e b (o alfa fica)
# virus = 1 (o chefe do andar 3): a luminância vira um mapa de duas cores (verde-ácido nas luzes, roxo nas sombras),
# com linhas de varredura que correm e, de vez em quando, uma faixa deslocada 2 px (faixas = 0 em "Reduzir efeitos");
# `tempo` vem do passo da partida, então nada é sorteado
const SHADER_BRILHO := """shader_type canvas_item;
uniform float brilho = 0.0;
uniform float virus = 0.0;
uniform float tempo = 0.0;
uniform float faixas = 1.0;
void fragment() {
	vec2 uv = UV;
	float py = UV.y / TEXTURE_PIXEL_SIZE.y;
	if (virus > 0.5 && faixas > 0.5 && fract(tempo * 0.6) > 0.8 && mod(py + tempo * 40.0, 48.0) < 8.0) {
		uv.x += 2.0 * TEXTURE_PIXEL_SIZE.x;
	}
	vec4 c = texture(TEXTURE, uv) * COLOR;
	if (virus > 0.5) {
		float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		vec3 m = mix(vec3(0.231, 0.078, 0.376), vec3(0.486, 1.0, 0.31), clamp(l * 1.2, 0.0, 1.0));
		float linha = 0.82 + 0.18 * step(0.0, sin(py * 3.14159 - tempo * 9.0));
		c = vec4(m * linha, c.a);
	}
	COLOR = vec4(min(c.rgb + vec3(brilho), vec3(1.0)), c.a);
}
"""
const ACOES_DA_DEMO := ["nada", "popup_premio", "infectar", "apps_caem", "virus_surge"]
const GRADE_DA_DEMO := Vector2(96, 150)  # canto esquerdo do desktop (mundo do SSF2): 2 colunas × 4 linhas
const GRADE_PASSO := Vector2(52, 52)

static var _texturas := {}  # caminho → Texture2D (fica para as próximas tentativas)
static var _sons_cache := {}  # caminho → AudioStreamOggVorbis

var partida: RefCounted
var alfa := 0.0
var jogador_cpu := false  # o estagiário no computador (captura e testes)
var teclas_de_teste = null  # Dictionary: no lugar do Input
var pausada := false
var modo := "luta"  # "demo" (demonstração do andar 3) ou "luta"
var nome_chefe := ""  # o nome mostrado do chefe (opcoes.nome_chefe), "" = o do lutador
var reduzir_efeitos := false

var _cpu_chefe: RefCounted
var _cpu_jogador: RefCounted
var _entrada: RefCounted
var _acc := 0.0
var _ativa := false
var _acabou := false
var _mundo: Node2D
var _camadas: Array = []
var _sprites: Array = []  # por lutador
var _escudos: Array = []
var _efeitos: Array = []  # {"no": Sprite2D, "dados": {}, "q": int}
var _projeteis := {}  # id do projétil → Sprite2D
var _sons: Array = []
var _musica: AudioStreamPlayer
var _cam := Vector2(640, 360)
var _zoom := 1.0
var _tremor := 0.0
var _pontos_ko: Array = []  # {"pos": Vector2, "t": passos}: Vcam.addTimedTargetPoint do KO
var _tremor_t := 0
var _apertos := {}  # apertos vistos entre dois passos (para não perder um toque curto)
var _opcoes := {}
var _sons_win: Node  # sons do Win11 (erro ao quebrar um app)
var _apps_nos := {}  # id do app que cai → Sprite2D
var _sombras_nos := {}  # id → Sprite2D (sombra vermelha no chão)
var _sombra_tex: Texture2D
var _demo := {}  # estado da demonstração (ver _iniciar_demo)
var _time_scale_antes := 1.0
var _master_mudo_antes := false
var _master_volume_antes := 0.0


func _init() -> void:
	layer = 30


## Monta a luta: o estagiário (teclado) contra o chefe (`id_chefe`) no computador de nível `nivel_cpu`. `opcoes`
## (opcional, vem do ssf2_andar): "palco", "nome_chefe", "visual_chefe", "perigos", "demonstracao", "reduzir_efeitos",
## "sfx_glitch". Sem opções é a luta de sempre no palco Desk.
func iniciar(id_chefe: String, nivel_cpu: int, opcoes: Dictionary = {}) -> void:
	_time_scale_antes = Engine.time_scale
	var bus := AudioServer.get_bus_index("Master")
	_master_mudo_antes = AudioServer.is_bus_mute(bus)
	_master_volume_antes = AudioServer.get_bus_volume_db(bus)
	_opcoes = opcoes
	nome_chefe = String(opcoes.get("nome_chefe", ""))
	reduzir_efeitos = bool(opcoes.get("reduzir_efeitos", false))
	partida = SSF2Partida.new(SSF2Dados.palco_por_nome(String(opcoes.get("palco", "desk"))), ["estagiario", id_chefe], 2)
	if opcoes.get("perigos") is Dictionary and not (opcoes["perigos"] as Dictionary).is_empty():
		partida.perigos = SSF2AppsCaindo.new(opcoes["perigos"], partida.palco, 20260)
	modo = "demo" if opcoes.get("demonstracao") is Array and not (opcoes["demonstracao"] as Array).is_empty() else "luta"
	_cpu_chefe = SSF2CPU.new(nivel_cpu, 1 + nivel_cpu)
	_cpu_jogador = SSF2CPU.new(5, 77)
	_entrada = SSF2Entrada.new()
	_acc = 0.0
	_acabou = false
	_pontos_ko.clear()
	_ativa = true
	_montar()
	if modo == "demo":
		_iniciar_demo(opcoes["demonstracao"])
	else:
		_tocar_musica()
	_cam = _alvo_da_camera()
	_zoom = _zoom_alvo()
	_desenhar(0.0)


func _montar() -> void:
	var fundo := ColorRect.new()
	fundo.color = Color.BLACK
	fundo.size = TELA
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fundo)
	_mundo = Node2D.new()
	add_child(_mundo)
	var palco = partida.palco
	for c in palco.camadas:
		var s := Sprite2D.new()
		s.centered = false
		s.texture = _textura(String(c["png"]))
		s.position = c["pos"]
		s.scale = Vector2.ONE / float(c.get("escala", 2.0))
		s.z_index = int(c.get("z", 0)) * 10
		_mundo.add_child(s)
		_camadas.append(s)
	var shader := Shader.new()
	shader.code = SHADER_BRILHO
	for l in partida.lutadores:
		var s := Sprite2D.new()
		s.centered = false
		s.region_enabled = true
		s.z_index = 15 + int(l.indice)
		var mat := ShaderMaterial.new()
		mat.shader = shader
		if l.indice == 1 and String(_opcoes.get("visual_chefe", "")) == "virus":
			mat.set_shader_parameter("virus", 1.0)
			mat.set_shader_parameter("faixas", 0.0 if reduzir_efeitos else 1.0)
		s.material = mat
		_mundo.add_child(s)
		_sprites.append(s)
		var esc := Sprite2D.new()
		esc.centered = false
		esc.region_enabled = true
		esc.z_index = 18
		esc.visible = false
		_mundo.add_child(esc)
		_escudos.append(esc)
	_precarregar()
	for i in SONS_SIMULTANEOS:
		var a := AudioStreamPlayer.new()
		add_child(a)
		_sons.append(a)
	_musica = AudioStreamPlayer.new()
	_musica.volume_db = -6.0
	add_child(_musica)
	_sons_win = Win11Sons.new()
	add_child(_sons_win)


# tudo que a luta pode desenhar ou tocar, antes de começar: um load() do disco no meio da luta é um engasgo
func _precarregar() -> void:
	var c: Dictionary = SSF2Dados.comum()
	for l in partida.lutadores:
		for rotulo in (l.dados.get("animacoes", {}) as Dictionary):
			_textura(RAIZ + String(l.dados["animacoes"][rotulo]["tira"]))
		for pr in (l.dados.get("projeteis", {}) as Dictionary).values():
			if String(pr.get("sprite", "")) != "":
				_textura(RAIZ + String(pr["sprite"]))
		for rel in (l.dados.get("sons", {}) as Dictionary).values():
			_ogg(String(rel))
	for grupo in ["efeitos", "misc"]:
		for d in (c.get(grupo, {}) as Dictionary).values():
			if (d as Dictionary).has("tira"):
				_textura(RAIZ + String(d["tira"]))
	for rel in (c.get("sons", {}) as Dictionary).values():
		_ogg(String(rel))
	_ogg(String((c.get("musica", {}) as Dictionary).get("resultado", "")))


static func _textura(caminho: String) -> Texture2D:
	if _texturas.has(caminho):
		return _texturas[caminho]
	var t: Texture2D = null
	if ResourceLoader.exists(caminho):
		t = load(caminho) as Texture2D
	if t == null:
		var img := SSF2Palco.imagem(caminho)
		if img != null:
			t = ImageTexture.create_from_image(img)
	_texturas[caminho] = t
	return t


func _tocar_musica() -> void:
	var m: Dictionary = SSF2Dados.comum().get("musica", {})
	var stream := _ogg(String(m.get("luta", "")))
	if stream != null:
		stream = stream.duplicate() as AudioStreamOggVorbis  # o laço não vai para o som guardado
		stream.loop = true
		_musica.stream = stream
		_musica.play()


static func _ogg(rel: String) -> AudioStreamOggVorbis:
	if rel == "":
		return null
	var caminho := RAIZ + rel
	if _sons_cache.has(caminho):
		return _sons_cache[caminho]
	var stream: AudioStreamOggVorbis = null
	if ResourceLoader.exists(caminho):
		stream = load(caminho) as AudioStreamOggVorbis
	if stream == null:
		stream = AudioStreamOggVorbis.load_from_file(String(caminho))
	_sons_cache[caminho] = stream
	return stream


# --- tempo --------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not _ativa:
		return
	if not pausada:
		_acc += delta
		var n := 0
		while _acc >= PASSO and n < MAX_PASSOS:
			_passo()
			_acc -= PASSO
			n += 1
			if not _ativa:
				return
		if _acc >= PASSO:
			_acc = fmod(_acc, PASSO)  # engasgo: o resto é descartado (Review Focus 2)
	alfa = clampf(_acc / PASSO, 0.0, 1.0)
	_desenhar(alfa)


func _input(ev: InputEvent) -> void:
	if not _ativa or not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	if modo == "demo":
		var k := (ev as InputEventKey).physical_keycode
		if k in [KEY_J, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			avancar_demo()
		elif k == KEY_ESCAPE:
			pular_demo()
		return
	var nome := _nome_da_tecla((ev as InputEventKey).physical_keycode)
	if nome != "":
		_apertos[nome + "_p"] = true
		if nome == "pausa":
			pausar(not pausada)


## Pausa ou continua: a lógica para de andar e a música fica parada no ponto.
func pausar(sim: bool) -> void:
	if not _ativa or sim == pausada:
		return
	pausada = sim
	if _musica != null:
		_musica.stream_paused = sim
	pausou.emit(sim)


static func _nome_da_tecla(k: int) -> String:
	match k:
		KEY_A, KEY_LEFT:
			return "esquerda"
		KEY_D, KEY_RIGHT:
			return "direita"
		KEY_W, KEY_UP, KEY_SPACE:
			return "pulo"
		KEY_S, KEY_DOWN:
			return "baixo"
		KEY_J:
			return "ataque"
		KEY_K:
			return "especial"
		KEY_L:
			return "escudo"
		KEY_ESCAPE:
			return "pausa"
	return ""


func _teclas() -> Dictionary:
	if teclas_de_teste is Dictionary:
		return teclas_de_teste
	var t := {
		"esquerda": Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT),
		"direita": Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT),
		"cima": Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP),
		"pulo": Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_SPACE),
		"baixo": Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN),
		"ataque": Input.is_physical_key_pressed(KEY_J),
		"especial": Input.is_physical_key_pressed(KEY_K),
		"escudo": Input.is_physical_key_pressed(KEY_L),
		"pausa": false,
	}
	for k in _apertos:
		t[k] = true
	_apertos.clear()
	return t


## Um passo da lógica: entradas, partida, eventos (som, VFX, tremor) e o fim.
func _passo() -> void:
	if modo == "demo":
		_passo_demo()
		return
	var e0: Dictionary = _cpu_jogador.decidir(partida, 0) if jogador_cpu else _entrada.ler(_teclas())
	var e1: Dictionary = _cpu_chefe.decidir(partida, 1)
	partida.passo([e0, e1])
	for p in _pontos_ko.duplicate():
		p["t"] = int(p["t"]) - 1
		if int(p["t"]) <= 0:
			_pontos_ko.erase(p)
	_eventos(partida.eventos)
	passou.emit(partida.eventos)
	if partida.fase in ["game", "fim"] and _musica != null and _musica.playing:
		_musica.stop()  # no GAME! a música da luta para (o resultado tem a dele)
	for ef in _efeitos.duplicate():
		ef["q"] = int(ef["q"]) + 1
		if int(ef["q"]) >= int((ef["dados"] as Dictionary).get("quadros", 1)):
			(ef["no"] as Node).queue_free()
			_efeitos.erase(ef)
	if _tremor_t > 0:
		_tremor_t -= 1
	if partida.fase == "fim" and not _acabou:
		_acabou = true
		_tocar_som("narrator_winner", -1)
		terminou.emit(partida.vencedor == 0, (partida.acertos[0] as Dictionary).duplicate())


func _eventos(evs: Array) -> void:
	for ev in evs:
		match String(ev.get("t", "")):
			"som", "voz":
				_tocar_som(String(ev.get("id", "")), int(ev.get("lutador", -1)))
			"efeito":
				_novo_efeito(ev)
			"tremor":
				_tremor = maxf(_tremor, float(ev.get("forca", 4)))
				_tremor_t = int(ev.get("forca", 4)) * 2
			"ko":
				_pontos_ko.append({"pos": ev.get("pos", Vector2.ZERO), "t": int(ev.get("quadros", 30))})
			"app_quebra":  # o app cai e quebra: o golpe de efeito de sempre e o som de erro do Win11
				_novo_efeito({"id": "effect_hit1", "pos": Vector2(ev["pos"]) + Vector2(0, -14), "face": 1, "escala": 1.0})
				_sons_win.tocar("error")


func _tocar_som(id: String, lutador: int) -> void:
	if id == "":
		return
	var rel := ""
	if lutador >= 0 and lutador < partida.lutadores.size():
		rel = String((partida.lutadores[lutador].dados.get("sons", {}) as Dictionary).get(id, ""))
	if rel == "":
		rel = String((SSF2Dados.comum().get("sons", {}) as Dictionary).get(id, ""))
	if rel == "":
		return
	var stream := _ogg(rel)
	if stream == null:
		return
	for a in _sons:
		if not (a as AudioStreamPlayer).playing:
			a.stream = stream
			a.play()
			return


func _dados_do_efeito(id: String) -> Dictionary:
	var c: Dictionary = SSF2Dados.comum()
	if (c.get("efeitos", {}) as Dictionary).has(id):
		return c["efeitos"][id]
	if (c.get("misc", {}) as Dictionary).has(id):
		return c["misc"][id]
	return {}


func _novo_efeito(ev: Dictionary) -> void:
	var d := _dados_do_efeito(String(ev.get("id", "")))
	if d.is_empty():
		return
	var s := Sprite2D.new()
	s.centered = false
	s.region_enabled = true
	s.texture = _textura(RAIZ + String(d["tira"]))
	s.z_index = 25
	var ppu := float(d.get("px_por_unidade", 2.0))
	var esc := float(ev.get("escala", 1.0))
	var face := int(ev.get("face", 1))
	s.offset = -Vector2(float(d["origem"][0]), float(d["origem"][1]))
	s.scale = Vector2(esc * face / ppu, esc / ppu)
	s.position = ev.get("pos", Vector2.ZERO)
	if ev.has("rotacao"):
		s.rotation_degrees = float(ev["rotacao"]) * face
	_mundo.add_child(s)
	_efeitos.append({"no": s, "dados": d, "q": 0})
	_quadro_da_folha(s, d, 0)


static func _quadro_da_folha(s: Sprite2D, a: Dictionary, q: int) -> void:
	var idx: Array = a.get("indices", [0])
	var u := int(idx[clampi(q, 0, idx.size() - 1)])
	var col := maxi(1, int(a.get("colunas", 1)))
	var w := float(a["w"])
	var h := float(a["h"])
	s.region_rect = Rect2((u % col) * w, int(u / col) * h, w, h)


# --- desenho --------------------------------------------------------------------------------------------------

## Onde o lutador i está desenhado agora (mundo do SSF2): lerp(pos_antes, pos, alfa).
func posicao_desenhada(i: int) -> Vector2:
	var l = partida.lutadores[i]
	return l.pos_antes.lerp(l.pos, alfa)


## Ponto do mundo do SSF2 na tela (1280×720).
func na_tela(p: Vector2) -> Vector2:
	return _mundo.transform * p


func _alvo_da_camera() -> Vector2:
	var caixa := _caixa_dos_lutadores()
	var lim: Rect2 = partida.palco.limite_camera
	var z := _zoom_alvo()
	var meia := BASE * 0.5 / z
	var c := caixa.get_center()
	c.x = clampf(c.x, lim.position.x + meia.x, maxf(lim.position.x + meia.x, lim.end.x - meia.x))
	c.y = clampf(c.y, lim.position.y + meia.y, maxf(lim.position.y + meia.y, lim.end.y - meia.y))
	return c


# Vcam.getPositions: os alvos são os lutadores vivos (Character.reset tira no KO, m_checkRevival devolve no
# renascimento; a visibilidade não conta, a Capa Dimensional segue enquadrada) e os pontos de KO por
# m_respawnDelay passos (Character.killCharacterDeathBounds → addTimedTargetPoint)
func _caixa_dos_lutadores() -> Rect2:
	if modo == "demo":
		return partida.palco.limite_camera  # a demonstração mostra o palco inteiro
	var caixa := Rect2()
	var tem := false
	for l in partida.lutadores:
		if l.cs == SSF2Lutador.DEAD:
			continue
		var r := Rect2(l.pos + Vector2(-60.0, -110.0), Vector2(120.0, 140.0))
		caixa = r if not tem else caixa.merge(r)
		tem = true
	for p in _pontos_ko:
		var r := Rect2(p["pos"], Vector2.ZERO)
		caixa = r if not tem else caixa.merge(r)
		tem = true
	if not tem:
		return partida.palco.limite_camera
	return caixa


# Vcam: o zoom para caber os dois (com folga), sem passar do limite de câmera nem aproximar demais
func _zoom_alvo() -> float:
	var caixa := _caixa_dos_lutadores()
	var lim: Rect2 = partida.palco.limite_camera
	var z := minf(BASE.x / maxf(caixa.size.x, 1.0), BASE.y / maxf(caixa.size.y, 1.0))
	var minimo := maxf(BASE.x / lim.size.x, BASE.y / lim.size.y)
	return clampf(z, minimo, 1.6)


func _desenhar(a: float) -> void:
	_zoom = lerpf(_zoom, _zoom_alvo(), 0.12)
	_cam = _cam.lerp(_alvo_da_camera(), 0.15)
	var tremor := Vector2.ZERO
	if _tremor_t > 0:
		tremor = Vector2((_tremor_t % 2) * 2.0 - 1.0, ((_tremor_t / 2) % 2) * 2.0 - 1.0) * _tremor * 0.5
	var escala := 2.0 * _zoom  # a tela do SSF2 em 2×
	_mundo.scale = Vector2(escala, escala)
	_mundo.position = TELA * 0.5 - (_cam + tremor) * escala
	if modo != "demo":
		for i in partida.lutadores.size():
			_desenhar_lutador(i, a)
	_desenhar_perigos()
	for pr in partida.projeteis:
		_desenhar_projetil(pr)
	for id in _projeteis.keys():
		var vivo := false
		for pr in partida.projeteis:
			if int(pr["id"]) == int(id):
				vivo = true
		if not vivo:
			(_projeteis[id] as Node).queue_free()
			_projeteis.erase(id)
	for ef in _efeitos:
		_quadro_da_folha(ef["no"], ef["dados"], int(ef["q"]))


func _desenhar_lutador(i: int, a: float) -> void:
	var l = partida.lutadores[i]
	var s: Sprite2D = _sprites[i]
	s.visible = l.visivel and l.cs != SSF2Lutador.DEAD
	if not s.visible:
		_escudos[i].visible = false
		return
	var anim: Dictionary = (l.dados.get("animacoes", {}) as Dictionary).get(l.anim, {})
	if anim.is_empty():
		return
	s.texture = _textura(RAIZ + String(anim["tira"]))
	_quadro_da_folha(s, anim, l.quadro_visual())
	var ppu := float(anim.get("px_por_unidade", 2.0))
	s.offset = -Vector2(float(anim["origem"][0]), float(anim["origem"][1]))
	s.scale = Vector2(float(l.face) / ppu, 1.0 / ppu)
	var p := posicao_desenhada(i)
	if l.hitstun > 0 and l.cs in [SSF2Lutador.INJURED, SSF2Lutador.FLYING]:
		p.x += 2.0 if (partida.tick / 2) % 2 == 0 else -2.0  # o tremor do congelamento (Character.checkHitStun)
	s.position = p
	(s.material as ShaderMaterial).set_shader_parameter("brilho", float(l.brilho) / 100.0)
	if i == 1:
		(s.material as ShaderMaterial).set_shader_parameter("tempo", float(partida.tick) / 30.0)
	_desenhar_escudo(i, l, p)


# a bolha do escudo (shield1 do DAT67), do tamanho do m_shieldPower como o m_resizeShield
func _desenhar_escudo(i: int, l, p: Vector2) -> void:
	var esc: Sprite2D = _escudos[i]
	esc.visible = l.cs == SSF2Lutador.SHIELDING
	if not esc.visible:
		return
	var d := _dados_do_efeito("shield1")
	if d.is_empty():
		esc.visible = false
		return
	esc.texture = _textura(RAIZ + String(d["tira"]))
	_quadro_da_folha(esc, d, 0)
	var minimo := float(l.stats.get("minShieldSize", 0.5))
	var maximo := float(l.stats.get("maxShieldSize", 1.4))
	var tam: float = float(l.escudo_hp) / 100.0 * (maximo - minimo) + minimo
	var ppu := float(d.get("px_por_unidade", 2.0))
	esc.offset = -Vector2(float(d["origem"][0]), float(d["origem"][1]))
	esc.scale = Vector2(tam / ppu, tam / ppu)
	esc.position = p + Vector2(float(l.stats.get("shield_x_offset", 0.0)) * l.face, -float(l.stats.get("height", 40.0)) / 3.0
		+ float(l.stats.get("shield_y_offset", 0.0)))
	esc.modulate = Color(1, 1, 1, 0.6)


func _desenhar_projetil(pr: Dictionary) -> void:
	var id := int(pr["id"])
	var s: Sprite2D = _projeteis.get(id)
	if s == null:
		s = Sprite2D.new()
		var sprite := String((pr["dados"] as Dictionary).get("sprite", ""))
		if sprite != "":
			s.texture = _textura(RAIZ + sprite)
		s.z_index = 20
		_mundo.add_child(s)
		_projeteis[id] = s
	s.position = pr["pos"]
	s.scale = Vector2(float(pr["face"]) * 0.5, 0.5)


# --- apps que caem ----------------------------------------------------------------------------------------

# um Sprite2D por app (o ícone do Win11, 32×32, nearest) entre o palco e os lutadores; no aviso treme 1 px e a sombra
# vermelha marca o ponto do chão onde ele vai cair
func _desenhar_perigos() -> void:
	if partida.perigos == null:
		return
	var vivos := {}
	for app in partida.perigos.apps:
		var id := int(app["id"])
		vivos[id] = true
		var s: Sprite2D = _apps_nos.get(id)
		if s == null:
			s = Sprite2D.new()
			s.texture = Win11Tema.icone(String(app["icone"]))
			s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			s.scale = Vector2.ONE * 0.875  # 32 px para a caixa de 28 unidades
			s.z_index = 12
			_mundo.add_child(s)
			_apps_nos[id] = s
			var nova := Sprite2D.new()
			nova.texture = _textura_da_sombra()
			nova.z_index = 11
			_mundo.add_child(nova)
			_sombras_nos[id] = nova
		var pos: Vector2 = app["pos"]
		var aviso := String(app["estado"]) == "aviso"
		s.position = pos + Vector2((float(partida.tick % 2) * 2.0 - 1.0) if aviso else 0.0, -14.0)
		var sb: Sprite2D = _sombras_nos[id]
		var c: Dictionary = {} if String(app["estado"]) == "no_chao" else partida.palco.chao_sob(pos.x, pos.y, partida.palco.limite_ko.end.y, false)
		sb.visible = not c.is_empty()
		if sb.visible:
			sb.position = Vector2(pos.x, float(c["y"]))
			sb.modulate.a = 0.9 if aviso and partida.tick % 6 < 3 else 0.6
	for id in _apps_nos.keys():
		if not vivos.has(id):
			(_apps_nos[id] as Node).queue_free()
			(_sombras_nos[id] as Node).queue_free()
			_apps_nos.erase(id)
			_sombras_nos.erase(id)


func _textura_da_sombra() -> Texture2D:
	if _sombra_tex == null:
		var img := Image.create(32, 10, false, Image.FORMAT_RGBA8)
		for y in 10:
			for x in 32:
				var d := pow((x - 15.5) / 16.0, 2) + pow((y - 4.5) / 5.0, 2)
				img.set_pixel(x, y, Color(0.9, 0.1, 0.1, 0.55) if d <= 1.0 else Color(0, 0, 0, 0))
		_sombra_tex = ImageTexture.create_from_image(img)
	return _sombra_tex


# --- demonstração (modo "demo") -----------------------------------------------------------------------------

# Cada fala da demonstração dispara uma ação no cenário (ver ACOES_DA_DEMO). Avança com `avancar_demo()` (J, Enter ou
# Espaço); `pular_demo()` (Esc) vai direto para a luta. A grade de 8 ícones fica parada até a ação mandar.
func _iniciar_demo(falas: Array) -> void:
	_demo = {"falas": falas, "i": -1, "t": 0, "icones": [], "popup": null, "popup_t": 0, "cursor": null, "flash": null,
		"flash_t": 0, "infectado": false, "virus": null, "virus_t": -1, "texto": ""}
	for k in 8:
		var s := Sprite2D.new()
		s.texture = Win11Tema.icone(String(SSF2AppsCaindo.ICONES[k]))
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.scale = Vector2.ONE * 1.2
		s.z_index = 12
		var base := GRADE_DA_DEMO + Vector2(k % 2, k / 2) * GRADE_PASSO
		s.position = base
		_mundo.add_child(s)
		(_demo["icones"] as Array).append({"no": s, "base": base, "estado": "parado", "vel": 0.0, "queda_em": 0, "t": 0})
	avancar_demo()


## A fala que está na tela agora ("" fora da demonstração).
func fala_atual() -> String:
	return String(_demo.get("texto", ""))


## Próxima fala da demonstração (depois da última, começa a luta).
func avancar_demo() -> void:
	if modo != "demo":
		return
	_demo["i"] = int(_demo["i"]) + 1
	var falas: Array = _demo["falas"]
	if int(_demo["i"]) >= falas.size():
		_fim_demo()
		return
	var f: Dictionary = falas[int(_demo["i"])]
	_demo["texto"] = String(f.get("fala", ""))
	demo_fala.emit(String(_demo["texto"]))
	_acao_da_demo(String(f.get("acao", "nada")))


func pular_demo() -> void:
	if modo == "demo":
		_fim_demo()


func _fim_demo() -> void:
	for chave in ["popup", "cursor", "flash", "virus"]:
		if _demo.get(chave) is Node:
			(_demo[chave] as Node).queue_free()
	for ic in _demo.get("icones", []):
		if is_instance_valid(ic["no"]):
			(ic["no"] as Node).queue_free()
	_demo = {}
	modo = "luta"
	_acc = 0.0
	_tocar_musica()
	_cam = _alvo_da_camera()
	_zoom = _zoom_alvo()
	demo_terminou.emit()


func _acao_da_demo(acao: String) -> void:
	match acao:
		"popup_premio":
			_demo_popup()
		"infectar":
			_demo["infectado"] = true
			_demo["flash_t"] = 0
			var f := ColorRect.new()
			f.color = Color(0.3, 1.0, 0.3, 0.5)
			f.size = TELA
			f.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(f)
			_demo["flash"] = f
			for chave in ["popup", "cursor"]:
				if _demo.get(chave) is Node:
					(_demo[chave] as Node).queue_free()
					_demo[chave] = null
			_sons_win.tocar("error")
			var sfx = _opcoes.get("sfx_glitch")
			if sfx != null and is_instance_valid(sfx) and not ((sfx.cfg as Dictionary).get("arquivos", {}) as Dictionary).is_empty():
				sfx.estalo(int(((sfx.cfg as Dictionary)["arquivos"] as Dictionary).keys()[0]))
		"apps_caem":
			var n := 0
			for k in [1, 4, 6]:
				var ic: Dictionary = _demo["icones"][k]
				ic["estado"] = "espera"
				ic["queda_em"] = int(_demo["t"]) + 12 * n
				n += 1
		"virus_surge":
			var v := Sprite2D.new()
			v.centered = false
			v.region_enabled = true
			v.z_index = 15
			var shader := Shader.new()
			shader.code = SHADER_BRILHO
			var mat := ShaderMaterial.new()
			mat.shader = shader
			mat.set_shader_parameter("virus", 1.0)
			mat.set_shader_parameter("faixas", 0.0 if reduzir_efeitos else 1.0)
			v.material = mat
			_mundo.add_child(v)
			_demo["virus"] = v
			_demo["virus_t"] = 0
			_sons_win.tocar("exclamation")


# a janelinha falsa do prêmio no meio da tela e o cursor que anda até o botão e clica
func _demo_popup() -> void:
	var p := Panel.new()
	p.position = Vector2(420, 200)
	p.size = Vector2(440, 200)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var corpo := StyleBoxFlat.new()
	corpo.bg_color = Color("f1f3f8")
	corpo.border_color = Color("2b3a67")
	corpo.set_border_width_all(3)
	p.add_theme_stylebox_override("panel", corpo)
	var barra := ColorRect.new()
	barra.color = Color("d8423b")
	barra.size = Vector2(440, 34)
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(barra)
	_rotulo_da_demo(p, "PARABÉNS!", Vector2(12, 4), 440.0, 22, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	_rotulo_da_demo(p, "Você ganhou um prêmio!", Vector2(0, 58), 440.0, 30, Color("1b2440"), HORIZONTAL_ALIGNMENT_CENTER)
	var botao := ColorRect.new()
	botao.name = "Botao"
	botao.color = Color("2f9e44")
	botao.position = Vector2(110, 120)
	botao.size = Vector2(220, 46)
	botao.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(botao)
	_rotulo_da_demo(botao, "[CLIQUE AQUI]", Vector2(0, 8), 220.0, 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	p.z_index = 100  # acima das camadas do palco (as janelas têm z 10)
	add_child(p)
	_demo["popup"] = p
	_demo["popup_t"] = 0
	var c := Sprite2D.new()
	c.centered = false
	c.texture = _textura_do_cursor()
	c.scale = Vector2.ONE * 2.0
	c.position = Vector2(1020, 640)
	c.z_index = 101
	add_child(c)
	_demo["cursor"] = c
	_sons_win.tocar("notify")


func _rotulo_da_demo(pai: Control, texto: String, pos: Vector2, largura: float, tamanho: int, cor: Color, alinhamento: HorizontalAlignment) -> void:
	var lb := Label.new()
	lb.text = texto
	lb.position = pos
	lb.size = Vector2(largura, 0)
	lb.horizontal_alignment = alinhamento
	lb.add_theme_font_size_override("font_size", tamanho)
	lb.add_theme_color_override("font_color", cor)
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(lb)


# a setinha do cursor, pixel a pixel (11×16)
func _textura_do_cursor() -> Texture2D:
	var img := Image.create(11, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		var larg := mini(y + 1, 11) if y < 11 else 4
		for x in larg:
			var borda := x == 0 or x == larg - 1 or y == 0 or y == 15
			img.set_pixel(x, y, Color.BLACK if borda else Color.WHITE)
	return ImageTexture.create_from_image(img)


func _passo_demo() -> void:
	_demo["t"] = int(_demo["t"]) + 1
	var t := int(_demo["t"])
	if _demo.get("popup") is Node:
		_demo["popup_t"] = int(_demo["popup_t"]) + 1
		var pt := int(_demo["popup_t"])
		var cur: Sprite2D = _demo["cursor"]
		cur.position = Vector2(1020, 640).lerp(Vector2(640, 342), smoothstep(0.0, 1.0, minf(pt / 50.0, 1.0)))
		var botao := (_demo["popup"] as Node).get_node_or_null("Botao") as ColorRect
		if botao != null:
			botao.color = Color("1f6b2e") if pt >= 54 and pt < 62 else Color("2f9e44")
	if _demo.get("flash") is Node:
		_demo["flash_t"] = int(_demo["flash_t"]) + 1
		var ft := int(_demo["flash_t"])
		(_demo["flash"] as ColorRect).color.a = 0.5 * (1.0 - ft / 14.0)
		if ft >= 14:
			(_demo["flash"] as Node).queue_free()
			_demo["flash"] = null
	var k := 0
	for ic in _demo["icones"]:
		_passo_do_icone(ic, k, t)
		k += 1
	if int(_demo["virus_t"]) >= 0:
		_passo_do_virus_da_demo(t)


func _passo_do_icone(ic: Dictionary, k: int, t: int) -> void:
	if String(ic["estado"]) == "fim" or not is_instance_valid(ic["no"]):
		return  # testa antes de tipar: atribuir um nó já liberado a uma variável tipada é erro
	var s: Sprite2D = ic["no"]
	var tremor := Vector2(sin(t * 1.7 + k * 2.3), cos(t * 2.1 + k * 1.1)) * 1.5
	match String(ic["estado"]):
		"parado", "espera":
			s.position = (ic["base"] as Vector2) + (tremor if bool(_demo["infectado"]) else Vector2.ZERO)
			if String(ic["estado"]) == "espera" and t >= int(ic["queda_em"]):
				ic["estado"] = "caindo"
		"caindo":
			ic["vel"] = minf(float(ic["vel"]) + 0.55, 14.0)
			var pe := s.position.y + 19.0
			var c: Dictionary = partida.palco.chao_sob(s.position.x, pe, pe + float(ic["vel"]), false)
			if not c.is_empty():
				s.position.y = float(c["y"]) - 19.0
				ic["estado"] = "no_chao"
				ic["t"] = 0
			else:
				s.position.y += float(ic["vel"])
				if s.position.y > partida.palco.limite_ko.end.y:
					s.queue_free()
					ic["estado"] = "fim"
		"no_chao":
			ic["t"] = int(ic["t"]) + 1
			if int(ic["t"]) >= 25:
				_novo_efeito({"id": "effect_hit1", "pos": s.position, "face": 1, "escala": 1.0})
				_sons_win.tocar("error")
				s.queue_free()
				ic["estado"] = "fim"


# o vírus: o stand do chefe com o shader, surge com glitch (some e volta, treme de lado) no lugar de entrada p2
func _passo_do_virus_da_demo(t: int) -> void:
	_demo["virus_t"] = int(_demo["virus_t"]) + 1
	var vt := int(_demo["virus_t"])
	var v: Sprite2D = _demo["virus"]
	var anim: Dictionary = (partida.lutadores[1].dados.get("animacoes", {}) as Dictionary).get("stand", {})
	if anim.is_empty():
		return
	v.texture = _textura(RAIZ + String(anim["tira"]))
	_quadro_da_folha(v, anim, vt % maxi(1, (anim.get("indices", [0]) as Array).size()))
	var ppu := float(anim.get("px_por_unidade", 2.0))
	v.offset = -Vector2(float(anim["origem"][0]), float(anim["origem"][1]))
	v.scale = Vector2(-1.0 / ppu, 1.0 / ppu)
	var e: Vector2 = partida.palco.entradas.get("p2", Vector2(780, 540))
	var glitch := vt < 18
	v.visible = not glitch or vt % 3 != 0
	v.position = e + (Vector2(float((vt * 7) % 5 - 2) * 3.0, 0.0) if glitch and not reduzir_efeitos else Vector2.ZERO)
	(v.material as ShaderMaterial).set_shader_parameter("tempo", float(t) / 30.0)


## Para tudo: some com os nós, para os sons e devolve Engine.time_scale e o barramento Master.
## Solta as texturas e sons guardados entre as lutas (static): quem fecha o programa chama antes de sair, senão a
## ordem de limpeza da saída às vezes acusa "resources still in use".
static func esvaziar_caches() -> void:
	_texturas.clear()
	_sons_cache.clear()


func liberar() -> void:
	_ativa = false
	for a in _sons:
		(a as AudioStreamPlayer).stop()
	if _musica != null:
		_musica.stop()
	for c in get_children():
		remove_child(c)
		c.free()
	_sons.clear()
	_sprites.clear()
	_escudos.clear()
	_efeitos.clear()
	_projeteis.clear()
	_camadas.clear()
	_pontos_ko.clear()
	_apps_nos.clear()
	_sombras_nos.clear()
	_demo = {}
	_sons_win = null
	_musica = null
	_mundo = null
	Engine.time_scale = 1.0
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(bus, _master_mudo_antes)
	AudioServer.set_bus_volume_db(bus, _master_volume_antes)
