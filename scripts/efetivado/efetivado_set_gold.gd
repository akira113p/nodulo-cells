class_name EfetivadoSetGold
extends EfetivadoSet
## Planos 4-12: a porta do Arquivo Central e o corredor dourado até o núcleo.
## A porta tem formato de buraco de fechadura (círculo em cima, reta embaixo)
## com molduras em camadas, faixa de nervuras e letreiro gravado, rodas de
## cofre dos dois lados e portas de vidro que deslizam; atrás, a sala azul.
## O corredor tem paredes com nervuras, arandelas laranja em pares, corrimão
## e piso de grade com faixa laranja; ao fundo, o núcleo de luz.

const THREAD_SHADER := preload("res://assets/shaders/efetivado_thread.gdshader")
const DOOR_R := 1.1
const DOOR_HW := 0.85
const DOOR_CY := 2.2
const ENGRAVING := "ARQUIVO CENTRAL  •  DUNDER MIFFLIN  •  SCRANTON"

var doors: Array[Node3D] = []
var streaks: Array[MeshInstance3D] = []
var threads: Array[MeshInstance3D] = []
var rays: Array[MeshInstance3D] = []


func build() -> void:
	_build_floor()
	_build_door()
	_build_corridor()
	_build_core()
	obj["fog"] = fog_cloud(46, Vector3(-5, 0.2, -1), Vector3(5, 5, 32), Color("#e2bd85"), 0.22, Vector2(3, 8), 21)
	fog_wind = Vector3(0, 0, -0.35)


# ---------------------------------------------------------------- piso

func _build_floor() -> void:
	var grate_paint := func(x: int, y: int) -> Color:
		if x % 16 < 2 or y % 16 < 2:
			return Color("#140d06")
		if (x / 4 + y / 4) % 2 == 0:
			return Color("#3a2a18")
		return Color("#33240f")
	var grate := painted(128, 128, grate_paint)
	var floor_mat := std(Color.WHITE, 0.35, 0.6, {"texture": grate, "uv": Vector3(6, 16, 1)})
	add(plane(11, 30), floor_mat, Vector3(0, 0, 15))
	var strip := emissive(Color("#ff7a26"), 2.4)
	for x in [-1.7, 1.7]:
		add(box(0.06, 0.02, 30), strip, Vector3(x, 0.011, 14))
	# corrimão dos dois lados da passarela (o de perto some no travelling lateral)
	var metal := std(Color("#2a2015"), 0.4, 0.8)
	for side in [-1.0, 1.0]:
		var rail := group(Vector3(side * 1.45, 0, 0))
		for z in range(4, 30, 2):
			add(cyl(0.022, 0.022, 1.0, 8), metal, Vector3(0, 0.5, z), Vector3.ZERO, Vector3.ONE, rail)
		for y in [0.95, 0.5]:
			add(cyl(0.02, 0.02, 26.0, 8), metal, Vector3(0, y, 17.0), Vector3(PI / 2, 0, 0), Vector3.ONE, rail)
		obj["rail_near" if side < 0 else "rail_far"] = rail


# ---------------------------------------------------------------- porta

static func keyhole(r: float, hw: float, cy: float, bottom := -0.05, n := 48) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var join := cy - sqrt(maxf(r * r - hw * hw, 0.0))
	var a0 := atan2(join - cy, hw)
	var a1 := PI - a0
	pts.append(Vector2(hw, bottom))
	for i in range(n + 1):
		var a := lerpf(a0, a1, float(i) / n)
		pts.append(Vector2(cos(a) * r, cy + sin(a) * r))
	pts.append(Vector2(-hw, bottom))
	return pts


func _csg_keyhole(r: float, hw: float, depth: float, z: float, mat: Material, op: int, bottom := -0.05) -> CSGPolygon3D:
	var p := CSGPolygon3D.new()
	p.polygon = keyhole(r, hw, DOOR_CY, bottom)
	p.mode = CSGPolygon3D.MODE_DEPTH
	p.depth = depth
	p.position = Vector3(0, 0, z)
	p.operation = op
	p.material = mat
	return p


