class_name GtaGlassShards3D
extends Node2D
## Cacos de vidro de verdade (3D) quando o CJ atravessa a janela da recepção.
## Os que saem para a rua ficam no palco do CJ (recortados pelo vão da janela, como ele);
## os que espirram para dentro da recepção ficam numa segunda câmera do mesmo mundo 3D, sem
## recorte, por cima do escritório 2D: voam na direção de quem olha, giram pegando a luz do
## fogo e da cidade, quicam no piso e ficam brilhando no chão até a cena acabar.

const SHARD_SHADER := preload("res://assets/shaders/gta_glass_shard.gdshader")
const COMPOSITE_SHADER := preload("res://assets/shaders/gta_cameo_composite.gdshader")
const OUT_COUNT := 40
const IN_COUNT := 36
const GRAVITY := 9.8
const INSIDE_LAYER := 2
## espessura do vidro (m)
const THICKNESS := 0.007
## camada 2D dos cacos de dentro: na frente dos NPCs e dos móveis, atrás do CJ
const INSIDE_Z := 6

## () -> float: o fator de tempo da cena (os cacos entram na câmera lenta do salto)
var time_scale_source := Callable()
var inside_viewport: SubViewport
var inside_camera: Camera3D
var inside_display: Sprite2D
var _main_camera: Camera3D
## quanto o piso desce na tela por metro na direção da câmera (o mesmo 2,5D do CJ)
var floor_k := 0.45
var _shards: Array = []
var _active := false
var _fade_left := -1.0
var _clock := 0.0


func setup(main_viewport: SubViewport, stage: Node3D, main_camera: Camera3D) -> void:
	_main_camera = main_camera
	main_camera.cull_mask = 1
	inside_viewport = SubViewport.new()
	inside_viewport.name = "GlassInsideViewport"
	inside_viewport.size = main_viewport.size
	inside_viewport.transparent_bg = true
	inside_viewport.world_3d = main_viewport.find_world_3d()
	inside_viewport.msaa_3d = Viewport.MSAA_2X
	inside_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	inside_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(inside_viewport)
	inside_camera = Camera3D.new()
	inside_camera.name = "GlassInsideCamera"
	inside_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	inside_camera.cull_mask = 1 << (INSIDE_LAYER - 1)
	inside_viewport.add_child(inside_camera)
	inside_camera.current = true
	inside_display = Sprite2D.new()
	inside_display.name = "GlassInsideComposite"
	inside_display.centered = false
	inside_display.texture = inside_viewport.get_texture()
	inside_display.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	inside_display.z_as_relative = false
	inside_display.z_index = INSIDE_Z
	var composite := ShaderMaterial.new()
	composite.shader = COMPOSITE_SHADER
	composite.set_shader_parameter("distortion_strength", 0.0)
	inside_display.material = composite
	inside_display.visible = false
	add_child(inside_display)
	var material := ShaderMaterial.new()
	material.shader = SHARD_SHADER
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741
	for i in range(OUT_COUNT + IN_COUNT):
		var inside := i >= OUT_COUNT
		var mi := MeshInstance3D.new()
		mi.name = ("ShardIn%d" if inside else "ShardOut%d") % i
		# a maioria média, alguns pedaços grandes (vidro de vitrine não vira pó)
		var big := pow(rng.randf(), 2.2)
		mi.mesh = _shard_mesh(rng, lerpf(0.05, 0.24, big) if inside else lerpf(0.06, 0.3, big))
		mi.material_override = material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		if inside:
			mi.layers = 1 << (INSIDE_LAYER - 1)
			inside_viewport.add_child(mi)
		else:
			stage.add_child(mi)
		_shards.append({"node": mi, "inside": inside, "vel": Vector3.ZERO, "axis": Vector3.UP, "spin": 0.0,
			"age": 0.0, "life": 1.0, "rest": false, "fire": 0.0, "seed": rng.randf() * TAU, "flat": Basis()})


func is_active() -> bool:
	return _active


