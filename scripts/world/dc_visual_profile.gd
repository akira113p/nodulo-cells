extends RefCounted
## Direção visual declarativa dos sete andares. Os renderizadores consomem
## estes dados; o perfil nunca altera layout, colisão ou regras de gameplay.

const PROFILES := {
	"saguao": {
		"background_tint": Color("dce7f5"), "mid_tint": Color("fff8ed"),
		"foreground_tint": Color("fff4df"), "light_tint": Color("ffd48d"),
		"contact_shadow": 0.34, "floor_material": &"carpet", "ambient_density": 0.62,
		"budget": {"particles": 44, "lights": 12, "decals": 12},
		"budget_reduced": {"particles": 18, "lights": 5, "decals": 5},
	},
	"salao": {
		"background_tint": Color("d7e5f1"), "mid_tint": Color("eef6f7"),
		"foreground_tint": Color("f8f1df"), "light_tint": Color("ffd28a"),
		"contact_shadow": 0.36, "floor_material": &"carpet", "ambient_density": 0.78,
		"budget": {"particles": 58, "lights": 16, "decals": 16},
		"budget_reduced": {"particles": 24, "lights": 6, "decals": 6},
	},
	"laboratorio": {
		"background_tint": Color("d9ddff"), "mid_tint": Color("e9e4ff"),
		"foreground_tint": Color("f7ebff"), "light_tint": Color("c7d8ff"),
		"contact_shadow": 0.39, "floor_material": &"sealed_concrete", "ambient_density": 0.72,
		"budget": {"particles": 54, "lights": 18, "decals": 14},
		"budget_reduced": {"particles": 22, "lights": 7, "decals": 5},
	},
	"seguranca": {
		"background_tint": Color("c5d7f5"), "mid_tint": Color("d9e8ff"),
		"foreground_tint": Color("edf4ff"), "light_tint": Color("bde8ff"),
		"contact_shadow": 0.42, "floor_material": &"rubber_tile", "ambient_density": 0.52,
		"budget": {"particles": 42, "lights": 14, "decals": 13},
		"budget_reduced": {"particles": 17, "lights": 5, "decals": 5},
	},
	"crise": {
		"background_tint": Color("e1c4ce"), "mid_tint": Color("f0d5d2"),
		"foreground_tint": Color("ffe3d2"), "light_tint": Color("ffb47d"),
		"contact_shadow": 0.43, "floor_material": &"carpet", "ambient_density": 0.61,
		"budget": {"particles": 46, "lights": 16, "decals": 14},
		"budget_reduced": {"particles": 18, "lights": 6, "decals": 5},
	},
	"gabinete": {
		"background_tint": Color("e2ded7"), "mid_tint": Color("f3ead9"),
		"foreground_tint": Color("fff0cc"), "light_tint": Color("ffd36f"),
		"contact_shadow": 0.38, "floor_material": &"executive_carpet", "ambient_density": 0.48,
		"budget": {"particles": 40, "lights": 16, "decals": 12},
		"budget_reduced": {"particles": 16, "lights": 6, "decals": 5},
	},
	"datacenter": {
		"background_tint": Color("b5cad2"), "mid_tint": Color("c9e0e3"),
		"foreground_tint": Color("e1eff0"), "light_tint": Color("a6f1ff"),
		"contact_shadow": 0.48, "floor_material": &"anti_static", "ambient_density": 0.82,
		"budget": {"particles": 64, "lights": 20, "decals": 18},
		"budget_reduced": {"particles": 26, "lights": 8, "decals": 7},
	},
}


static func profile(room_id: String) -> Dictionary:
	var source: Dictionary = PROFILES.get(room_id, PROFILES["saguao"])
	return source.duplicate(true)


static func floor_material(room_id: String) -> StringName:
	return StringName(profile(room_id).get("floor_material", &"carpet"))


static func vfx_budget(room_id: String, reduced: bool) -> Dictionary:
	var p := profile(room_id)
	var key := "budget_reduced" if reduced else "budget"
	return (p.get(key, {}) as Dictionary).duplicate(true)
