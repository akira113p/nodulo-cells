extends RefCounted
## O estado puro das tarefas do Subsolo (sem nó, sem tela): as estações do labirinto, quais já foram feitas e o registro tipo → script.
## O DcSubsolo liga isto ao mundo (estações desenhadas, [E], painel, HUD, saída). Cada tipo é uma mini-tarefa em tarefas/<tipo>.gd.

const CAMINHO := "res://data/subsolo_tarefas.json"
const PASTA := "res://scripts/subsolo/tarefas/"
## O registro tipo → script. Um tipo cujo arquivo ainda não existe continua valendo como id (a estação existe, só não abre painel).
const TIPOS := {
	"cabos": PASTA + "cabos.gd", "cracha": PASTA + "cracha.gd", "backup": PASTA + "backup.gd", "servidor": PASTA + "servidor.gd",
	"filtro": PASTA + "filtro.gd", "antena": PASTA + "antena.gd", "chaves": PASTA + "chaves.gd", "console": PASTA + "console.gd",
}

signal concluida(id: String)
signal completas

## Cada estação: {"id", "tipo", "x", "y", "sala": [coluna, fileira] ou [], "feita"}.
var estacoes: Array = []
var _completas_emitido := false
static var _catalogo := {}


static func catalogo() -> Dictionary:
	if _catalogo.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO))
		_catalogo = j if j is Dictionary else {"regras": {}, "tipos": {}}
	return _catalogo


static func nome(tipo: String) -> String:
	return String(catalogo()["tipos"].get(tipo, {}).get("nome", tipo))


static func dur_min(tipo: String) -> float:
	return float(catalogo()["tipos"].get(tipo, {}).get("dur_min", 10.0))


static func alcance() -> float:
	return float(catalogo()["regras"].get("alcance_px", 70.0))


## true se o script do tipo existe (as mini-tarefas chegam de outro agente, uma por uma).
static func existe_tipo(tipo: String) -> bool:
	return TIPOS.has(tipo) and ResourceLoader.exists(String(TIPOS[tipo]))


## Uma instância nova da mini-tarefa (extends tarefa_base.gd), ou null se o script ainda não existe.
static func criar_instancia(tipo: String) -> RefCounted:
	if not existe_tipo(tipo):
		return null
	return load(String(TIPOS[tipo])).new()


## Letra da coluna e número da fileira ("B2"), ou "" no corredor sem salas.
static func rotulo_sala(sala: Array) -> String:
	if sala.size() < 2:
		return ""
	return "%s%d" % [char(65 + int(sala[0])), int(sala[1]) + 1]


## Monta as estações de uma `area` (a chave "estacoes" do gerador ou do JSON) e sorteia um tipo diferente para cada, determinístico pela `semente`.
func configurar(area: Dictionary, semente: int) -> void:
	estacoes.clear()
	_completas_emitido = false
	var tipos: Array = TIPOS.keys()
	var rng := RandomNumberGenerator.new()
	rng.seed = semente + 31337
	for i in range(tipos.size() - 1, 0, -1):  # embaralha sem repetir (Fisher-Yates)
		var j := rng.randi_range(0, i)
		var tmp = tipos[i]
		tipos[i] = tipos[j]
		tipos[j] = tmp
	var gy := float(area.get("ground_y", 570.0))
	var lista: Array = area.get("estacoes", [])
	for k in mini(lista.size(), tipos.size()):
		var e: Dictionary = lista[k]
		estacoes.append({"id": "t%d" % k, "tipo": String(tipos[k]), "x": float(e["x"]), "y": float(e.get("y", gy)), "sala": e.get("sala", []), "feita": false})


func limpar() -> void:
	estacoes.clear()
	_completas_emitido = false


func total() -> int:
	return estacoes.size()


func feitas() -> int:
	var n := 0
	for e in estacoes:
		if bool(e["feita"]):
			n += 1
	return n


func pendentes() -> Array:
	return estacoes.filter(func(e): return not bool(e["feita"]))


func completo() -> bool:
	return not estacoes.is_empty() and feitas() >= estacoes.size()


func estacao(id: String) -> Dictionary:
	for e in estacoes:
		if String(e["id"]) == id:
			return e
	return {}


## A estação pendente mais perto de `pos` dentro de `alcance` px (só em x, os pés no mesmo piso: |dy| ≤ 40), ou {}.
func perto(pos: Vector2, alcance_px := -1.0) -> Dictionary:
	var lim := alcance_px if alcance_px > 0.0 else alcance()
	var melhor := {}
	var dist := lim
	for e in estacoes:
		if bool(e["feita"]) or absf(float(e["y"]) - pos.y) > 40.0:
			continue
		var d := absf(float(e["x"]) - pos.x)
		if d <= dist:
			dist = d
			melhor = e
	return melhor


## Marca uma estação como feita. Devolve "ok", "completo" (a última; uma vez só), "ja" (repetida) ou "desconhecida".
func concluir(id: String) -> String:
	var e := estacao(id)
	if e.is_empty():
		return "desconhecida"
	if bool(e["feita"]):
		return "ja"
	e["feita"] = true
	concluida.emit(id)
	if completo() and not _completas_emitido:
		_completas_emitido = true
		completas.emit()
		return "completo"
	return "ok"


## Soma dos tempos mínimos das tarefas (o teste de percurso soma isto ao tempo inevitável).
func soma_dur_min() -> float:
	var s := 0.0
	for e in estacoes:
		s += dur_min(String(e["tipo"]))
	return s
