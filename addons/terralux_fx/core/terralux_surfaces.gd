@tool
@icon("res://addons/terralux_fx/icons/surfaces.svg")
class_name TerraluxSurfaces
extends Resource
## The ground table: what each kind of floor does when a foot lands on it.
##
## Lite version: three rows (dirt, grass, stone). The full pack's other six ids (sand,
## gravel, mud, snow, wood_floor, ash) are still accepted and are folded onto the nearest
## of the three (LITE_FOLD), so a scene that names `sand` draws dirt here and sand after
## the upgrade with nothing else changed. The full pack also works the ground out from a
## collider (its meta, its PhysicsMaterial or its name); here you pass the id yourself.
##
## Add your own id by filling `overrides`; the id is a StringName, not an enum, so a new
## ground never needs a code change.
##
## **The grounds differ in more than colour.** Grass keeps its dust at ankle height and
## throws torn blades that are lighter than the soil under them; a stone floor throws
## little dust and chips that skip; dirt is the reference the other two are measured from.

## Rows the shader arrays hold. Must stay equal to TX_SURFACES in
## terralux_surfaces.gdshaderinc: 9 shipped ids and 7 slots for ids a buyer adds.
const MAX_ROWS: int = 16

## The ids the full pack ships a look for. The shaders get the index of the id in this
## array as `surface_id`, so the order is part of the shader contract and Lite keeps all
## nine (the six it has no row for fold onto a row it has): never reorder, only append.
const IDS: Array[StringName] = [
	&"dirt", &"grass", &"sand", &"gravel", &"stone", &"mud", &"snow", &"wood_floor",
	&"ash",
]

## Row fields, 0..1 unless said otherwise:
##   ground       colour of the ground itself: crack walls, clods and chips are tinted
##                with it, so a crack in red clay is red inside
##   dust         colour of the airborne powder
##   chips        how much solid debris comes off
##   grain        size of one piece, multiplying the node's own `debris_size`. A clod of
##                soil is five times a grain of sand
##   dust_amount  how much cloud there is
##   dust_rise    0 hangs at ankle height, 1 climbs like a column of soil
##   dust_drift   how far the ground-hugging ring crawls outward, in metres
##   dust_life    seconds the cloud lasts
##   crack        0 this ground does not crack at all (sand, snow, ash), 1 it cracks wide
##   crack_style  0 forked and organic, 1 straight and jointed (a stone floor breaks along
##                its joints, a plank along its grain), 2 a soft rim with no groove
##   crack_depth  how much darker the groove is than the ground
##   crack_life   seconds the crack stays before it fades. Soil keeps it, snow fills in
##   shard        how many rock shards stand up out of the crack
##   shard_style  0 wedge, 1 flat plate, 2 rounded clod, 3 none
##   mark_depth   how dark a footprint or a wheel track is on this ground
##   mark_life    seconds that print lasts (mud and snow keep it, stone shows nothing)
##   bounce       how much speed a piece of grit keeps when it lands. Gravel skips across
##                a floor, wet mud stops dead
##   gravity      how fast debris falls, multiplying 9.8
##   duration     seconds a one-shot on this ground lasts
const TABLE: Dictionary = {
	&"dirt": {
		"ground": Color(0.34, 0.25, 0.17), "dust": Color(0.49, 0.39, 0.27),
		"chips": 0.8, "grain": 1.0,
		"dust_amount": 1.0, "dust_rise": 0.55, "dust_drift": 1.5, "dust_life": 1.6,
		"crack": 1.0, "crack_style": 0, "crack_depth": 0.8, "crack_life": 6.0,
		"shard": 1.0, "shard_style": 0, "mark_depth": 0.5, "mark_life": 7.0,
		"bounce": 0.25, "gravity": 1.0, "duration": 2.2,
	},
	&"grass": {
		# Two colours on purpose: torn blades are far lighter and greener than the soil
		# under them, which is what tells grass from dirt with the colour taken out too -
		# the dust stays at ankle height because the sward holds it down.
		"ground": Color(0.26, 0.31, 0.16), "dust": Color(0.45, 0.42, 0.26),
		"chips": 1.0, "grain": 0.8,
		"dust_amount": 0.55, "dust_rise": 0.15, "dust_drift": 1.0, "dust_life": 1.2,
		"crack": 0.65, "crack_style": 0, "crack_depth": 0.9, "crack_life": 5.0,
		"shard": 0.7, "shard_style": 2, "mark_depth": 0.35, "mark_life": 5.0,
		"bounce": 0.1, "gravity": 1.0, "duration": 2.0,
	},
	&"stone": {
		# A stone floor fails along its joints: straight cracks, flat plates, little dust
		# and nothing left underfoot.
		"ground": Color(0.44, 0.43, 0.41), "dust": Color(0.74, 0.73, 0.70),
		"chips": 0.9, "grain": 1.2,
		"dust_amount": 0.5, "dust_rise": 0.35, "dust_drift": 1.2, "dust_life": 1.4,
		"crack": 1.0, "crack_style": 1, "crack_depth": 1.0, "crack_life": 12.0,
		"shard": 1.0, "shard_style": 1, "mark_depth": 0.0, "mark_life": 0.0,
		"bounce": 0.4, "gravity": 1.0, "duration": 2.4,
	},
}

