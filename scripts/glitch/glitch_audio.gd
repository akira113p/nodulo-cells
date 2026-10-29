extends Node
## Áudio dos glitches. Durante a cena o bus Master ganha (e perde no fim) passa-baixa, lo-fi
## (bitcrush), delay de repetição (stutter) e um limitador (−1 dB). Velocidade/tom global junta a
## câmera lenta do soco com o "pitch wobble". Sons novos são sintetizados aqui (estática, bipes de
## dados, bipes de erro, pancada grave, sopro reverso) — originais; vidro é o do CJ. Cortes de
## volume com rampa (sem estalo). Modo reduzido: −6 dB, sem stutter nem dropout.

const MASTER := 0
const RATE := 22050
const GLASS := "res://assets/audio/gta_cameo/cj_vidro.wav"

var manager: Node
var _lp: AudioEffectLowPassFilter
var _lofi: AudioEffectDistortion
var _delay: AudioEffectDelay
var _lim: AudioEffectHardLimiter
var _pan: AudioEffectPanner
var _added: Array[AudioEffect] = []
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _sounds := {}
var _base_db := 0.0
var _cut := 20000.0


func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_sounds = {
		"static": _noise(0.5, 0.0),
		"chirp": [_chirp(0.04, 1800.0, 3200.0), _chirp(0.06, 900.0, 2400.0), _chirp(0.03, 2600.0, 1400.0)],
		"error": _beeps([660.0, 440.0], 0.12),
		"sub": _sub(0.9),
		"reverse": _reverse_whoosh(0.32),
	}
	var g = load(GLASS)
	if g is AudioStream:
		_sounds["glass"] = g


func on_start() -> void:
	if not manager.effect_started.is_connected(_on_fx):
		manager.effect_started.connect(_on_fx)
	if not _added.is_empty() or DisplayServer.get_name() == "headless":
		return
	_base_db = AudioServer.get_bus_volume_db(MASTER)
	_lp = AudioEffectLowPassFilter.new()
	_lp.cutoff_hz = 20000.0
	_lofi = AudioEffectDistortion.new()
	_lofi.mode = AudioEffectDistortion.MODE_LOFI
	_lofi.drive = 0.0
	_delay = AudioEffectDelay.new()
	_delay.tap1_active = false
	_delay.tap2_active = false
	_delay.feedback_active = false
	_lim = AudioEffectHardLimiter.new()
	_lim.ceiling_db = -1.0
	_pan = AudioEffectPanner.new()
	for e in [_lp, _lofi, _delay, _pan, _lim]:
		AudioServer.add_bus_effect(MASTER, e)
		_added.append(e)
	_set_enabled()


## Tira os efeitos do Master e devolve volume e velocidade.
func on_stop() -> void:
	for e in _added:
		for i in range(AudioServer.get_bus_effect_count(MASTER) - 1, -1, -1):
			if AudioServer.get_bus_effect(MASTER, i) == e:
				AudioServer.remove_bus_effect(MASTER, i)
	_added.clear()
	if DisplayServer.get_name() != "headless":
		AudioServer.set_bus_volume_db(MASTER, _base_db)
	AudioServer.playback_speed_scale = 1.0
	for p in _players:
		p.stop()


func _set_enabled() -> void:
	for i in AudioServer.get_bus_effect_count(MASTER):
		var e := AudioServer.get_bus_effect(MASTER, i)
		if _added.has(e):
			AudioServer.set_bus_effect_enabled(MASTER, i, true)


func _on_fx(fx: Dictionary) -> void:
	var red := -6.0 if manager.reduced else 0.0
	match String(fx.id):
		"static_burst":
			_play(_sounds.static, float(fx.p.get("db", -20.0)) + red, float(fx.dur))
		"data_chirps":
			var list: Array = _sounds.chirp
			_play(list[int(fx.seed) % list.size()], float(fx.p.get("db", -22.0)) + red)
		"ui_error_beeps":
			_play(_sounds.error, -14.0 + red)
		"sub_impact":
			_play(_sounds.sub, (-12.0 if float(fx.p.get("soft", 0.0)) > 0.5 else -3.0) + red)
		"glass_shatter":
			if _sounds.has("glass"):
				_play(_sounds.glass, -6.0 + red)
		"reverse_snip":
			_play(_sounds.reverse, -14.0 + red)


## Toca um som da cena num dos 8 canais (os outros sistemas usam isto).
func play_stream(stream: AudioStream, db: float, dur := -1.0) -> void:
	_play(stream, db, dur)


