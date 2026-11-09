extends CanvasLayer
## Placar e telas da luta do SSF2 (andares 3 e 4): o DamageCounter do DAT55 — o número com a cor do
## InteractiveSprite.setDamage e o pulso do throbDamageCounter (rótulo "throb" do damageMC_holder), o "%", o nome
## e os ícones de vida, nas posições do HudMenu.spaceHealthBoxes —, a contagem 3-2-1/GO/GAME do countdownTimer
## (DAT67), a legenda das lições de data/ssf2_lutas.json (a luta não para), a pausa, o resultado (pose win/lose e
## Main_battle_results) e o cartão da lição com "Tentar de novo". Textos na Nimbus Sans T Black Condensed do jogo.

signal tentar_de_novo
signal sair
signal resultado_fechado  # o jogador confirmou (ou o tempo acabou) depois da tela de resultado

const SSF2Dados := preload("res://scripts/ssf2/ssf2_dados.gd")
const SSF2Cena := preload("res://scripts/ssf2/ssf2_cena.gd")
const DcAssets := preload("res://scripts/world/dc_assets.gd")
const RAIZ := "res://assets/rea/ssf2/luta/"
const LUTAS := "res://data/ssf2_lutas.json"
const K := 2.0  # px da tela por px do SSF2 (640×360 em 1280×720)
const PX := 2.0  # px das imagens por px do SSF2 (tools/ssf2/luta_extras.py)
const PASSO := 1.0 / 30.0
const LEGENDA_SEGUNDOS := 2.5  # spec: 2–3 s
const RESULTADO_MINIMO := 1.0  # antes disso a confirmação não fecha o resultado
const RESULTADO_MAXIMO := 6.0
# os filtros dos campos "damage" do DAT55: Glow preto (blur 3, força 6) e DropShadow preto (45°, distância 1,5)
const CONTORNO := 1.5
const SOMBRA := Vector2(1.06, 1.06)
const TEXTO_CONTROLES := "CONTROLES\nA/D ou setas: mover\nW, seta cima ou Espaço: pular\nS ou seta baixo: agachar\nJ: golpe\nK: especial\nL: escudo\nL e J: agarrar\nEsc: pausa"

static var _fontes := {}

var cena: CanvasLayer
var _placares: Array = []  # por lutador: {"pulso", "dano", "pct", "vidas", "valor", "q", "cor"}
var _contagem: Sprite2D
var _legenda: Dictionary = {}
var _controles: Dictionary = {}
var _legenda_t := 0.0
var _pausa: Control
var _resultado: Control
var _resultado_titulo: Label
var _resultado_t := -1.0
var _resultado_fechado := false
var _vencedor := ""
var _poses: Array = []  # {"no": Sprite2D, "anim": Dictionary, "q": int}
var _poses_acc := 0.0
var _cartao: Control
var _cartao_texto: Label
var _botoes := {}
var _licoes := {}
var _tick := -1
var _musica: AudioStreamPlayer
var _montado := false  # o placar e as telas só montam quando a luta começa (na demonstração do andar 3 só há a fala)
var _fala: Dictionary = {}  # a caixa de fala da demonstração (retrato do Meta Knight e texto)
var _fala_caixa: Control


func _init() -> void:
	layer = 31


## Liga o placar à cena da luta (depois do cena.iniciar()).
func ligar(c: CanvasLayer) -> void:
	cena = c
	_licoes = licoes_do_chefe(String(c.partida.lutadores[1].id))
	c.passou.connect(_ao_passo)
	c.pausou.connect(_ao_pausar)
	c.terminou.connect(_ao_terminar)
	sair.connect(func(): c.pediu_sair.emit())
	if c.modo == "demo":
		_montar_fala()
		c.demo_fala.connect(_ao_fala_da_demo)
		c.demo_terminou.connect(_ao_fim_da_demo)
		_ao_fala_da_demo(c.fala_atual())
	else:
		_montar()


## As lições do andar do chefe em data/ssf2_lutas.json ({golpe: {"nome", "legenda", "cartao"}}).
static func licoes_do_chefe(id_chefe: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(LUTAS))
	if d is Dictionary:
		for andar in (d as Dictionary).values():
			if String(andar.get("chefe", "")) == id_chefe:
				return andar.get("licoes", {})
	return {}


