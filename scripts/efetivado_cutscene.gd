extends Node2D
class_name EfetivadoCutscene

## Cena final "Efetivado", completa: 31 planos de 2,7 s a 146,5 s, nos tempos,
## câmeras e ações do vídeo de referência (portados da cutscene em HTML).
## O banco de dados central da Nódulo está se corrompendo e alguém precisa entrar no
## Núcleo e segurar as conexões por dentro, sem volta. Vindo do subsolo 2D
## (scripts/world/dc_sacrificio.gd), o estagiário (humano 3D do MakeHuman) termina a
## despedida na antessala — o mesmo cenário 3D que o 2D mostrava ao vivo atrás dos sprites —,
## passa o crachá, atravessa a porta do Núcleo e, contra a
## tempestade dourada, a camisa branca vira o paletó preto de efetivado; segura o núcleo,
## acorda as conexões, arrasta-as até a cadeira dourada e vira a árvore do banco de dados.
## Termina na carta EFETIVADO e devolve para o epílogo 2D.
##
## Os tempos abaixo (vt) são os do vídeo. Nenhum quadro, fala ou áudio do vídeo
## entra no jogo; a trilha é a original sintetizada e as legendas são originais.

signal cutscene_finished()

const Arquivos := preload("res://scripts/sistema/arquivos.gd")
const Barramentos := preload("res://scripts/sistema/barramentos.gd")
const CenaElenco := preload("res://scripts/subsolo/subsolo_cena3d.gd")
const ElencoDados := preload("res://scripts/subsolo/subsolo_elenco.gd")
const StageScript := preload("res://scripts/efetivado/efetivado_stage.gd")
const ShardsScript := preload("res://scripts/efetivado/efetivado_shards.gd")
const A := preload("res://scripts/efetivado/efetivado_anim.gd")
const POST_SHADER := preload("res://assets/shaders/efetivado_post.gdshader")
const SCORE_PATH := "res://assets/audio/efetivado_score_original.ogg"
const STORM_RISER_PATH := "res://assets/audio/dc_sfx/cinematic/riser_3.ogg"
const STORM_RISER_START := 36.9
const STORM_RISER_END := 42.73
const START := 2.7
const END := 146.5
## A trilha original começa no tempo 2,7 do roteiro.
const SCORE_OFFSET := 2.7
const GOLD_STOP := 12.8
const TITLE_DURATION := 7.0
## Chegada vinda do 2D (dc_sacrificio): a câmera começa onde estava a câmera do jogo 2D (longe,
## lente fechada, a sala "achatada" e em pixels grandes), o último quadro 2D trinca e explode em
## cacos 3D e ela voa para dentro da sala abrindo a perspectiva até o plano 1.
const INTRO := 2.6
## o fundo vivo da antessala no 2D: o 3D renderizado pequeno, cada pixel vira 2x2 na tela
const BACKDROP_SIZE := Vector2i(640, 360)
## distância da placa de vidro (o quadro 2D) até a câmera, na hora da quebra
const SHARD_DEPTH := 9.0
const VIEW_SIZE := Vector2(1280, 720)
const GOLD := Color("#ffd84d")
const INK := Color("#05080d")
const SUBTITLES := [
	[2.95, 5.55, "Seis meses achando que eu era só mais um estagiário de passagem…"],
	[5.95, 9.2, "…mas alguém tem que segurar o banco de dados lá dentro. E esse alguém sou eu."],
	[118.9, 121.6, "Pode ir pra casa, pessoal. Eu fico de plantão."],
]
## Console do Núcleo (o banco de dados central) nos momentos-chave: [início, fim, texto].
const CONSOLE := [
	[12.3, 15.2, "> núcleo: acesso liberado — estagiario (crachá VISITANTE)"],
	[21.5, 28.4, "> permissões: VISITANTE → EFETIVADO"],
	[34.6, 41.8, "> ERRO CRÍTICO: banco_de_dados_central corrompido (97%)"],
	[57.2, 62.0, "> conexão 1/4096 restaurada"],
	[66.0, 76.5, "> conexões restauradas: 812/4096"],
	[96.8, 101.8, "> conexões restauradas: 4096/4096"],
	[123.0, 130.5, "> sessão permanente iniciada — estagiario"],
	[138.5, 146.0, "> banco_de_dados_central: ONLINE · 100% · 0 registros perdidos"],
]
## [início, fim, cenário, plano]
const SHOTS := [
	[2.7, 5.7, "antessala", "_s01"], [5.7, 9.8, "antessala", "_s02"], [9.8, 12.0, "antessala", "_s03"],
	[12.0, 15.4, "gold", "_s04"], [15.4, 18.9, "gold", "_s05"], [18.9, 28.8, "gold", "_s06"],
	[28.8, 31.0, "gold", "_s07"], [31.0, 34.4, "gold", "_s08"], [34.4, 37.3, "gold", "_s09"],
	[37.3, 41.9, "gold", "_s10"], [41.9, 43.0, "gold", "_s11"], [43.0, 43.4, "gold", "_s12"],
	[43.4, 48.3, "cable", "_s13"], [48.3, 52.0, "cable", "_s14"], [52.0, 54.0, "cable", "_s15"],
	[54.0, 62.0, "cable", "_s16"], [62.0, 69.5, "cable", "_s17"], [69.5, 77.0, "cable", "_s18"],
	[77.0, 83.0, "cable", "_s19"], [83.0, 86.5, "cable", "_s20"], [86.5, 89.5, "cable", "_s21"],
	[89.5, 93.0, "cable", "_s22"], [93.0, 96.5, "cable", "_s23"], [96.5, 102.2, "cable", "_s24"],
	[102.2, 112.0, "end", "_s25"], [112.0, 114.4, "end", "_s26"], [114.4, 118.4, "end", "_s27"],
	[118.4, 122.0, "end", "_s28"], [122.0, 131.0, "end", "_s29"],
	[131.0, 136.5, "tree", "_s30"], [136.5, 146.5, "tree", "_s31"],
]

var is_active := false
var paused := false
var in_title := false
## Tempo do roteiro (segundos do vídeo).
var vt := START
var title_elapsed := 0.0
var shot_index := -1

var container: SubViewportContainer
var viewport: SubViewport
var post_mat: ShaderMaterial
var stage: EfetivadoStage
var overlay: Node2D
var glow_layer: Node2D
var audio: AudioStreamPlayer
var cinematic_audio: AudioStreamPlayer
var _halo: GradientTexture2D
var _streak: GradientTexture2D

# saída de cada plano, zerada a cada quadro
var pose: Dictionary = {}
var face: Dictionary = {}
var flash := 0.0
var flash_color := Color(1.0, 0.965, 0.9)
var fade := 0.0
var blur := 0.0
var wind := Vector3.ZERO
var grade := {}
var dust := 0.0
var dust_wind := Vector2.ZERO
var dust_streaks := 0.0
var flares: Array = []
var blobs := 0.0
var char_visible := true
## Desfoque de profundidade: o fundo fica desfocado como na lente do vídeo.
var dof := true
var _walk_dist := 0.0
var _walk_amt := 0.0
var _last_root := Vector3.INF
var _last_step_half := -1
var _storm_skid_fired := false
var _dt := 0.0
var _from_2d := false
var _last_wind := Vector3.ZERO
## resolução 3D adaptativa para a GPU integrada (desligada ao gravar com o Movie Maker)
var _perf_t := 0.0
var _perf_frames := 0
## fundo vivo do 2D: um viewport pequeno que vê o mesmo mundo 3D, com a câmera do 2D
var backdrop := false
var backdrop_vp: SubViewport
var backdrop_cam: Camera3D
var shards: EfetivadoShards
var _bt := 0.0
var _from_xf := Transform3D.IDENTITY
var _from_fov := 12.0
var _from_dist := 25.0
var _break_uv := Vector2(0.5, 0.5)
var _elenco_montado := false
var _prewarmed := false


func _ready() -> void:
	Barramentos.garantir()
	z_index = 150
	visible = false
	overlay = Node2D.new()
	overlay.name = "Overlay"
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)
	glow_layer = Node2D.new()
	glow_layer.name = "Flares"
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow_layer.material = add_mat
	glow_layer.draw.connect(_draw_flares)
	add_child(glow_layer)
	move_child(glow_layer, 0)
	audio = AudioStreamPlayer.new()
	if ResourceLoader.exists(SCORE_PATH):
		audio.stream = load(SCORE_PATH)
	audio.volume_db = -3.0
	add_child(audio)
	cinematic_audio = AudioStreamPlayer.new()
	cinematic_audio.name = "RiserTempestade"
	cinematic_audio.bus = Barramentos.EFEITOS
	cinematic_audio.volume_db = -8.0
	if Arquivos.existe(STORM_RISER_PATH):
		cinematic_audio.stream = Arquivos.audio(STORM_RISER_PATH)
	add_child(cinematic_audio)
	_halo = EfetivadoSet.halo_texture()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	_streak = GradientTexture2D.new()
	_streak.gradient = g
	_streak.width = 256
	_streak.height = 4


## O 3D só é montado na primeira vez que a cena roda, para não pesar no jogo.
func _ensure_stage() -> void:
	if stage != null:
		return
	container = SubViewportContainer.new()
	container.name = "View3D"
	container.size = VIEW_SIZE
	container.stretch = true
	container.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	post_mat = ShaderMaterial.new()
	post_mat.shader = POST_SHADER
	container.material = post_mat
	add_child(container)
	move_child(container, 0)
	viewport = SubViewport.new()
	viewport.size = Vector2i(VIEW_SIZE)
	viewport.own_world_3d = true
	viewport.scaling_3d_scale = 0.7
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	container.add_child(viewport)
	stage = StageScript.new()
	viewport.add_child(stage)
	shards = ShardsScript.new()
	shards.name = "Cacos2D"
	stage.add_child(shards)
	shards.prepare(VIEW_SIZE.x / VIEW_SIZE.y)
	# o fundo da antessala no 2D: outro viewport (fora do container, que desliga o que tem
	# dentro quando some) olhando o mesmo mundo 3D
	backdrop_vp = SubViewport.new()
	backdrop_vp.name = "Fundo2D"
	backdrop_vp.size = BACKDROP_SIZE
	backdrop_vp.world_3d = viewport.find_world_3d()
	backdrop_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(backdrop_vp)
	backdrop_cam = Camera3D.new()
	backdrop_cam.near = 0.5
	backdrop_cam.far = 120.0
	backdrop_vp.add_child(backdrop_cam)
	backdrop_cam.current = true
	backdrop_cam.cull_mask = 1  # o elenco (camada 2) só aparece na cena 3D, não no fundo vivo do 2D, onde ele já está em sprites


func _ensure_elenco() -> void:
	if _elenco_montado or stage == null:
		return
	_elenco_montado = true
	CenaElenco.montar(stage.sets["antessala"], ElencoDados.carregar())


## Monta o 3D antes da hora (o subsolo chama ao chegar) de forma fatiada entre quadros e desenha
## um quadro escondido para compilar os materiais: assim a passagem do 2D para o 3D não trava.
func prewarm() -> void:
	if _prewarmed:
		return
	_prewarmed = true
	_ensure_stage()
	_ensure_elenco()
	vt = START
	_update_scene(0.0)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	# a antessala do 2D e o material dos cacos também ficam compilados
	backdrop_mood(1.0, 0.0, 0.0, 0.0)
	backdrop_view(Vector3(-4.0, 3.0, 0.0), 25.0, 9.5)
	backdrop_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var dummy := Image.create(4, 4, false, Image.FORMAT_RGB8)
	shards.arm(ImageTexture.create_from_image(dummy), backdrop_cam, 6.0, Vector2(0.5, 0.5))
	await get_tree().process_frame
	for set_key in ["gold", "cable", "end", "tree"]:
		if not is_inside_tree():
			return
		stage.ensure_set(set_key)
		await get_tree().process_frame
	if not is_active:
		shards.clear()


# ---------------------------------------------------------------- fundo vivo do 2D

