@tool
@icon("res://addons/terralux_fx/icons/footfall.svg")
class_name TerraluxFootfall3D
extends TerraluxEffect3D
## What a character's feet do to the ground: the puff of a step, the ring of a landing and
## the trail of a skid. One node per character is enough - it keeps `max_concurrent`
## footfalls in the air at once, so a sprint does not cut the last step off.
##
##   foot.step(left_foot.global_position)                    # one step
##   foot.step(p, &"stone")                                  # on another ground
##   foot.land(p, fall_speed)                                # a landing, scaled by the fall
##   foot.skid(p, -velocity)                                 # dust thrown backwards
##
## Or without a node of your own: `Terralux.step(self, p, &"sand")`, `Terralux.land(...)`,
## `Terralux.skid(...)`.
##
## Four layers, one material each. The three dust layers are the same shader with
## different numbers, and each draws only the hits whose `kind` matches it, so a step, a
## landing and a skid live in one hit ring:
##
## | kind | layer | what it is |
## |---|---|---|
## | 0 | step | one small puff at the foot, knee high at most |
## | 1 | land | a ring crawling outward, as big as the fall was fast |
## | 2 | skid | dust laid along the direction of the slide |
## | - | grit | the few bits of soil a foot kicks loose |
##
## Lite version: this node is the whole free pack, on three grounds (dirt, grass, stone).
## The full pack adds the slam that cracks the floor and lifts rock out of it, the
## footprints and tracks that stay, the other six grounds, the palettes and the 2D nodes.
##
## The floor is a plane, never a raycast. On a staircase or a hillside hand over the
## normal: `foot.surface_normal = hit.normal`.

const SH_DUST: Shader = preload("res://addons/terralux_fx/shaders/terralux_dust.gdshader")
const SH_GRIT: Shader = preload("res://addons/terralux_fx/shaders/terralux_grit.gdshader")

const KIND_STEP: float = 0.0
const KIND_LAND: float = 1.0
const KIND_SKID: float = 2.0

## The fall speed in metres per second that `land()` treats as a normal landing. A faster
## fall than this throws a bigger ring, a slower one a smaller.
const LAND_REFERENCE: float = 6.0

## Seconds a puff lasts, before the ground's own dust_life.
@export_range(0.05, 10.0, 0.01) var life: float = _default(&"life", 0.85)
## Multiplies every ground's own dust amount.
@export_range(0.0, 3.0, 0.01) var dust_amount: float = _default(&"dust_amount", 1.0)
## How solid one puff is. A footstep is the quietest effect in the pack: at anything like
## the slam's opacity a walk looks like a smoke machine.
@export_range(0.0, 2.0, 0.01) var opacity: float = _default(&"opacity", 0.48)

@export_group("Step")
## Puffs in one step. 0 turns the layer off.
@export_range(0, 32, 1) var step_puffs: int = _default(&"step_puffs", 6):
	set(value):
		step_puffs = clampi(value, 0, 32)
		rebuild()
## How far a step's dust spreads, in metres.
@export_range(0.02, 4.0, 0.01, "or_greater") var step_radius: float = _default(&"step_radius", 0.3)
## How high a step's dust climbs, in metres. Kept low on purpose: a walking character
## kicks dust up to the knee, not to the waist (PASS.md F3).
@export_range(0.0, 2.0, 0.01, "or_greater") var step_rise: float = _default(&"step_rise", 0.2)

@export_group("Landing")
## Puffs in a landing, 0 turns the layer off.
@export_range(0, 32, 1) var land_puffs: int = _default(&"land_puffs", 16):
	set(value):
		land_puffs = clampi(value, 0, 32)
		rebuild()
## How far a landing's ring crawls, in metres, at the reference fall speed.
@export_range(0.05, 10.0, 0.05, "or_greater") var land_radius: float = _default(&"land_radius", 1.2)
## How high a landing's dust climbs, in metres.
@export_range(0.0, 10.0, 0.05, "or_greater") var land_rise: float = _default(&"land_rise", 0.4)
## How flat the landing ring is. 0.34 hugs the floor; 1 is a ball of smoke.
@export_range(0.05, 1.0, 0.01) var land_flatten: float = _default(&"land_flatten", 0.34)

