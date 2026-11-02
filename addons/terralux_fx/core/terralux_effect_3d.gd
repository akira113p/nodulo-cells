@tool
@icon("res://addons/terralux_fx/icons/effect.svg")
class_name TerraluxEffect3D
extends Node3D
## Base class for the TERRALUX 3D effects. It owns the clock, the fade, the one-shot rule,
## the colours, the ground plane, the hit ring and the optional light.
## Geometry lives in internal child nodes, so it is never saved into a scene and never
## shows up in the scene tree.
##
## Three rules this class exists to keep:
## 1. **Every node gets its own material.** make_layer() builds a fresh ShaderMaterial per
##    layer per node, so four copies of one preset animate independently. Nothing here
##    ever writes a shared resource.
## 2. **An exported value never reverts at runtime.** Inherited exports are initialised
##    through _default(), which reads _class_defaults(). A property with no constant
##    default is always stored in the scene file, so a saved value survives a reload
##    outside the editor.
## 3. **The floor is a plane, not a raycast.** Everything this pack draws is stuck to one
##    plane: `ground_point()` and `ground_normal()`. Nothing here touches the physics
##    server, so an effect works in a scene with no collision at all, and a game on a
##    hillside hands over `surface_normal` instead of hoping a ray finds something.
##
## Lite version: the colours are the pack's dry-soil set and nothing else, and the ring of
## marks left on the floor is not here. The full pack adds a TerraluxPalette resource per
## node (six ship with it), the footprints, tracks and cracks that stay on the floor, and
## the layer helpers its other effects need.

## Emitted when a one-shot has finished, or when stop() has fully faded a looping effect.
signal finished

enum QualitySetting { DEFAULT, LOW, MEDIUM, HIGH }

## The dry-soil colours Lite draws with (the full pack's default palette). The shaders mix
## them half and half with the ground row's own colours, so stone dust still comes out grey.
const COL_GROUND: Color = Color(0.34, 0.25, 0.17)
const COL_SHADOW: Color = Color(0.08, 0.06, 0.04)
const COL_LIP: Color = Color(0.58, 0.48, 0.35)
const COL_DUST: Color = Color(0.58, 0.49, 0.36, 0.52)
const COL_DEBRIS: Color = Color(0.40, 0.32, 0.23)
const COL_MARK: Color = Color(0.14, 0.10, 0.07, 0.75)
const COL_LIGHT: Color = Color(0.86, 0.74, 0.55)
const EMISSION: float = 0.0
## Live hits Lite keeps at once. The full pack goes to TerraluxMarks.HIT_CAP (16).
const LITE_HITS: int = 4

## Strength of the effect, 0 = off, 1 = full.
@export_range(0.0, 1.0, 0.01) var amount: float = _default(&"amount", 1.0)
## Playback speed.
@export_range(0.0, 4.0, 0.01) var time_scale: float = _default(&"time_scale", 1.0)
## Start when the node enters the tree at runtime. When off, call play() or trigger().
@export var autoplay: bool = _default(&"autoplay", true)
## Seconds play() and stop() take to fade a looping effect in and out.
@export_range(0.0, 30.0, 0.01, "or_greater") var fade_time: float = _default(&"fade_time", 0.4)
## Animate inside the editor viewport. One-shots repeat every preview_interval seconds.
@export var preview_in_editor: bool = true
## Seconds between repeats of a one-shot in the editor preview.
@export_range(0.5, 20.0, 0.1) var preview_interval: float = _default(&"preview_interval", 2.4)
## Random seed. 0 picks a different one for every instance, so two slams in one scene
## never crack the floor the same way.
@export var random_seed: int = 0
## Element counts. DEFAULT follows Terralux.quality.
@export var quality: QualitySetting = QualitySetting.DEFAULT:
	set(value):
		quality = value
		_rebuild_queued = true
## How many hits can be alive at once. Hit `max_concurrent` + 1 overwrites the oldest
## slot, which is why a character sprinting neither allocates nor stutters. Lite keeps
## LITE_HITS (4); the full pack goes to 16.
@export_range(1, 4, 1) var max_concurrent: int = _default(&"max_concurrent", 8):
	set(value):
		max_concurrent = clampi(value, 1, LITE_HITS)
		if _hits != null:
			_hits.set_capacity(max_concurrent)

