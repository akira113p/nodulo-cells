extends Node2D
class_name ScrantonEndingCutscene

const Scranton3DTakesScript = preload("res://scripts/efetivado_3d_director.gd")

## Final desenhado em tempo real. O vídeo enviado serve somente como mapa de
## montagem: nenhum frame dele é exibido no jogo.

signal cutscene_finished()

const TOTAL_DURATION := 143.8
const EPILOGUE_DURATION := 0.0
const CUTS := [
	0.0, 3.0, 7.1, 9.3, 12.7, 16.2, 26.1, 28.3,
	31.7, 34.6, 39.2, 40.3, 40.7, 45.6, 49.3, 51.3,
	59.3, 66.8, 74.3, 80.3, 83.8, 86.8, 90.3, 93.8,
	99.5, 109.3, 111.7, 115.7, 119.3, 128.3, 133.8, TOTAL_DURATION
]
const EMERALD := Color("#37f2a0")
const PAPER := Color("#f3edda")
const PAPER_BLUE := Color("#d6e5e8")
const NAVY := Color("#07101c")

var is_active := false
var elapsed := 0.0
var last_take := -1
var flash_alpha := 0.0
var shake_strength := 0.0
var audio_player: AudioStreamPlayer
var three_d_takes: SubViewport
var hero_strips: Dictionary = {}
var paper_seeds: Array[Vector4] = []
var spark_seeds: Array[Vector4] = []
var paused := false

func _ready() -> void:
	z_index = 150
	visible = false
	# O gameplay continua pixel-perfect; apenas o render 3D desta cutscene usa
	# filtragem linear para preservar pele, roupa e bloom em movimento.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	three_d_takes = Scranton3DTakesScript.new()
	add_child(three_d_takes)
	_load_existing_hero()
	_make_particle_seeds()
	_init_audio()

func _load_existing_hero() -> void:
	for anim in ["idle", "walk", "run", "jump", "land"]:
		var path := "res://assets/sprites/skins/office_intern/%s_strip.png" % anim
		if ResourceLoader.exists(path):
			hero_strips[anim] = load(path) as Texture2D

func _make_particle_seeds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 19940324
	for i in range(96):
		paper_seeds.append(Vector4(rng.randf(), rng.randf(), rng.randf_range(0.55, 1.45), rng.randf_range(-1.0, 1.0)))
	for i in range(72):
		spark_seeds.append(Vector4(rng.randf(), rng.randf(), rng.randf_range(0.3, 1.0), rng.randf_range(-1.0, 1.0)))

func _init_audio() -> void:
	audio_player = AudioStreamPlayer.new()
	var audio_path := "res://assets/audio/efetivado_score_original.ogg"
	if ResourceLoader.exists(audio_path):
		audio_player.stream = load(audio_path)
	audio_player.volume_db = -3.0
	add_child(audio_player)

func start_cutscene() -> void:
	is_active = true
	visible = true
	elapsed = 0.0
	paused = false
	last_take = -1
	flash_alpha = 0.0
	shake_strength = 0.0
	if audio_player != null and audio_player.stream != null:
		audio_player.stop()
		audio_player.stream_paused = false
		audio_player.play()
	if three_d_takes != null:
		three_d_takes.set_cutscene_active(true)
	queue_redraw()

func stop_cutscene() -> void:
	if not is_active:
		return
	is_active = false
	visible = false
	if audio_player != null:
		audio_player.stream_paused = false
		audio_player.stop()
	if three_d_takes != null:
		three_d_takes.set_cutscene_active(false)
	cutscene_finished.emit()