@export_group("Skid")
## Puffs in a skid. 0 turns the layer off.
@export_range(0, 32, 1) var skid_puffs: int = _default(&"skid_puffs", 14):
	set(value):
		skid_puffs = clampi(value, 0, 32)
		rebuild()
## How long a skid's trail is, in metres.
@export_range(0.1, 20.0, 0.05, "or_greater") var skid_length: float = _default(&"skid_length", 1.8)
## Metres per second the trail is laid down at. A skid builds up behind the foot.
@export_range(0.1, 40.0, 0.1, "or_greater") var skid_speed: float = _default(&"skid_speed", 5.0)
## How wide the trail is, in metres.
@export_range(0.02, 4.0, 0.01, "or_greater") var skid_width: float = _default(&"skid_width", 0.35)

@export_group("Grit")
## Bits of soil a footfall kicks loose, per footfall. 0 turns the layer off.
@export_range(0, 32, 1) var grit_count: int = _default(&"grit_count", 5):
	set(value):
		grit_count = clampi(value, 0, 32)
		rebuild()
## Longest edge of a piece in metres.
@export_range(0.005, 0.5, 0.005, "or_greater") var grit_size: float = _default(&"grit_size", 0.055)
## Metres per second a piece leaves at.
@export_range(0.0, 20.0, 0.1, "or_greater") var grit_speed: float = _default(&"grit_speed", 2.0)
## Seconds a piece lives.
@export_range(0.05, 8.0, 0.01) var grit_life: float = _default(&"grit_life", 0.8)

## Emitted for every footfall, with the hit slot and the kind (0 step, 1 land, 2 skid).
signal stepped(slot: int, kind: int)

var _step: ShaderMaterial
var _land: ShaderMaterial
var _skid: ShaderMaterial
var _grit: ShaderMaterial
var _steps: int = 0
var _last_slot: int = -1
var _built_slots: int = 0
var _built_step: int = 0
var _built_land: int = 0
var _built_skid: int = 0
var _built_grit: int = 0
var _p_pos: Vector3 = Vector3.ZERO
var _p_kind: float = 0.0
var _p_size: float = 1.0
var _p_strength: float = 1.0
var _p_yaw: float = 0.0
var _has_pending: bool = false
var _end_time: float = -1.0
var _end_clock: float = 0.0


func _class_defaults() -> Dictionary:
	return {
		&"amount": 1.0,
		&"time_scale": 1.0,
		&"autoplay": false,
		&"fade_time": 0.0,
		&"preview_interval": 1.2,
		&"max_concurrent": 4,
		&"surface": &"dirt",
		&"wind": Vector3.ZERO,
		&"light_enabled": false,
		&"light_energy": 1.0,
		&"light_range": 3.0,
		&"life": 0.85,
		&"dust_amount": 1.0,
		&"opacity": 0.48,
		&"step_puffs": 6,
		&"step_radius": 0.3,
		&"step_rise": 0.2,
		&"land_puffs": 16,
		&"land_radius": 1.2,
		&"land_rise": 0.4,
		&"land_flatten": 0.34,
		&"skid_puffs": 14,
		&"skid_length": 1.8,
		&"skid_speed": 5.0,
		&"skid_width": 0.35,
		&"grit_count": 5,
		&"grit_size": 0.055,
		&"grit_speed": 2.0,
		&"grit_life": 0.8,
	}


func is_one_shot() -> bool:
	return true


func get_duration() -> float:
	if _end_time < 0.0:
		return _fall_length(surface_value("duration", 2.2))
	var t0: float = get_time() - maxf(get_age(), 0.0)
	return maxf(_end_time - t0, 0.05)


## Seconds one footfall takes to finish. A skid lays its trail down first, so it is the
## longest of the three.
func _fall_length(row_duration: float) -> float:
	var trail: float = skid_length / maxf(skid_speed, 0.01) if skid_puffs > 0 else 0.0
	return trail + maxf(maxf(life * 1.6, row_duration * 0.6), grit_life * 1.3) + 0.1


func _extent() -> Vector3:
	var r: float = maxf(maxf(land_radius * 2.0, skid_length * 1.2), step_radius * 3.0)
	return Vector3(r, maxf(land_rise * 2.5, 1.0), r)


# ---------------------------------------------------------------- API

