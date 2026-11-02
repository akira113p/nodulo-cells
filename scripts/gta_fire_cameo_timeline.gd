class_name GtaFireCameoTimeline
extends RefCounted
## Coreografia da participação do CJ, em segundos de cena (DURATION = o áudio fornecido).
## Tudo com animações originais do ped.ifp do GTA SA, e o CJ anda no cenário exatamente o
## que cada animação anda (curvas de avanço salvas em cj_animations.json), então o pé
## não desliza:
##   0.00  gritos e fogo ainda atrás da porta de emergência (a câmera está no estagiário)
##   0.85  a porta abre de uma vez e o CJ sai em chamas: sprint_panic
##   0.85+ voltas em desespero pela recepção, num oval: pela linha dos NPCs para a esquerda,
##         curva vindo para a frente da cena (de cara para a câmera, gritando), volta pela
##         frente para a direita, curva para o fundo e de novo; passa por todo mundo, o fogo
##         só cresce (fire_med -> fire_large) e o piso fica com as pegadas queimadas
##   6.66  na segunda volta ele vê a janela, embica para ela e pega impulso: JUMP_launch_R
##   6.86  se joga no ar como no pulo correndo do jogo: JUMP_glide (câmera lenta no voo)
##   7.28  o vidro estoura; lá fora ele cai se debatendo: FALL_fall, recortado pela moldura,
##         e aparece o "RESPEITO +"
##   ~8.1  fora de quadro; a recepção reage até o áudio acabar

const ANIM_INFO_PATH := "res://assets/models/gta_cameo/cj_animations.json"
const WORLD_WIDTH := 11.1
const ACTOR_SCALE := 0.84
const SPRINT_RATE := 0.834
## profundidade -> metros no palco 3D (z = -profundidade * DEPTH_TO_Z)
const DEPTH_TO_Z := 2.0

const ENTRY_START := 0.85
const CROSSING_START := 0.85
const DOOR_OPEN_START := 0.55
const DOOR_OPEN_END := 1.6
const START_X := 0.965
## o oval das voltas: x normalizado na recepção; profundidade 0 = linha dos NPCs, negativa =
## frente da cena (mais perto da câmera), positiva = fundo, até a parede da janela
const LANE_LEFT := 0.33
const LANE_RIGHT := 0.73
## a curva da esquerda é mais aberta: passa na frente do balcão da recepção (não por dentro dele)
const TURN_RX_LEFT := 0.11
const TURN_RX_RIGHT := 0.08
const NEAR_DEPTH := -0.28
const ARC_STEPS := 24
const HALF_ARC := 12
## fim da última reta pela frente, de onde ele embica para a janela
const RUNUP_X := 0.36
## o pulo: impulso no chão, voo e o vidro
const TAKEOFF_POINT := Vector2(0.455, 0.0)
const LAUNCH_START := 6.66
const LAUNCH_LENGTH := 0.2
const TAKEOFF := LAUNCH_START + LAUNCH_LENGTH
const FLIGHT_TIME := 0.42
const GLASS_HIT := TAKEOFF + FLIGHT_TIME
const FALL_START := GLASS_HIT + 0.1
const ACTOR_EXIT_END := GLASS_HIT + 0.85
## meio da janela da recepção (420..820 px de 1280) e a janela em px do mundo 2D
const WINDOW_X := 0.484
const WINDOW_RECT := Rect2(420.0, 84.0, 400.0, 348.0)
const GLASS_DEPTH := 0.62
const LEAP_SLOWMO_START := TAKEOFF + 0.06
const LEAP_SLOWMO_END := GLASS_HIT + 0.3
const SLOWMO_SCALE := 0.38
## salto balístico (m/s² e segundos até o ponto mais alto): passa o peitoril no vidro
const JUMP_G := 9.6
const JUMP_APEX := 0.47
const DURATION := 10.37
const NPC_REACTION_START := 1.0
const NPC_REACTION_END := 9.0
const LETTERBOX_FULL_TIME := 1.45
## duas pisadas por ciclo do sprint_panic (0,6 s no ritmo original)
const STEP_IMPACT_PERIOD := 0.3 / SPRINT_RATE
## "RESPEITO +" (paródia do aviso de status do GTA) logo depois do vidro
const RESPECT_START := GLASS_HIT + 0.3
const RESPECT_END := RESPECT_START + 2.6
## inclinação máxima do corpo nas curvas (rad)
const MAX_LEAN := 0.16