func _process(delta: float) -> void:
	if not is_active:
		return
	if paused:
		queue_redraw()
		return
	elapsed += delta
	var take := _take_index()
	if three_d_takes != null:
		three_d_takes.update_shot(take, _take_progress(take), elapsed)
	if take != last_take:
		last_take = take
		if take in [3, 4, 5, 6, 7, 9]:
			flash_alpha = 0.68 if take in [4, 7] else 0.28
			shake_strength = 12.0 if take in [4, 7] else 5.0
	var story_burst := clampf(1.0 - absf(elapsed - 15.28) / 0.56, 0.0, 1.0)
	if story_burst > 0.0:
		flash_alpha = maxf(flash_alpha, story_burst * 0.42)
		shake_strength = maxf(shake_strength, story_burst * 8.0)
	flash_alpha = maxf(0.0, flash_alpha - delta * 2.8)
	shake_strength = maxf(0.0, shake_strength - delta * 18.0)
	if elapsed >= TOTAL_DURATION + EPILOGUE_DURATION:
		stop_cutscene()
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if not is_active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			paused = not paused
			if audio_player != null:
				audio_player.stream_paused = paused
			get_viewport().set_input_as_handled()
			queue_redraw()
		elif event.keycode == KEY_LEFT:
			elapsed = maxf(0.0, elapsed - 5.0)
			last_take = -1
			_seek_audio_to_timeline()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_RIGHT:
			elapsed = minf(TOTAL_DURATION - 0.01, elapsed + 5.0)
			last_take = -1
			_seek_audio_to_timeline()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_R:
			start_cutscene()
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_ENTER, KEY_ESCAPE]:
			get_viewport().set_input_as_handled()
			stop_cutscene()

func _seek_audio_to_timeline() -> void:
	if audio_player != null and audio_player.stream != null and audio_player.playing:
		audio_player.seek(elapsed)

func _take_index() -> int:
	if elapsed >= TOTAL_DURATION:
		return 9
	for i in range(CUTS.size() - 1):
		if elapsed >= CUTS[i] and elapsed < CUTS[i + 1]:
			return i
	return 0

func _take_progress(take: int) -> float:
	if take < 0 or take >= CUTS.size() - 1:
		return 1.0
	return clampf((elapsed - CUTS[take]) / maxf(0.01, CUTS[take + 1] - CUTS[take]), 0.0, 1.0)