## A antessala do subsolo 2D é este mesmo cenário 3D, renderizado pequeno (cada pixel vira 2x2
## na tela, como a arte do jogo) atrás dos sprites. O subsolo liga quando ela aparece e pede um
## quadro novo quando quer (backdrop_render): a 30 Hz o fundo custa metade na GPU integrada, e
## como é desenhado no espaço do mundo continua acompanhando a câmera 2D a 60 Hz.
func set_backdrop(on: bool) -> void:
	if on == backdrop:
		return
	_ensure_stage()
	_ensure_elenco()
	backdrop = on
	backdrop_vp.render_target_update_mode = SubViewport.UPDATE_ONCE if on else SubViewport.UPDATE_DISABLED
	if on:
		stage.enter("antessala")
		stage.fx.reset()
		stage.character.visible = false
		shards.clear()


## Renderiza o fundo de novo neste quadro (com a câmera e o clima já ajustados).
func backdrop_render() -> void:
	if backdrop:
		backdrop_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func backdrop_texture() -> Texture2D:
	_ensure_stage()
	return backdrop_vp.get_texture()


## Câmera do fundo: olha o ponto center (coordenadas da antessala, no plano onde os
## personagens andam) de dist metros, com lente fechada cobrindo view_h metros de altura.
func backdrop_view(center: Vector3, dist: float, view_h: float) -> void:
	var target: Vector3 = (stage.sets["antessala"] as EfetivadoSet).w(center.x, center.y, center.z)
	backdrop_cam.fov = rad_to_deg(2.0 * atan(view_h * 0.5 / dist))
	backdrop_cam.look_at_from_position(target + Vector3(0.0, 0.0, dist), target, Vector3.UP)
	_from_dist = dist
	# o céu e a câmera principal acompanham (a passagem para o 3D parte daqui)
	stage.camera.global_transform = backdrop_cam.global_transform
	stage.camera.fov = backdrop_cam.fov
	stage.follow_camera(_bt)


## Clima da antessala no 2D (alarme, o Núcleo chamando, epílogo) e o tempo das animações.
func backdrop_mood(alarm: float, charge: float, calm: float, t: float) -> void:
	_bt = t
	stage.enter("antessala")
	_look_ante(alarm, charge, calm, 1.0, true)
	stage.active.update_set(t)


## O estagiário 3D no lugar do sprite (a "falha de dimensão" antes da passagem).
func backdrop_character(show: bool, x: float, facing: int, t: float) -> void:
	var ch := stage.character
	ch.visible = show
	if not show:
		return
	ch.position = (stage.sets["antessala"] as EfetivadoSet).w(x, 0.0, 0.0)
	ch.rotation = Vector3(0.0, -PI * 0.5 if facing < 0 else PI * 0.5, 0.0)
	ch.set_outfit(0.0)
	ch.apply_pose(A.add(A.IDLE, A.breathe(t)))
	ch.set_face({"browUp": 0.35, "sad": 0.3, "eyeClose": 0.15}, t)


func start_cutscene(from_2d: Image = null, break_uv := Vector2(0.5, 0.5)) -> void:
	_ensure_stage()
	_ensure_elenco()
	is_active = true
	visible = true
	paused = false
	in_title = false
	title_elapsed = 0.0
	vt = START
	_from_2d = from_2d != null
	shards.clear()
	viewport.scaling_3d_scale = 0.7
	if _from_2d:
		# o primeiro quadro 3D é o último 2D: mesma câmera, e o quadro vira a placa que se parte
		vt = START - INTRO
		_break_uv = break_uv
		_from_xf = backdrop_cam.global_transform
		_from_fov = backdrop_cam.fov
		stage.camera.global_transform = _from_xf
		stage.camera.fov = _from_fov
		shards.arm(ImageTexture.create_from_image(from_2d), stage.camera, SHARD_DEPTH, break_uv)
	set_backdrop(false)
	shot_index = -1
	_last_root = Vector3.INF
	_last_step_half = -1
	_storm_skid_fired = false
	if stage.footfall != null:
		stage.footfall.reset()
	container.visible = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if audio.stream != null:
		audio.volume_db = -3.0
		audio.stream_paused = false
		if vt >= SCORE_OFFSET:
			audio.play(vt - SCORE_OFFSET)
		else:
			audio.stop()
	_sync_cinematic_audio(true)
	_update_scene(0.0)
	overlay.queue_redraw()


func stop_cutscene() -> void:
	if not is_active:
		return
	shards.clear()
	if stage != null and stage.footfall != null:
		stage.footfall.reset()
	is_active = false
	visible = false
	paused = false
	in_title = false
	audio.stop()
	cinematic_audio.stop()
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	cutscene_finished.emit()


func _enter_title() -> void:
	in_title = true
	cinematic_audio.stop()
	title_elapsed = 0.0
	# o grave da carta EFETIVADO
	var hit_path := String("res://assets/audio/sacrificio/titulo_impacto.wav")
	if Arquivos.existe(hit_path):
		var hit := AudioStreamPlayer.new()
		hit.stream = Arquivos.audio(hit_path)
		hit.volume_db = -2.0
		add_child(hit)
		hit.play()
		hit.finished.connect(hit.queue_free)
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		container.visible = false
	glow_layer.queue_redraw()
	overlay.queue_redraw()


func _process(delta: float) -> void:
	if not is_active or paused:
		return
	if in_title:
		title_elapsed += delta
		audio.volume_db = lerpf(-3.0, -40.0, clampf((title_elapsed - 2.0) / 5.0, 0.0, 1.0))
		if title_elapsed >= TITLE_DURATION:
			stop_cutscene()
			return
	else:
		_adapt_resolution(delta)
		vt += delta
		_sync_cinematic_audio(false)
		if shards.is_live():
			shards.update(delta)
			if vt > START + 0.6:
				shards.clear()
		if audio.stream != null and not audio.playing and vt >= SCORE_OFFSET and vt < SCORE_OFFSET + 0.5:
			audio.play(vt - SCORE_OFFSET)
		if vt >= END:
			_enter_title()
		else:
			_update_scene(delta)
	overlay.queue_redraw()
	glow_layer.queue_redraw()


## Mede o FPS a cada segundo: abaixo de 28 a cena 3D baixa um pouco a escala de
## renderização (até 0,5); com folga acima de 42, volta a subir (até 0,75).
func _adapt_resolution(delta: float) -> void:
	if viewport == null or Engine.get_write_movie_path() != "":
		return
	_perf_t += delta
	_perf_frames += 1
	if _perf_t < 1.0:
		return
	var fps := _perf_frames / _perf_t
	_perf_t = 0.0
	_perf_frames = 0
	if fps < 28.0:
		viewport.scaling_3d_scale = maxf(0.5, viewport.scaling_3d_scale - 0.05)
	elif fps > 42.0:
		viewport.scaling_3d_scale = minf(0.75, viewport.scaling_3d_scale + 0.05)


## Mostra um tempo exato do roteiro (testes, capturas e as setas).
func seek(t: float) -> void:
	vt = clampf(t, START, END - 0.001)
	shards.clear()
	if stage != null and stage.footfall != null:
		stage.footfall.clear()
	_last_root = Vector3.INF
	_last_step_half = -1
	_storm_skid_fired = false
	_update_scene(0.0)
	overlay.queue_redraw()
	glow_layer.queue_redraw()
	if audio.playing:
		audio.seek(vt - SCORE_OFFSET)
	_sync_cinematic_audio(true)


## O riser acompanha o tempo do roteiro inclusive em seek, sem substituir a trilha.
func _sync_cinematic_audio(force_seek: bool) -> void:
	if cinematic_audio == null or cinematic_audio.stream == null:
		return
	var inside := is_active and not in_title and vt >= STORM_RISER_START and vt < STORM_RISER_END
	# Abre espaço real no mix: fora da janela a trilha volta ao ganho original.
	audio.volume_db = -8.0 if inside else -3.0
	if not inside:
		cinematic_audio.stop()
		return
	var offset := vt - STORM_RISER_START
	if not cinematic_audio.playing:
		cinematic_audio.play(offset)
	elif force_seek or absf(cinematic_audio.get_playback_position() - offset) > 0.22:
		cinematic_audio.seek(offset)
	cinematic_audio.stream_paused = paused


func _unhandled_input(event: InputEvent) -> void:
	if not is_active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				paused = not paused
				audio.stream_paused = paused
				cinematic_audio.stream_paused = paused
			KEY_R:
				start_cutscene()
			KEY_LEFT:
				if not in_title:
					seek(vt - 5.0)
			KEY_RIGHT:
				if not in_title:
					seek(vt + 5.0)
			KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE:
				if in_title:
					stop_cutscene()
				else:
					_enter_title()
			_:
				return
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- utilidades dos planos

static func C(hex: int) -> Color:
	return Color.hex((hex << 8) | 0xff)


func W(x: float, y: float, z: float) -> Vector3:
	return stage.active.w(x, y, z)


## Luz em coordenadas do cenário: [pos, alvo, cor, intensidade, ângulo].
func L(p: Vector3, t: Vector3, c: int, i: float, a := 0.6) -> Array:
	return [W(p.x, p.y, p.z), W(t.x, t.y, t.z), C(c), i, a]


func place(x: float, y: float, z: float, yaw: float) -> void:
	char_visible = true
	stage.character.position = W(x, y, z)
	stage.character.rotation = Vector3(0, yaw, 0)


func cam_at(pos: Vector3, target: Vector3, fov: float, roll := 0.0, shake := 0.0) -> void:
	var t := vt
	var n := func(o: float) -> float:
		return sin(t * 13.1 + o) * 0.5 + sin(t * 7.7 + o * 2.0) * 0.35 + sin(t * 23.3 + o * 3.0) * 0.15
	var cam := stage.camera
	cam.fov = fov
	cam.look_at_from_position(pos + Vector3(n.call(1.0), n.call(2.0), n.call(3.0)) * shake, target, Vector3.UP)
	cam.rotate_object_local(Vector3(0, 0, 1), roll + n.call(4.0) * shake * 4.0)
	stage.focus(pos.distance_to(target), dof)


func look(cfg: Dictionary) -> void:
	var fog: Array = cfg.get("fog", [Color.BLACK, 0.0])
	stage.look(cfg.get("bg", Color.BLACK), fog[0], fog[1], cfg.get("exposure", 1.0), cfg.get("bloom", Vector3(0.5, 0.5, 0.8)))
	var sk: Array = cfg.get("sky", [Color.BLACK, Color.BLACK, 0.0, Vector3(0, 0.2, 1), Color.BLACK, 0.0])
	stage.sky_clouds(sk[0], sk[1], sk[2], sk[3], sk[4], sk[5])
	grade = {
		"tint": cfg.get("tint", Vector3.ONE), "lift": cfg.get("lift", Vector3.ZERO),
		"saturation": cfg.get("sat", 1.0), "contrast": cfg.get("contrast", 1.0),
		"vignette": cfg.get("vignette", 0.35), "grain": cfg.get("grain", 0.045), "aberration": cfg.get("aberr", 0.0015),
	}


func _look_gold(fog := 0.05, exposure := 0.95, haze := 0.2) -> void:
	look({"bg": C(0x9c7a50), "fog": [C(0xb08b5d), fog], "exposure": exposure, "bloom": Vector3(0.55, 0.6, 0.75), "tint": Vector3(1.05, 0.98, 0.86), "lift": Vector3(0.03, 0.022, 0.008), "sat": 0.85, "contrast": 1.02, "vignette": 0.42, "aberr": 0.003,
		"sky": [C(0xd8b88a), C(0x8f6e48), 0.6, Vector3(0, 0.15, 1), C(0xfff0d0), 0.6]})
	EfetivadoSet.fog_opacity(stage.active.obj["fog"], haze)


func _gold_portrait_lights(z: float, pts := []) -> void:
	stage.lights({
		"hemi": [C(0xffe0b0), C(0x3a2810), 0.85],
		"key": L(Vector3(0.9, 2.9, z + 3), Vector3(0, 1.6, z), 0xffe2b8, 28, 0.5),
		"rim": L(Vector3(0, 2.6, z - 3), Vector3(0, 1.6, z), 0xfff2d0, 35),
		"fill": L(Vector3(-2, 1.5, z + 2), Vector3(0, 1.5, z), 0xffc890, 8, 0.7),
		"pts": pts,
	})


func _look_cable(fog := 0.045, exposure := 1.1) -> void:
	look({"bg": C(0x081718), "fog": [C(0x10292b), fog * 1.15], "exposure": exposure * 0.88, "bloom": Vector3(0.65, 0.65, 0.8), "tint": Vector3(0.88, 1.02, 1.02), "lift": Vector3(0.006, 0.016, 0.018), "sat": 0.85, "contrast": 1.06, "vignette": 0.55,
		"sky": [C(0x24504f), C(0x22284c), 0.6, Vector3(0, 0.25, 1), C(0x2f8a60), 0.35]})


