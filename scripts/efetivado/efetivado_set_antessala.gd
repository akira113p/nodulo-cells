class_name EfetivadoSetAntessala
extends EfetivadoSet
## A antessala do Núcleo: o fim do Data Center no subsolo e o começo da cena 3D. É o mesmo
## lugar nos dois mundos: no 2D (scripts/world/dc_sacrificio.gd) este cenário é renderizado ao
## vivo, pequeno, em pixel-art, atrás dos sprites, com a câmera seguindo a câmera do jogo; na
## transição a câmera sai do plano e vira a cena 3D (planos 0 a 3).
##
## Parede de painéis azul-petróleo com colunas de aço, passarela no alto, luminárias penduradas,
## racks de servidores piscando, o armário iluminado, a mesa de controle, o painel com a
## integridade do banco e, no meio, a porta do Núcleo: o anel de gomos ("vértebras") com as
## três luzes vermelhas e a porta redonda com veios dourados que acendem quando o Núcleo chama.
## Coordenadas locais: x = 0 no meio da porta, chão em y = 0, z = 0 na linha onde os
## personagens andam (a parede fica em z = -2,6).

const WALL_Z := -2.6
const DOOR_Y := 2.3
const RING_R := 2.15
const DOOR_R := 1.72
const SEGMENTS := 44
## leitor de crachá na coluna direita da porta
const READER := Vector3(2.8, 1.32, -1.9)
const STEEL := Color("#0e1a1c")
const RED := Color("#ff3a24")
const GOLD := Color("#ffc65a")
const GREEN := Color("#4dff8a")
const TEAL := Color("#3fd6c8")

## clima: alarme (vermelho, giroflex), carga (o Núcleo chamando) e calma (verde, epílogo)
var alarm := 1.0
var charge := 0.0
var calm := 0.0
var _t := 0.0
var _segs: Array[StandardMaterial3D] = []
var _seam: StandardMaterial3D
var _emblem: StandardMaterial3D
var _red_lights: Array[StandardMaterial3D] = []
## [pivô, SpotLight3D, material da cúpula, material do facho]
var _beacons: Array = []
## [material, fase]
var _leds: Array = []
var _screen_mats: Array[StandardMaterial3D] = []
var _screen_alarm: Texture2D
var _screen_calm: Texture2D
var _status_big: Label3D
var _status_small: Label3D
var _status_bg: StandardMaterial3D
var _status_bar: MeshInstance3D
var _sign: Label3D
var _door_light: OmniLight3D
var _door: Node3D
var _door_glow: MeshInstance3D
var _reader: StandardMaterial3D
var _door_sparks: CPUParticles3D
var _ceiling_sparks: CPUParticles3D
var _motes: CPUParticles3D
var _shafts: Array[StandardMaterial3D] = []
var _bulbs: Array[StandardMaterial3D] = []
var _spark_timer := 0.0
var _last_vt := 0.0
var _reader_ok := false
var _open := 0.0


func build() -> void:
	_build_room()
	_build_door()
	_build_left()
	_build_right()
	_build_overhead()
	_build_cables()
	_build_fx()
	obj["fog"] = fog_cloud(12, Vector3(-10, 0.2, -2.3), Vector3(11, 1.6, -0.4), Color("#2a5458"), 0.09, Vector2(2.5, 5.0), 41, 0.12)
	set_mood(1.0, 0.0, 0.0)


# ---------------------------------------------------------------- sala

