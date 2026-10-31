extends RefCounted
## Estado puro dos três puzzles de energia do hub (sem nó, sem tela): `Energia`, `Resfriamento`, `Backups` e o `Hub`
## que junta as três alas. O DcSubsolo liga isto ao mundo (objetos, [E], luzes).


## Disjuntores apertados na ordem certa; errar volta ao início.
class Energia:
	var sequencia: Array
	var _i := 0

	func _init(seq: Array) -> void:
		sequencia = seq

	func apertar(i: int) -> String:
		if resolvido():
			return "completo"
		if i == int(sequencia[_i]):
			_i += 1
			return "completo" if resolvido() else "ok"
		_i = 0
		return "errou"

	func progresso() -> int:
		return _i

	func resolvido() -> bool:
		return _i >= sequencia.size()


## Válvulas abertas formam exatamente o conjunto-alvo.
class Resfriamento:
	var alvo: Array
	var _abertas := {}

	func _init(a: Array) -> void:
		alvo = a.map(func(v): return int(v))

	func alternar(v: int) -> void:
		if _abertas.has(v):
			_abertas.erase(v)
		else:
			_abertas[v] = true

	func abertas() -> Array:
		var r := _abertas.keys()
		r.sort()
		return r

	func resolvido() -> bool:
		var t := alvo.duplicate()
		t.sort()
		return abertas() == t


## Cada módulo vai para a baia de mesmo número; um por vez nas mãos.
class Backups:
	var n: int
	var _carregando := -1
	var _entregues := {}

	func _init(quantos: int) -> void:
		n = quantos

	func pegar(i: int) -> bool:
		if _carregando != -1 or i < 0 or i >= n or _entregues.has(i):
			return false
		_carregando = i
		return true

	func entregar(baia: int) -> String:
		if _carregando == -1:
			return "nada"
		if baia != _carregando:
			_carregando = -1
			return "errado"
		_entregues[baia] = true
		_carregando = -1
		return "completo" if resolvido() else "ok"

	func carregando() -> int:
		return _carregando

	func entregues() -> Array:
		var r := _entregues.keys()
		r.sort()
		return r

	func resolvido() -> bool:
		return _entregues.size() >= n


## As três alas; `registrar` devolve true só na transição para completo.
class Hub:
	const ALAS := ["energia", "resfriamento", "backups"]
	var _ligadas := {}

	func registrar(ala: String) -> bool:
		if ala not in ALAS or _ligadas.has(ala):
			return false
		_ligadas[ala] = true
		return completo()

	func religadas() -> int:
		return _ligadas.size()

	func ligada(ala: String) -> bool:
		return _ligadas.has(ala)

	func completo() -> bool:
		return _ligadas.size() >= ALAS.size()
