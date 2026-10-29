extends SceneTree
## Evidência dos glitches: abre o jogo, começa o final, pausa o diretor e dispara cada efeito
## isolado (ou cada ação: rasgo, mistura, chuva, soco), salvando um JPG no pico.
## Precisa de janela. Uso:
##   godot --path . --script res://tools/glitch/capturar_efeitos.gd -- <pasta> <grupo> [sala]
## grupos: tela · sprites · ui · mundo · rasgos · mistura · chuva · soco · <id de efeito>
## sala: gabinete (padrão) ou corredor

const MAIN_SCENE := preload("res://scenes/main.tscn")
const GRUPOS := {
	"tela": ["rgb_split", "h_tear", "scanlines_crt", "vhs_tracking", "pixelate", "datamosh", "block_corrupt",
		"color_invert_swap", "ghost_trails", "static_noise", "wave_warp", "mirror_fold", "radial_zoom_blur",
		"dead_pixels", "frame_hold", "res_drop", "bloom_pulse", "lut_swap", "letterbox_pulse", "pixel_sort"],
	"sprites": ["sprite_ghost", "sprite_frame_glitch", "missing_texture", "tile_corrupt", "t_pose_stretch",
		"sprite_palette_corrupt", "sprite_dissolve", "zorder_flicker", "clone_npc", "scale_pop"],
	"ui": ["text_corrupt", "hud_shake_offset", "fake_error_window", "fake_bsod", "fps_counter_bug", "debug_leak",
		"speaker_swap", "achievement_gag", "cursor_ghost"],
	"mundo": ["gravity_flip", "phase_through", "camera_hitch", "light_flicker", "world_tilt", "prop_morph",
		"parallax_desync", "rubber_band", "time_pocket", "physics_zone"],
}
const ACOES := {
	"rasgos": [
		{"do": "rift", "type": "slash", "size": 0.12, "life": 3.0, "inner": "soturno"},
		{"do": "rift", "type": "crack", "size": 0.16, "life": 3.0, "inner": "minecraft"},
		{"do": "rift", "type": "portal_irregular", "size": 0.22, "life": 3.0, "inner": "ssf2"},
		{"do": "rift", "type": "vertical_seam", "size": 0.3, "life": 3.0, "inner": "gta"},
		{"do": "rift", "type": "horizontal_tear", "size": 0.25, "life": 3.0, "inner": "flash2d"},
		{"do": "rift", "type": "shatter_hole", "size": 0.18, "life": 3.0, "inner": "void"},
		{"do": "rift", "type": "pixel_dissolve", "size": 0.18, "life": 3.0, "inner": "dev"},
		{"do": "rift", "type": "scanline_gap", "size": 0.3, "life": 3.0, "inner": "gta"},
	],
	"mistura": [
		{"do": "mix", "shape": "split_v", "width": 0.3, "realities": ["soturno"], "dur": 4.0},
		{"do": "mix", "shape": "strips", "realities": ["flash2d", "alien"], "dur": 4.0},
		{"do": "mix", "shape": "voronoi", "patches": 3, "realities": ["soturno", "flash2d", "alien"], "dur": 4.0},
		{"do": "mix", "shape": "circles", "realities": ["void"], "dur": 4.0},
		{"do": "mix", "shape": "interlace", "realities": ["dev"], "dur": 4.0},
		{"do": "mix", "shape": "checker", "realities": ["flash2d"], "dur": 4.0},
		{"do": "mix", "shape": "blobs", "realities": ["alien"], "dur": 4.0},
		{"do": "mix", "shape": "bleed", "realities": ["soturno"], "dur": 4.0},
	],
	"chuva": [
		{"do": "rain", "pattern": "single"},
		{"do": "rain", "pattern": "shower", "rate": 3.0, "dur": 3.0},
		{"do": "rain", "pattern": "avalanche"},
		{"do": "rain", "pattern": "boss_drop"},
	],
	"soco": [{"do": "punch", "debug": true}],
}

var out := "/tmp/glitch_ev"
var game: Node
var manager: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else out
	var grupo := args[1] if args.size() > 1 else "tela"
	var sala := args[2] if args.size() > 2 else "gabinete"
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	game = MAIN_SCENE.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game._cancel_gta_cameo()
	var s = game.sacrificio
	for m in ["cracha_recepcao", "dossies_cultura", "celula_dourada", "seguranca_aprovada", "crise_resolvida", "operacoes_liberadas"]:
		game.completed_missions[m] = true
	if sala == "corredor":
		s.start_from_datacenter(900.0)
		s.phase = "alarme"
		await _espera(0.2)
		s.phase = "corredor"
	else:
		s.start_alarm()
	await _espera(2.6)
	manager = s.glitch
	manager.director.paused = true
	manager.set_intensity(0.7, 0.0)
	_limpa()
	if grupo == "painel":
		manager.debug.shown = true
		manager.debug.visible = true
		for id in ["rgb_split", "h_tear", "block_corrupt", "sprite_ghost"]:
			manager.request(id, {"force": true, "dur": 3.0})
		await _espera(0.6)
		_salva("%s/painel_debug.jpg" % out)
		quit(0)
		return
	if ACOES.has(grupo):
		var i := 0
		for acao in ACOES[grupo]:
			_limpa()
			manager._on_action(acao)
			var espera := 1.2 if grupo != "soco" else 0.0
			if grupo == "soco":
				for at in [0.6, 1.4, 2.0, 2.45, 2.6, 2.9, 3.4, 4.2, 5.4, 7.0]:
					await _espera_ate(at)
					_salva("%s/soco_%04.1f.jpg" % [out, at])
			else:
				await _espera(espera)
				_salva("%s/%s_%d_%s.jpg" % [out, grupo, i, String(acao.get("type", acao.get("shape", acao.get("pattern", ""))))])
			i += 1
	else:
		var ids: Array = GRUPOS.get(grupo, [grupo])
		for id in ids:
			_limpa()
			var fx: Dictionary = manager.request(id, {"force": true, "dur": 1.6})
			if fx.is_empty():
				print("recusado: ", id)
				continue
			await _espera(0.55)
			_salva("%s/%s.jpg" % [out, id])
	quit(0)


var _t0 := 0.0


func _espera_ate(at: float) -> void:
	if _t0 == 0.0:
		_t0 = Time.get_ticks_msec() / 1000.0
	while Time.get_ticks_msec() / 1000.0 - _t0 < at:
		await process_frame


func _espera(seg: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < seg * 1000.0:
		await process_frame


func _limpa() -> void:
	for k in range(manager.active.size() - 1, -1, -1):
		if manager.active[k].id != "dead_pixels":
			manager._release(k)
	manager._on_action({"do": "close_rifts", "now": true})
	manager._on_action({"do": "end_mix", "now": true})


func _salva(path: String) -> void:
	var img := root.get_texture().get_image()
	img.resize(640, 360, Image.INTERPOLATE_BILINEAR)
	img.save_jpg(path, 0.82)
	print("salvo ", path.get_file())