# --- números do jogo (InteractiveSprite.setDamage) -----------------------------------------------------

static func _numeros() -> Dictionary:
	return ((SSF2Dados.comum().get("hud", {}) as Dictionary).get("placar", {}) as Dictionary).get("numeros", {})


## O número do placar: o dano entre 0 e 999; entre 0 e 1,5 mostra 1, senão o teto do dano.
static func numero_do_dano(dano: float) -> String:
	var n := _numeros()
	var d := clampf(dano, 0.0, float(n.get("teto", 999)))
	if d > 0.0 and d < float(n.get("um_abaixo_de", 1.5)):
		return "1"
	return str(int(ceil(d)))


## A cor do placar: t = min(dano / 300, 1); até 0,6 vai do branco ao vermelho, depois o vermelho escurece.
static func cor_do_dano(dano: float) -> Color:
	var n := _numeros()
	var t := minf(clampf(dano, 0.0, float(n.get("teto", 999))) / float(n.get("cor_escala", 300)), 1.0)
	var lim := float(n.get("cor_vermelho", 0.6))
	var r := 255.0 if t < lim else 255.0 - float(n.get("cor_escurece", 128)) * (t - lim) / lim
	var gb := 0.0 if t >= lim else 255.0 - 255.0 * t / lim
	return Color8(int(r), int(gb), int(gb))


# --- montagem -----------------------------------------------------------------------------------------

func _montar() -> void:
	_montado = true
	var comum: Dictionary = SSF2Dados.comum()
	var hud: Dictionary = comum.get("hud", {})
	var pl: Dictionary = hud.get("placar", {})
	var num: Dictionary = pl.get("numeros", {})
	var motor: Dictionary = SSF2Dados.motor()
	var centro := Vector2(float(motor.get("largura", 640)), float(motor.get("altura", 360))) * 0.5
	var fonte_texto := _fonte(String(comum.get("fonte_texto", "")))
	for i in cena.partida.lutadores.size():
		# HudMenu: o menu no centro da tela e o placar i em (x0 + passo·i, y)
		var pos := centro + Vector2(float(num.get("x0", -275)) + float(num.get("passo", 150)) * i, float(num.get("y", 133.5)))
		_placares.append(_novo_placar(i, pos * K, hud, pl))
	_contagem = Sprite2D.new()
	_contagem.centered = false
	_contagem.region_enabled = true
	_contagem.position = centro * K
	_contagem.visible = false
	add_child(_contagem)
	_legenda = _texto_na_tela(Vector2(60, 26), 1160.0, 32, HORIZONTAL_ALIGNMENT_CENTER, fonte_texto)
	(_legenda["no"] as Node).visible = false
	# os controles, pequenos, no canto direito, para o jogador ver o que apertar durante a luta
	_controles = _texto_na_tela(Vector2(1050, 260), 220.0, 14, HORIZONTAL_ALIGNMENT_LEFT, fonte_texto)
	_escrever(_controles, TEXTO_CONTROLES)
	(_controles["no"] as Node2D).modulate = Color(1, 1, 1, 0.85)
	_musica = AudioStreamPlayer.new()
	_musica.volume_db = -6.0
	add_child(_musica)
	_montar_pausa(fonte_texto)
	_montar_resultado(fonte_texto)
	_montar_cartao(fonte_texto)