func _build_room() -> void:
	# chão de chapas de aço
	var plate_paint := func(x: int, y: int) -> Color:
		var lx := x % 64
		var ly := y % 64
		if lx < 2 or ly < 2:
			return Color("#06090a")
		var bolt := Vector2(lx - 7, ly - 7).length() < 2.2 or Vector2(lx - 57, ly - 57).length() < 2.2
		if bolt:
			return Color("#33403f")
		var c := Color("#1b2526") if ((x >> 6) + (y >> 6)) % 2 == 0 else Color("#172021")
		return c.lightened(0.025 * float((x * 7 + y * 13) % 5))
	var plates := painted(128, 128, plate_paint)
	add(plane(24, 8), std(Color.WHITE, 0.42, 0.55, {"texture": plates, "uv": Vector3(20, 6.67, 1)}), Vector3(0.6, 0, -0.6))
	# faixa zebrada no chão na frente da porta
	var stripe_paint := func(x: int, y: int) -> Color:
		return Color("#c9a227") if ((x + y) >> 4) % 2 == 0 else Color("#141414")
	var stripes := painted(256, 16, stripe_paint)
	add(quad(6.0, 0.32), std(Color.WHITE, 0.7, 0.1, {"texture": stripes}), Vector3(0, 0.004, -1.45), Vector3(-PI / 2, 0, 0))
	# parede de painéis azul-petróleo (grelhas de ventilação e rebites)
	var wall_paint := func(x: int, y: int) -> Color:
		var lx := x % 64
		var ly := y % 64
		var gx := x >> 6
		var gy := y >> 6
		var c := Color("#1f5f63") if (gx * 3 + gy) % 4 != 0 else Color("#19525a")
		if lx < 2 or ly < 2:
			return Color("#0a2325")
		if lx < 4 or ly < 4:
			return c.lightened(0.14)
		if lx > 60 or ly > 60:
			return c.darkened(0.28)
		if (gx + gy * 2) % 5 == 1 and lx > 12 and lx < 52 and ly > 14 and ly < 50 and ly % 6 < 2:
			return c.darkened(0.5)
		if (lx == 8 or lx == 56) and (ly == 8 or ly == 56):
			return c.lightened(0.3)
		return c.darkened(0.035 * float((x * 13 + y * 7) % 4))
	var wall_tex := painted(256, 256, wall_paint)
	add(quad(24, 10), std(Color.WHITE, 0.55, 0.35, {"texture": wall_tex, "uv": Vector3(10, 4.1667, 1)}), Vector3(0.6, 5.0, WALL_Z))
	# rodapé escuro e as paredes do fim da sala
	add(box(24, 0.35, 0.12), std(Color("#091314"), 0.6, 0.5), Vector3(0.6, 0.175, WALL_Z + 0.06))
	add(box(0.6, 10, 5.0), std(Color("#0b1617"), 0.6, 0.4), Vector3(-10.6, 5.0, -0.2))
	add(box(0.6, 10, 5.0), std(Color("#0b1617"), 0.6, 0.4), Vector3(12.0, 5.0, -0.2))
	# colunas de aço com um filete de luz
	var pillar := std(STEEL, 0.4, 0.75)
	var trim := emissive(TEAL, 0.55)
	for x in [-9.4, -6.3, 6.3, 9.4]:
		add(box(0.55, 10.0, 0.45), pillar, Vector3(x, 5.0, WALL_Z + 0.22))
		add(box(0.05, 8.6, 0.03), trim, Vector3(x + 0.17, 4.6, WALL_Z + 0.46))
	# moldura de concreto da porta (com zebrado nas bordas de dentro)
	var frame := std(Color("#283032"), 0.82, 0.1)
	var zebra_paint := func(x: int, y: int) -> Color:
		return Color("#c9a227") if ((x + y) >> 3) % 2 == 0 else Color("#141414")
	var zebra := std(Color.WHITE, 0.7, 0.1, {"texture": painted(16, 512, zebra_paint)})
	for side in [-1.0, 1.0]:
		add(box(0.9, 5.6, 0.7), frame, Vector3(side * 3.05, 2.8, WALL_Z + 0.3))
		add(box(0.1, 5.6, 0.72), zebra, Vector3(side * 2.63, 2.8, WALL_Z + 0.3))
	add(box(7.0, 0.9, 0.7), frame, Vector3(0, 5.95, WALL_Z + 0.3))
	# fundo escuro do vão redondo
	add(cyl(2.55, 2.55, 0.05, 64), std(Color("#030506"), 0.9, 0.0), Vector3(0, DOOR_Y, WALL_Z + 0.05), Vector3(PI / 2, 0, 0))


# ---------------------------------------------------------------- porta do Núcleo

