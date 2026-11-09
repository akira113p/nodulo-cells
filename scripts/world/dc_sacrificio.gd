extends Node2D
## O final "alguém tem que ficar", na parte 2D.
##
## Depois do desafio do Colecionador o banco de dados central da Nódulo começa a se corromper:
## alarme no prédio, o Colecionador explica que alguém precisa entrar no Núcleo e segurar as
## conexões por dentro — e quem entra não sai. O estagiário se oferece. O Subsolo (Data Center)
## abre no elevador; ele chega no meio de um apagão, atravessa o corredor de servidores em pane
## (quedas de energia, faíscas), passa pelo Mestre Forja e, depois da porta de aço, entra na
## antessala do Núcleo. A antessala é o próprio cenário da cena 3D (efetivado_set_antessala.gd)
## renderizado ao vivo atrás dos sprites, pequeno e em pixels grandes como a arte do jogo, com a
## câmera 3D seguindo a câmera 2D: é o mesmo lugar nos dois mundos. Na frente da porta ele se
## despede do Buddy; o Núcleo chama (os gomos do anel acendem, raios dourados, os dados do prédio
## inteiro correndo para a porta, a sala treme) e o estagiário falha entre as duas dimensões; o
## quadro 2D trinca e explode em cacos 3D e a câmera voa para dentro da mesma sala, agora em 3D
## (efetivado_cutscene.gd). Quando o 3D termina, o epílogo volta a esta antessala, verde e calma.

## pede a cena 3D: o último quadro 2D (que vira os cacos) e o ponto da tela onde a trinca nasce
signal request_3d(frame: Image, break_uv: Vector2)

const Arquivos := preload("res://scripts/sistema/arquivos.gd")
const Barramentos := preload("res://scripts/sistema/barramentos.gd")
const Celulas := preload("res://scripts/andares/celulas_logica.gd")
const DcAssetsRef := preload("res://scripts/world/dc_assets.gd")
const GlitchManagerScript := preload("res://scripts/glitch/glitch_manager.gd")
const SubsoloScript := preload("res://scripts/subsolo/subsolo.gd")
const Limpo := preload("res://scripts/subsolo/subsolo_limpo.gd")
const HomenagemScript := preload("res://scripts/subsolo/subsolo_homenagem.gd")
const ElencoScript := preload("res://scripts/subsolo/subsolo_elenco.gd")
const AUDIO := "res://assets/audio/sacrificio/"
## quem fala -> [família de voz do Dead Cells, quantidade, tom]
const VOICE := {
	"Colecionador": ["collector", 8, 1.0], "Estagiário": ["boy", 8, 1.14], "Buddy": ["boy", 8, 0.9],
	"Mestre Forja": ["forge", 8, 1.0], "Guilhermina": ["daughter_voice", 12, 1.0],
}
const FORJA_X := 880.0
## a antessala começa na porta de aço que fecha o corredor dos servidores
const ANTE_X0 := 1720.0
## o meio da porta do Núcleo (x = 0 da antessala 3D) e a escala entre os dois mundos
const DOOR_X := 2480.0
const PX_PER_M := 76.0
## a câmera 3D do fundo fica longe e de lente fechada: quase sem perspectiva, como o 2D
const BACKDROP_DIST := 25.0
const BUDDY_X := DOOR_X - 150.0
const BEACONS := [360.0, 900.0, 1440.0]
## o Núcleo chama (segundos da despedida): carga, falhas de dimensão e a quebra
const CALL_T := 17.6
const BREAK_T := 19.9
const FLICKERS := [[18.25, 0.07], [18.7, 0.06], [19.05, 0.09], [19.36, 0.12], [19.62, 0.1]]
const GOLD := Color("#ffd84d")
const RUST := Color(0.95, 0.28, 0.12)
const PETROL := Color(0.16, 0.62, 0.66)
const GREEN := Color(0.35, 1.0, 0.55)

var game: Node
## o elenco dos jogos extraídos que presta a homenagem (corredor de honra, despedida, epílogo)
var homenagem: Node2D
var phase := ""
var t := 0.0
var alarm := 0.0
var calm := 0.0
## o Núcleo chamando: os gomos acendem, raios e dados correndo para a porta (0..1,3)
var charge := 0.0
var letterbox := 0.0
var flash := 0.0
var flash_color := Color(1.0, 0.93, 0.72)
var fade := 0.0
var end_card := 0.0
var door_glow := 0.0
var shake := 0.0
var camera_blend := 0.0
var camera_focus := Vector2(640, 360)
var camera_zoom := 1.0
var camera_roll := 0.0
## inclinação extra da câmera pedida pelas cenas do Subsolo (somada ao tremor)
var roll_extra := 0.0
var shake_offset := Vector2.ZERO
var speaker := ""
var line := ""
var line_alpha := 0.0
var terminal: Array[String] = []
## queda de energia: a tela escurece (apagão na chegada, piscadas no corredor)
var blackout := 0.0

var _beats: Array = []
var _beat_i := 0
var _line_until := 0.0
var _voices: Array = []
var _cam_goal := Vector3(640, 360, 1.0)
var _cam_rate := 1.6
var _blend_goal := 0.0
var _letter_goal := 0.0
var _fade_goal := 0.0
var _charge_goal := 0.0
var _forja_spoken := false
var _auto_target := -1.0
var _shards: Array = []
var _streams_in: Array = []
var _spark_timer := 0.0
var _dip := 0.0
var _dip_timer := 2.5
var _cuspe := 0.0
var _music: AudioStreamPlayer
var _alarm_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _accent_player: AudioStreamPlayer
var _accent_cue := ""
var _music_db_goal := -80.0
var _alarm_db_goal := -80.0
var _back: Node2D
var _floor: Node2D
var _glow: Node2D
var _screen_layer: CanvasLayer
var _screen: Node2D
var _streams := {}
var _prewarm_frames := -1
var _flicker := false
## retângulo do mundo 2D que o fundo 3D cobre neste quadro
var _bd_rect := Rect2()
var _bd_on := false
var _bd_frame := 0
var _flicker_prev := false
## os glitches da cena (scripts/glitch): a realidade se corrompendo junto com o banco
var glitch: Node
## as áreas 1–6 do Subsolo (antes do corredor final) e a altura do mundo que a câmera de cinema respeita
var subsolo: Node
## a área do Subsolo onde o estagiário estava quando saiu do Banco de Dados (volta para ela)
var _retomar_area := ""
var world_h := 720.0