@export_group("Ground")
## Which ground this effect is standing on: dirt, grass or stone in Lite. See
## TerraluxSurfaces.
@export var surface: StringName = _default(&"surface", &"dirt"):
	set(value):
		surface = value
		_surfaces_dirty = true
## The ground table. Leave empty for the shared default (Terralux.surfaces).
@export var surfaces: TerraluxSurfaces = _default(&"surfaces", null):
	set(value):
		surfaces = value
		_surfaces_dirty = true
## Use `ground_y` instead of the node's own height for the floor plane. Off means the
## floor is the horizontal plane through the node's origin, which is what a node dropped
## on a flat level wants.
@export var use_ground_y: bool = _default(&"use_ground_y", false)
## World height of the floor, when `use_ground_y` is on.
@export var ground_y: float = _default(&"ground_y", 0.0)
## Up direction of the floor. Hand over the hill's normal on a slope; the whole effect
## tilts with it, including the marks it leaves. No raycast is done - see the class note.
@export var surface_normal: Vector3 = _default(&"surface_normal", Vector3.UP):
	set(value):
		surface_normal = value if value.length_squared() > 0.000001 else Vector3.UP

@export_group("Air")
## Add Terralux.wind. Dust and powder drift with it; cracks, shards and grit do not.
@export var use_global_wind: bool = true
## Extra air movement for this node, metres per second.
@export var wind: Vector3 = _default(&"wind", Vector3.ZERO)

@export_group("Light")
## Adds an OmniLight3D that flashes with the effect. **Off by default: soil does not
## glow.** A handful of presets (ember, lava) turn it on.
@export var light_enabled: bool = _default(&"light_enabled", false):
	set(value):
		light_enabled = value
		_rebuild_queued = true
## Light brightness at full strength.
@export_range(0.0, 64.0, 0.01, "or_greater") var light_energy: float = _default(&"light_energy", 2.0)
## Light reach in metres before node scale.
@export_range(0.0, 100.0, 0.01, "or_greater") var light_range: float = _default(&"light_range", 5.0)
## Cast shadows from the light. Costly; off by default.
@export var light_shadows: bool = false

## Set by Terralux.play(): free the node when a one-shot finishes.
var free_when_done: bool = false
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var seed_value: int = 1

var _time: float = 0.0
var _level: float = 0.0
var _running: bool = false
var _finished_emitted: bool = true
var _burst_age: float = -1.0
var _preview_clock: float = 0.0
var _layers: Array[GeometryInstance3D] = []
var _layer_materials: Array[ShaderMaterial] = []
var _light: OmniLight3D
var _pixel_angle: float = 0.002
var _last_pos: Vector3 = Vector3.ZERO
var _velocity: Vector3 = Vector3.ZERO
var _rebuild_queued: bool = false
var _colors_dirty: bool = true
var _surfaces_dirty: bool = true
var _built: bool = false
var _hits: TerraluxMarks
var _hits_rev: int = -1


func _ready() -> void:
	if random_seed != 0:
		rng.seed = random_seed
	else:
		rng.randomize()
	seed_value = rng.randi_range(1, 1 << 30)
	_last_pos = global_position
	_rebuild()
	if Engine.is_editor_hint():
		if preview_in_editor:
			_start_preview()
	elif autoplay:
		if is_one_shot():
			trigger()
		else:
			_running = true
			_level = 1.0
			_finished_emitted = false
	_process(0.0)


func _process(delta: float) -> void:
	if _rebuild_queued:
		_rebuild()
	if Engine.is_editor_hint():
		_colors_dirty = true
		_surfaces_dirty = true
	if Engine.is_editor_hint() and not preview_in_editor:
		_set_visible(false)
		if _light != null:
			_light.visible = false
		return
	var dt: float = delta * time_scale
	# The clock wraps after an hour to keep float precision. Every live slot is moved with
	# it, or the puffs already in the air would look like they are in the future and
	# blink out for the length of their own lifetime.
	_time += dt
	if _time >= 3600.0:
		_time -= 3600.0
		if _hits != null:
			_hits.shift_time(-3600.0)
	if delta > 0.0:
		var pos: Vector3 = global_position
		_velocity = _velocity.lerp((pos - _last_pos) / delta, clampf(delta * 8.0, 0.0, 1.0))
		_last_pos = pos
	if is_one_shot():
		_process_one_shot(delta, dt)
	else:
		var target: float = 1.0 if _running else 0.0
		_level = move_toward(_level, target, delta / maxf(fade_time, 0.001)) if fade_time > 0.0 else target
		if not _running and _level <= 0.0 and not _finished_emitted:
			_finished_emitted = true
			finished.emit()
			if free_when_done and not Engine.is_editor_hint():
				queue_free()
	_set_visible(_is_active())
	_update_pixel_angle()
	_tick(dt)
	_push_common()


