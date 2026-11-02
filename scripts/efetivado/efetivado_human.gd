class_name EfetivadoHuman
extends Node3D

## O estagiário da cena final como humano de verdade (MakeHuman/MPFB2, CC0). São dois
## modelos com o mesmo corpo e o mesmo esqueleto "game_engine": A (camisa branca, gravata
## vermelha) e B (paletó preto). A cena continua mandando o mesmo dicionário de poses do
## boneco antigo (hips, spine, chest, armL, foreL, curlL...), que aqui vira rotação de osso;
## a troca de roupa dissolve A e revela B pela mesma frente, das pernas à cabeça, com o
## mesmo corpo andando o tempo todo. O rosto usa as unidades faciais do pacote faceunits01.

const MODEL_A := preload("res://assets/models/estagiario_3d/estagiario.glb")
const MODEL_B := preload("res://assets/models/estagiario_3d/estagiario_efetivado.glb")
const DISSOLVE := preload("res://assets/shaders/efetivado_human_dissolve.gdshader")
## altura do quadril do boneco antigo: os deslocamentos "hipsPos" das poses são relativos a ela
const OLD_HIPS_Y := 0.98
## osso do MPFB -> junta do boneco antigo que o comanda
const DRIVE := {
	"pelvis": "hips", "spine_01": "spine", "spine_02": "chest_half", "spine_03": "chest",
	"neck_01": "neck", "head": "head",
	"clavicle_l": "shoulderL", "upperarm_l": "armL", "lowerarm_l": "foreL", "hand_l": "handL",
	"clavicle_r": "shoulderR", "upperarm_r": "armR", "lowerarm_r": "foreR", "hand_r": "handR",
	"thigh_l": "thighL", "calf_l": "shinL", "foot_l": "footL",
	"thigh_r": "thighR", "calf_r": "shinR", "foot_r": "footR",
}
## no boneco antigo braço, antebraço e mão pendem retos; o MPFB vem em pose "A"
const HANG_DOWN := ["upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r"]
const FINGERS := ["index", "middle", "ring", "pinky"]
## dobra de cada falange por unidade de "curl" (mão fechada segurando o cabo = 1)
const PHALANX_BEND := [1.15, 1.35, 0.85]
const CLOTHES_HINTS := ["casualsuit", "suit_3", "Gravata"]
const FACE_KEYS := [
	"eyeBlinkLeft", "eyeBlinkRight", "eyeSquintLeft", "eyeSquintRight", "eyeWideLeft", "eyeWideRight",
	"eyeLookUpLeft", "eyeLookUpRight", "eyeLookDownLeft", "eyeLookDownRight",
	"eyeLookInLeft", "eyeLookInRight", "eyeLookOutLeft", "eyeLookOutRight",
	"browInnerUp", "browDownLeft", "browDownRight", "browOuterUpLeft", "browOuterUpRight",
	"jawOpen", "mouthSmileLeft", "mouthSmileRight", "mouthFrownLeft", "mouthFrownRight",
	"mouthStretchLeft", "mouthStretchRight", "mouthPressLeft", "mouthPressRight",
	"mouthUpperUpLeft", "mouthUpperUpRight", "mouthLowerDownLeft", "mouthLowerDownRight",
	"mouthShrugLower", "cheekSquintLeft", "cheekSquintRight", "noseSneerLeft", "noseSneerRight",
]

var progress := 0.0
var _eye_mats: Array[BaseMaterial3D] = []
var models := {}
var skeletons := {}
var clothes := {"A": [], "B": []}
var bodies := {"A": [], "B": []}
var dissolve_mats := {"A": [], "B": []}
var face_targets: Array = []
var badge_pivot: Node3D
var gold_badge: StandardMaterial3D
var _order: PackedInt32Array
var _parent: PackedInt32Array
var _rest_global: Array[Basis] = []
var _rest_local: Array[Basis] = []
var _rest_local_origin: Array[Vector3] = []
var _corr: Array[Basis] = []
var _drive: Array[String] = []
var _finger: Array = []
var _hips_scale := 1.0
var _pose_rot: Array[Quaternion] = []
var _pelvis_pos := Vector3.ZERO
var _sk_ref: Skeleton3D


