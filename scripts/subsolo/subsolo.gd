extends Node
## O Subsolo (Data Center) em 7 áreas: as áreas 1–6 têm geometria própria (plataformas em `game.active_platforms`, chão
## do jogador por área, desenho em camada própria, `dc_world` escondido); a área 7 ("final") é o corredor até o Núcleo
## do dc_sacrificio. É filho do dc_sacrificio, que dá a câmera de cinema (`camera_para`) e a fase "subsolo".

const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")
const DcAssets := preload("res://scripts/world/dc_assets.gd")
const Tarefas := preload("res://scripts/subsolo/tarefas/tarefas.gd")
const TarefaPainel := preload("res://scripts/subsolo/tarefas/tarefa_painel.gd")
const Estacoes := preload("res://scripts/subsolo/subsolo_estacoes.gd")
const Limpo := preload("res://scripts/subsolo/subsolo_limpo.gd")
const Fuga := preload("res://scripts/subsolo/subsolo_fuga.gd")
const Diretor := preload("res://scripts/subsolo/subsolo_diretor.gd")
const Vfx := preload("res://scripts/subsolo/subsolo_vfx.gd")
const Ambience := preload("res://scripts/subsolo/subsolo_ambience.gd")
const Polish := preload("res://scripts/subsolo/subsolo_polish.gd")
const SubsoloAssets := preload("res://scripts/subsolo/subsolo_assets.gd")
const Homenagem := preload("res://scripts/subsolo/subsolo_homenagem.gd")
const Referencias := preload("res://scripts/subsolo/subsolo_referencias.gd")
const Chuva := preload("res://scripts/subsolo/subsolo_chuva.gd")
const Fx := preload("res://scripts/subsolo/subsolo_fx.gd")
const Combate := preload("res://scripts/combate/combate.gd")
const SONS := "res://assets/rea/subsolo/sons/"
const ALCANCE_E := 50.0
const CHAO_PADRAO := 570.0

signal area_entrada(id)
## a sobrecarga (a última tarefa do labirinto): a cena da explosão toca e a fuga se anuncia (exatamente uma vez)
signal fuga_iniciada
signal cena_fim(id)

var game: Node
var sacrificio: Node
## A instabilidade da realidade (criada pelo sistema.gd): enquanto há um evento, as peças e painéis das áreas passam por ela na hora de desenhar.
var realidade: Node = null
const Gerador := preload("res://scripts/subsolo/subsolo_gerador.gd")
var area_id := ""
var checkpoint := Vector2.ZERO
## condições que o resto do Subsolo liga (ex.: "tarefas_completas" quando todas as estações do labirinto foram feitas)
var requisitos := {}

var _area := {}
var _cena: Node2D
var _t_area := 0.0
var _chao_original := CHAO_PADRAO
var _plataformas := []  # as entradas de game.active_platforms desta área, na ordem do JSON
var _colapsadas := {}
var _forja_avisou := false
var _npcs_originais := []
## as tarefas do labirinto (estado criado ao começar o Subsolo e mantido até sair dele), as estações no mundo e o painel modal
var tarefas: Tarefas
var estacoes: Node2D
var painel: CanvasLayer
var _sobrecarga_pendente := false
var _msg_porta := 0.0
var _glitch_pausado := false
## a fuga em chamas (só na área "fuga") e o relógio dela
var fuga: Fuga
var _t_fuga := 0.0
var _pisadas := {}
var _explosoes_vistas := {}
## a cena curta em curso ("" = nenhuma): o diretor, o relógio dela (sem a câmera lenta) e de onde os focos são medidos
var _diretor := Diretor.new()
var _cena_id := ""
var _t_cena := 0.0
var _ancora := Vector2.ZERO
var _cenas_vistas := {}
## os VFX (acima do jogador) e o relógio das faíscas dos racks
var vfx: Node2D
var ambiencia: Node
var polimento: Node2D
var _t_faisca := 1.0
var _tocador: AudioStreamPlayer
var arte := SubsoloAssets.new()
## referências de outros universos espalhadas pelas áreas (props, mensagens, aparições, sons)
var referencias: Node2D
## a colisão das realidades: itens de outros universos caindo das rachaduras do teto
var chuva: Node2D
## efeitos pixel animados (explosões, vórtices, impactos): folhas CC0 do OpenGameArt
var fx: Node2D
var combate: Node2D
var _escudo := -1
## a vida do estagiário no Subsolo (a barra do HUD): itens que explodem machucam, itens de cura recuperam
var vida := 100.0
var _inv := 0.0          # invulnerável logo depois de apanhar
var _inv_estrela := 0.0  # invulnerável pela estrela
signal vida_mudou(v: float)
var _preso := 0.0  # segundos que a armadilha ainda segura o estagiário


