extends Node
## A trilha do prédio: uma faixa do Dead Cells por andar (assets/rea/dc_musica, data/musica_andares.json), com crossfade na troca,
## intro + loop no duelo do Colecionador, abafamento (passa-baixa) enquanto o elevador viaja e ducking nos diálogos e desafios.
## A decisão do que tocar é uma função pura (`decidir`) sobre o estado do jogo; o nó só a lê (`_process`) e aplica. Silêncio no
## final do Subsolo, nas lutas do SSF2, na abertura e na batalha, que têm o próprio áudio.

const Barramentos := preload("res://scripts/sistema/barramentos.gd")
const DADOS := "res://data/musica_andares.json"

var game: Node
var ativa := DisplayServer.get_name() != "headless"  # os testes (sem janela) não tocam música sozinha
var dados := {}
var faixa := ""  # nome da faixa tocando ("saguao", "duelo", ...) ou ""
var duck := false
var abafado := false

var _a: AudioStreamPlayer  # o que toca agora
var _b: AudioStreamPlayer  # o que está saindo
var _alvo_db := -80.0
var _duck_atual := 0.0
var _fade_t := 1.0
var _loop_do_duelo: AudioStream = null


func _ready() -> void:
	Barramentos.garantir()
	var d = JSON.parse_string(FileAccess.get_file_as_string(DADOS))
	dados = d if d is Dictionary else {}
	_a = _novo_tocador()
	_b = _novo_tocador()


func _exit_tree() -> void:
	for p in [_a, _b]:
		if p != null:
			p.stop()
			p.stream = null
	_loop_do_duelo = null


func setup(g: Node) -> void:
	game = g


func _novo_tocador() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = Barramentos.MUSICA
	p.volume_db = -80.0
	add_child(p)
	return p


## O que deve tocar dado o estado do jogo. `estado`: sala (id), viajando, dialogo, desafio ("fora", "triagem", "riscos", "duelo",
## "arcade"), luta, notebook, final, abertura. Devolve {faixa, duck, abafar}; faixa "" = silêncio.
static func decidir(estado: Dictionary, faixas: Dictionary) -> Dictionary:
	var mudo := bool(estado.get("final", false)) or bool(estado.get("abertura", false)) or bool(estado.get("luta", false))
	var sala := String(estado.get("sala", ""))
	var base := sala if faixas.has(sala) else ""
	if mudo:
		return {"faixa": "", "duck": false, "abafar": false}
	if String(estado.get("desafio", "fora")) == "duelo":
		return {"faixa": "duelo", "duck": false, "abafar": false}
	var segurar := bool(estado.get("dialogo", false)) or bool(estado.get("notebook", false)) or String(estado.get("desafio", "fora")) != "fora"
	return {"faixa": base, "duck": segurar and not bool(estado.get("viajando", false)), "abafar": bool(estado.get("viajando", false))}


func estado_do_jogo() -> Dictionary:
	if game == null:
		return {}
	var salas: Array = game.config.get("salas", [])
	var sala := String(salas[game.current_room_idx].get("id", "")) if game.current_room_idx < salas.size() else ""
	var sac = game.get("sacrificio")
	var ssf2 = game.get("ssf2_andar")
	var and_ = game.get("andares")
	var win = game.get("win11_andar")
	return {
		"sala": sala,
		"viajando": game.dc_elevator != null and game.dc_elevator.is_traveling(),
		"dialogo": game.dialogue_active or game.quiz_active,
		"desafio": String(and_.estado) if and_ != null else "fora",
		"luta": ssf2 != null and String(ssf2.estado) != "fora",
		"notebook": win != null and String(win.estado) != "fora",
		"final": sac != null and (sac.active() or bool(sac.get("subsolo") != null and sac.subsolo.ativo())),
		"abertura": game.intro_active or (game.battle_mgr != null and game.battle_mgr.is_active) or (game.loki_cutscene != null and game.loki_cutscene.is_active),
	}


func aplicar(d: Dictionary) -> void:
	tocar(String(d.get("faixa", "")))
	duck = bool(d.get("duck", false))
	abafar(bool(d.get("abafar", false)))


## Troca para a faixa `nome` ("" = silêncio) com crossfade. Pedir a que já toca não faz nada.
func tocar(nome: String) -> void:
	if nome == faixa:
		return
	faixa = nome
	# a que saía é cortada; a que tocava passa a sair; a nova entra
	_b.stop()
	var tmp := _b
	_b = _a
	_a = tmp
	_fade_t = 0.0
	_loop_do_duelo = null
	if nome == "":
		_alvo_db = -80.0
		return
	_alvo_db = float(dados.get("volume_db", -13.0))
	var intro: AudioStream = null
	var stream: AudioStream = null
	if nome == "duelo":
		var d: Dictionary = dados.get("duelo", {})
		intro = _carregar(String(d.get("intro", "")), false)
		_loop_do_duelo = _carregar(String(d.get("loop", "")), true)
		stream = intro if intro != null else _loop_do_duelo
	else:
		stream = _carregar(String((dados.get("faixas", {}) as Dictionary).get(nome, "")), true)
	if stream == null:
		faixa = ""
		return
	_a.stream = stream
	_a.volume_db = -80.0
	_a.play()


func abafar(ligado: bool) -> void:
	abafado = ligado
	Barramentos.passa_baixa(ligado)


func _carregar(caminho: String, em_loop: bool) -> AudioStream:
	if caminho == "" or not ResourceLoader.exists(caminho):
		return null
	var s = load(caminho)
	if s is AudioStreamOggVorbis:
		s = (s as AudioStreamOggVorbis).duplicate()
		(s as AudioStreamOggVorbis).loop = em_loop
	return s as AudioStream


func volume_db_atual() -> float:
	return _a.volume_db


func tocando() -> bool:
	return _a.playing


func saindo() -> bool:
	return _b.playing


func _process(delta: float) -> void:
	if game != null and ativa:
		aplicar(decidir(estado_do_jogo(), dados.get("faixas", {})))
	var fade := maxf(float(dados.get("fade", 1.4)), 0.05)
	_fade_t = minf(1.0, _fade_t + delta / fade)
	var duck_alvo := float(dados.get("duck_db", -9.0)) if duck else 0.0
	_duck_atual = move_toward(_duck_atual, duck_alvo, delta * 24.0)
	_a.volume_db = lerpf(-80.0, _alvo_db, _fade_t) + _duck_atual if _alvo_db > -79.0 else lerpf(_a.volume_db, -80.0, _fade_t)
	if _b.playing:
		_b.volume_db = lerpf(_b.volume_db, -80.0, minf(1.0, delta / fade * 3.0))
		if _b.volume_db < -70.0 or _fade_t >= 1.0:
			_b.stop()
	if _alvo_db <= -79.0 and _fade_t >= 1.0:
		_a.stop()
	# o intro do duelo acabou: segue para o loop
	if faixa == "duelo" and _loop_do_duelo != null and not _a.playing and _a.stream != _loop_do_duelo:
		_a.stream = _loop_do_duelo
		_a.play()