func _init() -> void:
	name = "Estagiario"
	for key in ["A", "B"]:
		var inst := ((MODEL_A if key == "A" else MODEL_B) as PackedScene).instantiate() as Node3D
		inst.name = "Modelo" + key
		add_child(inst)
		models[key] = inst
		var sk := inst.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		skeletons[key] = sk
		for mi in sk.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			var is_cloth := false
			for hint in CLOTHES_HINTS:
				if String(m.name).contains(hint):
					is_cloth = true
			if is_cloth:
				clothes[key].append(m)
				_make_dissolve(m, key)
			else:
				bodies[key].append(m)
				_fix_materials(m)
			# olhos, cílios, sobrancelhas, dentes e língua não precisam de sombra (custo na GPU integrada)
			var tiny := false
			for k in ["high-poly", "eyebrow", "eyelashes", "teeth", "tongue"]:
				if String(m.name).contains(k):
					tiny = true
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if tiny else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if m.mesh.get_blend_shape_count() > 0:
				var idx := {}
				for k in FACE_KEYS:
					var i := m.find_blend_shape_by_name(k)
					if i >= 0:
						idx[k] = i
				if not idx.is_empty():
					face_targets.append([m, idx])
	_sk_ref = skeletons["A"]
	_prepare_retarget(_sk_ref)
	_build_badges()
	_build_tear()
	_build_tie()
	set_outfit(0.0)


## O glTF do MPFB marca tudo como "alpha blend"; aqui pele, olhos, dentes e sapatos ficam
## opacos e só cabelo, sobrancelha e cílios recortam pelo alfa (sem erro de ordenação).
func _fix_materials(m: MeshInstance3D) -> void:
	var nm := String(m.name)
	# os olhos também: a córnea usa um canto transparente da textura e cobriria a íris
	var cut := nm.contains("eyebrow") or nm.contains("eyelashes") or nm.contains("short02") or nm.contains("high-poly")
	for s in m.mesh.get_surface_count():
		var src := m.mesh.surface_get_material(s) as BaseMaterial3D
		if src == null:
			continue
		var mat := src.duplicate() as BaseMaterial3D
		if cut and nm.contains("high-poly"):
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mat.alpha_scissor_threshold = 0.5
		elif cut:
			# fios e pelos com borda macia: a parte cheia grava profundidade, a ponta mistura
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
		else:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		if nm == "Estagiario_Corpo":
			mat.roughness = 0.58
			mat.metallic_specular = 0.38
		elif nm.contains("short02"):
			# cabelo fosco: com brilho, a luz forte de cima deixava o topo cinza
			mat.roughness = 0.9
			mat.metallic_specular = 0.12
		elif nm.contains("high-poly"):
			mat.roughness = 0.12
			mat.metallic_specular = 0.7
			mat.emission_enabled = true
			mat.emission = Color(0.42, 1.0, 0.58)
			mat.emission_energy_multiplier = 0.0
			_eye_mats.append(mat)
		m.set_surface_override_material(s, mat)


func _make_dissolve(m: MeshInstance3D, key: String) -> void:
	for s in m.mesh.get_surface_count():
		var src := m.mesh.surface_get_material(s) as BaseMaterial3D
		var sm := ShaderMaterial.new()
		sm.shader = DISSOLVE
		if src != null:
			sm.set_shader_parameter("albedo_color", src.albedo_color)
			sm.set_shader_parameter("has_albedo_tex", src.albedo_texture != null)
			if src.albedo_texture != null:
				sm.set_shader_parameter("albedo_tex", src.albedo_texture)
			sm.set_shader_parameter("has_normal_tex", src.normal_enabled and src.normal_texture != null)
			if src.normal_texture != null:
				sm.set_shader_parameter("normal_tex", src.normal_texture)
			sm.set_shader_parameter("roughness", clampf(src.roughness, 0.45, 0.95))
		sm.set_shader_parameter("reveal", key == "B")
		m.set_surface_override_material(s, sm)
		dissolve_mats[key].append(sm)


# ---------------------------------------------------------------- esqueleto