func setup(g: Node, s: Node) -> void:
	game = g
	sacrificio = s
	_cena = Node2D.new()
	_cena.name = "SubsoloArea"
	_cena.z_index = -14
	_cena.light_mask = 0
	_cena.visible = false
	_cena.draw.connect(_desenhar)
	add_child(_cena)
	fuga_iniciada.connect(_ao_fuga_iniciada)
	estacoes = Estacoes.new()
	estacoes.name = "Estacoes"
	estacoes.z_index = -6
	add_child(estacoes)
	painel = TarefaPainel.new()
	add_child(painel)
	painel.concluida.connect(_ao_tarefa_concluida)
	painel.fechada.connect(_ao_painel_fechado)
	painel.cancelada.connect(func(_id): _pausar_glitch(false))
	vfx = Vfx.new()
	vfx.z_index = 6
	add_child(vfx)
	vfx.flash.connect(func(i): _flash_vfx(i))
	ambiencia = Ambience.new()
	ambiencia.name = "AmbienciaDataCenter"
	add_child(ambiencia)
	polimento = Polish.new()
	polimento.name = "PolimentoDataCenter"
	polimento.z_index = 4
	add_child(polimento)
	polimento.impacto_camera.connect(func(forca: float, _importante: bool): sacrificio.shake = maxf(sacrificio.shake, forca))
	polimento.som_evento.connect(func(id: String, forca: float): ambiencia.evento(id, forca))
	referencias = Referencias.new()
	referencias.name = "Referencias"
	referencias.z_index = -5
	add_child(referencias)
	referencias.vfx = vfx
	referencias.sub = self
	referencias.sacrificio = s
	referencias.jogador_no = g.player
	fx = Fx.new()
	fx.name = "Fx"
	fx.z_index = 5
	add_child(fx)
	chuva = Chuva.new()
	chuva.name = "Chuva"
	chuva.fx = fx
	referencias.fx = fx
	chuva.z_index = 4
	chuva.sub = self
	chuva.sacrificio = s
	add_child(chuva)
	referencias.chuva = chuva
	combate = Combate.new()
	combate.name = "Combate"
	add_child(combate)
	combate.setup(self, g, s)
	_tocador = AudioStreamPlayer.new()
	_tocador.volume_db = -6.0
	add_child(_tocador)
	_diretor.carregar()
	arte.carregar()


## Áreas 1–6 (a 7ª, "final", usa o corredor do dc_sacrificio).
func ativo() -> bool:
	return area_id != "" and not bool(_area.get("usa_dc_world", false))


func _flash_vfx(i: float) -> void:
	sacrificio.flash = maxf(sacrificio.flash, i)
	sacrificio.flash_color = Color(1.0, 0.8, 0.5)


## Toca um som do catálogo do REA (assets/rea/subsolo/sons).
## um som curto do universo "dono" de cada área ao entrar nela (data/subsolo_stingers.json)
func _stinger(id: String) -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/subsolo_stingers.json"))
	if d is Dictionary and (d as Dictionary).has(id):
		referencias._tocar(String(d[id]["arquivo"]), float(d[id]["db"]))


## Dano ao estagiário (com empurrão e um instante de invulnerabilidade); a 0 de vida volta ao último checkpoint.
func dano(n: float, origem := Vector2(1.0e9, 0.0)) -> bool:
	if not ativo() or _inv > 0.0 or _inv_estrela > 0.0 or tarefa_aberta() or (combate != null and combate.entrega.ativa):
		return false
	vida = maxf(0.0, vida - n)
	_inv = 0.9
	var pl = game.player
	if origem.x < 1.0e8:
		var dir := 1.0 if pl.position.x >= origem.x else -1.0
		pl.velocity = Vector2(dir * 280.0, -230.0)
	sacrificio.flash = maxf(sacrificio.flash, 0.22)
	sacrificio.flash_color = Color(1.0, 0.2, 0.15)
	sacrificio.shake = maxf(sacrificio.shake, 0.35)
	fx.tocar("golpe_pequeno", pl.position + Vector2(0.0, -60.0), 0.34, Color(1.0, 0.75, 0.7))
	referencias._tocar("res://assets/rea/subsolo_minecraft/sons/dano.ogg", -6.0)
	vida_mudou.emit(vida)
	if vida <= 0.0:
		vida = 100.0
		reiniciar_no_checkpoint()
	return true


func curar(n: float) -> void:
	vida = minf(100.0, vida + n)
	vida_mudou.emit(vida)


func invulneravel(segundos: float) -> void:
	_inv_estrela = maxf(_inv_estrela, segundos)


func invulneravel_agora() -> bool:
	return _inv > 0.0 or _inv_estrela > 0.0


## as plataformas desta área que ainda não caíram (onde a chuva de itens pousa)
func plataformas_vivas() -> Array:
	return game.active_platforms.filter(func(p): return String(p.get("tipo", "")) == "subsolo")


func tocar_som(nome: String, db := -6.0) -> void:
	var s = load(SONS + nome + ".ogg")
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func trava_jogador() -> bool:
	return _cena_id != "" or _preso > 0.0 or tarefa_aberta() or (combate != null and combate.trava())


## A armadilha do chão segura o estagiário parado por alguns segundos.
func prender(segundos: float) -> void:
	_preso = maxf(_preso, segundos)


func cena_atual() -> String:
	return _cena_id


## Toca uma cena curta (câmera do diretor, barras, câmera lenta). O jogador fica parado até ela acabar ou ser pulada.
func tocar_cena(id: String) -> void:
	if _cena_id != "" or _diretor.duracao(id) <= 0.0:
		return
	_cena_id = id
	_t_cena = 0.0
	_ancora = game.player.position


func pular_cena() -> void:
	if _cena_id != "":
		_fim_cena()


