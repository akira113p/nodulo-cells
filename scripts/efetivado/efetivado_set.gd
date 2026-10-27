class_name EfetivadoSet
extends Node3D
## Base dos cenários da cena final (antessala, sala azul, corredor dourado,
## vazio das linhas, campo do trono, árvore). Cada cenário fica deslocado no
## eixo X (origin) para não se misturar com os outros; o diretor usa w() para
## converter coordenadas locais em mundo.

const CABLE_SHADER := preload("res://assets/shaders/efetivado_cable.gdshader")
const ENERGY_SHADER := preload("res://assets/shaders/efetivado_energy.gdshader")
const POINTS_SHADER := preload("res://assets/shaders/efetivado_points.gdshader")

static var _halo: GradientTexture2D
static var _clouds: Array = []

var origin := Vector3.ZERO
## Objetos que os planos ajustam (luzes do cenário, pilar, leque de linhas...).
var obj := {}
var fogs: Array = []
var timed_mats: Array = []
var rope_mats: Array = []
var fog_wind := Vector3.ZERO


func setup(x: float) -> void:
	origin = Vector3(x, 0, 0)
	position = origin
	build()


## Cada cenário monta a própria geometria aqui.
func build() -> void:
	pass


func w(x: float, y: float, z: float) -> Vector3:
	return origin + Vector3(x, y, z)


## Tracinhos de energia correndo pelas cordas apagadas (0 desliga).
func set_pulses(amount: float) -> void:
	for m in rope_mats:
		(m as ShaderMaterial).set_shader_parameter("pulse_amount", amount)


## Chamado a cada quadro enquanto o cenário está visível.
func update_set(vt: float) -> void:
	for m in timed_mats:
		(m as ShaderMaterial).set_shader_parameter("time", vt)
	for f in fogs:
		_update_fog(f, vt)
	_update(vt)


func _update(_vt: float) -> void:
	pass


# ---------------------------------------------------------------- materiais