func _prepare_retarget(sk: Skeleton3D) -> void:
	var n := sk.get_bone_count()
	_parent.resize(n)
	_rest_global.resize(n)
	_rest_local.resize(n)
	_rest_local_origin.resize(n)
	_corr.resize(n)
	_drive.resize(n)
	_pose_rot.resize(n)
	_finger.resize(n)
	for i in n:
		_parent[i] = sk.get_bone_parent(i)
		_rest_global[i] = sk.get_bone_global_rest(i).basis.orthonormalized()
		_rest_local[i] = sk.get_bone_rest(i).basis.orthonormalized()
		_rest_local_origin[i] = sk.get_bone_rest(i).origin
		_corr[i] = Basis.IDENTITY
		_drive[i] = String(DRIVE.get(sk.get_bone_name(i), ""))
		_finger[i] = null
	# ordem pai -> filho
	var done := {}
	_order = PackedInt32Array()
	while _order.size() < n:
		for i in n:
			if done.has(i):
				continue
			if _parent[i] < 0 or done.has(_parent[i]):
				_order.append(i)
				done[i] = true
	# braço caído: gira o repouso de cada osso do braço para apontar para baixo
	var child_of := {"upperarm": "lowerarm", "lowerarm": "hand", "hand": "middle_01"}
	for bone in HANG_DOWN:
		var i := sk.find_bone(bone)
		var side: String = bone.right(2)
		var c := sk.find_bone(String(child_of[bone.left(bone.length() - 2)]) + side)
		var dir := (sk.get_bone_global_rest(c).origin - sk.get_bone_global_rest(i).origin).normalized()
		_corr[i] = Basis(Quaternion(dir, Vector3.DOWN))
	# dedos seguem a correção da mão + dobra própria
	for side in ["l", "r"]:
		var hand_corr := _corr[sk.find_bone("hand_" + side)]
		var s := 1.0 if side == "l" else -1.0
		for fi in FINGERS.size():
			for k in 3:
				var b := sk.find_bone("%s_%02d_%s" % [FINGERS[fi], k + 1, side])
				if b >= 0:
					_corr[b] = hand_corr
					_finger[b] = [side.to_upper(), fi, k, s]
		for k in 3:
			var b := sk.find_bone("thumb_%02d_%s" % [k + 1, side])
			if b >= 0:
				_corr[b] = hand_corr
				_finger[b] = [side.to_upper(), -1, k, s]
	var pelvis := sk.find_bone("pelvis")
	_hips_scale = sk.get_bone_global_rest(pelvis).origin.y / OLD_HIPS_Y


func _euler(pose: Dictionary, key: String) -> Basis:
	var v: Vector3 = pose.get(key, Vector3.ZERO)
	return Basis.from_euler(v, EULER_ORDER_XYZ)


func apply_pose(pose: Dictionary) -> void:
	var q := {}
	q["hips"] = _euler(pose, "hips")
	q["spine"] = q["hips"] * _euler(pose, "spine")
	var chest := _euler(pose, "chest")
	q["chest_half"] = q["spine"] * Basis(Quaternion.IDENTITY.slerp(chest.get_rotation_quaternion(), 0.5))
	q["chest"] = q["spine"] * chest
	q["neck"] = q["chest"] * _euler(pose, "neck")
	q["head"] = q["neck"] * _euler(pose, "head")
	for s in ["L", "R"]:
		q["shoulder" + s] = q["chest"] * _euler(pose, "shoulder" + s)
		q["arm" + s] = q["shoulder" + s] * _euler(pose, "arm" + s)
		q["fore" + s] = q["arm" + s] * _euler(pose, "fore" + s)
		q["hand" + s] = q["fore" + s] * _euler(pose, "hand" + s)
		q["thigh" + s] = q["hips"] * _euler(pose, "thigh" + s)
		q["shin" + s] = q["thigh" + s] * _euler(pose, "shin" + s)
		q["foot" + s] = q["shin" + s] * _euler(pose, "foot" + s)
	var n := _order.size()
	var posed: Array[Basis] = []
	posed.resize(n)
	for i in _order:
		var p := _parent[i]
		var g: Basis
		if _drive[i] != "":
			g = (q[_drive[i]] as Basis) * _corr[i] * _rest_global[i]
		elif _finger[i] != null:
			var f: Array = _finger[i]
			var side: String = f[0]
			var curl: float = pose.get("curl" + side, 0.3)
			var spread: float = pose.get("spread" + side, 0.0)
			var bend := 0.0
			for k in int(f[2]) + 1:
				bend += PHALANX_BEND[k]
			var r: Basis
			if int(f[1]) < 0:
				# polegar: fecha por cima dos dedos, mais devagar
				r = Basis.from_euler(Vector3(-spread * 0.25, 0.0, -curl * bend * 0.32 * float(f[3])), EULER_ORDER_XYZ)
			else:
				r = Basis.from_euler(Vector3((float(f[1]) - 1.5) * spread * 0.16, 0.0, -curl * bend * float(f[3])), EULER_ORDER_XYZ)
			g = (q["hand" + side] as Basis) * r * _corr[i] * _rest_global[i]
		elif p >= 0:
			g = posed[p] * _rest_local[i]
		else:
			g = _rest_global[i]
		posed[i] = g
		var local := g if p < 0 else posed[p].inverse() * g
		_pose_rot[i] = local.get_rotation_quaternion()
	var hp: Vector3 = pose.get("hipsPos", Vector3.ZERO)
	_pelvis_pos = hp * _hips_scale
	for key in skeletons:
		var sk: Skeleton3D = skeletons[key]
		if not (models[key] as Node3D).visible:
			continue
		for i in n:
			sk.set_bone_pose_rotation(i, _pose_rot[i])
		var pelvis := sk.find_bone("pelvis")
		sk.set_bone_pose_position(pelvis, _rest_local_origin[pelvis] + _rest_global[_parent[pelvis]].inverse() * _pelvis_pos)