## Quantos cacos de dentro já pararam no piso (para os testes).
func resting_count() -> int:
	var n := 0
	for s in _shards:
		if bool(s["inside"]) and bool(s["rest"]) and (s["node"] as Node3D).visible:
			n += 1
	return n


func inside_shards() -> Array:
	return _shards.filter(func(s): return bool(s["inside"]))


## O vidro estourou em at (palco 3D): out_dir é o rumo do corpo dele (para a rua).
func burst(at: Vector3, out_dir: Vector3, fire: float) -> void:
	if inside_viewport == null:
		return
	inside_camera.global_transform = _main_camera.global_transform
	inside_camera.size = _main_camera.size
	inside_camera.near = _main_camera.near
	inside_camera.far = _main_camera.far
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var forward := out_dir.normalized()
	for s in _shards:
		var node: MeshInstance3D = s["node"]
		var inside: bool = s["inside"]
		# a vidraça estoura em volta do corpo: cacos mais miúdos e mais rápidos perto do impacto
		var spread := Vector2(rng.randfn(0.0, 0.26), rng.randfn(0.0, 0.3))
		var p := at + Vector3(clampf(spread.x, -0.6, 0.6), clampf(spread.y, -0.65, 0.6), rng.randf_range(-0.02, 0.02))
		var away := Vector3(p.x - at.x, p.y - at.y, 0.0)
		var near_hit := 1.0 - clampf(away.length() / 0.6, 0.0, 1.0)
		node.position = p
		node.basis = Basis(Vector3.BACK, rng.randf() * TAU).orthonormalized()
		var vel: Vector3
		if inside:
			# espirra para dentro, na direção de quem olha
			vel = Vector3(away.x * 2.4 + rng.randf_range(-1.1, 1.1), rng.randf_range(0.3, 2.3) + away.y * 1.6,
				rng.randf_range(1.0, 3.4) * (0.7 + near_hit * 0.6))
		else:
			# vai junto com ele para a rua, abrindo em leque
			vel = forward * rng.randf_range(2.4, 6.2) * (0.7 + near_hit * 0.6) \
				+ Vector3(away.x * 3.2 + rng.randf_range(-1.0, 1.0), rng.randf_range(-0.4, 2.2) + away.y * 2.2, 0.0)
		s["vel"] = vel
		s["axis"] = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)).normalized()
		s["spin"] = rng.randf_range(5.0, 17.0) * (1.0 if rng.randf() < 0.5 else -1.0)
		s["age"] = 0.0
		s["life"] = 1.0e9 if inside else rng.randf_range(2.2, 3.0)
		s["rest"] = false
		s["fire"] = clampf(near_hit * 1.2, 0.2, 1.0) * clampf(fire / 2.0, 0.0, 1.0)
		s["flat"] = Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, -PI * 0.5)
		node.set_instance_shader_parameter("fade", 1.0)
		node.set_instance_shader_parameter("glint", 0.0)
		node.set_instance_shader_parameter("fire", float(s["fire"]))
		node.visible = true
	_active = true
	_fade_left = -1.0
	inside_display.visible = true
	inside_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS


## A cena acabou: os cacos do chão somem devagar (o 2D fica com os caquinhos da janela).
func fade_out(seconds := 1.2) -> void:
	if _active:
		_fade_left = seconds


func clear() -> void:
	_active = false
	_fade_left = -1.0
	for s in _shards:
		(s["node"] as Node3D).visible = false
	if inside_display != null:
		inside_display.visible = false
	if inside_viewport != null:
		inside_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _process(delta: float) -> void:
	if not _active:
		return
	var scale := float(time_scale_source.call()) if time_scale_source.is_valid() else 1.0
	step(delta * scale, delta)


