extends Node
## Roteiro dos glitches (assets/glitch/timeline.json), ancorado nas fases do final.
## Gatilho de um ato/evento ("at"): portões "stage" (estágio atual, ou o seguinte) e/ou "act" (ato
## já começado; o tempo passa a contar do começo do ato); condições "t" (s), "x" (x mínimo do
## jogador), "x_max" — dispara a primeira que valer, ou todas juntas com "all": true; "t_max" é a
## rede de segurança (dispara de qualquer jeito); "quiet": espera não ter fala na tela (vale até
## para o t_max); "strict": só no próprio estágio (nunca no seguinte —
## nada de piada por cima da despedida). Ou {"after": id, "dt": s} (com "x": também espera o
## jogador chegar lá).
## Estágios: alarme · descer · elevador · subsolo · corredor · despedida. No estágio subsolo, "area" (id da área de data/subsolo_mapa.json)
## só deixa o gatilho valer enquanto o jogador está naquela área.
## Atos rampam a intensidade de i[0] a i[1] em "len" s (ou de x0 a x1 pela posição). Janelas
## sorteiam efeitos (seed) enquanto o ato vale. Durante falas o teto é 0,3.

signal action(ev: Dictionary)
signal act_changed(act: Dictionary)

const Defs := preload("res://scripts/glitch/glitch_defs.gd")
const ACTIONS := ["request", "preset", "intensity", "gag", "hud", "rift", "close_rifts", "mix", "end_mix", "rain", "punch", "scene", "fusao"]
const SPEECH_CAP := 0.3
## ordem dos estágios: um evento do estágio S ainda vale no estágio seguinte (o jogador correu)
const ORDER := ["alarme", "descer", "elevador", "corredor", "despedida"]

var manager: Node
var timeline: Dictionary = {}
var presets: Dictionary = {}
var state_source: Callable
var paused := false
var act: Dictionary = {}
var act_index := -1

var _stage := ""
var _stage_t := 0.0
var _act_t := 0.0
var _fired := {}
var _fired_at := {}
var _next_window := {}
var _rng: RandomNumberGenerator
var _manual := -1.0
var _clock := 0.0
var _stage_start := {}
var _act_start := {}
var _pending: Array = []
var _speaking := false


static func load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"error": "timeline não encontrada: " + path}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		return {"error": "timeline não é JSON válido: " + path}
	var presets_path := path.get_base_dir().path_join("presets.json")
	var pre := {}
	if FileAccess.file_exists(presets_path):
		var p = JSON.parse_string(FileAccess.get_file_as_string(presets_path))
		if typeof(p) == TYPE_DICTIONARY:
			pre = p
	return parse(data, pre)


## Valida no carregamento: ação, efeito e preset desconhecidos são erro aqui, nunca no jogo.
static func parse(data: Dictionary, pre: Dictionary = {}) -> Dictionary:
	var ids := {}
	for ev in data.get("events", []):
		var what := String(ev.get("do", ""))
		var tag := String(ev.get("id", what))
		if not ACTIONS.has(what):
			return {"error": "evento %s: ação desconhecida '%s'" % [tag, what]}
		if what == "request" and not Defs.DEFS.has(String(ev.get("fx", ""))):
			return {"error": "evento %s: efeito desconhecido '%s'" % [tag, ev.get("fx", "")]}
		if what == "preset" and not pre.has(String(ev.get("preset", ""))):
			return {"error": "evento %s: preset desconhecido '%s'" % [tag, ev.get("preset", "")]}
		if not ev.has("at"):
			return {"error": "evento %s: sem gatilho" % tag}
		if ev.has("id"):
			ids[String(ev.id)] = true
	for ev in data.get("events", []):
		var after := String(ev.at.get("after", ""))
		if after != "" and not ids.has(after):
			return {"error": "evento %s: 'after' aponta para '%s', que não existe" % [ev.get("id", "?"), after]}
	for w in data.get("windows", []):
		for fx in w.get("pick", []):
			if not Defs.DEFS.has(String(fx)):
				return {"error": "janela %s: efeito desconhecido '%s'" % [w.get("act", "?"), fx]}
	for name in pre:
		for item in pre[name]:
			if not Defs.DEFS.has(String(item.get("fx", ""))):
				return {"error": "preset %s: efeito desconhecido '%s'" % [name, item.get("fx", "")]}
	var out := data.duplicate(true)
	out["presets"] = pre
	return out