func _ready() -> void:
	Barramentos.garantir()
	_back = _layer("NucleoFundo", -25, false, _draw_back)
	_back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_floor = _layer("NucleoChao", -11, false, _draw_floor)
	_glow = _layer("NucleoBrilho", -17, true, _draw_glow)
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.volume_db = -6.0
	add_child(_sfx_player)
	_accent_player = AudioStreamPlayer.new()
	_accent_player.name = "AcentoCinematografico"
	_accent_player.bus = Barramentos.EFEITOS
	add_child(_accent_player)
	_screen_layer = CanvasLayer.new()
	_screen_layer.layer = 55
	add_child(_screen_layer)
	_screen = Node2D.new()
	_screen.draw.connect(_draw_screen)
	_screen_layer.add_child(_screen)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -80.0
	add_child(_music)
	_alarm_player = AudioStreamPlayer.new()
	_alarm_player.volume_db = -80.0
	add_child(_alarm_player)
	var path := String(AUDIO + "alarme.wav")
	if Arquivos.existe(path):
		var w := Arquivos.audio(path) as AudioStreamWAV
		if w != null:
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)
			_alarm_player.stream = w
	glitch = GlitchManagerScript.new()
	glitch.name = "Glitch"
	add_child(glitch)
	glitch.bind(game, self)
	subsolo = SubsoloScript.new()
	subsolo.name = "Subsolo"
	add_child(subsolo)
	subsolo.setup(game, self)
	# o elenco da homenagem fica atrás do estagiário (z -3), acima do cenário do Subsolo
	homenagem = HomenagemScript.new()
	homenagem.name = "Homenagem"
	homenagem.z_index = -3
	add_child(homenagem)
	homenagem.montar(ElencoScript.carregar())
	homenagem.gesto_iniciado.connect(func(_id): _sfx("rune_ping", -17.0))


func _glitch_on() -> bool:
	return glitch != null and glitch.on()


func _layer(layer_name: String, z: int, additive: bool, drawer: Callable) -> Node2D:
	var n := Node2D.new()
	n.name = layer_name
	n.z_index = z
	n.light_mask = 0
	if additive:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		n.material = m
	n.draw.connect(drawer.bind(n))
	add_child(n)
	return n


# ------------------------------------------------------------------ estado lido pelo jogo

func active() -> bool:
	return phase != ""


## Cenas com o controle travado (alarme, despedida, corte, epílogo e cartela final).
func locks_player() -> bool:
	return phase in ["alarme", "despedida", "corte", "epilogo", "fim"] or (_glitch_on() and glitch.locks_player()) \
		or (subsolo != null and subsolo.trava_jogador())


func is_cinematic() -> bool:
	return phase in ["alarme", "despedida", "corte", "epilogo", "fim"]


## O estagiário some no epílogo (está lá dentro) e nas falhas de dimensão (vira o 3D).
func hides_player() -> bool:
	return phase in ["epilogo", "fim"] or _flicker


## O corredor final (e a antessala 3D) só aparece fora das áreas 1–6 do Subsolo.
func _no_corredor() -> bool:
	return in_datacenter() and not (subsolo != null and subsolo.ativo())


func in_datacenter() -> bool:
	return game != null and game.dc_world != null and String(game.dc_world.room_id) == "datacenter"


func objective() -> String:
	match phase:
		"descer":
			return "O banco de dados está caindo! Pegue o elevador para o Subsolo" if not in_datacenter() else ""
		"subsolo":
			return subsolo.objetivo() if subsolo != null else ""
		"corredor":
			return "Chegue ao Núcleo, no fim do Data Center"
	return ""


func points_to_elevator() -> bool:
	return phase == "descer" and not in_datacenter()


# ------------------------------------------------------------------ começo de cada parte

## Depois do desafio do Colecionador (ou [L]): alarme e o pedido.
func start_alarm() -> void:
	game.completed_missions["aprovacao_diretor"] = true
	var idx := _room_index("gabinete")
	if game.current_room_idx != idx:
		game.load_room(idx, 860.0)
	game.player.position.x = clampf(game.player.position.x, 780.0, 900.0)
	game.player.facing = 1
	_begin("alarme")
	_alarm_db_goal = -14.0
	_play_music("subsolo_tensao", -16.0)
	shake = 0.9
	flash = 0.35
	flash_color = Color(1.0, 0.25, 0.15)
	_letter_goal = 1.0
	_blend_goal = 1.0
	_cam(Vector2((game.player.position.x + 980.0) * 0.5, 430.0), 1.32, 1.4)
	_sfx("electric", -4.0)
	_beats = [
		[0.3, func(): _gesture("what")],
		[1.0, func(): _say("Colecionador", "Esse alarme... é o Núcleo. O banco de dados central.", 3.2)],
		[4.4, func(): _say("Colecionador", "Está se corrompendo. Vinte anos da Nódulo — clientes, código, tudo — sumindo.", 4.0)],
		[8.6, func(): _say("Colecionador", "Alguém precisa entrar no Núcleo e segurar as conexões por dentro. Na mão.", 3.8)],
		[12.6, [func(): _say("Colecionador", "Só que quem entra lá... não sai mais.", 3.0), func(): _cam(Vector2(980.0, 440.0), 1.55, 0.8)]],
		[15.8, [func(): _gesture("me"), func(): _say("Estagiário", "Eu vou.", 2.0), func(): _cam(Vector2(game.player.position.x, 450.0), 1.7, 1.2)]],
		[18.2, [func(): _say("Colecionador", "...Então vá. O elevador vai te levar ao Subsolo.", 3.2), func(): _cam(Vector2((game.player.position.x + 980.0) * 0.5, 430.0), 1.3, 1.0)]],
		[21.6, _end_alarm],
	]


func _end_alarm() -> void:
	_begin("descer")
	_letter_goal = 0.0
	_blend_goal = 0.0
	_alarm_db_goal = -20.0
	_music_db_goal = -20.0
	game._show_toast("Subsolo liberado: Data Center. Desça pelo elevador.", 4.5)


## O jogo chama ao trocar de andar.
func on_room_loaded(room_id: String) -> void:
	if room_id != "datacenter" and subsolo != null:
		# saiu do Banco de Dados no meio do Subsolo: guarda a área e volta a "descer", para o elevador levar de volta
		if phase in ["subsolo", "corredor"] and subsolo.area_id != "":
			_retomar_area = subsolo.area_id
			_begin("descer")
		subsolo.parar()
		homenagem.modo("")
	if room_id == "datacenter" and phase == "descer":
		_begin("subsolo")
		_alarm_db_goal = -15.0
		_music_db_goal = -13.0
		# chegada: apagão. No escuro o 3D da antessala é montado (o tranco fica escondido) e
		# as luzes de emergência voltam piscando.
		blackout = 1.0
		_prewarm_frames = 3
		shake = 0.4
		_play_sfx("apagao", -4.0)
		_play_cinematic_accent("cinematic/downer_1", -7.0)
		subsolo.entrar(_retomar_area if _retomar_area != "" else "antecamara")
		_retomar_area = ""


