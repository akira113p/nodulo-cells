extends SceneTree

const Layouts := preload("res://scripts/world/dc_layouts.gd")
const VisualProfile := preload("res://scripts/world/dc_visual_profile.gd")

const BASELINE := {
	"saguao": 16,
	"salao": 27,
	"laboratorio": 17,
	"seguranca": 11,
	"crise": 10,
	"gabinete": 13,
	"datacenter": 18,
}
const FLOOR_MATERIALS := {
	"saguao": &"carpet",
	"salao": &"carpet",
	"laboratorio": &"sealed_concrete",
	"seguranca": &"rubber_tile",
	"crise": &"carpet",
	"gabinete": &"executive_carpet",
	"datacenter": &"anti_static",
}
const ROOM_WIDTHS := {
	"saguao": 1280.0,
	"salao": 2800.0,
	"laboratorio": 1800.0,
	"seguranca": 1480.0,
	"crise": 1600.0,
	"gabinete": 1280.0,
	"datacenter": 3360.0,
}

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	expect(Layouts.ROOMS.size() == BASELINE.size(), "existem exatamente os sete layouts do prédio")
	for room_id in BASELINE:
		expect(Layouts.ROOMS.has(room_id), "%s continua no catálogo" % room_id)
		if not Layouts.ROOMS.has(room_id):
			continue
		var room: Dictionary = Layouts.ROOMS[room_id]
		expect(room.has("ambient") and room["ambient"] is Color, "%s preserva cor ambiente" % room_id)
		expect(room.has("lamps") and room["lamps"] is Array, "%s preserva luminárias" % room_id)
		expect(room.has("decor") and room["decor"] is Array, "%s preserva decoração" % room_id)
		expect((room["decor"] as Array).size() >= int(BASELINE[room_id]), "%s não perde decoração" % room_id)
		for d in room["decor"]:
			var x := float(d.get("x", -1.0))
			expect(x >= 0.0 and x <= float(ROOM_WIDTHS[room_id]), "%s mantém decoração dentro da largura (x=%.1f)" % [room_id, x])
			expect(float(d.get("s", 1.0)) > 0.0, "%s não usa escala nula ou negativa" % room_id)
			expect(String(d.get("z", "mid")) in ["back", "mid", "front", "floor"], "%s usa uma camada visual válida" % room_id)
			if String(d.get("at", "floor")) == "floor" and d.has("y"):
				expect(float(d["y"]) >= 36.0, "%s não ancora prop de piso acima do teto" % room_id)

		var profile: Dictionary = VisualProfile.profile(room_id)
		expect(not profile.is_empty(), "%s possui perfil visual" % room_id)
		for key in ["background_tint", "mid_tint", "foreground_tint", "light_tint"]:
			expect(profile.get(key) is Color, "%s possui %s" % [room_id, key])
		expect(float(profile.get("contact_shadow", 0.0)) > 0.0, "%s possui sombra de contato" % room_id)
		expect(float(profile.get("ambient_density", 0.0)) > 0.0, "%s possui densidade ambiente" % room_id)
		expect(VisualProfile.floor_material(room_id) == FLOOR_MATERIALS[room_id], "%s usa material de piso coerente" % room_id)

		var normal: Dictionary = VisualProfile.vfx_budget(room_id, false)
		var reduced: Dictionary = VisualProfile.vfx_budget(room_id, true)
		for key in ["particles", "lights", "decals"]:
			expect(int(normal.get(key, 0)) > 0, "%s tem orçamento normal de %s" % [room_id, key])
			expect(int(reduced.get(key, 0)) > 0, "%s mantém %s essencial no modo reduzido" % [room_id, key])
			expect(int(reduced[key]) < int(normal[key]), "%s reduz %s no modo reduzido" % [room_id, key])

	# Uma chamada nunca pode contaminar as seguintes.
	var copy := VisualProfile.profile("saguao")
	copy["contact_shadow"] = 0.0
	expect(float(VisualProfile.profile("saguao")["contact_shadow"]) > 0.0, "perfil retorna cópia independente")

	if falhas > 0:
		push_error("DC_VISUAL_PROFILE falhou: %d" % falhas)
		quit(1)
		return
	print("DC_VISUAL_PROFILE ok")
	quit(0)


func expect(condition: bool, message: String) -> void:
	if not condition:
		falhas += 1
		push_error("FALHOU: " + message)