func _build_door() -> void:
	var ring_g := group(Vector3(0, DOOR_Y, WALL_Z + 0.45))
	var dark := std(Color("#0b1517"), 0.45, 0.75)
	torus_xy(RING_R, 0.12, Vector3.ZERO, dark, ring_g, 96)
	var seg_mesh := sphere(1.0, 14)
	var seg_body := std(Color("#11212a"), 0.38, 0.7)
	var lamp_mesh := box(0.16, 0.035, 0.03)
	for i in range(SEGMENTS):
		var a := TAU * i / SEGMENTS
		add(seg_mesh, seg_body, Vector3(cos(a), sin(a), 0) * (RING_R + 0.02) + Vector3(0, 0, 0.05), Vector3(0, 0, a), Vector3(0.36, 0.17, 0.32), ring_g)
		# a luzinha de cada gomo (varredura no alarme, acende em sequência quando o Núcleo chama)
		var m := emissive(GOLD, 0.0)
		_segs.append(m)
		add(lamp_mesh, m, Vector3(cos(a), sin(a), 0) * (RING_R + 0.02) + Vector3(0, 0, 0.215), Vector3(0, 0, a), Vector3.ONE, ring_g)
	torus_xy(RING_R - 0.33, 0.035, Vector3(0, 0, 0.02), std(Color("#2b5258"), 0.35, 0.8), ring_g)
	torus_xy(RING_R + 0.32, 0.07, Vector3(0, 0, -0.05), dark, ring_g)
	# três luzinhas vermelhas no alto do anel
	for i in range(3):
		var a := PI * (0.38 + 0.12 * i)
		var m := emissive(RED, 3.0)
		_red_lights.append(m)
		add(sphere(0.05, 8), m, Vector3(cos(a), sin(a), 0) * (RING_R + 0.32) + Vector3(0, 0, 0.12), Vector3.ZERO, Vector3.ONE, ring_g)
	# a porta: disco de aço com veios dourados e o ícone do banco de dados no meio
	_door = group(Vector3(0, DOOR_Y, WALL_Z + 0.32))
	add(cyl(DOOR_R, DOOR_R, 0.22, 64), std(Color("#141d20"), 0.32, 0.85), Vector3.ZERO, Vector3(PI / 2, 0, 0), Vector3.ONE, _door)
	_seam = emissive(GOLD, 0.0)
	for r in [0.62, 1.08, 1.5]:
		torus_xy(r, 0.016, Vector3(0, 0, 0.115), _seam, _door, 64)
	for i in range(8):
		var a := TAU * i / 8 + PI / 8
		var mid := 0.62 + (DOOR_R - 0.66) * 0.5
		add(box(0.026, DOOR_R - 0.66, 0.02), _seam, Vector3(cos(a), sin(a), 0) * mid + Vector3(0, 0, 0.115), Vector3(0, 0, a - PI / 2), Vector3.ONE, _door)
	add(cyl(0.44, 0.44, 0.06, 6), std(Color("#1d2a2d"), 0.3, 0.9), Vector3(0, 0, 0.13), Vector3(PI / 2, 0, PI / 6), Vector3.ONE, _door)
	_emblem = emissive(GOLD, 0.5)
	for k in range(3):
		add(cyl(0.21, 0.21, 0.085, 24), _emblem, Vector3(0, -0.15 + k * 0.15, 0.17), Vector3.ZERO, Vector3(1, 1, 0.35), _door)
	# a luz de dentro (quando abre e quando o Núcleo chama)
	_door_glow = glow_sprite(GOLD, 6.5, 0.0, Vector3(0, DOOR_Y, WALL_Z + 0.9))
	_door_light = OmniLight3D.new()
	_door_light.position = Vector3(0, DOOR_Y - 0.3, WALL_Z + 1.4)
	_door_light.light_color = GOLD
	_door_light.omni_range = 9.0
	_door_light.light_energy = 0.0
	add_child(_door_light)
	# letreiro acima da porta
	add(box(5.8, 0.62, 0.08), std(Color("#0a1012"), 0.6, 0.4), Vector3(0, 5.95, WALL_Z + 0.7))
	_sign = Label3D.new()
	_sign.text = "NÚCLEO  ·  BANCO DE DADOS CENTRAL"
	_sign.font_size = 72
	_sign.pixel_size = 0.0036
	_sign.outline_size = 0
	_sign.modulate = GOLD
	_sign.position = Vector3(0, 5.95, WALL_Z + 0.75)
	add_child(_sign)
	# leitor de crachá na coluna direita
	var reader_g := group(READER)
	add(box(0.2, 0.3, 0.08), std(Color("#0b1112"), 0.4, 0.6), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, reader_g)
	_reader = emissive(RED, 2.6)
	add(quad(0.13, 0.09), _reader, Vector3(0, 0.06, 0.042), Vector3.ZERO, Vector3.ONE, reader_g)
	add(box(0.13, 0.015, 0.02), std(Color("#2b3436"), 0.4, 0.8), Vector3(0, -0.07, 0.045), Vector3.ZERO, Vector3.ONE, reader_g)
	obj["reader"] = reader_g


# ---------------------------------------------------------------- lado esquerdo

