class_name EfetivadoShards
extends Node3D
## O mundo 2D se partindo na passagem para o 3D: o último quadro do jogo vira uma placa de
## vidro na frente da câmera, exatamente do tamanho da tela (o primeiro quadro 3D é idêntico
## ao último 2D). A placa trinca a partir do ponto onde o Núcleo chama, as trincas acendem com
## a luz dourada e os cacos explodem em 3D, em câmera lenta no começo, girando e faiscando;
## a câmera atravessa os pedaços até a sala de verdade, que estava ali atrás o tempo todo.
##
## Os cacos são montados uma vez (prepare, na pré-carga do 3D) numa placa de altura 1 e só
## "armados" na hora da quebra (arm): assim a passagem não engasga.

const SHARD_SHADER := preload("res://assets/shaders/efetivado_shard.gdshader")
const COLS := 12
const ROWS := 7
## segundos com a placa só trincando, antes de estourar
const CRACK := 0.3

var age := 0.0
var _warp := 0.0
var _live := false
var _items: Array = []
var _mat: ShaderMaterial
var _plate: Node3D
var _aspect := 16.0 / 9.0
var _gravity_local := Vector3.ZERO


func is_live() -> bool:
	return _live


func clear() -> void:
	_live = false
	age = 0.0
	_warp = 0.0
	visible = false


## Monta os triângulos de uma placa de altura 1 (largura = aspect), centrada na origem.
func prepare(aspect: float) -> void:
	if _plate != null:
		return
	_aspect = aspect
	_mat = ShaderMaterial.new()
	_mat.shader = SHARD_SHADER
	_plate = Node3D.new()
	_plate.name = "Placa2D"
	add_child(_plate)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2048
	# grade torta de pontos (as bordas da tela ficam retas)
	var grid: Array = []
	for j in range(ROWS + 1):
		var row: Array = []
		for i in range(COLS + 1):
			var uv := Vector2(float(i) / COLS, float(j) / ROWS)
			if i > 0 and i < COLS:
				uv.x += rng.randf_range(-0.38, 0.38) / COLS
			if j > 0 and j < ROWS:
				uv.y += rng.randf_range(-0.38, 0.38) / ROWS
			row.append(uv)
		grid.append(row)
	for j in range(ROWS):
		for i in range(COLS):
			var a: Vector2 = grid[j][i]
			var b: Vector2 = grid[j][i + 1]
			var c: Vector2 = grid[j + 1][i + 1]
			var d: Vector2 = grid[j + 1][i]
			var pair: Array = [[a, b, c], [a, c, d]] if rng.randf() < 0.5 else [[a, b, d], [b, c, d]]
			for t in pair:
				_add_shard(t, rng)
	visible = false


func _add_shard(t: Array, rng: RandomNumberGenerator) -> void:
	var pts: Array = []
	for uv in t:
		pts.append(Vector3((uv.x - 0.5) * _aspect, 0.5 - uv.y, 0.0))
	var c3: Vector3 = (pts[0] + pts[1] + pts[2]) / 3.0
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([pts[0] - c3, pts[1] - c3, pts[2] - c3])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([t[0], t[1], t[2]])
	arrays[Mesh.ARRAY_TEX_UV2] = PackedVector2Array([Vector2(1, 0), Vector2(0, 1), Vector2(0, 0)])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 2.0
	_plate.add_child(node)
	node.position = c3
	_items.append({"node": node, "base": c3, "uv": (t[0] + t[1] + t[2]) / 3.0, "vel": Vector3.ZERO,
		"axis": Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(),
		"spin": rng.randf_range(2.0, 8.0) * (1.0 if rng.randf() < 0.5 else -1.0),
		"jitter": Vector3(rng.randf_range(0.6, 1.3), rng.randf_range(0.3, 1.5), rng.randf_range(-0.1, 0.45)),
		"delay": 0.0, "ph": rng.randf() * TAU})


## Põe a placa na frente da câmera (a depth metros), com o quadro 2D, e arma a trinca a partir
## de origin (ponto da tela, 0..1).
func arm(frame: Texture2D, cam: Camera3D, depth: float, origin: Vector2) -> void:
	prepare(_aspect)
	_mat.set_shader_parameter("frame", frame)
	var h := 2.0 * depth * tan(deg_to_rad(cam.fov) * 0.5)
	var xf := cam.global_transform
	_plate.global_transform = Transform3D(xf.basis.orthonormalized().scaled(Vector3(h, h, h)), xf.origin - xf.basis.z.normalized() * depth)
	# gravidade do mundo vista de dentro da placa (que está girada e escalada)
	_gravity_local = _plate.global_transform.basis.inverse() * Vector3(0.0, -h * 0.55, 0.0)
	for it in _items:
		var cuv: Vector2 = it["uv"]
		var away := (cuv - origin) * Vector2(_aspect, 1.0)
		var dist := away.length()
		var dir2 := away / maxf(dist, 0.001)
		var j: Vector3 = it["jitter"]
		var speed := lerpf(2.4, 0.8, clampf(dist, 0.0, 1.0)) * 0.6
		it["vel"] = Vector3(dir2.x, -dir2.y, 0.0) * speed * j.x + Vector3(0.0, j.z * 0.3, j.y * 0.55)
		it["delay"] = dist * 0.2
		var node: MeshInstance3D = it["node"]
		node.position = it["base"]
		node.basis = Basis.IDENTITY
		node.visible = true
		node.set_instance_shader_parameter("lit", 0.0)
		node.set_instance_shader_parameter("fade", 1.0)
		node.set_instance_shader_parameter("sheen", 0.0)
	age = 0.0
	_warp = 0.0
	_live = true
	visible = true


## Avança os cacos. A explosão começa em câmera lenta e acelera.
func update(dt: float) -> void:
	if not _live:
		return
	age += dt
	_warp += dt * lerpf(0.22, 1.2, smoothstep(CRACK + 0.15, CRACK + 0.9, age))
	for it in _items:
		var node: MeshInstance3D = it["node"]
		var delay: float = it["delay"]
		# a trinca corre do ponto de impacto para as bordas
		var lit := clampf((age - delay * 0.9) / 0.06, 0.0, 1.0)
		var t := _warp - CRACK * 0.22 - delay * 0.5
		if age < CRACK or t <= 0.0:
			node.set_instance_shader_parameter("lit", lit)
			continue
		node.position = (it["base"] as Vector3) + (it["vel"] as Vector3) * t + _gravity_local * (0.5 * t * t)
		node.basis = Basis(it["axis"], float(it["spin"]) * t)
		var fade := clampf(1.0 - (t - 0.55) / 0.5, 0.0, 1.0)
		node.visible = fade > 0.01
		node.set_instance_shader_parameter("lit", lit * clampf(1.0 - t / 0.9, 0.3, 1.0))
		node.set_instance_shader_parameter("fade", fade)
		node.set_instance_shader_parameter("sheen", pow(absf(sin(float(it["spin"]) * t + float(it["ph"]))), 40.0) * fade * 0.6)