func _play(stream: AudioStream, db: float, dur := -1.0) -> void:
	if stream == null or DisplayServer.get_name() == "headless":
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = stream
	p.volume_db = db
	p.play()
	if dur > 0.0:
		get_tree().create_timer(dur, true, false, true).timeout.connect(p.stop)


func tick(dt: float) -> void:
	if _added.is_empty():
		_apply_speed()
		return
	# passa-baixa: o pedido mais grave entre os filter_sweep ativos (o soco pede 500 Hz)
	var want := 20000.0
	for fx in manager.active:
		if fx.id == "filter_sweep":
			want = minf(want, lerpf(20000.0, float(fx.p.get("to_hz", 800.0)), float(fx.amp)))
	# realidade misturada: a música "abafa" um pouco (stems por EQ)
	if manager.amp("reality_stems") > 0.0 or float(manager.post.mix.amt) > 0.0:
		want = minf(want, 6000.0)
	_cut = lerpf(_cut, want, minf(1.0, dt * 8.0))
	_lp.cutoff_hz = _cut
	_lofi.drive = float(manager.param("bitcrush", "drive", 0.0)) * manager.amp("bitcrush")
	var st: float = manager.amp("stutter_repeat")
	_delay.feedback_active = st > 0.0
	if st > 0.0:
		_delay.feedback_delay_ms = float(manager.param("stutter_repeat", "ms", 120.0))
		_delay.feedback_level_db = lerpf(-60.0, -2.0, st)
		_delay.dry = 1.0 - st * 0.7
	else:
		_delay.dry = 1.0
	# stereo chaos: o som passeia de um lado para o outro
	_pan.pan = sin(manager.clock * 5.0) * 0.8 * manager.amp("stereo_chaos")
	# dropout: some em ~5 ms e volta em ~5 ms (o envelope cuida da rampa)
	var drop: float = manager.amp("dropout")
	AudioServer.set_bus_volume_db(MASTER, _base_db + (linear_to_db(maxf(1.0 - drop, 0.0001)) if drop > 0.0 else 0.0))
	_apply_speed()


func _apply_speed() -> void:
	var speed: float = manager.audio_speed if manager.get("audio_speed") != null else 1.0
	var wob: float = manager.amp("pitch_wobble")
	if wob > 0.0:
		var st := float(manager.param("pitch_wobble", "semitones", 2.0)) * sin(manager.clock * 9.0) * wob
		speed *= pow(2.0, st / 12.0)
	AudioServer.playback_speed_scale = clampf(speed, 0.2, 2.0)


# ------------------------------------------------------------------ síntese (original)

func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


func _noise(seconds: float, _tilt: float) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = 31337
	var n := int(seconds * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var prev := 0.0
	for i in n:
		var w := r.randf_range(-1.0, 1.0)
		prev = prev * 0.6 + w * 0.4
		s[i] = prev * 0.8 * minf(1.0, minf(i, n - i) / 110.0)
	return _wav(s)


func _chirp(seconds: float, f0: float, f1: float) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var u := float(i) / n
		var f := lerpf(f0, f1, u)
		ph += TAU * f / RATE
		var mod := sin(ph * 2.01) * 1.5
		s[i] = sin(ph + mod) * 0.5 * sin(PI * u)
	return _wav(s)


func _beeps(freqs: Array, each: float) -> AudioStreamWAV:
	var s := PackedFloat32Array()
	for f in freqs:
		var n := int(each * RATE)
		for i in n:
			var u := float(i) / n
			s.append(signf(sin(TAU * float(f) * i / RATE)) * 0.25 * minf(1.0, minf(u, 1.0 - u) * 20.0))
		for i in int(0.03 * RATE):
			s.append(0.0)
	return _wav(s)


func _sub(seconds: float) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var u := float(i) / n
		ph += TAU * lerpf(62.0, 30.0, u) / RATE
		s[i] = sin(ph) * exp(-u * 4.0) * minf(1.0, i / 60.0) * 0.95
	return _wav(s)


func _reverse_whoosh(seconds: float) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var n := int(seconds * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var u := float(i) / n
		lp += (r.randf_range(-1.0, 1.0) - lp) * lerpf(0.05, 0.6, u)
		s[i] = lp * pow(u, 2.2) * 0.9 * minf(1.0, (n - i) / 40.0)
	return _wav(s)
