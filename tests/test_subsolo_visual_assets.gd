extends SceneTree

const Assets := preload("res://scripts/subsolo/subsolo_assets.gd")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")
const IDS := [
	"wall_panel", "floor_tile", "platform_edge", "support_beam", "pipe_cluster",
	"vent_unit", "server_rack", "glass_panel", "fire_wall_primary",
	"fire_wall_secondary", "fire_embers",
]
const PERFIS := {
	"antecamara": "entrada_tecnica",
	"corredor_racks": "corredor_servidores",
	"poco_a": "poco_carga",
	"hub": "hub_operacoes",
	"fuga": "setor_queimado",
	"poco_b": "resfriamento",
	"final": "transicao_nucleo",
}
## Refeito em 2026-11-06: o hub perdeu `alas` e `puzzles` e a porta dele não pede mais nada; o labirinto ganhou `estacoes` e a porta pede `tarefas_completas`.
const GAMEPLAY_SHA256 := "f9549de409be1047234e144ab98144b0145f2dc1682590265f585f72cd49e522"
const CONGELADO := {
	"antecamara": [1800.0, 720.0, 570.0, Vector2(200, 570), 3, "porta", "corredor_racks"],
	"corredor_racks": [3200.0, 720.0, 570.0, Vector2(150, 570), 7, "porta", "poco_a"],
	"poco_a": [1280.0, 2000.0, 1900.0, Vector2(640, 160), 9, "queda", "hub"],
	"hub": [3200.0, 720.0, 570.0, Vector2(200, 570), 7, "porta", "fuga"],
	"fuga": [3600.0, 720.0, 1200.0, Vector2(150, 570), 10, "porta", "poco_b"],
	"poco_b": [2400.0, 1600.0, 1500.0, Vector2(300, 1500), 16, "porta", "final"],
	"final": [3360.0, 720.0, 570.0, Vector2(170, 570), 0, "", ""],
}

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var assets := Assets.new()
	expect(assets.carregar(), "manifesto normalizado carrega")
	for id in IDS:
		var e: Dictionary = assets.entry(id)
		expect(not e.is_empty(), "entrada %s existe" % id)
		expect(assets.texture(id) is Texture2D, "textura %s carrega" % id)
		expect(int(e.get("w", 0)) > 0 and int(e.get("h", 0)) > 0, "%s tem quadro válido" % id)

	for id in PERFIS:
		var area: Dictionary = Mapa.area(id)
		var visual: Dictionary = assets.perfil(area)
		expect(String(visual.get("perfil", "")) == PERFIS[id], "%s tem identidade visual própria" % id)
		var congelado: Array = CONGELADO[id]
		var spawn: Array = area["spawn"]
		var saida: Dictionary = area.get("saida", {})
		expect(float(area["largura"]) == congelado[0], "%s largura de gameplay congelada" % id)
		expect(float(area["altura"]) == congelado[1], "%s altura de gameplay congelada" % id)
		expect(float(area["ground_y"]) == congelado[2], "%s chão de gameplay congelado" % id)
		expect(Vector2(float(spawn[0]), float(spawn[1])) == congelado[3], "%s spawn congelado" % id)
		expect((area["plataformas"] as Array).size() == congelado[4], "%s plataformas congeladas" % id)
		expect(String(saida.get("tipo", "")) == congelado[5], "%s tipo de saída congelado" % id)
		expect(String(saida.get("para", "")) == congelado[6], "%s destino congelado" % id)

	var bruto = JSON.parse_string(FileAccess.get_file_as_string("res://data/subsolo_mapa.json"))
	var areas_gameplay := []
	for area_original in bruto["areas"]:
		var area_sem_visual: Dictionary = area_original.duplicate(true)
		area_sem_visual.erase("visual")
		areas_gameplay.append(area_sem_visual)
	var snapshot := JSON.stringify({"ordem": bruto["ordem"], "areas": areas_gameplay})
	var gameplay_hash := snapshot.sha256_text()
	expect(gameplay_hash == GAMEPLAY_SHA256, "todos os campos de gameplay permanecem byte-equivalentes")

	if falhas > 0:
		push_error("SUBSOLO_VISUAL_ASSETS falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_VISUAL_ASSETS ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
