class_name IntroQuarto
extends CanvasLayer
## A abertura do jogo: o menu fica sobre o quarto do estagiário às escuras e, em "Iniciar", a mesma
## imagem vira a cena da referência (~/Downloads/iniciogame.mp4) quadro a quadro: a porta abre, a
## silhueta entra, ele acende a luz, larga as chaves e um papel na cômoda, fecha a porta, olha o
## capacete, larga o capacete, tira a mochila, vai cabisbaixo até a cama e senta de costas; corte
## para o close do rosto. Depois o celular vibra: o RH da Nódulo avisa que ele passou no estágio,
## amanhã às 8h, arrumado. Ele sorri, escurece, "no dia seguinte" e o jogo começa na recepção.
##
## Corpo, dedos e rosto são a captura do próprio vídeo (tools/intro/mocap: MediaPipe -> esqueleto
## do MPFB, ajustado quadro a quadro na câmera calibrada); câmera, porta, luz e quarto foram medidos
## no vídeo. Tudo é função do tempo da cena (seek), para os testes e as gravações.

signal finished
signal continuar_pedido
signal jogar_pedido  # "Jogar": o sistema.gd abre a tela de slots

const Arquivos := preload("res://scripts/sistema/arquivos.gd")
const QUARTO := preload("res://assets/models/intro/quarto.glb")
const OBJETOS := preload("res://assets/models/intro/objetos.glb")
const HumanScript := preload("res://scripts/efetivado/efetivado_human.gd")
const MocapScript := preload("res://scripts/intro/intro_mocap.gd")
const PhoneScript := preload("res://scripts/intro/intro_celular.gd")
const FOOTFALL_STONE := preload("res://addons/terralux_fx/presets/3d/footfall_stone.tscn")
const A := preload("res://scripts/efetivado/efetivado_anim.gd")
const POST := preload("res://assets/shaders/intro_quarto_post.gdshader")
const ROUPA := preload("res://assets/shaders/intro_roupa.gdshader")
const COLETE := preload("res://assets/shaders/intro_colete.gdshader")
const Assets := preload("res://scripts/world/dc_assets.gd")
const AUDIO_DIR := "res://assets/audio/intro/"
const BODY_PATH := "res://assets/intro/mocap_corpo.json"
const FACE_PATH := "res://assets/intro/mocap_rosto.json"

const VIEW := Vector2(1280, 720)
## tempos da cena (s desde "Iniciar" = s do vídeo de referência)
const CUT := 494.0 / 30.0          # corte para o close (quadro 495 do vídeo)
const BUZZ := 21.3                 # o celular vibra
const INSERT := 22.6               # corte para o celular na mão: a notificação na tela de bloqueio
const CHAT := INSERT + 1.1         # ele abre a conversa (os tempos de IntroCelular.MSGS contam daqui)
const BACK := CHAT + 7.4           # volta para o rosto: a reação (a última mensagem fica 2,2 s na tela)
const FADE_AT := BACK + 3.8
const CARD := FADE_AT + 1.0        # "no dia seguinte"
const END := CARD + 3.4
const Salvar := preload("res://scripts/sistema/salvar.gd")
const PainelOpcoes := preload("res://scripts/sistema/painel_opcoes.gd")
## Os itens do menu mudam: com um save, "Continuar" e "Novo jogo" no lugar de "Iniciar".
var menu_items: Array = ["Iniciar", "Opções", "Metodologia", "Créditos", "Sair"]
## Tela de Metodologia: por que ajuda o estagiário, como funciona e quais estratégias o jogo usa. Linhas com "# " são títulos.
const METODO := [
	"# POR QUE AJUDA O ESTAGIÁRIO",
	"Treina o que a vaga promete, sem esperar o dia 90.",
	"Cada chamado mostra uma promessa da vaga e pergunta:",
	"isso acontece no seu estágio de verdade?",
	"O RH vê a promessa que quebrou e fala direto no celular.",
	"# COMO FUNCIONA",
	"Objetivo claro, regra que ensina, resposta na hora.",
	"Errou: o jogo explica e a carta volta. Só termina com 100%.",
	"Jornada de 90 dias: contato nos dias 1, 5, 15, 45 e 90.",
	"# ESTRATÉGIAS",
	"O jogo é o meio: um problema só, a evasão antes do dia 90.",
	"Ofensiva, medalhas e nota de utilidade, sem métrica de vitrine.",
	"Pacote da empresa em JSON: troca país e conteúdo sem programar.",
	"# REFERÊNCIAS",
	"Mentoria do Quinto Andar e do especialista Antonio Guaranys.",
	"Jogador Número 1, Hacker Rangers, Among Us, Duolingo, Dead Cells.",
	"",
	"[Esc] voltar",
]
var _lista_painel: Array = []
const CREDITS := [
	"Nódulo Cells — onboarding de estagiários",
	"Projeto acadêmico, sem fins comerciais",
	"",
	"Código, roteiro e cenas 3D: Claude (Claude Code)",
	"Estagiário 3D: MakeHuman / MPFB2 (CC0)",
	"Abertura: quarto do estagiário e celular com mensagens,",
	"  refeita em 3D animada à mão",
	"Moldura inspirada em Jogador Número 1 (Ready Player One)",
	"Dead Cells: Motion Twin / Evil Empire",
	"GTA San Andreas: Rockstar Games",
	"Super Smash Flash 2: McLeodGaming",
	"",
	"[Esc] voltar",
]
## ângulo da porta (graus) medido no vídeo: abre empurrada e desacelerando, fecha empurrada
const DOOR_KEYS := [[0.0, 0.0], [0.6, 0.0], [0.7, 14.0], [1.0, 30.0], [1.3, 40.0], [1.6, 45.5], [2.0, 51.0],
	[2.3, 55.0], [2.6, 59.0], [3.2, 66.0], [4.0, 70.0], [5.5, 70.0], [5.8, 63.0], [6.02, 46.0], [6.22, 20.0],
	[6.4, 0.6], [6.47, -0.8], [6.56, 0.0]]
## luz do quarto (0..1) medida na parede: acende aos 2,27 s e sobe em ~0,7 s
const LIGHT_KEYS := [[2.26, 0.0], [2.3, 0.13], [2.37, 0.19], [2.43, 0.23], [2.5, 0.34], [2.57, 0.47], [2.63, 0.6],
	[2.7, 0.71], [2.77, 0.8], [2.83, 0.86], [2.9, 0.9], [3.0, 0.94], [3.25, 1.0]]
## sons: [segundo, arquivo, volume]
const CUES := [
	[0.0, "passos_corredor", -8.0], [0.15, "chaves", -10.0], [0.36, "fechadura", -9.0], [0.62, "porta_abre", -7.0],
	[2.27, "interruptor", -6.0], [2.29, "lampada", -18.0], [3.12, "chaves_comoda", -9.0], [4.55, "papel", -10.0],
	[5.55, "porta_fecha", -6.0], [6.42, "porta_trinco", -7.0], [9.02, "capacete_chao", -6.0], [9.55, "mochila_alca", -10.0],
	[11.58, "mochila_chao", -6.0], [15.0, "cama_range", -9.0], [15.55, "suspiro", -12.0], [CUT, "musica_close", -11.0],
	[BUZZ, "celular_vibra", -6.0], [BUZZ + 0.75, "celular_vibra", -7.0], [INSERT + 0.25, "mensagem", -15.0],
	[CHAT + 0.6, "mensagem", -11.0], [CHAT + 2.0, "mensagem", -11.0], [CHAT + 3.5, "mensagem", -11.0], [CHAT + 5.0, "mensagem", -11.0],
	[BACK + 1.0, "respiro_alivio", -10.0], [CARD + 0.2, "relogio", -8.0],
]
## objetos: quando passam de uma mão para outra / caem (s)
const KEYS_DROP := 3.13
const PAPER_GRAB := 3.92
const PAPER_TOSS := 4.38
const HELMET_BOTH := 8.35
const HELMET_DROP := 8.98
const BAG_GRAB := 9.45
const BAG_TO_LEFT := 10.4
const BAG_DROP := 11.52
const FLOOR_Y := 0.0

var state := ""
var t := 0.0
var sel := 0
var menu_time := 0.0
var _ui_alpha := 0.0
var _exit_t := -1.0
var _skip := false
var _menu_rects: Array[Rect2] = []

