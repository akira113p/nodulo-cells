extends Node
## Paisagem sonora reativa do Data Center. As camas continuam usando o áudio local;
## o Hit 1 aprovado entra apenas como terceira camada das explosões importantes.

const Limpo := preload("res://scripts/subsolo/subsolo_limpo.gd")
const CAMAS := {
	"maquina": "res://assets/audio/dc_sfx/machine.ogg",
	"eletricidade": "res://assets/rea/subsolo/sons/curto.ogg",
	"fogo": "res://assets/rea/subsolo/sons/fogo_loop.ogg",
}
const EVENTOS := {
	"eletricidade": "res://assets/rea/subsolo/sons/faisca.ogg",
	"impacto_pequeno": "res://assets/rea/subsolo/sons/desabamento.ogg",
	"explosao_pequena": "res://assets/rea/subsolo/sons/explosao.ogg",
	"explosao_grande": "res://assets/rea/subsolo/sons/explosao.ogg",
	"detritos": "res://assets/rea/subsolo/sons/desabamento.ogg",
	"hit_cinematico": "res://assets/audio/dc_sfx/cinematic/hit_1.ogg",
}
const ALVOS := {
	"antecamara": {"maquina": -25.0, "eletricidade": -38.0, "fogo": -80.0},
	"corredor_racks": {"maquina": -16.0, "eletricidade": -23.0, "fogo": -80.0},
	"poco_a": {"maquina": -29.0, "eletricidade": -27.0, "fogo": -80.0},
	"hub": {"maquina": -19.0, "eletricidade": -25.0, "fogo": -80.0},
	"fuga": {"maquina": -27.0, "eletricidade": -20.0, "fogo": -8.0},
	"poco_b": {"maquina": -27.0, "eletricidade": -20.0, "fogo": -44.0},
	"final": {"maquina": -80.0, "eletricidade": -80.0, "fogo": -80.0},
}

var reduzido := false
var _area := ""
var _camas: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _alvos := {"maquina": -80.0, "eletricidade": -80.0, "fogo": -80.0}
var _rng := RandomNumberGenerator.new()
var _proximo_estalo := 4.0


func _ready() -> void:
	_rng.seed = 0xDADA2026
	for id in CAMAS:
		var p := AudioStreamPlayer.new()
		p.name = "DataCenter_%s" % id
		p.volume_db = -80.0
		var stream = load(String(CAMAS[id]))
		if stream is AudioStreamOggVorbis:
			stream = stream.duplicate()
			stream.loop = true
		p.stream = stream
		add_child(p)
		_camas[id] = p
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.name = "DataCenterEvento_%d" % i
		add_child(p)
		_pool.append(p)


func area(id: String) -> void:
	_area = id
	_alvos = (ALVOS.get(id, {"maquina": -80.0, "eletricidade": -80.0, "fogo": -80.0}) as Dictionary).duplicate()
	_proximo_estalo = 2.5 if id == "corredor_racks" else 5.0


func area_atual() -> String:
	return _area


func alvos() -> Dictionary:
	return _alvos.duplicate()


func atualizar(delta: float, perigo := 0.0) -> void:
	var risco := clampf(perigo, 0.0, 1.0)
	for id in _camas:
		var p: AudioStreamPlayer = _camas[id]
		var alvo := float(_alvos.get(id, -80.0))
		if id == "fogo":
			alvo = lerpf(alvo, -4.0, risco)
		elif id == "eletricidade":
			alvo = lerpf(alvo, -12.0, risco * 0.55)
		p.volume_db = move_toward(p.volume_db, alvo, delta * 15.0)
		if alvo > -60.0 and not p.playing and p.stream != null:
			p.play()
		elif alvo <= -60.0 and p.volume_db <= -55.0 and p.playing:
			p.stop()
	if _area in ["corredor_racks", "hub", "poco_a", "poco_b"]:
		_proximo_estalo -= delta
		if _proximo_estalo <= 0.0:
			evento("eletricidade", 0.28)
			var faixa: Array = Limpo.v("faiscas", "estalo_audio", [3.8, 8.0])
			_proximo_estalo = _rng.randf_range(float(faixa[0]), float(faixa[1]))


static func camadas_evento(cue: String) -> int:
	return 3 if cue == "explosao_grande" else (1 if EVENTOS.has(cue) else 0)


func evento(cue: String, forca := 0.5) -> bool:
	var tocou := _tocar_camada(cue, forca, 1.0)
	if tocou and cue == "explosao_grande":
		# Metal/estrutura e o impacto cinematográfico ficam abaixo da explosão principal.
		_tocar_camada("detritos", forca * 0.78, 0.88)
		_tocar_camada("hit_cinematico", forca, 1.0, -3.0, 0.02)
	return tocou


func _tocar_camada(cue: String, forca: float, pitch_base: float, ganho_db := 0.0, variacao_pitch := 0.035) -> bool:
	var caminho := String(EVENTOS.get(cue, ""))
	if caminho == "":
		return false
	var stream = load(caminho)
	if not stream is AudioStream:
		return false
	var p: AudioStreamPlayer = _pool[0]
	for candidato in _pool:
		if not candidato.playing:
			p = candidato
			break
	p.stream = stream
	var intensidade := clampf(forca, 0.0, 1.0)
	p.volume_db = lerpf(-18.0, -4.0, intensidade) + ganho_db - (6.0 if reduzido else 0.0)
	p.pitch_scale = pitch_base + _rng.randf_range(-variacao_pitch, variacao_pitch)
	p.play()
	return true


func parar() -> void:
	_area = ""
	_alvos = {"maquina": -80.0, "eletricidade": -80.0, "fogo": -80.0}
	for p in _camas.values():
		(p as AudioStreamPlayer).stop()
	for p in _pool:
		p.stop()