func _build_left() -> void:
	# armário iluminado com os dois globos de luz atrás do vidro (o da sala azul)
	var case_g := group(Vector3(-4.9, 1.8, WALL_Z + 0.25))
	add(box(1.3, 1.4, 0.34), std(Color("#123335"), 0.4, 0.6), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, case_g)
	add(quad(1.08, 1.12), emissive(Color("#9fd0c4"), 0.45), Vector3(0, 0, 0.175), Vector3.ZERO, Vector3.ONE, case_g)
	var brass := std(Color("#b08a4a"), 0.3, 0.9)
	for gx in [-0.26, 0.26]:
		var bulb := emissive(Color("#fff1d6"), 2.2)
		_bulbs.append(bulb)
		add(sphere(0.11, 16), bulb, Vector3(gx, 0.22, 0.08), Vector3.ZERO, Vector3.ONE, case_g)
		add(cyl(0.015, 0.015, 0.38, 8), brass, Vector3(gx, -0.07, 0.08), Vector3.ZERO, Vector3.ONE, case_g)
		add(cyl(0.065, 0.075, 0.05, 12), brass, Vector3(gx, -0.28, 0.08), Vector3.ZERO, Vector3.ONE, case_g)
	var frame_m := std(Color("#0d2a2c"), 0.4, 0.7)
	for fx in [-0.65, 0.0, 0.65]:
		add(box(0.05, 1.4, 0.05), frame_m, Vector3(fx, 0, 0.19), Vector3.ZERO, Vector3.ONE, case_g)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.7, 0.9, 0.88, 0.12)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	add(quad(1.3, 1.4), glass, Vector3(0, 0, 0.2), Vector3.ZERO, Vector3.ONE, case_g)
	var warm := OmniLight3D.new()
	warm.position = Vector3(-4.9, 2.0, WALL_Z + 0.8)
	warm.light_color = Color("#ffd9a0")
	warm.light_energy = 0.9
	warm.omni_range = 3.0
	add_child(warm)
	# gavetas embaixo
	var drawer := std(Color("#1d5d61"), 0.45, 0.4)
	var knob := std(Color("#9fb8b8"), 0.3, 0.9)
	for i in range(2):
		for k in range(2):
			var p := Vector3(-5.22 + k * 0.64, 0.28 + i * 0.42, WALL_Z + 0.3)
			add(box(0.58, 0.36, 0.1), drawer, p)
			add(sphere(0.025, 8), knob, p + Vector3(0, 0, 0.06))
	# racks de servidores
	for x in [-8.75, -8.1, -7.45]:
		_rack(x)
	# canos que descem pela parede
	var pipe := std(Color("#123c40"), 0.35, 0.8)
	for x in [-3.9, -2.95]:
		add(cyl(0.07, 0.07, 10, 12), pipe, Vector3(x, 5.0, WALL_Z + 0.12))
	# grade de ventilação
	add(box(0.9, 0.7, 0.05), std(Color("#0b2224"), 0.5, 0.6), Vector3(-1.6 - 5.5, 3.6, WALL_Z + 0.03))
	for i in range(10):
		add(box(0.03, 0.62, 0.06), std(Color("#163f42"), 0.4, 0.7), Vector3(-7.5 + i * 0.09, 3.6, WALL_Z + 0.05))


func _rack(x: float) -> void:
	var rack_paint := func(px: int, py: int) -> Color:
		if px < 3 or px > 60 or py < 4 or py > 251:
			return Color("#2a3134")
		if py % 14 == 0:
			return Color("#07090a")
		if py % 14 == 7 and px % 6 < 2 and px > 8 and px < 34:
			return Color("#2a3a2f")
		return Color("#151a1c") if int(py / 14.0) % 3 != 0 else Color("#1b2124")
	var led_paint := func(px: int, py: int) -> Color:
		if px < 3 or px > 60 or py < 4 or py > 251:
			return Color.BLACK
		if py % 14 >= 6 and py % 14 <= 8 and px % 6 < 2 and px > 8 and px < 34:
			var h := (px * 31 + py * 17) % 7
			return [Color("#3dff7a"), Color("#3dff7a"), Color("#3aa8ff"), Color("#ffb13a"), Color("#3dff7a"), Color("#ff4a3a"), Color("#3aa8ff")][h]
		return Color.BLACK
	var m := std(Color.WHITE, 0.5, 0.5, {"texture": painted(64, 256, rack_paint)})
	m.emission_enabled = true
	m.emission_texture = painted(64, 256, led_paint)
	m.emission_energy_multiplier = 2.2
	_leds.append([m, absf(x) * 3.7])
	add(box(0.6, 2.2, 0.85), m, Vector3(x, 1.1, WALL_Z + 0.48))
	add(box(0.64, 0.06, 0.88), std(Color("#2a3134"), 0.4, 0.8), Vector3(x, 2.23, WALL_Z + 0.48))


# ---------------------------------------------------------------- lado direito