var container: SubViewportContainer
var viewport: SubViewport
var post: ShaderMaterial
var world: Node3D
var room: Node3D
var door: Node3D
var human: EfetivadoHuman
var sk: Skeleton3D
var body := MocapScript.new()
var face := {}
var camera: Camera3D
var env: Environment
var lights := {}
var props := {}
var mats := {}
var phone: PhoneScript
var footfall: TerraluxFootfall3D
var vest: MeshInstance3D
var vest_mat: ShaderMaterial
var ui: Control
var black: ColorRect
var card: Control
var amb: AudioStreamPlayer
var _sfx: Array[AudioStreamPlayer] = []
var _streams := {}
var _cue_done := {}
var _last_t := -1.0
var _steps: Array = []          # instantes (s) em que um pé apoia
var _drops := {}                # estado de soltura de cada objeto (posição/velocidade no instante)
var _face_idx: Array = []       # [[mesh, {chave: índice}]]
var _rest := {}                 # direções e bases de repouso dos ossos animados à mão
var _dist_tab: PackedFloat32Array = PackedFloat32Array()  # distância andada a cada 1/60 s (fase do passo)
var _finger_axes := {}
## direções da mão direita no referencial do osso: ao longo dos dedos e normal da palma
var _hand_local := {}


func _init() -> void:
	layer = 60
	name = "IntroQuarto"


func _ready() -> void:
	# Mocap foi tirado: a cena 3D fica só com as animações hand-keyed (porta, luz, sons, cartão).
	# O personagem some; o celular com as mensagens ancora na câmera. Ver memory/abertura-sem-mocap-2026-11-06.md.
	_build_view()
	_build_world()
	_build_ui()
	_build_audio()
	start_menu()


# ------------------------------------------------------------------ montagem

func _build_view() -> void:
	container = SubViewportContainer.new()
	container.name = "Quarto3D"
	container.stretch = true
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post = ShaderMaterial.new()
	post.shader = POST
	post.set_shader_parameter("view_size", VIEW)
	post.set_shader_parameter("warm", 0.55)
	post.set_shader_parameter("vignette", 0.62)
	container.material = post
	add_child(container)
	viewport = SubViewport.new()
	viewport.size = Vector2i(VIEW)
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	viewport.scaling_3d_scale = 1.0 if _movie() else 0.8
	container.add_child(viewport)


func _movie() -> bool:
	return OS.has_feature("movie") or OS.get_cmdline_args().has("--write-movie")


func _build_world() -> void:
	world = Node3D.new()
	world.name = "Mundo"
	viewport.add_child(world)
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.6, 0.72)
	env.ambient_light_energy = 0.02
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 0.95
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.ssao_enabled = true
	env.ssao_radius = 0.6
	env.ssao_intensity = 1.5
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.1
	env.adjustment_saturation = 0.82
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)

	room = QUARTO.instantiate() as Node3D
	world.add_child(room)
	door = room.find_child("Porta", true, false) as Node3D
	_collect_materials(room)

	var objs := OBJETOS.instantiate() as Node3D
	world.add_child(objs)
	for nm in ["Capacete", "Mochila", "Chaves"]:
		var n := objs.find_child(nm, true, false) as Node3D
		if n != null:
			n.get_parent().remove_child(n)
			world.add_child(n)
			props[nm] = n
	objs.queue_free()
	# o papel branco que ele joga na cômoda
	var paper := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.2, 0.012, 0.14)
	paper.mesh = pm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.92, 0.91, 0.88)
	pmat.roughness = 0.85
	paper.material_override = pmat
	world.add_child(paper)
	props["Papel"] = paper

	human = HumanScript.new() as EfetivadoHuman
	world.add_child(human)
	sk = human.skeletons["A"]
	_dress_casual()
	# sem mocap: o corpo é animado à mão em _pose_body (ver memory/abertura-sem-mocap-2026-11-06.md)
	# cabelo castanho-escuro como no vídeo (a luz quente deixava o castanho do modelo alaranjado)
	for mi in human.find_children("*short02*", "MeshInstance3D", true, false):
		var hm := mi as MeshInstance3D
		for si in hm.mesh.get_surface_count():
			var hmat := hm.get_active_material(si) as BaseMaterial3D
			if hmat != null:
				var dk := hmat.duplicate() as BaseMaterial3D
				dk.albedo_color = hmat.albedo_color * Color(0.42, 0.36, 0.33)
				hm.set_surface_override_material(si, dk)
	_prepare_fingers()
	_index_face()

	phone = PhoneScript.new()
	world.add_child(phone)
	phone.visible = false

	footfall = FOOTFALL_STONE.instantiate() as TerraluxFootfall3D
	footfall.name = "QuartoFootfall"
	footfall.surface = &"wood_floor"
	footfall.autoplay = false
	footfall.preview_in_editor = false
	footfall.use_ground_y = true
	footfall.ground_y = FLOOR_Y
	footfall.opacity = 0.28
	footfall.step_radius = 0.18
	footfall.step_rise = 0.11
	footfall.land_radius = 0.34
	footfall.land_rise = 0.16
	footfall.grit_count = 2
	footfall.grit_size = 0.018
	world.add_child(footfall)

	camera = Camera3D.new()
	world.add_child(camera)
	camera.current = true
	_build_lights()


func _collect_materials(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for s in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(s) as BaseMaterial3D
			if mat == null:
				continue
			var key := String(mat.resource_name)
			if key in ["VidroFosco", "LuzTeto", "Lampadinha", "CeuCorredor", "Cidade"]:
				if not mats.has(key):
					var dup := mat.duplicate() as BaseMaterial3D
					dup.emission_enabled = true
					mats[key] = dup
				m.set_surface_override_material(s, mats[key])
	var lt: BaseMaterial3D = mats.get("LuzTeto")
	if lt != null:
		lt.emission = Color(1.0, 0.8, 0.52)


## Roupa de quem chega em casa (igual ao vídeo): blusa escura, colete acolchoado cinza por cima
## o tempo todo (ele não tira), sem gravata nem crachá.
func _dress_casual() -> void:
	human.set_outfit(0.0)
	human.badge_pivot.visible = false
	if human._tie_mesh != null:
		human._tie_mesh.visible = false
	if human._tie_knot != null:
		human._tie_knot.visible = false
	for m in human.clothes["A"]:
		var mi := m as MeshInstance3D
		if not String(mi.name).contains("casualsuit"):
			continue
		var src := mi.get_surface_override_material(0) as ShaderMaterial
		var mat := ShaderMaterial.new()
		mat.shader = ROUPA
		mat.set_shader_parameter("top_color", Color(0.82, 0.84, 0.9))   # a camisa branca do jogo, sem escurecer
		if src != null:
			mat.set_shader_parameter("albedo_tex", src.get_shader_parameter("albedo_tex"))
			mat.set_shader_parameter("albedo_color", src.get_shader_parameter("albedo_color"))
		for s in mi.mesh.get_surface_count():
			mi.set_surface_override_material(s, mat)
		vest = _make_vest(mi)
		vest.visible = false   # estilo do jogo: só a camisa (o colete rígido deformava o tronco)


## O colete: os triângulos do tronco da camisa (pesos no quadril, coluna e clavículas, sem
## mangas nem gola), afastados do corpo pela normal e com os gomos presos à pose de repouso.
func _make_vest(src: MeshInstance3D) -> MeshInstance3D:
	var arrays := src.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var skin := src.skin
	var per := bones.size() / verts.size()
	var torso := {}
	for b in skin.get_bind_count():
		var bn := String(skin.get_bind_name(b))
		if bn == "" and skin.get_bind_bone(b) >= 0:
			bn = sk.get_bone_name(skin.get_bind_bone(b))
		if bn in ["pelvis", "spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r"]:
			torso[b] = true
	var keep := PackedByteArray()
	keep.resize(verts.size())
	for v in verts.size():
		var w := 0.0
		for k in per:
			if torso.has(bones[v * per + k]):
				w += weights[v * per + k]
		var y := verts[v].y
		keep[v] = 1 if w > 0.72 and y > 0.97 and y < 1.34 else 0
	var new_index := PackedInt32Array()
	for i in range(0, index.size(), 3):
		if keep[index[i]] == 1 and keep[index[i + 1]] == 1 and keep[index[i + 2]] == 1:
			new_index.append(index[i])
			new_index.append(index[i + 1])
			new_index.append(index[i + 2])
	var out_v := PackedVector3Array()
	out_v.resize(verts.size())
	var uv2 := PackedVector2Array()
	uv2.resize(verts.size())
	var cols := PackedColorArray()
	cols.resize(verts.size())
	for v in verts.size():
		out_v[v] = verts[v] + normals[v] * 0.018
		uv2[v] = Vector2(verts[v].x, verts[v].y)
		cols[v] = Color(1.0 if verts[v].z > 0.02 else 0.0, 0, 0, 1)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = out_v
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_TEX_UV] = arrays[Mesh.ARRAY_TEX_UV]
	out[Mesh.ARRAY_TEX_UV2] = uv2
	out[Mesh.ARRAY_COLOR] = cols
	out[Mesh.ARRAY_BONES] = bones
	out[Mesh.ARRAY_WEIGHTS] = weights
	out[Mesh.ARRAY_INDEX] = new_index
	var flags: int = int(src.mesh.surface_get_format(0)) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, flags)
	var mi := MeshInstance3D.new()
	mi.name = "Colete"
	mi.mesh = mesh
	mi.skin = skin
	src.get_parent().add_child(mi)
	mi.skeleton = mi.get_path_to(src.get_node(src.skeleton))
	vest_mat = ShaderMaterial.new()
	vest_mat.shader = COLETE
	# cinza-azulado claro do colete do vídeo, gomos finos
	vest_mat.set_shader_parameter("color", Color(0.5, 0.52, 0.57))
	vest_mat.set_shader_parameter("channel", 0.05)
	mi.material_override = vest_mat
	return mi


