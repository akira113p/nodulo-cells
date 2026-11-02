extends Node
## O som da viagem do elevador por cima dos efeitos do Dead Cells que o dc_sfx já toca (partida, laço, parada, sino): um zumbido de motor
## (grave com harmônicos até 700 Hz, para ter presença até em caixa de notebook) cujo tom sobe com a velocidade, um "tranco" na arrancada, uma
## batida de metal e um "whoosh" a cada andar que passa, um rangido de freio no fim, um "clunk" na parada e um acorde de chegada. Os sons são
## sintetizados aqui (originais, sem arquivo): as funções `hum`, `tranco`, `clank`, `whoosh`, `freio`, `clunk` e `acorde` devolvem
## AudioStreamWAV de 22050 Hz, mono, com pico menor que 0,9. Tudo toca no bus Efeitos; em "Reduzir efeitos" fica 3 dB
## mais baixo. O elevador_vfx.gd cria este nó e chama `tocar` e `zumbido`.

const Barramentos := preload("res://scripts/sistema/barramentos.gd")
const TAXA := 22050

var _humm: AudioStreamPlayer
var _vozes: Array[AudioStreamPlayer] = []
var _sons := {}
var tocados: Array = []  ## nomes dos sons tocados (os testes olham)


func _ready() -> void:
	_sons = {"tranco": tranco(), "clank": clank(), "whoosh": whoosh(), "freio": freio(), "clunk": clunk(), "acorde": acorde()}
	_humm = AudioStreamPlayer.new()
	_humm.bus = Barramentos.EFEITOS
	_humm.stream = hum()
	_humm.volume_db = -80.0
	add_child(_humm)
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.bus = Barramentos.EFEITOS
		add_child(p)
		_vozes.append(p)


## Toca um dos sons de uma vez só (`db` em relação ao volume que ele já tem).
func tocar(nome: String, db := 0.0) -> void:
	tocados.append(nome)
	if DisplayServer.get_name() == "headless" or not _sons.has(nome):
		return
	for p in _vozes:
		if not p.playing:
			p.stream = _sons[nome]
			p.volume_db = db + randf_range(-1.5, 1.0)
			p.pitch_scale = randf_range(0.92, 1.08)
			p.play()
			return


## O zumbido: `velocidade` de 0 a 1 liga e sobe o tom; 0 desliga.
func zumbido(velocidade: float, reduzido: bool) -> void:
	var v := clampf(velocidade, 0.0, 1.0)
	if DisplayServer.get_name() == "headless":
		return
	if v <= 0.01:
		if _humm.playing:
			_humm.stop()
		return
	if not _humm.playing:
		_humm.play()
	_humm.pitch_scale = 0.8 + 1.0 * v
	_humm.volume_db = lerpf(-20.0, -8.0, v) - (3.0 if reduzido else 0.0)


# --- síntese ------------------------------------------------------------------------------------------------