## O Subsolo termina na área final (o corredor até o Núcleo): começa a fase do corredor.
func iniciar_corredor() -> void:
	_begin("corredor")
	homenagem.modo("corredor")
	_alarm_db_goal = -15.0
	_music_db_goal = -13.0
	_forja_spoken = false
	if game != null and game.get("loki_cutscene") != null and game.loki_cutscene.stage == null and _prewarm_frames < 0:
		_prewarm_frames = 1


## Barras de cinema: 0 = sem, 1 = cheias.
func letterbox_para(v: float) -> void:
	_letter_goal = v


## Câmera de cinema para um foco (o jogador continua no controle); `mistura` 0 = câmera normal, 1 = só a do cinema.
func camera_para(foco: Vector2, zoom := 1.0, taxa := 1.6, mistura := 1.0) -> void:
	_cam(foco, zoom, taxa)
	_blend_goal = mistura


## Atalho de teste: começa no corredor do subsolo, já em alarme.
func start_from_datacenter(spawn_x := 300.0) -> void:
	game.completed_missions["aprovacao_diretor"] = true
	_begin("descer")
	_play_music("subsolo_tensao", -13.0)
	game.load_room(_room_index("datacenter"), spawn_x)
	if phase == "descer":
		on_room_loaded("datacenter")
	subsolo.entrar("final", spawn_x)
	alarm = 1.0


func _start_farewell() -> void:
	_begin("despedida")
	_letter_goal = 1.0
	_blend_goal = 1.0
	_alarm_db_goal = -26.0
	_music_db_goal = -40.0
	# ele passa pelo Buddy e para na frente da porta do Núcleo
	_auto_target = DOOR_X
	_cam(Vector2((BUDDY_X + DOOR_X) * 0.5 - 300.0, 440.0), 0.95, 1.3)
	# o elenco aparece do lado de fora da porta, voltado para ele, e responde ao "Obrigado" do Buddy
	homenagem.celulas = Celulas.cores_acesas(Celulas.lista(), game.completed_missions)  # as células dos andares giram em volta dele
	homenagem.modo("despedida")
	_beats = [
		[1.4, [func(): _face(-1), func(): _say("Buddy", "Você não precisa fazer isso. A gente liga pro suporte, chama alguém de fora...", 3.8)]],
		[4.6, func(): _play_music("despedida", -9.0, 0.0)],
		[5.2, [func(): _face(-1), func(): _gesture("no"), func(): _say("Estagiário", "Não dá tempo. Se o Núcleo apagar, a Nódulo perde tudo.", 3.8)]],
		[9.4, [func(): _say("Buddy", "Quem entra aí... não volta. Você sabe disso, né?", 3.4), func(): _cam(Vector2(BUDDY_X + 20.0, 452.0), 1.8, 1.0)]],
		[13.2, [func(): _gesture("yes"), func(): _say("Estagiário", "Sei.", 1.8), func(): _cam(Vector2(DOOR_X - 10.0, 456.0), 1.9, 1.2)]],
		[15.2, [func(): _say("Buddy", "...Obrigado. Por tudo. Pelos seis meses.", 3.0), func(): _cam(Vector2((BUDDY_X + DOOR_X) * 0.5 - 300.0, 440.0), 0.95, 1.0)]],
		[15.9, func(): homenagem.todos_gesto(0.14)],
		[16.9, func(): _cam(Vector2((BUDDY_X + DOOR_X) * 0.5, 452.0), 1.6, 1.4)],
		# o Núcleo chama: a carga sobe, a câmera aproxima devagar da porta e dele, a sala treme
		[CALL_T, [func(): _charge_goal = 1.3, func(): _play_sfx("nucleo_chamado", -2.0),
			func(): _play_cinematic_accent("cinematic/bass_drop_1", -6.0), func(): _face(-1),
			func(): _cam(Vector2(DOOR_X - 30.0, game.ground_y - 150.0), 2.15, 0.55), func(): _music_db_goal = -24.0]],
		# a quebra: duas explosões do catálogo na porta antes do corte (os flashes têm teto de 3 por segundo no SubsoloVfx)
		[BREAK_T - 0.75, func(): subsolo.vfx.explosao(Vector2(DOOR_X - 30.0, game.ground_y), 1.0)],
		[BREAK_T - 0.4, func(): subsolo.vfx.explosao(Vector2(DOOR_X + 10.0, game.ground_y), 1.5)],
		[BREAK_T, _cut_to_3d],
	]


## Quebra para o 3D: a câmera 3D do fundo é posta exatamente na vista da tela, o último quadro
## vira a placa de vidro que trinca a partir do peito dele, e o 3D assume.
func _cut_to_3d() -> void:
	var frame: Image = null
	var uv := Vector2(0.5, 0.5)
	if is_inside_tree() and DisplayServer.get_name() != "headless":
		_snap_backdrop_to_screen()
		frame = get_viewport().get_texture().get_image()
		var chest: Vector2 = game.player.position + Vector2(0.0, -78.0)
		uv = (get_viewport().get_canvas_transform() * chest) / get_viewport_rect().size
	_begin("corte")
	homenagem.modo("")
	_play_sfx("ruptura", 0.0)
	line_alpha = 0.0
	line = ""
	_music_db_goal = -80.0
	_alarm_db_goal = -80.0
	_music.stop()
	_alarm_player.stop()
	_stop_cinematic_accent()
	_flicker = false
	_set_backdrop(false)
	request_3d.emit(frame, uv)


## O jogo chama quando o 3D termina; devolve true se o epílogo assumiu.
func on_cutscene_finished() -> bool:
	if phase != "corte":
		return false
	game.completed_missions["nucleo_salvo"] = true
	_start_epilogue()
	return true