func _novo_placar(i: int, pos: Vector2, hud: Dictionary, pl: Dictionary) -> Dictionary:
	var l = cena.partida.lutadores[i]
	var raiz := Node2D.new()
	raiz.position = pos
	raiz.scale = Vector2(K, K)
	add_child(raiz)
	var cont: Dictionary = hud.get("contador", {})
	if not cont.is_empty():
		var fundo := Sprite2D.new()
		fundo.centered = false
		fundo.texture = SSF2Cena._textura(RAIZ + String(cont["tira"]))
		fundo.offset = -Vector2(float(cont["origem"][0]), float(cont["origem"][1]))
		fundo.scale = Vector2.ONE / float(cont.get("px_por_unidade", PX))
		raiz.add_child(fundo)
	var fonte_num := _fonte(String(SSF2Dados.comum().get("fonte", "")))
	var holder := Node2D.new()  # damageMC_holder
	holder.transform = _matriz(pl["dano"]["clipe"])
	raiz.add_child(holder)
	var pulso := Node2D.new()  # damageMC: o pulso mexe aqui
	holder.add_child(pulso)
	var dano := _campo(pl["dano"], fonte_num, true)
	pulso.add_child(dano["no"])
	var pc_clipe := Node2D.new()  # percent_mc
	pc_clipe.transform = _matriz(pl["porcento"]["clipe"])
	raiz.add_child(pc_clipe)
	var pct := _campo(pl["porcento"], fonte_num, true)
	pc_clipe.add_child(pct["no"])
	_escrever(pct, "%")
	var nome := _campo(pl["nome"], _fonte(String(SSF2Dados.comum().get("fonte_texto", ""))), false)
	raiz.add_child(nome["no"])
	var cn: Array = (pl["nome"]["texto"] as Dictionary).get("cor", [255, 255, 255, 255])
	_escrever(nome, cena.nome_chefe if i == 1 and cena.nome_chefe != "" else String(l.dados.get("nome", l.id)))
	_colorir(nome, Color8(int(cn[0]), int(cn[1]), int(cn[2]), int(cn[3])))
	var vidas := []
	var id := String(l.id)
	var tira := String((hud.get("estoque", {}) as Dictionary).get(id, ""))
	var origem: Array = (hud.get("estoque_origem", {}) as Dictionary).get(id, [0, 0])
	for m in pl.get("vidas", []):
		var s := Sprite2D.new()  # stockicon0..4
		s.centered = false
		if tira != "":
			s.texture = SSF2Cena._textura(RAIZ + tira)
		s.offset = -Vector2(float(origem[0]), float(origem[1]))
		s.transform = _matriz(m) * Transform2D.IDENTITY.scaled(Vector2.ONE / PX)
		raiz.add_child(s)
		vidas.append(s)
	return {"pulso": pulso, "dano": dano, "pct": pct, "vidas": vidas, "valor": "", "q": -1, "cor": Color.WHITE}


# [a, b, c, d, tx, ty] do SWF: x' = a·x + c·y + tx, y' = b·x + d·y + ty
static func _matriz(m: Array) -> Transform2D:
	return Transform2D(Vector2(float(m[0]), float(m[1])), Vector2(float(m[2]), float(m[3])), Vector2(float(m[4]), float(m[5])))


# um campo de texto do DAT55 (limites, altura, alinhamento); com os filtros do jogo, o contorno (Glow) e a sombra
# (DropShadow) pretos são cópias deslocadas por baixo (a fonte é bitmap)
func _campo(campo: Dictionary, fonte: Font, filtros: bool) -> Dictionary:
	var t: Dictionary = campo["texto"]
	var no := Node2D.new()
	if campo.has("campo"):
		no.transform = _matriz(campo["campo"])
	var lim: Array = t["limites"]
	var alinhamento := {"direita": HORIZONTAL_ALIGNMENT_RIGHT, "centro": HORIZONTAL_ALIGNMENT_CENTER}.get(
		String(t.get("alinhamento", "")), HORIZONTAL_ALIGNMENT_LEFT) as HorizontalAlignment
	var desvios: Array = []
	if filtros:
		desvios.append(Vector2(CONTORNO, CONTORNO) + SOMBRA)
		for k in 8:
			desvios.append(Vector2.RIGHT.rotated(k * TAU / 8.0) * CONTORNO)
	desvios.append(Vector2.ZERO)
	var copias := []
	for d in desvios:
		var lb := Label.new()
		lb.position = Vector2(float(lim[0]), float(lim[1])) + d
		lb.size = Vector2(float(lim[2]) - float(lim[0]), float(lim[3]) - float(lim[1]))
		lb.label_settings = LabelSettings.new()
		lb.label_settings.font = fonte
		lb.label_settings.font_size = maxi(1, int(round(float(t.get("altura", 12.0)))))
		lb.label_settings.font_color = Color.BLACK
		lb.horizontal_alignment = alinhamento
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		no.add_child(lb)
		copias.append(lb)
	(copias[-1] as Label).label_settings.font_color = Color.WHITE
	return {"no": no, "frente": copias[-1], "copias": copias}


