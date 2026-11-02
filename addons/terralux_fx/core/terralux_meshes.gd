class_name TerraluxMeshes
extends RefCounted
## Every piece of geometry TERRALUX draws, built in code and cached. No OBJ, no glTF, no
## texture: a puff of dust and a bit of grit are static index meshes that the vertex
## shader puts in place.
##
## Lite version: the camera-facing quads of the dust and the chips of the grit. The full
## pack adds the ground discs, rings and strips its cracks and prints lie on, the rock
## slabs, plates and columns, and the 2D meshes.
##
## Attribute layout, the same for every mesh here:
##   VERTEX  the element's own shape, in its local space, unit sized
##   UV      the surface coordinate: (corner.x, corner.y) for a quad
##   UV2     (element index, sub index). The sub index is 1 on the faces of a chip, 0 on
##           a quad.
##   NORMAL  the element's flat face normal, in the element's local space
##
## **Winding (1.0.1).** Godot draws a triangle's front when its corners run clockwise as the
## camera sees them, and lights it with the normal on that side. Every solid here (shards,
## plates, spikes, chips) is wound clockwise seen from outside and carries the outward
## normal, so `cull_back` shows its outside lit from the right side. Up to 1.0 the normal
## was taken from the other side of the triangle, and `tx_basis()` (a mirror) flipped the
## winding on top of that: the slabs were drawn inside out and lit from behind. The shards
## shader now undoes the mirror for the piece's own shape (terralux_shards.gdshader).
##
## Nothing here reads or writes a shared resource at draw time and nothing is rebuilt per
## hit: one mesh per (kind, count) is shared by every instance in the project.

## Cache of built meshes, keyed by kind and size.
static var _cache: Dictionary = {}


# ---------------------------------------------------------------- flat elements

## `count` unit quads in the XY plane, facing +Z. Dust puffs are placed from these; they
## are turned towards the camera in the vertex shader.
static func quads(count: int) -> ArrayMesh:
	var key: String = "quad_%d" % count
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var b: _Builder = _Builder.new()
	for i in maxi(count, 1):
		_quad(b, Vector3.RIGHT, Vector3.UP, Vector3.BACK, float(i), 0.0)
	return _store(key, b)


# ---------------------------------------------------------------- solid pieces

## `count` small irregular pieces: grit, clods, pebbles, splinters. A tetrahedron with
## every face flat shaded, so a stopped frame shows corners and not dots.
static func chips(count: int, seed_value: int) -> ArrayMesh:
	var key: String = "chip_%d_%d" % [count, seed_value]
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var b: _Builder = _Builder.new()
	for i in maxi(count, 1):
		var p: Array[Vector3] = []
		for k in 4:
			p.append(Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5),
				rng.randf_range(-0.5, 0.5)))
		var fi: float = float(i)
		var mid: Vector3 = (p[0] + p[1] + p[2] + p[3]) * 0.25
		var faces: Array = [[0, 1, 2], [0, 2, 3], [0, 3, 1], [1, 3, 2]]
		for f in faces.size():
			var tri: Array = faces[f]
			var i0: int = tri[0]
			var i1: int = tri[1]
			var i2: int = tri[2]
			# The four corners are random, so whether a face list runs clockwise from
			# outside is a coin toss: turn each face that would face inward.
			var front: Vector3 = (p[i2] - p[i0]).cross(p[i1] - p[i0])
			if front.dot((p[i0] + p[i1] + p[i2]) / 3.0 - mid) < 0.0:
				_flat_tri(b, p[i0], p[i2], p[i1], fi, 1.0)
			else:
				_flat_tri(b, p[i0], p[i1], p[i2], fi, 1.0)
	return _store(key, b)


## Drops every cached mesh. Only needed in tests.
static func clear_cache() -> void:
	_cache.clear()


## How many meshes are cached. The tests use it to prove nothing is rebuilt per hit.
static func cache_size() -> int:
	return _cache.size()


# ---------------------------------------------------------------- internals

## The mesh cached under `key`, or null. Written without `as` on purpose: casting a
## Variant is flagged by the strict typed-warning check.
static func _cached(key: String) -> ArrayMesh:
	if not _cache.has(key):
		return null
	return _cache[key]


static func _store(key: String, b: _Builder) -> ArrayMesh:
	var mesh: ArrayMesh = b.build()
	_cache[key] = mesh
	return mesh


static func _quad(b: _Builder, right: Vector3, up: Vector3, nrm: Vector3, index: float, sub: float) -> void:
	var uv2: Vector2 = Vector2(index, sub)
	var v0: int = b.add(-right * 0.5 - up * 0.5, Vector2(0.0, 0.0), uv2, nrm)
	var v1: int = b.add(right * 0.5 - up * 0.5, Vector2(1.0, 0.0), uv2, nrm)
	var v2: int = b.add(right * 0.5 + up * 0.5, Vector2(1.0, 1.0), uv2, nrm)
	var v3: int = b.add(-right * 0.5 + up * 0.5, Vector2(0.0, 1.0), uv2, nrm)
	b.tri(v0, v1, v2)
	b.tri(v0, v2, v3)


static func _flat_tri(b: _Builder, p0: Vector3, p1: Vector3, p2: Vector3, index: float, sub: float) -> void:
	# The front side of a triangle wound p0 -> p1 -> p2 clockwise (see the class note).
	var nrm: Vector3 = (p2 - p0).cross(p1 - p0)
	nrm = nrm.normalized() if nrm.length() > 0.00001 else Vector3.UP
	var uv2: Vector2 = Vector2(index, sub)
	var v0: int = b.add(p0, Vector2(0.0, 0.0), uv2, nrm)
	var v1: int = b.add(p1, Vector2(1.0, 0.0), uv2, nrm)
	var v2: int = b.add(p2, Vector2(0.5, 1.0), uv2, nrm)
	b.tri(v0, v1, v2)


## Collects vertices and indices for one surface.
class _Builder extends RefCounted:
	var v3: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var uv2: PackedVector2Array = PackedVector2Array()
	var nrm: PackedVector3Array = PackedVector3Array()
	var idx: PackedInt32Array = PackedInt32Array()

	func add(p: Vector3, p_uv: Vector2, p_uv2: Vector2, p_n: Vector3) -> int:
		v3.append(p)
		uv.append(p_uv)
		uv2.append(p_uv2)
		nrm.append(p_n)
		return v3.size() - 1

	func tri(a: int, b: int, c: int) -> void:
		idx.append(a)
		idx.append(b)
		idx.append(c)

	func build() -> ArrayMesh:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v3
		arrays[Mesh.ARRAY_NORMAL] = nrm
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		arrays[Mesh.ARRAY_INDEX] = idx
		var mesh: ArrayMesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh
