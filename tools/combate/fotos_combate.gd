extends SceneTree
## Fotos do combate do Subsolo (precisa de janela). Uso:
##   godot --path . --script res://tools/combate/fotos_combate.gd -- <pasta>
## Grava: entrega (cena dos NPCs), elenco (os 7 monstros lado a lado), golpe (combo) e labirinto (monstros nas salas geradas).

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Inimigo := preload("res://scripts/combate/inimigo.gd")

var out := "/tmp/combate_fotos"
var game: Node
var sub: Node
var cb: Node2D


func _initialize() -> void:
	call_deferred("_run")


func _foto(nome: String) -> void:
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out, nome])


## Espera (em tempo real) até a condição valer ou estourar o limite.
func _esperar(cond: Callable, limite: float) -> void:
	var t := 0.0
	while not cond.call() and t < limite:
		await create_timer(0.05).timeout
		t += 0.05


## Avança a cena até o passo `n` (pula as falas pelo meio, como o Enter faria).
func _ate_passo(n: int) -> void:
	while cb.entrega.ativa and cb.entrega._passo < n:
		cb.entrega._proximo()
	await create_timer(0.05).timeout


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else out
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	game = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	var s = game.sacrificio
	s.phase = "subsolo"
	game.load_room(game.config["salas"].size() - 1, 170.0)
	sub = s.subsolo
	sub.pular_cena()
	cb = sub.combate
	# a cena dos NPCs: o estagiário anda, os balões, o item voando, os cartões, o fim
	sub.entrar("antecamara", 1100.0)
	sub.pular_cena()
	cb.entrega.resetar()
	game.player.position = Vector2(1160.0, game.ground_y)
	await create_timer(0.5).timeout
	_foto("entrega_1_andando")
	await _esperar(func(): return cb.entrega._fase == "fala", 8.0)
	await _esperar(func(): return cb.entrega._rev > float(cb.entrega._total) * 0.55, 8.0)
	_foto("entrega_2_balao")
	await _ate_passo(1)
	await _esperar(func(): return cb.entrega._rev > float(cb.entrega._total) * 0.6, 8.0)
	_foto("entrega_3_estagiario")
	await _ate_passo(2)
	await _esperar(func(): return cb.entrega._rev >= float(cb.entrega._total), 8.0)
	_foto("entrega_4_colecionador")
	await _ate_passo(4)
	await _esperar(func(): return cb.entrega._item_estado == "voo" and cb.entrega._item_t > 0.3, 12.0)
	_foto("entrega_5_item_voando")
	await _esperar(func(): return cb.entrega._item_estado == "erguido" and cb.entrega._item_t > 0.35, 4.0)
	_foto("entrega_6_cartao_abridor")
	await _ate_passo(6)
	await _esperar(func(): return cb.entrega._item_estado == "erguido" and cb.entrega._item_t > 0.35, 12.0)
	_foto("entrega_7_cartao_estilingue")
	await _ate_passo(8)
	await _esperar(func(): return cb.entrega._item_estado == "erguido" and cb.entrega._item_t > 0.35, 12.0)
	_foto("entrega_8_cartao_cafe")
	await _ate_passo(13)
	await _esperar(func(): return cb.entrega._rev > float(cb.entrega._total) * 0.5, 8.0)
	_foto("entrega_9_ultima_fala")
	cb.entrega._rev = float(cb.entrega._total)
	cb.entrega._proximo()
	await create_timer(0.25).timeout
	_foto("entrega_10_fim")
	await create_timer(1.2).timeout
	_foto("entrega_11_depois")
	if cb.entrega.ativa:
		cb.entrega._terminar(false)
	# o elenco inteiro no hub
	sub.entrar("hub", 300.0)
	sub.pular_cena()
	sub.invulneravel(999.0)
	cb.inimigos.clear()
	var xs := 700.0
	for id in ["zumbi", "arqueiro", "granadeiro", "corredor", "lacerador", "escorpiao", "verme"]:
		var m := Inimigo.new(id, cb.dados["inimigos"][id], xs, game.ground_y)
		m.estado = "inerte"
		m.dir = -1
		cb.inimigos.append(m)
		xs += 150.0
	game.player.position = Vector2(450.0, game.ground_y)
	game.player.facing = 1
	await create_timer(1.5).timeout
	_foto("elenco")
	# o combo
	cb.inimigos.clear()
	var z := Inimigo.new("zumbi", cb.dados["inimigos"]["zumbi"], 560.0, game.ground_y)
	z.estado = "inerte"
	cb.inimigos.append(z)
	game.player.position = Vector2(470.0, game.ground_y)
	game.player.facing = 1
	await create_timer(0.5).timeout
	cb._espada()
	await create_timer(0.2).timeout
	_foto("golpe_1")
	cb._espada()
	await create_timer(0.45).timeout
	_foto("golpe_2")
	await create_timer(0.5).timeout
	cb._arco()
	await create_timer(0.3).timeout
	_foto("arco")
	# um zumbi atacando de verdade
	cb.inimigos.clear()
	var z2 := Inimigo.new("zumbi", cb.dados["inimigos"]["zumbi"], 620.0, game.ground_y)
	cb.inimigos.append(z2)
	sub._inv_estrela = 0.0
	sub.vida = 100.0
	game.player.position = Vector2(470.0, game.ground_y)
	await create_timer(1.3).timeout
	_foto("aviso")
	# o labirinto gerado
	sub.entrar("corredor_racks", 150.0)
	sub.pular_cena()
	sub.invulneravel(999.0)
	await create_timer(0.6).timeout
	var alvo = null
	for m in cb.inimigos:
		if alvo == null or m.pos.x < alvo.pos.x:
			alvo = m
	if alvo != null:
		game.player.position = Vector2(alvo.pos.x - 220.0, alvo.pos.y)
		game.player.velocity = Vector2.ZERO
		await create_timer(1.0).timeout
		_foto("labirinto")
	print("monstros no labirinto: ", cb.inimigos.size())
	quit(0)