func _ready() -> void:
	set_process(false)


func reset() -> void:
	_stage = ""
	_stage_t = 0.0
	_act_t = 0.0
	_fired.clear()
	_fired_at.clear()
	_stage_start.clear()
	_act_start.clear()
	_clock = 0.0
	_pending = timeline.get("events", []).duplicate()
	_pending.reverse()
	_next_window.clear()
	act = {}
	act_index = -1
	_manual = -1.0
	_rng = manager.sub_rng("diretor") if manager != null else RandomNumberGenerator.new()


## Intensidade travada à mão pelo debug (−1 = o roteiro manda).
func set_manual(v: float) -> void:
	_manual = v
	if v >= 0.0:
		manager.set_intensity(v, 0.2)


func step(dt: float) -> void:
	if _rng == null:
		reset()
		presets = timeline.get("presets", {})
	if paused or not state_source.is_valid():
		return
	var s: Dictionary = state_source.call()
	_clock += dt
	var stage := String(s.get("stage", s.get("phase", "")))
	if stage != _stage:
		_stage = stage
		_stage_t = 0.0
		if not _stage_start.has(stage):
			_stage_start[stage] = _clock
			# começou no meio (atalho de teste): os estágios anteriores contam como já começados
			var si := ORDER.find(stage)
			for k in range(maxi(si, 0)):
				if not _stage_start.has(ORDER[k]):
					_stage_start[ORDER[k]] = _clock
		manager.log_event("estagio %s" % stage)
	else:
		_stage_t += dt
	var x := float(s.get("x", 0.0))
	_speaking = bool(s.get("speaking", false))
	manager.cap = SPEECH_CAP if _speaking else 1.0
	# atos
	var acts: Array = timeline.get("acts", [])
	for k in range(act_index + 1, acts.size()):
		if _hit(acts[k].at, x):
			_enter_act(k)
	if act_index >= 0:
		_act_t += dt
		var a: Dictionary = act
		var prog := _act_t / maxf(float(a.get("len", 1.0)), 0.01)
		if a.has("x0") and a.has("x1"):
			prog = maxf(prog, inverse_lerp(float(a.x0), float(a.x1), x))
		var iv: Array = a.get("i", [0.0, 0.0])
		if _manual < 0.0 and not bool(a.get("hold", false)) and not manager.hold_intensity:
			manager.set_intensity(lerpf(float(iv[0]), float(iv[1]), clampf(prog, 0.0, 1.0)), 0.3)
	# eventos (só os que ainda não dispararam)
	for k in range(_pending.size() - 1, -1, -1):
		var ev: Dictionary = _pending[k]
		if _hit(ev.at, x):
			var id := String(ev.get("id", ""))
			_fired[id if id != "" else str(k)] = true
			_fired_at[id] = manager.clock
			_pending.remove_at(k)
			_run(ev)
	# janelas aleatórias do ato (o soco segura tudo)
	for w in ([] if manager.hold_intensity else timeline.get("windows", [])):
		if String(w.get("act", "")) != String(act.get("id", "")):
			continue
		var wk := String(w.act)
		if not _next_window.has(wk):
			_next_window[wk] = _act_t + _rng.randf_range(float(w.every[0]), float(w.every[1]))
		elif _act_t >= float(_next_window[wk]):
			_next_window[wk] = _act_t + _rng.randf_range(float(w.every[0]), float(w.every[1]))
			var fx := _pick(w)
			# com a GPU apertada (QualityScaler subiu de tier) sobram menos efeitos aleatórios
			var skip: float = [0.0, 0.25, 0.5, 0.75][clampi(manager.quality.level, 0, 3)]
			if fx != "" and _rng.randf() >= skip:
				manager.request(fx)


func stage() -> String:
	return _stage


func stage_time() -> float:
	return _stage_t