func _process_one_shot(delta: float, dt: float) -> void:
	if _burst_age >= 0.0:
		_burst_age += dt
		_level = 1.0
		if _burst_age > get_duration():
			_burst_age = -1.0
			_level = 0.0
			if not _finished_emitted:
				_finished_emitted = true
				finished.emit()
				if free_when_done and not Engine.is_editor_hint():
					queue_free()
	if Engine.is_editor_hint() and preview_in_editor:
		_preview_clock += delta
		if _preview_clock >= maxf(preview_interval, get_duration() * 0.5):
			_preview_clock = 0.0
			trigger()


## Starts a looping effect (fades in over fade_time).
func play() -> void:
	if is_one_shot():
		trigger()
		return
	_running = true
	_finished_emitted = false


## Stops a looping effect (fades out over fade_time, then emits finished).
func stop() -> void:
	_running = false


func is_playing() -> bool:
	return _burst_age >= 0.0 if is_one_shot() else _running


## Restarts a one-shot from the beginning. On a looping effect it is the same as play(),
## so Terralux.play() starts either kind with one call.
func trigger() -> void:
	_burst_age = 0.0
	_level = 1.0
	_finished_emitted = false
	_preview_clock = 0.0
	if not is_one_shot():
		_running = true
	_on_trigger()


## Puts everything back to the state the node had when it entered the tree: no live hits,
## the clock at zero, the light off. Subclasses extend _on_reset(). This is the one a
## demo's R key calls.
func reset() -> void:
	_burst_age = -1.0
	_level = 0.0
	_running = false
	_finished_emitted = true
	_time = 0.0
	_velocity = Vector3.ZERO
	if _hits != null:
		_hits.clear()
	if _light != null:
		_light.visible = false
	_on_reset()
	_set_visible(false)


## Changes amount smoothly over `seconds`.
func set_amount_smooth(value: float, seconds: float) -> void:
	var tw: Tween = create_tween()
	tw.tween_property(self, "amount", clampf(value, 0.0, 1.0), maxf(seconds, 0.0))


## amount multiplied by the play/stop fade.
func effective_amount() -> float:
	return clampf(amount, 0.0, 1.0) * _level


## The average of the node's three global scale axes, so the root scale scales everything.
func world_scale() -> float:
	var b: Basis = global_basis if is_inside_tree() else basis
	var s: Vector3 = b.get_scale()
	return (s.x + s.y + s.z) / 3.0


## Air movement acting on this effect, in world units per second.
func get_wind() -> Vector3:
	var w: Vector3 = wind
	if use_global_wind:
		w += Terralux.wind
	return w * world_scale()


## How fast the node itself is moving, in world units per second (smoothed). Dust uses it
## to trail a running character, and a skid with no direction of its own follows it.
func get_velocity() -> Vector3:
	return _velocity


## Seconds since the last trigger(), or -1 when a one-shot is idle.
func get_age() -> float:
	return _burst_age


## Effect time in seconds. The same clock a slot's start time is stamped with.
func get_time() -> float:
	return _time


# ---------------------------------------------------------------- the floor

## Up direction of the floor, normalised and in world space.
func ground_normal() -> Vector3:
	var n: Vector3 = surface_normal.normalized()
	return n if n.length_squared() > 0.5 else Vector3.UP


## The point on the floor under the node. With `use_ground_y` off this is the node's own
## origin; with it on, the node's x and z at `ground_y`.
func ground_point() -> Vector3:
	var p: Vector3 = global_position if is_inside_tree() else position
	if use_ground_y:
		p.y = ground_y
	return p


## An orthonormal frame on the floor: Y is the ground normal, X and Z lie in the floor.
func ground_basis() -> Basis:
	var up: Vector3 = ground_normal()
	var ref: Vector3 = Vector3.FORWARD if absf(up.y) > 0.99 else Vector3.UP
	var right: Vector3 = ref.cross(up).normalized()
	if right.length_squared() < 0.5:
		right = Vector3.RIGHT
	return Basis(right, up, up.cross(right))


