class_name EfetivadoStage
extends Node3D
## Palco da cena final: ambiente, câmera, um conjunto fixo de luzes que cada
## plano reconfigura (como o LightRig do HTML), o personagem, os efeitos e os
## seis cenários (a antessala, que também é o fundo vivo do 2D, e os cinco do Núcleo). Só o
## cenário do plano atual fica visível.

const CharacterScript := preload("res://scripts/efetivado/efetivado_human.gd")
const SKY_SHADER := preload("res://assets/shaders/efetivado_sky.gdshader")
const FxScript := preload("res://scripts/efetivado/efetivado_fx.gd")
const FOOTFALL_STONE := preload("res://addons/terralux_fx/presets/3d/footfall_stone.tscn")
const SET_SCRIPTS := {
	"antessala": [preload("res://scripts/efetivado/efetivado_set_antessala.gd"), 0.0],
	"gold": [preload("res://scripts/efetivado/efetivado_set_gold.gd"), 100.0],
	"cable": [preload("res://scripts/efetivado/efetivado_set_cable.gd"), 200.0],
	"end": [preload("res://scripts/efetivado/efetivado_set_end.gd"), 300.0],
	"tree": [preload("res://scripts/efetivado/efetivado_set_tree.gd"), 400.0],
}
## Conversão das intensidades do Three (candelas com decaimento) para o Godot.
const SPOT_K := 0.11
const POINT_K := 0.35

var env: Environment
var camera: Camera3D
var key: SpotLight3D
var fill: SpotLight3D
var rim: SpotLight3D
var rim2: SpotLight3D
var pts: Array[OmniLight3D] = []
var character: EfetivadoHuman
var fx: EfetivadoFx
var footfall: TerraluxFootfall3D
var sets := {}
var active: EfetivadoSet
var active_name := ""
var sky: MeshInstance3D
var sky_mat: ShaderMaterial


func _ready() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_sky_affect = 1.0
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# halos largos e macios, como a lente do vídeo
	env.set_glow_level(1, 0.0)
	env.set_glow_level(2, 0.4)
	env.set_glow_level(3, 1.0)
	env.set_glow_level(4, 0.6)
	env.set_glow_level(5, 1.0)
	env.set_glow_level(6, 0.8)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	camera = Camera3D.new()
	camera.near = 0.03
	camera.far = 320.0
	camera.current = true
	camera.attributes = CameraAttributesPractical.new()
	add_child(camera)
	# cúpula do céu em volta da câmera (degradê, nebulosa e brilho)
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	var dome := SphereMesh.new()
	dome.radius = 1.0
	dome.height = 2.0
	dome.radial_segments = 48
	dome.rings = 24
	sky = MeshInstance3D.new()
	sky.mesh = dome
	sky.material_override = sky_mat
	sky.scale = Vector3.ONE * 280.0
	sky.extra_cull_margin = 1000.0
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)
	key = _spot(true)
	fill = _spot(false)
	rim = _spot(false)
	rim2 = _spot(false)
	for i in range(4):
		var p := OmniLight3D.new()
		p.omni_range = 8.0
		p.light_energy = 0.0
		add_child(p)
		pts.append(p)
	character = CharacterScript.new()
	add_child(character)
	fx = FxScript.new()
	add_child(fx)
	footfall = FOOTFALL_STONE.instantiate() as TerraluxFootfall3D
	footfall.name = "EfetivadoFootfall"
	footfall.surface = &"stone"
	footfall.autoplay = false
	footfall.preview_in_editor = false
	footfall.use_ground_y = true
	footfall.ground_y = 0.0
	footfall.opacity = 0.58
	footfall.step_radius = 0.28
	footfall.step_rise = 0.18
	footfall.land_radius = 0.58
	footfall.land_rise = 0.28
	footfall.skid_length = 0.72
	footfall.grit_count = 4
	footfall.grit_size = 0.026
	var surf := TerraluxSurfaces.new()
	surf.overrides = {
		&"stone": {
			"dust": Color(0.56, 0.54, 0.50),
			"grit": Color(0.30, 0.28, 0.26),
			"density": 0.90,
			"rise": 0.92,
			"grit_scale": 0.95,
		},
		&"sand": {
			"dust": Color(0.76, 0.58, 0.34),
			"grit": Color(0.46, 0.30, 0.14),
			"density": 1.15,
			"rise": 1.08,
			"grit_scale": 1.0,
		},
	}
	footfall.surfaces = surf
	add_child(footfall)
	ensure_set("antessala")
	enter("antessala")


func ensure_set(set_name: String) -> EfetivadoSet:
	if sets.has(set_name):
		return sets[set_name]
	if not SET_SCRIPTS.has(set_name):
		return null
	var s: EfetivadoSet = SET_SCRIPTS[set_name][0].new()
	s.name = "Set_" + set_name
	add_child(s)
	s.setup(SET_SCRIPTS[set_name][1])
	s.visible = (set_name == active_name)
	sets[set_name] = s
	return s


