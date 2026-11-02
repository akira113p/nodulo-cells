extends RefCounted
## Fogo e fumaça originais do GTA San Andreas recriados no Godot.
## Os dados vêm do próprio jogo (tools/extract_gta_fx.py): models/effects.fxp vira
## data/gta_fire_fx.json e as texturas do effectsPC.txd viram assets/sprites/gta_fx/.
## Cada emissor ("prim") de um sistema vira um GPUParticles3D com a textura, a mistura
## (SRCBLEND/DSTBLEND), a taxa, a vida, a velocidade, o ângulo, a força, a rotação, o
## tamanho e a cor/alfa ao longo da vida definidos pela Rockstar. Nada é inventado.
## A escolha do sistema pela força segue o gta_sa.exe (análise com o REA/Ghidra,
## FUN_00539376): força <= 1 -> "fire", <= 2 -> "fire_med", acima disso -> "fire_large".
## GTA San Andreas © Rockstar Games — uso acadêmico (CREDITOS.md).

const Arquivos := preload("res://scripts/sistema/arquivos.gd")
const DATA_PATH := "res://data/gta_fire_fx.json"
const TEXTURE_DIR := "res://assets/sprites/gta_fx/"
## o SA usa Z para cima; o Godot usa Y
const SA_UP := Vector3.UP

static var _data: Dictionary = {}
static var _textures: Dictionary = {}


static func system_for_strength(strength: float) -> String:
	if strength <= 1.0:
		return "fire"
	if strength <= 2.0:
		return "fire_med"
	return "fire_large"


static func has_system(system_name: String) -> bool:
	return _systems().has(system_name)


## Monta um sistema inteiro. "only" filtra emissores pelo nome do prim; "skip" os ignora.
static func build(system_name: String, scale := 1.0, only: Array = [], skip: Array = ["heathaze"]) -> Node3D:
	var root := Node3D.new()
	root.name = "SA_" + system_name
	var system: Dictionary = _systems().get(system_name, {})
	var index := 0
	for prim in system.get("prims", []):
		var prim_name := String(prim.get("name", "prim"))
		if prim_name in skip or (not only.is_empty() and prim_name not in only):
			continue
		var emitter := _emitter(prim, scale)
		if emitter != null:
			emitter.name = "%s_%d" % [prim_name, index]
			root.add_child(emitter)
		index += 1
	return root


## Liga, desliga ou dosa um sistema montado por build().
static func set_intensity(root: Node, amount: float) -> void:
	if root == null:
		return
	for child in root.get_children():
		if child is GPUParticles3D:
			var p := child as GPUParticles3D
			p.emitting = amount > 0.02
			p.amount_ratio = clampf(amount, 0.0, 1.0)


## Partículas presas ao emissor (true) ou soltas no mundo, deixando rastro (false, padrão do jogo).
static func set_local(root: Node, local: bool) -> void:
	for child in root.get_children():
		if child is GPUParticles3D:
			(child as GPUParticles3D).local_coords = local