# ---------------------------------------------------------------- roupa

func set_outfit(p: float) -> void:
	progress = p
	var th := p * 1.18 - 0.08
	var active := p > 0.001 and p < 0.999
	var a_on := p < 0.999
	var b_on := p > 0.001
	(models["A"] as Node3D).visible = a_on
	(models["B"] as Node3D).visible = b_on
	for m in dissolve_mats["A"]:
		m.set_shader_parameter("threshold", th if active else -0.5)
		m.set_shader_parameter("edge_boost", 2.2 if active else 0.0)
	for m in dissolve_mats["B"]:
		m.set_shader_parameter("threshold", th if active else 1.5)
		m.set_shader_parameter("edge_boost", 1.6 if active else 0.0)
	# durante a troca só o corpo de A aparece (o de B é idêntico e ficaria sobreposto)
	for m in bodies["B"]:
		(m as MeshInstance3D).visible = not active
	badge_pivot.visible = true
	_badge_a.visible = p < 0.55
	_badge_b.visible = p >= 0.55


var _badge_a: Node3D
var _badge_b: Node3D


var _tear: MeshInstance3D
var _tear_trail: MeshInstance3D
var _tear_mat: StandardMaterial3D
## caminho da lágrima no espaço do modelo em repouso: canto de baixo do olho direito até a bochecha
const TEAR_FROM := Vector3(-0.025, 1.576, 0.146)
const TEAR_TO := Vector3(-0.033, 1.528, 0.139)


func _build_tear() -> void:
	var sk: Skeleton3D = skeletons["A"]
	var att := BoneAttachment3D.new()
	att.bone_name = "head"
	sk.add_child(att)
	_tear_mat = StandardMaterial3D.new()
	_tear_mat.albedo_color = Color(0.85, 0.92, 1.0, 0.55)
	_tear_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tear_mat.roughness = 0.04
	_tear_mat.metallic_specular = 1.0
	_tear_mat.emission_enabled = true
	_tear_mat.emission = Color(0.7, 0.85, 1.0)
	_tear_mat.emission_energy_multiplier = 0.35
	var drop := SphereMesh.new()
	drop.radius = 0.0028
	drop.height = 0.0068
	_tear = MeshInstance3D.new()
	_tear.mesh = drop
	_tear.material_override = _tear_mat
	_tear.visible = false
	att.add_child(_tear)
	_tear_trail = MeshInstance3D.new()
	_tear_trail.material_override = _tear_mat
	_tear_trail.visible = false
	att.add_child(_tear_trail)
	_tear_rest = sk.get_bone_global_rest(sk.find_bone("head"))


var _tear_rest := Transform3D.IDENTITY


