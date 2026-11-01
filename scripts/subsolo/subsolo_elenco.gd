extends RefCounted
## O elenco da homenagem: os personagens principais dos jogos extraídos via REA (2D: tiras de quadros; 3D: modelos .glb
## posados no quadro inicial do clipe do jogo). Cada item: id, nome, jogo, formato ("2d"|"3d"), gesto e os arquivos.

const ELENCO_2D := "res://assets/rea/subsolo_elenco/"
const ULTRAKILL := "res://assets/rea/subsolo_ultrakill/"
const GTA := "res://assets/rea/subsolo_gta/"


static func _json(caminho: String):
	return JSON.parse_string(FileAccess.get_file_as_string(caminho)) if FileAccess.file_exists(caminho) else null


static func carregar() -> Array:
	var r := []
	var d2 = _json(ELENCO_2D + "elenco.json")
	if d2 is Array:
		for it in d2:
			var item: Dictionary = (it as Dictionary).duplicate(true)
			for tipo in item["arquivos"]:
				item["arquivos"][tipo]["arquivo"] = ELENCO_2D + String(item["arquivos"][tipo]["arquivo"])
			r.append(item)
	for pasta in [ULTRAKILL, GTA]:
		var cat = _json(pasta + "catalogo_%s.json" % pasta.trim_suffix("/").get_file().trim_prefix("subsolo_"))
		if cat is Dictionary:
			for id in (cat["personagens"] as Dictionary):
				var p: Dictionary = (cat["personagens"][id] as Dictionary).duplicate(true)
				p["id"] = id
				p["glb"] = pasta + String(p["glb"])
				r.append(p)
	return r


static func por_jogo(jogo: String) -> Array:
	return carregar().filter(func(p): return String(p["jogo"]) == jogo)