func _build_door() -> void:
	var wall_mat := std(Color("#9a7742"), 0.45, 0.65)
	var gold := std(Color("#b98d4a"), 0.62, 0.55)
	var bronze := std(Color("#8f6f40"), 0.7, 0.45)
	# parede com o vão em buraco de fechadura
	var wall := CSGCombiner3D.new()
	add_child(wall)
	var slab := CSGBox3D.new()
	slab.size = Vector3(24, 10, 0.4)
	slab.position = Vector3(0, 5, -0.2)
	slab.material = wall_mat
	wall.add_child(slab)
	wall.add_child(_csg_keyhole(DOOR_R, DOOR_HW, 1.0, 0.5, wall_mat, CSGShape3D.OPERATION_SUBTRACTION, -0.2))
	# molduras em camadas, cada uma mais saliente
	for f in [[0.0, 0.14, 0.32, 0.3, gold], [0.3, 0.16, 0.22, 0.2, bronze], [0.68, 0.1, 0.14, 0.12, gold]]:
		var o: float = f[0]
		var t: float = f[1]
		var frame := CSGCombiner3D.new()
		add_child(frame)
		frame.add_child(_csg_keyhole(DOOR_R + o + t, DOOR_HW + o + t, f[2], f[3], f[4], CSGShape3D.OPERATION_UNION, -0.02))
		frame.add_child(_csg_keyhole(DOOR_R + o, DOOR_HW + o, f[2] + 0.2, f[3] + 0.1, f[4], CSGShape3D.OPERATION_SUBTRACTION, -0.3))
	# faixa de nervuras radiais e anéis concêntricos
	var band_r := 2.75
	var backing := TorusMesh.new()
	backing.inner_radius = band_r - 0.36
	backing.outer_radius = band_r + 0.36
	backing.rings = 96
	add(backing, bronze, Vector3(0, DOOR_CY, 0.0), Vector3(PI / 2, 0, 0), Vector3(1, 0.18, 1))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box(0.04, 0.52, 0.07)
	var ribs := 150
	mm.instance_count = ribs
	for i in range(ribs):
		var a := deg_to_rad(lerpf(-28.0, 208.0, float(i) / (ribs - 1)))
		var basis := Basis(Vector3.BACK, a - PI / 2)
		mm.set_instance_transform(i, Transform3D(basis, Vector3(cos(a) * band_r, DOOR_CY + sin(a) * band_r, 0.07)))
	var ribs_node := MultiMeshInstance3D.new()
	ribs_node.multimesh = mm
	ribs_node.material_override = gold
	add_child(ribs_node)
	for rt in [[2.15, 0.09, 0.05], [3.2, 0.06, 0.08], [3.5, 0.15, 0.04], [4.4, 0.05, 0.02]]:
		torus_xy(rt[0], rt[1], Vector3(0, DOOR_CY, rt[2]), gold if rt[0] < 4.0 else bronze, null, 120)
	# letreiro gravado no arco de cima
	var chars := ENGRAVING.length()
	for i in range(chars):
		var a := deg_to_rad(lerpf(158.0, 22.0, float(i) / (chars - 1)))
		var l := Label3D.new()
		l.text = ENGRAVING[i]
		l.font_size = 44
		l.pixel_size = 0.0055
		l.modulate = Color("#3b2a12")
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.position = Vector3(cos(a) * 3.02, DOOR_CY + sin(a) * 3.02, 0.1)
		l.rotation = Vector3(0, 0, a - PI / 2)
		add_child(l)
	# rodas de cofre nos ombros do buraco de fechadura
	for side in [-1.0, 1.0]:
		var wheel := group(Vector3(side * 1.0, 1.55, 0.26))
		torus_xy(0.17, 0.035, Vector3.ZERO, gold, wheel, 32)
		add(cyl(0.07, 0.07, 0.1, 16), bronze, Vector3.ZERO, Vector3(PI / 2, 0, 0), Vector3.ONE, wheel)
		for k in range(6):
			add(box(0.32, 0.025, 0.025), gold, Vector3.ZERO, Vector3(0, 0, TAU * k / 12.0), Vector3.ONE, wheel)
		add(cyl(0.2, 0.2, 0.06, 24), std(Color("#5a4220"), 0.5, 0.7), Vector3(0, 0, -0.06), Vector3(PI / 2, 0, 0), Vector3.ONE, wheel)
		obj["wheel_l" if side < 0 else "wheel_r"] = wheel
	# portas de vidro com caixilhos, que deslizam para dentro da parede
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.78, 0.92, 0.9, 0.28)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	glass.metallic = 0.1
	glass.emission_enabled = true
	glass.emission = Color("#6a8f8a")
	glass.emission_energy_multiplier = 0.12
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mullion := std(Color("#7c6234"), 0.35, 0.9)
	for side in [-1.0, 1.0]:
		var d := group(Vector3(side * 0.425, 0, -0.15))
		add(quad(0.85, 2.9), glass, Vector3(0, 1.45, 0), Vector3.ZERO, Vector3.ONE, d)
		add(box(0.05, 2.9, 0.05), mullion, Vector3(-side * 0.4, 1.45, 0), Vector3.ZERO, Vector3.ONE, d)
		add(box(0.04, 2.9, 0.04), mullion, Vector3(side * 0.12, 1.45, 0), Vector3.ZERO, Vector3.ONE, d)
		for y in [0.9, 1.9]:
			add(box(0.85, 0.035, 0.04), mullion, Vector3(0, y, 0), Vector3.ZERO, Vector3.ONE, d)
		d.set_meta("side", side)
		doors.append(d)
	add(sphere(0.035, 10), emissive(Color("#ff2a1a"), 6.0), Vector3(0, 3.1, -0.05))
	glow_sprite(Color("#ff4a2a"), 0.35, 0.9, Vector3(0, 3.1, 0.0))
	# a sala azul atrás do vidro
	add(quad(10, 8), unlit(Color("#5d827e")), Vector3(0, 3, -7))
	add(plane(6, 8), std(Color("#2a4a48"), 0.5, 0.4), Vector3(0, 0, -4))
	var room := OmniLight3D.new()
	room.light_color = Color("#9fe6e0")
	room.light_energy = 1.6
	room.omni_range = 7.0
	room.position = Vector3(0, 2.4, -3.0)
	add_child(room)
	# feixes de luz que saem da porta pela névoa
	var ray_grad := Gradient.new()
	ray_grad.offsets = PackedFloat32Array([0.0, 1.0])
	ray_grad.colors = PackedColorArray([Color(1, 0.93, 0.75, 0.55), Color(1, 0.9, 0.7, 0.0)])
	var ray_tex := GradientTexture2D.new()
	ray_tex.gradient = ray_grad
	ray_tex.fill_from = Vector2(0, 0)
	ray_tex.fill_to = Vector2(0, 1)
	ray_tex.width = 4
	ray_tex.height = 64
	for i in range(3):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m.albedo_texture = ray_tex
		m.albedo_color = Color(1, 1, 1, 0.0)
		m.disable_fog = true
		var cone := cyl(0.55 + i * 0.2, 2.4 + i * 0.9, 10.0, 24, true)
		rays.append(add(cone, m, Vector3((i - 1) * 0.15, 2.0 + i * 0.1, 5.0), Vector3(-PI / 2, 0, 0)))


