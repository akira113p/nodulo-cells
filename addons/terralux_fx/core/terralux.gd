class_name Terralux
extends RefCounted
## Global settings and one-line helpers for TERRALUX.
##
##   Terralux.step(character, foot_position)
##   Terralux.land(character, foot_position, 7.0)
##   Terralux.play(self, "footfall_dirt", foot_position)
##   Terralux.quality = Terralux.Quality.LOW
##
## Lite version: the footfall helpers (step / land / skid) and three grounds (dirt, grass,
## stone). The full pack adds slam(), the other six grounds and the collider lookup that
## picks a ground for you, the budget of marks left on the floor, and the 2D nodes.
##
## **Nothing here touches the physics server.** No effect casts a ray. A game on a
## hillside hands the hill's normal to `surface_normal` instead.

enum Quality { LOW, MEDIUM, HIGH }

const PRESET_DIR_3D: String = "res://addons/terralux_fx/presets/3d/"

## Default quality for every effect whose own quality is DEFAULT.
static var quality: Quality = Quality.HIGH
## Air movement shared by every effect with use_global_wind on, metres per second. Dust
## drifts with it; grit ignores it.
static var wind: Vector3 = Vector3.ZERO
## The direction the key light comes **from** (towards the sun), world space. The
## airborne layers - dust, soil columns, footstep puffs - are unshaded and light
## themselves against this, which is what gives a puff a bright side and a shadow side
## instead of making it a flat disc. Set it once at startup to match the scene's own sun:
##
##   Terralux.sun_direction = -$Sun.global_basis.z
##
## The default is the demo stage's key light, 38 degrees up and 110 degrees round.
static var sun_direction: Vector3 = Vector3(0.7404, 0.6157, -0.2695):
	set(value):
		sun_direction = value.normalized() if value.length() > 0.0001 else Vector3.UP
## Where one-shots spawned by step() / land() / skid() are parented when no parent is given.
static var effect_parent: Node = null
## The ground table every effect without one of its own uses. Replace it at startup to
## change what the grounds do in one place.
static var surfaces: TerraluxSurfaces = null
## A scene step() / land() / skid() use instead of looking a preset up by ground name. Set
## it once at startup to a project's own footfall scene and every step goes through it;
## the ground id is still handed over, so the look still comes from the table.
static var footfall_scene: PackedScene = null

static var _default_surfaces: TerraluxSurfaces = null


## Element count multiplier for a quality level.
static func quality_factor(q: Quality) -> float:
	match q:
		Quality.LOW:
			return 0.35
		Quality.MEDIUM:
			return 0.65
	return 1.0


## The shared ground table, made on first use.
static func get_surfaces() -> TerraluxSurfaces:
	if surfaces != null:
		return surfaces
	if _default_surfaces == null:
		_default_surfaces = TerraluxSurfaces.new()
	return _default_surfaces


## Instances a preset (a name like "footfall_dirt", a full res:// path, or a PackedScene),
## adds it to `parent` and starts it. A footfall frees itself when it finishes. Returns
## the node, or null.
##
## `place` may be a Vector3 or a Transform3D.
static func play(parent: Node, preset: Variant, place: Variant = null) -> Node:
	var scene: PackedScene = _find_preset(parent, preset)
	if scene == null or parent == null:
		push_warning("Terralux.play: preset not found: %s" % str(preset))
		return null
	var node: Node = _spawn(parent, scene, place)
	if node.has_method(&"trigger"):
		node.call(&"trigger")
	return node


## The same as play(), under the name every gennai pack gives its one-line spawner.
static func spawn(parent: Node, preset: Variant, place: Variant = null) -> Node:
	return play(parent, preset, place)


## Fire-and-forget footstep: one puff of dust and a few bits of grit.
static func step(parent: Node, position: Vector3, surface: StringName = &"dirt", ground_normal: Vector3 = Vector3.UP) -> Node:
	return _footfall(parent, position, surface, ground_normal, &"step",
		[position, surface])


## Fire-and-forget landing: a bigger ring of dust, scaled by how fast the fall was.
static func land(parent: Node, position: Vector3, fall_speed: float = 6.0, surface: StringName = &"dirt", ground_normal: Vector3 = Vector3.UP) -> Node:
	return _footfall(parent, position, surface, ground_normal, &"land",
		[position, fall_speed])


## Fire-and-forget skid: dust thrown backwards along `direction`.
static func skid(parent: Node, position: Vector3, direction: Vector3, surface: StringName = &"dirt", ground_normal: Vector3 = Vector3.UP) -> Node:
	return _footfall(parent, position, surface, ground_normal, &"skid",
		[position, direction])


static func _footfall(parent: Node, position: Vector3, surface: StringName, ground_normal: Vector3, method: StringName, args: Array) -> Node:
	var host: Node = parent if parent != null else effect_parent
	if host == null:
		push_warning("Terralux.%s: no parent. Pass one, or set Terralux.effect_parent."
			% str(method))
		return null
	var scene: PackedScene = footfall_scene
	if scene == null:
		scene = _find_preset(host, "footfall_%s" % surface)
	if scene == null:
		scene = _find_preset(host, "footfall_dirt")
	if scene == null:
		push_warning("Terralux.%s: no footfall preset for ground: %s"
			% [str(method), str(surface)])
		return null
	var node: Node = _spawn(host, scene, position)
	_set_ground(node, surface, ground_normal)
	if node.has_method(method):
		node.callv(method, args)
	elif node.has_method(&"trigger"):
		node.call(&"trigger")
	return node


## Instances a scene, makes it free itself when it has finished, adds it and places it.
## Shared by play() and the footfall helpers; it never starts the effect.
static func _spawn(parent: Node, scene: PackedScene, place: Variant) -> Node:
	var node: Node = scene.instantiate()
	# autoplay off before it enters the tree. Every shipped preset has autoplay on, so a
	# one-shot would otherwise go off once at _ready at the node's own position and then
	# again where it was asked for: two steps, one of them in the wrong place.
	var e3: TerraluxEffect3D = node as TerraluxEffect3D
	if e3 != null:
		e3.autoplay = false
		e3.free_when_done = true
	parent.add_child(node)
	_place(node, place)
	return node


static func _set_ground(node: Node, surface: StringName, ground_normal: Vector3) -> void:
	var e3: TerraluxEffect3D = node as TerraluxEffect3D
	if e3 != null:
		e3.surface = surface
		e3.surface_normal = ground_normal


static func _find_preset(_parent: Node, preset: Variant) -> PackedScene:
	if preset is PackedScene:
		return preset
	if not (preset is String or preset is StringName):
		return null
	var path: String = str(preset)
	if not path.begins_with("res://"):
		path = PRESET_DIR_3D + path + ".tscn"
	if not ResourceLoader.exists(path):
		return null
	return load(path) as PackedScene


static func _place(node: Node, place: Variant) -> void:
	var n3: Node3D = node as Node3D
	if place is Transform3D and n3 != null:
		n3.global_transform = place
	elif place is Vector3 and n3 != null:
		n3.global_position = place