func _spot(shadow: bool) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.spot_range = 45.0
	l.shadow_enabled = shadow
	l.light_energy = 0.0
	add_child(l)
	return l


## Foca na distância do assunto e desfoca o que está atrás (como a lente do vídeo).
func focus(distance: float, on: bool) -> void:
	var a := camera.attributes as CameraAttributesPractical
	a.dof_blur_far_enabled = on
	a.dof_blur_far_distance = distance * 1.35 + 0.6
	a.dof_blur_far_transition = 2.0 + distance * 0.6
	a.dof_blur_amount = 0.05


func enter(set_name: String) -> void:
	if set_name == active_name:
		return
	ensure_set(set_name)
	for k in sets:
		(sets[k] as Node3D).visible = k == set_name
	active = sets[set_name]
	active_name = set_name
	if footfall != null:
		footfall.clear()
		footfall.surface = &"sand" if set_name == "gold" else &"stone"


## Visual do plano: fundo, névoa [cor, densidade exp2 do HTML], exposição e
## brilho [força, raio, limiar].
func look(bg: Color, fog_color: Color, fog_density: float, exposure := 1.0, bloom := Vector3(0.5, 0.5, 0.8)) -> void:
	env.background_color = bg
	sky_mat.set_shader_parameter("horizon_color", fog_color if fog_density > 0.0001 else bg)
	sky_mat.set_shader_parameter("top_color", bg.darkened(0.3))
	sky_mat.set_shader_parameter("bottom_color", bg.darkened(0.55))
	env.fog_enabled = fog_density > 0.0001
	env.fog_light_color = fog_color
	env.fog_density = fog_density * 1.2
	env.tonemap_exposure = exposure
	env.glow_intensity = bloom.x * 1.5
	env.glow_bloom = bloom.y * 0.12
	env.glow_hdr_threshold = bloom.z


## Nuvens de nebulosa e brilho do céu (desliga com amount = 0).
func sky_clouds(a: Color, b: Color, amount: float, glow_dir := Vector3(0, 0.2, 1), glow_color := Color.BLACK, glow_amount := 0.0) -> void:
	sky_mat.set_shader_parameter("cloud_a", a)
	sky_mat.set_shader_parameter("cloud_b", b)
	sky_mat.set_shader_parameter("cloud_amount", amount)
	sky_mat.set_shader_parameter("glow_dir", glow_dir)
	sky_mat.set_shader_parameter("glow_color", glow_color)
	sky_mat.set_shader_parameter("glow_amount", glow_amount)


func follow_camera(t: float) -> void:
	sky.global_position = camera.global_position
	sky_mat.set_shader_parameter("time", t)


## cfg = {"hemi": [céu, chão, intensidade], "key"/"fill"/"rim"/"rim2": [pos, alvo, cor, intensidade, ângulo],
##        "pts": [[pos, cor, intensidade], ...]}. Posições em mundo.
func lights(cfg: Dictionary) -> void:
	var h: Array = cfg.get("hemi", [Color.WHITE, Color.BLACK, 0.0])
	env.ambient_light_color = (h[0] as Color).lerp(h[1], 0.35)
	env.ambient_light_energy = float(h[2]) * 0.9
	for k in ["key", "fill", "rim", "rim2"]:
		var l: SpotLight3D = get(k)
		if not cfg.has(k):
			l.light_energy = 0.0
			l.visible = false
			continue
		var c: Array = cfg[k]
		aim(l, c[0], c[1], c[2], float(c[3]) * SPOT_K)
		l.spot_angle = rad_to_deg(c[4] if c.size() > 4 else 0.6)
		if k == "key" and l.visible:
			Terralux.sun_direction = -l.global_transform.basis.z
	var list: Array = cfg.get("pts", [])
	for i in range(pts.size()):
		var p := pts[i]
		if i >= list.size():
			p.light_energy = 0.0
			p.visible = false
			continue
		var c: Array = list[i]
		p.position = c[0]
		p.light_color = c[1]
		p.light_energy = float(c[2]) * POINT_K
		p.visible = p.light_energy > 0.0


## Aponta uma luz de pos para target.
static func aim(light: Light3D, pos: Vector3, target: Vector3, color: Color, energy: float) -> void:
	light.position = pos
	var d := target - pos
	if d.length() > 0.001:
		var up := Vector3.UP if absf(d.normalized().y) < 0.99 else Vector3.FORWARD
		light.look_at_from_position(pos, target, up)
	light.light_color = color
	light.light_energy = energy
	light.visible = energy > 0.0
