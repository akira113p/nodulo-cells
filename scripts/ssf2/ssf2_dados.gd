extends RefCounted
## Dados das lutas do SSF2 (assets/rea/ssf2/luta/, gerados por tools/ssf2/luta_*.py a partir do .tar):
## lutadores, palcos, motor, efeitos/sons comuns e a entrada vazia de um passo. Cada arquivo é lido
## uma vez só (cache estático): as lutas criam lutadores de novo a cada tentativa sem reler o disco.

const SSF2Palco := preload("res://scripts/ssf2/ssf2_palco.gd")
const SSF2Motor := preload("res://scripts/ssf2/ssf2_motor.gd")
const RAIZ := "res://assets/rea/ssf2/luta/"

static var _lutadores := {}
static var _palcos := {}  # nome do palco → SSF2Palco (cache)
static var _comum := {}


static func _json(caminho: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	if not (d is Dictionary):
		push_error("SSF2: JSON inválido: " + caminho)
		return {}
	return d


static func lutador(id: String) -> Dictionary:
	if not _lutadores.has(id):
		_lutadores[id] = _json(RAIZ + id + "/lutador.json")
	return _lutadores[id]


## Palco por nome: "desk" (o original, usado pelos testes), "desk_aereo" (sem a mesa) e "janelas" (área de trabalho).
static func palco_por_nome(nome: String) -> RefCounted:
	if not _palcos.has(nome):
		var caminho := {"desk": RAIZ + "palco_desk.json", "desk_aereo": RAIZ + "palco_desk_aereo.json",
			"janelas": "res://assets/ssf2_janelas/palco_janelas.json"}.get(nome, "") as String
		if caminho == "":
			push_error("SSF2: palco desconhecido: " + nome)
			return null
		_palcos[nome] = SSF2Palco.carregar(caminho)
	return _palcos[nome]


static func palco() -> RefCounted:
	return palco_por_nome("desk")


static func motor() -> Dictionary:
	return SSF2Motor.dados()


static func comum() -> Dictionary:
	if _comum.is_empty():
		_comum = _json(RAIZ + "comum/comum.json")
	return _comum


## Entrada de um passo com tudo solto (contrato do plano: x/y −1, 0 ou 1; *_toque e *_p só no passo em que
## a tecla foi apertada; "ataque"/"especial" seguram o botão — carga do smash e especiais segurados).
static func entrada_vazia() -> Dictionary:
	return {"x": 0, "y": 0, "x_toque": false, "y_toque": false, "pulo": false, "pulo_p": false, "ataque": false,
		"ataque_p": false, "especial": false, "especial_p": false, "escudo": false, "escudo_p": false, "agarrar_p": false,
		"smash": false}