func _start_epilogue() -> void:
	if not in_datacenter():
		game.load_room(_room_index("datacenter"), DOOR_X)
	_begin("epilogo")
	alarm = 0.0
	calm = 1.0
	charge = 0.0
	_charge_goal = 0.0
	blackout = 0.0
	fade = 1.0
	_fade_goal = 0.0
	letterbox = 1.0
	_letter_goal = 1.0
	camera_blend = 1.0
	_blend_goal = 1.0
	terminal.clear()
	game.player.position.x = DOOR_X
	game.player.velocity = Vector2.ZERO
	homenagem.modo("epilogo")
	game.active_npcs = [
		_npc("colecionador_ep", "npc_collector", "O Colecionador", DOOR_X - 640.0),
		_npc("guilhermina_ep", "npc_librarian", "Guilhermina", DOOR_X - 480.0),
		_npc("forja_ep", "npc_blacksmith", "Mestre Forja", DOOR_X - 330.0),
		_npc("veterano_ep", "npc_intern", "Estagiário Veterano", DOOR_X - 180.0),
	]
	camera_focus = Vector2(DOOR_X - 270.0, 410.0)
	camera_zoom = 1.3
	_cam(Vector2(DOOR_X - 260.0, 410.0), 1.3, 0.4)
	_play_music("epilogo", -11.0, 0.0)
	_beats = [
		[1.2, [func(): _terminal("> banco_de_dados_central: ONLINE  •  100% íntegro  •  0 registros perdidos"), func(): _sfx("rune_ping", -6.0)]],
		[3.0, func(): _say("Mestre Forja", "Voltou. Tudo. Até os backups de 2006.", 3.2)],
		[6.6, func(): _say("Guilhermina", "Ele chegou aqui com crachá de visitante. Faz seis meses.", 3.4)],
		[10.4, func(): _say("Colecionador", "E agora é o funcionário mais importante da Nódulo. Efetivado. Para sempre.", 4.2)],
		[13.6, func(): homenagem.todos_gesto(0.16)],
		[15.0, [func(): _say("Buddy", "...A gente não vai te esquecer, estagiário.", 3.2), func(): _cam(Vector2(DOOR_X - 120.0, 400.0), 1.6, 0.6)]],
		[18.6, [func(): _terminal("> estagiario: online"), func(): _sfx("ping", -8.0)]],
		[19.8, [func(): _terminal("> estagiario: pode deixar. eu seguro daqui :)"), func(): _sfx("rune_ping", -4.0), func(): door_glow = 1.0]],
		[24.0, [func(): _fade_goal = 1.0, func(): _music_db_goal = -30.0]],
		[25.6, _show_end_card],
	]


func _show_end_card() -> void:
	_begin("fim")
	fade = 1.0
	_fade_goal = 1.0
	end_card = 0.0
	_beats = [[11.0, _finish]]


func _finish() -> void:
	_stop_cinematic_accent()
	_begin("")
	homenagem.modo("")
	_fade_goal = 0.0
	_letter_goal = 0.0
	_blend_goal = 0.0
	end_card = 0.0
	terminal.clear()
	_music_db_goal = -80.0
	game.load_room(_room_index("datacenter"), DOOR_X - 300.0)
	game.player.facing = 1
	game.game_won = true
	game._show_toast("FIM — obrigado por jogar! [L] revê o final inteiro.", 6.0)


## Pula o trecho atual da cena ([Esc]).
func skip() -> void:
	match phase:
		"alarme":
			_end_alarm()
		"despedida":
			_cut_to_3d()
		"epilogo":
			_show_end_card()
		"fim":
			_finish()


func handle_input(event: InputEvent) -> bool:
	if not locks_player():
		return false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or (phase == "fim" and end_card > 0.6 and event.keycode in [KEY_E, KEY_ENTER, KEY_SPACE]):
			skip()
	return true


# ------------------------------------------------------------------ apoio

func _begin(p: String) -> void:
	phase = p
	if homenagem != null and not (p in ["corredor", "despedida", "epilogo", "fim"]):
		homenagem.modo("")
	t = 0.0
	_beats = []
	_beat_i = 0
	_auto_target = -1.0
	_voices.clear()
	_flicker = false
	if game != null and game.player != null:
		game.player.auto_move = 0.0


func _room_index(id: String) -> int:
	var salas: Array = game.config.get("salas", [])
	for i in range(salas.size()):
		if String(salas[i].get("id", "")) == id:
			return i
	return 0


func _npc(id: String, sprite: String, nome: String, x: float) -> Dictionary:
	return {"id": id, "sprite": sprite, "nome": nome, "x": x, "y": 520, "dialogos": ["..."]}


func _cam(focus: Vector2, zoom: float, rate: float) -> void:
	_cam_goal = Vector3(focus.x, focus.y, zoom)
	_cam_rate = rate


func _gesture(anim: String, hold := false) -> void:
	if game.player.has_method("play_context") and game.player.has_anim(anim):
		game.player.play_context(anim, "", hold)


func _face(dir: int) -> void:
	game.player.facing = dir


func _say(who: String, text: String, dur: float) -> void:
	speaker = who
	line = text
	_line_until = t + dur
	var v: Array = VOICE.get(who, [])
	if not v.is_empty():
		var blips := clampi(int(text.length() / 14.0), 1, 5)
		for i in blips:
			_voices.append([t + i * 0.22, v[0], v[1], v[2]])


func _terminal(text: String) -> void:
	terminal.append(text)
	if terminal.size() > 4:
		terminal.pop_front()


func _play_sfx(name: String, db := 0.0) -> void:
	if not _streams.has(name):
		var path := String(AUDIO + name + ".wav")
		_streams[name] = Arquivos.audio(path)
	if _streams[name] == null:
		return
	_sfx_player.stream = _streams[name]
	_sfx_player.volume_db = db
	_sfx_player.play()


func _sfx(name: String, vol := 0.0) -> void:
	if game.dc_sfx != null:
		game.dc_sfx.play(name, 0.05, vol)


## Camada própria: não interrompe apagao/nucleo_chamado, que usam _sfx_player.
func _play_cinematic_accent(name: String, db: float) -> bool:
	var stream := Arquivos.audio("res://assets/audio/dc_sfx/%s.ogg" % name)
	if stream == null or _accent_player == null:
		return false
	var reduced := game != null and game.get("sistema") != null and bool(game.sistema.opcoes.get("reduzir_efeitos", false))
	_accent_player.stop()
	_accent_player.stream = stream
	_accent_player.volume_db = db - (6.0 if reduced else 0.0)
	_accent_player.pitch_scale = 1.0
	_accent_cue = name
	_accent_player.play()
	return true


func _stop_cinematic_accent() -> void:
	if _accent_player != null:
		_accent_player.stop()
	_accent_cue = ""


func cinematic_accent_cue() -> String:
	return _accent_cue if _accent_player != null and _accent_player.playing else ""


func _play_music(name: String, db: float, from := 0.0) -> void:
	var path := String(AUDIO + name + ".ogg")
	if not Arquivos.existe(path):
		return
	var s := Arquivos.audio(path) as AudioStreamOggVorbis
	if s == null:
		return
	s.loop = name == "subsolo_tensao"
	_music.stream = s
	_music.volume_db = -30.0
	_music.play(from)
	_music_db_goal = db


# ------------------------------------------------------------------ a antessala 3D ao vivo

## Liga o fundo 3D quando a antessala aparece na tela (e desliga quando sai, para não pesar).
func _set_backdrop(on: bool) -> void:
	if on == _bd_on:
		return
	_bd_on = on
	var cs = game.get("loki_cutscene")
	if cs != null and not cs.is_active:
		cs.set_backdrop(on)


## Retângulo do mundo que a tela mostra (com folga para o tremor e o giro da câmera).
func _view_rect(margin := 1.06) -> Rect2:
	var vp := get_viewport_rect().size
	var zoom: float = game.camera.zoom.x
	var center: Vector2 = game.camera.get_screen_center_position()
	var size := vp / zoom * margin
	return Rect2(center - size * 0.5, size)


