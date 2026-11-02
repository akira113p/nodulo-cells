extends SceneTree
## Fotos do sistema do jogo (precisa de janela). Não grava na pasta Imagens nem nas opções de quem joga. Uso:
##   godot --path . --script res://tools/sistema/fotos_sistema.gd -- <pasta> <certificado|mosaico|tutorial|opcoes>

const MAIN := preload("res://scenes/main.tscn")
const Certificado := preload("res://scripts/sistema/certificado.gd")
const Celulas := preload("res://scripts/andares/celulas_logica.gd")
const Assets := preload("res://scripts/world/dc_assets.gd")

var game: Node
var pasta := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	pasta = args[0] if args.size() > 0 else "/tmp/sistema"
	var modo := args[1] if args.size() > 1 else "certificado"
	DirAccess.make_dir_recursive_absolute(pasta)
	root.size = Vector2i(1280, 720)
	game = MAIN.instantiate()
	root.add_child(game)
	for i in 5:
		await process_frame
	game._cancel_gta_cameo()
	game.sistema.grava_opcoes = false
	match modo:
		"certificado":
			await _certificado()
		"mosaico":
			await _mosaico()
		"tutorial":
			await _tutorial()
		"opcoes":
			await _opcoes()
		"glifos":
			await _glifos()
		"elevador":
			await _elevador()
		"aranha":
			await _aranha()
	game.queue_free()
	await create_timer(0.3).timeout
	quit(0)


func _foto(nome: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [pasta, nome])


func _certificado() -> void:
	for c in Celulas.lista():
		game.completed_missions[String(c["missao"])] = true
	game.andares.feitos = {"seguranca": {"acertos": 3, "total": 4}, "crise": {"acertos": 5, "total": 6}, "gabinete": {"acertos": 4, "total": 5}}
	for k in 7:
		game.dc_elevator._visited[k] = true
	var d: Dictionary = Certificado.conteudo(game)
	var img: Image = await Certificado.renderizar(game, d)
	if img == null:
		printerr("sem janela: nada renderizado")
		return
	img.save_png("%s/certificado.png" % pasta)


func _mosaico() -> void:
	var tr = game.sistema.transicao_genero()
	tr.tocar("mosaico")
	tr.set_process(false)
	for p in [0.05, 0.4, 0.7]:
		tr.t = float(p) * tr.duracao()
		tr._process(0.0)
		await process_frame
		await _foto("mosaico_%02d" % int(float(p) * 100.0))


func _tutorial() -> void:
	var t = game.sistema.iniciar_tutorial()
	await create_timer(0.6).timeout
	t.alimentar({"correr": true}, 0.4)
	await process_frame
	await _foto("tutorial_1_correr")
	t.alimentar({"correr": true}, 0.5)
	await process_frame
	await _foto("tutorial_2_muito_bem")


## Os caracteres que as fontes bitmap não têm (• › ↑↓ … ★ ✓ ▶) em cada fonte do jogo, para ver que nenhum sai como quadrado.
func _glifos() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 100
	var n := Node2D.new()
	n.draw.connect(func():
		n.draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.06, 0.09))
		var y := 40.0
		for nome in ["adys_27", "adys_18", "adys_12", "dosis_27", "dosis_18", "berylium_27", "berylium_48"]:
			n.draw_string(Assets.font(nome), Vector2(30, y), "%s: a • b – c — d › ↑↓ → ▶ ◀ … ★ ✓ ⚠ ♪ ● □ ◄ █▓▒░▀▄▌▐" % nome, HORIZONTAL_ALIGNMENT_LEFT, -1, Assets.font_size(nome), Color.WHITE)
			y += float(Assets.font_size(nome)) + 26.0)
	cl.add_child(n)
	root.add_child(cl)
	await create_timer(0.3).timeout
	await _foto("glifos")


func _elevador() -> void:
	var el = game.dc_elevator
	game.completed_missions = {"cracha_recepcao": true, "notebook_configurado": true}
	el.menu_open = true
	el.selected = 3
	await create_timer(0.8).timeout
	await _foto("elevador_planta")
	el.menu_open = false
	el._target = 4
	el.from_floor = 0
	el.to_floor = 4
	el.rise_out = 99.0
	el.rise_in = 99.0
	el.state = "rise_out"
	for p in [0.08, 0.2, 0.35, 0.45]:
		el.t = float(p) * 2.0 * 99.0
		await create_timer(0.4).timeout
		await _foto("elevador_viagem_%02d" % int(float(p) * 100.0))
	el.state = "rise_in"
	for p in [0.6, 0.85, 0.95]:
		el.t = (float(p) - 0.5) * 2.0 * 99.0
		await create_timer(0.4).timeout
		await _foto("elevador_viagem_%02d" % int(float(p) * 100.0))
	el.state = ""


func _aranha() -> void:
	game._preview_sacrificio()
	await create_timer(1.5).timeout
	var g = game.sacrificio.glitch
	if not g.running:
		g.start()
	g.set_intensity(0.8, 0.0)
	var fx = g.request("spider_verse", {"dur": 8.0, "force": true, "p": {"split": 8.0, "fps": 12.0, "burst": 1.0}})
	print("ARANHA efeito=", not fx.is_empty(), " amp=", g.amp("spider_verse"), " clock=", g.clock)
	for k in 10:
		await create_timer(0.085).timeout
		await _foto("aranha_%02d" % k)
	print("ARANHA quadro_relativo=", g.sprites.aranha_quadro_relativo(), " quadrinho_forca=", game.sistema.quadrinho.forca)


func _opcoes() -> void:
	game.sistema.abrir_opcoes()
	await create_timer(0.4).timeout
	game.sistema.painel.linha = 5
	await process_frame
	await _foto("opcoes")