func _build_lights() -> void:
	# luminária do teto, à esquerda e à frente da porta: a sombra dele cai na porta, à direita
	var room_light := OmniLight3D.new()
	room_light.position = Vector3(-0.95, 2.45, 1.45)
	room_light.light_color = Color(1.0, 0.82, 0.62)
	room_light.omni_range = 9.0
	room_light.omni_attenuation = 1.3
	room_light.shadow_enabled = true
	room_light.shadow_blur = 1.2
	world.add_child(room_light)
	lights["sala"] = room_light
	var fill := OmniLight3D.new()
	fill.position = Vector3(0.6, 1.4, 4.6)
	fill.light_color = Color(0.95, 0.8, 0.66)
	fill.omni_range = 6.0
	world.add_child(fill)
	lights["preench"] = fill
	var hall := SpotLight3D.new()
	hall.position = Vector3(0.0, 2.4, -1.2)
	hall.light_color = Color(1.0, 0.86, 0.66)
	hall.spot_range = 9.0
	hall.spot_angle = 40.0
	hall.spot_attenuation = 0.8
	hall.shadow_enabled = true
	hall.shadow_blur = 2.0
	world.add_child(hall)
	hall.look_at(Vector3(-0.1, 0.0, 2.6), Vector3.UP)
	lights["corredor"] = hall
	var chand := OmniLight3D.new()
	chand.position = Vector3(0.0, 1.8, -0.85)
	chand.light_color = Color(1.0, 0.8, 0.55)
	chand.omni_range = 3.0
	world.add_child(chand)
	lights["lustre"] = chand
	var glass := OmniLight3D.new()
	glass.position = Vector3(0.0, 1.2, 0.15)
	glass.light_color = Color(0.85, 0.88, 1.0)
	glass.omni_range = 1.4
	glass.omni_attenuation = 2.0
	world.add_child(glass)
	lights["vidro"] = glass
	var win := SpotLight3D.new()
	win.position = Vector3(1.75, 1.7, -0.6)
	win.light_color = Color(0.5, 0.62, 1.0)
	win.spot_range = 6.0
	win.spot_angle = 35.0
	world.add_child(win)
	win.look_at(Vector3(0.8, 0.3, 2.4), Vector3.UP)
	lights["janela"] = win
	var key := SpotLight3D.new()
	key.light_color = Color(1.0, 0.78, 0.58)
	key.spot_range = 3.0
	key.spot_angle = 38.0
	key.spot_attenuation = 1.1
	key.shadow_enabled = true
	world.add_child(key)
	lights["rosto"] = key
	var rim := OmniLight3D.new()
	rim.light_color = Color(1.0, 0.74, 0.5)
	rim.omni_range = 1.3
	world.add_child(rim)
	lights["contra"] = rim
	var scr := OmniLight3D.new()
	scr.light_color = Color(0.75, 0.85, 1.0)
	scr.omni_range = 0.9
	scr.omni_attenuation = 1.6
	world.add_child(scr)
	lights["tela"] = scr


# ------------------------------------------------------------------ menu

func _build_ui() -> void:
	ui = Control.new()
	ui.name = "Menu"
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_PASS
	ui.draw.connect(_draw_ui)
	add_child(ui)
	card = Control.new()
	card.name = "Cartao"
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.draw.connect(_draw_card)
	add_child(card)
	black = ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)


func start_menu() -> void:
	menu_items = Salvar.itens_do_menu(Salvar.existe())
	state = "menu"
	sel = 0
	menu_time = 0.0
	t = 0.0
	_cue_done.clear()
	if footfall != null:
		footfall.reset()
	_update_scene(0.0, 0.0)
	_play_amb()


func start_scene() -> void:
	state = "cena"
	t = 0.0
	_last_t = -1.0
	_cue_done.clear()
	if footfall != null:
		footfall.reset()


## Pula a cena: escurece rápido e devolve o jogo.
func skip() -> void:
	if state == "cena":
		_skip = true


func is_running() -> bool:
	return state != "" and state != "fim"


func _input(event: InputEvent) -> void:
	if state == "" or state == "fim":
		return
	var handled := true
	if state == "menu":
		if event is InputEventKey and event.pressed and not event.echo:
			var k := (event as InputEventKey).keycode
			if k in [KEY_UP, KEY_W]:
				sel = (sel + menu_items.size() - 1) % menu_items.size()
				_click()
			elif k in [KEY_DOWN, KEY_S]:
				sel = (sel + 1) % menu_items.size()
				_click()
			elif k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E]:
				_choose(sel)
		elif event is InputEventMouseMotion:
			for i in _menu_rects.size():
				if _menu_rects[i].has_point((event as InputEventMouseMotion).position) and sel != i:
					sel = i
					_click()
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			for i in _menu_rects.size():
				if _menu_rects[i].has_point((event as InputEventMouseButton).position):
					_choose(i)
	elif state == "creditos":
		if (event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed):
			state = "menu"
	elif state == "cena":
		if event is InputEventKey and event.pressed and not event.echo:
			if (event as InputEventKey).keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				skip()
	else:
		handled = state == "saida"
	if handled:
		get_viewport().set_input_as_handled()


func _choose(i: int) -> void:
	match menu_items[i]:
		"Iniciar":
			_sfx_play("menu_ok", -8.0)
			start_scene()
		"Jogar":
			_sfx_play("menu_ok", -8.0)
			jogar_pedido.emit()
		"Continuar":
			_sfx_play("menu_ok", -8.0)
			continuar_pedido.emit()
		"Novo jogo":
			_sfx_play("menu_ok", -8.0)
			Salvar.apagar()
			start_scene()
		"Opções":
			_sfx_play("menu_ok", -10.0)
			var painel := PainelOpcoes.new()
			painel.game = get_parent()
			get_tree().root.add_child(painel)
		"Metodologia":
			_sfx_play("menu_ok", -10.0)
			_lista_painel = METODO
			state = "creditos"
		"Créditos":
			_sfx_play("menu_ok", -10.0)
			_lista_painel = CREDITS
			state = "creditos"
		"Sair":
			get_tree().quit()


func _click() -> void:
	_sfx_play("menu_move", -14.0)