## The floor frame **the shaders** build out of a normal (`tx_basis` in
## terralux_place.gdshaderinc). It is not the same frame as `ground_basis()`: the include
## cannot read Vector3.FORWARD, so it starts from Vector3.RIGHT and the two frames come
## out turned 90 degrees against each other. A direction handed to a shader as a yaw has
## to be measured in this one, which is why this lives here and not in each node that
## takes a direction.
static func shader_basis(normal: Vector3) -> Basis:
	var up: Vector3 = normal.normalized()
	if up.length_squared() < 0.5:
		up = Vector3.UP
	var ref: Vector3 = Vector3.RIGHT if absf(up.y) > 0.99 else Vector3.UP
	var right: Vector3 = ref.cross(up).normalized()
	if right.length_squared() < 0.5:
		right = Vector3.RIGHT
	return Basis(right, up, up.cross(right))


## The yaw to put in a hit slot so that the shader lays its elements along `dir`: a
## fissure's rip, a skid's trail, a rubble burst's fan. Returns 0 for a direction that is
## straight up the floor's own normal (there is no way along the floor to point at).
static func yaw_for(dir: Vector3, normal: Vector3 = Vector3.UP) -> float:
	var b: Basis = shader_basis(normal)
	var flat: Vector3 = dir - b.y * b.y.dot(dir)
	if flat.length_squared() < 0.000001:
		return 0.0
	return atan2(b.z.dot(flat), b.x.dot(flat))


## `point` dropped onto the floor plane along the ground normal.
func project_to_ground(point: Vector3) -> Vector3:
	var up: Vector3 = ground_normal()
	return point - up * up.dot(point - ground_point())


## Height of `point` above the floor plane, negative below it.
func height_above_ground(point: Vector3) -> float:
	return ground_normal().dot(point - ground_point())


# ---------------------------------------------------------------- tables and rings

## The ground table this node uses: its own if it has one, otherwise the shared default.
func get_surfaces() -> TerraluxSurfaces:
	return surfaces if surfaces != null else Terralux.get_surfaces()


## The row this node's `surface` gets in the shader arrays.
func surface_index() -> int:
	return get_surfaces().index_for(surface)


## One field of this node's ground row, as a float.
func surface_value(key: String, fallback: float) -> float:
	return TerraluxSurfaces.num(get_surfaces().row(surface), key, fallback)


## The ring of hits that are happening now, created on first use.
func hits() -> TerraluxMarks:
	if _hits == null:
		_hits = TerraluxMarks.new(max_concurrent, TerraluxMarks.HIT_CAP)
	return _hits


## Writes one hit into the live ring and returns the slot. The ground is the node's own
## `surface` unless one is named. `yaw` is a fresh random turn per hit, which is what
## keeps eight footsteps from stamping the same print; pass `false` for `yaw_random` to
## pin it to 0 (a wheel track has to point where the wheel went).
func push_hit(position: Vector3, strength: float = 1.0, size: float = 1.0, p_surface: StringName = &"", kind: float = 0.0, yaw_random: bool = true) -> int:
	var id: StringName = p_surface if p_surface != &"" else surface
	var sid: float = float(get_surfaces().index_for(id))
	var yaw: float = rng.randf_range(0.0, TAU) if yaw_random else 0.0
	return hits().push(position, ground_normal(), _time, strength, yaw, size, sid, kind)


func quality_factor() -> float:
	match quality:
		QualitySetting.LOW:
			return Terralux.quality_factor(Terralux.Quality.LOW)
		QualitySetting.MEDIUM:
			return Terralux.quality_factor(Terralux.Quality.MEDIUM)
		QualitySetting.HIGH:
			return Terralux.quality_factor(Terralux.Quality.HIGH)
	return Terralux.quality_factor(Terralux.quality)


## Element count for a layer, scaled by quality.
func count_for(base: int) -> int:
	return maxi(1, roundi(float(base) * quality_factor()))


## Rebuilds every layer (call after changing counts or shapes from code).
func rebuild() -> void:
	_rebuild_queued = true


func is_built() -> bool:
	return _built


func get_light() -> OmniLight3D:
	return _light