func _draw() -> void:
	if not is_active:
		return
	var size := get_viewport_rect().size
	var canvas_scale := Vector2(size.x / 1280.0, size.y / 720.0)
	draw_set_transform(Vector2.ZERO, 0.0, canvas_scale)
	draw_rect(Rect2(0, 0, 1280, 720), NAVY)
	if elapsed >= TOTAL_DURATION:
		_draw_epilogue()
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	var take := _take_index()
	var progress := _take_progress(take)
	var shake := Vector2.ZERO
	if shake_strength > 0.0:
		shake = Vector2(sin(elapsed * 83.0), cos(elapsed * 71.0)) * shake_strength
	draw_set_transform(shake, 0.0, canvas_scale)
	if three_d_takes != null:
		draw_texture_rect(three_d_takes.get_texture(), Rect2(0, 0, 1280, 720), false)
	_draw_film_finish(take, progress)
	if flash_alpha > 0.0:
		draw_rect(Rect2(-30, -30, 1340, 780), Color(0.90, 1.0, 0.93, flash_alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_office_shell(horizon: float = 505.0) -> void:
	draw_rect(Rect2(0, 0, 1280, horizon), Color("#101d2c"))
	for i in range(8):
		var x := 40.0 + i * 165.0
		draw_rect(Rect2(x, 54, 112, 18), Color(0.78, 0.75, 0.62, 0.24))
		draw_rect(Rect2(x + 8, 58, 96, 7), Color(1.0, 0.93, 0.66, 0.32))
	for i in range(7):
		var wx := 35.0 + i * 185.0
		draw_rect(Rect2(wx, 105, 142, 182), Color("#102c43"))
		for slat in range(10):
			draw_line(Vector2(wx, 116 + slat * 16), Vector2(wx + 142, 116 + slat * 16), Color(0.52, 0.57, 0.58, 0.20), 3.0)
		draw_line(Vector2(wx + 71, 105), Vector2(wx + 71, 287), Color(0.18, 0.23, 0.29, 0.8), 4.0)
	for i in range(6):
		var dx := 45.0 + i * 212.0
		draw_rect(Rect2(dx, horizon - 112, 145, 88), Color("#303947"))
		draw_rect(Rect2(dx + 10, horizon - 102, 125, 9), Color("#79563a"))
		draw_rect(Rect2(dx + 12, horizon - 82, 54, 48), Color("#192433"))
		draw_rect(Rect2(dx + 78, horizon - 82, 54, 48), Color("#192433"))
	draw_rect(Rect2(0, horizon, 1280, 215), Color("#101725"))
	for y in range(int(horizon), 720, 26):
		draw_line(Vector2(0, y), Vector2(1280, y), Color(0.29, 0.38, 0.46, 0.18), 2.0)

func _draw_take_archive_door(progress: float) -> void:
	_draw_office_shell(540.0)
	var open := ease(clampf(progress * 1.18, 0.0, 1.0), -2.0)
	draw_circle(Vector2(640, 338), 80.0 + 260.0 * open, Color(0.16, 1.0, 0.64, 0.035 + open * 0.07))
	_draw_archive_door(640.0, 112.0, open)
	_draw_hero("idle", Vector2(640, 500), 1.35, 0.0, false, Color(0.65, 1.0, 0.82, 0.45 + open * 0.55))
	_draw_papers(Vector2(640, 350), 330.0, 130.0, progress, 18, 0.55)

func _draw_archive_door(cx: float, top: float, open: float) -> void:
	draw_rect(Rect2(cx - 190, top, 380, 432), Color("#17202b"))
	draw_rect(Rect2(cx - 178, top + 12, 356, 408), Color("#32404a"), false, 6.0)
	var panel_w := 172.0 * (1.0 - open)
	draw_rect(Rect2(cx - 176, top + 16, panel_w, 400), Color("#4b5560"))
	draw_rect(Rect2(cx + 176 - panel_w, top + 16, panel_w, 400), Color("#4b5560"))
	for y in range(8):
		var yy := top + 42.0 + y * 45.0
		if panel_w > 18.0:
			draw_line(Vector2(cx - 166, yy), Vector2(cx - 166 + panel_w - 18, yy), Color(0.77, 0.80, 0.76, 0.22), 3.0)
			draw_line(Vector2(cx + 166, yy), Vector2(cx + 166 - panel_w + 18, yy), Color(0.77, 0.80, 0.76, 0.22), 3.0)
	draw_rect(Rect2(cx - 82, top - 34, 164, 28), Color("#0d151b"))
	_draw_pixel_text("ARQUIVO CENTRAL", Vector2(cx, top - 14), 15, PAPER_BLUE, true)

func _draw_take_gangway(progress: float) -> void:
	_draw_speed_tunnel(progress, false)
	var floor_y := 536.0
	for i in range(9):
		var x := fmod(i * 178.0 - progress * 220.0 + 1480.0, 1480.0) - 100.0
		_draw_file_cabinet(Vector2(x, floor_y), 1.0 + (i % 2) * 0.08)
	draw_line(Vector2(0, floor_y), Vector2(1280, floor_y), Color(0.76, 0.86, 0.83, 0.45), 4.0)
	_draw_hero("walk", Vector2(610, floor_y), 2.05, progress * 12.0, false)
	_draw_red_tie(Vector2(618, floor_y - 126), 1.0, progress)
	_draw_papers(Vector2(640, 330), 760, 300, elapsed * 0.8, 42, 0.76)

func _draw_speed_tunnel(progress: float, bright: bool) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("#07101c"))
	var center := Vector2(640, 330)
	for i in range(22):
		var angle := TAU * float(i) / 22.0 + progress * 0.03
		var near := center + Vector2(cos(angle) * 115, sin(angle) * 85)
		var far := center + Vector2(cos(angle) * 840, sin(angle) * 600)
		draw_line(near, far, Color(0.18, 1.0, 0.66, 0.38 if bright else 0.18), 2.0 + (i % 3))
	for r in range(6):
		var radius := 130.0 + r * 92.0 + fmod(progress * 120.0, 92.0)
		draw_arc(center, radius, 0, TAU, 64, Color(0.48, 0.59, 0.62, 0.13), 5.0)

func _draw_take_transformation(progress: float) -> void:
	_draw_office_shell(560.0)
	var center := Vector2(640, 548)
	var aura := 95.0 + sin(elapsed * 4.0) * 9.0 + progress * 170.0
	for ring in range(6):
		draw_arc(center - Vector2(0, 112), aura + ring * 24.0, -PI, PI, 48, Color(0.13, 1.0, 0.60, 0.20 - ring * 0.02), 5.0)
	_draw_paper_coat(center, progress)
	_draw_hero("idle", center, 2.25, elapsed * 10.0, false)
	_draw_red_tie(center - Vector2(-2, 125), 1.15, elapsed)
	_draw_papers(center - Vector2(0, 125), 420.0 + progress * 230.0, 260.0, elapsed * 0.9, 54, 0.90)
	for i in range(8):
		var angle := elapsed * (0.55 + i * 0.02) + float(i) * TAU / 8.0
		var point := center - Vector2(0, 120) + Vector2(cos(angle) * (150 + progress * 105), sin(angle) * (78 + progress * 70))
		draw_circle(point, 5.0 + i % 3, Color(0.32, 1.0, 0.72, 0.65))

func _draw_paper_coat(feet: Vector2, progress: float) -> void:
	var grow := ease(clampf((progress - 0.12) / 0.68, 0.0, 1.0), -1.8)
	if grow <= 0.0:
		return
	var shoulder_y := feet.y - 205.0
	var cape := PackedVector2Array([
		Vector2(feet.x - 38, shoulder_y),
		Vector2(feet.x - 105 * grow, feet.y - 20),
		Vector2(feet.x + 105 * grow, feet.y - 20),
		Vector2(feet.x + 38, shoulder_y)
	])
	draw_colored_polygon(cape, Color(0.03, 0.20, 0.16, 0.88))
	for i in range(12):
		var yy := shoulder_y + 18 + i * 14.0
		var half_w := lerpf(38.0, 94.0 * grow, float(i) / 11.0)
		draw_line(Vector2(feet.x - half_w, yy), Vector2(feet.x + half_w, yy + sin(i) * 3), Color(0.27, 0.95, 0.61, 0.17), 2.0)

func _draw_take_closeup(progress: float) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("#050a11"))
	for i in range(11):
		var y := 100.0 + i * 53.0
		draw_line(Vector2(0, y), Vector2(1280, y - 80), Color(0.11, 0.58, 0.42, 0.08), 3.0)
	var pulse := 1.0 + progress * 0.055
	# O strip original tem bastante transparência sob os pés. Posicionar o
	# retângulo além da tela mantém o personagem inteiro e cria um close real.
	_draw_hero("idle", Vector2(640, 850), 5.0 * pulse, elapsed * 10.0, false)
	draw_circle(Vector2(630, 191), 4.0 + sin(elapsed * 14.0), Color(0.55, 1.0, 0.76, 0.78))
	draw_circle(Vector2(650, 191), 4.0 + sin(elapsed * 14.0), Color(0.55, 1.0, 0.76, 0.78))
	_draw_papers(Vector2(640, 320), 700, 350, elapsed * 1.6, 28, 0.55)

