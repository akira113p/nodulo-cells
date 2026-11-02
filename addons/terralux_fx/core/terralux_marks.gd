class_name TerraluxMarks
extends RefCounted
## The slot ring every TERRALUX effect works from. Used twice: once for the hits that are
## happening now (a slam, a footstep), once for the marks they leave behind (a crack, a
## footprint, a wheel track).
##
## A slot is three `vec4` in uniform arrays that the vertex shader reads, so a hit is three
## array writes and **nothing is instanced, allocated or stepped on the CPU**. The ring
## wraps: mark `capacity` + 1 overwrites the oldest, which is what keeps a character who
## walks for ten minutes from growing a footprint list for ten minutes.
##
## The arrays are always uploaded at their full `hard_cap` length, because a shader fixes
## an array's size when it compiles. `capacity` only decides how far the ring walks before
## it wraps, so `max_marks` can be changed at runtime without a recompile.
##
## Slot layout, matching terralux_place.gdshaderinc:
##   a = vec4(position.xyz, start_time)
##   b = vec4(normal.xyz,   strength)
##   c = vec4(yaw, size, surface_id, kind)
##
## `normal` is in every slot because this pack has to work on slopes: a footprint on a
## hillside lies in the hill's plane, not in the world's.

## Hard cap for the live-hit ring. The shader include declares its arrays at this size.
const HIT_CAP: int = 16
## Hard cap for the ring of marks left on the ground. The SPEC's `Terralux.max_marks`
## ships at 48; step 0's probe round-tripped uniform arrays of 48, 64 and 128 vec4 on both
## versions and all three renderers, so 64 leaves room without costing uniform traffic.
const MARK_CAP: int = 64

## An empty slot's start time. Every effect treats a slot older than its own lifetime as
## finished, so this keeps a slot out of the way without a second "is it live" array.
const EMPTY_TIME: float = -1000.0

var capacity: int = 8
var hard_cap: int = HIT_CAP
var a: PackedVector4Array = PackedVector4Array()
var b: PackedVector4Array = PackedVector4Array()
var c: PackedVector4Array = PackedVector4Array()

var _next: int = 0
var _pushed: int = 0
var _revision: int = 0


func _init(p_capacity: int = 8, p_hard_cap: int = HIT_CAP) -> void:
	hard_cap = maxi(p_hard_cap, 1)
	a.resize(hard_cap)
	b.resize(hard_cap)
	c.resize(hard_cap)
	capacity = clampi(p_capacity, 1, hard_cap)
	clear()


## Changes how many slots the ring walks through. Clamped to 1..hard_cap.
func set_capacity(p_capacity: int) -> void:
	var want: int = clampi(p_capacity, 1, hard_cap)
	if want == capacity:
		return
	capacity = want
	_next = _next % capacity
	_revision += 1


## Empties every slot.
func clear() -> void:
	for i in hard_cap:
		a[i] = Vector4(0.0, 0.0, 0.0, EMPTY_TIME)
		b[i] = Vector4(0.0, 1.0, 0.0, 0.0)
		c[i] = Vector4(0.0, 1.0, 0.0, 0.0)
	_next = 0
	_pushed = 0
	_revision += 1


## Writes one hit or mark and returns the slot it went into.
func push(position: Vector3, normal: Vector3, start_time: float, strength: float = 1.0, yaw: float = 0.0, size: float = 1.0, surface_id: float = 0.0, kind: float = 0.0) -> int:
	var i: int = _next
	var n: Vector3 = normal if normal.length_squared() > 0.000001 else Vector3.UP
	a[i] = Vector4(position.x, position.y, position.z, start_time)
	b[i] = Vector4(n.x, n.y, n.z, strength)
	c[i] = Vector4(yaw, size, surface_id, kind)
	_next = (i + 1) % capacity
	_pushed += 1
	_revision += 1
	return i


## Overwrites a slot that was already pushed, for a mark whose end is only known later (a
## wheel track that is still being drawn, a crack that is being closed again).
func write(slot: int, p_a: Vector4, p_b: Vector4, p_c: Vector4) -> void:
	if slot < 0 or slot >= hard_cap:
		return
	a[slot] = p_a
	b[slot] = p_b
	c[slot] = p_c
	_revision += 1


## Empties one slot (clear() for a single mark).
func release(slot: int) -> void:
	if slot < 0 or slot >= hard_cap:
		return
	a[slot] = Vector4(0.0, 0.0, 0.0, EMPTY_TIME)
	_revision += 1


func get_a(slot: int) -> Vector4:
	return a[slot] if slot >= 0 and slot < hard_cap else Vector4.ZERO


func get_b(slot: int) -> Vector4:
	return b[slot] if slot >= 0 and slot < hard_cap else Vector4.ZERO


func get_c(slot: int) -> Vector4:
	return c[slot] if slot >= 0 and slot < hard_cap else Vector4.ZERO


## Slots that hold something right now: everything after the ring has wrapped once.
func live_count() -> int:
	return mini(_pushed, capacity)


## Every push since the last clear(), so a test can see that nothing leaked.
func pushed_total() -> int:
	return _pushed


## The slot the next push() will use.
func next_slot() -> int:
	return _next


## Moves every live slot's start time by `delta`. The effect clock wraps once an hour;
## without this the marks already in the ring would look like they are in the future and
## blink out for the length of their own lifetime.
func shift_time(delta: float) -> void:
	for i in hard_cap:
		var s: Vector4 = a[i]
		if s.w > -900.0:
			a[i] = Vector4(s.x, s.y, s.z, s.w + delta)
	_revision += 1


## Goes up on every write. An effect uploads the arrays only when this changed, so a frame
## with no new hit costs no uniform traffic at all.
func revision() -> int:
	return _revision


## Uploads the three arrays and the ring length under one uniform prefix. The two rings of
## an effect are `tx_hit` and `tx_mark`.
func apply_to(mat: ShaderMaterial, prefix: String = "tx_hit") -> void:
	mat.set_shader_parameter(prefix + "_a", a)
	mat.set_shader_parameter(prefix + "_b", b)
	mat.set_shader_parameter(prefix + "_c", c)
	mat.set_shader_parameter(prefix + "_capacity", capacity)
