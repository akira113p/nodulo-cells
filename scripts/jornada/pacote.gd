extends RefCounted
## O pacote da empresa (data/pacotes/<empresa>.json): vaga, promessas com dono, gatilhos, lei de dados do país e mudanças de versão.
## Sem programar: trocar de pacote troca o treinamento de dados (LGPD no Brasil, RGPD em Portugal), as promessas e os gatilhos que a
## Mesa do RH e o celular usam. O estado (pacote ativo e versão publicada de cada um) é estático e vale para o jogo inteiro; quem grava
## no disco é o scripts/jornada/jornada.gd (só quando o jogo é jogado de verdade).

const DIR := "res://data/pacotes/"
const IDS := ["nodulo_br", "nodulo_pt"]
const PADRAO := "nodulo_br"
const DONOS := ["gestor", "rh", "equipe"]
const QUANDO := ["nao_acontece", "ninguem_falou"]
const PARA := ["estagiario", "gestor"]
const NOMES_QUANDO := {"nao_acontece": "Não acontece", "ninguem_falou": "Ninguém me falou"}

static var ativo_id := PADRAO
static var publicadas := {}  # id do pacote -> versão publicada (sem entrada: a versão base do arquivo)
static var _cache := {}


static func redefinir() -> void:
	ativo_id = PADRAO
	publicadas = {}
	_cache = {}


static func carregar(id: String = "") -> Dictionary:
	var pid := ativo_id if id == "" else id
	if _cache.has(pid):
		return _cache[pid]
	var caminho := DIR + pid + ".json"
	if not FileAccess.file_exists(caminho):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	var r: Dictionary = d if typeof(d) == TYPE_DICTIONARY else {}
	_cache[pid] = r
	return r


static func ativo() -> Dictionary:
	return carregar(ativo_id)


static func escolher(id: String) -> bool:
	if not (id in IDS) or carregar(id).is_empty():
		return false
	ativo_id = id
	return true


static func nome(id: String = "") -> String:
	return String(carregar(id).get("empresa", {}).get("nome", id))


static func pais(id: String = "") -> String:
	return String(carregar(id).get("empresa", {}).get("pais", ""))


static func lei(id: String = "") -> String:
	return String(carregar(id).get("regulacao", {}).get("lei_dados", ""))


static func area(id: String = "") -> String:
	return String(carregar(id).get("vaga", {}).get("area", ""))


static func promessas(id: String = "") -> Array:
	return carregar(id).get("vaga", {}).get("promessas", [])


## A cultura da empresa (valores, rituais, buddy, glossário): opcional no pacote, muda com o país e a empresa sem programar.
static func cultura(id: String = "") -> Dictionary:
	return carregar(id).get("cultura", {})


static func promessa(pid: String, id: String = "") -> Dictionary:
	for p in promessas(id):
		if String(p["id"]) == pid:
			return p
	return {}


static func promessa_do_chamado(chamado: String, id: String = "") -> Dictionary:
	for p in promessas(id):
		if String(p["chamado"]) == chamado:
			return p
	return {}


static func donos(id: String = "") -> Dictionary:
	var r := {}
	for p in promessas(id):
		r[String(p["id"])] = String(p["dono"])
	return r


static func textos(id: String = "") -> Dictionary:
	var r := {}
	for p in promessas(id):
		r[String(p["id"])] = String(p["texto"])
	return r


static func gatilhos(id: String = "") -> Array:
	return carregar(id).get("gatilhos", [])


static func gatilhos_de(pid: String, quando: String, id: String = "") -> Array:
	var r: Array = []
	for g in gatilhos(id):
		if String(g["promessa"]) == pid and String(g["quando"]) == quando:
			r.append(g)
	return r


## O treinamento com as cartas e o título do país no lugar do original (só o que o pacote ativo troca).
static func override_treino(treino_id: String, id: String = "") -> Dictionary:
	return carregar(id).get("regulacao", {}).get("overrides", {}).get(treino_id, {})


static func itens_trocados(id: String = "") -> Array:
	return (carregar(id).get("regulacao", {}).get("overrides", {}) as Dictionary).keys()


## Usado por Regulatoria.carregar(): aplica no dicionário dos treinamentos o override do pacote ativo.
static func aplicar_override(d: Dictionary) -> Dictionary:
	var ov: Dictionary = ativo().get("regulacao", {}).get("overrides", {})
	var t: Dictionary = d.get("treinamentos", {})
	for tid in ov:
		if t.has(tid):
			for k in (ov[tid] as Dictionary):
				t[tid][k] = ov[tid][k]
	return d


static func versao_base(id: String = "") -> String:
	return String(carregar(id).get("empresa", {}).get("versao", "1.0"))


static func versao_publicada(id: String = "") -> String:
	var pid := ativo_id if id == "" else id
	return String(publicadas.get(pid, versao_base(pid)))


static func _versao_num(v: String) -> float:
	var p := v.split(".")
	return float(p[0]) * 1000.0 + (float(p[1]) if p.size() > 1 else 0.0)


## A próxima mudança ainda não publicada (versão maior que a publicada); {} se não há.
static func mudanca_pendente(id: String = "") -> Dictionary:
	var atual := _versao_num(versao_publicada(id))
	var melhor := {}
	for m in carregar(id).get("mudancas", []):
		if _versao_num(String(m["versao"])) > atual:
			if melhor.is_empty() or _versao_num(String(m["versao"])) < _versao_num(String(melhor["versao"])):
				melhor = m
	return melhor