func _build_right() -> void:
	# mesa de controle com três monitores (o banco caindo em vermelho; no epílogo, verde)
	_screen_alarm = _screen_texture(true)
	_screen_calm = _screen_texture(false)
	var desk := std(Color("#16282a"), 0.5, 0.5)
	add(box(2.4, 0.08, 0.8), desk, Vector3(4.7, 0.86, -1.75))
	add(box(2.3, 0.78, 0.06), desk, Vector3(4.7, 0.45, -2.1))
	for x in [3.62, 5.78]:
		add(box(0.06, 0.82, 0.7), desk, Vector3(x, 0.43, -1.75))
	for i in range(3):
		var sx := 3.95 + i * 0.75
		var yaw := (1.0 - i) * 0.22
		var mon := group(Vector3(sx, 1.28, -1.95), Vector3(0, yaw, 0))
		add(box(0.68, 0.44, 0.04), std(Color("#0b1112"), 0.4, 0.6), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, mon)
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color.BLACK
		sm.emission_enabled = true
		sm.emission_texture = _screen_alarm
		sm.emission_energy_multiplier = 1.6
		_screen_mats.append(sm)
		add(quad(0.62, 0.38), sm, Vector3(0, 0, 0.022), Vector3.ZERO, Vector3.ONE, mon)
		add(box(0.05, 0.36, 0.05), desk, Vector3(0, -0.36, -0.02), Vector3.ZERO, Vector3.ONE, mon)
	var fill := OmniLight3D.new()
	fill.position = Vector3(4.7, 1.5, -1.3)
	fill.light_color = TEAL
	fill.light_energy = 0.7
	fill.omni_range = 3.2
	add_child(fill)
	obj["console_light"] = fill
	# cadeira
	var chair := std(Color("#0e1416"), 0.6, 0.3)
	add(box(0.5, 0.08, 0.5), chair, Vector3(4.6, 0.5, -1.0))
	add(box(0.5, 0.6, 0.07), chair, Vector3(4.6, 0.85, -0.76), Vector3(-0.12, 0, 0))
	add(cyl(0.03, 0.03, 0.44, 8), chair, Vector3(4.6, 0.25, -1.0))
	# painel grande na parede: a integridade do banco de dados
	_status_bg = emissive(Color("#2a0705"), 1.0)
	add(box(2.8, 1.6, 0.08), std(Color("#0a1012"), 0.6, 0.4), Vector3(4.7, 3.55, WALL_Z + 0.06))
	add(quad(2.6, 1.4), _status_bg, Vector3(4.7, 3.55, WALL_Z + 0.11))
	_status_small = _label("INTEGRIDADE DO BANCO DE DADOS", 40, 0.0042, Vector3(4.7, 4.06, WALL_Z + 0.13))
	_status_big = _label("3%", 160, 0.0058, Vector3(4.7, 3.48, WALL_Z + 0.13))
	_status_bar = add(box(2.3, 0.1, 0.02), emissive(RED, 2.0), Vector3(4.7, 3.0, WALL_Z + 0.13))
	# feixe de canos que dobra à direita e os racks do fundo
	var pipe := std(Color("#123c40"), 0.35, 0.8)
	for i in range(5):
		var x := 6.75 + i * 0.1
		add(cyl(0.04, 0.04, 4.6, 10), pipe, Vector3(x, 6.4 - i * 0.12, WALL_Z + 0.1))
		add(cyl(0.04, 0.04, 1.4 + i * 0.12, 10), pipe, Vector3(x + 0.7 + i * 0.06, 4.1 - i * 0.12, WALL_Z + 0.1), Vector3(0, 0, PI / 2))
	for x in [7.6, 8.25, 8.9, 10.4, 11.05]:
		_rack(x)


func _label(text: String, size: int, pixel: float, pos: Vector3) -> Label3D:
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = size
	lb.pixel_size = pixel
	lb.outline_size = 0
	lb.modulate = RED
	lb.position = pos
	add_child(lb)
	return lb


## Tela de monitor com linhas de "código" (vermelhas no alarme, verdes no epílogo).
func _screen_texture(alert: bool) -> Texture2D:
	var paint := func(x: int, y: int) -> Color:
		var row := y / 6
		if y % 6 > 2 or x < 4 or x > 123 or y < 4 or y > 75:
			return Color("#020707")
		var length := 20 + (row * 37 + 11) % 90
		if x > length:
			return Color("#020707")
		if alert:
			return Color("#ff4a3a") if (row * 7) % 5 < 3 else Color("#ffb13a")
		return Color("#4dff8a") if (row * 7) % 5 < 4 else TEAL
	return painted(128, 80, paint)


# ---------------------------------------------------------------- no alto

func _build_overhead() -> void:
	# passarela de grade com guarda-corpo
	var grate := std(Color("#1a2224"), 0.5, 0.7)
	add(box(23.0, 0.1, 1.1), grate, Vector3(0.6, 5.4, WALL_Z + 0.75))
	var rail := std(Color("#24302f"), 0.45, 0.75)
	add(cyl(0.025, 0.025, 23.0, 8), rail, Vector3(0.6, 6.45, WALL_Z + 1.28), Vector3(0, 0, PI / 2))
	add(cyl(0.02, 0.02, 23.0, 8), rail, Vector3(0.6, 5.95, WALL_Z + 1.28), Vector3(0, 0, PI / 2))
	var x := -10.4
	while x < 11.6:
		add(cyl(0.022, 0.022, 1.05, 6), rail, Vector3(x, 5.95, WALL_Z + 1.28))
		x += 1.2
	# canos horizontais e bandejas de cabo
	var pipe := std(Color("#123c40"), 0.35, 0.8)
	for y in [7.05, 7.35]:
		add(cyl(0.09, 0.09, 23.0, 12), pipe, Vector3(0.6, y, WALL_Z + 0.2), Vector3(0, 0, PI / 2))
	add(box(23.0, 0.12, 0.5), std(Color("#101718"), 0.5, 0.6), Vector3(0.6, 7.8, WALL_Z + 0.5))
	# luminárias penduradas, com o facho de luz na poeira
	for lx in [-7.8, -4.6, 4.6, 7.8]:
		add(cyl(0.012, 0.012, 1.2, 6), rail, Vector3(lx, 8.0, -1.4))
		add(cyl(0.07, 0.42, 0.3, 16, true), std(Color("#1c2628"), 0.5, 0.6, {"double": true}), Vector3(lx, 7.3, -1.4))
		var bulb := emissive(Color("#cff4f4"), 3.0)
		_bulbs.append(bulb)
		add(sphere(0.09, 10), bulb, Vector3(lx, 7.2, -1.4))
		var shaft := StandardMaterial3D.new()
		shaft.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shaft.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shaft.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		shaft.cull_mode = BaseMaterial3D.CULL_DISABLED
		shaft.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		shaft.albedo_texture = _shaft_gradient()
		shaft.albedo_color = Color(0.7, 0.95, 1.0, 0.03)
		shaft.disable_fog = true
		_shafts.append(shaft)
		add(cyl(0.3, 1.25, 6.6, 20, true), shaft, Vector3(lx, 3.95, -1.4))
	# giroflex vermelhos nas colunas da porta (giram e varrem a sala)
	for side in [-1.0, 1.0]:
		var pivot := group(Vector3(side * 3.05, 5.15, WALL_Z + 0.75))
		var dome := emissive(RED, 3.0)
		add(sphere(0.13, 12), dome, Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.7, 1), pivot)
		var spot := SpotLight3D.new()
		spot.light_color = RED
		spot.spot_range = 11.0
		spot.spot_angle = 24.0
		spot.light_energy = 0.0
		spot.rotation = Vector3(-0.32, 0, 0)
		pivot.add_child(spot)
		var beam := StandardMaterial3D.new()
		beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		beam.cull_mode = BaseMaterial3D.CULL_DISABLED
		beam.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		beam.albedo_texture = _shaft_gradient()
		beam.albedo_color = Color(1.0, 0.2, 0.1, 0.0)
		beam.disable_fog = true
		# o facho sai da cúpula para a frente (o -Z do pivô), aberto como o cone da luz
		add(cyl(0.08, 1.6, 4.0, 16, true), beam, Vector3(0, -0.63, -1.9), Vector3(PI / 2 - 0.32, 0, 0), Vector3.ONE, pivot)
		_beacons.append([pivot, spot, dome, beam])


