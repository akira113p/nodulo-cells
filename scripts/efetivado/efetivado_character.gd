class_name EfetivadoCharacter
extends Node3D
## O estagiário da cena final, em 3D estilizado (portado de
## efetivado-cutscene/src/character.js). Um esqueleto só e duas roupas ao mesmo
## tempo: A = estagiário (camisa social branca, gravata bordô, crachá no cordão
## azul) e B = efetivado (terno preto, gravata esmeralda, sobretudo longo). A
## troca é uma dissolução por ruído presa ao corpo enquanto ele continua andando.

const DISSOLVE := preload("res://assets/shaders/efetivado_dissolve.gdshader")
const SKIN := Color("#c28463")
const HAIR := Color("#1e1510")
const FINGER_Z := [0.028, 0.009, -0.01, -0.028]
const CHEST := [[0.15, -0.03], [0.168, 0.06], [0.182, 0.14], [0.18, 0.2], [0.155, 0.245], [0.095, 0.275], [0.052, 0.287]]
const ABDOMEN := [[0.152, -0.05], [0.143, 0.05], [0.146, 0.15], [0.152, 0.23]]
const PELVIS := [[0.148, 0.09], [0.158, 0.02], [0.163, -0.05], [0.152, -0.1], [0.12, -0.135], [0.02, -0.145]]
const HEAD_CENTER := Vector3(0, 0.11, 0)

var j := {}
var base := {}
var parts := {"A": [], "B": [], "skin": []}
var mats := {"A": [], "B": []}
var fingers := {"L": [], "R": []}
var thumbs := {}
var eyes: Array[Node3D] = []
var brows: Array = []
var mouth_hole: MeshInstance3D
var teeth: MeshInstance3D
var tie_a: Node3D
var tie_b: Node3D
var badge_pivot: Node3D
var coat_mat: ShaderMaterial
var gold_b: ShaderMaterial
var skin_mat: StandardMaterial3D
var progress := 0.0


func _init() -> void:
	name = "Estagiario"
	skin_mat = StandardMaterial3D.new()
	skin_mat.albedo_color = SKIN
	skin_mat.roughness = 0.62
	_build_rig()
	_build_skin()
	_build_face()
	_build_outfit_a()
	_build_outfit_b()
	set_outfit(0.0)


# ---------------------------------------------------------------- rig

func _joint(n: String, parent: String, p: Vector3) -> void:
	var o := Node3D.new()
	o.name = n
	o.rotation_order = EULER_ORDER_XYZ
	o.position = p
	var par: Node3D = self if parent == "" else j[parent]
	par.add_child(o)
	j[n] = o
	base[n] = p


func _build_rig() -> void:
	_joint("hips", "", Vector3(0, 0.98, 0))
	_joint("spine", "hips", Vector3(0, 0.1, 0))
	_joint("chest", "spine", Vector3(0, 0.2, 0))
	_joint("neck", "chest", Vector3(0, 0.27, 0))
	_joint("head", "neck", Vector3(0, 0.09, 0))
	for s in ["L", "R"]:
		var side := 1.0 if s == "L" else -1.0
		_joint("shoulder" + s, "chest", Vector3(0.15 * side, 0.195, 0))
		_joint("arm" + s, "shoulder" + s, Vector3(0.025 * side, 0, 0))
		_joint("fore" + s, "arm" + s, Vector3(0, -0.29, 0))
		_joint("hand" + s, "fore" + s, Vector3(0, -0.26, 0))
		_joint("thigh" + s, "hips", Vector3(0.1 * side, -0.06, 0))
		_joint("shin" + s, "thigh" + s, Vector3(0, -0.45, 0))
		_joint("foot" + s, "shin" + s, Vector3(0, -0.43, 0))


# ---------------------------------------------------------------- meshes