static func std(color: Color, rough := 0.6, metal := 0.0, extra := {}) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if extra.has("emission"):
		m.emission_enabled = true
		m.emission = extra["emission"]
		m.emission_energy_multiplier = extra.get("energy", 1.0)
	if extra.has("texture"):
		m.albedo_texture = extra["texture"]
		m.uv1_scale = extra.get("uv", Vector3.ONE)
	if extra.get("double", false):
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func emissive(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.BLACK
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


static func unlit(color: Color, fog := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.disable_fog = not fog
	return m


func energy_mat(color: Color, opacity: float, scroll := 0.4, scale := Vector2(3, 1), streak := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ENERGY_SHADER
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("opacity", opacity)
	m.set_shader_parameter("scroll", scroll)
	m.set_shader_parameter("scale", scale)
	m.set_shader_parameter("streak", streak)
	timed_mats.append(m)
	return m


func cable_mat(dead: Color, lit := Color("#5dff7a"), speed := 0.35, glow := 1.0, stripe := 0.55) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CABLE_SHADER
	rope_mats.append(m)
	m.set_shader_parameter("dead", dead)
	m.set_shader_parameter("lit_color", lit)
	m.set_shader_parameter("speed", speed)
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("stripe", stripe)
	timed_mats.append(m)
	return m


# ---------------------------------------------------------------- malhas

func add(mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE, parent: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.rotation_order = EULER_ORDER_XYZ
	m.position = pos
	m.rotation = rot
	m.scale = scl
	(parent if parent != null else self).add_child(m)
	return m


func group(pos := Vector3.ZERO, rot := Vector3.ZERO, parent: Node3D = null) -> Node3D:
	var g := Node3D.new()
	g.rotation_order = EULER_ORDER_XYZ
	g.position = pos
	g.rotation = rot
	(parent if parent != null else self).add_child(g)
	return g


static func box(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m


static func cyl(rt: float, rb: float, h: float, seg := 16, open := false) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = rt
	m.bottom_radius = rb
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	m.cap_top = not open
	m.cap_bottom = not open
	return m


static func sphere(r: float, seg := 16) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = seg
	m.rings = maxi(4, seg / 2)
	return m


## Toro no plano XY (de frente para +Z), como o TorusGeometry do Three.
func torus_xy(r: float, t: float, pos: Vector3, mat: Material, parent: Node3D = null, rings := 64) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = r - t
	m.outer_radius = r + t
	m.rings = rings
	m.ring_segments = 10
	return add(m, mat, pos, Vector3(PI / 2, 0, 0), Vector3.ONE, parent)


static func quad(w: float, h: float) -> QuadMesh:
	var m := QuadMesh.new()
	m.size = Vector2(w, h)
	return m


static func plane(w: float, d: float, sub := 0) -> PlaneMesh:
	var m := PlaneMesh.new()
	m.size = Vector2(w, d)
	m.subdivide_width = sub
	m.subdivide_depth = sub
	return m


# ---------------------------------------------------------------- texturas

static func halo_texture() -> GradientTexture2D:
	if _halo == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
		_halo = GradientTexture2D.new()
		_halo.gradient = g
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5, 0.5)
		_halo.fill_to = Vector2(1.0, 0.5)
		_halo.width = 128
		_halo.height = 128
	return _halo


## Nuvem macia (ruído fractal recortado por uma queda radial), três variações.
static func cloud_texture(i: int) -> ImageTexture:
	if _clouds.is_empty():
		for s in [3, 9, 17]:
			var n := FastNoiseLite.new()
			n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			n.frequency = 0.03
			n.fractal_octaves = 4
			n.seed = s
			var size := 96
			var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
			for y in range(size):
				for x in range(size):
					var d := Vector2(x - size * 0.5, y - size * 0.5).length() / (size * 0.5)
					var fall := 1.0 - smoothstep(0.3, 1.0, d)
					var v := (n.get_noise_2d(x, y) * 0.5 + 0.5) * fall
					img.set_pixel(x, y, Color(1, 1, 1, clampf(v * 1.8 - 0.35, 0.0, 1.0)))
			_clouds.append(ImageTexture.create_from_image(img))
	return _clouds[i % 3]


## Textura pintada pixel a pixel por paint(x, y) -> Color.
static func painted(w: int, h: int, paint: Callable) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			img.set_pixel(x, y, paint.call(x, y))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	return t


# ---------------------------------------------------------------- brilhos e névoa

## Brilho aditivo redondo que sempre olha para a câmera.
func glow_sprite(color: Color, size: float, opacity := 1.0, pos := Vector3.ZERO) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_texture = halo_texture()
	m.albedo_color = Color(color, opacity)
	m.disable_fog = true
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var node := add(quad(1, 1), m, pos, Vector3.ZERO, Vector3.ONE * size)
	node.visible = opacity > 0.001
	return node


static func set_glow(node: MeshInstance3D, opacity: float, color: Variant = null) -> void:
	var m := node.material_override as StandardMaterial3D
	var c: Color = m.albedo_color if color == null else color
	m.albedo_color = Color(c, clampf(opacity, 0.0, 1.0))
	node.visible = opacity > 0.001


## Cartões de névoa que derivam devagar dentro de uma caixa (como o fogCloud do HTML).
func fog_cloud(count: int, mn: Vector3, mx: Vector3, color: Color, opacity: float, size_range := Vector2(3, 7), seed := 1, drift := 0.15) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var mats: Array = []
	for i in range(3):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.albedo_texture = cloud_texture(i)
		m.albedo_color = Color(color, opacity)
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mats.append(m)
	var items: Array = []
	for i in range(count):
		var sz := lerpf(size_range.x, size_range.y, rng.randf())
		var base := Vector3(lerpf(mn.x, mx.x, rng.randf()), lerpf(mn.y, mx.y, rng.randf()), lerpf(mn.z, mx.z, rng.randf()))
		var node := add(quad(1, 1), mats[i % 3], base, Vector3.ZERO, Vector3.ONE * sz)
		items.append({"n": node, "base": base, "ph": rng.randf() * TAU, "sp": 0.3 + rng.randf() * 0.7})
	var f := {"items": items, "mats": mats, "drift": drift, "color": color}
	fogs.append(f)
	return f


func _update_fog(f: Dictionary, t: float) -> void:
	var drift: float = f["drift"]
	for it in f["items"]:
		var k: float = t * it["sp"]
		var base: Vector3 = it["base"]
		var ph: float = it["ph"]
		var wrap := fmod(k, 8.0)
		(it["n"] as Node3D).position = Vector3(
			base.x + sin(k * 0.5 + ph) * drift * 4.0 + fog_wind.x * wrap,
			base.y + sin(k * 0.37 + ph * 2.0) * drift * 2.0,
			base.z + cos(k * 0.43 + ph) * drift * 4.0 + fog_wind.z * wrap)


static func fog_opacity(f: Dictionary, opacity: float) -> void:
	for m in f["mats"]:
		(m as StandardMaterial3D).albedo_color.a = opacity


# ---------------------------------------------------------------- linhas e pontos

## Cordas ao longo de curvas Catmull-Rom, todas num só mesh. Cada curva:
## {"pts": Array[Vector3], "r": raio no começo, "r1": raio no fim (afina), "t": segundo em que acende,
##  "seg": segmentos, "sway": balanço (m), "mode": fixação (0 topo, 1 duas pontas, 2 começo),
##  "pulse": chance de levar tracinhos de energia, "knots": nós ao longo da corda}
static func tube_mesh(curves: Array, radial := 5, default_seg := 40) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var colors := PackedColorArray()
	var idx := PackedInt32Array()
	var ci := 0
	for c in curves:
		ci += 1
		var pts: Array = c["pts"]
		var r0: float = c["r"]
		var r1: float = c.get("r1", r0)
		var lit_t: float = c.get("t", 1e6)
		var seg: int = c.get("seg", default_seg)
		var knots: float = c.get("knots", 0.0)
		var seed: float = c.get("seed", fmod(ci * 0.61803, 1.0))
		var col := Color(c.get("sway", 0.0), c.get("mode", 0.0), seed, c.get("pulse", 0.0))
		var samples: Array = []
		var length := 0.0
		for i in range(seg + 1):
			var p := catmull(pts, float(i) / seg)
			if i > 0:
				length += p.distance_to(samples[i - 1])
			samples.append(p)
		var start := verts.size()
		var prev_n := Vector3.ZERO
		for i in range(seg + 1):
			var u := float(i) / seg
			var p: Vector3 = samples[i]
			var a_p: Vector3 = samples[maxi(i - 1, 0)]
			var b_p: Vector3 = samples[mini(i + 1, seg)]
			var tan := (b_p - a_p).normalized()
			var nrm: Vector3
			if i == 0:
				nrm = tan.cross(Vector3.UP if absf(tan.y) < 0.9 else Vector3.RIGHT).normalized()
			else:
				nrm = (prev_n - tan * prev_n.dot(tan)).normalized()
			prev_n = nrm
			var bin := tan.cross(nrm)
			var r := lerpf(r0, r1, u)
			if knots > 0.0:
				r *= 1.0 + knots * maxf(0.0, sin(u * length * 1.7 + seed * 20.0)) * maxf(0.0, sin(u * length * 0.37 + seed * 9.0))
			for k in range(radial + 1):
				var a := TAU * k / radial
				var dir := nrm * cos(a) + bin * sin(a)
				verts.append(p + dir * r)
				normals.append(dir)
				uvs.append(Vector2(u, float(k) / radial))
				uv2s.append(Vector2(lit_t, length))
				colors.append(col)
		for i in range(seg):
			for k in range(radial):
				var a0 := start + i * (radial + 1) + k
				var b0 := a0 + radial + 1
				idx.append_array(PackedInt32Array([a0, b0, a0 + 1, a0 + 1, b0, b0 + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	if verts.size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Galhinhos que saem de uma corda (as linhas do vídeo se ramificam como raízes).
## Cada galho acende quando a luz da corda-mãe passa pela base dele.
static func twigs(rng: RandomNumberGenerator, parent: Dictionary, count: int, droop := 0.4) -> Array:
	var out: Array = []
	var pts: Array = parent["pts"]
	var pr: float = parent["r"]
	var pt: float = parent.get("t", 1e6)
	for i in range(count):
		var u := 0.15 + rng.randf() * 0.7
		var base := catmull(pts, u)
		var tan := (catmull(pts, minf(1.0, u + 0.01)) - catmull(pts, maxf(0.0, u - 0.01))).normalized()
		var side := tan.cross(Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5).normalized()).normalized()
		var dir := (side + tan * (rng.randf() - 0.3) * 0.6 + Vector3.DOWN * droop).normalized()
		var length := 0.5 + rng.randf() * 2.0
		var curl := Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * 0.6
		var tpts: Array = [base]
		for k in range(1, 5):
			var f := k / 4.0
			tpts.append(base + dir * length * f + curl * f * f * length)
		out.append({"pts": tpts, "r": pr * 0.55, "r1": pr * 0.12, "seg": 8,
			"t": pt + u / 0.3 if pt < 1e5 else 1e6,
			"sway": parent.get("sway", 0.0), "mode": parent.get("mode", 0.0), "pulse": parent.get("pulse", 0.0)})
	return out


## Ponto na curva Catmull-Rom uniforme por u em [0, 1].
static func catmull(pts: Array, u: float) -> Vector3:
	var n := pts.size()
	if n == 1:
		return pts[0]
	var f := clampf(u, 0.0, 1.0) * (n - 1)
	var i := mini(int(f), n - 2)
	var t := f - i
	var p0: Vector3 = pts[maxi(i - 1, 0)]
	var p1: Vector3 = pts[i]
	var p2: Vector3 = pts[i + 1]
	var p3: Vector3 = pts[mini(i + 2, n - 1)]
	return p1.cubic_interpolate(p2, p0, p3, t)


## Nuvem de pontos redondos aditivos.
func points(positions: PackedVector3Array, color: Color, size: float, opacity := 1.0, colors := PackedColorArray()) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	if colors.is_empty():
		colors.resize(positions.size())
		colors.fill(Color.WHITE)
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arrays)
	var m := ShaderMaterial.new()
	m.shader = POINTS_SHADER
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("opacity", opacity)
	var node := add(mesh, m)
	node.extra_cull_margin = 200.0
	return node


## Curva pendurada (do teto ao chão) com um balanço aleatório.
static func hanging(rng: RandomNumberGenerator, x: float, z: float, top: float, bottom: float, sway := 3.0) -> Array:
	var pts: Array = []
	var dx := (rng.randf() - 0.5) * sway
	var dz := (rng.randf() - 0.5) * sway
	var wob := 0.6 + rng.randf() * 1.4
	for i in range(9):
		var k := i / 8.0
		pts.append(Vector3(x + dx * sin(k * 3.0) + sin(k * 9.0 + x) * wob * 0.5 + (rng.randf() - 0.5) * 0.8, lerpf(bottom, top, k), z + dz * k * k + cos(k * 7.0 + z) * wob * 0.5 + (rng.randf() - 0.5) * 0.8))
	return pts


## Curva entre a e b que cede no meio.
static func sagging(rng: RandomNumberGenerator, a: Vector3, b: Vector3, sag: float) -> Array:
	var pts: Array = []
	for i in range(7):
		var k := i / 6.0
		var p := a.lerp(b, k)
		p.y -= sin(k * PI) * sag
		p.x += (rng.randf() - 0.5) * 0.6
		p.z += (rng.randf() - 0.5) * 0.6
		pts.append(p)
	return pts