func _look_end(exposure := 1.3) -> void:
	look({"bg": C(0x0d151c), "fog": [C(0x14202a), 0.03], "exposure": exposure, "bloom": Vector3(0.55, 0.6, 0.8), "tint": Vector3(0.92, 0.98, 1.04), "lift": Vector3(0.005, 0.01, 0.015), "sat": 0.85, "contrast": 1.08, "vignette": 0.5,
		"sky": [C(0x1f2e3a), C(0x272241), 0.45, Vector3(0, 0.4, -1), C(0x2d5a6a), 0.3]})


func _end_lights(pos: Vector3) -> void:
	stage.lights({
		"hemi": [C(0x4a6474), C(0x06080a), 0.7],
		"key": L(pos + Vector3(3, 6, 4), pos + Vector3(0, 1, 0), 0x9fb8c8, 45, 0.5),
		"rim": L(pos + Vector3(-2, 3, -4), pos + Vector3(0, 1.4, 0), 0x6fa8c8, 30),
		"rim2": L(Vector3(0, 10, -14), Vector3(0, 4, -2), 0x4f8fa8, 60, 0.9),
	})


func _speech(t: float, a: float, b: float, k := 1.0) -> float:
	if t > a and t < b:
		return k * 0.22 * maxf(0.0, sin(t * 12.5)) * (0.55 + 0.45 * sin(t * 3.7))
	return 0.0


func _hand(side: String) -> Vector3:
	return stage.character.hand_world(side)


func _hand_glow(k: float, color: Color) -> void:
	var hands := [_hand("L"), _hand("R")]
	for i in range(2):
		var m: CPUParticles3D = stage.fx.magic[i]
		m.position = hands[i]
		m.emitting = k > 0.05
	flares.append([hands[0], clampf(k, 0.0, 1.2) * 0.6, color, 0.0])
	flares.append([hands[1], clampf(k, 0.0, 1.2) * 0.6, color, 0.0])


## Tempestade dourada em volta dele: partículas, poeira de tela e vento.
func _storm(z: float, amount: float, screen_wind: Vector2, dust_amount: float, streak_amount := 0.0) -> void:
	stage.fx.follow(W(0, 0, z), wind, amount)
	dust = dust_amount
	dust_wind = screen_wind
	dust_streaks = streak_amount


func _gold_walk(t: float) -> Vector2:
	return A.travel(t, 12.0, 29.3, 16.4, 0.5, 0.9)


func _outfit_p(t: float) -> float:
	var keys := [[18.3, 0.0], [19.5, 0.12], [21.0, 0.32], [22.5, 0.5], [24.0, 0.66], [25.5, 0.8], [27.0, 0.92], [28.4, 1.0]]
	if t <= 18.3:
		return 0.0
	if t >= 28.4:
		return 1.0
	for i in range(keys.size() - 1):
		if t <= keys[i + 1][0]:
			return lerpf(keys[i][1], keys[i + 1][1], (t - keys[i][0]) / (keys[i + 1][0] - keys[i][0]))
	return 1.0


# ---------------------------------------------------------------- quadro

func _shot_at(t: float) -> int:
	for i in range(SHOTS.size()):
		if t >= SHOTS[i][0] and t < SHOTS[i][1]:
			return i
	return SHOTS.size() - 1


func _defaults() -> void:
	flash = 0.0
	flash_color = Color(1.0, 0.965, 0.9)
	fade = 0.0
	blur = 0.0
	wind = Vector3.ZERO
	dust = 0.0
	dust_streaks = 0.0
	flares.clear()
	blobs = 0.0
	char_visible = true
	dof = true
	pose = A.IDLE
	face = {}
	stage.fx.reset()
	stage.character.set_glint(0.0)
	stage.character.set_eye_glow(0.0)
	var o: Dictionary = stage.active.obj
	match stage.active_name:
		"antessala":
			var ante := stage.active as EfetivadoSetAntessala
			ante.set_reader(false)
			ante.set_door_open(0.0)
		"gold":
			var g := stage.active as EfetivadoSetGold
			g.set_rays(0.0)
			g.set_streaks(vt, 0.0)
			g.set_threads(0.0)
			g.set_doors(A.sr(vt, 11.5, 12.6))
			EfetivadoSet.set_glow(o["burst"], 0.0)
			(o["rail_near"] as Node3D).visible = true
			(o["lamps_l"] as Node3D).visible = true
		"cable":
			stage.active.set_pulses(0.0)
			(o["fg_roots"] as Node3D).visible = false
			(o["near_ropes"] as Node3D).visible = true
			(o["spire"] as Node3D).visible = false
			(o["frame"] as Node3D).visible = false
			(stage.active as EfetivadoSetCable).pillar_on(0.0)
			EfetivadoSet.set_glow(o["core_flash"], 0.0)
			EfetivadoSet.set_glow(o["after"], 0.0)
		"end":
			EfetivadoSet.set_glow(o["chest_glow"], 0.0)
			# o leque de linhas fica deitado até ele sentar (plano 29)
			(o["fan"] as Node3D).rotation.x = -1.35
		"tree":
			(o["tunnel"] as MeshInstance3D).material_override.set_shader_parameter("opacity", 0.0)


func _update_scene(dt: float) -> void:
	_dt = dt
	var intro := vt < START
	var i := 0 if intro else _shot_at(vt)
	var s: Array = SHOTS[i]
	var prev_shot := shot_index
	stage.enter(s[2])
	shot_index = i
	if i != prev_shot and stage.footfall != null:
		stage.footfall.clear()
		_last_step_half = -1
		_storm_skid_fired = false
	_defaults()
	# física das cordas: as mãos dele seguram, o vento empurra, o plano diz quanto chicoteia
	var fx := stage.fx
	fx.pins.clear()
	if char_visible:
		fx.pins.append(_hand("L"))
		fx.pins.append(_hand("R"))
	fx.rope_dt = dt
	fx.rope_time = vt
	fx.rope_wind = _last_wind
	fx.shot_key = i
	fx.whip = 0.0
	if intro:
		_s00(vt - (START - INTRO))
	else:
		call(s[3], vt - s[0])
	stage.follow_camera(vt)

	var ch := stage.character
	ch.visible = char_visible
	var pr := _outfit_p(vt)
	ch.set_outfit(pr)
	ch.apply_pose(pose)
	ch.set_face(face, vt)
	# o pano segue o deslocamento real do corpo (distância andada -> fase do balanço)
	var root := ch.global_position
	if _last_root != Vector3.INF and dt > 0.0:
		var moved := root.distance_to(_last_root)
		if moved < 1.0:
			_walk_dist += moved
			_walk_amt = lerpf(_walk_amt, clampf(moved / dt / 0.9, 0.0, 1.0), 0.2)
	_last_root = root
	ch.update_cloth(vt, wind, A.phase_of(_walk_dist), _walk_amt)
	if stage.footfall != null:
		stage.footfall.wind = wind * 0.45
		stage.footfall.ground_y = root.y
		if char_visible and _walk_amt > 0.15:
			var step_half := int(floor((_walk_dist + A.STRIDE * 0.25) / (A.STRIDE * 0.5)))
			if _last_step_half >= 0 and step_half > _last_step_half:
				var foot_side := "L" if step_half % 2 == 1 else "R"
				stage.footfall.step(ch.foot_world(foot_side))
			_last_step_half = step_half
		if char_visible and s[3] == "_s09" and vt >= 34.45 and not _storm_skid_fired:
			stage.footfall.skid(ch.foot_world("L"), Vector3(0.0, 0.0, -1.0))
			stage.footfall.skid(ch.foot_world("R"), Vector3(0.0, 0.0, -1.0))
			_storm_skid_fired = true
	_last_wind = wind
	# retalhos da camisa saem da frente da troca, que sobe das pernas à cabeça
	var shredding := char_visible and vt > 18.2 and vt < 28.7 and pr > 0.01 and pr < 0.995
	var front := root + Vector3(0, lerpf(0.35, 1.7, pr), -0.05)
	stage.fx.shred(front, wind, shredding)
	stage.fx.set_time(vt)
	stage.active.update_set(vt)
	_apply_post()


func _apply_post() -> void:
	post_mat.set_shader_parameter("time", vt)
	for k in grade:
		post_mat.set_shader_parameter(k, grade[k])
	post_mat.set_shader_parameter("flash", flash)
	post_mat.set_shader_parameter("flash_color", flash_color)
	post_mat.set_shader_parameter("fade", fade)
	post_mat.set_shader_parameter("blur", blur)
	post_mat.set_shader_parameter("dust", dust)
	post_mat.set_shader_parameter("wind", dust_wind)
	post_mat.set_shader_parameter("streaks", dust_streaks)
	# chegada do 2D: o 3D começa com os pixels grandes do jogo 2D e ganha resolução; borrão de
	# velocidade enquanto a câmera voa para dentro e a aberração cromática do choque
	var k := vt - (START - INTRO) if _from_2d else 99.0
	post_mat.set_shader_parameter("pixelate", 1.0 - smoothstep(0.15, 1.0, k) if k < 1.0 else 0.0)
	post_mat.set_shader_parameter("pixel_size", 2.0)
	var fly := clampf((k - 0.32) / (INTRO - 0.32), 0.0, 1.0)
	post_mat.set_shader_parameter("speed_blur", sin(fly * PI) * 0.75 if k < INTRO else 0.0)
	post_mat.set_shader_parameter("shock", 0.0)
	var head := stage.character.global_position + Vector3(0.0, 1.55, 0.0)
	var bc := Vector2(0.5, 0.5)
	if not stage.camera.is_position_behind(head):
		bc = stage.camera.unproject_position(head) / VIEW_SIZE
	post_mat.set_shader_parameter("blur_center", bc)


# ---------------------------------------------------------------- 0-3: a antessala do Núcleo

## Luz da antessala: ferrugem à esquerda e azul-petróleo à direita, como no 2D; o clima do
## cenário (alarme, o Núcleo chamando, calma) e, no fundo vivo do 2D, uma luz de cima na porta.
func _look_ante(alarm := 0.55, charge := 0.45, calm := 0.0, push := 1.0, flat := false) -> void:
	look({"bg": C(0x050708), "fog": [C(0x0a0f10), 0.0], "exposure": (1.0 + charge * 0.04) * push, "bloom": Vector3(0.42, 0.55, 0.85),
		"tint": Vector3(1.0, 0.97, 0.95), "lift": Vector3(0.01, 0.015, 0.02), "sat": 0.92, "contrast": 1.08, "vignette": 0.5})
	if flat:
		# vista de longe do 2D: a sala inteira iluminada para ser lida como cenário
		stage.lights({
			"hemi": [C(0x2a5a60).lerp(C(0x2a6a48), calm), C(0x0a0806), 0.6 + 0.25 * calm],
			"key": L(Vector3(0, 7.6, 2.0), Vector3(0, 0, -1.6), 0xbfeaff, 30, 0.75),
			"fill": L(Vector3(-7, 4.0, 7), Vector3(-5, 1.5, -2), 0x6fb6c0, 14, 0.9),
			"rim": L(Vector3(-6.0, 3.0, 2.5), Vector3(-1.5, 1.6, -2.4), 0xff6a40, 22.0 * (1.0 - calm), 0.75),
			"rim2": L(Vector3(6.0, 3.0, 2.5), Vector3(1.5, 1.6, -2.4), 0x5fc8d0, 18, 0.75),
		})
	else:
		stage.lights({
			"hemi": [C(0x2a4a50), C(0x100806), 0.35],
			"key": L(Vector3(-1.3, 2.4, 2.2), Vector3(0, 1.6, 0), 0xffd2b0, 22, 0.45),
			"fill": L(Vector3(1.8, 1.6, 2.0), Vector3(0, 1.55, 0), 0x6fb6c0, 6),
			"rim": L(Vector3(-1.6, 2.4, -1.3), Vector3(0, 1.6, 0), 0xff6a40, 18, 0.4),
			"rim2": L(Vector3(1.6, 2.2, -1.3), Vector3(0, 1.6, 0), 0x5fc8d0, 14, 0.4),
		})
	(stage.sets["antessala"] as EfetivadoSetAntessala).set_mood(alarm, charge, calm)