func get_camera() -> Camera3D:
	if not is_inside_tree():
		return null
	if Engine.is_editor_hint():
		if Engine.has_singleton(&"EditorInterface"):
			var ei: Object = Engine.get_singleton(&"EditorInterface")
			var obj: Object = ei.call(&"get_editor_viewport_3d", 0)
			var vp: SubViewport = obj as SubViewport
			if vp != null:
				return vp.get_camera_3d()
		return null
	return get_viewport().get_camera_3d()


# ---------------------------------------------------------------- virtuals

## True for effects that play once (a slam, an impact, a footstep).
func is_one_shot() -> bool:
	return false


## Length of a one-shot in seconds (scaled time). The default is the ground's own
## `duration`, so a slam in sand lasts longer than one on stone without a line of code.
func get_duration() -> float:
	return surface_value("duration", 2.0)


## Half size of the area the effect can draw in, before node scale (for culling).
func _extent() -> Vector3:
	return Vector3(4.0, 2.0, 4.0)


## Per-class defaults for inherited exports. Subclasses extend this dictionary instead of
## assigning values in _init(). Properties initialised through _default() have no constant
## default, so Godot always stores them in the scene and a saved value never reverts.
func _class_defaults() -> Dictionary:
	return {}


func _default(property: StringName, fallback: Variant) -> Variant:
	return _class_defaults().get(property, fallback)


func _property_can_revert(property: StringName) -> bool:
	return _class_defaults().has(property)


func _property_get_revert(property: StringName) -> Variant:
	return _class_defaults().get(property)


## Create the layers.
func _build() -> void:
	pass


## Advance by a scaled delta and update shader parameters.
func _tick(_delta: float) -> void:
	pass


func _on_trigger() -> void:
	pass


## Extra clean-up for reset().
func _on_reset() -> void:
	pass


# ---------------------------------------------------------------- layers

## Creates an internal, top-level layer driven by `shader`. The material is new for every
## call, so no two nodes and no two layers share one.
##
## `on_ground` marks a layer that lies flat on the floor. Nothing in Lite does; the full
## pack's cracks and footprints do, and they get `render_priority` below everything that
## stands up.
func make_layer(shader: Shader, mesh: Mesh, priority: int = 0, on_ground: bool = false) -> ShaderMaterial:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.top_level = true
	# Off by default: dust casting shadows looks wrong and costs a shadow pass. The full
	# pack's rock shards are the layers that turn it on.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = priority - 4 if on_ground else priority
	mat.set_shader_parameter("tx_seed", seed_value + _layers.size() * 7919)
	mi.material_override = mat
	add_child(mi, false, Node.INTERNAL_MODE_BACK)
	mi.global_transform = Transform3D.IDENTITY
	_layers.append(mi)
	_layer_materials.append(mat)
	return mat


func layer_count() -> int:
	return _layers.size()


func get_layer_material(i: int) -> ShaderMaterial:
	return _layer_materials[i] if i >= 0 and i < _layer_materials.size() else null


## The MeshInstance3D a layer draws into.
func get_layer_node(mat: ShaderMaterial) -> MeshInstance3D:
	var i: int = _layer_materials.find(mat)
	return _layers[i] as MeshInstance3D if i >= 0 else null


func set_layer_enabled(mat: ShaderMaterial, on: bool) -> void:
	var i: int = _layer_materials.find(mat)
	if i >= 0:
		_layers[i].set_meta(&"terralux_off", not on)
		if not on:
			_layers[i].visible = false


## Sets one shader parameter on every layer.
func set_all(param: StringName, value: Variant) -> void:
	for m in _layer_materials:
		m.set_shader_parameter(param, value)


## Light intensity 0..1 for this frame; the light is hidden at 0.
func set_light_level(level: float, color: Color = Color(0, 0, 0, 0)) -> void:
	if _light == null:
		return
	var s: float = world_scale()
	_light.light_energy = light_energy * maxf(level, 0.0)
	_light.omni_range = light_range * s
	_light.visible = level > 0.001 and visible
	_light.shadow_enabled = light_shadows
	if color.a > 0.0:
		_light.light_color = color


