extends RefCounted
## O save do jogo, em 3 slots (user://save_1.cfg a save_3.cfg; o antigo user://save.cfg vira o slot 1 na primeira vez): o andar, as missões, os itens e pergaminhos coletados, o nível do computador e o bônus nas lutas, os
## desafios feitos e os andares visitados. Salva sozinho ao concluir missão e ao chegar num andar; carregar põe o estagiário no
## elevador do andar. O final do Subsolo nunca é salvo no meio: se o diretor aprovou mas o Núcleo não foi salvo, a aprovação é desfeita
## ao carregar (o duelo do Colecionador se refaz e o alarme recomeça).

const CAMINHO := "user://save.cfg"  # o save de antes dos slots
const SLOTS := 3
const VERSAO := 1
## O slot em uso e o arquivo dele (o autosave e "Salvar agora" gravam aí); os testes trocam o caminho por um temporário para não tocar o save
## de quem joga.
## O começo do nome dos arquivos dos slots (o gravador de vídeo troca por um de demonstração para não tocar os saves de quem joga).
static var prefixo := "user://save_"
static var slot_atual := 1
static var caminho_atual := "user://save_1.cfg"


static func caminho_do_slot(n: int) -> String:
	return "%s%d.cfg" % [prefixo, clampi(n, 1, SLOTS)]


static func usar_slot(n: int) -> void:
	slot_atual = clampi(n, 1, SLOTS)
	caminho_atual = caminho_do_slot(slot_atual)


## O save de antes dos slots vira o slot 1 (uma vez: não sobrescreve um slot 1 que já exista).
static func migrar_antigo(antigo := CAMINHO, destino := "") -> bool:
	if destino == "":
		destino = caminho_do_slot(1)
	if not FileAccess.file_exists(antigo) or FileAccess.file_exists(destino):
		return false
	var ok := DirAccess.copy_absolute(ProjectSettings.globalize_path(antigo), ProjectSettings.globalize_path(destino)) == OK
	if ok:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(antigo))
	return ok


## O que o cartão do slot mostra: a sala (e o andar), as missões feitas de `total`, e a data ("02/11 12:23").
static func resumo(d: Dictionary, salas: Array, total_missoes: int) -> Dictionary:
	var nome := "Recepção"
	var andar := ""
	for sala in salas:
		if String(sala.get("id", "")) == String(d.get("sala", "")):
			nome = String(sala.get("nome", nome))
			andar = String(sala.get("andar_nome", ""))
	return {"sala": nome, "andar": andar, "missoes": mini((d.get("missoes", []) as Array).size(), total_missoes), "total": total_missoes,
		"quando": formatar_data(String(d.get("quando", "")))}


## "2026-11-02T12:23:38" vira "02/11 12:23" ("" se não for uma data).
static func formatar_data(iso: String) -> String:
	if iso.length() < 16 or iso[10] != "T":
		return ""
	return "%s/%s %s" % [iso.substr(8, 2), iso.substr(5, 2), iso.substr(11, 5)]


static func existe(caminho := "") -> bool:
	return not ler(caminho).is_empty()


## O save lido, ou {} se não existe, está corrompido ou é de outra versão.
static func ler(caminho := "") -> Dictionary:
	if caminho == "":
		caminho = caminho_atual
	var cfg := ConfigFile.new()
	if cfg.load(caminho) != OK:
		return {}
	if not cfg.has_section_key("save", "dados"):
		return {}
	var d = cfg.get_value("save", "dados")
	return d if d is Dictionary and valido(d) else {}


static func valido(d: Dictionary) -> bool:
	return int(d.get("versao", -1)) == VERSAO and d.get("sala") is String and d.get("missoes") is Array and d.get("itens") is Array \
		and d.get("visitados") is Array and d.get("nivel_cpu") is Dictionary and d.get("bonus") is Dictionary and d.get("desafios") is Dictionary


static func gravar(d: Dictionary, caminho := "") -> bool:
	if caminho == "":
		caminho = caminho_atual
	var cfg := ConfigFile.new()
	cfg.set_value("save", "dados", d)
	return cfg.save(caminho) == OK