## Câmera 3D do fundo cobrindo o retângulo r do mundo 2D (alinhada à grade dos pixels do fundo,
## para o cenário não "tremer" quando a câmera anda devagar).
func _aim_backdrop(r: Rect2, snap: bool) -> Rect2:
	var cs = game.loki_cutscene
	if snap:
		var texel := r.size.x / 640.0
		r.position = (r.position / texel).floor() * texel
	var gy: float = game.ground_y
	var c := r.get_center()
	cs.backdrop_view(Vector3((c.x - DOOR_X) / PX_PER_M, (gy - c.y) / PX_PER_M, 0.0), BACKDROP_DIST, r.size.y / PX_PER_M)
	return r


## Na hora da quebra a câmera 3D vê exatamente a tela (o primeiro quadro 3D = o último 2D).
func _snap_backdrop_to_screen() -> void:
	if game.get("loki_cutscene") == null:
		return
	if not _bd_on:
		_set_backdrop(true)
	_aim_backdrop(_view_rect(1.0), false)


func _update_backdrop() -> void:
	var cs = game.get("loki_cutscene")
	if cs == null or cs.is_active or not _no_corredor() or cs.stage == null:
		_set_backdrop(false)
		return
	var r := _view_rect()
	var want := r.end.x > ANTE_X0
	var fresh := want and not _bd_on
	_set_backdrop(want)
	if not want:
		return
	# um quadro novo do 3D a cada três do jogo (e logo que a antessala aparece, e nas falhas de
	# dimensão, que são rápidas); entre eles o último fica parado no mesmo lugar do mundo
	_bd_frame += 1
	if not fresh and _bd_frame % 3 != 0 and not _flicker and not _flicker_prev:
		return
	_flicker_prev = _flicker
	_bd_rect = _aim_backdrop(r, true)
	cs.backdrop_mood(alarm * (1.0 - calm), charge, calm, t + (0.0 if phase != "epilogo" else 200.0))
	cs.backdrop_character(_flicker, (game.player.position.x - DOOR_X) / PX_PER_M, game.player.facing, t)
	cs.backdrop_render()


# ------------------------------------------------------------------ quadro a quadro

func _process(delta: float) -> void:
	if game == null:
		return
	var dt := delta
	if phase != "":
		t += dt
		while _beat_i < _beats.size() and t >= float(_beats[_beat_i][0]):
			var cb = _beats[_beat_i][1]
			_beat_i += 1
			if cb is Array:
				for f in cb:
					(f as Callable).call()
			else:
				(cb as Callable).call()
	# o Mestre Forja grita quando o estagiário passa por ele
	if phase == "corredor":
		var px: float = game.player.position.x
		if not _forja_spoken and px > FORJA_X - 150.0:
			_forja_spoken = true
			_say("Mestre Forja", "Os backups caíram junto! O Núcleo está corrompendo o banco inteiro!", 3.6)
			_beats.append([t + 3.9, func(): _say("Mestre Forja", "Vinte anos de Nódulo lá dentro... e daqui de fora eu não seguro.", 3.6)])
		if px > BUDDY_X - 175.0 and not game.dialogue_active and not (_glitch_on() and glitch.blocks_farewell()):
			_start_farewell()
	# fala some depois do tempo dela
	if line != "" and t > _line_until:
		line = ""
	line_alpha = move_toward(line_alpha, 1.0 if line != "" else 0.0, dt * 5.0)
	for i in range(_voices.size() - 1, -1, -1):
		var v: Array = _voices[i]
		if t >= float(v[0]):
			if game.dc_sfx != null and game.dc_sfx.has_method("voice_family"):
				game.dc_sfx.voice_family(String(v[1]), int(v[2]), float(v[3]))
			_voices.remove_at(i)
	# andar roteirizado até o alvo
	if _auto_target >= 0.0:
		var dx: float = _auto_target - game.player.position.x
		if absf(dx) < 6.0:
			game.player.auto_move = 0.0
			_auto_target = -1.0
		else:
			game.player.auto_move = signf(dx)
	# alarme: sobe nas fases de pane, some no epílogo
	var alarm_goal := 1.0 if phase in ["alarme", "descer", "subsolo", "corredor", "despedida"] else 0.0
	alarm = move_toward(alarm, alarm_goal, dt * 0.8)
	charge = move_toward(charge, _charge_goal, dt * (0.62 if _charge_goal > charge else 2.0))
	letterbox = move_toward(letterbox, _letter_goal, dt * 1.6)
	camera_blend = move_toward(camera_blend, _blend_goal, dt * 1.3)
	fade = move_toward(fade, _fade_goal, dt / 1.4)
	flash = move_toward(flash, 0.0, dt * 1.6)
	if phase == "fim":
		end_card = minf(1.0, end_card + dt / 1.2)
	door_glow = move_toward(door_glow, 0.0, dt * 0.5)
	# a falha de dimensão: por instantes o sprite some e o estagiário 3D aparece no lugar
	_flicker = false
	if phase == "despedida":
		for f in FLICKERS:
			if t >= float(f[0]) and t < float(f[0]) + float(f[1]):
				_flicker = true
	# câmera: aproxima suave do alvo
	var k := 1.0 - exp(-_cam_rate * dt)
	camera_focus = camera_focus.lerp(Vector2(_cam_goal.x, _cam_goal.y), k)
	camera_zoom = lerpf(camera_zoom, _cam_goal.z, k)
	shake = maxf(0.0, shake - dt * 0.7)
	var amp := shake * 6.0 + alarm * 0.6 * (1.0 if phase in ["alarme", "subsolo", "corredor"] else 0.0) * (float(Limpo.v("alarme", "tremor", 1.0)) if _alarme_limpo() else 1.0) + charge * 4.5 + _dip * 3.0
	shake_offset = Vector2(sin(t * 47.0) * amp, cos(t * 39.0) * amp * 0.6)
	camera_roll = sin(t * 13.0) * (shake + charge * 0.6) * 0.004 + roll_extra
	if _prewarm_frames >= 0:
		_prewarm_frames -= 1
		if _prewarm_frames < 0 and game.get("loki_cutscene") != null:
			game.loki_cutscene.prewarm()
	# energia: apagão na chegada e piscadas no corredor enquanto o banco cai
	# (passo limitado: o quadro longo da montagem do 3D não "pula" o apagão)
	blackout = maxf(0.0, blackout - minf(dt, 0.05) / 1.5)
	if phase in ["descer", "subsolo", "corredor"]:
		_dip_timer -= dt
		if _dip_timer <= 0.0:
			_dip_timer = randf_range(3.5, 7.0) if phase == "descer" else randf_range(2.6, 5.0)
			_dip = randf_range(0.22, 0.45)
			_play_sfx("queda_energia", -9.0 if phase == "corredor" else -14.0)
			if in_datacenter():
				_rack_burst()
	_dip = maxf(0.0, _dip - dt)
	# som: alarme e música andam até o volume pedido
	_ramp(_alarm_player, _alarm_db_goal, dt, 18.0)
	_ramp(_music, _music_db_goal, dt, 9.0)
	_update_particles(dt)
	# o Núcleo corrompido: arcos, rachaduras e pulso do catálogo de VFX crescem com a carga
	subsolo.vfx.definir_nucleo(_door_center())
	subsolo.vfx.nucleo(charge if phase == "despedida" else 0.0)
	# o Núcleo carregando cospe blocos e itens dos outros universos para fora da porta
	if phase == "despedida" and charge > 0.3:
		_cuspe -= dt
		if _cuspe <= 0.0:
			_cuspe = lerpf(0.9, 0.3, clampf(charge / 1.3, 0.0, 1.0))
			subsolo.chuva.cuspir(_door_center() + Vector2(-60.0, 40.0))
	if homenagem.modo_atual != "":
		homenagem.avancar(dt, game.player.position.x, game.ground_y)
	_update_backdrop()
	if in_datacenter():
		_back.queue_redraw()
		_floor.queue_redraw()
		_glow.queue_redraw()
	_screen.queue_redraw()