func jump_to_act(k: int) -> void:
	var acts: Array = timeline.get("acts", [])
	if k >= 0 and k < acts.size():
		_enter_act(k)


func _enter_act(k: int) -> void:
	act_index = k
	act = timeline.acts[k]
	_act_t = 0.0
	_act_start[String(act.id)] = _clock
	manager.log_event("ato %s %s" % [act.id, act.get("nome", "")])
	act_changed.emit(act)


## Marca um evento sintético como disparado agora (portões "after" que dependem de algo que
## o diretor não vê, como a hora em que a luta do Smash realmente começa).
func marca(id: String) -> void:
	_fired[id] = true
	_fired_at[id] = manager.clock


func _hit(at: Dictionary, x: float) -> bool:
	if at.has("area"):  # área do Subsolo (data/subsolo_mapa.json) em que o jogador está agora
		var sub = manager.scene.get("subsolo") if manager != null and manager.scene != null else null
		if sub == null or String(sub.get("area_id")) != String(at.area):
			return false
	if at.has("after"):
		var src := String(at.after)
		if at.has("stage") and String(at.stage) != _stage:
			return false
		if at.has("x") and x < float(at.x):
			return false
		return _fired_at.has(src) and manager.clock - float(_fired_at[src]) >= float(at.get("dt", 0.0))
	var since := _stage_t
	var here := true
	if at.has("stage"):
		var sname := String(at.stage)
		if not _stage_start.has(sname):
			return false
		here = sname == _stage
		var si := ORDER.find(sname)
		if not here and (bool(at.get("strict", false)) or not (si >= 0 and ORDER.find(_stage) == si + 1)):
			return false
		since = _clock - float(_stage_start[sname])
	if at.has("act"):
		var aname := String(at.act)
		if not _act_start.has(aname):
			return false
		since = _clock - float(_act_start[aname])
	if bool(at.get("quiet", false)) and _speaking:
		return false
	if at.has("t_max") and since >= float(at.t_max):
		return true
	var conds := []
	if at.has("t"):
		conds.append(since >= float(at.t))
	if at.has("x"):
		conds.append(here and x >= float(at.x))
	if at.has("x_max"):
		conds.append(here and x <= float(at.x_max))
	if conds.is_empty():
		return true
	if bool(at.get("all", false)):
		return not conds.has(false)
	return conds.has(true)


## Há um soco no roteiro cujo portão já abriu e que ainda não aconteceu (a despedida espera).
func punch_pending() -> bool:
	for ev in timeline.get("events", []):
		if String(ev.get("do", "")) != "punch" or _fired.has(String(ev.get("id", ""))):
			continue
		var at: Dictionary = ev.at
		if at.has("act") and _act_start.has(String(at.act)):
			return true
		if at.has("stage") and _stage_start.has(String(at.stage)):
			return true
	return false


func _run(ev: Dictionary) -> void:
	var what := String(ev.do)
	manager.log_event("ev %s %s" % [ev.get("id", "-"), what])
	match what:
		"request":
			var o := {}
			for k in ["dur", "p", "force", "region", "data"]:
				if ev.has(k):
					o[k] = ev[k]
			o["scripted"] = true
			manager.request(String(ev.fx), o)
		"preset":
			for item in presets.get(String(ev.preset), []):
				var o := {"scripted": true}
				if item.has("dur"):
					o["dur"] = item.dur
				if item.has("p"):
					o["p"] = item.p
				manager.request(String(item.fx), o)
		"intensity":
			if _manual < 0.0:
				manager.set_intensity(float(ev.v), float(ev.get("ramp", 0.5)))
		_:
			action.emit(ev)


func _pick(w: Dictionary) -> String:
	var pick: Array = w.get("pick", [])
	if pick.is_empty():
		return ""
	var weights: Array = w.get("weights", [])
	var total := 0.0
	for k in pick.size():
		total += float(weights[k]) if k < weights.size() else 1.0
	var r := _rng.randf() * total
	for k in pick.size():
		r -= float(weights[k]) if k < weights.size() else 1.0
		if r <= 0.0:
			return String(pick[k])
	return String(pick[pick.size() - 1])