static func apagar(caminho := "") -> void:
	if caminho == "":
		caminho = caminho_atual
	DirAccess.remove_absolute(ProjectSettings.globalize_path(caminho))


## Uma assinatura curta do que vale salvar: muda quando uma missão conclui, o andar troca ou um item é coletado.
static func assinatura(game: Node) -> String:
	var m: Array = []
	for k in game.completed_missions:
		if bool(game.completed_missions[k]):
			m.append(String(k))
	m.sort()
	var itens: Array = game.collected_items.keys()
	itens.sort()
	return "%d|%s|%s|%d" % [int(game.current_room_idx), ",".join(m), ",".join(itens), int(game.dossies_coletados)]


static func capturar(game: Node) -> Dictionary:
	var salas: Array = game.config.get("salas", [])
	var d := {"versao": VERSAO, "sala": String(salas[game.current_room_idx].get("id", "")) if game.current_room_idx < salas.size() else "saguao",
		"missoes": [], "itens": [], "dossies": int(game.dossies_coletados), "nivel_cpu": {}, "bonus": {}, "desafios": {}, "visitados": [],
		"quando": Time.get_datetime_string_from_system()}
	for k in game.completed_missions:
		if bool(game.completed_missions[k]):
			d["missoes"].append(String(k))
	for k in game.collected_items:
		d["itens"].append(String(k))
	var ssf2 = game.get("ssf2_andar")
	if ssf2 != null:
		d["nivel_cpu"] = (ssf2.nivel_atual as Dictionary).duplicate()
		d["bonus"] = (ssf2.bonus_por_andar as Dictionary).duplicate()
	var and_ = game.get("andares")
	if and_ != null:
		for k in and_.feitos:
			var f: Dictionary = and_.feitos[k]
			d["desafios"][String(k)] = {"bonus": int(f.get("bonus", 0)), "acertos": int(f.get("acertos", 0)), "total": int(f.get("total", 0)), "andar": String(k)}
	var el = game.get("dc_elevator")
	if el != null:
		for k in el._visited:
			d["visitados"].append(int(k))
	return d


## Põe o estado salvo no jogo e leva o estagiário ao elevador do andar.
static func aplicar(game: Node, d: Dictionary) -> void:
	game.completed_missions = {}
	for m in d.get("missoes", []):
		game.completed_missions[String(m)] = true
	if game.completed_missions.has("aprovacao_diretor") and not game.completed_missions.has("nucleo_salvo"):
		game.completed_missions.erase("aprovacao_diretor")
	game.collected_items = {}
	for i in d.get("itens", []):
		game.collected_items[String(i)] = true
	game.dossies_coletados = int(d.get("dossies", 0))
	var ssf2 = game.get("ssf2_andar")
	if ssf2 != null:
		for k in (d.get("nivel_cpu", {}) as Dictionary):
			ssf2.nivel_atual[k] = int(d["nivel_cpu"][k])
		ssf2.bonus_por_andar = (d.get("bonus", {}) as Dictionary).duplicate()
	var and_ = game.get("andares")
	if and_ != null:
		and_.feitos = (d.get("desafios", {}) as Dictionary).duplicate(true)
	var el = game.get("dc_elevator")
	if el != null:
		el._visited = {}
		for k in d.get("visitados", []):
			el._visited[int(k)] = true
	var sala := String(d.get("sala", "saguao"))
	if sala == "datacenter":
		sala = "gabinete"
	var salas: Array = game.config.get("salas", [])
	var idx := 0
	for i in salas.size():
		if String(salas[i].get("id", "")) == sala:
			idx = i
	game.load_room(idx, float(salas[idx].get("elevador_x", 200.0)))


## O menu é o mesmo com ou sem save: "Jogar" abre os slots (scripts/sistema/painel_slots.gd), onde se escolhe jogo novo, continuar ou apagar.
static func itens_do_menu(_tem_save: bool) -> Array:
	return ["Jogar", "Opções", "Metodologia", "Créditos", "Sair"]