## Chegada do 2D: a câmera começa exatamente onde estava a câmera do jogo 2D (longe, lente
## fechada, a sala "achatada"), o quadro 2D trinca com a luz dourada do Núcleo e explode em
## cacos, e ela voa para dentro da sala abrindo a perspectiva e contornando o estagiário, que
## se vira para ela, até o enquadramento do plano 1.
func _s00(lt: float) -> void:
	_look_ante(0.6, lerpf(1.25, 0.45, smoothstep(0.3, 2.3, lt)), 0.0)
	var turn := A.smooth(clampf((lt - 0.6) / 1.3, 0.0, 1.0))
	place(0, 0, 0, lerpf(-PI * 0.5, 0.08, turn))
	pose = A.add(A.add(A.IDLE, A.breathe(vt)), {"head": Vector3(0.04, lerpf(-0.3, -0.14, turn), 0.05), "neck": Vector3(0.02, -0.04, 0.02)})
	face = {"smile": 0.05, "browUp": 0.42, "browIn": -0.2, "eyeClose": 0.2, "lookX": lerpf(-0.5, -0.3, turn), "lookY": 0.02, "sad": 0.35}
	# segura o enquadramento do 2D enquanto o vidro trinca; depois voa (smootherstep)
	var k := clampf((lt - 0.32) / (INTRO - 0.32), 0.0, 1.0)
	var e := k * k * k * (k * (k * 6.0 - 15.0) + 10.0)
	var p0 := _from_xf.origin
	var t0 := p0 - _from_xf.basis.z * _from_dist
	var p1 := W(0.06, 1.56, 2.4)
	var t1 := W(0, 1.5, 0)
	# o arco passa pela direita do estagiário antes de chegar na frente dele
	var mid := W(3.2, 2.4, 7.5)
	var pos := p0.lerp(mid, e).lerp(mid.lerp(p1, e), e)
	var target := t0.lerp(t1, A.smooth(clampf(e * 1.2, 0.0, 1.0)))
	cam_at(pos, target, lerpf(_from_fov, 30.0, e), 0.0, 0.002 + 0.012 * exp(-lt * 4.0))
	# o choque: clarão dourado, o anel inteiro aceso e o reflexo na lente
	flash = 0.32 * exp(-lt * 9.0)
	flash_color = Color(1.0, 0.86, 0.6)
	flares.append([W(0, 2.3, -2.0), 1.6 * exp(-lt * 2.2) + 0.25, C(0xffd28a), 1.0])


func _s01(lt: float) -> void:
	_look_ante(0.55, 0.45)
	place(0, 0, 0, 0.08)
	pose = A.add(A.add(A.IDLE, A.breathe(vt)), {"head": Vector3(0.04 + sin(vt * 2.3) * 0.03, -0.1 + sin(vt * 1.1) * 0.05, 0.07), "neck": Vector3(0.02, 0, 0.02)})
	face = {"smile": 0.14, "open": _speech(vt, 2.95, 5.55), "browUp": 0.35, "browIn": -0.25, "eyeClose": 0.16, "lookX": -0.22, "lookY": 0.05}
	cam_at(W(lerpf(0.06, 0.04, lt / 3.0), 1.56, lerpf(2.4, 2.3, lt / 3.0)), W(0, 1.5, 0), 30, 0, 0.002)
	flares.append([W(0, 2.3, -2.0), 0.25, C(0xffd28a), 0.6])
	fade = 0.0 if _from_2d else 1.0 - A.sr(vt, 2.7, 3.2)


func _s02(lt: float) -> void:
	_look_ante(0.5, 0.5, 0.0, 1.08)
	place(0, 0, 0, 0.08)
	var turn := A.sr(vt, 9.05, 9.8)
	pose = A.add(A.add(A.IDLE, A.breathe(vt)), {
		"head": Vector3(0.03 + turn * 0.22 + sin(vt * 1.7) * 0.02, -0.08 + turn * 0.5, 0.09 - turn * 0.06), "neck": Vector3(0.02, turn * 0.15, 0.02)})
	# sorriso contido com os olhos marejados; uma lágrima escorre antes de ele virar o rosto
	face = {
		"smile": A.track([[5.7, 0.15], [6.6, 0.3], [7.3, 0.5], [8.6, 0.62], [9.3, 0.4]], vt),
		"open": _speech(vt, 5.95, 7.1, 0.8), "browUp": 0.3, "browIn": -0.38,
		"sad": A.track([[5.7, 0.2], [7.5, 0.45], [8.6, 0.6], [9.3, 0.45]], vt), "squint": 0.04,
		"tear": A.sr(vt, 7.9, 9.5),
		"eyeClose": A.track([[5.7, 0.12], [7.5, 0.2], [9.0, 0.22], [9.6, 0.45]], vt),
		"lookX": lerpf(-0.15, 0.45, turn), "lookY": lerpf(0.03, -0.55, turn)}
	var push := A.smooth(clampf(lt / 4.1, 0.0, 1.0))
	cam_at(W(lerpf(0.03, -0.02, push), 1.61, lerpf(1.9, 0.92, push)), W(-0.01, lerpf(1.56, 1.6, push), 0.05), lerpf(30.0, 26.0, push), 0, 0.0012)


## Ele dá as costas para a câmera, vai até o leitor ao lado da porta e passa o crachá: o leitor
## fica verde, os veios da porta acendem e ela destrava.
func _s03(lt: float) -> void:
	var opening := A.sr(vt, 11.3, 12.0)
	_look_ante(0.45, lerpf(0.5, 1.3, A.sr(vt, 11.2, 12.0)), 0.0)
	var tr := A.travel(vt, 9.8, 11.45, 2.2, 0.35, 0.55)
	var k := tr.x / 2.2
	place(lerpf(0.1, 2.15, k), 0, lerpf(0.1, -1.05, k), A.track([[9.8, 0.4], [10.3, 1.75], [11.2, 2.25], [12.0, 2.3]], vt))
	var p := A.blend(A.add(A.IDLE, A.breathe(vt)), A.walk(A.phase_of(tr.x), 0.9), clampf(tr.y / 1.1, 0.0, 1.0))
	pose = A.layer(p, A.REACH_RIGHT, A.sr(vt, 10.55, 11.05), A.ARM_R + ["chest"])
	face = {"smile": 0.08, "browIn": 0.12, "eyeClose": 0.14, "lookX": 0.25}
	var ante := stage.active as EfetivadoSetAntessala
	ante.set_reader(vt > 11.25)
	ante.set_door_open(opening)
	# o elenco dos jogos assiste do lado de fora da porta: a câmera começa com eles e acompanha o estagiário até a porta
	var seg := A.sr(vt, 9.8, 11.6)
	cam_at(W(lerpf(-7.2, -1.5, seg), 1.5, lerpf(5.6, 3.7, seg)), W(lerpf(-4.6, lerpf(0.3, 1.5, A.sr(vt, 9.8, 11.5)), seg), 1.3, lerpf(-0.2, -1.1, seg)), lerpf(56.0, 42.0, seg), 0, 0.004)
	stage.lights({
		"hemi": [C(0x3a7a80), C(0x0a1214), 0.6],
		"key": L(Vector3(0.5, 4.0, 2.8), Vector3(1.2, 1, -1), 0xcff4f4, 26, 0.75),
		"fill": L(Vector3(-3, 2, 2), Vector3(0, 1, -1), 0x2f8f94, 12, 0.8),
		"rim": L(Vector3(0.6, 2.2, -2.0), Vector3(2.0, 1.2, -1), 0xffc070, 4 + 22 * opening, 0.8),
		"pts": [[W(0, 2.3, -1.6), C(0xffd28a), 1.0 + 7.0 * opening], [W(-5.2, 2.7, 1.8), C(0xbfe6ff), 9.0 * (1.0 - seg)]],
	})
	if opening > 0.0:
		flares.append([W(0, 2.3, -2.0), 0.5 * opening, C(0xffd28a), 0.8])


# ---------------------------------------------------------------- 4-12: porta, tempestade e núcleo

func _s04(lt: float) -> void:
	dof = false
	_look_gold(0.035, 0.85, 0.16)
	var tr := _gold_walk(vt)
	var z := -3.6 + tr.x
	place(0, 0, z, 0)
	pose = A.walk(A.phase_of(tr.x), clampf(tr.y / 0.95, 0.0, 1.0), 0.03)
	face = {"browIn": 0.2, "eyeClose": 0.2}
	cam_at(W(0, 1.75, lerpf(9.5, 8.3, lt / 3.4)), W(0, 2.3, 0), 40, 0, 0.003)
	stage.lights({
		"hemi": [C(0xffe0b0), C(0x3a2810), 0.9],
		"key": L(Vector3(0, 3.6, -5.5), Vector3(0, 1, 2), 0xfff0d0, 45, 0.8),
		"fill": L(Vector3(0, 4, 8), Vector3(0, 1.5, 0), 0xffd090, 25, 0.7),
		"pts": [[W(-4, 2, 4), C(0xff8a3a), 10.0], [W(4, 2, 4), C(0xff8a3a), 10.0]],
	})
	(stage.active as EfetivadoSetGold).set_rays(0.12)
	flares.append([W(0, 2.2, -1.5), 0.3, C(0xfff0d0), 0.6])
	blobs = 0.45
	_storm(z, 0.8, Vector2(0.1, -0.03), 0.55)


func _s05(lt: float) -> void:
	_look_gold(0.045, 0.85, 0.16)
	var tr := _gold_walk(vt)
	var z := -3.6 + tr.x
	place(0, 0, z, 0)
	pose = A.walk(A.phase_of(tr.x), clampf(tr.y / 0.95, 0.0, 1.0), lerpf(0.05, 0.1, lt / 3.5), 0.8)
	face = {"smile": -0.1, "browIn": 0.35, "eyeClose": 0.3, "lookY": 0.05}
	wind = Vector3(0, 0, -lerpf(0.35, 0.6, lt / 3.5))
	cam_at(W(0.05, 1.42, z + 2.75 - 0.25 * (lt / 3.5)), W(0, 1.32, z), 34, 0, 0.006)
	stage.lights({
		"hemi": [C(0xffe0b0), C(0x3a2810), 0.8],
		"key": L(Vector3(0.8, 3.6, z + 4), Vector3(0, 1.2, z), 0xffe2b8, 35, 0.6),
		"rim": L(Vector3(0, 3, z - 4), Vector3(0, 1.3, z), 0xfff0d0, 45, 0.7),
		"fill": L(Vector3(-2.5, 1.5, z + 2), Vector3(0, 1.2, z), 0xffc890, 10, 0.7),
		"pts": [[W(-4, 2, z), C(0xff8a3a), 8.0], [W(4, 2, z), C(0xff8a3a), 8.0]],
	})
	stage.fx.update_ribbons(vt, W(0, 0, z), Vector3(0, 0.15, -1), 0.55 * A.sr(vt, 15.8, 16.4))
	(stage.active as EfetivadoSetGold).set_rays(0.06)
	flares.append([W(0, 2.2, -1.5), 0.18, C(0xfff0d0), 0.5])
	blobs = 0.35
	_storm(z, 1.0, Vector2(0.15, -0.05), 0.6, 0.15)


func _s06(lt: float) -> void:
	_look_gold(0.05, 0.9, 0.14)
	var tr := _gold_walk(vt)
	var z := -3.6 + tr.x
	place(0, 0, z, 0)
	var pr := _outfit_p(vt)
	pose = A.add(A.walk(A.phase_of(tr.x), clampf(tr.y / 0.95, 0.0, 1.0), 0.15 - 0.06 * A.sr(vt, 26.0, 28.5), 0.6), {"head": Vector3(0.08 - 0.1 * pr, 0, 0)})
	face = {"smile": -0.15 + 0.15 * pr, "browIn": 0.4, "eyeClose": 0.32}
	wind = Vector3(0, 0.05, -0.65)
	cam_at(W(-5.4, 1.2, z - 0.15 + lt * 0.03), W(0, 1.05, z + 0.35), 30, 0, 0.008)
	stage.lights({
		"hemi": [C(0xffe0b0), C(0x3a2810), 0.85],
		"key": L(Vector3(2, 4, z + 8), Vector3(0, 1, z), 0xffe0b0, 70, 0.6),
		"fill": L(Vector3(-4, 2.5, z), Vector3(0, 1.1, z), 0xffc890, 14, 0.7),
		"rim": L(Vector3(3, 2, z - 3), Vector3(0, 1.2, z), 0xff9a50, 25, 0.7),
		"pts": [[W(4.8, 2.1, z + 1), C(0xff8a3a), 12.0], [W(4.8, 0.5, z - 3), C(0xff8a3a), 8.0], [W(0, 1.4, z + 0.3), C(0x9dffc0), 3.0 * sin(pr * PI)]],
	})
	var rib := 0.25 + 0.75 * maxf(A.pulse(vt, 18.9, 19.2, 19.7, 20.4), maxf(A.pulse(vt, 23.3, 23.7, 24.3, 24.9) * 0.85, A.pulse(vt, 26.7, 27.0, 27.4, 27.9) * 0.6))
	stage.fx.update_ribbons(vt, W(0, 0, z), Vector3(0, 0.1, -1), rib)
	(stage.active.obj["rail_near"] as Node3D).visible = false
	(stage.active.obj["lamps_l"] as Node3D).visible = false
	_storm(z, 1.0, Vector2(-1.0, 0.02), 0.75, 0.55)