static func _shaft_gradient() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(0, 1)
	t.width = 4
	t.height = 64
	return t


# ---------------------------------------------------------------- cabos

func _build_cables() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var curves: Array = []
	# cabos grossos pelo chão, dos dois lados, entrando na base da porta
	for side in [-1.0, 1.0]:
		for k in range(3):
			var z := WALL_Z + 0.55 + k * 0.17
			var far: float = side * (10.2 - k * 0.6)
			var pts := [Vector3(far, 0.07, z), Vector3(side * 6.0, 0.07, z + 0.05), Vector3(side * 3.6, 0.08, z - 0.05),
				Vector3(side * 2.35, 0.25 + k * 0.1, WALL_Z + 0.5), Vector3(side * 1.4, 0.55 + k * 0.08, WALL_Z + 0.4)]
			curves.append({"pts": pts, "r": 0.075 - k * 0.012, "seg": 48, "pulse": 1.0})
	obj["floor_cables"] = add(tube_mesh(curves, 6), cable_mat(Color("#0c1112"), GOLD, 0.6, 1.6, 0.4))
	# cabos que pendem da passarela
	var hanging_curves: Array = []
	for hx in [-8.4, -5.6, 5.4, 8.6, 10.2]:
		var a := Vector3(hx, 5.35, WALL_Z + 1.2)
		var b := Vector3(hx + rng.randf_range(1.2, 2.2), 5.35, WALL_Z + 1.2)
		hanging_curves.append({"pts": sagging(rng, a, b, rng.randf_range(0.6, 1.4)), "r": 0.03, "seg": 20})
	add(tube_mesh(hanging_curves, 5), std(Color("#0a0f10"), 0.6, 0.3))


# ---------------------------------------------------------------- partículas