func _fim_cena() -> void:
	var id := _cena_id
	_cena_id = ""
	Engine.time_scale = 1.0
	sacrificio.roll_extra = 0.0
	sacrificio.letterbox_para(0.0)
	if not ativo():
		sacrificio.camera_para(Vector2(game.player.position.x, game.player.position.y - 120.0), 1.0, 5.0, 0.0)
	if id == "entrada" and ativo():
		chuva.invasao()  # os universos invadem a antecâmara, um de cada vez
	cena_fim.emit(id)


func _tocar_uma_vez(id: String) -> void:
	if not _cenas_vistas.has(id):
		_cenas_vistas[id] = true
		tocar_cena(id)


func _input(event: InputEvent) -> void:
	if _cena_id != "" and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		pular_cena()


func _exit_tree() -> void:
	if _cena_id != "":
		Engine.time_scale = 1.0


func objetivo() -> String:
	if tarefas != null and area_id == "corredor_racks" and tarefas.total() > 0 and not tarefas.completo():
		return "Conclua as tarefas (%d de %d)" % [tarefas.feitas(), tarefas.total()]
	return String(_area.get("objetivo", ""))


func entrar(id: String, spawn_x := -1.0) -> void:
	var a := Mapa.area(id)
	if a.is_empty() or game == null:
		return
	var natural: bool = sacrificio.phase == "subsolo" and spawn_x < 0.0
	pular_cena()  # mudar de área encerra a cena da área anterior
	if area_id == "":
		_chao_original = game.ground_y
		_npcs_originais = game.active_npcs.duplicate(true)
		_novas_tarefas()
		_cenas_vistas.clear()
	_area = a
	area_id = id
	_t_area = 0.0
	game.room_width = float(a["largura"])
	game.ground_y = float(a["ground_y"])
	game.player.ground_y = game.ground_y
	game.active_platforms.clear()
	_plataformas.clear()
	_colapsadas.clear()
	_forja_avisou = false
	_pisadas.clear()
	_explosoes_vistas.clear()
	fuga = Fuga.new(a, game.player.run_speed, 7) if id == "fuga" else null
	_t_fuga = 0.0
	vfx.definir_parede_fogo(fuga != null, fuga.fogo_x(0.0) if fuga != null else 0.0, float(a["altura"]))
	vfx.definir_avisos_explosao([])
	vfx.limpar_ambiente()
	polimento.configurar(id, a)
	polimento.definir_fogo(fuga != null, fuga.fogo_x(0.0) if fuga != null else 0.0)
	ambiencia.area(id)
	for p in a["plataformas"]:
		var ent := {"tipo": "subsolo", "x": float(p["x"]), "top_y": float(p["top_y"]), "half_w": float(p["half_w"])}
		game.active_platforms.append(ent)
		_plataformas.append(ent)
	sacrificio.world_h = float(a["altura"])
	var usa_dc := bool(a.get("usa_dc_world", false))
	game.active_npcs = _npcs_originais.duplicate(true) if usa_dc else []
	# o dc_world refaz o `visible` a cada quadro; parado, ele fica escondido de verdade
	game.dc_world.process_mode = Node.PROCESS_MODE_INHERIT if usa_dc else Node.PROCESS_MODE_DISABLED
	game.dc_world.visible = usa_dc
	_cena.visible = not usa_dc
	var sp: Array = a["spawn"]
	game.player.position = Vector2(spawn_x if spawn_x >= 0.0 else float(sp[0]), float(sp[1]))
	game.player.velocity = Vector2.ZERO
	checkpoint = game.player.position
	_cena.queue_redraw()
	referencias.area(id)
	chuva.area(id)
	fx.limpar()
	combate.area(id)
	_ligar_estacoes(a)
	vfx.luz_emergencia(id == "antecamara")
	var luzes := []
	for l in a.get("lamps", []):
		luzes.append(Vector2(float(l[0]), float(l[1]) + 20.0))
	vfx.definir_luzes(luzes)
	if id == "final":
		sacrificio.iniciar_corredor()
	area_entrada.emit(id)
	if natural:
		_stinger(id)
		match id:
			"antecamara":
				_tocar_uma_vez("entrada")
			"poco_a":
				tocar_cena("queda_poco")
			"hub":
				_tocar_uma_vez("revelacao_hub")
			"final":
				_tocar_uma_vez("porta_nucleo")


## Saiu do Subsolo (trocou de andar): devolve o mundo normal.
func parar() -> void:
	if _cena_id != "":
		_fim_cena()
	if area_id == "":
		return
	area_id = ""
	_area = {}
	requisitos.clear()
	if painel != null and painel.ativa:
		painel.sair()
	_pausar_glitch(false)
	tarefas = null
	_sobrecarga_pendente = false
	estacoes.limpar()
	fuga = null
	vfx.definir_parede_fogo(false, 0.0, 720.0)
	vfx.definir_avisos_explosao([])
	vfx.limpar_ambiente()
	polimento.limpar()
	ambiencia.parar()
	_cena.visible = false
	game.player.modulate = Color.WHITE
	vida = 100.0
	referencias.area("")
	chuva.area("")
	fx.limpar()
	combate.area("")  # o equipamento e a cena dos NPCs já vista ficam: sair e voltar não tira nada
	vfx.luz_emergencia(false)
	sacrificio.world_h = 720.0
	game.ground_y = _chao_original
	game.player.ground_y = _chao_original
	game.dc_world.process_mode = Node.PROCESS_MODE_INHERIT
	game.dc_world.visible = true