## Escurecimento da tela agora: o apagão da chegada e as piscadas de energia.
func power_dim() -> float:
	var d := blackout * (0.92 if blackout > 0.45 else 0.92 * blackout / 0.45)
	if blackout > 0.05 and blackout < 0.6:
		# as luzes de emergência voltam piscando
		d *= 0.6 + 0.4 * _flick(7.7, int(t * 23.0) % 3 != 0)
	if _dip > 0.0:
		d = maxf(d, 0.55 * _flick(15.5, int(t * 31.0) % 2 == 0) + 0.25)
	return clampf(d, 0.0, 0.95)


## Pisca das luzes: com os glitches ligados passa pelo SafetyGovernor (no máximo 3 por segundo).
func _flick(hz: float, original: bool) -> float:
	if _glitch_on():
		return float(glitch.safety.flicker_on(t, hz))
	return float(original)


func _ramp(p: AudioStreamPlayer, goal: float, dt: float, speed: float) -> void:
	if p.stream == null:
		return
	if goal > -79.0 and not p.playing:
		p.play()
	p.volume_db = move_toward(p.volume_db, goal, dt * speed)
	if goal <= -79.0 and p.volume_db <= -79.0 and p.playing:
		p.stop()


func _rack_xs() -> Array:
	var xs := []
	for d in game.dc_world.layout.get("decor", []):
		if String(d.get("o", "")) == "server_rack":
			xs.append(float(d["x"]))
	return xs


## Um rack estoura em faíscas (na piscada de energia).
func _rack_burst() -> void:
	var xs := _rack_xs()
	if xs.is_empty():
		return
	var px: float = game.player.position.x
	var best: float = xs[0]
	for x in xs:
		if absf(float(x) - px) < absf(best - px) or randf() < 0.25:
			best = float(x)
	var y: float = game.ground_y - randf_range(80.0, 160.0)
	subsolo.vfx.curto(Vector2(best + randf_range(-20.0, 20.0), y))
	subsolo.vfx.faisca(Vector2(best, y), 6.0)
	_sfx("electric", -8.0)


func _update_particles(dt: float) -> void:
	if not in_datacenter():
		_shards.clear()
		_streams_in.clear()
		return
	var gy: float = game.ground_y
	if alarm > 0.3:
		_spark_timer -= dt
		if _spark_timer <= 0.0:
			_spark_timer = randf_range(0.3, 0.8)
			var xs := _rack_xs()
			if not xs.is_empty():
				var x: float = xs[randi() % xs.size()] + randf_range(-30.0, 30.0)
				var y := gy - randf_range(70.0, 165.0)
				subsolo.vfx.faisca(Vector2(x, y), 3.0)
				if absf(game.player.position.x - x) < 520.0 and randf() < 0.35:
					_sfx("electric", -15.0)
	# dados do prédio inteiro escapando pelo corredor (e voltando para a porta no epílogo)
	if randf() < dt * (5.0 if (alarm > 0.3 or calm > 0.5) else 0.0):
		var back := calm > 0.5
		var start := Vector2(DOOR_X + randf_range(-80.0, 80.0), gy - randf_range(60.0, 330.0)) if not back else Vector2(DOOR_X - randf_range(420.0, 760.0), gy - randf_range(60.0, 330.0))
		_shards.append({"p": start, "v": Vector2(randf_range(-75.0, -25.0) if not back else randf_range(55.0, 110.0), randf_range(-12.0, 12.0)), "age": 0.0, "life": randf_range(3.5, 6.0), "s": randf_range(2.0, 4.0), "c": randi() % 3})
	for i in range(_shards.size() - 1, -1, -1):
		var s: Dictionary = _shards[i]
		s["age"] = float(s["age"]) + dt
		s["p"] = (s["p"] as Vector2) + (s["v"] as Vector2) * dt
		if float(s["age"]) > float(s["life"]):
			_shards.remove_at(i)
	# o Núcleo chamando: fios de luz dourada vindos de todo lado entram na porta
	if charge > 0.05:
		var spawn := 2 if randf() < dt * 60.0 * charge else 0
		for i in range(spawn):
			var ang := randf_range(-PI, 0.15)
			var dist := randf_range(420.0, 780.0)
			_streams_in.append({"a": ang, "d": dist, "v": randf_range(380.0, 720.0), "age": 0.0, "w": randf_range(1.0, 2.6)})
	for i in range(_streams_in.size() - 1, -1, -1):
		var s: Dictionary = _streams_in[i]
		s["age"] = float(s["age"]) + dt
		s["d"] = float(s["d"]) - float(s["v"]) * dt
		s["a"] = float(s["a"]) + dt * 0.9
		if float(s["d"]) < 40.0:
			_streams_in.remove_at(i)


# ------------------------------------------------------------------ desenho no mundo

func _door_center() -> Vector2:
	return Vector2(DOOR_X, game.ground_y - 2.3 * PX_PER_M)


func _draw_back(c: Node2D) -> void:
	if not _no_corredor():
		return
	var gy: float = game.ground_y
	var cs = game.get("loki_cutscene")
	if _bd_on and cs != null:
		# a antessala 3D ao vivo, só da porta de aço para dentro
		var r := _bd_rect
		var x0 := maxf(r.position.x, ANTE_X0)
		if x0 < r.end.x:
			var u0 := (x0 - r.position.x) / r.size.x
			var tex: Texture2D = cs.backdrop_texture()
			c.draw_texture_rect_region(tex, Rect2(x0, r.position.y, r.end.x - x0, r.size.y), Rect2(u0 * 640.0, 0.0, (1.0 - u0) * 640.0, 360.0))
	else:
		c.draw_rect(Rect2(ANTE_X0, 0.0, 1700.0, gy), Color(0.03, 0.07, 0.075))
	_draw_bulkhead(c, gy)


