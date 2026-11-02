class_name EfetivadoFx
extends Node3D
## Partículas e texturas procedurais da cena final: rolos de poeira, faixas de
## areia, flocos iridescentes, faíscas, brilhos no piso, retalhos da camisa que
## se desfaz e a magia nas mãos. O cenário (efetivado_stage.gd) só posiciona.

var halo_tex: GradientTexture2D
var cloud_tex: ImageTexture
var prism_tex: GradientTexture2D
var scrap_tex: ImageTexture
var streak_tex: GradientTexture2D

var smoke: CPUParticles3D
var streaks: CPUParticles3D
var prisms: CPUParticles3D
var embers: CPUParticles3D
var glints: CPUParticles3D
var scraps: CPUParticles3D
var edge_sparks: CPUParticles3D
var magic: Array[CPUParticles3D] = []


func _ready() -> void:
	halo_tex = _radial([[0.0, Color(1, 1, 1, 1)], [0.3, Color(1, 1, 1, 0.45)], [1.0, Color(1, 1, 1, 0)]])
	prism_tex = _radial([[0.0, Color(1, 1, 1, 0.0)], [0.42, Color(1, 0.95, 0.85, 0.15)], [0.55, Color(1.0, 0.35, 0.75, 0.75)],
		[0.64, Color(0.35, 0.85, 1.0, 0.9)], [0.73, Color(0.45, 1.0, 0.55, 0.8)], [0.82, Color(1.0, 0.9, 0.35, 0.6)], [1.0, Color(1, 1, 1, 0)]])
	streak_tex = _linear([[0.0, Color(1, 1, 1, 0)], [0.5, Color(1, 1, 1, 1)], [1.0, Color(1, 1, 1, 0)]])
	cloud_tex = _cloud_texture()
	scrap_tex = _scrap_texture()
	_build()
	build_extras()


# ---------------------------------------------------------------- texturas

static func _radial(stops: Array) -> GradientTexture2D:
	var t := GradientTexture2D.new()
	t.gradient = _gradient(stops)
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	return t


static func _linear(stops: Array) -> GradientTexture2D:
	var t := GradientTexture2D.new()
	t.gradient = _gradient(stops)
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(1, 0)
	t.width = 64
	t.height = 8
	return t


