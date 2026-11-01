extends RefCounted
## O elenco da homenagem: os personagens principais dos jogos extraídos via REA (2D: tiras de quadros; 3D: modelos .glb
## posados no quadro inicial do clipe do jogo). Cada item: id, nome, jogo, formato ("2d"|"3d"), gesto e os arquivos.

const ELENCO_2D := "res://assets/rea/subsolo_elenco/"
const ULTRAKILL := "res://assets/rea/subsolo_ultrakill/"
const GTA := "res://assets/rea/subsolo_gta/"
const BILLBOARDS := "res://assets/rea/subsolo_elenco3d/"
## o quadro das tiras 3D tem 1,18x a altura do modelo: o pé fica a 354 px do topo e o corpo ocupa 325 px
const PE_Y_3D := 354.0
const CONTEUDO_H_3D := 325.0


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
	var bill = _json(BILLBOARDS + "catalogo_billboards.json")
	for pasta in [ULTRAKILL, GTA]:
		var cat = _json(pasta + "catalogo_%s.json" % pasta.trim_suffix("/").get_file().trim_prefix("subsolo_"))
		if cat is Dictionary:
			for id in (cat["personagens"] as Dictionary):
				var p: Dictionary = (cat["personagens"][id] as Dictionary).duplicate(true)
				p["id"] = id
				p["glb"] = pasta + String(p["glb"])
				if bill is Dictionary and (bill as Dictionary).has(id):
					# a homenagem 2D usa as tiras renderizadas do próprio modelo (baker_billboards.gd)
					p["arquivos"] = {}
					for tipo in bill[id]["arquivos"]:
						var b: Dictionary = (bill[id]["arquivos"][tipo] as Dictionary).duplicate()
						b["arquivo"] = BILLBOARDS + String(b["arquivo"])
						for k in ["frames", "w", "h"]:
							b[k] = int(b[k])
						p["arquivos"][tipo] = b
					p["pe_y"] = PE_Y_3D
					p["conteudo_h"] = CONTEUDO_H_3D
				r.append(p)
	return r


static func por_jogo(jogo: String) -> Array:
	return carregar().filter(func(p): return String(p["jogo"]) == jogo)