func _texto_na_tela(pos: Vector2, largura: float, tamanho: int, alinhamento: HorizontalAlignment, fonte: Font) -> Dictionary:
	var no := Node2D.new()
	no.position = pos
	add_child(no)
	var copias := []
	var desvios: Array = [Vector2(3, 3)]
	for k in 8:
		desvios.append(Vector2.RIGHT.rotated(k * TAU / 8.0) * 2.0)
	desvios.append(Vector2.ZERO)
	for d in desvios:
		var lb := Label.new()
		lb.position = d
		lb.size = Vector2(largura, 0)
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.horizontal_alignment = alinhamento
		lb.label_settings = LabelSettings.new()
		lb.label_settings.font = fonte
		lb.label_settings.font_size = tamanho
		lb.label_settings.font_color = Color.BLACK
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		no.add_child(lb)
		copias.append(lb)
	(copias[-1] as Label).label_settings.font_color = Color.WHITE
	return {"no": no, "frente": copias[-1], "copias": copias}


static func _escrever(t: Dictionary, texto: String) -> void:
	for lb in t["copias"]:
		(lb as Label).text = texto


static func _colorir(t: Dictionary, cor: Color) -> void:
	for lb in t["copias"]:
		var ls := (lb as Label).label_settings
		ls.font_color = cor if lb == t["frente"] else Color(0, 0, 0, cor.a)


static func _fonte(caminho: String) -> Font:
	if _fontes.has(caminho):
		return _fontes[caminho]
	var f: Font = null
	if caminho != "" and ResourceLoader.exists(caminho):
		var r = load(caminho)
		if r is FontFile:
			var ff := (r as FontFile).duplicate() as FontFile
			ff.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
			f = ff
	if f == null and caminho != "":
		var ff := FontFile.new()
		if ff.load_bitmap_font(String(caminho)) == OK:
			ff.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
			f = ff
	if f == null:
		f = ThemeDB.fallback_font
	_fontes[caminho] = f
	return f


func _tela_escura(alfa: float) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.size = Vector2(1280, 720)
	var fundo := ColorRect.new()
	fundo.color = Color(0, 0, 0, alfa)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.size = Vector2(1280, 720)
	c.add_child(fundo)
	c.visible = false
	add_child(c)
	return c