static func _wav(amostras: PackedFloat32Array, repetir := false) -> AudioStreamWAV:
	var pico := 0.0001
	for a in amostras:
		pico = maxf(pico, absf(a))
	var ganho := 0.85 / pico
	var dados := PackedByteArray()
	dados.resize(amostras.size() * 2)
	for i in amostras.size():
		dados.encode_s16(i * 2, int(clampf(amostras[i] * ganho, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = TAXA
	w.stereo = false
	w.data = dados
	if repetir:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = amostras.size()
	return w


static func _ruido(rng: RandomNumberGenerator) -> float:
	return rng.randf() * 2.0 - 1.0


## Zumbido de motor de 1 s em laço: 70 Hz com harmônicos (140, 210, 350 e 700 Hz, ciclos inteiros, então o laço não estala), um sub de
## 35 Hz e um fio de ruído. Os harmônicos médios são o que se ouve em alto-falante pequeno.
static func hum() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var s := PackedFloat32Array()
	s.resize(TAXA)
	for i in TAXA:
		var t := float(i) / float(TAXA)
		s[i] = 0.45 * sin(TAU * 70.0 * t) + 0.4 * sin(TAU * 140.0 * t) + 0.3 * sin(TAU * 210.0 * t) + 0.22 * sin(TAU * 350.0 * t) + 0.12 * sin(TAU * 700.0 * t) \
			+ 0.3 * sin(TAU * 35.0 * t) + 0.05 * _ruido(rng)
	return _wav(s, true)


## Arrancada: pancada grave que cai de 110 para 38 Hz e um estalo de metal no começo.
static func tranco() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var n := int(0.45 * TAXA)
	var s := PackedFloat32Array()
	s.resize(n)
	var fase := 0.0
	var antes := 0.0
	for i in n:
		var t := float(i) / float(TAXA)
		fase += TAU * lerpf(110.0, 38.0, clampf(t / 0.3, 0.0, 1.0)) / float(TAXA)
		var r := _ruido(rng)
		s[i] = sin(fase) * exp(-t / 0.12) + (r - antes) * 0.5 * exp(-t / 0.03)
		antes = r
	return _wav(s)


## Uma batida de metal (o estagiário passando por um andar): dois tons que morrem rápido e um clique.
static func clank() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var n := int(0.14 * TAXA)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / float(TAXA)
		s[i] = (sin(TAU * 820.0 * t) + 0.7 * sin(TAU * 1370.0 * t)) * exp(-t / 0.025) * 0.6 + _ruido(rng) * exp(-t / 0.004) * 0.5
	return _wav(s)


## Freio: ruído agudo e um guincho que cai de 2600 para 1400 Hz, subindo e descendo em 0,7 s.
static func freio() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 14
	var n := int(0.7 * TAXA)
	var s := PackedFloat32Array()
	s.resize(n)
	var fase := 0.0
	var antes := 0.0
	for i in n:
		var t := float(i) / float(TAXA)
		var env := sin(PI * clampf(t / 0.7, 0.0, 1.0))
		fase += TAU * (lerpf(2600.0, 1400.0, t / 0.7) + 40.0 * sin(TAU * 18.0 * t)) / float(TAXA)
		var r := _ruido(rng)
		s[i] = ((r - antes) * 0.35 + sin(fase) * 0.3) * env
		antes = r
	return _wav(s)


## "Whoosh" de um andar passando: ruído por um passa-baixa que abre de 300 a 3000 Hz e fecha de novo, em 0,4 s.
static func whoosh() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 15
	var n := int(0.4 * TAXA)
	var s := PackedFloat32Array()
	s.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / float(n)
		var corte := lerpf(300.0, 3000.0, sin(PI * t))
		var a := clampf(TAU * corte / float(TAXA), 0.0, 1.0)
		y += a * (_ruido(rng) - y)
		s[i] = y * sin(PI * t)
	return _wav(s)


## Parada: pancada seca que cai de 90 para 45 Hz em 0,25 s, com um clique de metal.
static func clunk() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 16
	var n := int(0.3 * TAXA)
	var s := PackedFloat32Array()
	s.resize(n)
	var fase := 0.0
	for i in n:
		var t := float(i) / float(TAXA)
		fase += TAU * lerpf(90.0, 45.0, clampf(t / 0.25, 0.0, 1.0)) / float(TAXA)
		s[i] = sin(fase) * exp(-t / 0.09) + _ruido(rng) * exp(-t / 0.006) * 0.6 + sin(TAU * 600.0 * t) * exp(-t / 0.03) * 0.3
	return _wav(s)


## Acorde da chegada: três sinos em tríade maior (1047, 1319 e 1568 Hz) com um parcial agudo em cada, entrando com 60 ms de diferença.
static func acorde() -> AudioStreamWAV:
	var n := int(1.8 * TAXA)
	var s := PackedFloat32Array()
	s.resize(n)
	var notas := [1047.0, 1319.0, 1568.0]
	for k in notas.size():
		var f: float = notas[k]
		var ini := int(float(k) * 0.06 * float(TAXA))
		for i in range(ini, n):
			var t := float(i - ini) / float(TAXA)
			var ataque := minf(1.0, t / 0.004)
			s[i] += ataque * (0.4 * sin(TAU * f * t) * exp(-t / 0.7) + 0.15 * sin(TAU * f * 2.0 * t) * exp(-t / 0.3))
	return _wav(s)
