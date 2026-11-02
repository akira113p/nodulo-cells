class_name IntroMocap
extends RefCounted
## O movimento da abertura tirado do vídeo de referência (tools/intro/mocap): por quadro de 30 fps,
## a posição do pelvis no quarto e a rotação local de cada osso do esqueleto game_engine do MPFB.
## Entre dois quadros a rotação é interpolada (slerp) e a posição em curva (Catmull-Rom), então
## a cena pode ser amostrada em qualquer instante (seek) sem degrau.

## câmera do plano aberto do vídeo (tools/intro/mocap/retarget.py): lente longa com o eixo óptico
## abaixo do meio do quadro (v=705 de 1024); serve para qualquer proporção mantendo a altura
const REF_F := 2247.0
const REF_SIZE := Vector2(576.0, 1024.0)
const REF_PP := Vector2(288.0, 705.0)
const REF_CAM := Vector3(-0.018, 0.69, 5.68)

var fps := 30.0
## tempo do vídeo (s) do primeiro quadro guardado
var t0 := 0.0
var bones: PackedStringArray = []
var frames: Array = []          # [{pelvis: Vector3, rot: Array[Quaternion]}]
var contacts := {}
var _idx := {}                  # Skeleton3D -> PackedInt32Array (índice de cada osso)


func load_file(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("IntroMocap: não abriu %s" % path)
		return false
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	fps = float(d.get("fps", 30.0))
	t0 = (float(d.get("first_video_frame", 1)) - 1.0) / fps
	bones = PackedStringArray(d["bones"])
	contacts = d.get("contacts", {})
	frames.clear()
	for fr in d["frames"]:
		var p: Array = fr["pelvis"]
		var rots: Array[Quaternion] = []
		var rd: Dictionary = fr["rot"]
		for b in bones:
			var q: Array = rd[b]
			rots.append(Quaternion(q[0], q[1], q[2], q[3]).normalized())
		frames.append({"pelvis": Vector3(p[0], p[1], p[2]), "rot": rots})
	return not frames.is_empty()


func duration() -> float:
	return t0 + float(frames.size() - 1) / fps


func _bone_index(sk: Skeleton3D) -> PackedInt32Array:
	if not _idx.has(sk):
		var arr := PackedInt32Array()
		for b in bones:
			arr.append(sk.find_bone(b))
		_idx[sk] = arr
	return _idx[sk]


## Pose do quadro no instante t (s do vídeo); devolve {pelvis, rot} já interpolados.
func sample(t: float) -> Dictionary:
	var x := clampf((t - t0) * fps, 0.0, float(frames.size() - 1))
	var i := int(floor(x))
	var k := x - i
	var a: Dictionary = frames[i]
	var b: Dictionary = frames[mini(i + 1, frames.size() - 1)]
	var pa: Vector3 = frames[maxi(i - 1, 0)]["pelvis"]
	var pd: Vector3 = frames[mini(i + 2, frames.size() - 1)]["pelvis"]
	var pos := _catmull(pa, a["pelvis"], b["pelvis"], pd, k)
	var rots: Array[Quaternion] = []
	var ra: Array = a["rot"]
	var rb: Array = b["rot"]
	for j in ra.size():
		rots.append((ra[j] as Quaternion).slerp(rb[j], k))
	return {"pelvis": pos, "rot": rots}


## Estilo do jogo: ritmo e trajeto vêm do vídeo, mas o tronco nunca torce (só dobra para a frente,
## para os lados ou para trás), cada vértebra e a cabeça têm um limite de dobra, e as clavículas
## acompanham só parte do movimento. [escala da torção, escala da dobra, dobra máxima em graus]
const STYLE := {}


func _stylize(sk: Skeleton3D, bone: int, q: Quaternion) -> Quaternion:
	var k: Array = STYLE.get(sk.get_bone_name(bone), [])
	if k.is_empty():
		return q
	var rest := sk.get_bone_rest(bone).basis.get_rotation_quaternion()
	var d := rest.inverse() * q
	if d.w < 0.0:
		d = -d
	var twist := Quaternion(0.0, d.y, 0.0, d.w)
	twist = twist.normalized() if twist.length() > 1e-6 else Quaternion.IDENTITY
	var swing := (d * twist.inverse()).normalized()
	var ang := swing.get_angle() * float(k[1])
	ang = minf(ang, deg_to_rad(float(k[2])))
	var av := Vector3(swing.x, swing.y, swing.z)
	var out := Quaternion(av.normalized(), ang) if av.length() > 1e-6 else Quaternion.IDENTITY
	return rest * out * Quaternion.IDENTITY.slerp(twist, float(k[0]))


func apply(sk: Skeleton3D, pose: Dictionary) -> void:
	var idx := _bone_index(sk)
	var rots: Array = pose["rot"]
	for j in idx.size():
		if idx[j] >= 0:
			sk.set_bone_pose_rotation(idx[j], _stylize(sk, idx[j], rots[j]))
	var pel := sk.find_bone("pelvis")
	if pel >= 0:
		# o pai do pelvis (Root) vem do Blender girado -90° em X: a posição no quarto passa para
		# o espaço dele antes de virar a posição local do quadril
		var par := sk.get_bone_parent(pel)
		var inv := sk.get_bone_global_rest(par).affine_inverse() if par >= 0 else Transform3D.IDENTITY
		sk.set_bone_pose_position(pel, inv * (pose["pelvis"] as Vector3))


static func setup_reference_camera(cam: Camera3D, near := 0.05) -> void:
	cam.projection = Camera3D.PROJECTION_FRUSTUM
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.near = near
	cam.far = 60.0
	cam.size = near * REF_SIZE.y / REF_F
	cam.frustum_offset = Vector2(near * (REF_SIZE.x * 0.5 - REF_PP.x) / REF_F, near * (REF_PP.y - REF_SIZE.y * 0.5) / REF_F)
	cam.position = REF_CAM
	cam.rotation = Vector3.ZERO


func _catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, k: float) -> Vector3:
	var k2 := k * k
	var k3 := k2 * k
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * k + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * k2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * k3)