## A porta de aço aberta que separa o corredor dos servidores da antessala do Núcleo.
func _draw_bulkhead(c: Node2D, gy: float) -> void:
	var x := ANTE_X0
	var steel := Color(0.09, 0.12, 0.13)
	c.draw_rect(Rect2(x - 38.0, 0.0, 76.0, gy), steel)
	c.draw_rect(Rect2(x - 38.0, 0.0, 6.0, gy), steel.lightened(0.18))
	c.draw_rect(Rect2(x + 32.0, 0.0, 6.0, gy), steel.darkened(0.45))
	c.draw_rect(Rect2(x - 26.0, 0.0, 4.0, gy), steel.darkened(0.35))
	# zebrado da borda e rebites
	var y := 0.0
	while y < gy:
		var col := Color(0.82, 0.64, 0.12) if int(y / 16.0) % 2 == 0 else Color(0.07, 0.07, 0.07)
		c.draw_rect(Rect2(x + 14.0, y, 12.0, 16.0), col)
		y += 16.0
	for ry in range(24, int(gy), 48):
		c.draw_rect(Rect2(x - 18.0, ry, 4.0, 4.0), steel.lightened(0.3))
	# placa e luz de alerta acima da passagem
	c.draw_rect(Rect2(x - 32.0, 92.0, 64.0, 26.0), Color(0.04, 0.05, 0.05))
	var font := ThemeDB.fallback_font
	c.draw_string(font, Vector2(x - 26.0, 110.0), "NÚCLEO", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(GOLD, 0.9) if calm < 0.5 else Color(GREEN, 0.9))


## Chão de chapas de aço da antessala (por cima do piso do corredor), com a faixa zebrada.
func _draw_floor(c: Node2D) -> void:
	if not _no_corredor():
		return
	var gy: float = game.ground_y
	var x0 := ANTE_X0 + 38.0
	var w: float = game.room_width - x0 + 60.0
	c.draw_rect(Rect2(x0, gy - 4.0, w, 192.0), Color(0.055, 0.075, 0.078))
	c.draw_rect(Rect2(x0, gy - 4.0, w, 3.0), Color(0.22, 0.3, 0.31))
	var x := x0
	while x < x0 + w:
		c.draw_rect(Rect2(x, gy, 2.0, 148.0), Color(0.02, 0.03, 0.03))
		c.draw_rect(Rect2(x + 8.0, gy + 10.0, 3.0, 3.0), Color(0.2, 0.26, 0.27))
		x += 64.0
	c.draw_rect(Rect2(x0, gy + 148.0, w, 40.0), Color(0.02, 0.025, 0.03))
	# faixa zebrada na frente da porta do Núcleo
	var zx := DOOR_X - 230.0
	while zx < DOOR_X + 230.0:
		c.draw_rect(Rect2(zx, gy + 4.0, 8.0, 7.0), Color(0.8, 0.62, 0.12))
		zx += 16.0


