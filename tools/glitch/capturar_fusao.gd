extends SceneTree
## Evidência da fusão de realidades (scripts/glitch/glitch_fusao.gd): abre o jogo no corredor do
## Data Center, pausa o roteiro, põe o estagiário no lugar de cada peça e salva os quadros-chave
## (chão de blocos, os bugs do minerador, o vigia no escuro, o GTA carregando, o carro, a luta e o
## screen KO, a estabilização). Precisa de janela. Uso:
##   godot --path . --script res://tools/glitch/capturar_fusao.gd -- <pasta> [peca]
## peca: minecraft · minerador · vigia · gta · carro · faixa (trânsito: semáforo, táxi, voo, DEMITIDO) · smash · estabiliza · tudo (padrão)

const MAIN_SCENE := preload("res://scenes/main.tscn")

var out := "/tmp/fusao_ev"
var game: Node
var manager: Node
var fusao: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else out
	var peca := args[1] if args.size() > 1 else "tudo"
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	game = MAIN_SCENE.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game._cancel_gta_cameo()
	var s = game.sacrificio
	for m in ["cracha_recepcao", "dossies_cultura", "notebook_configurado", "celula_dourada", "seguranca_aprovada", "crise_resolvida", "aprovacao_diretor"]:
		game.completed_missions[m] = true
	s.start_from_datacenter(420.0)
	s.phase = "alarme"
	await _espera(0.2)
	s.phase = "corredor"
	await _espera(2.4)
	manager = s.glitch
	manager.director.paused = true
	manager.set_intensity(0.3, 0.0)
	fusao = manager.fusao
	# o estagiário não anda sozinho e as quedas de luz aleatórias ficam longe
	s._dip_timer = 999.0
	if peca in ["minecraft", "tudo"]:
		await _minecraft()
	if peca in ["minerador", "tudo"]:
		await _minerador()
	if peca in ["vigia", "tudo"]:
		await _vigia()
	if peca in ["gta", "carro", "tudo"]:
		await _gta_carro()
	if peca in ["faixa", "tudo"]:
		await _faixa()
	if peca in ["carga", "tudo"]:
		await _carga()
	if peca in ["smash", "tudo"]:
		await _smash()
	if peca in ["estabiliza", "tudo"]:
		await _estabiliza()
	quit(0)


func _poe(x: float) -> void:
	game.player.position = Vector2(x, game.ground_y)
	game.player.velocity = Vector2.ZERO
	await _espera(0.35)


func _minecraft() -> void:
	fusao._reset()
	await _poe(470.0)
	fusao.start("minecraft")
	_marca()
	for at in [0.25, 0.7, 1.1, 2.6]:
		await _espera_ate(at)
		_salva("minecraft_%03.1f" % at)


func _minerador() -> void:
	if fusao._cols.is_empty():
		fusao.start("minecraft")
		await _espera(2.0)
	await _poe(820.0)
	fusao.start("minerador")
	await _espera(0.25)
	_salva("minerador_nasce")
	await _espera(0.8)
	for m in ["anda", "trava", "helice", "cabeca", "elastico", "afunda"]:
		fusao._mi.x = 560.0
		fusao._next_mode(m)
		fusao._mi.mode_len = 99.0
		await _espera(0.45 if m != "elastico" else 0.62)
		_salva("minerador_%s" % m)
	fusao._mi.dir = 1.0
	fusao._mi.dest = float(fusao.cfg.minerador.patrulha[1])
	fusao._mi.x = fusao._mi.dest - 4.0
	fusao._next_mode("anda")
	await _espera(0.3)
	_salva("minerador_parede")


func _vigia() -> void:
	await _poe(430.0)
	fusao.start("vigia")
	_marca()
	for at in [0.15, 0.6, 1.2, 1.55, 2.2]:
		await _espera_ate(at)
		_salva("vigia_%03.1f" % at)


func _gta_carro() -> void:
	await _poe(1050.0)
	fusao.start("gta")
	_marca()
	for at in [0.08, 0.3, 0.6, 1.8]:
		await _espera_ate(at)
		_salva("gta_%03.1f" % at)
	await _espera(0.9)
	fusao.start("carro")
	_marca()
	for at in [0.35, 0.75, 1.05, 1.35, 1.6, 2.1, 2.7, 3.1]:
		await _espera_ate(at)
		_salva("carro_%03.1f" % at)
	await _espera(2.6)
	_salva("carro_depois")


func _faixa() -> void:
	if fusao.gta_meta.is_empty():
		fusao.start("gta")
		await _espera(2.0)
	await _poe(1300.0)
	fusao.start("faixa")
	_marca()
	game.player.position.x = 1360.0
	for at in [0.3, 0.9, 1.5, 2.0, 2.5, 3.0, 3.3, 3.6, 3.9, 4.3, 4.8, 5.4, 6.0, 6.8]:
		await _espera_ate(at)
		_salva("faixa_%03.1f" % at)
	var t0 := Time.get_ticks_msec()
	while fusao.transito.ativo() and Time.get_ticks_msec() - t0 < 12000:
		await process_frame
	_salva("faixa_depois")


func _carga() -> void:
	await _poe(900.0)
	fusao.carregando_estagiario()
	await _espera(0.3)
	_salva("carga_estagiario")
	fusao._carga_fim()


func _smash() -> void:
	await _poe(1300.0)
	fusao.start("smash")
	_marca()
	for at in [0.3, 0.9, 1.45, 1.9, 2.8, 3.2, 3.45, 3.75, 4.3, 4.9, 5.6, 6.4]:
		await _espera_ate(at)
		_salva("smash_%03.1f" % at)


func _estabiliza() -> void:
	if fusao._cols.is_empty():
		fusao.start("minecraft")
		fusao.start("gta")
		await _espera(2.8)
	await _poe(760.0)
	fusao.start("estabiliza")
	_marca()
	for at in [0.2, 0.45, 0.8, 1.4]:
		await _espera_ate(at)
		_salva("estabiliza_%03.1f" % at)


var _t0 := -1.0


## Marca o começo de uma peça; _espera_ate conta a partir daqui.
func _marca() -> void:
	_t0 = Time.get_ticks_msec() / 1000.0


func _espera_ate(at: float) -> void:
	while Time.get_ticks_msec() / 1000.0 - _t0 < at:
		await process_frame


func _espera(seg: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < seg * 1000.0:
		await process_frame


func _salva(nome: String) -> void:
	var img := root.get_texture().get_image()
	img.resize(960, 540, Image.INTERPOLATE_BILINEAR)
	img.save_jpg("%s/%s.jpg" % [out, nome], 0.85)
	print("salvo ", nome)
