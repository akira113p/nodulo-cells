extends CanvasLayer
## Pós de tela dos glitches (camada 5: por cima do mundo, da vinheta e dos rótulos; por baixo do
## HUD e das legendas). Traduz os efeitos ativos do GlitchManager em uniforms do shader mestre e
## só liga o passe (cópia da tela + shader) quando algum efeito de tela está valendo.
## O quadro congelado (frame_hold, datamosh, rastros) vem de uma cópia da tela tirada sob
## demanda, com limite de cópias por segundo.

const GMath := preload("res://scripts/glitch/glitch_math.gd")
const SHADER := preload("res://assets/shaders/glitch_master.gdshader")
const SNAP_MIN_GAP := 0.36

var manager: Node
var mix := {"shape": 0, "amt": 0.0, "a": Vector4(0.5, 0.0, 0.1, 0.0), "p0": Vector4(0.2, 0.3, 0.7, 0.6), "p1": Vector4(0.5, 0.8, 0.85, 0.2), "real": Vector4i(1, 2, 3, 0)}
## pedidos diretos de outros sistemas (o soco): centro em uv da tela
var shock := {"on": false, "center": Vector2(0.5, 0.5), "t": 0.0, "v": 2.2, "w0": 0.06, "s0": 0.05, "chroma": 0.01}
var flash := {"a": 0.0, "center": Vector2(0.5, 0.5), "radius": 0.18}
var extra_rgb := 0.0
var extra_rgb_center := Vector2(0.5, 0.5)
var extra_block := 0.0
## dessaturação (0..1) do "DEMITIDO": entra no mesmo passe, sem passe novo
var cinza := 0.0
var active_pass := false
var snapshots := 0

var _rect: ColorRect
var _mat: ShaderMaterial
var _bbc: BackBufferCopy
var _dead: Node2D
var _hist := ImageTexture.new()
var _hist_img: Image
var _hist_ok := false
var _last_snap := -10.0
var _dead_pts := PackedVector2Array()
var _dead_cols := PackedColorArray()
var _dead_rng := RandomNumberGenerator.new()
var _inv_center := Vector2(0.5, 0.5)
var _inv_seed := -1
var _pix_rect := Vector4(0, 0, 1, 1)
var _pix_seed := -1
var _u := {}
var _loop: Array[ImageTexture] = []
var _sent := {}


func _ready() -> void:
	layer = 5
	_bbc = BackBufferCopy.new()
	_bbc.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(_bbc)
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_rect.material = _mat
	add_child(_rect)
	_dead = Node2D.new()
	_dead.draw.connect(_draw_dead)
	add_child(_dead)
	_set_pass(false)


func on_start() -> void:
	_dead_rng = manager.sub_rng("pixels_mortos")
	_dead_pts.clear()
	_dead_cols.clear()
	_hist_ok = false
	snapshots = 0
	mix.shape = 0
	mix.amt = 0.0
	shock.on = false
	flash.a = 0.0
	extra_rgb = 0.0
	extra_block = 0.0
	cinza = 0.0


func on_stop() -> void:
	_set_pass(false)
	_dead_pts.clear()
	_dead.queue_redraw()


func _set_pass(on: bool) -> void:
	active_pass = on
	_rect.visible = on
	_bbc.visible = on
	visible = on or not _dead_pts.is_empty()


## Copia a tela atual para o quadro congelado (uma leitura da GPU; nunca por quadro).
func snapshot(force := false) -> bool:
	var now: float = manager.clock
	if not force and now - _last_snap < SNAP_MIN_GAP:
		return false
	if DisplayServer.get_name() == "headless":
		return false
	var img := get_viewport().get_texture().get_image()
	if img == null:
		return false
	_hist_img = img
	if _hist_ok and _hist.get_size() == Vector2(img.get_size()):
		_hist.update(img)
	else:
		_hist.set_image(img)
	_hist_ok = true
	_last_snap = now
	snapshots += 1
	return true


func snapshot_texture() -> Texture2D:
	return _hist if _hist_ok else null


func snapshot_image() -> Image:
	return _hist_img if _hist_ok else null