func reiniciar_no_checkpoint() -> void:
	game.player.position = checkpoint
	game.player.velocity = Vector2.ZERO
	combate.reiniciar(checkpoint.x)
	referencias.morreu()
	sacrificio.flash = 0.25
	sacrificio.flash_color = Color(1.0, 0.45, 0.2)
	if fuga != null:
		# o fogo recua para atrás do checkpoint e as plataformas que ainda não deviam ter caído voltam
		_t_fuga = maxf(0.0, (checkpoint.x - 350.0 - fuga.x0) / fuga.v)
		_explosoes_vistas.clear()
		_aplicar_colapsos()


## As paredes do labirinto (área com `solidos`): o estagiário não atravessa, e a velocidade horizontal zera no choque.
func _physics_process(_delta: float) -> void:
	if _area.is_empty() or game == null or not _area.has("solidos"):
		return
	var certa: Vector2 = Gerador.empurrar(game.player.position, _area["solidos"])
	if certa != game.player.position:
		game.player.position = certa
		game.player.velocity.x = 0.0


func _process(delta: float) -> void:
	_preso = maxf(0.0, _preso - delta)
	if _cena_id != "":
		_t_cena += delta / maxf(Engine.time_scale, 0.05)
		var a := _diretor.amostra(_cena_id, _t_cena, _ancora)
		sacrificio.camera_para(a["foco"], float(a["zoom"]), 30.0, 1.0)
		sacrificio.roll_extra = float(a["roll"])
		sacrificio.letterbox_para(float(a["letterbox"]))
		Engine.time_scale = float(a["lenta"])
		if _t_cena >= _diretor.duracao(_cena_id):
			_fim_cena()
	if area_id == "final":
		_t_area += delta
		polimento.atualizar(game.player.position, _t_area)
		ambiencia.atualizar(delta, 0.0)
	if not ativo():
		return
	_t_area += delta
	var pl = game.player
	referencias.avancar(delta, pl.position)
	_inv = maxf(0.0, _inv - delta)
	_inv_estrela = maxf(0.0, _inv_estrela - delta)
	# o escudo elétrico acompanha o estagiário enquanto a estrela vale
	if _inv_estrela > 0.0:
		if _escudo < 0:
			_escudo = fx.tocar("escudo_eletrico", pl.position + Vector2(0.0, -55.0), 0.55, Color(1.0, 0.95, 0.5), true)
		else:
			fx.mover(_escudo, pl.position + Vector2(0.0, -55.0))
	elif _escudo >= 0:
		fx.parar(_escudo)
		_escudo = -1
	pl.modulate = Color(1.0, 1.0, 1.0, 0.45 + 0.4 * absf(sin(_t_area * 22.0))) if _inv > 0.0 else (Color.from_hsv(fposmod(_t_area * 2.0, 1.0), 0.35, 1.0) if _inv_estrela > 0.0 else Color.WHITE)
	chuva.ativa = _cena_id == "" and sacrificio.phase in ["subsolo", "corredor"] and not tarefa_aberta()
	chuva.avancar(delta, pl.position)
	if _cena_id == "" and not (combate != null and combate.entrega.ativa):
		if area_id == "final" and sacrificio.phase == "corredor":
			# corredor de honra: a câmera abre e vai um pouco à frente dele, sem tirar o controle
			var cam: Dictionary = Homenagem.camera(pl.position.x, pl.position.y)
			sacrificio.camera_para(cam["foco"], float(cam["zoom"]), 3.0, 1.0)
			sacrificio.letterbox_para(float(cam["letterbox"]))
		else:
			sacrificio.camera_para(Vector2(pl.position.x, pl.position.y - 120.0), 1.0, 5.0, 1.0)
	for c in _area.get("checkpoints", []):
		if pl.position.x >= float(c) and float(c) > checkpoint.x and pl.on_ground and float(_area["altura"]) <= 720.0:
			checkpoint = Vector2(float(c), pl.position.y)
	if pl.position.y > float(_area["altura"]) + 200.0:
		reiniciar_no_checkpoint()
	_colapsos(delta)
	if fuga != null:
		_t_fuga += delta
		vfx.parede_fogo(fuga.fogo_x(_t_fuga), float(_area["altura"]), _t_fuga)
		vfx.definir_avisos_explosao(_avisos_da_fuga())
		_aplicar_colapsos()
		_explosoes_da_fuga()
		if fuga.atingido(pl.position, _t_fuga):
			reiniciar_no_checkpoint()
	_falas()
	_efeitos(delta)
	_msg_porta = maxf(0.0, _msg_porta - delta)
	estacoes.atualizar(delta, pl.position)
	_checar_saida()


## O estado das tarefas começa vazio com o Subsolo; as estações vêm da área do labirinto quando o estagiário entra nela.
func _novas_tarefas() -> void:
	tarefas = Tarefas.new()
	requisitos.clear()
	_sobrecarga_pendente = false