func _draw_glow(c: Node2D) -> void:
	if not _no_corredor():
		return
	var gy: float = game.ground_y
	var dc := _door_center()
	var halo: Texture2D = DcAssetsRef.tex("fx", "glow_white")
	var pulse := 0.5 + 0.5 * sin(t * PI * 2.0)
	# o Núcleo chamando: raios dourados girando devagar atrás dele e o brilho da porta
	if charge > 0.01:
		var n := 14
		for i in range(n):
			var a := TAU * float(i) / n + t * 0.35
			var ray_len := (520.0 + 160.0 * sin(t * 3.0 + i)) * charge
			var wid := 0.07 + 0.03 * sin(t * 5.0 + i * 1.7)
			var p1 := dc + Vector2(cos(a - wid), sin(a - wid)) * ray_len
			var p2 := dc + Vector2(cos(a + wid), sin(a + wid)) * ray_len
			c.draw_polygon(PackedVector2Array([dc, p1, p2]), PackedColorArray([Color(GOLD, 0.13 * charge), Color(GOLD, 0.0), Color(GOLD, 0.0)]))
		if halo != null:
			var hs := 300.0 + 240.0 * charge + 40.0 * pulse
			c.draw_texture_rect(halo, Rect2(dc - Vector2(hs, hs), Vector2(hs, hs) * 2.0), false, Color(GOLD, 0.11 * charge))
			# ele começa a brilhar: a energia do Núcleo puxando
			var pc: Vector2 = game.player.position + Vector2(0.0, -70.0)
			c.draw_texture_rect(halo, Rect2(pc - Vector2(90, 120), Vector2(180, 240)), false, Color(GOLD, 0.26 * charge * (0.7 + 0.3 * pulse)))
		# os dados do prédio inteiro correndo para dentro da porta
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for s in _streams_in:
			var a: float = s["a"]
			var d: float = s["d"]
			var p := dc + Vector2(cos(a), sin(a) * 0.62) * d
			var q := dc + Vector2(cos(a - 0.12), sin(a - 0.12) * 0.62) * (d + 46.0)
			pts.append(p)
			pts.append(q)
			cols.append(Color(1.0, 0.86, 0.5, 0.75 * clampf(float(s["age"]) / 0.15, 0.0, 1.0)))
		if not pts.is_empty():
			c.draw_multiline_colors(pts, cols, 2.0)
	if halo != null and door_glow > 0.01:
		var col := GREEN if calm > 0.5 else GOLD
		c.draw_texture_rect(halo, Rect2(dc - Vector2(240, 240), Vector2(480, 480)), false, Color(col, 0.5 * door_glow))
	# giroflex do alarme no teto do corredor
	if alarm > 0.01:
		for bx in BEACONS:
			var bp := Vector2(bx, 82.0)
			var ph := sin(t * 4.2 + bx * 0.01)
			for side in [-1.0, 1.0]:
				var k := maxf(0.0, ph * side) * alarm
				if k < 0.02:
					continue
				var tip_a := bp + Vector2(side * 520.0, 330.0)
				var tip_b := bp + Vector2(side * 260.0, 480.0)
				c.draw_polygon(PackedVector2Array([bp, tip_a, tip_b]), PackedColorArray([Color(1.0, 0.15, 0.06, 0.3 * k), Color(1.0, 0.1, 0.05, 0.0), Color(1.0, 0.1, 0.05, 0.0)]))
			c.draw_circle(bp, 9.0, Color(1.0, 0.25, 0.12, 0.6 + 0.4 * absf(ph)))
		# o andar inteiro pisca vermelho (no corredor; a antessala tem a luz dela)
		var vis := Rect2(game.camera.get_screen_center_position() - Vector2(900, 500), Vector2(1800, 1000))
		vis.end.x = minf(vis.end.x, ANTE_X0)
		if vis.size.x > 0.0:
			c.draw_rect(vis, Color(0.9, 0.05, 0.02, 0.05 * alarm * (0.4 + 0.6 * pulse)))
	# fragmentos de dados escapando (pontos de luz que se apagam devagar)
	for sh in _shards:
		var life: float = sh["life"]
		var a: float = clampf(float(sh["age"]) / 0.6, 0.0, 1.0) * clampf((life - float(sh["age"])) / 1.0, 0.0, 1.0)
		var col: Color = [RUST, PETROL, Color(1, 0.9, 0.6)][int(sh["c"])] if calm < 0.5 else GREEN
		var sz: float = sh["s"]
		c.draw_rect(Rect2((sh["p"] as Vector2) - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(col, 0.55 * a))


## Nas áreas do Subsolo (menos antecâmara e fuga) o alarme vira só uma borda fraca, sem pulso nem tremor.
func _alarme_limpo() -> bool:
	if not Limpo.ativo or subsolo == null or not subsolo.ativo():
		return false
	return not (String(subsolo.area_id) in (Limpo.v("alarme", "areas_cheias", []) as Array))


# ------------------------------------------------------------------ desenho na tela

func _draw_screen() -> void:
	var c := _screen
	var vp := c.get_viewport_rect().size
	# vinheta vermelha do alarme (em qualquer andar)
	if alarm > 0.01 and phase != "corte":
		var pulse := 0.5 + 0.5 * sin(t * PI * 2.0)
		var a := alarm * (0.18 + 0.22 * pulse) * (1.0 - charge * 0.6)
		if _alarme_limpo():  # faxina: nas áreas do Subsolo a borda vermelha fica fixa e fraca (antecâmara e fuga mantêm o alarme inteiro)
			a = alarm * float(Limpo.v("alarme", "alfa", 0.1))
		var e := 150.0
		var red := Color(0.85, 0.04, 0.02, a)
		var clear := Color(0.85, 0.04, 0.02, 0.0)
		c.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(vp.x, 0), Vector2(vp.x - e, e), Vector2(e, e)]), PackedColorArray([red, red, clear, clear]))
		c.draw_polygon(PackedVector2Array([Vector2(0, vp.y), Vector2(e, vp.y - e), Vector2(vp.x - e, vp.y - e), Vector2(vp.x, vp.y)]), PackedColorArray([red, clear, clear, red]))
		c.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(e, e), Vector2(e, vp.y - e), Vector2(0, vp.y)]), PackedColorArray([red, clear, clear, red]))
		c.draw_polygon(PackedVector2Array([Vector2(vp.x, 0), Vector2(vp.x, vp.y), Vector2(vp.x - e, vp.y - e), Vector2(vp.x - e, e)]), PackedColorArray([red, red, clear, clear]))
	# queda de energia (apagão na chegada, piscadas no corredor)
	var dim := power_dim()
	if dim > 0.001:
		c.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.0, 0.0, 0.01, dim))
	# barras de cinema (as mesmas da cena 3D)
	if letterbox > 0.001:
		var h := 40.0 * letterbox
		c.draw_rect(Rect2(0, 0, vp.x, h), Color.BLACK)
		c.draw_rect(Rect2(0, vp.y - h, vp.x, h), Color.BLACK)
	# terminal do banco de dados (epílogo)
	if not terminal.is_empty() and phase in ["epilogo"]:
		var font := ThemeDB.fallback_font
		var y := 92.0
		c.draw_rect(Rect2(40, 70, 640, 26.0 * terminal.size() + 18.0), Color(0.0, 0.04, 0.02, 0.75))
		for ln in terminal:
			c.draw_string(font, Vector2(54, y), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GREEN)
			y += 26.0
	# legenda: mesma fonte, tamanho e posição das legendas da cena 3D
	if line_alpha > 0.01 and line != "":
		var font := ThemeDB.fallback_font
		var who: String = (glitch.speaker_text(speaker) if _glitch_on() else speaker).to_upper()
		var ww := font.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		c.draw_string(font, Vector2((vp.x - ww) * 0.5, vp.y - 106.0), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(GOLD, 0.9 * line_alpha))
		var shown: String = glitch.corrupt_text(line) if _glitch_on() else line
		var tw := font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var base := Vector2((vp.x - tw) * 0.5, vp.y - 80.0)
		c.draw_string(font, base + Vector2(1.5, 1.5), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0, 0, 0, 0.8 * line_alpha))
		c.draw_string(font, base, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.96, 0.96, 0.92, line_alpha))
	# o aviso de pular some quando o Núcleo chama (o quadro da quebra vira os cacos)
	if locks_player() and phase != "corte" and phase != "fim" and not (phase == "despedida" and t > CALL_T):
		var font := ThemeDB.fallback_font
		var hint := "[ESC] pular"
		var hw := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		c.draw_string(font, Vector2((vp.x - hw) * 0.5, vp.y - 8.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.3 * letterbox))
	if fade > 0.001:
		c.draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, fade))
	if flash > 0.001:
		c.draw_rect(Rect2(Vector2.ZERO, vp), Color(flash_color, flash))
	if phase == "fim":
		_draw_end_card(c, vp)


func _draw_end_card(c: Node2D, vp: Vector2) -> void:
	var font := ThemeDB.fallback_font
	var a := end_card
	var lines := [
		["FIM", 64, GOLD, 300.0],
		["O banco de dados da Nódulo está salvo.", 20, Color(0.92, 0.94, 0.96), 356.0],
		["Alguém ficou lá dentro para segurá-lo — efetivado, para sempre.", 20, Color(0.92, 0.94, 0.96), 386.0],
		["Humanos 3D: MakeHuman/MPFB2 (CC0)  •  Dead Cells © Motion Twin/Evil Empire  •  GTA San Andreas © Rockstar", 13, Color(0.6, 0.66, 0.7), 470.0],
		["Projeto acadêmico, sem fins lucrativos.", 13, Color(0.6, 0.66, 0.7), 492.0],
		["[E] continuar", 14, Color(GOLD, 0.8), 640.0],
	]
	for ln in lines:
		var w := font.get_string_size(String(ln[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(ln[1])).x
		c.draw_string(font, Vector2((vp.x - w) * 0.5, float(ln[3])), String(ln[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(ln[1]), Color(ln[2], (ln[2] as Color).a * a))
	var lw := 420.0 * a
	c.draw_rect(Rect2((vp.x - lw) * 0.5, 318.0, lw, 2.0), Color(GOLD, a))