func _s07(lt: float) -> void:
	_look_gold(0.06)
	var tr := _gold_walk(vt)
	var z := -3.6 + tr.x
	place(0, 0, z, 0)
	var p := A.blend(A.walk(A.phase_of(tr.x), clampf(tr.y / 0.95, 0.0, 1.0), 0.06), A.add(A.IDLE, A.breathe(vt)), A.sr(vt, 28.8, 29.4))
	p = A.add(p, {"head": Vector3(-0.06 * A.sr(vt, 30.3, 30.9), 0, 0), "neck": Vector3(-0.03, 0, 0)})
	pose = A.blend(p, A.ARMS_OUT_UP, A.sr(vt, 30.7, 31.6) * 0.3)
	# já efetivado: sério, maxilar travado, olhos apertados contra a tempestade
	face = {"browIn": 0.45, "eyeClose": 0.1, "lookY": 0.06, "squint": 0.28, "press": 0.55}
	# o prendedor e o crachá dourados brilham: o momento dos chifres na referência
	stage.character.set_glint(4.0 * A.pulse(vt, 30.0, 30.5, 30.9, 31.4))
	blur = 1.0 - A.sr(vt, 28.8, 29.6)
	flash = 0.35 * (1.0 - A.sr(vt, 28.8, 29.5))
	cam_at(W(0, 1.62, z + lerpf(2.1, 1.85, lt / 2.2)), W(0, 1.62, z), 30, 0, 0.0025)
	_gold_portrait_lights(z)
	if vt > 30.75:
		_hand_glow(0.35, C(0x8dffb0))
	_storm(z, 0.6, Vector2(0.1, -0.04), 0.5)


func _s08(lt: float) -> void:
	_look_gold(0.06)
	var z := GOLD_STOP
	place(0, 0, z, 0)
	pose = A.add(A.blend(A.blend(A.IDLE, A.ARMS_OUT_UP, 0.3), A.ARMS_OUT_UP, A.sr(vt, 31.0, 31.9)), A.tremble(vt, 0.006))
	face = {"browIn": 0.5, "open": 0.12, "eyeClose": 0.2, "lookY": 0.05}
	cam_at(W(0, 1.7, z + lerpf(2.7, 2.45, lt / 3.4)), W(0, 1.75, z), 38, 0, 0.003)
	var g := A.sr(vt, 32.9, 34.3)
	_gold_portrait_lights(z, [[_hand("L"), C(0x6dff8e), 6.0 * g], [_hand("R"), C(0x6dff8e), 6.0 * g]])
	_hand_glow(0.2 + g * 1.1, C(0x8dffa8))
	_storm(z, 0.6, Vector2(0.1, -0.04), 0.5)


func _s09(lt: float) -> void:
	look({"bg": C(0xe8cf9c), "fog": [C(0xd8b880), 0.03], "exposure": 0.95, "bloom": Vector3(0.75, 0.7, 0.8), "tint": Vector3(1.06, 1.0, 0.88), "lift": Vector3(0.03, 0.02, 0.0), "sat": 0.85, "contrast": 1.15, "vignette": 0.5, "aberr": 0.004})
	var z := GOLD_STOP
	place(0, 0, z, 0)
	EfetivadoSet.fog_opacity(stage.active.obj["fog"], 0.08)
	pose = A.add(A.blend(A.ARMS_OUT_UP, A.ARMS_UP_HOLD, A.sr(vt, 34.4, 34.8)), A.tremble(vt, 0.01))
	face = {"browIn": 0.7, "open": 0.5, "eyeClose": 0.3}
	var back := lerpf(0.7, 1.9, A.smooth((vt - 34.4) / 0.6)) if vt < 35.0 else lerpf(1.9, 2.1, (vt - 35.0) / 2.3)
	cam_at(W(0.28, lerpf(1.55, 1.45, A.sr(vt, 34.4, 35.0)), z - back), W(0, 2.0, z + 8), 50, 0, 0.006)
	stage.lights({
		"hemi": [C(0x5a4020), C(0x0a0602), 0.12],
		"rim": L(Vector3(1.2, 3, z + 5), Vector3(0, 1.5, z), 0xfff0c8, 90, 0.7),
		"rim2": L(Vector3(-1.5, 1, z + 4), Vector3(0, 1.6, z), 0xffd890, 40, 0.6),
	})
	var gold := stage.active as EfetivadoSetGold
	gold.set_streaks(vt, 0.8)
	gold.set_threads(0.9)
	_hand_glow(1.2, C(0xfff0c0))
	flares.append([W(0, 3.0, 40), 1.4, C(0xfff0c8), 1.0])
	_storm(z, 0.5, Vector2(0.2, 0.0), 0.15)


func _s10(lt: float) -> void:
	look({"bg": C(0xb8925e), "fog": [C(0xc29d68), 0.04], "exposure": 0.78, "bloom": Vector3(0.45, 0.6, 0.82), "tint": Vector3(1.04, 1.0, 0.9), "lift": Vector3(0.01, 0.008, 0.0), "sat": 0.95, "contrast": 1.16, "vignette": 0.55, "aberr": lerpf(0.003, 0.008, lt / 4.6)})
	EfetivadoSet.fog_opacity(stage.active.obj["fog"], 0.1)
	var z := GOLD_STOP
	place(0, 0, z, 0)
	var p := A.add(A.add(A.blend(A.ARMS_UP_HOLD, A.ARMS_WIDE, A.sr(vt, 37.3, 37.6)), A.tremble(vt, 0.012)), {"head": Vector3(0.05, sin(vt * 17.0) * 0.02, sin(vt * 21.0) * 0.025)})
	pose = p
	face = {"open": A.track([[37.3, 0.6], [37.6, 0.95], [41.9, 1.0]], vt), "browIn": 0.9, "browUp": -0.3, "eyeClose": 0.42, "smile": -0.35, "squint": 0.45}
	cam_at(W(0, 1.74, z + 1.05), W(0, 1.72, z), 36, 0, lerpf(0.004, 0.016, lt / 4.6))
	var surge := 0.5 + 0.5 * maxf(A.pulse(vt, 39.2, 39.5, 39.9, 40.3), A.pulse(vt, 40.7, 41.0, 41.5, 41.9))
	_gold_portrait_lights(z, [[_hand("L"), C(0x6dff8e), 5.0 * surge], [_hand("R"), C(0x9d7dff), 3.0 * surge]])
	_hand_glow(1.2 * surge, C(0x8dffa8))
	stage.fx.update_ribbons(vt, W(0, 0, z + 0.4), Vector3(1, 0.4, 0), 0.35 * surge)
	(stage.active as EfetivadoSetGold).set_threads(0.4 * surge)
	_storm(z, 0.7, Vector2(0.15, 0.0), 0.5)


func _s11(lt: float) -> void:
	look({"bg": C(0xe8cf9c), "fog": [C(0xd8b880), 0.03], "exposure": 1.0, "bloom": Vector3(0.9, 0.8, 0.75), "tint": Vector3(1.05, 1, 0.9), "sat": 0.8, "contrast": 1.15, "vignette": 0.4})
	var z := GOLD_STOP
	place(0, 0, z, 0)
	EfetivadoSet.fog_opacity(stage.active.obj["fog"], 0.08)
	pose = A.add(A.ARMS_WIDE, A.tremble(vt, 0.012))
	face = {"open": 1.0, "browIn": 0.9, "eyeClose": 0.4}
	cam_at(W(0.55, 0.95, z - 1.5), W(-0.25, 2.6, z + 4), 55, 0.42, 0.012)
	stage.lights({"hemi": [C(0x5a4020), C(0x0a0602), 0.1], "rim": L(Vector3(1, 3, z + 6), Vector3(0, 1.5, z), 0xfff0c8, 90, 0.8)})
	(stage.active as EfetivadoSetGold).set_threads(1.0)
	flares.append([W(0, 3.0, 40), 1.6, C(0xfff0c8), 1.0])
	flash = pow(A.sr(vt, 42.3, 42.98), 1.6)
	_storm(z, 0.5, Vector2(0.2, 0.0), 0.15)


func _s12(lt: float) -> void:
	dof = false
	_look_gold(0.012, 0.75, 0.05)
	place(0, 0, GOLD_STOP, 0)
	pose = A.ARMS_WIDE
	face = {"open": 1.0, "browIn": 0.9}
	cam_at(W(0, 5.5, 3.5), W(0, 3.2, 44), 42, 0, 0.01)
	var burst: MeshInstance3D = stage.active.obj["burst"]
	EfetivadoSet.set_glow(burst, 1.0)
	burst.scale = Vector3.ONE * lerpf(10.0, 60.0, lt / 0.4)
	flash = 1.0 - A.sr(vt, 43.0, 43.12) * 0.75
	stage.lights({"hemi": [C(0xfff0d0), C(0x3a2810), 1.2], "rim": L(Vector3(0, 6, 40), Vector3(0, 1, GOLD_STOP), 0xfff0c8, 200, 0.5)})


# ---------------------------------------------------------------- 13-24: o vazio das linhas

func _s13(lt: float) -> void:
	dof = false
	var w := A.sr(vt, 44.5, 48.3)
	look({"bg": C(0xd9b47e).lerp(C(0x173236), w), "fog": [C(0xd8b483).lerp(C(0x163236), w), lerpf(0.012, 0.02, w)], "exposure": 1.2, "bloom": Vector3(0.9, 0.7, 0.6), "tint": Vector3(lerpf(1.08, 0.95, w), 1, lerpf(0.85, 1.0, w)), "lift": Vector3(0.03 * (1 - w), 0.02 * (1 - w), 0), "sat": 0.8, "contrast": 1.05, "vignette": 0.45,
		"sky": [C(0xe2bf88).lerp(C(0x1f4446), w), C(0x9a6e40).lerp(C(0x28305c), w), 0.7, Vector3(-0.6, 0.7, 0.4), C(0xfff6e0), 1.6 * (1.0 - w)]})
	char_visible = false
	var o: Dictionary = stage.active.obj
	(o["near_ropes"] as Node3D).visible = false
	(o["spire"] as Node3D).visible = true
	EfetivadoSet.set_glow(o["after"], lerpf(1.0, 0.35, w))
	cam_at(W(0.05, 0.75, 1.2 - lt * 0.05), W(-1.5 + lt * 0.2, 12, 14), 62, 0, 0.002)
	flash = 1.0 - A.sr(vt, 43.4, 45.6)
	stage.lights({"hemi": [C(0xfff0d8), C(0x1a2a2a), 1.2 * (1 - w) + 0.3], "key": L(Vector3(-6, 10, 8), Vector3(0, 0, 6), 0xffd8a0, 60 * (1 - w) + 5, 0.8)})


