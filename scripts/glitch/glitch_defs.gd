extends RefCounted
## Catálogo dos efeitos de glitch (seção 7 do prompt mestre). Cada entrada:
##   kind   screen | sprite | ui | world | audio | fx
##   pri    P0 | P1 | P2
##   group  exclusão mútua ("" = nenhum) · heavy  classe pesada (um por vez, menos no clímax)
##   cost   pontos de orçamento (teto 100) · tier  0 barato · 1 médio · 2 caro
##   min_i  intensidade mínima · cd  cooldown (s) · max  simultâneos · flashes  por ativação
##   red    escala no modo "Reduzir efeitos" (0 = desligado) · caps  tetos no modo reduzido
##   dur    [mín, máx] em s · p  parâmetros {nome: [mín, máx]} · sfx  som pareado ("" = mudo)

const KINDS := ["screen", "sprite", "ui", "world", "audio", "fx"]

const DEFS := {
	# ---------------------------------------------------------------- tela
	"rgb_split": {"kind": "screen", "pri": "P0", "group": "", "heavy": false, "cost": 4, "tier": 0, "min_i": 0.05, "cd": 0.3, "max": 1, "flashes": 0,
		"red": 0.5, "caps": {"amount": 3.0, "jitter": 0.0}, "dur": [0.1, 2.0], "p": {"amount": [1.0, 12.0], "jitter": [0.0, 1.0], "mode": [0.0, 2.0]}, "sfx": "data_chirps"},
	"h_tear": {"kind": "screen", "pri": "P0", "group": "", "heavy": false, "cost": 4, "tier": 0, "min_i": 0.15, "cd": 0.35, "max": 1, "flashes": 0,
		"red": 0.5, "caps": {"amp": 0.02, "rate": 6.0}, "dur": [0.05, 0.6], "p": {"bands": [8.0, 64.0], "amp": [0.005, 0.15], "prob": [0.05, 0.4], "rate": [6.0, 24.0]}, "sfx": "static_burst"},
	"scanlines_crt": {"kind": "screen", "pri": "P0", "group": "", "heavy": false, "cost": 3, "tier": 0, "min_i": 0.08, "cd": 1.0, "max": 1, "flashes": 0,
		"red": 0.6, "caps": {"scan": 0.2, "curve": 0.0}, "dur": [1.0, 6.0], "p": {"scan": [0.1, 0.5], "curve": [0.0, 0.15], "vig": [0.1, 0.5]}, "sfx": ""},
	"vhs_tracking": {"kind": "screen", "pri": "P1", "group": "", "heavy": false, "cost": 6, "tier": 1, "min_i": 0.25, "cd": 3.0, "max": 1, "flashes": 0,
		"red": 0.5, "caps": {"jitter": 0.0}, "dur": [0.5, 4.0], "p": {"band": [0.03, 0.12], "speed": [0.1, 0.6], "jitter": [0.2, 1.0]}, "sfx": "static_burst"},
	"pixelate": {"kind": "screen", "pri": "P0", "group": "pixel", "heavy": false, "cost": 5, "tier": 0, "min_i": 0.2, "cd": 1.0, "max": 1, "flashes": 0,
		"red": 0.5, "caps": {"block": 8.0}, "dur": [0.1, 1.5], "p": {"block": [2.0, 64.0], "local": [0.0, 1.0]}, "sfx": "data_chirps"},
	"pixel_sort": {"kind": "screen", "pri": "P2", "group": "", "heavy": true, "cost": 20, "tier": 2, "min_i": 0.4, "cd": 5.0, "max": 1, "flashes": 0,
		"red": 0.0, "caps": {}, "dur": [0.2, 1.5], "p": {"steps": [8.0, 48.0], "lo": [0.2, 0.4], "hi": [0.7, 0.95]}, "sfx": "bitcrush"},
	"datamosh": {"kind": "screen", "pri": "P1", "group": "feedback", "heavy": true, "cost": 18, "tier": 2, "min_i": 0.45, "cd": 4.0, "max": 1, "flashes": 0,
		"red": 0.0, "caps": {}, "dur": [0.3, 3.0], "p": {"prob": [0.1, 0.7], "mv": [4.0, 40.0]}, "sfx": "stutter_repeat"},
	"block_corrupt": {"kind": "screen", "pri": "P0", "group": "", "heavy": false, "cost": 6, "tier": 0, "min_i": 0.3, "cd": 0.8, "max": 1, "flashes": 0,
		"red": 0.4, "caps": {"prob": 0.08, "swap": 0.0}, "dur": [0.1, 1.5], "p": {"prob": [0.05, 0.5], "size": [8.0, 64.0], "swap": [0.0, 1.0]}, "sfx": "static_burst"},
	"color_invert_swap": {"kind": "screen", "pri": "P0", "group": "invert", "heavy": false, "cost": 4, "tier": 0, "min_i": 0.3, "cd": 1.5, "max": 1, "flashes": 0,
		"red": 0.35, "caps": {"amount": 0.35}, "dur": [0.05, 0.6], "p": {"amount": [0.4, 1.0], "radius": [0.08, 0.22]}, "sfx": "data_chirps"},
	"ghost_trails": {"kind": "screen", "pri": "P1", "group": "feedback", "heavy": false, "cost": 10, "tier": 1, "min_i": 0.3, "cd": 3.0, "max": 1, "flashes": 0,
		"red": 0.6, "caps": {"k": 0.6}, "dur": [0.3, 3.0], "p": {"k": [0.6, 0.93]}, "sfx": ""},
	"static_noise": {"kind": "screen", "pri": "P0", "group": "", "heavy": false, "cost": 2, "tier": 0, "min_i": 0.05, "cd": 0.5, "max": 1, "flashes": 0,
		"red": 0.35, "caps": {"alpha": 0.12}, "dur": [0.2, 4.0], "p": {"alpha": [0.04, 0.4]}, "sfx": "static_burst"},
	"wave_warp": {"kind": "screen", "pri": "P0", "group": "", "heavy": false, "cost": 3, "tier": 0, "min_i": 0.2, "cd": 1.0, "max": 1, "flashes": 0,
		"red": 0.2, "caps": {"amp": 0.004}, "dur": [0.3, 3.0], "p": {"amp": [0.001, 0.03], "freq": [10.0, 80.0]}, "sfx": ""},
	"mirror_fold": {"kind": "screen", "pri": "P1", "group": "", "heavy": false, "cost": 4, "tier": 0, "min_i": 0.4, "cd": 3.0, "max": 1, "flashes": 0,
		"red": 0.0, "caps": {}, "dur": [0.2, 2.0], "p": {"axis": [0.3, 0.7], "width": [0.05, 0.25]}, "sfx": "data_chirps"},
	"radial_zoom_blur": {"kind": "screen", "pri": "P1", "group": "", "heavy": false, "cost": 8, "tier": 1, "min_i": 0.35, "cd": 1.0, "max": 1, "flashes": 0,
		"red": 0.25, "caps": {"strength": 0.015}, "dur": [0.1, 1.0], "p": {"strength": [0.01, 0.06]}, "sfx": ""},
	"dead_pixels": {"kind": "screen", "pri": "P0", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.0, "cd": 0.5, "max": 1, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [9999.0, 9999.0], "p": {"count": [1.0, 40.0]}, "sfx": ""},
	"frame_hold": {"kind": "screen", "pri": "P0", "group": "freeze", "heavy": false, "cost": 3, "tier": 0, "min_i": 0.3, "cd": 1.0, "max": 1, "flashes": 0,
		"red": 0.5, "caps": {"frames": 2.0}, "dur": [0.03, 0.14], "p": {"frames": [2.0, 8.0]}, "sfx": "stutter_repeat"},
	"res_drop": {"kind": "screen", "pri": "P1", "group": "pixel", "heavy": false, "cost": 4, "tier": 0, "min_i": 0.3, "cd": 2.0, "max": 1, "flashes": 0,
		"red": 0.5, "caps": {"factor": 2.0}, "dur": [0.1, 1.0], "p": {"factor": [2.0, 8.0]}, "sfx": "bitcrush"},
	"bloom_pulse": {"kind": "screen", "pri": "P0", "group": "", "heavy": false, "cost": 6, "tier": 1, "min_i": 0.2, "cd": 0.8, "max": 1, "flashes": 0,
		"red": 0.5, "caps": {"intensity": 0.6}, "dur": [0.1, 1.0], "p": {"intensity": [0.3, 2.0]}, "sfx": ""},
	"lut_swap": {"kind": "screen", "pri": "P0", "group": "lut", "heavy": false, "cost": 3, "tier": 0, "min_i": 0.3, "cd": 2.0, "max": 1, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [0.5, 6.0], "p": {"reality": [1.0, 3.0]}, "sfx": "reality_stems"},
	"letterbox_pulse": {"kind": "screen", "pri": "P1", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.5, "cd": 2.0, "max": 1, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [0.4, 3.0], "p": {"h": [0.04, 0.12]}, "sfx": ""},
	"shockwave": {"kind": "screen", "pri": "P0", "group": "", "heavy": true, "cost": 10, "tier": 0, "min_i": 0.0, "cd": 0.3, "max": 2, "flashes": 0,
		"red": 0.5, "caps": {"chroma": 0.0}, "dur": [0.7, 0.7], "p": {"strength": [0.02, 0.05], "chroma": [0.004, 0.01]}, "sfx": ""},
	"flash_hit": {"kind": "screen", "pri": "P0", "group": "", "heavy": false, "cost": 2, "tier": 0, "min_i": 0.0, "cd": 0.6, "max": 4, "flashes": 1,
		"red": 0.2, "caps": {"alpha": 0.1}, "dur": [0.033, 0.066], "p": {"alpha": [0.3, 0.5], "radius": [0.12, 0.2]}, "sfx": ""},
	# ---------------------------------------------------------------- sprites e tiles
	"sprite_ghost": {"kind": "sprite", "pri": "P0", "group": "", "heavy": false, "cost": 3, "tier": 0, "min_i": 0.15, "cd": 1.0, "max": 1, "flashes": 0,
		"red": 0.6, "caps": {"copies": 2.0}, "dur": [0.3, 2.0], "p": {"copies": [2.0, 6.0], "delay": [0.04, 0.12]}, "sfx": "data_chirps"},
	"sprite_frame_glitch": {"kind": "sprite", "pri": "P0", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.02, "cd": 0.8, "max": 2, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [0.02, 0.25], "p": {"frames": [1.0, 6.0]}, "sfx": ""},
	"missing_texture": {"kind": "sprite", "pri": "P0", "group": "", "heavy": false, "cost": 2, "tier": 0, "min_i": 0.15, "cd": 0.6, "max": 3, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [0.05, 0.6], "p": {}, "sfx": "data_chirps"},
	"tile_corrupt": {"kind": "sprite", "pri": "P0", "group": "", "heavy": false, "cost": 5, "tier": 0, "min_i": 0.2, "cd": 2.0, "max": 1, "flashes": 0,
		"red": 0.5, "caps": {"radius": 3.0}, "dur": [0.5, 4.0], "p": {"radius": [1.0, 12.0]}, "sfx": "static_burst"},
	"t_pose_stretch": {"kind": "sprite", "pri": "P1", "group": "", "heavy": false, "cost": 2, "tier": 0, "min_i": 0.4, "cd": 2.0, "max": 1, "flashes": 0,
		"red": 0.0, "caps": {}, "dur": [0.03, 0.15], "p": {"sx": [0.5, 2.2], "sy": [0.5, 1.8]}, "sfx": "data_chirps"},
	"sprite_palette_corrupt": {"kind": "sprite", "pri": "P1", "group": "", "heavy": false, "cost": 2, "tier": 0, "min_i": 0.2, "cd": 1.5, "max": 1, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [0.1, 1.0], "p": {"hue": [0.1, 0.9]}, "sfx": ""},
	"sprite_dissolve": {"kind": "sprite", "pri": "P1", "group": "", "heavy": false, "cost": 4, "tier": 0, "min_i": 0.4, "cd": 3.0, "max": 1, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [0.3, 1.2], "p": {}, "sfx": "data_chirps"},
	"zorder_flicker": {"kind": "sprite", "pri": "P1", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.3, "cd": 1.0, "max": 1, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [0.03, 0.1], "p": {}, "sfx": ""},
	"clone_npc": {"kind": "sprite", "pri": "P1", "group": "", "heavy": false, "cost": 4, "tier": 0, "min_i": 0.4, "cd": 4.0, "max": 1, "flashes": 0,
		"red": 0.5, "caps": {"count": 2.0}, "dur": [1.0, 4.0], "p": {"count": [1.0, 4.0]}, "sfx": "data_chirps"},
	"scale_pop": {"kind": "sprite", "pri": "P1", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.3, "cd": 1.0, "max": 1, "flashes": 0,
		"red": 0.5, "caps": {"scale": 1.25}, "dur": [0.1, 0.4], "p": {"scale": [0.6, 1.8]}, "sfx": ""},
	# ---------------------------------------------------------------- interface
	"text_corrupt": {"kind": "ui", "pri": "P0", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.02, "cd": 0.8, "max": 1, "flashes": 0,
		"red": 1.0, "caps": {"prob": 0.1}, "dur": [0.1, 0.4], "p": {"prob": [0.02, 0.5]}, "sfx": "data_chirps"},
	"hud_shake_offset": {"kind": "ui", "pri": "P0", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.1, "cd": 0.5, "max": 1, "flashes": 0,
		"red": 0.25, "caps": {"px": 3.0}, "dur": [0.1, 0.8], "p": {"px": [2.0, 12.0]}, "sfx": ""},
	"fake_error_window": {"kind": "ui", "pri": "P0", "group": "", "heavy": false, "cost": 2, "tier": 0, "min_i": 0.3, "cd": 2.5, "max": 4, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [1.0, 2.5], "p": {}, "sfx": "ui_error_beeps"},
	"fake_bsod": {"kind": "ui", "pri": "P1", "group": "bsod", "heavy": true, "cost": 8, "tier": 0, "min_i": 0.7, "cd": 9999.0, "max": 1, "flashes": 1,
		"red": 0.0, "caps": {}, "dur": [0.4, 1.2], "p": {}, "sfx": "ui_error_beeps"},
	"fps_counter_bug": {"kind": "ui", "pri": "P1", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.1, "cd": 6.0, "max": 1, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [1.0, 2.0], "p": {}, "sfx": ""},
	"debug_leak": {"kind": "ui", "pri": "P1", "group": "", "heavy": false, "cost": 4, "tier": 0, "min_i": 0.5, "cd": 8.0, "max": 1, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [1.0, 4.0], "p": {}, "sfx": ""},
	"speaker_swap": {"kind": "ui", "pri": "P2", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.25, "cd": 4.0, "max": 1, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [0.2, 1.0], "p": {}, "sfx": ""},
	"achievement_gag": {"kind": "ui", "pri": "P1", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.3, "cd": 10.0, "max": 1, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [2.0, 2.0], "p": {}, "sfx": ""},
	"cursor_ghost": {"kind": "ui", "pri": "P2", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.4, "cd": 8.0, "max": 1, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [1.0, 3.0], "p": {}, "sfx": ""},
	# ---------------------------------------------------------------- mundo e jogo
	"gravity_flip": {"kind": "world", "pri": "P0", "group": "gravity", "heavy": false, "cost": 6, "tier": 0, "min_i": 0.4, "cd": 5.0, "max": 1, "flashes": 0,
		"red": 0.0, "caps": {}, "dur": [0.3, 1.2], "p": {"scale": [-1.0, -0.6]}, "sfx": "filter_sweep"},
	"phase_through": {"kind": "world", "pri": "P1", "group": "", "heavy": false, "cost": 2, "tier": 0, "min_i": 0.35, "cd": 2.0, "max": 1, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [0.3, 1.0], "p": {}, "sfx": ""},
	"camera_hitch": {"kind": "world", "pri": "P0", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.2, "cd": 1.0, "max": 1, "flashes": 0,
		"red": 0.25, "caps": {"snap": 6.0}, "dur": [0.05, 0.3], "p": {"snap": [6.0, 24.0]}, "sfx": ""},
	"frame_loop": {"kind": "world", "pri": "P1", "group": "freeze", "heavy": true, "cost": 8, "tier": 1, "min_i": 0.5, "cd": 4.0, "max": 1, "flashes": 0,
		"red": 0.0, "caps": {}, "dur": [0.2, 0.8], "p": {}, "sfx": "stutter_repeat"},
	"time_pocket": {"kind": "world", "pri": "P2", "group": "", "heavy": false, "cost": 4, "tier": 0, "min_i": 0.5, "cd": 6.0, "max": 1, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [2.0, 8.0], "p": {"radius": [0.1, 0.3], "scale": [0.25, 2.0]}, "sfx": ""},
	"physics_zone": {"kind": "world", "pri": "P1", "group": "", "heavy": false, "cost": 3, "tier": 0, "min_i": 0.5, "cd": 3.0, "max": 2, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [3.0, 20.0], "p": {}, "sfx": "reality_stems"},
	"rubber_band": {"kind": "world", "pri": "P1", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.4, "cd": 2.0, "max": 1, "flashes": 0,
		"red": 0.0, "caps": {}, "dur": [0.1, 0.4], "p": {}, "sfx": ""},
	"parallax_desync": {"kind": "world", "pri": "P1", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.25, "cd": 2.0, "max": 1, "flashes": 0,
		"red": 0.5, "caps": {"amp": 4.0}, "dur": [0.5, 3.0], "p": {"amp": [4.0, 18.0]}, "sfx": ""},
	"light_flicker": {"kind": "world", "pri": "P0", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.1, "cd": 1.0, "max": 1, "flashes": 0,
		"red": 0.5, "caps": {"depth": 0.1, "hz": 2.0}, "dur": [0.2, 2.0], "p": {"depth": [0.15, 0.4], "hz": [1.0, 3.0]}, "sfx": ""},
	"world_tilt": {"kind": "world", "pri": "P1", "group": "tilt", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.6, "cd": 3.0, "max": 1, "flashes": 0,
		"red": 0.25, "caps": {"deg": 3.0}, "dur": [0.3, 2.0], "p": {"deg": [3.0, 15.0]}, "sfx": ""},
	"prop_morph": {"kind": "world", "pri": "P1", "group": "", "heavy": false, "cost": 2, "tier": 0, "min_i": 0.3, "cd": 2.0, "max": 2, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [0.3, 2.0], "p": {}, "sfx": "data_chirps"},
	# ---------------------------------------------------------------- áudio
	"bitcrush": {"kind": "audio", "pri": "P0", "group": "", "heavy": false, "cost": 2, "tier": 0, "min_i": 0.2, "cd": 1.0, "max": 1, "flashes": 0,
		"red": 0.5, "caps": {"drive": 0.3}, "dur": [0.1, 3.0], "p": {"drive": [0.3, 0.9]}, "sfx": ""},
	"stutter_repeat": {"kind": "audio", "pri": "P0", "group": "", "heavy": false, "cost": 2, "tier": 0, "min_i": 0.3, "cd": 1.0, "max": 1, "flashes": 0,
		"red": 0.0, "caps": {}, "dur": [0.1, 0.6], "p": {"ms": [40.0, 250.0]}, "sfx": ""},
	"pitch_wobble": {"kind": "audio", "pri": "P0", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.2, "cd": 1.0, "max": 1, "flashes": 0,
		"red": 0.5, "caps": {"semitones": 2.0}, "dur": [0.2, 2.0], "p": {"semitones": [1.0, 7.0]}, "sfx": ""},
	"static_burst": {"kind": "audio", "pri": "P0", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.05, "cd": 0.2, "max": 2, "flashes": 0,
		"red": 0.5, "caps": {}, "dur": [0.05, 0.3], "p": {"db": [-30.0, -12.0]}, "sfx": ""},
	"dropout": {"kind": "audio", "pri": "P0", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.3, "cd": 2.0, "max": 1, "flashes": 0,
		"red": 0.0, "caps": {}, "dur": [0.06, 0.22], "p": {}, "sfx": ""},
	"reverse_snip": {"kind": "audio", "pri": "P1", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.3, "cd": 1.0, "max": 1, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [0.15, 0.4], "p": {}, "sfx": ""},
	"filter_sweep": {"kind": "audio", "pri": "P0", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.2, "cd": 0.5, "max": 1, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [0.3, 2.0], "p": {"to_hz": [300.0, 1200.0]}, "sfx": ""},
	"stereo_chaos": {"kind": "audio", "pri": "P2", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.5, "cd": 3.0, "max": 1, "flashes": 0,
		"red": 0.0, "caps": {}, "dur": [0.5, 3.0], "p": {}, "sfx": ""},
	"reality_stems": {"kind": "audio", "pri": "P1", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.3, "cd": 0.5, "max": 1, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [0.5, 20.0], "p": {}, "sfx": ""},
	"glass_shatter": {"kind": "audio", "pri": "P0", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.0, "cd": 0.1, "max": 3, "flashes": 0,
		"red": 0.7, "caps": {}, "dur": [0.5, 1.5], "p": {}, "sfx": ""},
	"sub_impact": {"kind": "audio", "pri": "P0", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.0, "cd": 0.1, "max": 2, "flashes": 0,
		"red": 0.5, "caps": {}, "dur": [0.6, 1.2], "p": {}, "sfx": ""},
	"data_chirps": {"kind": "audio", "pri": "P0", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.0, "cd": 0.15, "max": 3, "flashes": 0,
		"red": 0.25, "caps": {}, "dur": [0.02, 0.08], "p": {"db": [-30.0, -14.0]}, "sfx": ""},
	"ui_error_beeps": {"kind": "audio", "pri": "P0", "group": "", "heavy": false, "cost": 1, "tier": 0, "min_i": 0.0, "cd": 0.3, "max": 2, "flashes": 0,
		"red": 1.0, "caps": {}, "dur": [0.3, 0.3], "p": {}, "sfx": ""},
}