class State extends RefCounted:
	var time := 0.0
	var phase: StringName = &"offscreen_audio"
	var clip: StringName = &""
	var clip_time := 0.0
	var actor_x := 1.18
	var visible := false
	## correndo no chão (pegadas, brasas e passos)
	var running := false
	var fire_strength := 0.0
	var smoke := 0.0
	var closeup_amount := 0.0
	var letterbox_amount := 0.0
	var step_impact := 0.0
	## inclinação para dentro das curvas (rad, positivo = para a esquerda dele)
	var actor_tilt := 0.0
	var actor_lift := 0.0
	## para onde ele olha (graus; 90 = esquerda, -90 = direita, 0 = de costas, para a janela,
	## 180 = de frente para a câmera)
	var actor_yaw := 90.0
	## 0 = linha dos NPCs, negativo = frente da cena, 0,62 = vidro, 1 = do lado de fora
	var actor_depth := 0.0
	## altura do salto (m)
	var actor_rise := 0.0
	## depois de atravessar o vidro ele só aparece dentro da janela
	var window_clip := false
	var fire_accent := 0.0
	var camera_focus_x := 0.5
	var focus_blend := 0.0
	var camera_zoom := 0.0
	var camera_impulse := 0.0
	var time_scale := 1.0
	var reaction_hold := 0.0
	## 0..1: o "RESPEITO +" na tela
	var respect := 0.0
	var offscreen_audio := true
	var entry_flash := false
	var door_open := false
	var npc_reacting := false
	var complete := false
	var just_completed := false


static var _curves: Dictionary = {}
## o caminho das voltas: pontos (x normalizado, profundidade) e metros acumulados
static var _path_pts := PackedVector2Array()
static var _path_acc := PackedFloat32Array()
## instantes em que ele passa pela ponta de cada curva do oval
static var _turn_times: Array[float] = []
## corrige a soma das passadas para fechar o caminho exato (fica em ~1: o pé não desliza)
static var run_scale := 1.0

var elapsed := 0.0
var _completion_reported := false


func reset() -> void:
	elapsed = 0.0
	_completion_reported = false


func advance(delta: float) -> State:
	var was_complete := is_complete()
	elapsed = clampf(elapsed + maxf(delta, 0.0), 0.0, DURATION)
	var state := sample(elapsed)
	state.just_completed = not was_complete and state.complete and not _completion_reported
	if state.just_completed:
		_completion_reported = true
	return state


func is_complete() -> bool:
	return elapsed >= DURATION


## Fator de tempo real (câmera lenta no salto pela janela).
static func time_scale_at(t: float) -> float:
	if t <= LEAP_SLOWMO_START or t >= LEAP_SLOWMO_END:
		return 1.0
	var k := minf(smoothstep(LEAP_SLOWMO_START, LEAP_SLOWMO_START + 0.08, t), 1.0 - smoothstep(LEAP_SLOWMO_END - 0.1, LEAP_SLOWMO_END, t))
	return lerpf(1.0, SLOWMO_SCALE, k)


func sample(time_seconds: float) -> State:
	var s := State.new()
	var t := clampf(time_seconds, 0.0, DURATION)
	s.time = t
	s.phase = _phase_at(t)
	_clip_at(t, s)
	var p := position_at(t)
	s.actor_x = p.x
	s.actor_depth = p.y
	s.actor_rise = p.z
	s.actor_yaw = yaw_at(t)
	s.actor_tilt = _lean_at(t)
	s.actor_lift = 0.0
	s.visible = t >= ENTRY_START and t < ACTOR_EXIT_END
	s.running = t >= ENTRY_START and t < LAUNCH_START
	s.fire_strength = _fire_at(t)
	s.smoke = _smoke_at(t)
	s.fire_accent = clampf((s.fire_strength - 1.0) / 1.3, 0.0, 1.0)
	s.closeup_amount = _closeup_at(t)
	s.letterbox_amount = _letterbox_at(t)
	s.step_impact = _step_impact_at(t)
	s.window_clip = t >= GLASS_HIT - 0.03 and t < ACTOR_EXIT_END
	s.camera_focus_x = _camera_focus_x_at(t, s.actor_x)
	s.focus_blend = _focus_blend_at(t)
	s.camera_zoom = _camera_zoom_at(t)
	s.camera_impulse = _camera_impulse_at(t)
	s.time_scale = time_scale_at(t)
	s.reaction_hold = _reaction_hold_at(t)
	s.respect = _respect_at(t)
	s.offscreen_audio = t < ENTRY_START or t >= ACTOR_EXIT_END
	s.entry_flash = t >= DOOR_OPEN_START and t < ENTRY_START + 0.25
	s.door_open = t >= DOOR_OPEN_START and t < DOOR_OPEN_END
	s.npc_reacting = t >= NPC_REACTION_START and t < NPC_REACTION_END
	s.complete = t >= DURATION
	return s