func set_doors(open: float) -> void:
	for d in doors:
		var side: float = d.get_meta("side")
		d.position.x = side * (0.425 + open * 0.85)


func set_rays(amount: float) -> void:
	for r in rays:
		var m := r.material_override as StandardMaterial3D
		m.albedo_color.a = amount
		r.visible = amount > 0.001


# ---------------------------------------------------------------- corredor

func _build_corridor() -> void:
	var cwall := std(Color("#3a2a16"), 0.5, 0.6)
	var rib_mat := std(Color("#4a3519"), 0.45, 0.7)
	var panel := emissive(Color("#ff7a2a"), 7.0)
	var small := emissive(Color("#ffb060"), 5.0)
	for sx in [-1.0, 1.0]:
		var lamps := group()
		obj["lamps_l" if sx < 0 else "lamps_r"] = lamps
		add(box(0.2, 7, 30), cwall, Vector3(sx * 5.6, 3.5, 14))
		add(box(0.12, 0.16, 30), rib_mat, Vector3(sx * 5.48, 3.3, 14))
		add(box(0.12, 0.1, 30), rib_mat, Vector3(sx * 5.48, 1.2, 14))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = box(0.1, 7, 0.12)
		mm.instance_count = 36
		for i in range(36):
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(sx * 5.47, 3.5, 0.2 + i * 0.8)))
		var ribs := MultiMeshInstance3D.new()
		ribs.multimesh = mm
		ribs.material_override = rib_mat
		add_child(ribs)
		var z := 1.6
		while z < 29.0:
			# arandela dupla: tubo grande em cima, pequeno ao lado, e uma luz baixa
			add(box(0.05, 0.38, 0.14), panel, Vector3(sx * 5.42, 2.3, z), Vector3.ZERO, Vector3.ONE, lamps)
			add(box(0.05, 0.18, 0.09), small, Vector3(sx * 5.42, 1.78, z + 0.32), Vector3.ZERO, Vector3.ONE, lamps)
			lamps.add_child(_reparent(glow_sprite(Color("#ff8a3a"), 1.1, 0.6, Vector3(sx * 5.3, 2.3, z))))
			lamps.add_child(_reparent(glow_sprite(Color("#ffb070"), 0.5, 0.5, Vector3(sx * 5.3, 1.78, z + 0.32))))
			if int(z) % 3 == 0:
				add(box(0.05, 0.12, 0.12), panel, Vector3(sx * 5.42, 0.45, z + 1.4), Vector3.ZERO, Vector3.ONE, lamps)
				lamps.add_child(_reparent(glow_sprite(Color("#ff8a3a"), 0.6, 0.45, Vector3(sx * 5.3, 0.45, z + 1.4))))
			z += 5.6