## Algum efeito de tela, mistura, onda de choque ou flash valendo agora?
func _needs_pass() -> bool:
	if shock.on or flash.a > 0.0 or extra_rgb > 0.0 or extra_block > 0.0 or cinza > 0.0:
		return true
	if int(mix.shape) != 0 and float(mix.amt) > 0.0:
		return true
	for fx in manager.active:
		if (fx.def.kind == "screen" or fx.id == "frame_loop") and fx.id != "dead_pixels" and fx.id != "shockwave" and float(fx.amp) > 0.0:
			return true
	return false


func tick(dt: float) -> void:
	var m := manager
	_update_dead()
	if not _needs_pass():
		if active_pass:
			_set_pass(false)
		return
	var u := _u
	u.clear()
	var on := false
	var vp := get_viewport().get_visible_rect().size
	u["aspect"] = vp.x / maxf(vp.y, 1.0)
	u["g_time"] = m.clock
	u["g_seed"] = float(m.seed_value % 997)
	# RGB split
	var rgb := 0.0
	var a: float = m.amp("rgb_split")
	if a > 0.0:
		rgb = float(m.param("rgb_split", "amount", 0.0)) * a
		var mode: int = int(round(float(m.param("rgb_split", "mode", 0.0))))
		u["rgb_radial"] = 1.0 if mode == 1 else 0.0
		u["rgb_jitter"] = float(m.param("rgb_split", "jitter", 0.0)) if mode != 1 else 0.0
		u["rgb_dir"] = Vector2(1.0, 0.0) if mode != 2 else Vector2(1.0, 0.0).rotated(fmod(m.clock * 7.0, TAU))
	else:
		u["rgb_radial"] = 0.0
		u["rgb_jitter"] = 0.0
	if extra_rgb > 0.0:
		rgb = maxf(rgb, extra_rgb)
		u["rgb_radial"] = 1.0
		u["rgb_center"] = extra_rgb_center
	u["rgb_px"] = rgb
	on = on or rgb > 0.05
	# tearing
	a = m.amp("h_tear")
	u["tear_amp"] = float(m.param("h_tear", "amp", 0.0)) * a
	u["tear_bands"] = float(m.param("h_tear", "bands", 24.0))
	u["tear_prob"] = float(m.param("h_tear", "prob", 0.0))
	u["tear_rate"] = float(m.param("h_tear", "rate", 12.0))
	on = on or u.tear_amp > 0.0005
	# CRT e scanlines
	a = m.amp("scanlines_crt")
	u["scan"] = float(m.param("scanlines_crt", "scan", 0.0)) * a
	u["crt"] = float(m.param("scanlines_crt", "curve", 0.0)) * a
	u["vig"] = float(m.param("scanlines_crt", "vig", 0.0)) * a
	on = on or u.scan > 0.01 or u.crt > 0.002
	# ruído
	u["noise_a"] = float(m.param("static_noise", "alpha", 0.0)) * m.amp("static_noise")
	on = on or u.noise_a > 0.005
	# onda
	u["wave_amp"] = float(m.param("wave_warp", "amp", 0.0)) * m.amp("wave_warp")
	u["wave_freq"] = float(m.param("wave_warp", "freq", 40.0))
	on = on or u.wave_amp > 0.0002
	# pixelate (degraus em potências de 2; local ou tela inteira) e queda de resolução
	var pix := 1.0
	a = m.amp("pixelate")
	if a > 0.0:
		pix = GMath.pow2_nearest(1.0 + (float(m.param("pixelate", "block", 2.0)) - 1.0) * a)
		var fx: Dictionary = m.inst("pixelate")
		if int(fx.seed) != _pix_seed:
			_pix_seed = int(fx.seed)
			if float(fx.p.get("local", 0.0)) > 0.5:
				var r := RandomNumberGenerator.new()
				r.seed = _pix_seed
				var cx := r.randf_range(0.2, 0.8)
				var cy := r.randf_range(0.25, 0.75)
				_pix_rect = Vector4(cx - 0.18, cy - 0.15, cx + 0.18, cy + 0.15)
			else:
				_pix_rect = Vector4(0, 0, 1, 1)
		u["pixel_rect"] = _pix_rect
	a = m.amp("res_drop")
	if a > 0.0:
		pix = maxf(pix, GMath.pow2_nearest(1.0 + (float(m.param("res_drop", "factor", 2.0)) - 1.0) * a))
		u["pixel_rect"] = Vector4(0, 0, 1, 1)
	u["pixel_px"] = pix
	on = on or pix > 1.0
	# blocos
	u["block_prob"] = maxf(float(m.param("block_corrupt", "prob", 0.0)) * m.amp("block_corrupt"), extra_block)
	u["block_px"] = float(m.param("block_corrupt", "size", 32.0))
	u["block_swap"] = float(m.param("block_corrupt", "swap", 0.0)) if not m.reduced else 0.0
	on = on or u.block_prob > 0.002
	# inversão local (nunca a tela inteira)
	a = m.amp("color_invert_swap")
	u["invert_amt"] = float(m.param("color_invert_swap", "amount", 0.0)) * a
	if a > 0.0:
		var fx: Dictionary = m.inst("color_invert_swap")
		if int(fx.seed) != _inv_seed:
			_inv_seed = int(fx.seed)
			var r := RandomNumberGenerator.new()
			r.seed = _inv_seed
			_inv_center = Vector2(r.randf_range(0.15, 0.85), r.randf_range(0.2, 0.7))
		u["invert_circle"] = Vector3(_inv_center.x, _inv_center.y, float(fx.p.get("radius", 0.15)))
	on = on or u.invert_amt > 0.01
	# brilho, grade de cor, letterbox, VHS, espelho, blur radial
	u["bloom"] = float(m.param("bloom_pulse", "intensity", 0.0)) * m.amp("bloom_pulse")
	on = on or u.bloom > 0.01
	a = m.amp("lut_swap")
	u["lut_mix"] = a
	u["lut_reality"] = int(round(float(m.param("lut_swap", "reality", 1.0))))
	on = on or a > 0.01
	u["letterbox"] = float(m.param("letterbox_pulse", "h", 0.0)) * m.amp("letterbox_pulse")
	on = on or u.letterbox > 0.002
	a = m.amp("vhs_tracking")
	u["vhs"] = a * float(m.param("vhs_tracking", "jitter", 0.5)) * 2.0
	u["vhs_y"] = 1.0 - fmod(m.clock * float(m.param("vhs_tracking", "speed", 0.3)), 1.2)
	u["vhs_h"] = float(m.param("vhs_tracking", "band", 0.06))
	on = on or u.vhs > 0.01
	a = m.amp("mirror_fold")
	u["mirror_amt"] = 1.0 if a > 0.3 else 0.0
	u["mirror_band"] = Vector2(float(m.param("mirror_fold", "axis", 0.5)), float(m.param("mirror_fold", "width", 0.1)))
	on = on or a > 0.3
	a = m.amp("radial_zoom_blur")
	u["radial_blur"] = float(m.param("radial_zoom_blur", "strength", 0.0)) * a
	if a > 0.0:
		u["radial_center"] = m.inst("radial_zoom_blur").data.get("center", Vector2(0.5, 0.5))
	on = on or u.radial_blur > 0.001
	# pixel sort (caro: tier 2, só no painel/caos)
	a = m.amp("pixel_sort")
	u["sort_amt"] = a
	if a > 0.0:
		u["sort_steps"] = float(m.param("pixel_sort", "steps", 24.0))
		u["sort_band"] = Vector2(float(m.param("pixel_sort", "lo", 0.25)), float(m.param("pixel_sort", "hi", 0.9)))
	on = on or a > 0.01
	# quadro congelado, datamosh e rastros
	var hist := 0.0
	var mosh := 0.0
	if m.amp("frame_hold") > 0.0:
		if not _hist_ok or m.inst("frame_hold").t < dt * 1.5:
			snapshot(true)
		hist = 1.0
	# frame_loop: grava 3 quadros (a 10 Hz) e depois repete os três em loop, só no visual
	var lp: Dictionary = m.inst("frame_loop")
	if not lp.is_empty():
		var lt: float = lp.t
		if lt < 0.3:
			if _loop.size() < 3 and lt >= _loop.size() * 0.1 and snapshot(true):
				if _hist_img != null:
					_loop.append(ImageTexture.create_from_image(_hist_img))
		elif not _loop.is_empty():
			u["hist_tex"] = _loop[int(lt * 10.0) % _loop.size()]
			hist = 1.0
	elif not _loop.is_empty():
		_loop.clear()
	a = m.amp("datamosh")
	if a > 0.0:
		snapshot(m.clock - _last_snap > 0.42)
		mosh = float(m.param("datamosh", "prob", 0.0)) * a
		u["mosh_mv"] = Vector2(float(m.param("datamosh", "mv", 10.0)), 0.0).rotated(float(m.inst("datamosh").seed % 628) * 0.01)
	a = m.amp("ghost_trails")
	if a > 0.0:
		if not _hist_ok or m.clock - _last_snap > SNAP_MIN_GAP:
			snapshot()
		hist = maxf(hist, float(m.param("ghost_trails", "k", 0.7)) * a * 0.55)
	if _hist_ok and not u.has("hist_tex"):
		u["hist_tex"] = _hist
	u["hist_mix"] = hist if _hist_ok else 0.0
	u["mosh_prob"] = mosh if _hist_ok else 0.0
	on = on or u.hist_mix > 0.0 or u.mosh_prob > 0.0
	# shockwave e flash do soco
	if shock.on:
		shock.t += dt
		var t: float = shock.t
		var s0: float = shock.s0 * (0.5 if m.reduced else 1.0)
		u["shock"] = Vector4(shock.center.x, shock.center.y, shock.v * t, s0 * exp(-3.0 * t))
		u["shock_w"] = Vector2(shock.w0 * (1.0 + 1.5 * t), 0.0 if m.reduced else shock.chroma)
		if t > 0.7:
			shock.on = false
		on = true
	else:
		u["shock"] = Vector4(0.5, 0.5, 0.0, 0.0)
	a = m.amp("flash_hit")
	var fa := maxf(flash.a, m.safety.flash_alpha(float(m.param("flash_hit", "alpha", 0.0))) * a)
	u["flash_a"] = m.safety.flash_alpha(fa)
	u["cinza"] = cinza
	on = on or cinza > 0.0
	u["flash_circle"] = Vector3(flash.center.x, flash.center.y, flash.radius)
	on = on or u.flash_a > 0.005
	# mistura de realidades
	u["mix_shape"] = int(mix.shape)
	u["mix_amt"] = float(mix.amt)
	u["mix_a"] = mix.a
	u["mix_pts0"] = mix.p0
	u["mix_pts1"] = mix.p1
	u["mix_real"] = mix.real
	on = on or (int(mix.shape) != 0 and float(mix.amt) > 0.0)
	_set_pass(on)
	if on:
		# só o que mudou vai para o shader (cada chamada custa; a maioria fica parada)
		for k in u:
			var v = u[k]
			if not _sent.has(k) or _sent[k] != v:
				_sent[k] = v
				_mat.set_shader_parameter(k, v)


func _update_dead() -> void:
	var want := int(m_count())
	while _dead_pts.size() < want:
		var vp := get_viewport().get_visible_rect().size
		_dead_pts.append(Vector2(_dead_rng.randf_range(40.0, vp.x - 40.0), _dead_rng.randf_range(60.0, vp.y - 60.0)).floor())
		_dead_cols.append([Color(1, 1, 1), Color(1, 0.1, 0.1), Color(0.1, 1, 0.2), Color(0.2, 0.4, 1)][_dead_rng.randi() % 4])
		_dead.queue_redraw()


func m_count() -> float:
	return float(manager.param("dead_pixels", "count", 0.0)) if manager.amp("dead_pixels") > 0.0 or manager.count_of("dead_pixels") > 0 else float(_dead_pts.size())


func _draw_dead() -> void:
	for i in _dead_pts.size():
		_dead.draw_rect(Rect2(_dead_pts[i], Vector2(2, 2)), _dead_cols[i])