func _novo_botao(pai: Control, texto: String, fonte: Font, ao_apertar: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.add_theme_font_override("font", fonte)
	b.add_theme_font_size_override("font_size", 32)
	b.custom_minimum_size = Vector2(360, 56)
	b.pressed.connect(ao_apertar)
	pai.add_child(b)
	_botoes[texto] = b
	return b


func _rotulo(pai: Control, texto: String, fonte: Font, tamanho: int, pos: Vector2, largura: float) -> Label:
	var lb := Label.new()
	lb.text = texto
	lb.position = pos
	lb.size = Vector2(largura, 0)
	lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.label_settings = LabelSettings.new()
	lb.label_settings.font = fonte
	lb.label_settings.font_size = tamanho
	lb.label_settings.outline_size = 0
	lb.label_settings.shadow_color = Color(0, 0, 0, 0.9)
	lb.label_settings.shadow_offset = Vector2(3, 3)
	pai.add_child(lb)
	return lb


func _montar_pausa(fonte: Font) -> void:
	_pausa = _tela_escura(0.55)
	_rotulo(_pausa, "Pausa", fonte, 64, Vector2(0, 200), 1280.0)
	var caixa := VBoxContainer.new()
	caixa.position = Vector2(460, 320)
	caixa.add_theme_constant_override("separation", 16)
	_pausa.add_child(caixa)
	_novo_botao(caixa, "Continuar", fonte, func(): cena.pausar(false))
	_novo_botao(caixa, "Sair da luta", fonte, func(): sair.emit())


func _montar_resultado(fonte: Font) -> void:
	_resultado = _tela_escura(0.6)
	_resultado_titulo = _rotulo(_resultado, "", fonte, 64, Vector2(0, 90), 1280.0)


func _montar_cartao(fonte: Font) -> void:
	_cartao = _tela_escura(0.75)
	var painel := ColorRect.new()
	painel.color = Color(0.08, 0.09, 0.14, 0.95)
	painel.position = Vector2(190, 150)
	painel.size = Vector2(900, 420)
	_cartao.add_child(painel)
	_rotulo(_cartao, "Lição", fonte, 48, Vector2(190, 175), 900.0)
	_cartao_texto = _rotulo(_cartao, "", fonte, 32, Vector2(240, 260), 800.0)
	var caixa := VBoxContainer.new()
	caixa.position = Vector2(460, 470)
	_cartao.add_child(caixa)
	_novo_botao(caixa, "Tentar de novo", fonte, func():
		_cartao.visible = false
		tentar_de_novo.emit())


# --- fala da demonstração ---------------------------------------------------------------------------------

# a caixa em baixo da tela: o retrato do Meta Knight (npc_idle.png, primeiro quadro) à esquerda e o texto, uma fala por vez
func _montar_fala() -> void:
	var fonte_texto := _fonte(String(SSF2Dados.comum().get("fonte_texto", "")))
	_fala_caixa = Control.new()
	_fala_caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fala_caixa)
	var painel := ColorRect.new()
	painel.color = Color(0.05, 0.06, 0.12, 0.88)
	painel.position = Vector2(110, 600)  # só em cima da barra de tarefas: o vírus surge acima dela
	painel.size = Vector2(1060, 112)
	painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fala_caixa.add_child(painel)
	var e := DcAssets.entry("anims", "npc_ssf2_meta_knight")
	if not e.is_empty():
		var at := AtlasTexture.new()
		at.atlas = DcAssets.tex("anims", "npc_ssf2_meta_knight")
		at.region = Rect2(0, 0, float(e.get("w", 64)), float(e.get("h", 57)))
		var retrato := Sprite2D.new()
		retrato.texture = at
		retrato.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		retrato.scale = Vector2.ONE * 1.8
		retrato.position = Vector2(190, 656)
		_fala_caixa.add_child(retrato)
	_fala = _texto_na_tela(Vector2(270, 608), 880.0, 24, HORIZONTAL_ALIGNMENT_LEFT, fonte_texto)
	remove_child(_fala["no"])
	_fala_caixa.add_child(_fala["no"])
	var dica := _texto_na_tela(Vector2(800, 688), 360.0, 14, HORIZONTAL_ALIGNMENT_RIGHT, fonte_texto)
	_escrever(dica, "J / Enter / Espaço: avançar    Esc: pular")
	remove_child(dica["no"])
	_fala_caixa.add_child(dica["no"])


func _ao_fala_da_demo(texto: String) -> void:
	if not _fala.is_empty():
		_escrever(_fala, texto)


func _ao_fim_da_demo() -> void:
	if _fala_caixa != null:
		_fala_caixa.queue_free()
		_fala_caixa = null
		_fala = {}
	_montar()


## O texto da fala da demonstração que está na tela ("" fora dela).
func fala_visivel() -> String:
	return String((_fala["frente"] as Label).text) if not _fala.is_empty() else ""


# --- a cada quadro --------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not _montado or cena == null or not is_instance_valid(cena) or cena.partida == null:
		return
	var p = cena.partida
	var passos := maxi(0, int(p.tick) - _tick) if _tick >= 0 else 0
	_tick = int(p.tick)
	for i in _placares.size():
		_atualizar_placar(i, passos)
	_atualizar_contagem()
	if _legenda_t > 0.0:
		_legenda_t -= delta
		if _legenda_t <= 0.0:
			(_legenda["no"] as Node).visible = false
	_atualizar_resultado(delta)


func _atualizar_placar(i: int, passos: int) -> void:
	var pl: Dictionary = _placares[i]
	var l = cena.partida.lutadores[i]
	var valor := numero_do_dano(float(l.dano))
	if valor != String(pl["valor"]):
		if String(pl["valor"]) != "":
			pl["q"] = 0  # throbDamageCounter: gotoAndPlay("throb")
		pl["valor"] = valor
		_escrever(pl["dano"], valor)
	elif int(pl["q"]) >= 0:
		pl["q"] = int(pl["q"]) + passos
	pl["cor"] = cor_do_dano(float(l.dano))
	var cor: Color = pl["cor"]
	var pulso: Array = ((SSF2Dados.comum().get("hud", {}) as Dictionary).get("placar", {}) as Dictionary).get("pulso", [])
	var q := int(pl["q"])
	if q >= 0 and q < pulso.size():
		var f: Array = pulso[q]
		(pl["pulso"] as Node2D).transform = _matriz(f)
		# o ColorTransform do quadro sobre a cor do texto
		cor = Color(cor.r * float(f[6]) + float(f[9]) / 255.0, cor.g * float(f[7]) + float(f[10]) / 255.0,
			cor.b * float(f[8]) + float(f[11]) / 255.0, cor.a)
	else:
		pl["q"] = -1
		(pl["pulso"] as Node2D).transform = Transform2D.IDENTITY
	_colorir(pl["dano"], cor)
	_colorir(pl["pct"], cor)
	for k in (pl["vidas"] as Array).size():
		(pl["vidas"][k] as Sprite2D).visible = k < int(l.vidas)