func _phase_at(t: float) -> StringName:
	if t < ENTRY_START:
		return &"offscreen_audio"
	if t < ENTRY_START + 0.2:
		return &"entry"
	if t < LAUNCH_START:
		return &"laps"
	if t < TAKEOFF:
		return &"window_launch"
	if t < ACTOR_EXIT_END:
		return &"window_leap"
	if t < DURATION:
		return &"offscreen_audio"
	return &"complete"


## Animação original e o instante dela em cada momento da cena.
func _clip_at(t: float, s: State) -> void:
	if t < LAUNCH_START:
		s.clip = &"sprint_panic"
		s.clip_time = maxf(t - ENTRY_START, 0.0) * SPRINT_RATE
	elif t < TAKEOFF:
		# o impulso do pulo correndo do jogo, ainda com o pé no chão
		s.clip = &"JUMP_launch_R"
		s.clip_time = t - LAUNCH_START
	elif t < FALL_START:
		# no ar, o corpo esticado do pulo até atravessar o vidro
		s.clip = &"JUMP_glide"
		s.clip_time = t - TAKEOFF
	else:
		# do lado de fora: a queda original do CJ, braços e pernas se debatendo
		s.clip = &"FALL_fall"
		s.clip_time = t - FALL_START


static func _curve(clip: String) -> Array:
	if _curves.is_empty():
		var f := FileAccess.open(ANIM_INFO_PATH, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY:
				for name in parsed.get("animations", {}):
					# avanço acumulado: o recuo de poucos centímetros no fim de algumas animações
					# (o corpo se acomodando) faria o CJ tremer para trás na tela
					var curve: Array = parsed["animations"][name].get("root_forward_curve", [])
					var top := -INF
					var mono: Array = []
					for v in curve:
						top = maxf(top, float(v))
						mono.append(top)
					_curves[name] = mono
	return _curves.get(clip, [])


## Metros andados pela animação original até clip_time (laços acumulam).
static func forward_m(clip: String, clip_time: float, loops := false) -> float:
	var curve := _curve(clip)
	if curve.size() < 2:
		return 0.0
	var length := float(curve.size() - 1)
	var frames := maxf(clip_time, 0.0) * 30.0
	var total := float(curve[curve.size() - 1])
	var laps := 0.0
	if loops and frames > length:
		laps = floorf(frames / length)
		frames = fmod(frames, length)
	frames = minf(frames, length)
	var i := int(floor(frames))
	var j := mini(i + 1, curve.size() - 1)
	return laps * total + lerpf(float(curve[i]), float(curve[j]), frames - float(i))


# ------------------------------------------------------------------ o caminho das voltas

## Passo (x normalizado, profundidade) em metros no palco.
static func _meters(v: Vector2) -> Vector2:
	return Vector2(v.x * WORLD_WIDTH, -v.y * DEPTH_TO_Z)


static func _line(pts: PackedVector2Array, to: Vector2, steps: int) -> void:
	var from := pts[pts.size() - 1]
	for i in range(1, steps + 1):
		pts.append(from.lerp(to, float(i) / float(steps)))


## Meia-volta: meia elipse em volta de center (x com raio rx, profundidade com rd).
static func _arc(pts: PackedVector2Array, center: Vector2, rx: float, rd: float, from_deg: float, to_deg: float) -> void:
	for i in range(1, ARC_STEPS + 1):
		var a := deg_to_rad(lerpf(from_deg, to_deg, float(i) / float(ARC_STEPS)))
		pts.append(center + Vector2(cos(a) * rx, sin(a) * rd))


static func _build_path() -> void:
	if not _path_pts.is_empty():
		return
	var pts := PackedVector2Array([Vector2(START_X, 0.0)])
	var mid := NEAR_DEPTH * 0.5
	var rd := absf(mid)
	var turn_idx: Array[int] = []
	# 1ª volta: pela linha dos NPCs para a esquerda, curva para a frente e volta pela frente
	_line(pts, Vector2(LANE_LEFT, 0.0), 40)
	turn_idx.append(pts.size() - 1 + HALF_ARC)
	_arc(pts, Vector2(LANE_LEFT, mid), TURN_RX_LEFT, rd, 90.0, 270.0)
	_line(pts, Vector2(LANE_RIGHT, NEAR_DEPTH), 30)
	turn_idx.append(pts.size() - 1 + HALF_ARC)
	_arc(pts, Vector2(LANE_RIGHT, mid), TURN_RX_RIGHT, rd, -90.0, 90.0)
	# 2ª volta
	_line(pts, Vector2(LANE_LEFT, 0.0), 30)
	turn_idx.append(pts.size() - 1 + HALF_ARC)
	_arc(pts, Vector2(LANE_LEFT, mid), TURN_RX_LEFT, rd, 90.0, 270.0)
	_line(pts, Vector2(RUNUP_X, NEAR_DEPTH), 4)
	# embica para a janela: a curva termina no rumo do voo (do impulso ao meio do vidro)
	var glass := Vector2(WINDOW_X, GLASS_DEPTH)
	var back := (TAKEOFF_POINT.y - NEAR_DEPTH) / (GLASS_DEPTH - TAKEOFF_POINT.y)
	var ctrl := TAKEOFF_POINT - (glass - TAKEOFF_POINT) * back
	var p0 := pts[pts.size() - 1]
	for i in range(1, 25):
		var u := float(i) / 24.0
		pts.append(p0.lerp(ctrl, u).lerp(ctrl.lerp(TAKEOFF_POINT, u), u))
	var acc := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		acc.append(acc[i - 1] + _meters(pts[i] - pts[i - 1]).length())
	_path_pts = pts
	_path_acc = acc
	var sprint_total := _sprint_m(LAUNCH_START)
	run_scale = (path_length() - _launch_m()) / sprint_total if sprint_total > 0.0 else 1.0
	_turn_times.clear()
	for i in turn_idx:
		_turn_times.append(time_at_m(acc[i]))


static func path_length() -> float:
	_build_path()
	return _path_acc[_path_acc.size() - 1]


static func _launch_m() -> float:
	return forward_m("JUMP_launch_R", LAUNCH_LENGTH) * ACTOR_SCALE


static func _sprint_m(t: float) -> float:
	return forward_m("sprint_panic", maxf(t - ENTRY_START, 0.0) * SPRINT_RATE, true) * ACTOR_SCALE


## Metros do caminho percorridos até t: as passadas do sprint_panic e, no fim, o impulso.
static func path_m_at(t: float) -> float:
	_build_path()
	if t < LAUNCH_START:
		return _sprint_m(t) * run_scale
	var run_total := path_length() - _launch_m()
	return minf(run_total + forward_m("JUMP_launch_R", minf(t - LAUNCH_START, LAUNCH_LENGTH)) * ACTOR_SCALE, path_length())


static func time_at_m(m: float) -> float:
	var lo := ENTRY_START
	var hi := TAKEOFF
	for i in 40:
		var mid := (lo + hi) * 0.5
		if path_m_at(mid) < m:
			lo = mid
		else:
			hi = mid
	return hi


## Instante em que ele passa pela ponta da curva i do oval (0 = 1ª curva, na esquerda).
static func turn_time(i: int) -> float:
	_build_path()
	return _turn_times[i] if i < _turn_times.size() else ENTRY_START


static func _point_at_m(m: float) -> Vector2:
	var n := _path_acc.size()
	if m <= 0.0:
		return _path_pts[0]
	if m >= _path_acc[n - 1]:
		return _path_pts[n - 1]
	var i := clampi(_path_acc.bsearch(m), 1, n - 1)
	var span := _path_acc[i] - _path_acc[i - 1]
	var u := (m - _path_acc[i - 1]) / span if span > 0.0 else 0.0
	return _path_pts[i - 1].lerp(_path_pts[i], u)


## Rumo do corpo (graus) numa direção (x normalizado, profundidade).
static func _yaw_of(d: Vector2) -> float:
	return rad_to_deg(atan2(-d.x * WORLD_WIDTH, d.y * DEPTH_TO_Z))


static func _yaw_at_m(m: float) -> float:
	var total := path_length()
	var a := _point_at_m(clampf(m - 0.05, 0.0, total - 0.1))
	var b := _point_at_m(clampf(m + 0.05, 0.1, total))
	return _yaw_of(b - a)


static func _flight_yaw() -> float:
	return _yaw_of(Vector2(WINDOW_X, GLASS_DEPTH) - TAKEOFF_POINT)


## Onde ele está em t: (x normalizado, profundidade, altura do salto em m).
static func position_at(t: float) -> Vector3:
	_build_path()
	if t < ENTRY_START:
		return Vector3(START_X, 0.0, 0.0)
	if t < TAKEOFF:
		var p := _point_at_m(path_m_at(t))
		return Vector3(p.x, p.y, 0.0)
	var rise := _rise_at(t)
	if t < GLASS_HIT:
		var f := TAKEOFF_POINT.lerp(Vector2(WINDOW_X, GLASS_DEPTH), (t - TAKEOFF) / FLIGHT_TIME)
		return Vector3(f.x, f.y, rise)
	return Vector3(WINDOW_X + 0.012 * smoothstep(GLASS_HIT, ACTOR_EXIT_END, t),
		lerpf(GLASS_DEPTH, 1.0, smoothstep(GLASS_HIT, ACTOR_EXIT_END - 0.2, t)), rise)


static func yaw_at(t: float) -> float:
	if t < ENTRY_START:
		return 90.0
	if t < TAKEOFF:
		return _yaw_at_m(path_m_at(t))
	# no ar ele vai de frente para a janela; lá fora cai de costas para a câmera
	return lerpf(_flight_yaw(), -6.0, smoothstep(GLASS_HIT - 0.1, GLASS_HIT + 0.3, t))


## Inclina para dentro das curvas, como quem corre desesperado fazendo a volta.
static func _lean_at(t: float) -> float:
	if t < ENTRY_START or t >= TAKEOFF:
		return 0.0
	var m := path_m_at(t)
	var turn := wrapf(_yaw_at_m(m + 0.35) - _yaw_at_m(m - 0.35), -180.0, 180.0) / 0.7
	var lean := clampf(turn * 0.003, -MAX_LEAN, MAX_LEAN)
	return lean * (1.0 - smoothstep(LAUNCH_START - 0.1, TAKEOFF, t))


## Arco balístico do salto: decola correndo, passa o peitoril no vidro e cai lá fora.
static func _rise_at(t: float) -> float:
	if t < TAKEOFF:
		return 0.0
	var a := t - TAKEOFF
	return JUMP_G * JUMP_APEX * a - 0.5 * JUMP_G * a * a


## Compatibilidade: só o x normalizado.
func _actor_x_at(t: float) -> float:
	return position_at(t).x


# ------------------------------------------------------------------ fogo, câmera, reações

## Força do fogo na escala do jogo: até 1 "fire", até 2 "fire_med", acima "fire_large".
func _fire_at(t: float) -> float:
	if t < ENTRY_START:
		return 0.0
	# sai da porta queimando (fire_med) e, quanto mais corre, mais o fogo cresce (fire_large)
	var arrive := lerpf(1.25, 1.7, smoothstep(ENTRY_START, ENTRY_START + 0.7, t))
	return arrive + 0.9 * smoothstep(3.3, 4.7, t)


func _smoke_at(t: float) -> float:
	# rastro de fumaça preta nas voltas (o fire_large) e o rolo de fumaça no vidro
	var trail := 0.42 * smoothstep(3.6, 4.4, t) * (1.0 - smoothstep(LAUNCH_START, TAKEOFF + 0.2, t))
	return maxf(trail, 0.55 * _pulse(t, GLASS_HIT - 0.3, GLASS_HIT + 0.3, 9.8))


## Close de comédia na primeira curva: ele vem para a câmera gritando, de cara para nós.
func _closeup_at(t: float) -> float:
	var c := turn_time(0)
	return smoothstep(c - 0.42, c - 0.12, t) * (1.0 - smoothstep(c + 0.3, c + 0.7, t))


func _letterbox_at(t: float) -> float:
	if t < ENTRY_START:
		return 0.0
	return smoothstep(ENTRY_START, LETTERBOX_FULL_TIME, t) * (1.0 - smoothstep(8.0, 8.7, t))


## Batida de passo (só enquanto corre).
func _step_impact_at(t: float) -> float:
	if t < CROSSING_START or t >= LAUNCH_START:
		return 0.0
	var phase := (t - CROSSING_START) / STEP_IMPACT_PERIOD
	return pow(maxf(0.0, cos(phase * TAU)), 12.0)


func _pulse(t: float, start_time: float, peak_time: float, end_time: float) -> float:
	if t <= start_time or t >= end_time:
		return 0.0
	if t <= peak_time:
		return smoothstep(start_time, peak_time, t)
	return 1.0 - smoothstep(peak_time, end_time, t)


## 0 = câmera no estagiário (ninguém viu o CJ chegar), 1 = câmera dirigida pela cena.
func _focus_blend_at(t: float) -> float:
	if t < 0.85:
		return 0.0
	return smoothstep(0.85, 1.05, t) * (1.0 - smoothstep(8.0, 8.7, t))


func _camera_focus_x_at(t: float, actor_x: float) -> float:
	if t < 0.85:
		return 0.5
	# plano aberto com a recepção toda, seguindo o CJ de leve; no close da curva fica nele
	var follow := lerpf(0.5, actor_x, lerpf(0.3, 1.0, _closeup_at(t)))
	if t < 1.6:
		# alcança o CJ saindo da porta, um pouco atrás dele (ele corre para a esquerda)
		follow = lerpf(actor_x + 0.07, follow, smoothstep(1.1, 1.6, t))
	if t < 8.0:
		# e corre com ele até a janela
		return lerpf(follow, WINDOW_X, smoothstep(LAUNCH_START - 0.6, TAKEOFF, t))
	return 0.5


func _camera_zoom_at(t: float) -> float:
	if t < 0.95:
		return 0.0
	# chega junto com ele saindo da porta e abre para as voltas (a recepção inteira no quadro)
	var base := maxf(0.35 * smoothstep(0.95, 1.5, t) * (1.0 - smoothstep(2.0, 2.6, t)), 0.08 * smoothstep(2.0, 2.6, t))
	var z := lerpf(base, 1.0, _closeup_at(t))
	# aproxima na janela durante a corrida final e o salto
	z = lerpf(z, 0.62, smoothstep(LAUNCH_START - 0.6, GLASS_HIT, t))
	return z * (1.0 - smoothstep(8.0, 8.7, t))


## Tranco de câmera: a porta abrindo, o impulso do pulo e o vidro estourando.
func _camera_impulse_at(t: float) -> float:
	var door := -0.35 * _pulse(t, 0.62, 0.8, 1.0)
	var push := 0.3 * _pulse(t, LAUNCH_START + 0.1, TAKEOFF, TAKEOFF + 0.2)
	var glass := 0.95 * _pulse(t, GLASS_HIT - 0.04, GLASS_HIT + 0.05, GLASS_HIT + 0.4)
	return clampf(door + push + glass, -1.0, 1.0)


## A recepção inteira para e olha (do impulso para a janela até ele sumir lá embaixo).
func _reaction_hold_at(t: float) -> float:
	return smoothstep(LAUNCH_START - 0.45, LAUNCH_START - 0.1, t) * (1.0 - smoothstep(8.0, 8.7, t))


func _respect_at(t: float) -> float:
	return smoothstep(RESPECT_START, RESPECT_START + 0.12, t) * (1.0 - smoothstep(RESPECT_END - 0.45, RESPECT_END, t))