static func _systems() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(DATA_PATH, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY:
				_data = parsed
	return _data.get("systems", {})


static func _texture(tex_name: String) -> Texture2D:
	if not _textures.has(tex_name):
		var path := TEXTURE_DIR + tex_name + ".png"
		var tex: Texture2D = null
		if ResourceLoader.exists(path):
			tex = load(path) as Texture2D
		elif FileAccess.file_exists(path):
			var img := Arquivos.imagem(path)
			if img != null and not img.is_empty():
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
		_textures[tex_name] = tex
	return _textures[tex_name]


## Primeiro valor de uma curva do FXP ({"keys": [[tempo, valor], ...]}).
static func _first(info: Dictionary, key: String, fallback := 0.0) -> float:
	var curve = info.get(key, {})
	if typeof(curve) == TYPE_DICTIONARY and not curve.get("keys", []).is_empty():
		return float(curve["keys"][0][1])
	if typeof(curve) == TYPE_FLOAT or typeof(curve) == TYPE_INT:
		return float(curve)
	return fallback


static func _keys(info: Dictionary, key: String) -> Array:
	var curve = info.get(key, {})
	return curve.get("keys", []) if typeof(curve) == TYPE_DICTIONARY else []


static func _sample(keys: Array, t: float) -> float:
	if keys.is_empty():
		return 0.0
	if t <= float(keys[0][0]):
		return float(keys[0][1])
	for i in range(keys.size() - 1):
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if t <= float(b[0]):
			var span := maxf(float(b[0]) - float(a[0]), 0.0001)
			return lerpf(float(a[1]), float(b[1]), (t - float(a[0])) / span)
	return float(keys[keys.size() - 1][1])


static func _emitter(prim: Dictionary, scale: float) -> GPUParticles3D:
	var infos: Dictionary = prim.get("infos", {})
	var tex := _texture(String(prim.get("texture", "")))
	if tex == null:
		return null
	var rate := _first(infos.get("emrate", {}), "rate", 5.0)
	var life := _first(infos.get("emlife", {}), "life", 0.6) + _first(infos.get("emlife", {}), "bias", 0.0) * 0.5
	var particles := GPUParticles3D.new()
	particles.amount = maxi(1, int(ceil(rate * life)) + 1)
	particles.lifetime = maxf(life, 0.05)
	particles.local_coords = false
	particles.fixed_fps = 30
	particles.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	particles.visibility_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 10, 8))
	var pm := ParticleProcessMaterial.new()
	# emissor: caixa do tamanho do EMSIZE, deslocada pelo EMPOS
	var em: Dictionary = infos.get("emsize", {})
	var half := Vector3(
		(_first(em, "sizemaxx") - _first(em, "sizeminx")) * 0.5,
		(_first(em, "sizemaxz") - _first(em, "sizeminz")) * 0.5,
		(_first(em, "sizemaxy") - _first(em, "sizeminy")) * 0.5) * scale
	if half.length() > 0.001:
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = half
	var empos: Dictionary = infos.get("empos", {})
	particles.position = Vector3(_first(empos, "x"), _first(empos, "z"), -_first(empos, "y")) * scale
	pm.direction = SA_UP
	pm.spread = _first(infos.get("emangle", {}), "max", 10.0)
	var speed := _first(infos.get("emspeed", {}), "speed", 0.0) * scale
	pm.initial_velocity_min = speed
	pm.initial_velocity_max = speed
	var force: Dictionary = infos.get("force", {})
	pm.gravity = Vector3(_first(force, "forcex"), _first(force, "forcez"), -_first(force, "forcey")) * scale
	var friction := _first(infos.get("friction", {}), "friction", 0.0)
	if friction > 0.0:
		pm.damping_min = friction
		pm.damping_max = friction
	var rot: Dictionary = infos.get("rotspeed", {})
	pm.angular_velocity_min = -_first(rot, "maxccw", 0.0)
	pm.angular_velocity_max = _first(rot, "maxcw", 0.0)
	var emrot: Dictionary = infos.get("emrotation", {})
	pm.angle_min = _first(emrot, "anglemin", 0.0)
	pm.angle_max = _first(emrot, "anglemax", 0.0)
	# tamanho ao longo da vida: SIZEX/SIZEY em metros
	var size: Dictionary = infos.get("size", {})
	var sx := _keys(size, "sizex")
	var sy := _keys(size, "sizey")
	var max_size := 0.01
	for k in sx + sy:
		max_size = maxf(max_size, float(k[1]))
	var curve := Curve.new()
	for i in range(9):
		var t := float(i) / 8.0
		curve.add_point(Vector2(t, (_sample(sx, t) + _sample(sy, t)) * 0.5 / max_size))
	var curve_tex := CurveTexture.new()
	curve_tex.curve = curve
	pm.scale_curve = curve_tex
	# cor e alfa ao longo da vida (COLOURBRIGHT ou COLOUR, 0..255)
	var col: Dictionary = infos.get("colourbright", infos.get("colour", {}))
	var times := {}
	for channel in ["red", "green", "blue", "alpha"]:
		for k in _keys(col, channel):
			times[snappedf(float(k[0]), 0.001)] = true
	var stops: Array = times.keys()
	stops.sort()
	if not stops.is_empty():
		var gradient := Gradient.new()
		var offsets := PackedFloat32Array()
		var colors := PackedColorArray()
		for t in stops:
			offsets.append(float(t))
			colors.append(Color(_sample(_keys(col, "red"), t) / 255.0, _sample(_keys(col, "green"), t) / 255.0,
				_sample(_keys(col, "blue"), t) / 255.0, _sample(_keys(col, "alpha"), t) / 255.0))
		gradient.offsets = offsets
		gradient.colors = colors
		var gtex := GradientTexture1D.new()
		gtex.gradient = gradient
		pm.color_ramp = gtex
	particles.process_material = pm
	# quadrado com a textura do SA; DSTBLEND 1 (ONE) = aditivo, 5 (INVSRCALPHA) = mistura
	var max_x := 0.05
	var max_y := 0.05
	for k in sx:
		max_x = maxf(max_x, float(k[1]))
	for k in sy:
		max_y = maxf(max_y, float(k[1]))
	var quad := QuadMesh.new()
	quad.size = Vector2(max_x, max_y) * scale
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if int(prim.get("dstblendid", 5)) == 1 else BaseMaterial3D.BLEND_MODE_MIX
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	# as cores do effects.fxp são sRGB (0..255): sem isso o laranja vira amarelo
	mat.vertex_color_is_srgb = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	quad.material = mat
	particles.draw_pass_1 = quad
	return particles