func _build_fx() -> void:
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_mat.vertex_color_use_as_albedo = true
	spark_mat.albedo_texture = halo_texture()
	spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	spark_mat.disable_fog = true
	spark_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var spark_mesh := QuadMesh.new()
	spark_mesh.size = Vector2(0.09, 0.09)
	spark_mesh.material = spark_mat
	var hot := Gradient.new()
	hot.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	hot.colors = PackedColorArray([Color(1, 1, 0.85, 1), Color(1, 0.62, 0.2, 1), Color(1, 0.25, 0.05, 0)])
	# faíscas em volta do anel quando o Núcleo chama
	_door_sparks = CPUParticles3D.new()
	_door_sparks.amount = 90
	_door_sparks.lifetime = 0.9
	_door_sparks.mesh = spark_mesh
	_door_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_door_sparks.emission_ring_axis = Vector3(0, 0, 1)
	_door_sparks.emission_ring_radius = RING_R + 0.1
	_door_sparks.emission_ring_inner_radius = RING_R - 0.1
	_door_sparks.emission_ring_height = 0.1
	_door_sparks.direction = Vector3(0, 0.4, 1)
	_door_sparks.spread = 70.0
	_door_sparks.initial_velocity_min = 1.5
	_door_sparks.initial_velocity_max = 4.5
	_door_sparks.radial_accel_min = 2.0
	_door_sparks.radial_accel_max = 6.0
	_door_sparks.gravity = Vector3(0, -7.0, 0)
	_door_sparks.scale_amount_min = 0.5
	_door_sparks.scale_amount_max = 1.4
	_door_sparks.color_ramp = hot
	_door_sparks.position = Vector3(0, DOOR_Y, WALL_Z + 0.6)
	_door_sparks.emitting = false
	add_child(_door_sparks)
	# luz baixa nas pontas da sala (no 2D a sala inteira aparece)
	for fx in [-8.2, 8.6]:
		var end_light := OmniLight3D.new()
		end_light.position = Vector3(fx, 3.2, 0.4)
		end_light.light_color = Color("#5fc8d0")
		end_light.light_energy = 0.55
		end_light.omni_range = 7.0
		add_child(end_light)
	# um painel do teto estourado soltando faíscas
	_ceiling_sparks = CPUParticles3D.new()
	_ceiling_sparks.amount = 40
	_ceiling_sparks.lifetime = 1.3
	_ceiling_sparks.explosiveness = 0.85
	_ceiling_sparks.mesh = spark_mesh
	_ceiling_sparks.direction = Vector3(0.3, -0.2, 0.6)
	_ceiling_sparks.spread = 60.0
	_ceiling_sparks.initial_velocity_min = 1.0
	_ceiling_sparks.initial_velocity_max = 3.4
	_ceiling_sparks.gravity = Vector3(0, -9.0, 0)
	_ceiling_sparks.color_ramp = hot
	_ceiling_sparks.position = Vector3(-6.9, 7.2, WALL_Z + 0.4)
	_ceiling_sparks.emitting = false
	_ceiling_sparks.one_shot = true
	add_child(_ceiling_sparks)
	# poeira flutuando na luz
	var mote_mat := spark_mat.duplicate() as StandardMaterial3D
	var mote_mesh := QuadMesh.new()
	mote_mesh.size = Vector2(0.035, 0.035)
	mote_mesh.material = mote_mat
	_motes = CPUParticles3D.new()
	_motes.amount = 120
	_motes.lifetime = 9.0
	_motes.preprocess = 9.0
	_motes.mesh = mote_mesh
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_motes.emission_box_extents = Vector3(10.5, 3.6, 1.6)
	_motes.position = Vector3(0.6, 3.6, -1.0)
	_motes.direction = Vector3(1, 0.3, 0)
	_motes.spread = 180.0
	_motes.initial_velocity_min = 0.03
	_motes.initial_velocity_max = 0.15
	_motes.gravity = Vector3.ZERO
	_motes.color = Color(0.75, 0.95, 1.0, 0.35)
	add_child(_motes)


# ---------------------------------------------------------------- clima

## Alarme (vermelho, giroflex, banco caindo), carga (o Núcleo chamando: os gomos acendem do
## chão para o alto, os veios da porta ficam dourados e soltam faíscas) e calma (tudo verde,
## o banco salvo).
func set_mood(p_alarm: float, p_charge: float, p_calm: float) -> void:
	alarm = clampf(p_alarm, 0.0, 1.0)
	charge = clampf(p_charge, 0.0, 1.5)
	calm = clampf(p_calm, 0.0, 1.0)


## Leitor de crachá: vermelho até ele passar o crachá.
func set_reader(ok: bool) -> void:
	_reader_ok = ok


## A porta destrava: gira um pouco, recua e a luz de dentro vaza (0..1).
func set_door_open(k: float) -> void:
	_open = clampf(k, 0.0, 1.0)