func _draw_ui() -> void:
	var a := _ui_alpha
	if a <= 0.01:
		_menu_rects.clear()
		return
	var title_font := Assets.font("berylium_48")
	var item_font := Assets.font("adys_27")
	var small := Assets.font("adys_18")
	var ts := Assets.font_size("berylium_48")
	var is_ := Assets.font_size("adys_27")
	var ss := Assets.font_size("adys_18")
	var base := Vector2(96, 438)
	var glow := 0.5 + 0.5 * sin(menu_time * 1.3)
	ui.draw_string(title_font, base + Vector2(2, 3), "NÓDULO CELLS", HORIZONTAL_ALIGNMENT_LEFT, -1, ts, Color(0, 0, 0, 0.6 * a))
	ui.draw_string(title_font, base, "NÓDULO CELLS", HORIZONTAL_ALIGNMENT_LEFT, -1, ts, Color(1.0, 0.86, 0.6, a).lerp(Color(1.0, 0.95, 0.82, a), glow * 0.4))
	ui.draw_string(small, base + Vector2(4, 30), "onboarding de estagiários  ·  90 dias, um mundo de jogo por andar", HORIZONTAL_ALIGNMENT_LEFT, -1, ss, Color(0.85, 0.82, 0.76, 0.75 * a))
	_menu_rects.clear()
	if state == "creditos":
		var metodo := _lista_painel == METODO
		var y := 166.0 if metodo else 230.0
		ui.draw_rect(Rect2(300 if metodo else 600, 120.0 if metodo else 180.0, 680.0 if metodo else 620.0, 540.0 if metodo else 440.0), Color(0.02, 0.03, 0.05, 0.9 * a) if metodo else Color(0, 0, 0, 0.62 * a))
		for line: String in (_lista_painel if not _lista_painel.is_empty() else CREDITS):
			if line.begins_with("# "):
				y += 8.0
				ui.draw_string(small, Vector2(328, y), line.substr(2), HORIZONTAL_ALIGNMENT_LEFT, -1, ss, Color(1.0, 0.82, 0.38, a))
			else:
				ui.draw_string(small, Vector2(628 if not metodo else 328, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, ss, Color(0.92, 0.9, 0.84, a))
			y += 28.0 if not metodo else 25.0
		return
	for i in menu_items.size():
		var p := base + Vector2(10, 92 + i * 42)
		var on := i == sel
		var col := Color(1.0, 0.92, 0.74, a) if on else Color(0.72, 0.7, 0.66, 0.8 * a)
		if on:
			ui.draw_string(item_font, p + Vector2(-26, 0), "›", HORIZONTAL_ALIGNMENT_LEFT, -1, is_, Color(1.0, 0.78, 0.45, a * (0.6 + 0.4 * glow)))
		ui.draw_string(item_font, p, menu_items[i], HORIZONTAL_ALIGNMENT_LEFT, -1, is_, col)
		_menu_rects.append(Rect2(p + Vector2(-30, -is_), Vector2(260, is_ + 12)))
	ui.draw_string(small, Vector2(VIEW.x - 380, VIEW.y - 34), "[W/S] escolher   [Enter] confirmar", HORIZONTAL_ALIGNMENT_LEFT, -1, ss, Color(0.7, 0.68, 0.62, 0.6 * a))


## Cartão sobre o preto: "No dia seguinte" e o relógio do quarto marcando 07:52.
func _draw_card() -> void:
	if not (state in ["cena", "pausa"]) or t < CARD:
		return
	var a := A.sr(t, CARD, CARD + 0.6) * (1.0 - A.sr(t, END - 0.7, END - 0.1))
	if a <= 0.01:
		return
	var big := Assets.font("berylium_48")
	var small := Assets.font("adys_27")
	var bs := Assets.font_size("berylium_48")
	var ss := Assets.font_size("adys_27")
	var mins := 52 + int(clampf((t - CARD) / 2.6, 0.0, 1.0) * 1.0)
	var blink := 1.0 if fmod(t - CARD, 1.0) < 0.55 else 0.35
	card.draw_string(small, Vector2(0, 238), "No dia seguinte", HORIZONTAL_ALIGNMENT_CENTER, VIEW.x, ss, Color(0.9, 0.87, 0.8, a))
	card.draw_string(big, Vector2(0, 392), "07%s%02d" % [":" if blink > 0.5 else " ", mins], HORIZONTAL_ALIGNMENT_CENTER, VIEW.x, bs * 2, Color(1.0, 0.86, 0.6, a))
	card.draw_string(small, Vector2(0, 500), "Primeiro dia de estágio na Nódulo", HORIZONTAL_ALIGNMENT_CENTER, VIEW.x, ss, Color(0.85, 0.82, 0.76, a * 0.8))


# ------------------------------------------------------------------ tempo

func _process(delta: float) -> void:
	if state == "":
		return
	menu_time += delta
	if state == "menu" or state == "creditos":
		_ui_alpha = minf(1.0, _ui_alpha + delta * 1.5)
		_update_scene(0.0, menu_time)
	elif state == "cena":
		_ui_alpha = maxf(0.0, _ui_alpha - delta * 1.6)
		t += delta
		if _skip:
			black.color.a = minf(1.0, black.color.a + delta * 2.5)
			if black.color.a >= 1.0:
				_leave()
				return
		_update_scene(t, menu_time)
		_run_cues()
		if t >= END:
			_leave()
			return
	elif state == "saida":
		_exit_t += delta
		black.color.a = clampf(1.0 - (_exit_t - 0.35) / 1.1, 0.0, 1.0)
		if _exit_t > 1.5:
			state = "fim"
			queue_free()
			return
	ui.queue_redraw()
	card.queue_redraw()
	post.set_shader_parameter("time_s", menu_time)


func _leave() -> void:
	state = "saida"
	_exit_t = 0.0
	black.color.a = 1.0
	container.visible = false
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	ui.visible = false
	card.visible = false
	for p in _sfx:
		p.stop()
	if amb != null:
		amb.stop()
	finished.emit()


## Posiciona tudo no instante t da cena.
func seek(time: float) -> void:
	t = time
	if footfall != null:
		footfall.clear()
	_update_scene(t, time)
	if card != null:
		card.queue_redraw()


# ------------------------------------------------------------------ a cena

func _update_scene(tt: float, mt: float) -> void:
	var door_deg := _curve(DOOR_KEYS, tt)
	if door != null:
		door.rotation.y = deg_to_rad(door_deg)
	var on := _curve(LIGHT_KEYS, tt) if tt >= 2.26 else 0.0
	var close := tt >= CUT
	var passing := 0.0
	if state == "menu" or state == "creditos":
		# de vez em quando alguém passa no corredor e a luz no vidro tremula
		passing = A.pulse(fmod(mt, 9.0), 5.2, 5.6, 6.0, 6.5) * 0.45
	var open01 := clampf(door_deg / 70.0, 0.0, 1.0)
	(lights["corredor"] as Light3D).light_energy = 6.0 * (1.0 - passing) * clampf(open01 * 1.6, 0.0, 1.0)
	(lights["lustre"] as Light3D).light_energy = 1.5
	(lights["vidro"] as Light3D).light_energy = 0.3 * (1.0 - open01) * (1.0 - passing) * (1.0 - on * 0.7)
	(lights["sala"] as Light3D).light_energy = on * (0.5 if close else 1.7)
	(lights["preench"] as Light3D).light_energy = on * (0.0 if close else 0.12)
	(lights["janela"] as Light3D).light_energy = 0.45
	var vidro: BaseMaterial3D = mats.get("VidroFosco")
	if vidro != null:
		vidro.emission_energy_multiplier = 1.8 * (1.0 - passing) * (1.0 - on * 0.8)
	var lt: BaseMaterial3D = mats.get("LuzTeto")
	if lt != null:
		lt.emission_energy_multiplier = on * 5.0
	env.ambient_light_energy = lerpf(0.01, 0.07, on) * (0.4 if close else 1.0)
	_update_actor(tt)
	_update_props(tt)
	_update_camera(tt)
	var fade := A.sr(tt, FADE_AT, CARD - 0.1)
	post.set_shader_parameter("fade", fade)


## Hermite com tangentes dos vizinhos (Catmull-Rom não uniforme): passa pelos pontos medidos
## sem quebra de velocidade entre eles.
func _curve(keys: Array, x: float) -> float:
	if x <= float(keys[0][0]):
		return float(keys[0][1])
	var n := keys.size()
	if x >= float(keys[n - 1][0]):
		return float(keys[n - 1][1])
	var i := 0
	while i < n - 2 and x > float(keys[i + 1][0]):
		i += 1
	var x0 := float(keys[i][0])
	var x1 := float(keys[i + 1][0])
	var y0 := float(keys[i][1])
	var y1 := float(keys[i + 1][1])
	var h := x1 - x0
	var m0 := 0.0 if i == 0 else (y1 - float(keys[i - 1][1])) / (x1 - float(keys[i - 1][0]))
	var m1 := 0.0 if i + 2 >= n else (float(keys[i + 2][1]) - y0) / (float(keys[i + 2][0]) - x0)
	# sem passar do alvo onde a curva para (porta parada, luz cheia)
	if is_equal_approx(y0, y1):
		m0 = 0.0
		m1 = 0.0
	var s := (x - x0) / h
	var s2 := s * s
	var s3 := s2 * s
	return (2 * s3 - 3 * s2 + 1) * y0 + (s3 - 2 * s2 + s) * h * m0 + (-2 * s3 + 3 * s2) * y1 + (s3 - s2) * h * m1


## Animação feita à mão (sem leitura de vídeo). Caminho do estagiário: [tempo, x, z] no quarto; a porta fica em z = 0,
## a cômoda à esquerda e o pé da cama em z = 2. Ele espera no corredor, entra quando a porta abre, para na cômoda,
## anda até a cama, vira de costas para ela e senta na beira, de frente para a porta.
const CAMINHO := [[0.0, -0.12, -0.55], [3.0, -0.12, -0.55], [5.3, -0.32, 0.62], [7.0, -0.32, 0.62], [8.7, 0.12, 1.05], [9.4, 0.12, 1.05], [13.4, 0.42, 1.72]]
## para onde ele olha (rad, 0 = para dentro do quarto): de lado na cômoda, de costas para a cama antes de sentar
const OLHAR := [[0.0, 0.0], [3.0, 0.0], [5.0, -0.35], [5.6, -1.25], [6.7, -1.25], [7.3, 0.25], [13.3, 0.2], [14.2, PI], [40.0, PI]]
const SENTA := 14.25
const SENTA_FIM := 15.2
const ASSENTO := Vector3(0.42, 0.62, 2.12)
const PASSO := 0.62  # metros por passo


func _caminho(tt: float) -> Vector2:
	if tt <= float(CAMINHO[0][0]):
		return Vector2(CAMINHO[0][1], CAMINHO[0][2])
	for i in CAMINHO.size() - 1:
		var a: Array = CAMINHO[i]
		var b: Array = CAMINHO[i + 1]
		if tt <= float(b[0]):
			var k := A.sr(tt, float(a[0]), float(b[0]))
			return Vector2(a[1], a[2]).lerp(Vector2(b[1], b[2]), k)
	var u: Array = CAMINHO[CAMINHO.size() - 1]
	return Vector2(u[1], u[2])


func _distancia(tt: float) -> float:
	if _dist_tab.is_empty():
		var n := int(SENTA_FIM * 60.0) + 2
		_dist_tab.resize(n)
		var d := 0.0
		var prev := _caminho(0.0)
		for i in n:
			var p := _caminho(i / 60.0)
			d += p.distance_to(prev)
			prev = p
			_dist_tab[i] = d
	var x := clampf(tt * 60.0, 0.0, _dist_tab.size() - 1.001)
	var i := int(x)
	return lerpf(_dist_tab[i], _dist_tab[i + 1], x - i)


func _prepare_rest() -> void:
	var lado := signf(sk.get_bone_global_rest(sk.find_bone("thigh_l")).origin.x)
	_rest["lado"] = lado if lado != 0.0 else 1.0
	for par in [["thigh_l", "calf_l"], ["calf_l", "foot_l"], ["thigh_r", "calf_r"], ["calf_r", "foot_r"],
			["upperarm_l", "lowerarm_l"], ["lowerarm_l", "hand_l"], ["upperarm_r", "lowerarm_r"], ["lowerarm_r", "hand_r"]]:
		var a := sk.get_bone_global_rest(sk.find_bone(par[0])).origin
		var b := sk.get_bone_global_rest(sk.find_bone(par[1])).origin
		_rest[par[0]] = (b - a).normalized()
	_rest["altura"] = sk.get_bone_global_rest(sk.find_bone("pelvis")).origin.y


func _rest_basis(bone: String) -> Basis:
	return sk.get_bone_global_rest(sk.find_bone(bone)).basis.orthonormalized()


## Aponta o osso na direção `dir` (mundo), partindo do repouso girado com o corpo.
func _aim(bone: String, rot: Basis, dir: Vector3) -> void:
	var r: Vector3 = rot * (_rest[bone] as Vector3)
	_set_global_basis(bone, _swing(r, dir) * rot * _rest_basis(bone))


## Direção no espaço do corpo: x para a esquerda dele, y para cima, z para a frente.
func _corpo(rot: Basis, lado: float, x: float, ang: float) -> Vector3:
	return (rot * Vector3(x * lado * float(_rest["lado"]), -cos(ang), sin(ang))).normalized()


func _pose_body(tt: float) -> void:
	if _rest.is_empty():
		_prepare_rest()
	sk.reset_bone_poses()
	var pos := _caminho(tt)
	var vel := (_caminho(tt + 0.05) - _caminho(tt - 0.05)).length() / 0.1
	var sb := A.sr(tt, SENTA, SENTA_FIM)               # 0 em pé, 1 sentado
	var w := clampf(vel / 0.45, 0.0, 1.0) * (1.0 - sb)  # quanto está andando
	var ph := _distancia(tt) / PASSO * PI
	var yaw := _curve(OLHAR, tt)
	var rot := Basis(Vector3.UP, yaw)
	var left := rot * Vector3.RIGHT
	var breath := sin(tt * 1.6)
	# quadril: anda, balança de leve, desce na cama
	var stand := float(_rest["altura"]) - 0.02 * w * absf(cos(ph))
	var hip := Vector3(pos.x, stand, pos.y).lerp(ASSENTO, sb)
	hip.y -= 0.12 * A.pulse(tt, SENTA, SENTA + 0.45, SENTA + 0.5, SENTA_FIM)  # agacha antes de assentar
	var pel := sk.find_bone("pelvis")
	var par := sk.get_bone_parent(pel)
	var inv := sk.get_bone_global_rest(par).affine_inverse() if par >= 0 else Transform3D.IDENTITY
	sk.set_bone_pose_position(pel, inv * hip)
	_set_global_basis("pelvis", Basis(Vector3.UP, sin(ph) * 0.06 * w) * rot * _rest_basis("pelvis"))
	# tronco: um pouco à frente andando; sentado, curvado e respirando
	var lean := 0.04 * w + sb * 0.16 + 0.35 * A.pulse(tt, SENTA, SENTA + 0.4, SENTA + 0.55, SENTA_FIM) + breath * 0.01 * sb
	for b in ["spine_01", "spine_02", "spine_03"]:
		_set_global_basis(b, Basis(left, lean * 0.33 * (["spine_01", "spine_02", "spine_03"].find(b) + 1) / 2.0) * rot * _rest_basis(b))
	# cabeça: olha o celular quando vibra e levanta na reação
	var olha_cel := A.sr(tt, BUZZ + 0.3, BUZZ + 1.0) * (1.0 - A.sr(tt, BACK + 0.05, BACK + 0.7))
	var head_pitch := 0.06 * sb + 0.32 * olha_cel - 0.08 * A.sr(tt, BACK, BACK + 0.5) + 0.04 * A.pulse(tt, BACK + 2.2, BACK + 2.5, BACK + 2.7, BACK + 3.2)
	var head_yaw := -0.25 * A.pulse(tt, 2.0, 2.3, 2.7, 3.0) + 0.05 * sin(tt * 0.6) * sb
	_set_global_basis("neck_01", Basis(left, lean * 0.5 + head_pitch * 0.4) * rot * _rest_basis("neck_01"))
	_set_global_basis("head", Basis(Vector3.UP, head_yaw) * Basis(left, lean * 0.5 + head_pitch) * rot * _rest_basis("head"))
	# pernas: passo alternado; sentado, coxa na horizontal e canela para baixo
	for lado in [["l", 1.0, 0.0], ["r", -1.0, PI]]:
		var sd: String = lado[0]
		var s := sin(ph + float(lado[2]))
		var c := cos(ph + float(lado[2]))
		var flex := lerpf(0.36 * w * s, 1.5, sb)
		var knee := lerpf(w * (0.08 + 0.8 * pow(maxf(0.0, c), 1.5)), 1.45, sb)
		var abre := 0.05 + 0.06 * sb
		_aim("thigh_" + sd, rot, _corpo(rot, float(lado[1]), abre, flex))
		_aim("calf_" + sd, rot, _corpo(rot, float(lado[1]), abre * 0.6, flex - knee))
		_set_global_basis("foot_" + sd, rot * _rest_basis("foot_" + sd))
		# braços: balançam ao contrário das pernas; sentado, mãos sobre as coxas
		var swing := lerpf(-0.32 * w * s, 0.42, sb)
		var elbow := lerpf(0.18 + 0.2 * w, 0.95, sb)
		_aim("upperarm_" + sd, rot, _corpo(rot, float(lado[1]), 0.16, swing))
		_aim("lowerarm_" + sd, rot, _corpo(rot, float(lado[1]), 0.1, swing + elbow))
		var la := _global("lowerarm_" + sd).basis.orthonormalized() * _rest_basis("lowerarm_" + sd).inverse()
		_set_global_basis("hand_" + sd, la * _rest_basis("hand_" + sd))
		_curl(sd, 0.28 + 0.15 * sb)
	# em pé, o pé mais baixo encosta no chão
	if sb < 0.5:
		var fl := human.foot_world("L")
		var fr := human.foot_world("R")
		var low := minf(fl.y, fr.y) - 0.0
		hip.y += (FLOOR_Y - low + 0.03) * (1.0 - sb * 2.0)
		sk.set_bone_pose_position(pel, inv * hip)
		sk.force_update_all_bone_transforms()
	# rosto: cansado ao chegar; olha para baixo no celular; surpresa e sorriso na reação
	var r := tt - BACK
	var smile := A.sr(r, 0.7, 2.2) if tt >= BACK else 0.0
	var surpresa := A.sr(r, 0.0, 0.35) * (1.0 - 0.5 * A.sr(r, 1.4, 2.4)) if tt >= BACK else 0.0
	human.set_face({"sad": 0.25 * (1.0 - smile), "eyeClose": 0.15 * (1.0 - surpresa), "lookY": -0.7 * olha_cel,
		"smile": smile * 0.9, "browUp": 0.8 * surpresa, "open": 0.2 * surpresa * (1.0 - smile)}, tt)


func _update_actor(tt: float) -> void:
	human.visible = true
	_pose_body(tt)
	if tt >= INSERT - 0.7 and tt < BACK + 0.4:
		_hold_phone(tt)
	elif phone != null:
		phone.visible = false
	_footsteps(tt)


## Celular na frente da câmera (sem mão): levanta do colo até a linha dos olhos e volta.
func _hold_phone_sem_corpo(tt: float) -> void:
	if phone == null or camera == null:
		return
	var cam := camera.global_transform
	var fwd := -cam.basis.z
	var up := cam.basis.y
	var k := A.sr(tt, INSERT - 0.7, INSERT - 0.05) * (1.0 - A.sr(tt, BACK - 0.1, BACK + 0.4))
	var lap := cam.origin + fwd * 0.42 + up * -0.18
	var held := cam.origin + fwd * 0.34 + up * (-0.02 + sin(tt * 1.3) * 0.003)
	var center := lap.lerp(held, k)
	var to_eye := (cam.origin - center).normalized()
	var pb := Basis((up - to_eye * up.dot(to_eye)).normalized().cross(to_eye), (up - to_eye * up.dot(to_eye)).normalized(), to_eye) * Basis(Vector3.BACK, 0.06 + 0.01 * sin(tt * 0.9))
	phone.visible = true
	phone.global_transform = Transform3D(pb, center)


func _footsteps(tt: float) -> void:
	# um passo a cada meio ciclo de andar: som de passo e marca no piso
	if state != "cena" or _last_t < 0.0 or tt <= _last_t or tt > SENTA:
		return
	var a := int(floor(_distancia(_last_t) / PASSO))
	var b := int(floor(_distancia(tt) / PASSO))
	if b > a:
		_sfx_play("passo_%d" % (1 + b % 4), -14.0)
		if footfall != null:
			var fl := human.foot_world("L")
			var fr := human.foot_world("R")
			var fpos := fl if fl.y <= fr.y else fr
			fpos.y = FLOOR_Y
			footfall.step(fpos)


# ------------------------------------------------------------------ close e celular

func _global(bone: String) -> Transform3D:
	return sk.get_bone_global_pose(sk.find_bone(bone))


func _set_global_basis(bone: String, b: Basis) -> void:
	var i := sk.find_bone(bone)
	var par := sk.get_bone_parent(i)
	var pg := sk.get_bone_global_pose(par).basis.orthonormalized() if par >= 0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(i, (pg.inverse() * b).get_rotation_quaternion())
	sk.force_update_all_bone_transforms()


## Para o close o tronco fica quase reto (um pouco caído), a cabeça segue a captura do rosto.
func _upright_for_close(tt: float) -> void:
	sk.force_update_all_bone_transforms()
	var pel := _global("pelvis").basis.orthonormalized() * sk.get_bone_global_rest(sk.find_bone("pelvis")).basis.inverse()
	var fwd := pel * Vector3(0, 0, 1)
	fwd.y = 0.0
	var yaw := atan2(fwd.x, fwd.z)
	var face_b := Basis(Vector3.UP, yaw)
	var left := face_b * Vector3.RIGHT
	var slump := {"spine_01": 0.05, "spine_02": 0.09, "spine_03": 0.13, "neck_01": 0.05, "head": 0.0}
	var breath := sin(tt * 1.6) * 0.012
	for b in ["spine_01", "spine_02", "spine_03", "neck_01", "head"]:
		var lean: float = slump[b] + (breath if b == "spine_03" else 0.0)
		var g := Basis(left, lean) * face_b * sk.get_bone_global_rest(sk.find_bone(b)).basis.orthonormalized()
		if b == "head":
			var hr := _face_head(tt)
			g = Basis(Vector3.UP, hr.y) * Basis(left, hr.x) * Basis(face_b * Vector3(0, 0, 1), hr.z) * g
		_set_global_basis(b, g)


## Ele segura o celular na mão direita na frente do peito, a tela para os olhos: a palma fica atrás
## do aparelho, os nós dos dedos atrás da borda esquerda e as pontas abraçam essa borda pela frente,
## sem cobrir a tela; o pulso sai por baixo e pela direita, de onde vem o antebraço.
func _hold_phone(tt: float) -> void:
	sk.force_update_all_bone_transforms()
	var k := A.sr(tt, INSERT - 0.7, INSERT - 0.05) * (1.0 - A.sr(tt, BACK - 0.1, BACK + 0.4))
	var pel := _global("pelvis").basis.orthonormalized() * sk.get_bone_global_rest(sk.find_bone("pelvis")).basis.inverse()
	var fwd := pel * Vector3(0, 0, 1)
	fwd.y = 0.0
	fwd = fwd.normalized()
	var left := Vector3.UP.cross(fwd).normalized()
	var chest := _global("spine_03").origin
	var eyes := _global("head").origin + Vector3(0, 0.08, 0)
	# o aparelho sobe do colo até a frente do peito; a mão respira junto, sem tremer
	var lap := chest + fwd * 0.3 - left * 0.04 + Vector3(0, -0.32, 0)
	var held := chest + fwd * 0.31 - left * 0.05 + Vector3(0, 0.0 + sin(tt * 1.3) * 0.003, 0)
	var center := lap.lerp(held, k)
	var to_eye := (eyes - center).normalized()
	var up := (fwd - to_eye * fwd.dot(to_eye)).normalized()
	var pb := Basis(up.cross(to_eye), up, to_eye) * Basis(Vector3.BACK, 0.06 + 0.01 * sin(tt * 0.9))
	phone.visible = true
	phone.global_transform = Transform3D(pb, center)
	var x := pb.x
	var y := pb.y
	var z := pb.z
	var fing := (-x * cos(0.35) + y * sin(0.35)).normalized()
	var knuckles := center - x * (PhoneScript.SIZE.x * 0.5 + 0.022) - y * 0.072 - z * 0.035
	var wrist := knuckles - fing * float(_hand_local["len"])
	var sh := _global("upperarm_r").origin
	var el := _global("lowerarm_r").origin
	var wr := _global("hand_r").origin
	var pole := (-left * 0.6 - Vector3.UP * 0.8 + fwd * 0.2).normalized()
	_two_bone("upperarm_r", "lowerarm_r", sh, el, wr, wr.lerp(wrist, k), pole)
	var want := _basis_from(_hand_local["fing"], _hand_local["palm"], fing, z)
	var cur := _global("hand_r").basis.orthonormalized()
	_set_global_basis("hand_r", Basis(cur.get_rotation_quaternion().slerp(want.get_rotation_quaternion(), k)))
	# o polegar abre para trás (fica atrás da borda direita) em vez de cruzar a tela
	_curl("r", 0.72 * k, -0.35 * k)


## Base global que leva as direções locais (a, b) do osso para as direções do mundo (A, B).
func _basis_from(a: Vector3, b: Vector3, A_: Vector3, B_: Vector3) -> Basis:
	var b1 := (b - a * a.dot(b)).normalized()
	var B1 := (B_ - A_ * A_.dot(B_)).normalized()
	var fl := Basis(a, b1, a.cross(b1))
	var fw := Basis(A_, B1, A_.cross(B1))
	return fw * fl.inverse()


func _two_bone(b0: String, b1: String, a: Vector3, b: Vector3, c: Vector3, goal: Vector3, pole: Vector3) -> void:
	var l1 := a.distance_to(b)
	var l2 := b.distance_to(c)
	var d := clampf(a.distance_to(goal), 0.05, (l1 + l2) * 0.999)
	var dn := (goal - a).normalized()
	var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var pdir := (pole - dn * pole.dot(dn)).normalized()
	var nb := a + dn * (l1 * ca) + pdir * (l1 * sqrt(maxf(0.0, 1.0 - ca * ca)))
	var g0 := _global(b0).basis.orthonormalized()
	_set_global_basis(b0, _swing(b - a, nb - a) * g0)
	var b2 := _global(b1).origin
	var c2 := _global(sk.get_bone_name(sk.find_bone(b1) + 1)).origin
	var g1 := _global(b1).basis.orthonormalized()
	_set_global_basis(b1, _swing(c2 - b2, (a + dn * d) - b2) * g1)


func _swing(u: Vector3, v: Vector3) -> Basis:
	var un := u.normalized()
	var vn := v.normalized()
	var ax := un.cross(vn)
	if ax.length() < 1e-6:
		return Basis.IDENTITY
	return Basis(ax.normalized(), un.angle_to(vn))


## Eixos de dobra dos dedos no repouso (para o lado da palma, onde fica o polegar).
func _prepare_fingers() -> void:
	for s in ["l", "r"]:
		var hand := sk.get_bone_global_rest(sk.find_bone("hand_" + s)).origin
		var mid := sk.get_bone_global_rest(sk.find_bone("middle_01_" + s)).origin
		var lat := sk.get_bone_global_rest(sk.find_bone("index_01_" + s)).origin - sk.get_bone_global_rest(sk.find_bone("pinky_01_" + s)).origin
		var n := (mid - hand).cross(lat).normalized()
		if (sk.get_bone_global_rest(sk.find_bone("thumb_03_" + s)).origin - mid).dot(n) < 0.0:
			n = -n
		if s == "r":
			var hb := sk.get_bone_global_rest(sk.find_bone("hand_r")).basis.orthonormalized().inverse()
			_hand_local = {"fing": (hb * (mid - hand)).normalized(), "palm": (hb * n).normalized(), "len": (mid - hand).length()}
		for f in ["index", "middle", "ring", "pinky", "thumb"]:
			for k in 3:
				var nm := "%s_%02d_%s" % [f, k + 1, s]
				var i := sk.find_bone(nm)
				var p0 := sk.get_bone_global_rest(i).origin
				var d := (sk.get_bone_global_rest(i + 1).origin - p0) if k < 2 else (p0 - sk.get_bone_global_rest(i - 1).origin)
				var ax := d.normalized().cross(n).normalized()
				_finger_axes[nm] = [i, sk.get_bone_global_rest(i).basis.orthonormalized().inverse() * ax]


func _curl(side: String, c: float, thumb := NAN) -> void:
	var full := {"thumb": [0.5, 0.7, 0.6], "index": [1.2, 1.4, 0.9], "middle": [1.25, 1.45, 0.95], "ring": [1.25, 1.45, 0.95], "pinky": [1.2, 1.35, 0.9]}
	for nm in _finger_axes:
		if not String(nm).ends_with("_" + side):
			continue
		var f: String = String(nm).split("_")[0]
		var k := int(String(nm).split("_")[1]) - 1
		var entry: Array = _finger_axes[nm]
		var i: int = entry[0]
		var ax: Vector3 = entry[1]
		var rest := sk.get_bone_rest(i).basis.get_rotation_quaternion()
		var amount := thumb if f == "thumb" and not is_nan(thumb) else c
		sk.set_bone_pose_rotation(i, rest * Quaternion(ax, float(full[f][k]) * amount))


# ------------------------------------------------------------------ rosto

func _load_face() -> void:
	var f := FileAccess.open(FACE_PATH, FileAccess.READ)
	if f == null:
		return
	face = JSON.parse_string(f.get_as_text())


func _index_face() -> void:
	if face.is_empty():
		return
	for mi in human.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if not (m.mesh is ArrayMesh) or (m.mesh as ArrayMesh).get_blend_shape_count() == 0:
			continue
		var idx := {}
		for k in face["keys"]:
			var i := m.find_blend_shape_by_name(k)
			if i >= 0:
				idx[k] = i
		if not idx.is_empty():
			_face_idx.append([m, idx])


## Valores do rosto no instante tt (captura do close); depois do celular, a reação: susto bom,
## sobrancelhas sobem, olhos abrem, o sorriso cresce e ele solta o ar.
func _face_values(tt: float) -> Dictionary:
	var out := {}
	if face.is_empty():
		return out
	var frames: Array = face["frames"]
	var keys: Array = face["keys"]
	var x := clampf((tt - (float(face["first_video_frame"]) - 1.0) / 30.0) * 30.0, 0.0, float(frames.size() - 1))
	# depois do fim da captura (~22 s) o rosto segura o último olhar baixo
	x = minf(x, 205.0)
	var i := int(floor(x))
	var k := x - i
	var a: Array = frames[i]
	var b: Array = frames[mini(i + 1, frames.size() - 1)]
	for j in keys.size():
		out[keys[j]] = lerpf(float(a[j]), float(b[j]), k)
	# o celular vibra: os olhos descem para ele
	var look := A.sr(tt, BUZZ + 0.15, BUZZ + 0.6)
	if look > 0.0:
		for s in ["Left", "Right"]:
			out["eyeLookDown" + s] = lerpf(float(out.get("eyeLookDown" + s, 0.0)), 0.75, look)
			out["eyeLookUp" + s] = 0.0
		out["eyeLookInLeft"] = lerpf(float(out.get("eyeLookInLeft", 0.0)), 0.12, look)
		out["eyeLookOutRight"] = lerpf(float(out.get("eyeLookOutRight", 0.0)), 0.12, look)
		out["browInnerUp"] = lerpf(float(out.get("browInnerUp", 0.0)), 0.25, look)
	if tt >= BACK - 0.2:
		var r := tt - BACK
		var surprise := A.sr(r, 0.0, 0.35) * (1.0 - 0.5 * A.sr(r, 1.4, 2.4))
		var smile := A.sr(r, 0.7, 2.2)
		var up := A.sr(r, 0.0, 0.5)
		for s in ["Left", "Right"]:
			out["eyeLookDown" + s] = lerpf(0.75, 0.05, up)
			out["eyeLookUp" + s] = 0.18 * up * (1.0 - smile * 0.6)
			out["eyeWide" + s] = 0.45 * surprise
			out["browOuterUp" + s] = 0.5 * surprise
			out["mouthSmile" + s] = 0.62 * smile
			out["cheekSquint" + s] = 0.38 * smile
			out["eyeSquint" + s] = 0.3 * smile
			out["mouthFrown" + s] = 0.0
			out["mouthPress" + s] = 0.0
			out["eyeBlink" + s] = maxf(0.0, float(out.get("eyeBlink" + s, 0.1)) * (1.0 - surprise)) + 0.9 * A.pulse(r, 1.75, 1.8, 1.86, 1.93)
		out["browInnerUp"] = 0.45 * surprise + 0.15 * smile
		out["jawOpen"] = 0.16 * surprise * (1.0 - smile) + 0.05 * A.pulse(r, 2.3, 2.45, 2.6, 2.9)
	return out


func _face_head(tt: float) -> Vector3:
	if face.is_empty():
		return Vector3.ZERO
	var heads: Array = face["head"]
	var x := clampf((tt - (float(face["first_video_frame"]) - 1.0) / 30.0) * 30.0, 0.0, minf(205.0, heads.size() - 1))
	var i := int(floor(x))
	var a: Array = heads[i]
	var b: Array = heads[mini(i + 1, heads.size() - 1)]
	var k := x - i
	var v := Vector3(lerpf(a[0], b[0], k), lerpf(a[1], b[1], k), lerpf(a[2], b[2], k))
	# vibração: baixa a cabeça para o celular; reação: ergue e acena de leve
	v.x += 0.22 * A.sr(tt, BUZZ + 0.3, BUZZ + 1.1) * (1.0 - A.sr(tt, BACK + 0.05, BACK + 0.7))
	if tt >= BACK:
		var r := tt - BACK
		v.x += -0.06 * A.sr(r, 0.0, 0.4) + 0.05 * A.pulse(r, 2.2, 2.5, 2.7, 3.2)
		v.y += 0.04 * sin(r * 1.7) * A.sr(r, 1.0, 2.0)
	return v


func _apply_face(tt: float) -> void:
	var vals := _face_values(tt)
	for ft in _face_idx:
		var m: MeshInstance3D = ft[0]
		var idx: Dictionary = ft[1]
		for k in idx:
			m.set_blend_shape_value(idx[k], clampf(float(vals.get(k, 0.0)), 0.0, 1.0))


# ------------------------------------------------------------------ objetos

func _hand(side: String) -> Transform3D:
	var g := _global("hand_" + side)
	var m := _global("middle_01_" + side)
	return Transform3D(g.basis.orthonormalized(), g.origin.lerp(m.origin, 0.55))


## Sem mocap os objetos nunca são "soltos da mão": ficam onde o setup colocou. _fall não é mais chamado.
func _prepare_drops() -> void:
	pass


## Posição de um objeto solto: lançamento do ponto e velocidade da mão, gravidade, um quique
## amortecido e repouso.
func _fall(name: String, tt: float, rest_y: float, bounce := 0.25) -> Vector3:
	var d: Dictionary = _drops[name]
	var tau := tt - float(d["t"])
	var p0: Vector3 = d["p"]
	var v: Vector3 = d["v"]
	v = v.limit_length(3.0)
	var g := 9.8
	# instante do primeiro toque no chão
	var a := 0.5 * g
	var disc := v.y * v.y + 4.0 * a * (p0.y - rest_y)
	var t1 := (v.y + sqrt(maxf(disc, 0.0))) / (2.0 * a)
	if tau < t1:
		return Vector3(p0.x + v.x * tau, p0.y + v.y * tau - a * tau * tau, p0.z + v.z * tau)
	var hit := Vector3(p0.x + v.x * t1, rest_y, p0.z + v.z * t1)
	var vy := (g * t1 - v.y) * bounce
	var t2 := 2.0 * vy / g
	var u := tau - t1
	var slide := Vector3(v.x, 0, v.z) * 0.15
	if u < t2:
		return hit + slide * u + Vector3(0, vy * u - a * u * u, 0)
	return hit + slide * t2


func _update_props(tt: float) -> void:
	# sem mocap os objetos (chaves/papel/capacete/mochila) não têm mão que os segure: ficam invisíveis.
	# O celular aparece no close pela _hold_phone_sem_corpo e _update_actor.
	for nm in ["Chaves", "Papel", "Capacete", "Mochila"]:
		var n: Node3D = props.get(nm)
		if n != null:
			n.visible = false
	var buzz := A.pulse(tt, BUZZ, BUZZ + 0.05, BUZZ + 0.45, BUZZ + 0.5) + A.pulse(tt, BUZZ + 0.75, BUZZ + 0.8, BUZZ + 1.2, BUZZ + 1.25)
	var awake := A.sr(tt, BUZZ, BUZZ + 0.1) * (1.0 - A.sr(tt, BACK + 2.0, BACK + 3.0))
	phone.set_time(tt - CHAT if tt >= CHAT else -1.0, awake)
	if tt < INSERT - 0.7 or tt >= BACK + 0.4:
		phone.visible = false
	return

# ------------------------------------------------------------------ câmera

func _update_camera(tt: float) -> void:
	var key: SpotLight3D = lights["rosto"]
	var rim: OmniLight3D = lights["contra"]
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	if tt < CUT:
		# plano aberto: a câmera acompanha o estagiário da porta até a cama, com atraso suave
		var px := 0.0
		for dt in [-0.6, -0.3, 0.0, 0.3, 0.6]:
			px += _caminho(clampf(tt + dt, 0.0, CUT)).x / 5.0
		camera.near = 0.05
		camera.far = 60.0
		camera.fov = 34.0
		var cx := clampf(px * 0.8, -0.4, 0.9)
		camera.global_position = Vector3(cx, 1.3, 4.1)
		camera.look_at(Vector3(cx * 0.9, 0.95, 1.0), Vector3.UP)
		key.light_energy = 0.0
		rim.light_energy = 0.0
		return
	camera.near = 0.03
	camera.far = 30.0
	var hpos := _global("head").origin + Vector3(0, 0.08, 0)
	var fwd := Basis(Vector3.UP, _curve(OLHAR, tt)) * Vector3(0, 0, 1)
	var left := Vector3.UP.cross(fwd).normalized()
	if tt >= INSERT and tt < BACK and phone != null:
		# o olhar dele: de frente para a tela, que ocupa quase o quadro; aproxima devagar enquanto as mensagens chegam
		var ph := phone.global_transform
		var eyes := hpos + fwd * 0.06
		var dir := (ph.basis.z * 0.88 + (eyes - ph.origin).normalized() * 0.12).normalized()
		var dist := lerpf(0.33, 0.255, A.sr(tt, INSERT, BACK))
		var hand_cam := Vector3(sin(tt * 0.7) * 0.0012, sin(tt * 0.9 + 0.5) * 0.001, 0)
		camera.global_position = ph.origin + dir * dist + ph.basis.y * 0.004 + hand_cam
		camera.look_at(ph.origin + ph.basis.y * 0.004, ph.basis.y.rotated(dir, -0.03))
		camera.fov = 40.0
	else:
		# close frontal parado, lente longa
		var drift := Vector3(sin(tt * 0.31) * 0.002, sin(tt * 0.47 + 1.0) * 0.0015, 0)
		camera.global_position = hpos + fwd * 0.82 + Vector3(0, -0.06, 0) + drift
		camera.look_at(hpos + Vector3(0, -0.1, 0), Vector3.UP)
		camera.fov = 25.0
	key.global_position = hpos + fwd * 0.75 - left * 0.5 + Vector3(0, 0.3, 0)
	key.look_at(hpos, Vector3.UP)
	rim.global_position = hpos - fwd * 0.4 + left * 0.3 + Vector3(0, 0.25, 0)
	var ins := 1.0 if (tt >= INSERT and tt < BACK) else 0.0
	key.light_energy = lerpf(1.3, 0.22, ins)
	rim.light_energy = lerpf(0.7, 0.25, ins)


# ------------------------------------------------------------------ som

func _build_audio() -> void:
	amb = AudioStreamPlayer.new()
	add_child(amb)
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx.append(p)


func _stream(nm: String) -> AudioStream:
	if not _streams.has(nm):
		var s: AudioStream = null
		for ext in [".ogg", ".wav"]:
			var path := String(AUDIO_DIR + nm + ext)
			if Arquivos.existe(path):
				s = Arquivos.audio(path)
				break
		_streams[nm] = s
	return _streams[nm]


func _sfx_play(nm: String, db: float) -> void:
	var s := _stream(nm)
	if s == null:
		return
	var p: AudioStreamPlayer = _sfx[0]
	for c in _sfx:
		if not c.playing:
			p = c
			break
	p.stream = s
	p.volume_db = db
	p.play()


func _play_amb() -> void:
	var s := _stream("ambiente_noite")
	if s == null or amb.playing:
		return
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	amb.stream = s
	amb.volume_db = -14.0
	amb.play()


func _run_cues() -> void:
	for c in CUES:
		var at: float = c[0]
		var cue_name := String(c[1])
		if t >= at and _last_t < at and not _cue_done.has(cue_name + str(at)):
			_cue_done[cue_name + str(at)] = true
			_sfx_play(cue_name, float(c[2]))
			if footfall != null:
				if cue_name == "capacete_chao" and props.has("Capacete"):
					var cp := (props["Capacete"] as Node3D).global_position
					footfall.land(Vector3(cp.x, FLOOR_Y, cp.z), 4.2)
				elif cue_name == "mochila_chao" and props.has("Mochila"):
					var mp := (props["Mochila"] as Node3D).global_position
					footfall.land(Vector3(mp.x, FLOOR_Y, mp.z), 4.8)
	_last_t = t