static func _gradient(stops: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(stops.map(func(s): return s[0]))
	g.colors = PackedColorArray(stops.map(func(s): return s[1]))
	return g


## Nuvem macia: ruído fractal recortado por uma queda radial.
static func _cloud_texture() -> ImageTexture:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.03
	n.fractal_octaves = 4
	n.seed = 7
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var d := Vector2(x - size * 0.5, y - size * 0.5).length() / (size * 0.5)
			var fall := 1.0 - smoothstep(0.35, 1.0, d)
			var v := (n.get_noise_2d(x, y) * 0.5 + 0.5) * fall
			img.set_pixel(x, y, Color(1, 1, 1, clampf(v * 1.7 - 0.3, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


## Retalho de tecido com borda irregular.
static func _scrap_texture() -> ImageTexture:
	var n := FastNoiseLite.new()
	n.frequency = 0.18
	n.seed = 3
	var size := 32
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var d := Vector2((x - 16) / 13.0, (y - 16) / 9.0).length()
			var a := 1.0 if d + n.get_noise_2d(x, y) * 0.55 < 0.85 else 0.0
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- partículas

func _pmat(tex: Texture2D, additive: bool, billboard := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	m.disable_fog = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
	return m


func _system(amount: int, lifetime: float, mesh: Mesh) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.local_coords = false
	p.mesh = mesh
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	add_child(p)
	return p


func _quad(size: Vector2, mat: Material, face := PlaneMesh.FACE_Z) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = size
	q.orientation = face
	q.material = mat
	return q


static func _ramp(colors: Array) -> Gradient:
	var stops: Array = []
	for i in range(colors.size()):
		stops.append([float(i) / (colors.size() - 1), colors[i]])
	return _gradient(stops)


func _build() -> void:
	# rolos de poeira grandes que o vento empurra
	smoke = _system(30, 7.0, _quad(Vector2(1, 1), _pmat(cloud_tex, false)))
	smoke.emission_box_extents = Vector3(4.5, 1.4, 7.0)
	smoke.direction = Vector3(0, 0.05, -1)
	smoke.spread = 12.0
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 2.4
	smoke.angle_min = 0.0
	smoke.angle_max = 360.0
	smoke.angular_velocity_min = -12.0
	smoke.angular_velocity_max = 12.0
	smoke.scale_amount_min = 2.6
	smoke.scale_amount_max = 5.5
	smoke.color_ramp = _ramp([Color(0.88, 0.74, 0.54, 0.0), Color(0.88, 0.74, 0.54, 0.42), Color(0.85, 0.7, 0.5, 0.36), Color(0.85, 0.7, 0.5, 0.0)])
	# faixas de areia rápidas, esticadas na direção do vento
	var smat := _pmat(streak_tex, true, false)
	streaks = _system(90, 0.7, _quad(Vector2(0.03, 0.9), smat, PlaneMesh.FACE_X))
	streaks.particle_flag_align_y = true
	streaks.emission_box_extents = Vector3(2.5, 1.5, 5.0)
	streaks.direction = Vector3(0, 0.02, -1)
	streaks.spread = 4.0
	streaks.initial_velocity_min = 7.0
	streaks.initial_velocity_max = 11.0
	streaks.gravity = Vector3.ZERO
	streaks.scale_amount_min = 0.6
	streaks.scale_amount_max = 1.4
	streaks.color_ramp = _ramp([Color(1, 0.93, 0.78, 0.0), Color(1, 0.93, 0.78, 0.35), Color(1, 0.9, 0.7, 0.0)])
	# flocos iridescentes que flutuam no ar
	prisms = _system(26, 3.5, _quad(Vector2(1, 1), _pmat(halo_tex, true)))
	prisms.emission_box_extents = Vector3(3.0, 1.4, 4.0)
	prisms.direction = Vector3(0, 0.1, -1)
	prisms.spread = 40.0
	prisms.initial_velocity_min = 0.6
	prisms.initial_velocity_max = 1.8
	prisms.angle_min = 0.0
	prisms.angle_max = 360.0
	prisms.angular_velocity_min = -40.0
	prisms.angular_velocity_max = 40.0
	prisms.scale_amount_min = 0.3
	prisms.scale_amount_max = 1.3
	prisms.color_initial_ramp = _ramp([Color(0.6, 0.4, 0.9), Color(0.35, 0.75, 0.9), Color(0.4, 0.9, 0.55), Color(0.9, 0.45, 0.7), Color(0.9, 0.78, 0.4)])
	prisms.color_ramp = _ramp([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.32), Color(1, 1, 1, 0.0)])
	# faíscas laranja
	embers = _system(220, 2.2, _quad(Vector2(0.05, 0.05), _pmat(halo_tex, true)))
	embers.emission_box_extents = Vector3(3.5, 1.8, 4.0)
	embers.direction = Vector3(0, 0.25, -1)
	embers.spread = 30.0
	embers.initial_velocity_min = 1.5
	embers.initial_velocity_max = 4.5
	embers.scale_amount_min = 0.4
	embers.scale_amount_max = 1.3
	embers.color_ramp = _ramp([Color(1, 0.8, 0.4, 0), Color(1, 0.62, 0.22, 1), Color(1, 0.4, 0.1, 0)])
	# brilhos que piscam no piso
	glints = _system(28, 0.35, _quad(Vector2(0.06, 0.06), _pmat(halo_tex, true)))
	glints.emission_box_extents = Vector3(1.6, 0.0, 6.0)
	glints.direction = Vector3.UP
	glints.initial_velocity_min = 0.0
	glints.initial_velocity_max = 0.05
	glints.gravity = Vector3.ZERO
	glints.scale_amount_min = 0.5
	glints.scale_amount_max = 1.6
	glints.color_ramp = _ramp([Color(1, 0.95, 0.8, 0), Color(1, 0.95, 0.85, 1), Color(1, 0.9, 0.7, 0)])
	# retalhos da camisa branca, girando e queimando na borda
	scraps = _system(90, 1.3, _quad(Vector2(0.11, 0.11), _pmat(scrap_tex, false)))
	scraps.emission_box_extents = Vector3(0.17, 0.25, 0.12)
	scraps.direction = Vector3(0, 0.3, -1)
	scraps.spread = 35.0
	scraps.initial_velocity_min = 1.0
	scraps.initial_velocity_max = 3.0
	scraps.angle_min = 0.0
	scraps.angle_max = 360.0
	scraps.angular_velocity_min = -420.0
	scraps.angular_velocity_max = 420.0
	scraps.damping_min = 0.5
	scraps.damping_max = 1.5
	scraps.scale_amount_min = 0.5
	scraps.scale_amount_max = 1.5
	scraps.color_ramp = _ramp([Color(0.95, 0.93, 0.88, 1), Color(0.9, 0.84, 0.74, 0.9), Color(1, 0.62, 0.25, 0.8), Color(0.25, 0.16, 0.08, 0.6), Color(0.1, 0.06, 0.03, 0)])
	# centelhas na borda da dissolução (laranja na camisa, verde no terno)
	edge_sparks = _system(140, 0.6, _quad(Vector2(0.035, 0.035), _pmat(halo_tex, true)))
	edge_sparks.emission_box_extents = Vector3(0.2, 0.25, 0.14)
	edge_sparks.direction = Vector3(0, 0.6, -1)
	edge_sparks.spread = 60.0
	edge_sparks.initial_velocity_min = 0.5
	edge_sparks.initial_velocity_max = 2.0
	edge_sparks.color_initial_ramp = _ramp([Color(1, 0.75, 0.35), Color(1, 0.95, 0.8), Color(0.45, 1.0, 0.65)])
	edge_sparks.color_ramp = _ramp([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	# magia verde nas mãos
	for i in range(2):
		var m := _system(90, 0.9, _quad(Vector2(0.05, 0.05), _pmat(halo_tex, true)))
		m.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		m.emission_sphere_radius = 0.1
		m.direction = Vector3.UP
		m.spread = 180.0
		m.initial_velocity_min = 0.2
		m.initial_velocity_max = 1.0
		m.gravity = Vector3(0, 0.7, 0)
		m.color_ramp = _ramp([Color(0.55, 1, 0.69, 1), Color(0.75, 0.55, 1, 0.8), Color(1, 0.94, 0.7, 0)])
		magic.append(m)


## Mantém a tempestade em volta dele, levada pelo vento (mundo).
func follow(center: Vector3, wind: Vector3, storm: float) -> void:
	var on := storm > 0.05
	var push := wind * 3.5
	smoke.position = center + Vector3(0, 1.4, 3.0)
	smoke.gravity = push * 0.4 + Vector3(0, 0.05, 0)
	smoke.emitting = on
	streaks.position = center + Vector3(0, 1.3, 3.0)
	streaks.emitting = on and wind.length() > 0.2
	prisms.position = center + Vector3(0, 1.5, 2.0)
	prisms.gravity = push * 0.6
	prisms.emitting = on
	embers.position = center + Vector3(0, 1.4, 2.0)
	embers.gravity = Vector3(0, 0.4, -1.0) + push
	embers.emitting = on
	glints.position = center + Vector3(0, 0.03, 1.0)
	glints.emitting = on


## Retalhos e centelhas saem da frente da dissolução, que sobe das pernas à cabeça.
func shred(center: Vector3, wind: Vector3, active: bool) -> void:
	scraps.position = center
	edge_sparks.position = center
	scraps.gravity = Vector3(0, 0.4, 0) + wind * 4.0
	edge_sparks.gravity = Vector3(0, 0.8, 0) + wind * 2.0
	scraps.emitting = active
	edge_sparks.emitting = active


# ---------------------------------------------------------------- linhas dinâmicas, faixas e faíscas verdes

const CABLE_SHADER := preload("res://assets/shaders/efetivado_cable.gdshader")
const RIBBON_SHADER := preload("res://assets/shaders/efetivado_ribbon.gdshader")

var cables: Array[MeshInstance3D] = []
var ribbons: Array = []
var green_sparks: CPUParticles3D
var chest_magic: CPUParticles3D
## Tracinhos verdes de energia que voam quando as linhas despertam.
var dashes: CPUParticles3D


func build_extras() -> void:
	for i in range(4):
		var m := ShaderMaterial.new()
		m.shader = CABLE_SHADER
		m.set_shader_parameter("dead", Color("#1c2629"))
		m.set_shader_parameter("lit_color", Color("#5dff7a"))
		m.set_shader_parameter("speed", 0.45)
		m.set_shader_parameter("glow", 0.55)
		m.set_shader_parameter("stripe", 0.75)
		m.set_shader_parameter("dead", Color("#17120e"))
		m.set_shader_parameter("hold", 0.8)
		m.set_shader_parameter("decay", 1.2)
		m.set_shader_parameter("cool", 0.1)
		m.set_shader_parameter("sway", 0.0)
		var node := MeshInstance3D.new()
		node.material_override = m
		node.visible = false
		node.extra_cull_margin = 100.0
		add_child(node)
		cables.append(node)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in range(6):
		var pm := PlaneMesh.new()
		pm.orientation = PlaneMesh.FACE_Z
		pm.size = Vector2(1, 1)
		pm.subdivide_width = 40
		var mat := ShaderMaterial.new()
		mat.shader = RIBBON_SHADER
		mat.set_shader_parameter("hue_seed", rng.randf())
		var node := MeshInstance3D.new()
		node.mesh = pm
		node.material_override = mat
		node.visible = false
		node.extra_cull_margin = 20.0
		add_child(node)
		ribbons.append({"m": node, "ph": rng.randf() * TAU, "off": Vector3((rng.randf() - 0.5) * 1.6, 0.4 + rng.randf() * 1.4, (rng.randf() - 0.5) * 1.2), "len": 2.0 + rng.randf() * 3.0, "wid": 0.5 + rng.randf() * 0.9})
	green_sparks = _system(160, 1.2, _quad(Vector2(0.09, 0.09), _pmat(halo_tex, true)))
	green_sparks.emission_box_extents = Vector3(8, 3, 8)
	green_sparks.direction = Vector3.UP
	green_sparks.spread = 180.0
	green_sparks.initial_velocity_min = 0.3
	green_sparks.initial_velocity_max = 3.0
	green_sparks.gravity = Vector3(0, 0.4, 0)
	green_sparks.damping_min = 0.2
	green_sparks.damping_max = 0.6
	green_sparks.color_ramp = _ramp([Color(0.5, 1, 0.5, 0), Color(0.5, 1, 0.55, 1), Color(0.6, 1, 0.7, 0)])
	var dash_mat := StandardMaterial3D.new()
	dash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dash_mat.vertex_color_use_as_albedo = true
	dash_mat.disable_fog = true
	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3(0.006, 0.9, 0.006)
	dash_mesh.material = dash_mat
	dashes = _system(100, 1.4, dash_mesh)
	dashes.particle_flag_align_y = true
	dashes.emission_box_extents = Vector3(7, 3, 7)
	dashes.direction = Vector3(1, 0.2, 0.3)
	dashes.spread = 180.0
	dashes.initial_velocity_min = 1.5
	dashes.initial_velocity_max = 5.0
	dashes.gravity = Vector3.ZERO
	dashes.scale_amount_min = 0.5
	dashes.scale_amount_max = 1.6
	dashes.color_ramp = _ramp([Color(0.25, 1, 0.4, 0), Color(0.3, 1, 0.45, 0.9), Color(0.4, 1, 0.55, 0)])
	chest_magic = _system(90, 1.0, _quad(Vector2(0.06, 0.06), _pmat(halo_tex, true)))
	chest_magic.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	chest_magic.emission_sphere_radius = 0.15
	chest_magic.direction = Vector3.UP
	chest_magic.spread = 180.0
	chest_magic.initial_velocity_min = 0.2
	chest_magic.initial_velocity_max = 0.8
	chest_magic.color_ramp = _ramp([Color(0.55, 1, 0.69, 1), Color(0.88, 1, 0.82, 0.8), Color(1, 1, 1, 0)])


# ---------------------------------------------------------------- física das cordas
## Cada corda é uma corda de Verlet (ROPE_N pontos) presa nas pontas e nas mãos dele. O
## desenho do plano continua sendo o "molde": cada ponto é puxado para o molde por uma mola,
## fraca perto da mão (ali a corda balança, cede e chicoteia de verdade) e forte longe dela
## (no céu ela mantém a composição do plano). O cutscene informa as mãos (pins), o vento,
## o passo de tempo e o "chicote" dos planos agitados; quando o plano muda, a corda renasce
## no molde novo.
const ROPE_N := 30
var pins: Array[Vector3] = []
var rope_dt := 0.0
var rope_wind := Vector3.ZERO
var whip := 0.0
var rope_time := 0.0
var shot_key := -1
var _ropes := {}


func _rope_step(i: int, mold: PackedVector3Array) -> PackedVector3Array:
	var st: Dictionary = _ropes.get(i, {})
	if st.is_empty() or int(st["key"]) != shot_key or rope_dt <= 0.0:
		st = {"p": mold.duplicate(), "o": mold.duplicate(), "key": shot_key}
		_ropes[i] = st
		if rope_dt <= 0.0:
			return mold
	var p: PackedVector3Array = st["p"]
	var o: PackedVector3Array = st["o"]
	var n := mold.size()
	var dt := minf(rope_dt, 1.0 / 30.0)
	# pontos presos: pontas no molde e o ponto mais perto de cada mão, na mão
	var pinned := {0: mold[0], n - 1: mold[n - 1]}
	var free_w := PackedFloat32Array()
	free_w.resize(n)
	free_w.fill(1.0)
	for h in pins:
		var best := -1
		var best_d := 0.25
		for k in range(1, n - 1):
			var d := mold[k].distance_to(h)
			if d < best_d:
				best_d = d
				best = k
		if best >= 0:
			pinned[best] = h
			for k in range(n):
				free_w[k] = minf(free_w[k], clampf(absf(k - best) / 9.0, 0.0, 1.0))
	# Verlet: inércia + gravidade + vento + chicote
	var g := Vector3(0, -6.5, 0)
	for k in range(n):
		if pinned.has(k):
			continue
		var vel := (p[k] - o[k]) * 0.985
		var acc := g + rope_wind * 1.6
		if whip > 0.0:
			var tan := (mold[mini(k + 1, n - 1)] - mold[maxi(k - 1, 0)]).normalized()
			var side := tan.cross(Vector3.UP if absf(tan.y) < 0.9 else Vector3.RIGHT).normalized()
			var up := side.cross(tan)
			var wave := sin(rope_time * 11.0 - k * 0.55 + i * 1.7)
			acc += (side * wave + up * cos(rope_time * 8.0 - k * 0.4 + i)) * whip * 38.0 * (1.0 - free_w[k] * 0.6)
		o[k] = p[k]
		p[k] += vel + acc * dt * dt
	# restrições: comprimento dos trechos (com um pouco de folga), pinos e mola para o molde
	for _it in range(6):
		for k in range(n - 1):
			var rest := mold[k].distance_to(mold[k + 1]) * 1.03
			var d := p[k + 1] - p[k]
			var len := d.length()
			if len < 0.00001:
				continue
			var diff := (len - rest) / len
			var a_pin := pinned.has(k)
			var b_pin := pinned.has(k + 1)
			if a_pin and b_pin:
				continue
			if a_pin:
				p[k + 1] -= d * diff
			elif b_pin:
				p[k] += d * diff
			else:
				p[k] += d * diff * 0.5
				p[k + 1] -= d * diff * 0.5
		for k in pinned:
			p[k] = pinned[k]
	for k in range(n):
		if pinned.has(k):
			continue
		var stiff := lerpf(0.035, 0.32, free_w[k])
		p[k] = p[k].lerp(mold[k], stiff)
	st["p"] = p
	st["o"] = o
	return p


## Liga a corda i passando pelos pontos; lit_at = segundo em que ela acende e
## origin (0..1) = ponto de onde a luz se espalha (a mão, quando ela passa pela mão).
func set_cable(i: int, pts: Array, lit_at := 1e6, segs := 60, origin := 0.0, r := 0.03) -> void:
	var node := cables[i]
	var wavy := _wavy(pts)
	var mold := PackedVector3Array()
	for k in range(ROPE_N):
		mold.append(EfetivadoSet.catmull(wavy, float(k) / (ROPE_N - 1)))
	var sim := _rope_step(i, mold)
	var path: Array = []
	for q in sim:
		path.append(q)
	# a trança é refeita todo quadro (a corda se mexe): subdivisão menor, mesma silhueta
	node.mesh = EfetivadoSet.tube_mesh(_braid(path, r, maxi(24, int(segs * 0.6))), 4)
	var m := node.material_override as ShaderMaterial
	m.set_shader_parameter("lit_override", lit_at)
	m.set_shader_parameter("lit_origin", origin)
	node.visible = true


## Põe curvas entre os pontos de controle, para a linha não ficar reta como uma barra.
static func _wavy(pts: Array) -> Array:
	var out: Array = [pts[0]]
	for i in range(1, pts.size()):
		var a: Vector3 = pts[i - 1]
		var b: Vector3 = pts[i]
		var d := b - a
		var side := d.cross(Vector3.UP).normalized() if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
		out.append(a.lerp(b, 0.5) + side * d.length() * 0.2 * (1.0 if i % 2 == 0 else -1.0) - Vector3(0, d.length() * 0.08, 0))
		out.append(b)
	return out


## Trança de três fios torcidos em volta da curva (como as cordas do vídeo).
static func _braid(pts: Array, r: float, segs: int) -> Array:
	var center: Array = []
	for i in range(segs + 1):
		center.append(EfetivadoSet.catmull(pts, float(i) / segs))
	var strands: Array = [[], [], []]
	var prev_n := Vector3.ZERO
	var dist := 0.0
	for i in range(center.size()):
		var p: Vector3 = center[i]
		var tan := ((center[mini(i + 1, segs)] as Vector3) - (center[maxi(i - 1, 0)] as Vector3)).normalized()
		var nrm: Vector3
		if i == 0:
			nrm = tan.cross(Vector3.UP if absf(tan.y) < 0.9 else Vector3.RIGHT).normalized()
		else:
			nrm = (prev_n - tan * prev_n.dot(tan)).normalized()
			dist += p.distance_to(center[i - 1])
		prev_n = nrm
		var bin := tan.cross(nrm)
		for s in range(3):
			var a := TAU * s / 3.0 + dist * TAU * 1.6
			strands[s].append(p + (nrm * cos(a) + bin * sin(a)) * r * 0.55)
	var out: Array = []
	for s in range(3):
		out.append({"pts": strands[s], "r": r * 0.42, "r1": r * 0.34, "seg": segs, "seed": 0.2 + s * 0.3})
	return out


func hide_cables() -> void:
	for c in cables:
		c.visible = false


func set_time(vt: float) -> void:
	for c in cables:
		(c.material_override as ShaderMaterial).set_shader_parameter("time", vt)


## Faixas iridescentes em volta de center, correndo na direção flow.
func update_ribbons(t: float, center: Vector3, flow: Vector3, opacity: float) -> void:
	var on := opacity > 0.001
	var dir := flow.normalized()
	var q := Quaternion(Vector3.RIGHT, dir) if dir.length() > 0.0 else Quaternion.IDENTITY
	for i in range(ribbons.size()):
		var it: Dictionary = ribbons[i]
		var node: MeshInstance3D = it["m"]
		node.visible = on
		if not on:
			continue
		var cyc := fmod(t * 0.55 + it["ph"], 3.0) / 3.0
		var travel := lerpf(4.0, -4.0, cyc)
		node.quaternion = q
		node.position = center + (it["off"] as Vector3) - dir * travel
		node.scale = Vector3(it["len"], it["wid"], 1.0)
		var mat := node.material_override as ShaderMaterial
		mat.set_shader_parameter("time", t + i)
		mat.set_shader_parameter("opacity", opacity * sin(cyc * PI) * (0.6 + 0.4 * sin(t * 2.0 + it["ph"])))


## Desliga tudo o que é opcional; cada plano liga o que usa.
func reset() -> void:
	hide_cables()
	update_ribbons(0.0, Vector3.ZERO, Vector3.RIGHT, 0.0)
	for p in [smoke, streaks, prisms, embers, glints, scraps, edge_sparks, green_sparks, chest_magic, dashes, magic[0], magic[1]]:
		(p as CPUParticles3D).emitting = false