## One step. `position` is where the foot touched, in world space (Vector3.ZERO means the
## floor under the node). `p_surface` is one of the ids in TerraluxSurfaces, or &"" for
## the node's own ground - handing it over per step is what lets one character walk from
## grass onto stone. Returns the hit slot.
func step(position: Vector3 = Vector3.ZERO, p_surface: StringName = &"") -> int:
	if p_surface != &"" and p_surface != surface:
		surface = p_surface
	return _fire(position, KIND_STEP, 1.0, 1.0, rng.randf_range(0.0, TAU))


## One landing. `fall_speed` in metres per second scales the ring: the reference is 6 m/s
## (about a two-metre drop), and the size is held between a third and twice that so a fall
## off a tower does not fill the screen.
func land(position: Vector3 = Vector3.ZERO, fall_speed: float = LAND_REFERENCE) -> int:
	var f: float = clampf(maxf(fall_speed, 0.0) / LAND_REFERENCE, 0.35, 2.0)
	return _fire(position, KIND_LAND, f, clampf(f, 0.4, 1.4),
		rng.randf_range(0.0, TAU))


## One skid: dust laid along `direction`, which is where the foot is sliding **to**.
## Vector3.ZERO uses the way the node itself is moving, and the node's own forward if it
## is standing still.
func skid(position: Vector3 = Vector3.ZERO, direction: Vector3 = Vector3.ZERO) -> int:
	var nrm: Vector3 = ground_normal()
	var d: Vector3 = direction
	if d.length_squared() <= 0.000001:
		d = get_velocity()
	if d.length_squared() <= 0.0001:
		d = ground_basis().z
	return _fire(position, KIND_SKID, 1.0, 1.0, yaw_for(d, nrm))


## Takes every live puff away now, without stopping the node.
func clear() -> void:
	hits().clear()
	_end_time = -1.0


## Footfalls this node has shown since the last reset().
func get_step_count() -> int:
	return _steps


func get_last_slot() -> int:
	return _last_slot


func get_live_count() -> int:
	return hits().live_count()


# ---------------------------------------------------------------- internals

func _fire(position: Vector3, kind: float, size: float, strength: float, yaw: float) -> int:
	_p_pos = position if position.length_squared() > 0.000001 else ground_point()
	_p_kind = kind
	_p_size = size
	_p_strength = strength
	_p_yaw = yaw
	_has_pending = true
	trigger()
	return _last_slot


func _on_trigger() -> void:
	if not _has_pending:
		# A bare trigger() (the editor preview, Terralux.play) is one step under the node.
		_p_pos = ground_point()
		_p_kind = KIND_STEP
		_p_size = 1.0
		_p_strength = 1.0
		_p_yaw = rng.randf_range(0.0, TAU)
	_has_pending = false
	var sid: float = float(surface_index())
	var slot: int = hits().push(_p_pos, ground_normal(), get_time(), _p_strength,
		_p_yaw, _p_size, sid, _p_kind)
	_last_slot = slot
	_steps += 1
	var until: float = get_time() + _fall_length(surface_value("duration", 2.2))
	_end_time = maxf(_end_time, until) if _end_time >= 0.0 else until
	_end_clock = get_time()
	stepped.emit(slot, int(_p_kind))


func _on_reset() -> void:
	_steps = 0
	_last_slot = -1
	_has_pending = false
	_end_time = -1.0
	_end_clock = 0.0


func _step_total() -> int:
	return count_for(step_puffs) if step_puffs > 0 else 0


func _land_total() -> int:
	return count_for(land_puffs) if land_puffs > 0 else 0


func _skid_total() -> int:
	return count_for(skid_puffs) if skid_puffs > 0 else 0


func _grit_total() -> int:
	return count_for(grit_count) if grit_count > 0 else 0


func _build() -> void:
	_built_slots = max_concurrent
	_built_step = _step_total()
	_built_land = _land_total()
	_built_skid = _skid_total()
	_built_grit = _grit_total()
	_step = null
	_land = null
	_skid = null
	_grit = null
	if _built_step > 0:
		_step = make_layer(SH_DUST, TerraluxMeshes.quads(_built_slots * _built_step), 0)
	if _built_land > 0:
		_land = make_layer(SH_DUST, TerraluxMeshes.quads(_built_slots * _built_land), -1)
	if _built_skid > 0:
		_skid = make_layer(SH_DUST, TerraluxMeshes.quads(_built_slots * _built_skid), -1)
	if _built_grit > 0:
		_grit = make_layer(SH_GRIT,
			TerraluxMeshes.chips(_built_slots * _built_grit, seed_value + 53), 1)