## Writes the Lite colours into one layer material (the full pack's TerraluxPalette.apply_to()).
func _apply_colors(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("tx_col_ground", COL_GROUND)
	mat.set_shader_parameter("tx_col_shadow", COL_SHADOW)
	mat.set_shader_parameter("tx_col_lip", COL_LIP)
	mat.set_shader_parameter("tx_col_dust", COL_DUST)
	mat.set_shader_parameter("tx_col_debris", COL_DEBRIS)
	mat.set_shader_parameter("tx_col_mark", COL_MARK)
	mat.set_shader_parameter("tx_col_light", COL_LIGHT)
	mat.set_shader_parameter("tx_emission", EMISSION)


# ---------------------------------------------------------------- internals

## The floor frame the elements are placed from: origin on the floor, Y the ground normal.
func _emitter_transform() -> Transform3D:
	return Transform3D(ground_basis(), ground_point())


func _rebuild() -> void:
	_rebuild_queued = false
	for mi in _layers:
		remove_child(mi)
		mi.queue_free()
	_layers.clear()
	_layer_materials.clear()
	# The light is kept across rebuilds on purpose. Freeing a light in the same frame as
	# the geometry it lit makes the renderer print "BUG, indexing did not unpair
	# geometries from light" (an engine-internal check), and a rebuild happens whenever a
	# count changes.
	if _light != null and not light_enabled:
		remove_child(_light)
		_light.queue_free()
		_light = null
	if light_enabled and _light == null:
		_light = OmniLight3D.new()
		add_child(_light, false, Node.INTERNAL_MODE_BACK)
	if _light != null:
		_light.light_color = COL_LIGHT
		_light.shadow_enabled = light_shadows
		_light.visible = false
	_build()
	_colors_dirty = true
	_surfaces_dirty = true
	_hits_rev = -1
	_built = true


func _start_preview() -> void:
	if is_one_shot():
		trigger()
	else:
		_running = true
		_level = 1.0
		_finished_emitted = false


func _is_active() -> bool:
	if is_one_shot():
		return _burst_age >= 0.0 and amount > 0.0
	return effective_amount() > 0.0005


func _set_visible(on: bool) -> void:
	for mi in _layers:
		mi.visible = on and mi.get_meta(&"terralux_off", false) != true


func _update_pixel_angle() -> void:
	var cam: Camera3D = get_camera()
	if cam != null and cam.projection == Camera3D.PROJECTION_PERSPECTIVE:
		var h: float = 720.0
		if not Engine.is_editor_hint():
			h = float(get_viewport().get_visible_rect().size.y)
		_pixel_angle = 2.0 * tan(deg_to_rad(cam.fov) * 0.5) / maxf(h, 1.0)


func _push_common() -> void:
	var t: Transform3D = _emitter_transform()
	var s: float = world_scale()
	var ext: Vector3 = _extent() * s
	var aabb: AABB = AABB(t.origin - ext - Vector3.ONE * 2.0, ext * 2.0 + Vector3.ONE * 4.0)
	var surf: TerraluxSurfaces = get_surfaces()
	var w: Vector3 = get_wind()
	var sid: int = surf.index_for(surface)
	for i in _layers.size():
		var gi: GeometryInstance3D = _layers[i]
		gi.custom_aabb = aabb
		if gi.top_level and gi.global_transform != Transform3D.IDENTITY:
			gi.global_transform = Transform3D.IDENTITY
		var m: ShaderMaterial = _layer_materials[i]
		m.set_shader_parameter("tx_time", _time)
		m.set_shader_parameter("tx_level", effective_amount())
		m.set_shader_parameter("tx_age", _burst_age)
		m.set_shader_parameter("tx_scale", s)
		m.set_shader_parameter("tx_origin", t.origin)
		m.set_shader_parameter("tx_gx", t.basis.x)
		m.set_shader_parameter("tx_gy", t.basis.y)
		m.set_shader_parameter("tx_gz", t.basis.z)
		m.set_shader_parameter("tx_velocity", _velocity)
		m.set_shader_parameter("tx_wind", w)
		m.set_shader_parameter("tx_sun", Terralux.sun_direction)
		m.set_shader_parameter("tx_pixel_angle", _pixel_angle)
		m.set_shader_parameter("tx_surface", sid)
		if _hits != null and _hits.revision() != _hits_rev:
			_hits.apply_to(m, "tx_hit")
		if _colors_dirty:
			_apply_colors(m)
		if _surfaces_dirty:
			surf.apply_rows_to(m)
	if _hits != null:
		_hits_rev = _hits.revision()
	if _colors_dirty and _light != null:
		_light.light_color = COL_LIGHT
	_colors_dirty = false
	_surfaces_dirty = false