## Publica a próxima mudança: a versão publicada passa a ser a dela. Devolve a mudança ({} se não havia).
static func publicar(id: String = "") -> Dictionary:
	var m := mudanca_pendente(id)
	if not m.is_empty():
		publicadas[ativo_id if id == "" else id] = String(m["versao"])
	return m


## Erros do pacote (lista vazia = válido): campos, tipos, ids que existem nos outros arquivos de dados, cartas coerentes.
static func validar(d: Dictionary) -> Array:
	var e: Array = []
	if d.is_empty():
		return ["pacote vazio ou ilegível"]
	for k in ["empresa", "regulacao", "vaga", "gatilhos", "mudancas"]:
		if not d.has(k):
			e.append("falta o campo " + k)
	if not e.is_empty():
		return e
	var emp: Dictionary = d["empresa"]
	for k in ["nome", "pais", "idioma", "versao", "vigencia"]:
		if String(emp.get(k, "")) == "":
			e.append("empresa.%s vazio" % k)
	var reg: Dictionary = d["regulacao"]
	if not (String(reg.get("lei_dados", "")) in ["LGPD", "RGPD"]):
		e.append("regulacao.lei_dados deve ser LGPD ou RGPD")
	if String(reg.get("canal_etica", "")) == "":
		e.append("regulacao.canal_etica vazio")
	var regs = JSON.parse_string(FileAccess.get_file_as_string("res://data/regulatorias.json"))
	var treinos: Dictionary = regs.get("treinamentos", {}) if typeof(regs) == TYPE_DICTIONARY else {}
	var ov = reg.get("overrides", null)
	if typeof(ov) != TYPE_DICTIONARY:
		e.append("regulacao.overrides deve ser um objeto")
	else:
		for tid in ov:
			if not treinos.has(tid):
				e.append("override de treinamento que não existe: " + String(tid))
				continue
			var o: Dictionary = ov[tid]
			if String(o.get("titulo", "")) == "":
				e.append("override %s sem título" % tid)
			var cartas: Array = o.get("cartas", [])
			if cartas.size() < 3:
				e.append("override %s com poucas cartas" % tid)
			for c in cartas:
				var n: int = (c["opcoes"] as Array).size() if c.has("opcoes") else (treinos[tid].get("opcoes_fixas", []) as Array).size()
				if n < 2 or int(c.get("certa", -1)) < 0 or int(c.get("certa", -1)) >= n or String(c.get("explica", "")).length() < 20 or String(c.get("pergunta", "")) == "":
					e.append("override %s: carta inválida" % tid)
	var cj = JSON.parse_string(FileAccess.get_file_as_string("res://data/conflito.json"))
	var chamados := {}
	if typeof(cj) == TYPE_DICTIONARY:
		for c in cj.get("chamados", []):
			chamados[String(c["id"])] = true
	var ids := {}
	var proms: Array = d["vaga"].get("promessas", [])
	if String(d["vaga"].get("area", "")) == "" or proms.size() < 3:
		e.append("vaga sem área ou com menos de 3 promessas")
	for p in proms:
		var pid := String(p.get("id", ""))
		if pid == "" or ids.has(pid):
			e.append("promessa sem id ou repetida: " + pid)
		ids[pid] = true
		if String(p.get("texto", "")) == "":
			e.append("promessa %s sem texto" % pid)
		if not (String(p.get("dono", "")) in DONOS):
			e.append("promessa %s com dono inválido" % pid)
		if not chamados.has(String(p.get("chamado", ""))):
			e.append("promessa %s aponta para chamado que não existe: %s" % [pid, String(p.get("chamado", ""))])
		if int(p.get("dia", 0)) < 1 or int(p.get("dia", 0)) > 90:
			e.append("promessa %s com dia fora de 1..90" % pid)
	for g in d["gatilhos"]:
		if not ids.has(String(g.get("promessa", ""))):
			e.append("gatilho com promessa que não existe: " + String(g.get("promessa", "")))
		if not (String(g.get("quando", "")) in QUANDO) or not (String(g.get("para", "")) in PARA) or String(g.get("mensagem", "")).length() < 20:
			e.append("gatilho inválido (quando, para ou mensagem): " + String(g.get("promessa", "")))
		if g.has("respostas") and (g["respostas"] as Array).size() > 3:
			e.append("gatilho com mais de 3 respostas rápidas")
		if g.has("retornos") and (g["retornos"] as Array).size() != (g.get("respostas", []) as Array).size():
			e.append("gatilho com retornos que não batem com as respostas")
	for m in d["mudancas"]:
		if _versao_num(String(m.get("versao", "0"))) <= _versao_num(String(emp.get("versao", "1.0"))):
			e.append("mudança com versão que não é maior que a base")
		if (m.get("itens", []) as Array).is_empty() or String(m.get("motivo", "")) == "" or String(m.get("mensagem", "")) == "":
			e.append("mudança sem itens, motivo ou mensagem")
		for it in m.get("itens", []):
			if not treinos.has(String(it)):
				e.append("mudança com item que não existe: " + String(it))
	return e