## Liga as estações da área (se ela tem `estacoes`): sorteia os tipos uma única vez por Subsolo e mostra as estações só nessa área.
func _ligar_estacoes(a: Dictionary) -> void:
	if tarefas != null and tarefas.total() == 0 and a.has("estacoes"):
		tarefas.configurar(a, int(Mapa.semente))
	if tarefas != null and a.has("estacoes") and tarefas.total() > 0:
		estacoes.configurar(tarefas, Color(String(a.get("visual", {}).get("acento", "38cbd0"))))
	else:
		estacoes.limpar()


## As estações que ainda faltam ({x, y, sala}), para a seta-guia.
func estacoes_pendentes() -> Array:
	return tarefas.pendentes() if tarefas != null and area_id == "corredor_racks" else []


func tarefa_aberta() -> bool:
	return painel != null and painel.ativa


## Abre a tarefa da estação `e`. Se o script do tipo ainda não existe, a estação conta como feita (aviso na tela) para o jogo não travar.
func abrir_estacao(e: Dictionary) -> bool:
	if e.is_empty() or tarefa_aberta() or bool(e["feita"]):
		return false
	var id := String(e["id"])
	var rotulo := "TAREFA %d/%d" % [tarefas.feitas() + 1, tarefas.total()]
	var sem := int(Mapa.semente) + int(id.substr(1)) * 977 + 1
	if painel.abrir(id, String(e["tipo"]), sem, rotulo):
		_pausar_glitch(true)
		return true
	game._show_toast("%s: ainda não disponível, contei como feita." % Tarefas.nome(String(e["tipo"])), 3.0)
	concluir_tarefa(id)
	return true


## Marca a tarefa como feita (o painel avisa na vitória). A última libera a saída e, quando o painel fecha, dispara a sobrecarga (uma vez só).
func concluir_tarefa(id: String) -> String:
	if tarefas == null:
		return "desconhecida"
	var r := tarefas.concluir(id)
	if r in ["ok", "completo"]:
		var e := tarefas.estacao(id)
		checkpoint = Vector2(float(e["x"]), float(e["y"]))  # morrer não devolve ao começo do labirinto
		referencias._tocar("res://assets/audio/dc_sfx/bonus.ogg", -8.0)
		estacoes.queue_redraw()
		if r == "ok":
			game._show_toast("Tarefa concluída: %d de %d" % [tarefas.feitas(), tarefas.total()], 2.4)
	if r == "completo":
		requisitos["tarefas_completas"] = true
		_sobrecarga_pendente = true
		if not tarefa_aberta():
			_disparar_sobrecarga()
	return r


func _ao_tarefa_concluida(id: String) -> void:
	concluir_tarefa(id)


func _ao_painel_fechado() -> void:
	_pausar_glitch(false)
	if _sobrecarga_pendente:
		_disparar_sobrecarga()


func _disparar_sobrecarga() -> void:
	_sobrecarga_pendente = false
	fuga_iniciada.emit()


## Com a tarefa na tela o diretor dos glitches espera (o glitch volta quando o painel fecha).
func _pausar_glitch(on: bool) -> void:
	var g = sacrificio.glitch if sacrificio != null else null
	if g == null or g.get("director") == null:
		return
	if on and not g.director.paused:
		g.director.paused = true
		_glitch_pausado = true
	elif not on and _glitch_pausado:
		g.director.paused = false
		_glitch_pausado = false


## [E]: abre a estação de tarefa mais perto do estagiário (ou outra interação das referências). Devolve true se consumiu o [E].
func interagir() -> bool:
	if referencias.interagir(game.player.position):
		return true
	if tarefas == null or area_id != "corredor_racks" or tarefa_aberta():
		return false
	var e := tarefas.perto(game.player.position)
	if e.is_empty():
		return false
	return abrir_estacao(e)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E and interagir():
		get_viewport().set_input_as_handled()


func _derrubar(i: int) -> void:
	var pp: Dictionary = _area["plataformas"][i]
	vfx.fumaca(Vector2(float(pp["x"]), float(pp["top_y"])))
	vfx.faisca(Vector2(float(pp["x"]), float(pp["top_y"])), 2.0)
	polimento.falha_maquina(Vector2(float(pp["x"]), float(pp["top_y"])))
	tocar_som("desabamento", -8.0)
	_colapsadas[i] = true
	game.active_platforms.erase(_plataformas[i])
	_cena.queue_redraw()


## Plataformas que caem por tempo da área (`colapsa_em`) ou depois de pisadas (`colapsa_ao_pisar`).
func _colapsos(delta: float) -> void:
	var lista: Array = _area["plataformas"]
	var pl = game.player
	for i in lista.size():
		if _colapsadas.has(i):
			continue
		var p: Dictionary = lista[i]
		if p.has("colapsa_em") and _t_area >= float(p["colapsa_em"]):
			_derrubar(i)
		elif p.has("colapsa_ao_pisar"):
			if pl.on_ground and absf(pl.position.x - float(p["x"])) <= float(p["half_w"]) and absf(pl.position.y - float(p["top_y"])) <= 3.0:
				_pisadas[i] = float(_pisadas.get(i, 0.0)) + delta
			if float(_pisadas.get(i, 0.0)) >= float(p["colapsa_ao_pisar"]):
				_derrubar(i)