func _draw_take_loom_break(progress: float) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("#081a1b"))
	var center := Vector2(640, 340)
	var burst := ease(progress, -2.0)
	draw_circle(center, 80.0 + burst * 520.0, Color(0.67, 1.0, 0.78, 0.18))
	_draw_copier_loom(center, 1.0 - progress)
	for i in range(34):
		var angle := TAU * float(i) / 34.0 + sin(i * 4.0) * 0.11
		var start := center + Vector2(cos(angle), sin(angle)) * (50 + burst * 55)
		var end := center + Vector2(cos(angle), sin(angle)) * (130 + burst * 700)
		draw_line(start, end, EMERALD.lerp(PAPER, float(i % 4) / 5.0), 2.0 + i % 4)
	_draw_papers(center, 620 * burst, 320 * burst, elapsed * 2.0, 56, 1.0)

func _draw_copier_loom(center: Vector2, integrity: float) -> void:
	var alpha := clampf(integrity, 0.0, 1.0)
	draw_rect(Rect2(center.x - 150, center.y - 100, 300, 235), Color(0.18, 0.23, 0.24, alpha))
	draw_rect(Rect2(center.x - 120, center.y - 72, 240, 112), Color(0.06, 0.50, 0.35, alpha * 0.8), false, 8.0)
	for i in range(4):
		draw_rect(Rect2(center.x - 122, center.y + 62 + i * 32, 244, 24), Color(0.09, 0.13, 0.15, alpha), false, 3.0)