func _tick(_delta: float) -> void:
	if _built_slots != max_concurrent or _built_step != _step_total() \
			or _built_land != _land_total() or _built_skid != _skid_total() \
			or _built_grit != _grit_total():
		rebuild()
		return
	var s: float = world_scale()
	if get_time() < _end_clock - 1000.0 and _end_time >= 0.0:
		_end_time -= 3600.0
	_end_clock = get_time()
	if _step != null:
		_step.set_shader_parameter("per_hit", _built_step)
		_step.set_shader_parameter("kind_filter", KIND_STEP)
		_step.set_shader_parameter("start_radius", step_radius * 0.3 * s)
		_step.set_shader_parameter("spread", step_radius * s)
		_step.set_shader_parameter("rise", step_rise * s)
		_step.set_shader_parameter("flatten", 0.55)
		_step.set_shader_parameter("puff_size", step_radius * 0.8 * s)
		_step.set_shader_parameter("grow", 1.9)
		_step.set_shader_parameter("life", life)
		_step.set_shader_parameter("peak_at", 0.22)
		_step.set_shader_parameter("density", dust_amount)
		_step.set_shader_parameter("soft_metres", 0.25 * s)
		_step.set_shader_parameter("opacity", opacity)
		_step.set_shader_parameter("angle_offset", 0.0)
	if _land != null:
		_land.set_shader_parameter("per_hit", _built_land)
		_land.set_shader_parameter("kind_filter", KIND_LAND)
		_land.set_shader_parameter("start_radius", land_radius * 0.2 * s)
		_land.set_shader_parameter("spread", land_radius * s)
		_land.set_shader_parameter("rise", land_rise * s)
		_land.set_shader_parameter("flatten", land_flatten)
		_land.set_shader_parameter("puff_size", land_radius * 0.34 * s)
		_land.set_shader_parameter("grow", 2.2)
		_land.set_shader_parameter("life", life * 1.5)
		_land.set_shader_parameter("peak_at", 0.2)
		_land.set_shader_parameter("density", dust_amount)
		_land.set_shader_parameter("soft_metres", 0.4 * s)
		_land.set_shader_parameter("opacity", opacity)
		_land.set_shader_parameter("angle_offset", 0.7)
	if _skid != null:
		_skid.set_shader_parameter("per_hit", _built_skid)
		_skid.set_shader_parameter("kind_filter", KIND_SKID)
		_skid.set_shader_parameter("line_len", skid_length * s)
		_skid.set_shader_parameter("line_width", skid_width * s)
		_skid.set_shader_parameter("line_speed", skid_speed * s)
		_skid.set_shader_parameter("start_radius", 0.0)
		_skid.set_shader_parameter("spread", skid_width * 1.4 * s)
		_skid.set_shader_parameter("rise", step_rise * 1.3 * s)
		_skid.set_shader_parameter("flatten", 0.5)
		_skid.set_shader_parameter("puff_size", skid_width * 1.1 * s)
		_skid.set_shader_parameter("grow", 2.0)
		_skid.set_shader_parameter("life", life * 1.3)
		_skid.set_shader_parameter("peak_at", 0.24)
		_skid.set_shader_parameter("density", dust_amount)
		_skid.set_shader_parameter("soft_metres", 0.3 * s)
		_skid.set_shader_parameter("opacity", opacity)
		_skid.set_shader_parameter("angle_offset", 1.3)
	if _grit != null:
		_grit.set_shader_parameter("per_hit", _built_grit)
		_grit.set_shader_parameter("grit_size", grit_size * s)
		_grit.set_shader_parameter("speed", grit_speed * s)
		_grit.set_shader_parameter("up_bias", 0.5)
		_grit.set_shader_parameter("start_radius", 0.5)
		_grit.set_shader_parameter("radius", step_radius * s)
		_grit.set_shader_parameter("grit_life", grit_life)
		_grit.set_shader_parameter("spin", 8.0)
		_grit.set_shader_parameter("gravity_mul", 1.0)
		# A foot kicks the bits the way it is going, not all round.
		_grit.set_shader_parameter("cone", 0.45)
	set_light_level(0.0 if not light_enabled else effective_amount() * 0.3, COL_LIGHT)