# o countdownTimer: 3-2-1 no pronto, GO no vai, GAME no fim, no quadro em que a fase está
func _atualizar_contagem() -> void:
	var p = cena.partida
	var chave := String({"pronto": "contagem", "vai": "vai", "game": "game"}.get(String(p.fase), ""))
	var d: Dictionary = (SSF2Dados.comum().get("misc", {}) as Dictionary).get(chave, {}) if chave != "" else {}
	_contagem.visible = not d.is_empty()
	if d.is_empty():
		return
	_contagem.texture = SSF2Cena._textura(RAIZ + String(d["tira"]))
	_contagem.offset = -Vector2(float(d["origem"][0]), float(d["origem"][1]))
	_contagem.scale = Vector2.ONE * K / float(d.get("px_por_unidade", PX))
	SSF2Cena._quadro_da_folha(_contagem, d, mini(int(p.passos_na_fase()), int(d.get("quadros", 1)) - 1))


# --- legenda ------------------------------------------------------------------------------------------

## Uma legenda curta no alto da tela por `segundos`; a luta continua.
func legenda(texto: String, segundos: float) -> void:
	_escrever(_legenda, texto)
	(_legenda["no"] as Node).visible = texto != ""
	_legenda_t = segundos


func legenda_atual() -> String:
	return String((_legenda["frente"] as Label).text) if (_legenda["no"] as Node).visible else ""


# um especial do chefe (ou um app que cai) acerta o estagiário: a legenda da lição (b*_air conta como b*)
func _ao_passo(evs: Array) -> void:
	for ev in evs:
		if String(ev.get("t", "")) != "acerto" or int(ev.get("vitima", -1)) != 0:
			continue
		if int(ev.get("atacante", -1)) != 1 and String(ev.get("golpe", "")) != "app_caindo":
			continue
		var golpe := String(ev.get("golpe", "")).trim_suffix("_air")
		if _licoes.has(golpe):
			legenda(String((_licoes[golpe] as Dictionary).get("legenda", "")), LEGENDA_SEGUNDOS)


# --- pausa --------------------------------------------------------------------------------------------

func _ao_pausar(pausado: bool) -> void:
	if not _montado:
		return
	_pausa.visible = pausado and not _resultado.visible and not _cartao.visible
	if _pausa.visible:
		(_botoes["Continuar"] as Button).grab_focus()


func pausa_visivel() -> bool:
	return _pausa.visible


func botao(texto: String) -> Button:
	return _botoes.get(texto)


# --- resultado e cartão ---------------------------------------------------------------------------------

func _ao_terminar(venceu: bool, _acertos: Dictionary) -> void:
	var p = cena.partida
	var vencedor = p.lutadores[0] if venceu else p.lutadores[1]
	var perdedor = p.lutadores[1] if venceu else p.lutadores[0]
	_vencedor = String(vencedor.id)
	var nome_vencedor: String = cena.nome_chefe if not venceu and cena.nome_chefe != "" else String(vencedor.dados.get("nome", vencedor.id))
	_resultado_titulo.text = "%s venceu!" % nome_vencedor
	for pose in _poses:
		(pose["no"] as Node).queue_free()
	_poses = [_pose(vencedor, "win", Vector2(470, 600), 1, 3.0), _pose(perdedor, "lose", Vector2(830, 600), -1, 2.4)]
	_pausa.visible = false
	_resultado.visible = true
	_resultado_t = 0.0
	_resultado_fechado = false
	var m := SSF2Cena._ogg(String((SSF2Dados.comum().get("musica", {}) as Dictionary).get("resultado", "")))
	if m != null:
		_musica.stream = m
		_musica.play()