## As plataformas da fuga caem (ou voltam, se o fogo recuou) conforme o relógio da fuga.
func _aplicar_colapsos() -> void:
	if fuga == null:
		return
	var devidas := {}
	for c in fuga.colapsos():
		if float(c["t"]) <= _t_fuga:
			devidas[int(c["plataforma"])] = true
	for i in _plataformas.size():
		if devidas.has(i) and not _colapsadas.has(i):
			_derrubar(i)
		elif not devidas.has(i) and _colapsadas.has(i):
			_colapsadas.erase(i)
			game.active_platforms.append(_plataformas[i])
			_cena.queue_redraw()


func _explosoes_da_fuga() -> void:
	for k in fuga.explosoes().size():
		var e: Dictionary = fuga.explosoes()[k]
		if _t_fuga >= float(e["t"]) and not _explosoes_vistas.has(k):
			_explosoes_vistas[k] = true
			var pos := Vector2(float(e["x"]), float(e["y"]))
			var importante := k % 3 == 0
			vfx.explosao(pos, 1.55 if importante else 0.9, importante)
			polimento.explosao(pos, importante)
			polimento.solicitar_tremor(pos, game.player.position, importante)


func _avisos_da_fuga() -> Array:
	var avisos := []
	if fuga == null:
		return avisos
	for e in fuga.explosoes():
		var tempo := float(e["t"]) - _t_fuga
		if tempo > 0.0 and tempo < Fuga.AVISO_EXPLOSAO:
			avisos.append({
				"pos": Vector2(float(e["x"]), float(e["y"])),
				"raio": float(e["raio"]),
				"alpha": 0.18 + 0.25 * (1.0 - tempo),
			})
	return avisos


func _ao_fuga_iniciada() -> void:
	if sacrificio.phase == "subsolo":
		tocar_cena("explosao")
	sacrificio.shake = 0.9
	sacrificio.flash = 0.5
	sacrificio.flash_color = Color(1.0, 0.3, 0.1)
	sacrificio._say("Mestre Forja", "Sobrecarga! Corre pra porta, o Subsolo vai pegar fogo!", 4.0)


func _efeitos(delta: float) -> void:
	vfx.reduzido = sacrificio.glitch != null and bool(sacrificio.glitch.get("reduced"))
	ambiencia.reduzido = vfx.reduzido
	polimento.reduzido = vfx.reduzido
	var perigo := 0.0
	var fogo_visual := -1.0
	if fuga != null:
		fogo_visual = fuga.fogo_x(_t_fuga)
		perigo = clampf(1.0 - (game.player.position.x - fogo_visual) / 850.0, 0.0, 1.0)
	polimento.atualizar(game.player.position, _t_area, fogo_visual)
	ambiencia.atualizar(delta, perigo)
	_t_faisca -= delta
	if _t_faisca <= 0.0:
		var faixa: Array = Limpo.v("faiscas", "intervalo", [0.5, 1.4])
		_t_faisca = randf_range(float(faixa[0]), float(faixa[1]))
		var gy := float(_area["ground_y"])
		var perto := []
		for pr in _area.get("props", []):
			if String(pr["o"]) == "server_rack" and absf(float(pr["x"]) - game.player.position.x) < 700.0:
				perto.append(pr)
		if not perto.is_empty():
			var pr: Dictionary = perto[randi() % perto.size()]
			var base := float(pr.get("y", gy))
			var ponto := Vector2(float(pr["x"]), base - 90.0 * float(pr.get("s", 1.0)))
			vfx.curto(ponto)
			polimento.curto(ponto)
			if randf() < float(Limpo.v("faiscas", "falha_maquina", 0.28)):
				polimento.falha_maquina(ponto)


func _falas() -> void:
	if area_id == "corredor_racks" and not _forja_avisou and game.player.position.x > 700.0:
		_forja_avisou = true
		sacrificio._say("Mestre Forja", "Estagiário! Os racks estão em curto. Vai pelas passarelas e não toca nos cabos!", 4.0)


func _checar_saida() -> void:
	var s: Dictionary = _area.get("saida", {})
	if s.is_empty():
		return
	var req := String(s.get("requer", ""))
	var p: Vector2 = game.player.position
	if req != "" and not bool(requisitos.get(req, false)):
		_porta_trancada(s, p)
		return
	var passou := false
	match String(s.get("tipo", "")):
		"porta":
			passou = p.x >= float(s["x"]) and p.y >= float(s.get("y_min", -1.0e9))  # y_min: só vale na sala de baixo, onde a porta fica
		"queda":
			passou = p.y >= float(s["y"])
		"ponte":
			passou = p.y <= float(s["y"])
	if passou:
		entrar(String(s["para"]))


## Porta trancada: o estagiário não passa e a tela diz quantas tarefas faltam (no máximo a cada 3 s).
func _porta_trancada(s: Dictionary, p: Vector2) -> void:
	if String(s.get("tipo", "")) != "porta" or p.x < float(s["x"]) or p.y < float(s.get("y_min", -1.0e9)):
		return
	game.player.position.x = float(s["x"]) - 2.0
	game.player.velocity.x = 0.0
	if _msg_porta <= 0.0 and tarefas != null and tarefas.total() > 0:
		_msg_porta = 3.0
		game._show_toast("A porta está trancada: faltam %d tarefas." % (tarefas.total() - tarefas.feitas()), 2.6)