func _add(group: String, joint: Variant, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.rotation_order = EULER_ORDER_XYZ
	m.position = pos
	m.rotation = rot
	m.scale = scl
	var parent: Node3D = j[joint] if joint is String else joint
	parent.add_child(m)
	parts[group].append(m)
	return m


func _rod(group: String, joint: String, a: Vector3, b: Vector3, r: float, mat: Material) -> void:
	var m := _add(group, joint, _cyl(r, r, a.distance_to(b), 6), mat, (a + b) * 0.5)
	m.quaternion = Quaternion(Vector3.UP, (b - a).normalized())


func _dmat(group: String, color: Color, rough := 0.7, metal := 0.0, emit := Color.BLACK, emit_energy := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = DISSOLVE
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("roughness", rough)
	m.set_shader_parameter("metallic", metal)
	m.set_shader_parameter("emission", emit)
	m.set_shader_parameter("emission_energy", emit_energy)
	m.set_shader_parameter("is_new", group == "B")
	m.set_shader_parameter("edge_color", Color("#ffb347") if group == "A" else Color("#6dffa0"))
	mats[group].append(m)
	return m


static func _sphere(r: float, seg := 16, hemi := false) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r if hemi else r * 2.0
	m.is_hemisphere = hemi
	m.radial_segments = seg
	m.rings = maxi(4, seg / 2)
	return m


static func _cyl(rt: float, rb: float, h: float, seg := 14) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = rt
	m.bottom_radius = rb
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return m


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m


static func _cap(r: float, length: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = length + r * 2.0
	m.radial_segments = 8
	m.rings = 2
	return m


## Toro "deitado" (eixo Y), equivalente ao TorusGeometry do Three girado 90° em X.
static func _torus(r: float, t: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = r - t
	m.outer_radius = r + t
	m.rings = 28
	m.ring_segments = 8
	return m


## Sólido de revolução em volta de Y a partir de [raio, altura].
static func _lathe(points: Array, scale_z: float, grow := 0.0, segs := 28) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(points.size() - 1):
		for s in range(segs):
			var a0 := TAU * s / segs
			var a1 := TAU * (s + 1) / segs
			var p00 := _lathe_pt(points[i], a0, scale_z, grow)
			var p01 := _lathe_pt(points[i], a1, scale_z, grow)
			var p10 := _lathe_pt(points[i + 1], a0, scale_z, grow)
			var p11 := _lathe_pt(points[i + 1], a1, scale_z, grow)
			for v in [p00, p10, p11, p00, p11, p01]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


static func _lathe_pt(p: Array, a: float, scale_z: float, grow: float) -> Vector3:
	var r: float = p[0] + grow
	return Vector3(r * sin(a), p[1], r * cos(a) * scale_z)


## Tubo aberto (faixa de cilindro) de a0 a a1 radianos; a0 = 0 é a frente (+Z).
static func _tube(r_top: float, r_bot: float, h: float, a0: float, a1: float, segs: int, rows: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(rows):
		var y0 := h * 0.5 - h * row / rows
		var y1 := h * 0.5 - h * (row + 1) / rows
		var r0 := lerpf(r_top, r_bot, float(row) / rows)
		var r1 := lerpf(r_top, r_bot, float(row + 1) / rows)
		for s in range(segs):
			var t0 := lerpf(a0, a1, float(s) / segs)
			var t1 := lerpf(a0, a1, float(s + 1) / segs)
			var p00 := Vector3(r0 * sin(t0), y0, r0 * cos(t0))
			var p01 := Vector3(r0 * sin(t1), y0, r0 * cos(t1))
			var p10 := Vector3(r1 * sin(t0), y1, r1 * cos(t0))
			var p11 := Vector3(r1 * sin(t1), y1, r1 * cos(t1))
			for v in [p00, p10, p11, p00, p11, p01]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## Junta muitas esferas pequenas num só mesh (tufos de cabelo).
static func _clumps(centers: Array, radii: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 7
	var rings := 4
	for k in range(centers.size()):
		var c: Vector3 = centers[k]
		var r: float = radii[k]
		for ri in range(rings):
			var ph0 := PI * ri / rings
			var ph1 := PI * (ri + 1) / rings
			for s in range(seg):
				var th0 := TAU * s / seg
				var th1 := TAU * (s + 1) / seg
				var p00 := c + r * Vector3(sin(ph0) * cos(th0), cos(ph0), sin(ph0) * sin(th0))
				var p01 := c + r * Vector3(sin(ph0) * cos(th1), cos(ph0), sin(ph0) * sin(th1))
				var p10 := c + r * Vector3(sin(ph1) * cos(th0), cos(ph1), sin(ph1) * sin(th0))
				var p11 := c + r * Vector3(sin(ph1) * cos(th1), cos(ph1), sin(ph1) * sin(th1))
				for v in [p00, p10, p11, p00, p11, p01]:
					st.add_vertex(v)
	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------- shared body

func _build_skin() -> void:
	_add("skin", "neck", _cyl(0.047, 0.052, 0.14, 16), skin_mat, Vector3(0, 0.04, -0.005))
	for s in ["L", "R"]:
		var side := 1.0 if s == "L" else -1.0
		var hand: Node3D = j["hand" + s]
		_add("skin", hand, _box(0.03, 0.09, 0.078), skin_mat, Vector3(0, -0.045, 0.004))
		for i in range(4):
			var f := Node3D.new()
			f.rotation_order = EULER_ORDER_XYZ
			f.position = Vector3(0, -0.086, FINGER_Z[i])
			hand.add_child(f)
			var length := 0.04 if i == 0 or i == 3 else 0.048
			_add("skin", f, _cap(0.0085, length), skin_mat, Vector3(0, -length / 2.0 - 0.004, 0))
			fingers[s].append(f)
		var th := Node3D.new()
		th.rotation_order = EULER_ORDER_XYZ
		th.position = Vector3(-0.008 * side, -0.03, 0.04)
		hand.add_child(th)
		_add("skin", th, _cap(0.0095, 0.035), skin_mat, Vector3(0, -0.022, 0))
		thumbs[s] = th


func _build_face() -> void:
	var hc := HEAD_CENTER
	_add("skin", "head", _sphere(0.118, 32), skin_mat, hc, Vector3.ZERO, Vector3(0.9, 1.06, 0.98))
	_add("skin", "head", _sphere(0.085, 24), skin_mat, Vector3(0, 0.05, 0.028), Vector3.ZERO, Vector3(1, 0.92, 1))
	_add("skin", "head", _sphere(0.03, 12), skin_mat, Vector3(0, 0.03, 0.075), Vector3.ZERO, Vector3(1.25, 0.8, 0.9))
	for s in [1.0, -1.0]:
		_add("skin", "head", _sphere(0.026, 12), skin_mat, Vector3(0.104 * s, 0.105, -0.008), Vector3.ZERO, Vector3(0.45, 1, 0.8))
	_add("skin", "head", _sphere(0.019, 14), skin_mat, Vector3(0, 0.093, 0.117), Vector3.ZERO, Vector3(0.85, 1.05, 1.15))
	_add("skin", "head", _sphere(0.013, 10), skin_mat, Vector3(0, 0.108, 0.113), Vector3.ZERO, Vector3(0.8, 1.5, 0.9))

	var white := _std(Color("#f2efe9"), 0.25)
	var iris := _std(Color("#2b1a10"), 0.15)
	var brow := _std(HAIR, 0.9)
	var catch := _std(Color.WHITE, 1.0)
	catch.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for s in [1.0, -1.0]:
		var socket := Node3D.new()
		socket.position = Vector3(0.043 * s, 0.124, 0.092)
		j["head"].add_child(socket)
		var look := Node3D.new()
		look.rotation_order = EULER_ORDER_XYZ
		socket.add_child(look)
		_add("skin", look, _sphere(0.021, 18), white, Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.9, 0.62))
		_add("skin", look, _sphere(0.0112, 14), iris, Vector3(0, 0, 0.0108), Vector3.ZERO, Vector3(1, 1, 0.45))
		_add("skin", look, _sphere(0.0025, 8), catch, Vector3(0.004, 0.004, 0.0148))
		eyes.append(look)
		brows.append([_add("skin", "head", _box(0.04, 0.0095, 0.013), brow, Vector3(0.045 * s, 0.158, 0.105)), s])

	var mouth := Node3D.new()
	mouth.position = Vector3(0, 0.058, 0.111)
	j["head"].add_child(mouth)
	_add("skin", mouth, _cap(0.0052, 0.045), _std(Color("#6e3027"), 0.5), Vector3(0, 0.004, 0.002), Vector3(0, 0, PI / 2))
	mouth_hole = _add("skin", mouth, _sphere(0.02, 18), _std(Color("#2a0c0b"), 0.8), Vector3(0, 0, -0.003), Vector3.ZERO, Vector3(1, 0.1, 0.4))
	teeth = _add("skin", mouth, _box(0.03, 0.009, 0.006), white, Vector3(0, 0.006, 0.002))


func _std(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


# ---------------------------------------------------------------- outfit A: estagiário

func _build_outfit_a() -> void:
	var shirt := _dmat("A", Color("#f1f3f5"), 0.85)
	var shirt_shade := _dmat("A", Color("#dfe5ec"), 0.85)
	var pants := _dmat("A", Color("#45484f"), 0.8)
	var shoe := _dmat("A", Color("#151516"), 0.35)
	var tie := _dmat("A", Color("#6e1c28"), 0.55)
	var belt := _dmat("A", Color("#141414"), 0.5)
	var lanyard := _dmat("A", Color("#1d4fa8"), 0.7)
	var badge := _dmat("A", Color("#fbfbf8"), 0.4)
	var skin_a := _dmat("A", SKIN, 0.62)
	var hair := _dmat("A", HAIR, 0.85)

	_add("A", "chest", _lathe(CHEST, 0.65), shirt)
	_add("A", "spine", _lathe(ABDOMEN, 0.65), shirt)
	_add("A", "hips", _lathe(PELVIS, 0.7), pants)
	_add("A", "hips", _torus(0.152, 0.013), belt, Vector3(0, 0.07, 0), Vector3.ZERO, Vector3(1, 1, 0.7))
	for s in [1.0, -1.0]:
		_add("A", "chest", _box(0.075, 0.04, 0.012), shirt_shade, Vector3(0.042 * s, 0.272, 0.068), Vector3(-0.5, 0.5 * s, 0.35 * s))
	# gravata afrouxada e torta: duas peças que o vento levanta
	_add("A", "chest", _box(0.028, 0.032, 0.02), tie, Vector3(0.008, 0.238, 0.104), Vector3(0, 0, 0.15))
	tie_a = Node3D.new()
	tie_a.rotation_order = EULER_ORDER_XYZ
	tie_a.position = Vector3(0.01, 0.225, 0.112)
	j["chest"].add_child(tie_a)
	_add("A", tie_a, _box(0.046, 0.19, 0.008), tie, Vector3(0, -0.095, 0))
	tie_b = Node3D.new()
	tie_b.rotation_order = EULER_ORDER_XYZ
	tie_b.position = Vector3(0, -0.185, 0)
	tie_a.add_child(tie_b)
	_add("A", tie_b, _box(0.06, 0.15, 0.008), tie, Vector3(0, -0.07, 0))
	# crachá em branco no cordão azul
	_rod("A", "chest", Vector3(0.06, 0.27, 0.02), Vector3(-0.02, 0.12, 0.125), 0.005, lanyard)
	_rod("A", "chest", Vector3(-0.06, 0.27, 0.02), Vector3(-0.04, 0.12, 0.125), 0.005, lanyard)
	badge_pivot = Node3D.new()
	badge_pivot.rotation_order = EULER_ORDER_XYZ
	badge_pivot.position = Vector3(-0.03, 0.12, 0.128)
	j["chest"].add_child(badge_pivot)
	_add("A", badge_pivot, _box(0.066, 0.098, 0.004), badge, Vector3(0, -0.05, 0))

	for s in ["L", "R"]:
		_add("A", "arm" + s, _sphere(0.054, 16), shirt_shade, Vector3(0, -0.01, 0))
		_add("A", "arm" + s, _cyl(0.05, 0.044, 0.29), shirt_shade, Vector3(0, -0.145, 0))
		_add("A", "fore" + s, _sphere(0.045, 14), shirt_shade)
		# manga dobrada até o antebraço
		_add("A", "fore" + s, _torus(0.045, 0.013), shirt_shade, Vector3(0, -0.07, 0))
		_add("A", "fore" + s, _cyl(0.046, 0.044, 0.07), shirt_shade, Vector3(0, -0.035, 0))
		_add("A", "fore" + s, _cyl(0.038, 0.03, 0.2), skin_a, Vector3(0, -0.16, 0))
		_add("A", "thigh" + s, _sphere(0.078, 16), pants)
		_add("A", "thigh" + s, _cyl(0.079, 0.061, 0.46, 16), pants, Vector3(0, -0.225, 0))
		_add("A", "shin" + s, _sphere(0.061, 14), pants)
		_add("A", "shin" + s, _cyl(0.06, 0.054, 0.41, 16), pants, Vector3(0, -0.205, 0))
		_add("A", "foot" + s, _box(0.098, 0.075, 0.26), shoe, Vector3(0, 0.0, 0.05))

	# cabelo ondulado e bagunçado de estagiário
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var centers: Array = []
	var radii: Array = []
	var axes := Vector3(0.106, 0.125, 0.115)
	while centers.size() < 110:
		var th := rng.randf() * TAU
		var ph := acos(1.0 - rng.randf() * 1.25)
		var d := Vector3(sin(ph) * sin(th), cos(ph), sin(ph) * cos(th))
		var p := d * axes
		if p.y < -0.03 and p.z > -0.04:
			continue
		if p.z > 0.035 and p.y < 0.07:
			continue
		if absf(p.x) > 0.08 and p.y < 0.0 and p.z > -0.03:
			continue
		var outward := 0.006 + rng.randf() * 0.012 + (0.012 if p.y > 0.06 else 0.0)
		centers.append(HEAD_CENTER + p + d * outward)
		radii.append(0.022 + rng.randf() * 0.02)
	for i in range(9):
		centers.append(Vector3(-0.06 + i * 0.015, HEAD_CENTER.y + 0.085 + rng.randf() * 0.012, 0.085 - absf(i - 4) * 0.006))
		radii.append(0.02 + rng.randf() * 0.008)
	_add("A", "head", _clumps(centers, radii), hair)


# ---------------------------------------------------------------- outfit B: efetivado

func _build_outfit_b() -> void:
	var jacket := _dmat("B", Color("#16181c"), 0.45)
	var lapel := _dmat("B", Color("#23272e"), 0.35)
	var shirt := _dmat("B", Color("#0a0b0d"), 0.5)
	var tie := _dmat("B", Color("#0f7a50"), 0.3, 0.2, Color("#0f7a50"), 0.15)
	gold_b = _dmat("B", Color("#d9a94a"), 0.28, 0.95, Color("#ffd27a"), 0.0)
	var pants := _dmat("B", Color("#121417"), 0.55)
	var shoe := _dmat("B", Color("#0b0c0d"), 0.2, 0.2)
	var hair := _dmat("B", HAIR, 0.55)
	coat_mat = _dmat("B", Color("#0f1114"), 0.5)
	coat_mat.set_shader_parameter("flutter", 1.0)
	coat_mat.set_shader_parameter("cloth_top", 0.43)
	coat_mat.set_shader_parameter("cloth_len", 0.86)

	_add("B", "chest", _lathe(CHEST, 0.65, 0.014), jacket)
	_add("B", "spine", _lathe(ABDOMEN, 0.65, 0.014), jacket)
	_add("B", "hips", _lathe(PELVIS, 0.7, 0.006), pants)
	# camisa preta, gravata esmeralda com prendedor dourado e lapelas largas
	_add("B", "chest", _box(0.07, 0.17, 0.006), shirt, Vector3(0, 0.19, 0.126), Vector3(-0.12, 0, 0))
	_add("B", "chest", _box(0.03, 0.028, 0.02), tie, Vector3(0, 0.258, 0.118))
	_add("B", "chest", _box(0.034, 0.16, 0.008), tie, Vector3(0, 0.17, 0.134), Vector3(-0.1, 0, 0))
	_add("B", "chest", _box(0.05, 0.008, 0.012), gold_b, Vector3(0, 0.2, 0.14))
	for s in [1.0, -1.0]:
		_add("B", "chest", _box(0.05, 0.21, 0.01), lapel, Vector3(0.05 * s, 0.17, 0.13), Vector3(-0.1, 0, 0.32 * s))
	# ombros estruturados e gola do sobretudo
	for s in [1.0, -1.0]:
		_add("B", "chest", _sphere(0.078, 18, true), coat_mat, Vector3(0.15 * s, 0.2, 0), Vector3(0, 0, -0.35 * s), Vector3(1.15, 0.55, 1.0))
	_add("B", "chest", _tube(0.078, 0.092, 0.085, 0.7, TAU - 0.7, 20, 1), coat_mat, Vector3(0, 0.29, -0.006), Vector3.ZERO, Vector3(1, 1, 0.85))
	# crachá dourado na lapela
	_add("B", "chest", _box(0.05, 0.07, 0.004), gold_b, Vector3(0.088, 0.13, 0.14), Vector3(-0.08, 0.42, 0))
	# abas longas do sobretudo (pano com vento)
	_add("B", "hips", _tube(0.185, 0.27, 0.86, 0.32, TAU - 0.32, 30, 16), coat_mat, Vector3(0, -0.31, -0.005), Vector3.ZERO, Vector3(1, 1, 0.78))

	for s in ["L", "R"]:
		_add("B", "arm" + s, _sphere(0.058, 16), coat_mat, Vector3(0, -0.01, 0))
		_add("B", "arm" + s, _cyl(0.053, 0.047, 0.29), coat_mat, Vector3(0, -0.145, 0))
		_add("B", "fore" + s, _sphere(0.048, 14), coat_mat)
		_add("B", "fore" + s, _cyl(0.05, 0.043, 0.24), coat_mat, Vector3(0, -0.12, 0))
		_add("B", "fore" + s, _cyl(0.042, 0.042, 0.02), shirt, Vector3(0, -0.245, 0))
		_add("B", "thigh" + s, _sphere(0.077, 16), pants)
		_add("B", "thigh" + s, _cyl(0.077, 0.058, 0.46, 16), pants, Vector3(0, -0.225, 0))
		_add("B", "shin" + s, _sphere(0.059, 14), pants)
		_add("B", "shin" + s, _cyl(0.057, 0.05, 0.41, 16), pants, Vector3(0, -0.205, 0))
		_add("B", "foot" + s, _box(0.092, 0.07, 0.275), shoe, Vector3(0, 0.0, 0.055))

	# cabelo penteado para trás pelo vento
	_add("B", "head", _sphere(0.123, 24, true), hair, HEAD_CENTER + Vector3(0, 0.022, -0.012), Vector3(-0.42, 0, 0), Vector3(0.94, 0.95, 1.02))
	var centers: Array = []
	var radii: Array = []
	for i in range(7):
		var x := -0.06 + i * 0.02
		for k in range(4):
			centers.append(HEAD_CENTER + Vector3(x, 0.11 - k * 0.012, 0.05 - k * 0.045))
			radii.append(0.024)
	_add("B", "head", _clumps(centers, radii), hair)


# ---------------------------------------------------------------- estado

## p: 0 = estagiário, 1 = efetivado.
func set_outfit(p: float) -> void:
	progress = p
	var th := p * 1.15 - 0.05
	var active := p > 0.001 and p < 0.999
	for m in mats["A"]:
		m.set_shader_parameter("threshold", th)
		m.set_shader_parameter("edge_boost", 1.8 if active else 0.0)
	for m in mats["B"]:
		m.set_shader_parameter("threshold", th)
		m.set_shader_parameter("edge_boost", 1.4 if active else 0.0)
	for m in parts["A"]:
		m.visible = p < 0.999
	for m in parts["B"]:
		m.visible = p > 0.001


func set_glint(amount: float) -> void:
	gold_b.set_shader_parameter("emission_energy", amount)


func apply_pose(pose: Dictionary) -> void:
	for n in j:
		var o: Node3D = j[n]
		o.rotation = pose.get(n, Vector3.ZERO)
	j["hips"].position = base["hips"] + (pose.get("hipsPos", Vector3.ZERO) as Vector3)
	for s in ["L", "R"]:
		var side := 1.0 if s == "L" else -1.0
		var curl: float = pose.get("curl" + s, 0.3)
		var spread: float = pose.get("spread" + s, 0.0)
		for i in range(4):
			(fingers[s][i] as Node3D).rotation = Vector3((i - 1.5) * spread * 0.18, 0, -curl * 1.55 * side)
		(thumbs[s] as Node3D).rotation = Vector3(-0.6 - spread * 0.3, 0, (-0.3 - curl * 0.6) * side)


## Expressão: smile, open, browUp, browIn, eyeClose, lookX, lookY.
func set_face(f: Dictionary, t: float) -> void:
	var ph := fmod(t * 0.27 + 0.13, 1.0)
	var blink := sin(ph / 0.035 * PI) if ph < 0.035 else 0.0
	var eye_close: float = f.get("eyeClose", 0.12)
	var close := clampf(eye_close + blink * (1.0 - eye_close), 0.0, 1.0)
	for e in eyes:
		e.scale = Vector3(1, maxf(0.08, 1.0 - close * 0.9), 1)
		e.rotation = Vector3(-float(f.get("lookY", 0.0)) * 0.35, float(f.get("lookX", 0.0)) * 0.45, 0)
	var brow_up: float = f.get("browUp", 0.0)
	var brow_in: float = f.get("browIn", 0.0)
	for b in brows:
		var m: MeshInstance3D = b[0]
		m.position.y = 0.158 + brow_up * 0.009 - brow_in * 0.004
		m.rotation.z = (brow_in * 0.38 - brow_up * 0.1) * float(b[1])
	var o := clampf(f.get("open", 0.0), 0.0, 1.0)
	var smile: float = f.get("smile", 0.0)
	mouth_hole.scale = Vector3(1.05 + o * 0.35 + smile * 0.2, 0.1 + o * 1.25, 0.45)
	mouth_hole.position.y = -o * 0.012
	teeth.visible = o > 0.12


## Vento em espaço de mundo; caminhada = (fase, intensidade).
func update_cloth(t: float, wind: Vector3, walk_phase: float, walk_amt: float) -> void:
	var yaw := rotation.y
	var wl := wind.rotated(Vector3.UP, -yaw)
	var wmag := Vector2(wl.x, wl.z).length()
	var f := sin(t * 13.0 + 1.0) * 0.18 + sin(t * 7.3) * 0.12
	tie_a.rotation = Vector3(
		-0.12 - maxf(0.0, wl.z) * 0.6 - absf(f) * wmag * 0.25 + sin(walk_phase * 2.0) * 0.05 * walk_amt,
		0, 0.12 + wl.x * 0.5 + f * wmag * 0.3)
	tie_b.rotation = Vector3(-maxf(0.0, wl.z) * 0.3 - absf(sin(t * 15.0 + 2.0)) * 0.3 * wmag, 0, wl.x * 0.3 + sin(t * 11.0) * 0.2 * wmag)
	badge_pivot.rotation = Vector3(-0.1 - absf(wl.z) * 0.3 + sin(t * 12.0) * 0.15 * wmag, 0, sin(walk_phase) * 0.18 * walk_amt + sin(t * 9.0) * 0.25 * wmag + wl.x * 0.4)
	coat_mat.set_shader_parameter("wind_local", wl)
	coat_mat.set_shader_parameter("anim_time", t)
	coat_mat.set_shader_parameter("walk_phase", walk_phase)
	coat_mat.set_shader_parameter("walk_amt", walk_amt)
	for group in ["A", "B"]:
		for m in mats[group]:
			m.set_shader_parameter("root_origin", global_position)
			m.set_shader_parameter("root_yaw", yaw)


func hand_world(side: String) -> Vector3:
	return (j["hand" + side] as Node3D).to_global(Vector3(0, -0.08, 0.02))


func chest_world() -> Vector3:
	return (j["chest"] as Node3D).to_global(Vector3(0, 0.08, 0))