func _pose(l, rotulo: String, pos: Vector2, face: int, escala: float) -> Dictionary:
	var anim: Dictionary = (l.dados.get("animacoes", {}) as Dictionary).get(rotulo, {})
	var s := Sprite2D.new()
	s.centered = false
	s.region_enabled = true
	s.position = pos
	if not anim.is_empty():
		s.texture = SSF2Cena._textura(RAIZ + String(anim["tira"]))
		s.offset = -Vector2(float(anim["origem"][0]), float(anim["origem"][1]))
		var ppu := float(anim.get("px_por_unidade", PX))
		s.scale = Vector2(escala * face / ppu, escala / ppu)
		SSF2Cena._quadro_da_folha(s, anim, 0)
	_resultado.add_child(s)
	return {"no": s, "anim": anim, "q": 0}


func _atualizar_resultado(delta: float) -> void:
	if not _resultado.visible:
		return
	_resultado_t += delta
	_poses_acc += delta
	while _poses_acc >= PASSO:
		_poses_acc -= PASSO
		for pose in _poses:
			var anim: Dictionary = pose["anim"]
			if anim.is_empty():
				continue
			var n := int(anim.get("quadros", 1))
			pose["q"] = (int(pose["q"]) + 1) % n if bool(anim.get("laco", false)) else mini(int(pose["q"]) + 1, n - 1)
			SSF2Cena._quadro_da_folha(pose["no"], anim, int(pose["q"]))
	if _resultado_t >= RESULTADO_MAXIMO:
		_fechar_resultado()


# no andar, as teclas são engolidas no _input (nada vaza para o escritório) e o placar as lê antes: o resultado
# fecha com J/K/Enter/Espaço; na pausa e no cartão, cima/baixo trocam o botão e J/Enter/Espaço apertam
func _input(ev: InputEvent) -> void:
	if not _montado or not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	var k := (ev as InputEventKey).physical_keycode
	var confirma := k in [KEY_J, KEY_K, KEY_ENTER, KEY_SPACE, KEY_KP_ENTER]
	if _resultado.visible:
		if confirma and _resultado_t >= RESULTADO_MINIMO:
			_fechar_resultado()
			get_viewport().set_input_as_handled()
		return
	var menu: Control = _pausa if _pausa.visible else (_cartao if _cartao.visible else null)
	if menu == null:
		return
	var botoes: Array = []
	for b in _botoes.values():
		if menu.is_ancestor_of(b):
			botoes.append(b)
	if botoes.is_empty():
		return
	var atual := maxi(0, botoes.find(get_viewport().gui_get_focus_owner()))
	if k in [KEY_UP, KEY_W, KEY_DOWN, KEY_S]:
		(botoes[posmod(atual + (-1 if k in [KEY_UP, KEY_W] else 1), botoes.size())] as Button).grab_focus()
		get_viewport().set_input_as_handled()
	elif confirma:
		get_viewport().set_input_as_handled()
		(botoes[atual] as Button).pressed.emit()


func _fechar_resultado() -> void:
	if _resultado_fechado:
		return
	_resultado_fechado = true
	resultado_fechado.emit()


func resultado_visivel() -> bool:
	return _resultado.visible


func vencedor_no_resultado() -> String:
	return _vencedor


## O cartão da derrota: a lição e "Tentar de novo".
func cartao(licao: String) -> void:
	_resultado.visible = false
	_pausa.visible = false
	_cartao_texto.text = licao
	_cartao.visible = true
	(_botoes["Tentar de novo"] as Button).grab_focus()


func cartao_visivel() -> bool:
	return _cartao.visible


func cartao_texto() -> String:
	return _cartao_texto.text


## Os textos do placar do lutador i ("12%") e a cor do número (sem o pulso).
func texto_do_placar(i: int) -> String:
	return String(_placares[i]["valor"]) + "%"


func cor_do_placar(i: int) -> Color:
	return _placares[i]["cor"]


func vidas_no_placar(i: int) -> int:
	var n := 0
	for s in _placares[i]["vidas"]:
		if (s as Sprite2D).visible:
			n += 1
	return n