func _prop(nome: String, x: float, base_y: float, escala: float, cor: Color) -> void:
	var e := DcAssets.entry("office", nome)
	var t := DcAssets.tex("office", nome, false)
	if e.is_empty() or t == null:
		return
	var tam := Vector2(float(e["w"]), float(e["h"])) * DcAssets.S * escala
	var ret := Rect2(Vector2(x - tam.x * 0.5, base_y - tam.y), tam)
	if realidade != null and realidade.ativo and realidade.desenhar(_cena, t, ret, cor, false, "props"):
		return
	_cena.draw_texture_rect(t, ret, false, cor)


func _asset_rect(id: String, ret: Rect2, cor := Color.WHITE, repetir := false) -> void:
	var tex := arte.texture(id)
	if tex != null and ret.size.x > 0.0 and ret.size.y > 0.0:
		if not repetir and realidade != null and realidade.ativo and realidade.desenhar(_cena, tex, ret, cor, false, "wall" if ret.size.x >= 400.0 else "props"):
			return
		_cena.draw_texture_rect(tex, ret, repetir, cor)


func _asset_no_chao(id: String, x: float, base_y: float, escala := 2.0, cor := Color.WHITE) -> void:
	var e := arte.entry(id)
	if e.is_empty():
		return
	var tam := Vector2(float(e["w"]), float(e["h"])) * escala
	_asset_rect(id, Rect2(Vector2(x - tam.x * 0.5, base_y - tam.y), tam), cor)


func _desenhar_kit(w: float, h: float, gy: float, vertical: bool) -> void:
	var visual := arte.perfil(_area)
	var perfil := String(visual.get("perfil", "entrada_tecnica"))
	var acento := Color(String(visual.get("acento", "49b7bd")))
	var teto := 90.0 if not vertical else 0.0
	var parede_h := maxf(0.0, minf(gy, h) - teto)
	_asset_rect("wall_panel", Rect2(0.0, teto, w, parede_h), Color(0.72, 0.82, 0.9, float(Limpo.v("cenario", "painel_alfa", 0.52))), true)

	# Grandes janelas técnicas quebram a repetição dos painéis sem disputar com o caminho jogável.
	if not vertical and bool(Limpo.v("cenario", "janelas", true)):
		var janela_x := 220.0
		while janela_x < w - 160.0:
			_asset_rect("glass_panel", Rect2(janela_x, 150.0, 176.0, 128.0), Color(acento, 0.36), true)
			_cena.draw_rect(Rect2(janela_x - 5.0, 145.0, 186.0, 138.0), Color(acento, 0.34), false, 5.0)
			janela_x += 720.0 if perfil != "corredor_servidores" else 960.0

	# Estrutura pesada: vigas no teto e sob as passarelas, sempre atrás do jogador.
	var viga_x := 0.0
	while viga_x < w:
		_asset_rect("support_beam", Rect2(viga_x, 76.0, 192.0, 64.0), Color(0.72, 0.82, 0.92, 0.72))
		viga_x += float(Limpo.v("cenario", "vigas_teto_passo", 384.0))
	for p in _area.get("plataformas", []):
		if not bool(Limpo.v("cenario", "vigas_sob_plataforma", true)):
			break
		var px := float(p["x"])
		var py := float(p["top_y"]) + 14.0
		_asset_rect("support_beam", Rect2(px - 72.0, py, 144.0, 48.0), Color(0.72, 0.84, 0.92, 0.86))

	# Silhuetas específicas de cada setor.
	if perfil in ["poco_carga", "resfriamento", "setor_queimado"]:
		var tubo_x := 180.0
		while tubo_x < w:
			_asset_no_chao("pipe_cluster", tubo_x, minf(gy, h - 70.0), 2.0, Color(0.72, 0.8, 0.88, 0.66))
			tubo_x += 520.0
	if perfil in ["entrada_tecnica", "hub_operacoes", "resfriamento"] and bool(Limpo.v("cenario", "ventiladores", true)):
		var vent_x := 420.0
		while vent_x < w:
			_asset_no_chao("vent_unit", vent_x, 210.0, 2.0, Color(0.76, 0.88, 0.94, 0.72))
			vent_x += 760.0
	if perfil == "setor_queimado":
		_cena.draw_rect(Rect2(0.0, teto, w, parede_h), Color(0.24, 0.07, 0.035, 0.23))
	if perfil == "resfriamento":
		_cena.draw_rect(Rect2(0.0, teto, w, parede_h), Color(0.05, 0.22, 0.28, 0.16))