func _draw_take_catch(progress: float) -> void:
	_draw_speed_tunnel(progress, true)
	var center := Vector2(640, 555)
	_draw_hero("jump", center, 2.75, 3.0 + progress * 2.0, false)
	for side in [-1.0, 1.0]:
		var hand := center + Vector2(side * 75, -165)
		for i in range(9):
			var y := 60.0 + i * 75.0
			var edge := Vector2(0 if side < 0 else 1280, y)
			_draw_energy_ribbon(edge, hand, float(i) * 0.6 + elapsed, 3.0 + i % 3, 0.65)
	_draw_papers(Vector2(640, 330), 600, 280, elapsed * 2.0, 36, 0.72)

func _draw_take_pull(progress: float) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("#020807"))
	var center := Vector2(640, 558)
	for branch in range(28):
		var y := 35.0 + branch * 25.0
		var side := -1.0 if branch % 2 == 0 else 1.0
		var edge := Vector2(640 + side * 760, y)
		_draw_energy_ribbon(edge, center - Vector2(side * 52, 150), elapsed + branch * 0.31, 4.0 + branch % 4, 0.72)
	var lean := sin(progress * PI) * 25.0
	_draw_paper_coat(center + Vector2(lean, 0), 1.0)
	_draw_hero("run", center + Vector2(lean, 0), 2.55, elapsed * 14.0, true)
	_draw_red_tie(center + Vector2(lean + 4, -148), 1.2, elapsed * 2.0)
	_draw_papers(Vector2(640, 330), 650, 290, elapsed * 2.4, 54, 0.88)

func _draw_take_stairs(progress: float) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("#04100f"))
	_draw_paper_tree(Vector2(1030, 400), 0.28 + progress * 0.32, 0.24)
	for i in range(10):
		var x := 180.0 + i * 92.0
		var y := 620.0 - i * 39.0
		_draw_file_cabinet(Vector2(x, y), 0.73)
	var hero_pos := Vector2(250.0 + progress * 735.0, 575.0 - progress * 312.0)
	for side in [-1.0, 1.0]:
		for k in range(7):
			var edge := Vector2(-40 if side < 0 else 1320, 120 + k * 75)
			_draw_energy_ribbon(edge, hero_pos - Vector2(side * 36, 110), elapsed + k, 3.0, 0.58)
	_draw_paper_coat(hero_pos, 1.0)
	_draw_hero("walk", hero_pos, 1.82, elapsed * 12.0, false)
	_draw_red_tie(hero_pos - Vector2(-2, 108), 0.9, elapsed)

func _draw_take_throne(progress: float) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("#020807"))
	var reveal := ease(progress, -1.2)
	_draw_paper_tree(Vector2(640, 414), 0.78 + reveal * 0.25, 0.42 + reveal * 0.35)
	_draw_office_throne(Vector2(640, 584), reveal)
	_draw_paper_coat(Vector2(640, 567), 1.0)
	_draw_hero("land", Vector2(640, 545), 2.12, 1.0, false)
	for i in range(18):
		var angle := float(i) / 17.0 * PI + PI
		var tip := Vector2(640, 385) + Vector2(cos(angle) * 560, sin(angle) * 300)
		_draw_energy_ribbon(Vector2(640, 400), tip, elapsed + i, 3.0, 0.44)
	_draw_papers(Vector2(640, 330), 570, 310, elapsed * 0.35, 38, 0.68)

func _draw_paper_tree(root: Vector2, scale_f: float, alpha: float) -> void:
	for branch in range(38):
		var side := -1.0 if branch % 2 == 0 else 1.0
		var rank := float(branch) / 38.0
		var end := root + Vector2(side * (170 + rank * 560) * scale_f, -(90 + rank * 440) * scale_f + sin(branch * 2.1) * 64)
		_draw_energy_ribbon(root + Vector2(side * 8, -rank * 80), end, branch * 0.43 + elapsed * 0.18, 3.0 + branch % 5, alpha)