func _s14(lt: float) -> void:
	(stage.active.obj["fg_roots"] as Node3D).visible = true
	_look_cable()
	place(0, 0, 2, 0)
	var up := A.sr(vt, 50.8, 52.0)
	var lifted := A.add(A.BOWED, {"head": Vector3(-0.25, 0.1, 0), "neck": Vector3(-0.1, 0, 0)})
	pose = A.add(A.blend(A.BOWED, lifted, up), {"chest": Vector3(sin(vt * 2.6) * 0.03, 0, 0), "spine": Vector3(sin(vt * 2.6) * 0.015, 0, 0)})
	face = {"eyeClose": lerpf(0.65, 0.3, up), "open": 0.12 + maxf(0.0, sin(vt * 2.6)) * 0.1, "browIn": -0.2, "browUp": 0.1, "lookY": -0.3}
	cam_at(W(-0.5, 1.86, 2.98 + lt * 0.02), W(0.0, 1.42, 2.15), 42, 0, 0.002)
	stage.lights({
		"hemi": [C(0x3a6a6c), C(0x050a0a), 0.45],
		"key": L(Vector3(-2, 4, 3.5), Vector3(0, 1.2, 2), 0x6fbfc0, 22),
		"rim": L(Vector3(2, 2.2, 0.5), Vector3(0, 1.4, 2), 0x9fe8ff, 10),
		"pts": [[W(0.8, 0.15, 3), C(0xffd9a0), 0.6]],
	})


func _s15(lt: float) -> void:
	(stage.active.obj["fg_roots"] as Node3D).visible = true
	_look_cable(0.05)
	place(0, 0, 2, 0)
	pose = A.add(A.blend(A.BOWED, A.IDLE, A.sr(vt, 52.0, 53.0)), A.breathe(vt, 1.5))
	face = {"eyeClose": 0.2}
	cam_at(W(0.15, 1.35, lerpf(-3.2, -3.0, lt / 2.0)), W(0, 1.6, 3), 38, 0, 0.0015)
	stage.lights({"hemi": [C(0x3a6a6c), C(0x050a0a), 0.35], "rim": L(Vector3(0, 3, 7), Vector3(0, 1.6, 2), 0x7fd0d0, 40), "key": L(Vector3(-3, 5, -2), Vector3(0, 1, 2), 0x4f9fa0, 10)})


func _s16(lt: float) -> void:
	(stage.active.obj["fg_roots"] as Node3D).visible = true
	_look_cable()
	place(0, 0, 2, 0)
	var p := A.add(A.IDLE, A.breathe(vt))
	p = A.add(p, {"head": Vector3(0, A.track([[54.5, 0.0], [55.2, 0.35], [55.9, -0.25], [56.4, 0.0]], vt), 0)})
	p = A.layer(p, A.REACH_FORWARD_R, A.sr(vt, 56.0, 56.9), A.ARM_R + ["chest", "head"])
	p = A.layer(p, A.merged(A.REACH_FORWARD_R, {"curlR": 1.0}), A.sr(vt, 56.9, 57.1), ["curlR"])
	p = A.layer(p, A.HOLD_CABLE_R, A.sr(vt, 57.2, 58.4), A.ARM_R)
	pose = A.layer(p, A.HOLD_CABLE_HIGH_R, A.sr(vt, 59.0, 60.2), A.ARM_R)
	var lit := A.sr(vt, 59.0, 59.8)
	face = {"smile": 0.08 + 0.25 * lit, "browUp": 0.2 + 0.1 * lit, "eyeClose": 0.14, "lookX": A.track([[54.5, 0.0], [55.2, 0.4], [55.9, -0.3], [56.4, -0.1]], vt) - 0.25 * lit, "lookY": 0.35 * lit}
	stage.character.apply_pose(pose)
	var hand := _hand("R")
	var grab := A.sr(vt, 56.8, 57.05)
	var dangle := W(0.18 + sin(vt * 0.9) * 0.05, 1.25, 2.62)
	var end := dangle.lerp(hand, grab)
	stage.fx.set_cable(0, [W(-1.1, -0.3, 3.5), W(-0.6, 0.35, 3.05), end, end + Vector3(0.3, 0.9, 0.15), W(0.95, 3.1, 2.7), W(1.4, 8, 4.5), W(1.8, 18, 7)], 59.0, 72, 2.0 / 6.0)
	cam_at(W(0.05, lerpf(1.25, 1.3, lt / 8.0), lerpf(4.3, 4.0, lt / 8.0)), W(0, 1.5, 2), 38, 0, 0.003)
	fade = 0.6 * (1.0 - A.sr(vt, 54.0, 54.7))
	stage.lights({
		"hemi": [C(0x3a6a6c), C(0x050a0a), 0.45],
		"key": L(Vector3(1.2, 2.6, 4.5), Vector3(0, 1.6, 2), 0x8fcfd0, 30, 0.5),
		"rim": L(Vector3(0, 3, -2), Vector3(0, 1.6, 2), 0x7fd0d0, 30),
		"pts": [[hand, C(0x6dff8e), 2.0 * lit]],
	})


func _s17(lt: float) -> void:
	(stage.active.obj["fg_roots"] as Node3D).visible = true
	_look_cable()
	var tr := A.travel(vt, 62.0, 69.5, 5.5, 0.7, 0.7)
	var z := 2.0 + tr.x
	place(0, 0, z, 0)
	var p := A.walk(A.phase_of(tr.x), clampf(tr.y / 0.8, 0.0, 1.0) * 0.85, 0.0, 0.4)
	p = A.layer(p, A.HOLD_CABLE_HIGH_R, 1.0 - A.sr(vt, 63.2, 63.8), A.ARM_R)
	p = A.layer(p, A.REACH_FORWARD_R, A.pulse(vt, 63.6, 64.0, 64.2, 64.5), A.ARM_R)
	p = A.layer(p, A.HOLD_CABLE_HIGH_R, A.sr(vt, 64.3, 64.9), A.ARM_R)
	p = A.layer(p, A.HOLD_CABLE_L, A.sr(vt, 65.9, 66.4), A.ARM_L)
	pose = A.layer(p, A.PULL_WIDE, A.pulse(vt, 66.4, 66.9, 67.8, 68.3), A.ARMS)
	face = {"smile": 0.22, "browIn": 0.12, "eyeClose": 0.12, "lookY": 0.2}
	stage.character.apply_pose(pose)
	var hr := _hand("R")
	var hl := _hand("L")
	if vt < 64.0:
		var e := hr.lerp(W(0.9, 4, z + 1.5), A.sr(vt, 63.2, 64.0))
		stage.fx.set_cable(0, [e + Vector3(-0.5, -1.4, 0.4), e + Vector3(-0.2, -0.6, 0.2), e, e + Vector3(0.1, 2.5, 0.3), W(0.6, 8, 4.5), W(1.2, 18, 7)], 59.0, 60, 2.0 / 5.0)
	var e2 := W(0.35, 1.3, z + 0.55).lerp(hr, A.sr(vt, 63.9, 64.2))
	stage.fx.set_cable(1, [e2 + Vector3(-0.3, -1.3, 0.5), e2 + Vector3(-0.1, -0.6, 0.25), e2, e2 + Vector3(0.3, 2, 0.6), W(2.0, 9, z + 3), W(3.5, 20, z + 6)], 64.6, 60, 2.0 / 5.0)
	var e3 := W(-0.4, 1.25, z + 0.5).lerp(hl, A.sr(vt, 65.9, 66.3))
	stage.fx.set_cable(2, [e3 + Vector3(0.35, -1.3, 0.5), e3 + Vector3(0.1, -0.6, 0.25), e3, e3 + Vector3(-0.3, 2, 0.5), W(-2.2, 9, z + 2.5), W(-3.5, 20, z + 5)], 66.7, 60, 2.0 / 5.0)
	cam_at(W(-0.75, 1.45, z + 2.4), W(0, 1.45, z), 40, 0, 0.004)
	stage.lights({
		"hemi": [C(0x3a6a6c), C(0x050a0a), 0.35],
		"key": L(Vector3(1.5, 4, z + 5), Vector3(0, 1.4, z), 0x7fbfc0, 14),
		"rim": L(Vector3(0, 3, z - 4), Vector3(0, 1.6, z), 0x7fd0d0, 25),
		"pts": [[hr, C(0x6dff8e), 1.5], [hl, C(0x6dff8e), 1.5 * A.sr(vt, 66.6, 67.0)]],
	})


func _s18(lt: float) -> void:
	dof = false
	_look_cable(0.04)
	var tr := A.travel(vt, 69.5, 77.0, 3.5, 0.5, 0.5)
	place(0, 0, 7.5 + tr.x, 0)
	pose = A.walk(A.phase_of(tr.x), 0.6)
	if vt < 73.2:
		cam_at(W(1.1, 0.35, 10 + lt * 0.2), W(8, lerpf(3, 6, lt / 3.7), 16 + lt * 2), 52, 0, 0.003)
	else:
		cam_at(W(0.2, 0.55, 12 + (vt - 73.2) * 0.3), W(0, 3, 60), 46, 0, 0.003)
	var pil := A.sr(vt, 74.6, 76.5)
	(stage.active as EfetivadoSetCable).pillar_on(1.2 * pil)
	stage.lights({"hemi": [C(0x2a5a5c), C(0x050a0a), 0.3], "key": L(Vector3(0, 8, 30), Vector3(0, 0, 10), 0x6dff8e, 30 * pil, 0.8)})
	var sp := stage.fx.green_sparks
	sp.position = W(0, 3, 22)
	sp.emission_box_extents = Vector3(8, 3, 8)
	sp.emitting = true
	stage.active.set_pulses(1.0)
	var dash := stage.fx.dashes
	dash.position = stage.camera.global_position + (-stage.camera.global_transform.basis.z) * 7.0
	dash.emitting = true


func _s19(lt: float) -> void:
	_look_cable(0.035, 1.15)
	var tr := A.travel(vt, 77.0, 86.5, 5.5, 0.4, 0.4)
	var z := 46.0 + tr.x
	place(0, 0, z, 0)
	pose = A.add(A.walk(A.phase_of(tr.x), 0.55), {"head": Vector3(-0.1, 0, 0)})
	face = {"browUp": 0.3, "open": 0.08, "lookY": 0.3, "eyeClose": 0.1}
	cam_at(W(-0.7, 1.76, z - 1.6), W(0.42, 1.72, z + 3.27), 30, 0, 0.002)
	(stage.active as EfetivadoSetCable).pillar_on(1.0)
	stage.lights({"hemi": [C(0x2a5a5c), C(0x050a0a), 0.25], "rim": L(Vector3(0.5, 4, z + 9), Vector3(0, 1.6, z), 0x7dffa0, 70, 0.5), "fill": L(Vector3(-3, 2, z - 2), Vector3(0, 1.6, z), 0x3a8a8a, 6)})


func _s20(lt: float) -> void:
	_look_cable(0.04)
	var tr := A.travel(vt, 77.0, 86.5, 5.5, 0.4, 0.4)
	var z := 46.0 + tr.x
	place(0, 0, z, 0)
	pose = A.walk(A.phase_of(tr.x), 0.75)
	cam_at(W(-1.25, 0.14, z - 0.2), W(0, 0.1, z + 0.5), 36, 0, 0.003)
	(stage.active as EfetivadoSetCable).pillar_on(0.8)
	stage.lights({"hemi": [C(0x2a5a5c), C(0x050a0a), 0.5], "key": L(Vector3(-1.5, 2.5, z + 3), Vector3(0, 0.3, z), 0x7dffa0, 40), "fill": L(Vector3(-2, 0.6, z - 1), Vector3(0, 0.3, z), 0x8fd0d0, 15, 0.7), "pts": [[W(1.2, -0.2, z + 1), C(0xff7a30), 6.0], [W(-1.2, -0.2, z - 1.5), C(0xff7a30), 4.0]]})


func _s21(lt: float) -> void:
	dof = false
	_look_cable(0.025)
	(stage.active.obj["frame"] as Node3D).visible = true
	var tr := A.travel(vt, 86.5, 89.5, 2.0, 0.3, 0.3)
	place(0, 0, 52 + tr.x, 0)
	pose = A.walk(A.phase_of(tr.x), 0.7)
	cam_at(W(0, 2.0, 23.2 + lt * 0.1), W(0, 1.7, 62), 40, 0, 0.0015)
	(stage.active as EfetivadoSetCable).pillar_on(1.0)
	fade = 0.5 * (1.0 - A.sr(vt, 86.5, 87.0))
	stage.lights({"hemi": [C(0x2a5a5c), C(0x050a0a), 0.3], "key": L(Vector3(0, 6, 70), Vector3(0, 0, 40), 0x6dff8e, 120, 0.4)})