const REQUIRED := ["kind", "pri", "group", "heavy", "cost", "tier", "min_i", "cd", "max", "flashes", "red", "caps", "dur", "p", "sfx"]


## Erros do catálogo (vazio = válido). Chamado no carregamento, nunca em tempo de jogo.
static func validate(defs: Dictionary) -> PackedStringArray:
	var errs := PackedStringArray()
	for id in defs:
		var d: Dictionary = defs[id]
		for k in REQUIRED:
			if not d.has(k):
				errs.append("%s: falta '%s'" % [id, k])
		if errs.size() > 0:
			continue
		if not KINDS.has(d.kind):
			errs.append("%s: kind '%s' inválido" % [id, d.kind])
		if int(d.tier) < 0 or int(d.tier) > 2:
			errs.append("%s: tier fora de 0..2" % id)
		if (d.dur as Array).size() != 2 or float(d.dur[0]) > float(d.dur[1]):
			errs.append("%s: dur inválida" % id)
		var sfx := String(d.sfx)
		if sfx != "" and not defs.has(sfx):
			errs.append("%s: som pareado '%s' não existe" % [id, sfx])
		for pk in d.p:
			var r: Array = d.p[pk]
			if r.size() != 2 or float(r[0]) > float(r[1]):
				errs.append("%s: parâmetro %s inválido" % [id, pk])
	return errs