func _update_tear(k: float, wet: float) -> void:
	if _tear == null:
		return
	var on := k > 0.001 and (models["A"] as Node3D).visible
	_tear.visible = on
	_tear_trail.visible = on
	if not on:
		return
	# posição no espaço do osso da cabeça (o anexo segue o osso posado)
	var inv := _tear_rest.affine_inverse()
	var e := 1.0 - pow(1.0 - clampf(k, 0.0, 1.0), 2.0)
	var head_pt := TEAR_FROM.lerp(TEAR_TO, e)
	_tear.position = inv * head_pt
	_tear.scale = Vector3.ONE * lerpf(0.6, 1.0, minf(1.0, k * 4.0))
	var a := inv * TEAR_FROM
	var b := _tear.position
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var side := (b - a).cross(Vector3(0, 0, 1)).normalized() * 0.0011
	im.surface_add_vertex(a - side)
	im.surface_add_vertex(a + side)
	im.surface_add_vertex(b - side)
	im.surface_add_vertex(b + side)
	im.surface_end()
	_tear_trail.mesh = im
	_tear_mat.emission_energy_multiplier = 0.45 + wet * 0.4


func _build_badges() -> void:
	# crachá preso ao peito (osso spine_03 dos dois modelos se movem igual; usa o de A/B ativo)
	badge_pivot = Node3D.new()
	badge_pivot.name = "Cracha"
	add_child(badge_pivot)
	_badge_a = _badge("VISITANTE", Color("#f4f4ef"), Color("#2a4f7a"), false)
	_badge_b = _badge("EFETIVADO", Color("#d9a94a"), Color("#1b1206"), true)


func _badge(text: String, card: Color, ink: Color, gold: bool) -> Node3D:
	var root := Node3D.new()
	badge_pivot.add_child(root)
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.062, 0.088, 0.004)
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = card
	mat.roughness = 0.32 if gold else 0.5
	mat.metallic = 0.9 if gold else 0.0
	if gold:
		mat.emission_enabled = true
		mat.emission = Color("#ffd27a")
		mat.emission_energy_multiplier = 0.0
		gold_badge = mat
	mi.material_override = mat
	mi.position = Vector3(0, -0.045, 0)
	root.add_child(mi)
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = 22
	lb.pixel_size = 0.0006
	lb.modulate = ink
	lb.outline_size = 0
	lb.position = Vector3(0, -0.07, 0.0025)
	root.add_child(lb)
	return root