func _s22(lt: float) -> void:
	dof = false
	look({"bg": C(0x07121a), "fog": [C(0x0e1e2a), 0.035], "exposure": 0.95, "bloom": Vector3(0.6, 0.6, 0.8), "tint": Vector3(0.9, 0.98, 1.06), "lift": Vector3(0.008, 0.012, 0.02), "sat": 0.9, "contrast": 1.05, "vignette": 0.5,
		"sky": [C(0x1a2c4c), C(0x2e2152), 0.7, Vector3(0, 0.2, 1), C(0x2a6a5a), 0.25]})
	place(0, 0, 54.5, 0)
	pose = A.add(A.IDLE, {"head": Vector3(-0.15, 0, 0)})
	face = {"lookY": 0.4}
	cam_at(W(0, 1.0, 36), W(0, 2.2, 62), 38, 0, 0.004 * (1.0 - A.sr(vt, 89.6, 91.0)))
	var f := 1.0 - A.sr(vt, 89.6, 90.8)
	var cf: MeshInstance3D = stage.active.obj["core_flash"]
	EfetivadoSet.set_glow(cf, f)
	cf.scale = Vector3.ONE * lerpf(30.0, 16.0, A.sr(vt, 89.5, 90.5))
	(stage.active as EfetivadoSetCable).pillar_on(lerpf(0.15, 1.2, f))
	flash = 0.55 * f
	flash_color = C(0xc8ffd8)
	stage.lights({"hemi": [C(0x2a5a5c), C(0x050a0a), 0.3], "key": L(Vector3(0, 6, 66), Vector3(0, 0, 50), 0x9dffb0, 200 * f + 10, 0.5)})


func _s23(lt: float) -> void:
	dof = false
	look({"bg": C(0x0c2a22), "fog": [C(0x17463a), 0.04], "exposure": 1.05, "bloom": Vector3(0.75, 0.7, 0.75), "tint": Vector3(0.88, 1.06, 0.98), "lift": Vector3(0.006, 0.02, 0.014), "sat": 0.95, "contrast": 1.05, "vignette": 0.55,
		"sky": [C(0x2a6a4c), C(0x1f3f4f), 0.6, Vector3(0, 0.3, 1), C(0x4fd080), 0.5]})
	char_visible = false
	var a := lt * 1.6 + sin(lt * 3.0) * 0.4
	var c := W(cos(a) * 3, 3 + sin(lt * 2.0) * 1.5, 48 + sin(a) * 3)
	cam_at(c, W(cos(a + 1.8) * 10, 12 + sin(lt * 1.3) * 4, 52 + sin(a + 1.8) * 10), 55, sin(lt * 2.2) * 0.25, 0.02)
	(stage.active as EfetivadoSetCable).pillar_on(0.4)
	var sp := stage.fx.green_sparks
	sp.position = c
	sp.emission_box_extents = Vector3(6, 5, 6)
	sp.emitting = true
	stage.active.set_pulses(0.7)
	stage.fx.dashes.position = c
	stage.fx.dashes.emitting = true
	stage.lights({"hemi": [C(0x2a5a5c), C(0x050a0a), 0.3]})
	# as linhas que ele acordou chicoteiam em volta da câmera, cheias de energia
	stage.fx.whip = 0.9
	for k in range(3):
		var b := a + 2.1 * k + 0.6
		var base := W(cos(b) * 5.0, -0.5, 48 + sin(b) * 5.0)
		stage.fx.set_cable(k, [base, base + Vector3(sin(b) * 1.5, 4.0, -cos(b) * 1.5), W(cos(b + 0.7) * 7.0, 11.0, 50 + sin(b + 0.7) * 7.0), W(cos(b + 1.2) * 12.0, 24.0, 52 + sin(b + 1.2) * 12.0)], 60.0, 70, 0.0, 0.05)


func _s24(lt: float) -> void:
	# sem as raízes da frente: elas tampavam o rosto dele neste plano
	(stage.active.obj["fg_roots"] as Node3D).visible = false
	_look_cable(0.03, 1.1)
	var z := 56.0
	place(0, 0, z, -0.25)
	var p := A.add(A.IDLE, A.breathe(vt))
	p = A.layer(p, {"armL": Vector3(-0.55, 0, 0.45), "foreL": Vector3(-0.3, 0, 0), "curlL": 0.2, "spreadL": 0.6, "chest": Vector3(0.15, 0.15, 0), "head": Vector3(0.25, 0.2, 0)}, A.pulse(vt, 96.5, 97.0, 97.4, 97.8), A.ARM_L + ["chest", "head"])
	p = A.layer(p, A.merged(A.HOLD_CABLE_L, {"armL": Vector3(-0.55, 0, 0.35)}), A.sr(vt, 97.4, 97.9), A.ARM_L)
	p = A.layer(p, {"armR": Vector3(-0.95, 0, -0.2), "foreR": Vector3(-0.6, 0, 0), "curlR": 1.0}, A.sr(vt, 98.4, 99.0), A.ARM_R)
	var look_up := A.sr(vt, 99.9, 100.8)
	pose = A.add(p, {"head": Vector3(-0.35 * look_up, 0.1 * look_up, 0), "neck": Vector3(-0.12 * look_up, 0, 0)})
	face = {"smile": 0.22 * A.sr(vt, 100.0, 101.5), "browIn": 0.3, "eyeClose": 0.1, "lookY": lerpf(-0.2, 0.55, A.sr(vt, 99.8, 100.6)), "lookX": 0.1,
		"squint": 0.22, "press": 0.45 * (1.0 - A.sr(vt, 99.8, 100.6))}
	stage.character.apply_pose(pose)
	var hl := _hand("L")
	var hr := _hand("R")
	# cada linha que acende dá um tranco no braço dele
	stage.fx.whip = 0.32 * A.pulse(vt, 97.5, 97.8, 98.3, 99.2) + 0.28 * A.pulse(vt, 99.1, 99.4, 99.9, 100.7)
	stage.fx.set_cable(0, [hl + Vector3(0.2, -1.2, 0.3), hl + Vector3(0.05, -0.5, 0.15), hl, hl + Vector3(-0.5, 1.5, -0.6), W(-3, 8, z - 3), W(-5, 18, z - 7)], 97.7, 60, 2.0 / 5.0)
	stage.fx.set_cable(1, [hl + Vector3(-0.1, -1.4, 0.2), hl + Vector3(-0.05, -0.6, 0.1), hl + Vector3(0, 0.01, 0), hl + Vector3(-0.9, 1.4, -1.0), W(-3.5, 9, z - 4), W(-6, 20, z - 9)], 97.9, 60, 2.0 / 5.0)
	stage.fx.set_cable(2, [hr + Vector3(-0.2, -1.3, 0.3), hr + Vector3(-0.05, -0.55, 0.15), hr, hr + Vector3(0.4, 1.8, -0.6), W(2.5, 9, z - 3), W(5, 20, z - 7)], 99.3, 60, 2.0 / 5.0)
	cam_at(W(0.6, 1.62, z + 1.5), W(0.05, 1.62, z), 40, 0, 0.003)
	stage.lights({
		"hemi": [C(0x2a5a5c), C(0x050a0a), 0.3],
		"key": L(Vector3(-1.5, 3, z + 3), Vector3(0, 1.4, z), 0x7fbfc0, 10),
		"pts": [[hl, C(0x6dff8e), 2.0 * A.sr(vt, 97.7, 98.2)], [hr, C(0x6dff8e), 2.0 * A.sr(vt, 99.3, 99.8)]],
	})


# ---------------------------------------------------------------- 25-29: campo, degraus e trono

func _drag_cables(pos: Vector3) -> void:
	stage.character.apply_pose(pose)
	var hl := _hand("L")
	var hr := _hand("R")
	for i in range(4):
		var h := hr if i % 2 == 1 else hl
		var spread := (i - 1.5) * 1.6
		var g := W(pos.x + spread * 0.25, 0.08 + maxf(0.0, pos.y - 0.2), pos.z - 1.4)
		stage.fx.set_cable(i, [h, g, W(pos.x + spread * 1.5, 0.08, pos.z - 8), W(spread * 4, 0.08, -40)], 1e6, 40, 0.0, 0.045)


func _s25(lt: float) -> void:
	_look_end()
	var tr := A.travel(vt, 102.2, 112.0, 10.0, 0.6, 0.0)
	var k := tr.x / 10.0
	var pos := Vector3(lerpf(-2.2, 0, k), 0, lerpf(-16, -6.2, k))
	place(pos.x, 0, pos.z, atan2(2.2, 9.8))
	pose = A.layer(A.walk(A.phase_of(tr.x), 0.8, 0.14), {"armL": Vector3(0.45, 0, 0.35), "armR": Vector3(0.45, 0, -0.35), "foreL": Vector3(-0.2, 0, 0), "foreR": Vector3(-0.2, 0, 0), "curlL": 1.0, "curlR": 1.0}, 1.0, A.ARMS)
	face = {"browIn": 0.35, "eyeClose": 0.2}
	_drag_cables(pos)
	cam_at(W(4.2, 1.25, -5.5), W(lerpf(-1.6, 0, k), 1.0, lerpf(-14, -7.5, k)), 40, 0, 0.002)
	_end_lights(pos)


func _s26(lt: float) -> void:
	_look_end()
	var tr := A.travel(vt, 112.0, 114.4, 2.9, 0.0, 0.5)
	var z := -6.2 + tr.x
	var y := clampf((z + 5.1) / 2.1, 0.0, 1.0) * 0.9
	place(0, y, z, 0)
	pose = A.layer(A.walk(A.phase_of(tr.x), 0.85, 0.12), {"armL": Vector3(0.45, 0, 0.35), "armR": Vector3(0.45, 0, -0.35), "curlL": 1.0, "curlR": 1.0}, 1.0, A.ARMS)
	_drag_cables(Vector3(0, y, z))
	cam_at(W(0.3, 0.45 + lt * 0.08, z - 2.6), W(0, 1.6 + y, z + 3), 45, 0, 0.003)
	_end_lights(Vector3(0, y, z))


func _s27(lt: float) -> void:
	_look_end()
	# pelo lado direito do trono: (0,-3.3) -> (0.95,-0.4) -> (0.95,0.9)
	var tr := A.travel(vt, 114.4, 118.4, 4.2, 0.4, 0.8)
	var l1 := Vector2(0.95, 2.9).length()
	var x: float
	var z: float
	var yaw: float
	if tr.x < l1:
		var k := tr.x / l1
		x = lerpf(0, 0.95, k)
		z = lerpf(-3.3, -0.4, k)
		yaw = atan2(0.95, 2.9)
	else:
		var k := (tr.x - l1) / 1.3
		x = 0.95
		z = lerpf(-0.4, 0.9, clampf(k, 0.0, 1.0))
		yaw = lerpf(atan2(0.95, 2.9), 0.0, A.sr(k, 0.0, 0.4))
	place(x, 0.9, z, yaw)
	pose = A.walk(A.phase_of(tr.x), clampf(tr.y / 1.0, 0.0, 1.0) * 0.85)
	face = {"browIn": 0.15, "lookX": -0.3}
	cam_at(W(0.35, 2.3, 5.4), W(0, 1.95, -1.5), 40, 0, 0.002)
	_end_lights(Vector3(x, 0.9, z))
	# recorte frio nele, atrás do trono, para a silhueta não sumir no escuro
	EfetivadoStage.aim(stage.rim2, W(x - 1.5, 3.4, z - 3.0), W(x, 2.2, z), C(0x7fb8d0), 60 * EfetivadoStage.SPOT_K)


func _s28(lt: float) -> void:
	dof = false
	_look_end(1.7)
	# passa de lado na frente do trono e se vira para a câmera antes de sentar
	var tr := A.travel(vt, 118.4, 120.5, 0.95, 0.4, 0.5)
	var turn := A.track([[118.4, 0.0], [118.9, -1.3], [120.0, -1.3], [120.7, 0.0]], vt)
	place(lerpf(0.95, 0, tr.x / 0.95), 0.9, lerpf(0.9, 0.75, tr.x / 0.95), turn)
	var p := A.blend(A.add(A.IDLE, A.breathe(vt)), A.walk(A.phase_of(tr.x * 2.0), 0.6), clampf(tr.y / 0.5, 0.0, 1.0))
	pose = A.blend(p, A.SIT, A.sr(vt, 121.5, 123.0) * 0.4)
	cam_at(W(0, 3.2, 19), W(0, 2.6, 0), 34, 0, 0.0015)
	_end_lights(Vector3(0, 0.9, 0.75))
	EfetivadoStage.aim(stage.rim2, W(0, 6, 8), W(0, 4, -2), C(0x4f8fa8), 260 * EfetivadoStage.SPOT_K)
	stage.rim2.spot_angle = rad_to_deg(0.8)