## Avança a física dos cacos: dt no tempo da cena, real_dt para o sumiço no fim.
func step(dt: float, real_dt: float) -> void:
	_clock += dt
	var fade := 1.0
	if _fade_left >= 0.0:
		_fade_left -= real_dt
		fade = clampf(_fade_left / 1.2, 0.0, 1.0)
		if _fade_left <= 0.0:
			clear()
			return
	for s in _shards:
		var node: MeshInstance3D = s["node"]
		if not node.visible:
			continue
		s["age"] = float(s["age"]) + dt
		var age: float = s["age"]
		if age >= float(s["life"]):
			node.visible = false
			continue
		if not bool(s["rest"]):
			var v: Vector3 = s["vel"]
			v.y -= GRAVITY * dt
			v *= 1.0 - 0.12 * dt
			node.position += v * dt
			node.rotate(s["axis"], float(s["spin"]) * dt)
			if bool(s["inside"]):
				var floor_y := -maxf(node.position.z, 0.0) * floor_k + THICKNESS * 0.5
				if node.position.y < floor_y:
					node.position.y = floor_y
					if absf(v.y) < 1.0:
						s["rest"] = true
						v = Vector3.ZERO
					else:
						# quica no piso da recepção, perdendo força
						v = Vector3(v.x * 0.45, -v.y * 0.26, v.z * 0.45)
						s["spin"] = float(s["spin"]) * 0.45
			elif node.position.y < -4.0:
				node.visible = false
			s["vel"] = v
		else:
			# deitado no chão: termina de assentar e faísca de vez em quando
			node.basis = node.basis.orthonormalized().slerp(s["flat"], clampf(dt * 14.0, 0.0, 1.0))
			var tw := pow(maxf(0.0, sin(_clock * 2.1 + float(s["seed"]) * 7.0)), 24.0)
			node.set_instance_shader_parameter("glint", tw)
		node.set_instance_shader_parameter("fire", float(s["fire"]) * exp(-age / 0.45))
		var out_fade := 1.0 if bool(s["inside"]) else clampf((float(s["life"]) - age) / 0.5, 0.0, 1.0)
		node.set_instance_shader_parameter("fade", out_fade * fade)


## Caco irregular (triângulo, quadrilátero ou lasca comprida) com espessura de vidro.
func _shard_mesh(rng: RandomNumberGenerator, size: float) -> ArrayMesh:
	var n := 3 if rng.randf() < 0.55 else (4 if rng.randf() < 0.7 else 5)
	var stretch := rng.randf_range(0.35, 0.85) if rng.randf() < 0.45 else 1.0
	var poly := PackedVector2Array()
	var a0 := rng.randf() * TAU
	for k in range(n):
		var a := a0 + TAU * float(k) / float(n) + rng.randf_range(-0.4, 0.4)
		var r := size * rng.randf_range(0.5, 1.0)
		poly.append(Vector2(cos(a) * r, sin(a) * r * stretch))
	var h := THICKNESS * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(1, n - 1):
		_tri(st, Vector3(poly[0].x, poly[0].y, h), Vector3(poly[k].x, poly[k].y, h), Vector3(poly[k + 1].x, poly[k + 1].y, h), Vector3.BACK, 0.0)
		_tri(st, Vector3(poly[0].x, poly[0].y, -h), Vector3(poly[k].x, poly[k].y, -h), Vector3(poly[k + 1].x, poly[k + 1].y, -h), Vector3.FORWARD, 0.0)
	for k in range(n):
		var p := poly[k]
		var q := poly[(k + 1) % n]
		var side := Vector3(q.y - p.y, p.x - q.x, 0.0).normalized()
		var a := Vector3(p.x, p.y, h)
		var b := Vector3(q.x, q.y, h)
		var c := Vector3(q.x, q.y, -h)
		var d := Vector3(p.x, p.y, -h)
		_tri(st, a, b, c, side, 1.0)
		_tri(st, a, c, d, side, 1.0)
	return st.commit()


## Triângulo com a normal pedida, na ordem que o Godot considera frente (horária).
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3, edge: float) -> void:
	if (b - a).cross(c - a).dot(normal) > 0.0:
		var tmp := b
		b = c
		c = tmp
	for v in [a, b, c]:
		st.set_color(Color(edge, 0.0, 0.0))
		st.set_normal(normal)
		st.add_vertex(v)