## As salas do labirinto: um fundo mais claro em cada uma, com grade de painéis, e as paredes por cima com uma borda de acento.
func _desenhar_labirinto() -> void:
	var g: Dictionary = _area["grade"]
	var acento := Color(String(_area.get("visual", {}).get("acento", "38cbd0")))
	for r in int(g["fileiras"]):
		var fy := Gerador.y_chao(r)
		for c in int(g["colunas"]):
			var x0 := float(c) * float(g["largura"])
			var sala := Rect2(x0 + 20.0, fy - float(g["interior"]), float(g["largura"]) - 40.0, float(g["interior"]))
			_cena.draw_rect(sala, Color(0.05, 0.09, 0.11))
			for k in range(1, 10 if bool(Limpo.v("cenario", "grade_salas", true)) else 1):
				_cena.draw_line(Vector2(sala.position.x + sala.size.x * float(k) / 10.0, sala.position.y), Vector2(sala.position.x + sala.size.x * float(k) / 10.0, fy), Color(acento, 0.05), 2.0)
			_cena.draw_rect(Rect2(sala.position.x, fy - 14.0, sala.size.x, 14.0), Color(0.02, 0.04, 0.05, 0.8))
	for s in _area["solidos"]:
		var rr := Rect2(float(s["x"]), float(s["y"]), float(s["w"]), float(s["h"]))
		_cena.draw_rect(rr, Color("0f1a1e"))
		_cena.draw_rect(rr, Color(acento, float(Limpo.v("cenario", "parede_borda_alfa", 0.55))), false, 2.0)
		_cena.draw_rect(Rect2(rr.position.x + 14.0, rr.position.y, 6.0, rr.size.y), Color(acento, 0.12))


func _desenhar() -> void:
	if _area.is_empty():
		return
	_cena.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var w := float(_area["largura"])
	var h := float(_area["altura"])
	var gy := float(_area["ground_y"])
	var vertical := h > 720.0
	_cena.draw_rect(Rect2(0, 0, w, h + 100.0), Color("0b1417"))
	_desenhar_kit(w, h, gy, vertical)
	if _area.has("solidos"):
		_desenhar_labirinto()
	# pilares de concreto por cima do kit industrial
	for px in _area.get("pilares", []):
		_cena.draw_rect(Rect2(float(px) - 26.0, 0, 52.0, h), Color("1a2a2f"))
		_cena.draw_rect(Rect2(float(px) - 26.0, 0, 6.0, h), Color(0.16, 0.62, 0.66, 0.25))
	if vertical:
		for c in _area.get("cabos", []):
			var cx := float(c[0])
			_cena.draw_line(Vector2(cx, float(c[1])), Vector2(cx, float(c[2])), Color("05090b"), 7.0)
			_cena.draw_line(Vector2(cx - 2.0, float(c[1])), Vector2(cx - 2.0, float(c[2])), Color(0.16, 0.62, 0.66, 0.3), 1.0)
		_cena.draw_rect(Rect2(0, 0, 40, h), Color("070d10"))
		_cena.draw_rect(Rect2(w - 40.0, 0, 40, h), Color("070d10"))
	else:
		_cena.draw_rect(Rect2(0, 0, w, 90), Color("070d10"))
		for l in _area.get("lamps", []):
			_prop("lamp_linear", float(l[0]), float(l[1]) + 9.0 * DcAssets.S, 1.0, Color(1.1, 1.1, 1.15))
	var ambiente := Color(0.62, 0.74, 0.78)
	for pr in _area.get("props", []):
		if String(pr["o"]) == "server_rack":
			_asset_no_chao("server_rack", float(pr["x"]), float(pr.get("y", gy)), 2.0 * float(pr.get("s", 1.0)), ambiente)
		else:
			_prop(String(pr["o"]), float(pr["x"]), float(pr.get("y", gy)), float(pr.get("s", 1.0)), ambiente)
	if bool(_area.get("abismo", false)):
		_cena.draw_rect(Rect2(0, h - 160.0, w, 260.0), Color(0.5, 0.12, 0.05, 0.55))
	else:
		_cena.draw_rect(Rect2(0, gy, w, maxf(80.0, h - gy + 100.0)), Color("0b111d"))
		_asset_rect("floor_tile", Rect2(0.0, gy, w, maxf(80.0, h - gy + 100.0)), Color(0.8, 0.9, 0.96, 0.84), true)
		_cena.draw_rect(Rect2(0, gy - 2.0, w, 3.0), Color(0.16, 0.62, 0.66, 0.8))
	var lista: Array = _area["plataformas"]
	for i in lista.size():
		if _colapsadas.has(i):
			continue
		var p: Dictionary = lista[i]
		var r := Rect2(float(p["x"]) - float(p["half_w"]), float(p["top_y"]), float(p["half_w"]) * 2.0, 14.0)
		_cena.draw_rect(r, Color("172534"))
		_asset_rect("platform_edge", r, Color(0.78, 0.9, 0.96, 0.94), true)
		_cena.draw_rect(Rect2(r.position, Vector2(r.size.x, float(Limpo.v("cenario", "plataforma_topo", 3.0)))), Color(0.16, 0.62, 0.66, 0.9))
		if p.has("colapsa_em"):
			_cena.draw_rect(Rect2(r.position + Vector2(0, 3), Vector2(r.size.x, 4.0)), Color(0.95, 0.28, 0.12, 0.8))
	var s: Dictionary = _area.get("saida", {})
	if String(s.get("tipo", "")) == "porta":
		var aberta: bool = String(s.get("requer", "")) == "" or bool(requisitos.get(String(s.get("requer", "")), false))
		_cena.draw_rect(Rect2(float(s["x"]) - 30.0, gy - 130.0, 60.0, 130.0), Color(0.35, 1.0, 0.55, 0.35) if aberta else Color(0.95, 0.28, 0.12, 0.35))
