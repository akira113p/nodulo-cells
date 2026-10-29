extends RefCounted
## CameraJuice: tremor por trauma (trauma² com ruído suave), zoom de soco amortecido, ângulo
## holandês, olhar para um ponto, hitstop e curva de time scale. Roda em tempo real (o visual não
## congela no hitstop). O GlitchManager soma o resultado na Camera2D depois de todo mundo.

const GMath := preload("res://scripts/glitch/glitch_math.gd")

const MAX_ANGLE := deg_to_rad(3.0)
const FREQ := 24.0
const DECAY := 1.2
const HITSTOP_SCALE := 0.001

var trauma := 0.0
var offset := Vector2.ZERO
var angle := 0.0
var zoom := 1.0
var look := Vector2.ZERO

var _t := 0.0
var _zoom_t := -1.0
var _zoom_a := 0.0
var _zoom_k := 8.0
var _zoom_w := 18.0
var _zoom_base := 1.0
var _zoom_base_goal := 1.0
var _zoom_base_rate := 1.0
var _dutch := 0.0
var _dutch_goal := 0.0
var _dutch_rate := 1.0
var _look_goal := Vector2.ZERO
var _look_rate := 2.0
var _hitstop_left := 0.0
var _slowmo_t := -1.0
var _slowmo_hold := 450.0
var _slowmo_back := 600.0
var _hitch := Vector2.ZERO
var _hitch_left := 0.0
var time_scale := 1.0


func add_trauma(x: float) -> void:
	trauma = clampf(trauma + x, 0.0, 1.0)


func zoom_punch(a: float, k: float, w: float) -> void:
	_zoom_t = 0.0
	_zoom_a = a
	_zoom_k = k
	_zoom_w = w


func zoom_to(z: float, seconds: float) -> void:
	_zoom_base_goal = z
	_zoom_base_rate = 1.0 / maxf(seconds, 0.01)


func dutch(deg: float, seconds: float) -> void:
	_dutch_goal = deg_to_rad(deg)
	_dutch_rate = 1.0 / maxf(seconds, 0.01)


func look_at(off: Vector2, seconds: float) -> void:
	_look_goal = off
	_look_rate = 1.0 / maxf(seconds, 0.01)


func hitstop(ms: float) -> void:
	_hitstop_left = maxf(_hitstop_left, ms / 1000.0)


func slowmo(hold_ms: float, back_ms: float) -> void:
	_slowmo_t = 0.0
	_slowmo_hold = hold_ms
	_slowmo_back = back_ms


func hitch(snap: Vector2, seconds: float) -> void:
	_hitch = snap
	_hitch_left = seconds


func is_slow() -> bool:
	return _hitstop_left > 0.0 or _slowmo_t >= 0.0


func reset() -> void:
	trauma = 0.0
	_zoom_t = -1.0
	_zoom_base = 1.0
	_zoom_base_goal = 1.0
	_dutch = 0.0
	_dutch_goal = 0.0
	look = Vector2.ZERO
	_look_goal = Vector2.ZERO
	_hitstop_left = 0.0
	_slowmo_t = -1.0
	_hitch_left = 0.0
	time_scale = 1.0
	offset = Vector2.ZERO
	angle = 0.0
	zoom = 1.0


## Avança em tempo real. max_px e o limite de rotação vêm do SafetyGovernor.
func update(dt: float, max_px: float, safety) -> void:
	_t += dt
	trauma = maxf(0.0, trauma - DECAY * dt)
	var s := GMath.shake_amount(trauma)
	offset = Vector2(GMath.noise1(11, _t * FREQ), GMath.noise1(23, _t * FREQ)) * max_px * s
	var shake_angle := MAX_ANGLE * s * GMath.noise1(37, _t * FREQ)
	if _hitch_left > 0.0:
		_hitch_left -= dt
		offset += _hitch
	_dutch = lerpf(_dutch, _dutch_goal, minf(1.0, dt * _dutch_rate * 3.0))
	angle = safety.clamp_rotation(_dutch + shake_angle)
	_zoom_base = lerpf(_zoom_base, _zoom_base_goal, minf(1.0, dt * _zoom_base_rate * 3.0))
	zoom = _zoom_base
	if _zoom_t >= 0.0:
		_zoom_t += dt
		zoom *= GMath.zoom_punch(_zoom_t, _zoom_a, _zoom_k, _zoom_w)
		if _zoom_t > 1.5:
			_zoom_t = -1.0
	look = look.lerp(_look_goal, minf(1.0, dt * _look_rate * 3.0))
	# tempo do jogo: hitstop congela, depois a curva de câmera lenta
	if _hitstop_left > 0.0:
		_hitstop_left -= dt
		time_scale = HITSTOP_SCALE
	elif _slowmo_t >= 0.0:
		_slowmo_t += dt * 1000.0
		time_scale = GMath.punch_time_scale(_slowmo_t, _slowmo_hold, _slowmo_back)
		if _slowmo_t > 60.0 + _slowmo_hold + _slowmo_back:
			_slowmo_t = -1.0
			time_scale = 1.0
	else:
		time_scale = 1.0