func _s29(lt: float) -> void:
	_look_end(1.05)
	var s := A.sr(vt, 121.5, 123.0)
	place(0, 0.9, lerpf(0.75, 0.12, s), 0)
	# já sentado: as mãos agarram os braços da cadeira e o queixo sobe
	var grip := A.sr(vt, 124.2, 125.2)
	var chin := A.sr(vt, 126.2, 127.4)
	pose = A.add(A.blend(A.blend(A.add(A.IDLE, A.breathe(vt)), A.SIT, 0.4), A.SIT, s), {"head": Vector3(-0.08 * A.sr(vt, 129.5, 130.5) - 0.1 * chin, 0, 0), "chest": Vector3(-0.05 * chin, 0, 0)})
	pose = A.add(pose, {"curlL": 0.7 * grip, "curlR": 0.7 * grip})
	# calma de quem aceitou: fecha os olhos, respira e os abre acesos em verde
	var shut := A.pulse(vt, 127.2, 127.6, 128.0, 128.4)
	var glow := A.sr(vt, 128.0, 128.6)
	face = {"browIn": 0.1 + 0.1 * chin, "smile": 0.06 + 0.22 * A.sr(vt, 126.6, 127.4), "eyeClose": 0.14 + 0.8 * shut, "lookY": 0.05 * A.sr(vt, 129.5, 130.5) + 0.12 * chin, "squint": 0.1, "press": 0.2 * chin}
	stage.character.set_eye_glow(glow)
	var o: Dictionary = stage.active.obj
	(o["fan"] as Node3D).rotation.x = lerpf(-1.35, 0.0, A.sr(vt, 122.6, 125.8))
	var g := A.sr(vt, 129.6, 131.0)
	var cg: MeshInstance3D = o["chest_glow"]
	EfetivadoSet.set_glow(cg, g)
	cg.position = Vector3(0, 2.05, 0.15)
	var hero := lt > 3.8 and lt < 6.6
	if hero:
		# contra-plongée no rosto dele: o estagiário no trono do banco de dados
		var hk := (lt - 3.8) / 2.8
		cam_at(W(lerpf(0.32, 0.22, hk), lerpf(1.88, 1.92, hk), lerpf(1.35, 1.08, hk)), W(0.0, 2.08, 0.18), 30, 0, 0.0012)
	else:
		cam_at(W(0, lerpf(2.3, 2.2, lt / 9.0), lerpf(11.5, 8.5, A.smooth(lt / 9.0))), W(0, 2.1, 0), 38, 0, 0.002)
	var under := 0.25 + 0.6 * A.sr(vt, 126.0, 128.6)
	stage.lights({
		"hemi": [C(0x3a4a5a), C(0x050607), 0.4],
		"key": L(Vector3(-1.2, 4, 4) if hero else Vector3(0, 5, 5), Vector3(0, 1.8 if hero else 1.4, 0), 0x9fb8c8, 22 if hero else 30, 0.5),
		"rim": L(Vector3(0, 4, -3), Vector3(0, 1.6, 0), 0x7dffa0, 70 * g + 6 + 30 * under * (1.0 if hero else 0.0)),
		"rim2": L(Vector3(1.6, 2.6, -1.2), Vector3(0, 2.0, 0.1), 0x7dffa0, 24 * under) if hero else L(Vector3(0, 6, 8), Vector3(0, 4, -2), 0x4f8fa8, 0.0),
		"pts": [[W(0, 2.0, 0.6), C(0x7dffa0), 12.0 * g + 0.8 * glow], [W(0.0, 1.35, 0.9), C(0x7dffa0), 1.1 * under]],
	})
	if g > 0.1:
		stage.fx.chest_magic.position = W(0, 2.0, 0.2)
		stage.fx.chest_magic.emitting = true


# ---------------------------------------------------------------- 30-31: explosão verde e a árvore

func _s30(lt: float) -> void:
	dof = false
	look({"bg": C(0x06180a), "fog": [C(0x0e3a1a), 0.002], "exposure": 0.85, "bloom": Vector3(0.8, 0.7, 0.7), "tint": Vector3(0.9, 1.08, 0.85), "lift": Vector3(0.0, 0.02, 0.0), "sat": 1.1, "contrast": 1.15, "vignette": 0.5, "aberr": 0.006})
	char_visible = false
	(stage.active.obj["tunnel"] as MeshInstance3D).material_override.set_shader_parameter("opacity", 0.55)
	cam_at(W(sin(lt * 2.0) * 0.3, 40, 60 - lt * 22), W(0, 40, -100), 70, lt * 0.2, 0.01)
	flash = 1.0 - A.sr(vt, 131.0, 131.4)
	flash_color = C(0xe8ffd8)
	stage.lights({"hemi": [C(0x8dff9a), C(0x0a2a10), 1.0]})


func _s31(lt: float) -> void:
	dof = false
	var w := A.sr(vt, 136.5, 145.0)
	look({"bg": C(0x0e3a1a).lerp(C(0x07121a), w), "fog": [C(0x1f5a30).lerp(C(0x0d2230), w), lerpf(0.015, 0.006, w)], "exposure": 0.95, "bloom": Vector3(0.7, 0.7, 0.75), "tint": Vector3(0.92, 1.05, 0.95), "sat": 1.05, "contrast": 1.08, "vignette": 0.45,
		"sky": [C(0x24604a), C(0x4a3478), 0.65, Vector3(0, 0.5, -1), C(0x3fbf7a), 0.3]})
	char_visible = false
	var o: Dictionary = stage.active.obj
	(o["tunnel"] as MeshInstance3D).material_override.set_shader_parameter("opacity", 1.0 - A.sr(vt, 136.5, 137.5))
	((stage.active as EfetivadoSetTree).sparkles.material_override as ShaderMaterial).set_shader_parameter("opacity", A.sr(vt, 139.5, 144.0))
	var k := A.smooth(A.range01(vt, 136.5, 145.5))
	cam_at(W(lerpf(5, 0, k), lerpf(3, 13, k), lerpf(-24, 22, pow(k, 0.85))), W(0, lerpf(4, 15, k), -40), lerpf(62, 55, k), 0, 0.002)
	fade = A.sr(vt, 145.6, 146.4)
	stage.lights({"hemi": [C(0x8dff9a), C(0x0a1a20), 0.8]})


# ---------------------------------------------------------------- tela

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW_SIZE), INK)


## Brilhos aditivos por cima do 3D: flares anamórficos e manchas de arco-íris na lente.
func _draw_flares() -> void:
	if not is_active or stage == null:
		return
	if in_title:
		# a carta EFETIVADO: um risco de luz dourada atravessa o título, como um reflexo de lente
		var tt := title_elapsed
		var sweep := clampf((tt - 0.9) / 1.1, 0.0, 1.0)
		if sweep > 0.0 and sweep < 1.0:
			var sx := lerpf(360.0, 920.0, sweep)
			var k := sin(sweep * PI)
			glow_layer.draw_texture_rect(_halo, Rect2(sx - 70.0, 330.0 - 70.0, 140.0, 140.0), false, Color(GOLD, 0.55 * k))
			glow_layer.draw_texture_rect(_streak, Rect2(sx - 420.0, 327.0, 840.0, 6.0), false, Color(GOLD, 0.7 * k))
			glow_layer.draw_texture_rect(_streak, Rect2(sx - 260.0, 316.0, 520.0, 28.0), false, Color(GOLD, 0.2 * k))
		return
	var cam := stage.camera
	for f in flares:
		var p: Vector3 = f[0]
		if cam.is_position_behind(p):
			continue
		var s: Vector2 = cam.unproject_position(p)
		var k: float = f[1]
		var c: Color = f[2]
		var streak: float = f[3]
		var r := 90.0 + 160.0 * k
		glow_layer.draw_texture_rect(_halo, Rect2(s - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(c, 0.55 * minf(k, 1.0)))
		if streak > 0.0:
			var w := 900.0 * k * streak
			glow_layer.draw_texture_rect(_streak, Rect2(s.x - w * 0.5, s.y - 3.0 * k, w, 6.0 * k), false, Color(c, 0.6 * minf(k, 1.0)))
			glow_layer.draw_texture_rect(_streak, Rect2(s.x - w * 0.3, s.y - 14.0 * k, w * 0.6, 28.0 * k), false, Color(c, 0.18 * minf(k, 1.0)))
	if blobs > 0.0:
		var cols := [Color("#b48cff"), Color("#7fe0ff"), Color("#ff9ad8"), Color("#9dffc8"), Color("#fff0a0")]
		var rng := RandomNumberGenerator.new()
		rng.seed = 19
		for i in range(9):
			var x := (rng.randf() - 0.5) * 2.2
			var y := (rng.randf() - 0.5) * 1.1
			var sz := 0.15 + rng.randf() * 0.35
			var ph := rng.randf() * TAU
			var c: Color = cols[i % cols.size()]
			var center := Vector2(640.0 + (x + sin(vt * 0.3 + ph) * 0.2) * 470.0, 360.0 - (y + cos(vt * 0.25 + ph) * 0.12) * 470.0)
			var r := sz * 520.0
			glow_layer.draw_texture_rect(_halo, Rect2(center - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(c, blobs * (0.35 + 0.25 * sin(vt * 0.8 + ph)) * 0.5))


func _draw_overlay() -> void:
	if not is_active:
		return
	var font := ThemeDB.fallback_font
	if in_title:
		var t := title_elapsed
		overlay.draw_rect(Rect2(Vector2.ZERO, VIEW_SIZE), INK)
		var a := clampf((t - 0.6) / 0.9, 0.0, 1.0) * clampf((TITLE_DURATION - t) / 0.7, 0.0, 1.0)
		var line_w := 420.0 * _ease_out(clampf((t - 1.0) / 1.0, 0.0, 1.0))
		overlay.draw_rect(Rect2(640.0 - line_w * 0.5, 372.0, line_w, 2.0), Color(GOLD, a))
		_centered(font, "ESTAGIÁRIO", 300.0, 18, Color(0.75, 0.80, 0.86, a * 0.8))
		_centered(font, "EFETIVADO", 352.0, 64, Color(GOLD, a))
		_centered(font, "O banco de dados da Nódulo está salvo. Alguém ficou lá dentro para segurá-lo.", 412.0, 18, Color(0.88, 0.91, 0.94, a))
		_centered(font, "[ENTER] continuar", 640.0, 14, Color(GOLD, a * 0.75))
		return
	# barras de cinema
	overlay.draw_rect(Rect2(0, 0, VIEW_SIZE.x, 40), Color.BLACK)
	overlay.draw_rect(Rect2(0, VIEW_SIZE.y - 40, VIEW_SIZE.x, 40), Color.BLACK)
	for sub in SUBTITLES:
		if vt >= sub[0] and vt < sub[1]:
			_centered(font, sub[2], 640.0 + 1.5, 20, Color(0, 0, 0, 0.8), 1.5)
			_centered(font, sub[2], 640.0, 20, Color(0.96, 0.96, 0.92, 1.0))
	for con in CONSOLE:
		if vt >= con[0] and vt < con[1]:
			var k := clampf((vt - float(con[0])) / 0.35, 0.0, 1.0) * clampf((float(con[1]) - vt) / 0.35, 0.0, 1.0)
			# o texto "digita" na tela, como um terminal
			var text: String = con[2]
			var shown := text.left(int(clampf((vt - float(con[0])) * 42.0, 0.0, text.length())))
			var col := Color(1.0, 0.42, 0.32) if text.contains("ERRO") else Color(0.45, 1.0, 0.6)
			overlay.draw_rect(Rect2(28, 52, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 24.0, 28), Color(0, 0.03, 0.02, 0.55 * k))
			overlay.draw_string(font, Vector2(40, 71), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(col, k))
	_centered(font, "[ESC] pular   [ESPAÇO] pausar   [←][→] 5 s", 712.0, 11, Color(1, 1, 1, 0.3))
	if paused:
		_centered(font, "PAUSADO", 372.0, 32, Color(GOLD, 0.9))


func _centered(font: Font, text: String, baseline: float, size: int, color: Color, dx := 0.0) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	overlay.draw_string(font, Vector2(640.0 - width * 0.5 + dx, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _ease_out(x: float) -> float:
	return 1.0 - pow(1.0 - x, 3.0)