func _draw_office_throne(base: Vector2, reveal: float) -> void:
	draw_rect(Rect2(base.x - 115, base.y - 184, 230, 180), Color(0.31, 0.38, 0.38, 0.95))
	for row in range(4):
		for side in [-1.0, 1.0]:
			var x: float = base.x + float(side) * (65.0 + row * 22.0)
			var y: float = base.y - 20.0 - row * 44.0
			draw_rect(Rect2(x - 42, y - 34, 84, 34), Color(0.19, 0.25, 0.26, 1.0))
			draw_line(Vector2(x - 28, y - 17), Vector2(x + 28, y - 17), Color(0.76, 0.72, 0.55, 0.45), 2.0)
	# Um Dundie é o ápice do trono, não uma coroa copiada.
	draw_rect(Rect2(base.x - 10, base.y - 244, 20, 54), Color(0.96, 0.76, 0.25, reveal))
	draw_circle(Vector2(base.x, base.y - 252), 18.0, Color(1.0, 0.84, 0.34, reveal))
	draw_rect(Rect2(base.x - 28, base.y - 190, 56, 10), Color(0.67, 0.43, 0.17, reveal))

func _draw_file_cabinet(pos: Vector2, scale_f: float) -> void:
	var width := 132.0 * scale_f
	var height := 105.0 * scale_f
	draw_rect(Rect2(pos.x - width * 0.5, pos.y - height, width, height), Color("#394651"))
	for row in range(3):
		var y := pos.y - height + 6 + row * (height / 3.0)
		draw_rect(Rect2(pos.x - width * 0.43, y, width * 0.86, height / 3.0 - 8), Color("#202d36"), false, 2.0)
		draw_line(Vector2(pos.x - 15 * scale_f, y + 9), Vector2(pos.x + 15 * scale_f, y + 9), Color(0.82, 0.78, 0.62, 0.52), 2.0)

func _draw_hero(anim: String, feet: Vector2, scale_f: float, phase: float, flip: bool, modulate := Color.WHITE) -> void:
	var tex: Texture2D = hero_strips.get(anim)
	if tex == null:
		draw_rect(Rect2(feet.x - 18, feet.y - 96, 36, 96), Color(0.86, 0.89, 0.86, modulate.a))
		return
	var frames := 16
	if anim == "jump": frames = 6
	elif anim == "land": frames = 2
	var frame_width := float(tex.get_width()) / frames
	var frame_height := float(tex.get_height())
	var frame := int(floor(phase)) % frames
	var dest_width := frame_width * scale_f
	var dest_height := frame_height * scale_f
	var dest := Rect2(feet.x - dest_width * 0.5, feet.y - dest_height, dest_width, dest_height)
	var src := Rect2(frame * frame_width, 0, frame_width, frame_height)
	if flip:
		dest.position.x += dest.size.x
		dest.size.x *= -1.0
	draw_texture_rect_region(tex, dest, src, modulate)

func _draw_red_tie(anchor: Vector2, scale_f: float, phase: float) -> void:
	var wind := sin(phase * 5.0) * 8.0
	var points := PackedVector2Array([
		anchor, anchor + Vector2(8 + wind * 0.2, 25) * scale_f,
		anchor + Vector2(22 + wind, 58) * scale_f,
		anchor + Vector2(8 + wind * 0.5, 72) * scale_f
	])
	draw_polyline(points, Color("#c82d36"), 6.0 * scale_f, true)

func _draw_papers(center: Vector2, spread_x: float, spread_y: float, phase: float, count: int, alpha: float) -> void:
	for i in range(mini(count, paper_seeds.size())):
		var seed := paper_seeds[i]
		var x := center.x + (seed.x - 0.5) * spread_x + sin(phase * seed.z + i) * 30.0
		var y := center.y + (seed.y - 0.5) * spread_y + cos(phase * 0.7 + i * 1.7) * 20.0
		var width := 6.0 + seed.z * 7.0
		var height: float = 3.0 + absf(seed.w) * 7.0
		var color := PAPER if i % 4 else Color(0.30, 1.0, 0.70)
		color.a = alpha
		draw_rect(Rect2(x - width * 0.5, y - height * 0.5, width, height), color)
		draw_line(Vector2(x - width * 0.3, y), Vector2(x + width * 0.3, y + seed.w * 2.0), Color(0.12, 0.25, 0.24, alpha * 0.45), 1.0)

