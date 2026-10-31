extends Node
## Sons do Windows 11 (assets/audio/win11, fonte: realmofdarkness.net) tocados por nome, num pool de 6 players.

const RAIZ := "res://assets/audio/win11/"
const NOMES := ["startup", "logon", "default", "notify-email", "notify", "error", "exclamation", "minimize",
		"recycle", "shutdown", "ding", "popup-blocked", "print-complete", "tada"]
const POOL := 6

var _players: Array[AudioStreamPlayer] = []
var _cache := {}
var _proximo := 0


func _ready() -> void:
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		_players.append(p)


func tocar(nome: String) -> void:
	if nome not in NOMES:
		push_warning("Win11Sons: som desconhecido '%s'" % nome)
		return
	if _players.is_empty():
		return
	if not _cache.has(nome):
		_cache[nome] = load(RAIZ + nome + ".mp3")
	var p := _players[_proximo]
	_proximo = (_proximo + 1) % POOL
	p.stream = _cache[nome]
	p.play()


func parar_tudo() -> void:
	for p in _players:
		p.stop()
