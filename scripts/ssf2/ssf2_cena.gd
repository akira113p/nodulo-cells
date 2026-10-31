extends CanvasLayer
## Cena da luta do SSF2 (andares 3 e 4): o palco Desk em camadas, os lutadores desenhados das folhas de
## quadros extraídas do jogo, efeitos (VFX) e sons pelos eventos da partida, a música do Desk em laço e a
## câmera que enquadra os dois dentro do limite de câmera do palco, com o tremor dos golpes. A lógica roda a
## 30 passos/s (Main.FRAMERATE) num acumulador de no máximo 4 passos por quadro; o desenho interpola entre o
## passo anterior e o atual. Nada lê a tela inteira (sem hint_screen_texture).

signal terminou(venceu: bool, acertos: Dictionary)
signal pediu_sair
signal pausou(pausado: bool)
signal passou(eventos: Array)  # depois de cada passo da lógica, com os eventos dele (o placar escuta)

const SSF2Dados := preload("res://scripts/ssf2/ssf2_dados.gd")
const SSF2Partida := preload("res://scripts/ssf2/ssf2_partida.gd")
const SSF2Lutador := preload("res://scripts/ssf2/ssf2_lutador.gd")
const SSF2CPU := preload("res://scripts/ssf2/ssf2_cpu.gd")
const SSF2Entrada := preload("res://scripts/ssf2/ssf2_entrada.gd")
const SSF2Palco := preload("res://scripts/ssf2/ssf2_palco.gd")

const PASSO := 1.0 / 30.0
const MAX_PASSOS := 4
const TELA := Vector2(1280, 720)
const BASE := Vector2(640, 360)  # a tela do SSF2; o desenho é 2× (1280×720)
const RAIZ := "res://assets/rea/ssf2/luta/"
const SONS_SIMULTANEOS := 12
# InteractiveSprite.setBrightness: ColorTransform com offset brilho × 2,55 em r, g e b (o alfa fica)
const SHADER_BRILHO := """shader_type canvas_item;
uniform float brilho = 0.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	COLOR = vec4(min(c.rgb + vec3(brilho), vec3(1.0)), c.a);
}
"""

static var _texturas := {}  # caminho → Texture2D (fica para as próximas tentativas)
static var _sons_cache := {}  # caminho → AudioStreamOggVorbis

var partida: RefCounted
var alfa := 0.0
var jogador_cpu := false  # o estagiário no computador (captura e testes)
var teclas_de_teste = null  # Dictionary: no lugar do Input
var pausada := false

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
var _time_scale_antes := 1.0
var _master_mudo_antes := false
var _master_volume_antes := 0.0


func _init() -> void:
	layer = 30


## Monta a luta: o estagiário (teclado) contra o chefe (`id_chefe`) no computador de nível `nivel_cpu`.
func iniciar(id_chefe: String, nivel_cpu: int) -> void:
	_time_scale_antes = Engine.time_scale
	var bus := AudioServer.get_bus_index("Master")
	_master_mudo_antes = AudioServer.is_bus_mute(bus)
	_master_volume_antes = AudioServer.get_bus_volume_db(bus)
	partida = SSF2Partida.new(SSF2Dados.palco(), ["estagiario", id_chefe], 2)
	_cpu_chefe = SSF2CPU.new(nivel_cpu, 1 + nivel_cpu)
	_cpu_jogador = SSF2CPU.new(5, 77)
	_entrada = SSF2Entrada.new()
	_acc = 0.0
	_acabou = false
	_pontos_ko.clear()
	_ativa = true
	_montar()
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
		stream = AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(caminho))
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
	for i in partida.lutadores.size():
		_desenhar_lutador(i, a)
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
	_musica = null
	_mundo = null
	Engine.time_scale = 1.0
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(bus, _master_mudo_antes)
	AudioServer.set_bus_volume_db(bus, _master_volume_antes)