## The other six grounds of the full pack, folded onto the nearest of the three Lite ones.
## The row index a shader gets is the full pack's (IDS is the contract), the look is the
## fold target's.
const LITE_FOLD: Dictionary = {
	&"sand": &"dirt", &"gravel": &"stone", &"mud": &"dirt", &"snow": &"dirt",
	&"wood_floor": &"stone", &"ash": &"dirt",
}

## Per-ground field overrides, `&"surface_id": {"dust_rise": 0.2, ...}`. Merged over TABLE,
## so a new id only has to fill the fields it changes; the rest comes from `fallback_row`.
@export var overrides: Dictionary = {}
## Row a completely unknown id falls back to.
@export var fallback_row: StringName = &"dirt"


## One field of a row as a float. A dictionary read gives a Variant, and handing that to
## float() is exactly what the strict typed-warning check forbids, so the value goes
## through a typed variable instead - which is also the only form that stays safe when a
## buyer puts an int in a row the shaders read as a float.
static func num(row: Dictionary, key: String, fallback: float) -> float:
	if not row.has(key):
		return fallback
	var out: float = fallback
	out = row[key]
	return out


## One field of a row as a colour, the same way.
static func col(row: Dictionary, key: String, fallback: Color) -> Color:
	if not row.has(key):
		return fallback
	var out: Color = fallback
	out = row[key]
	return out


## Index of `surface` in IDS, or -1 for a user id. Shaders use this as `surface_id`.
static func index_of(surface: StringName) -> int:
	return IDS.find(surface)


## The Lite ground `surface` is drawn as: itself for dirt, grass, stone and a user id, the
## LITE_FOLD target for the full pack's other six.
static func fold(surface: StringName) -> StringName:
	if not LITE_FOLD.has(surface):
		return surface
	var out: StringName = surface
	out = LITE_FOLD[surface]
	return out


## Row index `surface` gets in the shader arrays: its fold target's place in IDS, or a slot
## after the shipped ids for a user-added one. Unknown ids fall back to row 0 (`dirt`), which
## is also what `fallback_row` draws, so a typo in a ground name shows soil instead of nothing.
func index_for(surface: StringName) -> int:
	var i: int = IDS.find(fold(surface))
	if i >= 0:
		return i
	var extra: int = 0
	for k: Variant in overrides.keys():
		if StringName(str(k)) == surface:
			var slot: int = IDS.size() + extra
			return slot if slot < MAX_ROWS else 0
		if not IDS.has(StringName(str(k))):
			extra += 1
	return 0


## The whole table as the six `vec4` arrays terralux_surfaces.gdshaderinc reads. Built once
## per material, not per hit.
func pack_rows() -> Array[PackedVector4Array]:
	var out: Array[PackedVector4Array] = []
	for i in 6:
		var arr: PackedVector4Array = PackedVector4Array()
		arr.resize(MAX_ROWS)
		out.append(arr)
	var ids: Array[StringName] = all_ids()
	for i in MAX_ROWS:
		var id: StringName = ids[i] if i < ids.size() else fallback_row
		var r: Dictionary = row(id)
		var gnd: Color = col(r, "ground", Color.WHITE)
		var dst: Color = col(r, "dust", Color.WHITE)
		out[0][i] = Vector4(gnd.r, gnd.g, gnd.b, num(r, "chips", 0.0))
		out[1][i] = Vector4(dst.r, dst.g, dst.b, num(r, "dust_amount", 0.0))
		out[2][i] = Vector4(num(r, "dust_rise", 0.5), num(r, "dust_drift", 1.0),
			num(r, "dust_life", 1.5), num(r, "grain", 1.0))
		out[3][i] = Vector4(num(r, "crack", 1.0), num(r, "crack_style", 0.0),
			num(r, "crack_depth", 0.8), num(r, "crack_life", 6.0))
		out[4][i] = Vector4(num(r, "shard", 1.0), num(r, "shard_style", 0.0),
			num(r, "mark_depth", 0.5), num(r, "mark_life", 6.0))
		out[5][i] = Vector4(num(r, "bounce", 0.2), num(r, "gravity", 1.0),
			num(r, "duration", 2.0), 0.0)
	return out


## Uploads pack_rows() to one material.
func apply_rows_to(mat: ShaderMaterial) -> void:
	var rows: Array[PackedVector4Array] = pack_rows()
	var names: Array[String] = ["tx_surf_a", "tx_surf_b", "tx_surf_c", "tx_surf_d",
		"tx_surf_e", "tx_surf_f"]
	for i in names.size():
		mat.set_shader_parameter(names[i], rows[i])


## Longest `duration` in the table, so a one-shot knows how long it lasts even when the
## next hit is on a different ground than the last one.
func longest_duration() -> float:
	var best: float = 0.5
	for id: StringName in all_ids():
		best = maxf(best, num(row(id), "duration", 2.0))
	return best


## The full row for a ground: TABLE (the fold target's row) merged with `overrides`.
func row(surface: StringName) -> Dictionary:
	var base: Dictionary = TABLE.get(fold(surface), TABLE[fallback_row])
	var out: Dictionary = base.duplicate()
	if overrides.has(surface):
		var ov: Dictionary = overrides[surface]
		for k: Variant in ov.keys():
			out[k] = ov[k]
	return out


func has_surface(surface: StringName) -> bool:
	return TABLE.has(fold(surface)) or overrides.has(surface)


## Every id this resource can describe, shipped plus user-added.
func all_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in IDS:
		out.append(id)
	for k: Variant in overrides.keys():
		var id: StringName = StringName(str(k))
		if not out.has(id):
			out.append(id)
	return out