func _reparent(n: Node3D) -> Node3D:
	remove_child(n)
	return n


# ---------------------------------------------------------------- núcleo

func _build_core() -> void:
	add(box(1.5, 0.3, 14), std(Color("#4a3820"), 0.4, 0.7), Vector3(0, -0.15, 36))
	var core := group(Vector3(0, 0, 44))
	add(cyl(1.0, 1.4, 16, 32), std(Color("#6a4b22"), 0.35, 0.9), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, core)
	var band := emissive(Color("#ffd28a"), 4.0)
	for i in range(7):
		var t := TorusMesh.new()
		t.inner_radius = 1.17
		t.outer_radius = 1.33
		add(t, band, Vector3(0, -4 + i * 2, 0), Vector3.ZERO, Vector3.ONE, core)
	obj["beam"] = add(cyl(1.6, 1.6, 40, 32, true), energy_mat(Color("#fff0c0"), 0.8, 0.4, Vector2(2, 2)), Vector3(0, 10, 0), Vector3.ZERO, Vector3.ONE, core)
	# colunas escuras em volta, que viram silhuetas contra a luz
	var dark := std(Color("#2a1e10"), 0.5, 0.6)
	for i in range(8):
		var a := TAU * i / 8 + 0.2
		add(cyl(0.3, 0.38, 16, 12), dark, Vector3(cos(a) * 4.6, 6, sin(a) * 4.6), Vector3.ZERO, Vector3.ONE, core)
	var blaze := unlit(Color("#e9cf9a"))
	add(quad(140, 70), blaze, Vector3(0, 10, 75), Vector3(0, PI, 0))
	obj["burst"] = glow_sprite(Color("#fff1d0"), 30.0, 0.0, Vector3(0, 4, 44))
	# faixas horizontais de energia ao lado do núcleo (plano 9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in range(14):
		var color := Color("#ffe8b0") if i % 3 != 0 else Color("#9effc0")
		var m := add(quad(10 + rng.randf() * 8, 0.15 + rng.randf() * 0.4), energy_mat(color, 0.0, 0.4, Vector2(6, 1), 1.0),
			Vector3((1.0 if i % 2 == 1 else -1.0) * (5 + rng.randf() * 6), 1 + rng.randf() * 5, 34 + rng.randf() * 6),
			Vector3(0, PI, (rng.randf() - 0.5) * 0.3))
		m.visible = false
		streaks.append(m)
	# fios de luz que correm na horizontal diante do núcleo
	for i in range(22):
		var pm := PlaneMesh.new()
		pm.orientation = PlaneMesh.FACE_Z
		pm.size = Vector2(18 + rng.randf() * 10, 0.05 + rng.randf() * 0.05)
		pm.subdivide_width = 48
		var mat := ShaderMaterial.new()
		mat.shader = THREAD_SHADER
		mat.set_shader_parameter("seed", rng.randf() * 10.0)
		mat.set_shader_parameter("wave", 0.15 + rng.randf() * 0.35)
		mat.set_shader_parameter("color", Color(1.0, 0.92, 0.7, 0.85) if i % 4 != 0 else Color(0.7, 1.0, 0.8, 0.8))
		mat.set_shader_parameter("amount", 0.0)
		timed_mats.append(mat)
		var th := add(pm, mat, Vector3((rng.randf() - 0.5) * 6, 0.8 + rng.randf() * 6.5, 24 + rng.randf() * 14), Vector3(0, 0, (rng.randf() - 0.5) * 0.25))
		th.visible = false
		threads.append(th)


func set_streaks(vt: float, amount: float) -> void:
	for m in streaks:
		m.visible = amount > 0.001
		(m.material_override as ShaderMaterial).set_shader_parameter("opacity", amount * (0.6 + 0.4 * sin(vt * 9.0 + m.position.y)))


func set_threads(amount: float) -> void:
	for t in threads:
		t.visible = amount > 0.001
		(t.material_override as ShaderMaterial).set_shader_parameter("amount", amount)