func _update(vt: float) -> void:
	var dt := clampf(vt - _last_vt, 0.0, 0.1)
	_last_vt = vt
	_t = vt
	var pulse := 0.5 + 0.5 * sin(vt * TAU)
	# gomos do anel: varredura vermelha lenta no alarme, acendem em sequência na carga, verdes na calma
	var scan := fmod(vt * 0.45, 1.0)
	for i in range(_segs.size()):
		var a := TAU * i / SEGMENTS
		var order := absf(wrapf(a + PI * 0.5, -PI, PI)) / PI
		var m := _segs[i]
		var lit := clampf((charge * 1.25 - order) / 0.18, 0.0, 1.0)
		var scan_d := absf(wrapf(float(i) / SEGMENTS - scan, -0.5, 0.5))
		var red := alarm * (1.0 - calm) * clampf(1.0 - scan_d / 0.05, 0.0, 1.0) * (1.0 - clampf(charge * 2.0, 0.0, 1.0))
		if calm > 0.01:
			m.emission = GREEN
			m.emission_energy_multiplier = calm * (1.4 + 0.5 * sin(vt * 2.0 + float(i) * 0.3))
		elif lit > 0.0:
			m.emission = GOLD
			m.emission_energy_multiplier = lit * (2.6 + 1.0 * charge + 0.6 * sin(vt * 30.0 + float(i)))
		else:
			m.emission = RED
			m.emission_energy_multiplier = 0.15 + red * 3.0
	_seam.emission = GOLD.lerp(GREEN, calm)
	_seam.emission_energy_multiplier = charge * (1.0 + 0.4 * sin(vt * 23.0)) + _open * 3.0 + calm * 0.9 + alarm * 0.12
	_emblem.emission = GOLD.lerp(GREEN, calm)
	_emblem.emission_energy_multiplier = 0.4 + charge * 1.8 + calm * 1.2 + _open * 1.5
	for k in range(_red_lights.size()):
		var on := calm < 0.5 and fmod(vt + k * 0.3, 1.4) < 1.0
		_red_lights[k].emission = RED if calm < 0.5 else GREEN
		_red_lights[k].emission_energy_multiplier = 3.2 if on else (1.6 if calm >= 0.5 else 0.2)
	var inside := clampf(charge * 0.8 + _open, 0.0, 1.6)
	EfetivadoSet.set_glow(_door_glow, inside * 0.2 + calm * 0.08, GOLD.lerp(GREEN, calm))
	_door_light.light_color = GOLD.lerp(GREEN, calm)
	_door_light.light_energy = inside * 1.8 + calm * 0.9
	_door.rotation.z = _open * 0.7
	_door.position.z = WALL_Z + 0.32 - _open * 0.25
	_door_sparks.emitting = charge > 0.15
	# giroflex
	for b in _beacons:
		var pivot: Node3D = b[0]
		var spot: SpotLight3D = b[1]
		var dome: StandardMaterial3D = b[2]
		var beam: StandardMaterial3D = b[3]
		var on := alarm * (1.0 - calm)
		pivot.rotation.y = vt * 4.2 + (PI if pivot.position.x > 0.0 else 0.0)
		spot.light_energy = on * 9.0
		spot.visible = on > 0.01
		dome.emission = RED if calm < 0.5 else Color("#1a2a28")
		dome.emission_energy_multiplier = 0.25 + on * 3.0
		# o facho só aparece de lado (de frente ele viraria um disco vermelho na tela)
		beam.albedo_color.a = on * 0.07 * pow(absf(sin(pivot.rotation.y)), 3.0)
	# monitores, painel de integridade e racks
	var tex := _screen_calm if calm > 0.5 else _screen_alarm
	for sm in _screen_mats:
		sm.emission_texture = tex
		sm.emission_energy_multiplier = 1.5 + (0.6 * pulse if calm < 0.5 else 0.0) + charge * 2.5 * float(int(vt * 17.0) % 2)
	if calm > 0.5:
		_status_big.text = "100%"
		_status_small.text = "BANCO DE DADOS  ·  ONLINE"
		_status_big.modulate = GREEN
		_status_small.modulate = GREEN
		_status_bg.emission = Color("#05210f")
		_status_bar.scale.x = 1.0
		(_status_bar.material_override as StandardMaterial3D).emission = GREEN
	elif charge > 0.1:
		_status_big.text = ["--%", "0%", "??%", "1%"][int(vt * 9.0) % 4]
		_status_small.text = "INTEGRIDADE DO BANCO DE DADOS"
		_status_big.modulate = RED if int(vt * 9.0) % 2 == 0 else GOLD
		_status_small.modulate = RED
		_status_bg.emission = Color("#2a0705")
		_status_bar.scale.x = 0.02
	else:
		var pct := maxi(1, 9 - int(vt / 3.5))
		_status_big.text = "%d%%" % pct
		_status_small.text = "INTEGRIDADE DO BANCO DE DADOS"
		var blink := 1.0 if fmod(vt, 1.0) < 0.7 else 0.35
		_status_big.modulate = Color(RED, blink)
		_status_small.modulate = RED
		_status_bg.emission = Color("#2a0705")
		_status_bar.scale.x = maxf(0.02, float(pct) / 100.0)
		(_status_bar.material_override as StandardMaterial3D).emission = RED
	_status_bg.emission_energy_multiplier = 1.0
	for l in _leds:
		var lm: StandardMaterial3D = l[0]
		var ph: float = l[1]
		lm.emission_energy_multiplier = 1.4 + 1.2 * float(int(vt * 6.0 + ph) % 3 == 0) - alarm * 0.5 * float(int(vt * 2.0 + ph) % 2)
	var reader_on := _reader_ok or calm > 0.5
	_reader.emission = GREEN if reader_on else RED
	_reader.emission_energy_multiplier = 2.6 if (reader_on or fmod(vt, 0.8) < 0.45) else 0.3
	_sign.modulate = GOLD.lerp(GREEN, calm)
	for s in _shafts:
		s.albedo_color = Color(0.7, 0.95, 1.0, 0.026 + 0.01 * calm)
	# um painel do teto estoura em faíscas de vez em quando enquanto o banco cai
	_spark_timer -= dt
	if alarm > 0.3 and calm < 0.5 and _spark_timer <= 0.0:
		_spark_timer = 1.6 + fmod(vt * 7.13, 2.4)
		_ceiling_sparks.restart()
		_ceiling_sparks.emitting = true