func _draw_energy_ribbon(from: Vector2, to: Vector2, phase: float, width: float, alpha: float) -> void:
	var points := PackedVector2Array()
	for i in range(13):
		var progress := float(i) / 12.0
		var point := from.lerp(to, progress)
		var normal := (to - from).orthogonal().normalized()
		point += normal * sin(progress * TAU * 2.0 + phase) * (8.0 + sin(phase * 0.3) * 4.0)
		points.append(point)
	draw_polyline(points, Color(0.16, 1.0, 0.61, alpha * 0.22), width * 3.4, true)
	draw_polyline(points, Color(0.53, 1.0, 0.72, alpha), width, true)

func _draw_film_finish(take: int, progress: float) -> void:
	for i in range(7):
		draw_rect(Rect2(i * 18, i * 10, 1280 - i * 36, 720 - i * 20), Color(0, 0, 0, 0.025), false, 18.0)
	for i in range(26):
		var seed := spark_seeds[i]
		var x := fmod(seed.x * 1280.0 + elapsed * 31.0 * seed.z, 1280.0)
		draw_rect(Rect2(x, seed.y * 720.0, 2, 2), Color(0.72, 1.0, 0.85, 0.10))
	draw_rect(Rect2(0, 0, 1280, 46), Color(0, 0, 0, 0.96))
	draw_rect(Rect2(0, 674, 1280, 46), Color(0, 0, 0, 0.96))
	var subtitle := _subtitle_for_take(take)
	if not subtitle.is_empty():
		var fade := minf(clampf(progress / 0.16, 0.0, 1.0), clampf((1.0 - progress) / 0.12, 0.0, 1.0))
		_draw_subtitle(subtitle, fade)
	draw_rect(Rect2(0, 716, 1280 * clampf(elapsed / TOTAL_DURATION, 0.0, 1.0), 4), EMERALD)
	_draw_pixel_text("[ESPAÇO] PAUSAR  •  [ESC] PULAR", Vector2(1090, 699), 12, Color(1, 1, 1, 0.42), true)

func _subtitle_for_take(take: int) -> String:
	var lines := [
		"Seis meses achando que eu era só mais um estagiário de passagem…",
		"…mas alguém precisa segurar tudo isso de pé. E agora eu sei quem."
	]
	return lines[take] if take >= 0 and take < lines.size() else ""

func _draw_subtitle(text: String, alpha: float) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_rect(Rect2(640 - width * 0.5 - 18, 612, width + 36, 38), Color(0.01, 0.03, 0.04, alpha * 0.78))
	draw_string(font, Vector2(0, 638), text, HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, Color(0.96, 0.96, 0.90, alpha))

func _draw_pixel_text(text: String, pos: Vector2, size: int, color: Color, centered: bool = false) -> void:
	var font := ThemeDB.fallback_font
	if centered:
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		draw_string(font, pos - Vector2(width * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	else:
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _draw_epilogue() -> void:
	var progress := clampf((elapsed - TOTAL_DURATION) / 1.0, 0.0, 1.0)
	draw_rect(Rect2(0, 0, 1280, 720), Color("#020706"))
	_draw_paper_tree(Vector2(640, 425), 0.92, 0.18 * progress)
	_draw_pixel_text("THE OFFICE CELLS", Vector2(640, 282), 39, Color(1.0, 0.84, 0.33, progress), true)
	_draw_pixel_text("A ÚLTIMA PÁGINA", Vector2(640, 329), 24, Color(0.33, 1.0, 0.70, progress), true)
	_draw_pixel_text("Todas as filiais continuam. O estagiário ficou para guardar as histórias.", Vector2(640, 392), 17, Color(0.86, 0.91, 0.88, progress * 0.92), true)
	_draw_pixel_text("[ESPAÇO / ENTER] VOLTAR A SCRANTON", Vector2(640, 505), 15, Color(1.0, 0.84, 0.33, progress), true)