## Olhos acendendo em verde: no trono ele vira o próprio banco de dados.
func set_eye_glow(amount: float) -> void:
	for m in _eye_mats:
		m.emission_energy_multiplier = amount * 3.2
	if _eye_halos.is_empty():
		_build_eye_halos()
	for h in _eye_halos:
		(h as MeshInstance3D).visible = amount > 0.01
		((h as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color(0.3, 1.0, 0.45, 0.95 * amount)


var _eye_halos: Array = []


## Dois halos verdes na frente dos olhos (presos ao osso da cabeça do paletó preto).
func _build_eye_halos() -> void:
	var sk: Skeleton3D = skeletons["B"]
	var att := BoneAttachment3D.new()
	att.bone_name = "head"
	sk.add_child(att)
	var rest := sk.get_bone_global_rest(sk.find_bone("head")).affine_inverse()
	var tex := GradientTexture2D.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	for sx in [-1.0, 1.0]:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.albedo_texture = tex
		mat.no_depth_test = false
		var q := QuadMesh.new()
		q.size = Vector2(0.05, 0.05)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = mat
		mi.position = rest * Vector3(0.031 * sx, 1.591, 0.152)
		mi.visible = false
		att.add_child(mi)
		_eye_halos.append(mi)


func set_glint(amount: float) -> void:
	if gold_badge != null:
		gold_badge.emission_energy_multiplier = amount


# ---------------------------------------------------------------- rosto

## Expressão: smile (negativo = boca para baixo), open, browUp, browIn, eyeClose, lookX,
## lookY, e as do humano 3D: sad (choro contido), squint (olhos apertados), press (boca
## cerrada, maxilar travado) e tear (0..1: uma lágrima escorrendo do olho direito).
func set_face(f: Dictionary, t: float) -> void:
	var ph := fmod(t * 0.27 + 0.13, 1.0)
	var blink := sin(ph / 0.035 * PI) if ph < 0.035 else 0.0
	var eye_close: float = f.get("eyeClose", 0.08)
	var close := clampf(eye_close + blink * (1.0 - eye_close), 0.0, 1.0)
	var smile: float = f.get("smile", 0.0)
	var o := clampf(f.get("open", 0.0), 0.0, 1.0)
	var brow_up: float = f.get("browUp", 0.0)
	var brow_in: float = f.get("browIn", 0.0)
	var sad: float = f.get("sad", 0.0)
	var squint: float = f.get("squint", 0.0)
	var press: float = f.get("press", 0.0)
	var frown := maxf(0.0, -smile)
	smile = maxf(0.0, smile)
	_update_tear(float(f.get("tear", 0.0)), sad)
	var lx: float = f.get("lookX", 0.0)
	var ly: float = f.get("lookY", 0.0)
	# grito: boca aberta com a testa franzida
	var scream := clampf(o * 1.6 - 0.4, 0.0, 1.0) * clampf(brow_in * 1.5, 0.0, 1.0)
	var w := {
		"eyeBlinkLeft": close, "eyeBlinkRight": close,
		"eyeSquintLeft": smile * 0.3 + scream * 0.6 + squint, "eyeSquintRight": smile * 0.3 + scream * 0.6 + squint,
		"eyeWideLeft": maxf(0.0, brow_up - 0.5) * 0.6, "eyeWideRight": maxf(0.0, brow_up - 0.5) * 0.6,
		"eyeLookUpLeft": maxf(0.0, ly), "eyeLookUpRight": maxf(0.0, ly),
		"eyeLookDownLeft": maxf(0.0, -ly), "eyeLookDownRight": maxf(0.0, -ly),
		"eyeLookOutLeft": maxf(0.0, lx), "eyeLookInRight": maxf(0.0, lx),
		"eyeLookInLeft": maxf(0.0, -lx), "eyeLookOutRight": maxf(0.0, -lx),
		"browInnerUp": clampf(brow_up * 0.7 + sad * 0.8, 0.0, 1.0),
		"browOuterUpLeft": brow_up * 0.5, "browOuterUpRight": brow_up * 0.5,
		"browDownLeft": brow_in * 0.85, "browDownRight": brow_in * 0.85,
		"jawOpen": o * 0.62 + scream * 0.12,
		"mouthSmileLeft": smile * 0.62, "mouthSmileRight": smile * 0.62,
		"mouthFrownLeft": sad * 0.55 + frown * 0.6, "mouthFrownRight": sad * 0.55 + frown * 0.6,
		"mouthShrugLower": sad * 0.35 + press * 0.3,
		"mouthPressLeft": sad * 0.25 + press * 0.7, "mouthPressRight": sad * 0.25 + press * 0.7,
		"cheekSquintLeft": smile * 0.35 + squint * 0.3, "cheekSquintRight": smile * 0.35 + squint * 0.3,
		"mouthStretchLeft": scream * 0.55, "mouthStretchRight": scream * 0.55,
		"mouthUpperUpLeft": scream * 0.5, "mouthUpperUpRight": scream * 0.5,
		"mouthLowerDownLeft": scream * 0.4, "mouthLowerDownRight": scream * 0.4,
		"noseSneerLeft": scream * 0.5, "noseSneerRight": scream * 0.5,
	}
	# só mexe no blend shape que mudou (cada mudança refaz a malha deformada na GPU)
	for ft in face_targets:
		var m: MeshInstance3D = ft[0]
		if not m.is_visible_in_tree():
			continue
		var idx: Dictionary = ft[1]
		var last: Dictionary = ft[2] if ft.size() > 2 else {}
		if ft.size() < 3:
			ft.append(last)
		for k in idx:
			var v: float = clampf(float(w.get(k, 0.0)), 0.0, 1.0)
			if absf(v - float(last.get(k, -1.0))) > 0.002:
				m.set_blend_shape_value(idx[k], v)
				last[k] = v


# ---------------------------------------------------------------- pano e pontos de apoio

# ---------------------------------------------------------------- gravata com física
## A gravata da camisa branca vira uma corrente de Verlet presa no nó (no peito): pende com
## a gravidade, balança com a caminhada, esvoaça no vento da tempestade dourada e não
## atravessa a camisa. Dissolve junto com a roupa antiga na transformação.
const TIE_KNOT := Vector3(0.0, 1.385, 0.142)
const TIE_SEGS := 7
const TIE_LEN := 0.066
var _tie_mesh: MeshInstance3D
var _tie_knot: MeshInstance3D
var _tie_mat: ShaderMaterial
var _tie_p: Array[Vector3] = []
var _tie_o: Array[Vector3] = []
var _tie_ready := false
## frente da camisa no meio do peito: altura (faixas de 2 cm desde 0,9 m) -> z máximo
var _tie_profile := {}
var _tie_knot_rest := TIE_KNOT


func _build_tie() -> void:
	# perfil da frente da camisa, lido dos vértices do próprio modelo (pose de repouso)
	for m in clothes["A"]:
		var mi := m as MeshInstance3D
		if not String(mi.name).contains("casualsuit"):
			continue
		for si in mi.mesh.get_surface_count():
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for v in verts:
				if absf(v.x) < 0.022 and v.y > 0.9 and v.y < 1.46:
					var bin := int((v.y - 0.9) / 0.02)
					_tie_profile[bin] = maxf(float(_tie_profile.get(bin, -1.0)), v.z)
	if _tie_profile.has(int((TIE_KNOT.y - 0.9) / 0.02)):
		_tie_knot_rest = Vector3(0.0, TIE_KNOT.y, float(_tie_profile[int((TIE_KNOT.y - 0.9) / 0.02)]) + 0.006)
	# a gravata rígida do GLB sai de cena
	for m in clothes["A"]:
		if String((m as MeshInstance3D).name).contains("Gravata"):
			(m as MeshInstance3D).visible = false
			clothes["A"].erase(m)
			break
	_tie_mat = ShaderMaterial.new()
	_tie_mat.shader = DISSOLVE
	_tie_mat.set_shader_parameter("has_albedo_tex", false)
	_tie_mat.set_shader_parameter("albedo_color", Color(0.58, 0.05, 0.09))
	_tie_mat.set_shader_parameter("roughness", 0.55)
	_tie_mat.set_shader_parameter("reveal", false)
	dissolve_mats["A"].append(_tie_mat)
	_tie_mesh = MeshInstance3D.new()
	_tie_mesh.name = "GravataFisica"
	_tie_mesh.material_override = _tie_mat
	_tie_mesh.extra_cull_margin = 2.0
	add_child(_tie_mesh)
	var knot := BoxMesh.new()
	knot.size = Vector3(0.034, 0.032, 0.022)
	_tie_knot = MeshInstance3D.new()
	_tie_knot.mesh = knot
	_tie_knot.material_override = _tie_mat
	add_child(_tie_knot)


func _chest_frame() -> Transform3D:
	var sk: Skeleton3D = skeletons["A"]
	var b := sk.find_bone("spine_03")
	var posed := sk.get_bone_global_pose(b)
	var rest := sk.get_bone_global_rest(b)
	return posed * rest.affine_inverse()


func _update_tie(dt: float, wind: Vector3) -> void:
	var on := (models["A"] as Node3D).visible
	_tie_mesh.visible = on
	_tie_knot.visible = on
	if not on:
		return
	var f := _chest_frame()
	var anchor := f * _tie_knot_rest
	var finv := f.affine_inverse()
	var fwd := (f.basis * Vector3(0, 0, 1)).normalized()
	var right := (f.basis * Vector3(1, 0, 0)).normalized()
	var down := -(f.basis * Vector3(0, 1, 0)).normalized()
	if not _tie_ready or dt <= 0.0:
		_tie_p.clear()
		_tie_o.clear()
		for i in range(TIE_SEGS + 1):
			var q := anchor + down * TIE_LEN * i + fwd * 0.004 * i
			_tie_p.append(q)
			_tie_o.append(q)
		_tie_ready = true
	else:
		var h := minf(dt, 1.0 / 30.0)
		var wl := wind.rotated(Vector3.UP, -rotation.y)
		var gust := 1.0 + 0.45 * sin(_tie_t * 9.0) + 0.25 * sin(_tie_t * 23.0)
		for i in range(1, _tie_p.size()):
			var vel := (_tie_p[i] - _tie_o[i]) * 0.96
			var acc := Vector3(0, -9.8, 0) + wl * 5.5 * gust + right * sin(_tie_t * 17.0 + i) * wl.length() * 2.0
			_tie_o[i] = _tie_p[i]
			_tie_p[i] += vel + acc * h * h
		for _it in range(5):
			_tie_p[0] = anchor
			for i in range(_tie_p.size() - 1):
				var d := _tie_p[i + 1] - _tie_p[i]
				var len := d.length()
				if len > 0.00001:
					var corr := d * ((len - TIE_LEN) / len)
					if i == 0:
						_tie_p[i + 1] -= corr
					else:
						_tie_p[i] += corr * 0.5
						_tie_p[i + 1] -= corr * 0.5
			# não entra na camisa: fica na frente do perfil do peito
			for i in range(1, _tie_p.size()):
				var pr := finv * _tie_p[i]
				var bin := int((pr.y - 0.9) / 0.02)
				var zmin := float(_tie_profile.get(bin, _tie_knot_rest.z - 0.01)) + 0.006
				if pr.z < zmin:
					pr.z = zmin
					_tie_p[i] = f * pr
	_tie_knot.transform = Transform3D(Basis(right, -down, fwd).orthonormalized(), anchor + fwd * 0.004)
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := _tie_p.size()
	for i in range(n - 1):
		var w0 := lerpf(0.016, 0.036, float(i) / (n - 1))
		var w1 := lerpf(0.016, 0.036, float(i + 1) / (n - 1))
		var a0 := _tie_p[i] - right * w0
		var b0 := _tie_p[i] + right * w0
		var a1 := _tie_p[i + 1] - right * w1
		var b1 := _tie_p[i + 1] + right * w1
		for v in [a0, b0, a1, b0, b1, a1]:
			im.surface_set_normal(fwd)
			im.surface_add_vertex(v)
	# ponta da gravata
	var last := _tie_p[n - 1]
	var dir := (last - _tie_p[n - 2]).normalized()
	for v in [last - right * 0.036, last + right * 0.036, last + dir * 0.04]:
		im.surface_set_normal(fwd)
		im.surface_add_vertex(v)
	im.surface_end()
	_tie_mesh.mesh = im


var _tie_t := 0.0
var _tie_last_t := -1.0


## O crachá balança com o vento e a caminhada; a gravata da camisa branca tem física.
func update_cloth(t: float, wind: Vector3, walk_phase: float, walk_amt: float) -> void:
	var tie_dt := clampf(t - _tie_last_t, 0.0, 0.1) if _tie_last_t >= 0.0 else 0.0
	if t < _tie_last_t or absf(t - _tie_last_t) > 0.2:
		_tie_ready = false
	_tie_last_t = t
	_tie_t = t
	_update_tie(tie_dt, wind)
	var yaw := rotation.y
	var wl := wind.rotated(Vector3.UP, -yaw)
	var wmag := Vector2(wl.x, wl.z).length()
	var sk := _active_skeleton()
	var chest := sk.find_bone("spine_03")
	var g := sk.get_bone_global_pose(chest)
	# rotação do peito em relação ao repouso, no espaço do personagem
	var q := g.basis.orthonormalized() * _rest_global[chest].inverse()
	var off := Vector3(-0.088, 0.17, 0.15) if progress < 0.55 else Vector3(-0.1, 0.2, 0.16)
	badge_pivot.transform = Transform3D(q, g.origin + q * off)
	badge_pivot.rotate_object_local(Vector3.RIGHT, -0.08 - absf(wl.z) * 0.3 + sin(t * 12.0) * 0.15 * wmag)
	badge_pivot.rotate_object_local(Vector3.FORWARD, sin(walk_phase) * 0.15 * walk_amt + sin(t * 9.0) * 0.22 * wmag + wl.x * 0.35)


func _active_skeleton() -> Skeleton3D:
	return skeletons["B"] if progress >= 0.999 else skeletons["A"]


func _bone_world(bone: String, offset := Vector3.ZERO) -> Vector3:
	var sk := _active_skeleton()
	var g := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone))
	return g * offset


func hand_world(side: String) -> Vector3:
	return _bone_world("middle_01_" + side.to_lower(), Vector3(0, 0.03, 0))


func foot_world(side: String) -> Vector3:
	return _bone_world("foot_" + side.to_lower(), Vector3(0, -0.06, 0.05))


func chest_world() -> Vector3:
	return _bone_world("spine_03", Vector3(0, 0.12, 0))
