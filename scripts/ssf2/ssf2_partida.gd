extends RefCounted
## Partida do SSF2: os lutadores no palco, os acertos entre eles e os eventos de cada passo. A cada passo
## cada lutador roda o próprio Character.PERFORMALL (ssf2_lutador.gd) e depois as caixas de golpe de cada
## um são testadas contra as caixas de dano dos outros, como o Character.attackCollisionTest →
## reactionHit (takeDamage na vítima, handleHit no atacante). Lutador 0 é o estagiário; 1 é o chefe.

const SSF2Lutador := preload("res://scripts/ssf2/ssf2_lutador.gd")
const SSF2Dados := preload("res://scripts/ssf2/ssf2_dados.gd")
const SSF2Motor := preload("res://scripts/ssf2/ssf2_motor.gd")

var palco: RefCounted
var lutadores: Array = []
var tick := 0
var fase := "pronto"
var eventos: Array = []
var acertos: Array = []  # por vítima: {rótulo do golpe: quantas vezes acertou}
var projeteis: Array = []  # {"dono", "pos", "vel", "dados", "vida", "face", "stale", "golpe", "id", "quiques"}
var vencedor := -1
var perigos: RefCounted = null  # ssf2_apps_caindo (o ssf2_cena cria quando o andar tem "perigos")
var _fase_t := 0
var _duracao := {}  # fase → passos (do clipe countdownTimer do DAT67: 3-2-1, GO e GAME)
var _uid_projetil := 0


func _init(p: RefCounted, ids: Array, vidas: int = 2) -> void:
	palco = p
	for i in ids.size():
		var l = SSF2Lutador.new(SSF2Dados.lutador(String(ids[i])), p, i, 1 if i == 0 else -1)
		l.vidas = vidas
		var chave := "p%d" % (i + 1)
		var e: Vector2 = p.entradas.get(chave, Vector2(400.0 + 200.0 * i, 300.0))
		if i == 0:
			e.y -= 150.0  # o estagiário cai do alto até a entrada p1
		l.posicionar(e)
		l.entrar()
		lutadores.append(l)
		acertos.append({})
	var misc: Dictionary = SSF2Dados.comum().get("misc", {})
	_duracao = {"pronto": int((misc.get("contagem", {}) as Dictionary).get("quadros", 90)),
		"vai": int((misc.get("vai", {}) as Dictionary).get("quadros", 20)),
		"game": int((misc.get("game", {}) as Dictionary).get("quadros", 64))}
	eventos.append({"t": "fase", "fase": "pronto"})


func passo(entradas: Array) -> void:
	eventos.clear()
	tick += 1
	_narrador()
	var vale := fase == "vai" or fase == "luta"
	if vale:
		for l in lutadores:
			if l.cs == SSF2Lutador.ENTRANCE:
				l.posicionar(l.pos)
	for i in lutadores.size():
		var e: Dictionary = entradas[i] if vale and i < entradas.size() and entradas[i] is Dictionary else SSF2Dados.entrada_vazia()
		lutadores[i].passo(e)
	_segurar_agarrados()
	_agarroes()
	_arremessos()
	_acertos()
	_novos_projeteis()
	_mover_projeteis()
	if perigos != null and fase == "luta":
		eventos.append_array(perigos.passo(self))
	if vale:
		_kos()
	for l in lutadores:
		eventos.append_array(l.eventos)
	_avancar_fase()


## Passos desde que a fase atual começou (o quadro do countdownTimer que o placar mostra).
func passos_na_fase() -> int:
	return _fase_t


## Só para testes: põe o lutador fora do limite de KO de baixo.
func forcar_ko(i: int) -> void:
	var l = lutadores[i]
	l.posicionar(Vector2(l.pos.x, palco.limite_ko.end.y + 50.0))


# o narrador do countdownTimer: 3, 2, 1 a cada terço do pronto e GO no vai; GAME no fim
func _narrador() -> void:
	if fase != "pronto":
		return
	var terco := int(_duracao["pronto"] / 3)
	if _fase_t == 0:
		eventos.append({"t": "som", "id": "narrator_countdown3"})
	elif _fase_t == terco:
		eventos.append({"t": "som", "id": "narrator_countdown2"})
	elif _fase_t == 2 * terco:
		eventos.append({"t": "som", "id": "narrator_countdown1"})


func _mudar_fase(nova: String) -> void:
	fase = nova
	_fase_t = 0
	eventos.append({"t": "fase", "fase": nova})
	match nova:
		"vai":
			eventos.append({"t": "som", "id": "narrator_go"})
			for l in lutadores:
				if l.cs == SSF2Lutador.ENTRANCE:
					l.posicionar(l.pos)
		"game":
			eventos.append({"t": "som", "id": "narrator_game"})
		"fim":
			eventos.append({"t": "som", "id": "narrator_winner"})


func _avancar_fase() -> void:
	_fase_t += 1
	match fase:
		"pronto":
			if _fase_t >= int(_duracao["pronto"]):
				_mudar_fase("vai")
		"vai":
			if _fase_t >= int(_duracao["vai"]):
				_mudar_fase("luta")
		"game":
			if _fase_t >= int(_duracao["game"]):
				_mudar_fase("fim")


# Character.m_checkDeath: fora do limite de KO dos lados ou de baixo morre; por cima só quem foi lançado (KO
# estrela); dois saindo no mesmo passo na última vida → vence o estagiário
func _kos() -> void:
	for l in lutadores:
		if l.cs in [SSF2Lutador.DEAD, SSF2Lutador.REVIVAL, SSF2Lutador.STAR_KO, SSF2Lutador.SCREEN_KO]:
			continue
		var lado: String = palco.fora_do_ko(l.pos)
		if lado == "":
			continue
		if lado == "cima" and not (l.cs in [SSF2Lutador.FLYING, SSF2Lutador.TUMBLE_FALL, SSF2Lutador.INJURED]):
			continue
		var onde: Vector2 = l.pos
		eventos.append({"t": "ko", "lutador": l.indice, "lado": lado, "pos": onde, "quadros": l.atraso_de_renascer()})
		eventos.append({"t": "som", "id": "starkosound" if lado == "cima" else "deathExplosion"})
		eventos.append({"t": "efeito", "id": "deathMC_p%d" % (l.indice + 1), "pos": onde.clamp(palco.limite_camera.position,
			palco.limite_camera.end), "face": 1, "escala": 1.0, "lado": lado, "lutador": l.indice})
		eventos.append({"t": "tremor", "forca": 10})
		l.ko(palco.renascer.get("p%d" % (l.indice + 1), palco.entradas.get("p%d" % (l.indice + 1), onde)))
	if fase != "luta":
		return
	var vivos := []
	for l in lutadores:
		if l.vidas > 0:
			vivos.append(l.indice)
	if vivos.size() <= 1:
		vencedor = int(vivos[0]) if vivos.size() == 1 else 0
		_mudar_fase("game")


# SSF2API.fireProjectile: os pedidos de projétil dos lutadores entram no palco
func _novos_projeteis() -> void:
	for l in lutadores:
		for ev in l.eventos:
			if String(ev.get("t", "")) != "projetil":
				continue
			var d: Dictionary = ev["dados"]
			_uid_projetil += 1
			projeteis.append({"dono": l.indice, "pos": ev["pos"], "vel": Vector2(float(d.get("xspeed", 0.0)) * int(ev["face"]),
				float(d.get("yspeed", 0.0))), "dados": d, "vida": int(d.get("time_max", 60)), "face": int(ev["face"]),
				"stale": float(ev.get("stale", 1.05)), "golpe": String(ev.get("golpe", "b")), "id": _uid_projetil, "quiques": 0})


# SSF2Projectile: anda xspeed, cai com gravity até maxgravity, quica no chão com bounce × bounce_decay a cada
# quique, some no time_max, na parede ou no primeiro acerto
func _mover_projeteis() -> void:
	for pr in projeteis.duplicate():
		var d: Dictionary = pr["dados"]
		pr["vida"] = int(pr["vida"]) - 1
		var v: Vector2 = pr["vel"]
		v.y = minf(v.y + float(d.get("gravity", 0.0)), float(d.get("maxgravity", 99.0)))
		var de: Vector2 = pr["pos"]
		var para := de + v
		if palco.solido_em(Vector2(para.x, de.y - 2.0)):
			projeteis.erase(pr)
			continue
		if v.y > 0.0:
			var c: Dictionary = palco.chao_sob(para.x, de.y, para.y, false)
			if not c.is_empty():
				para.y = float(c["y"])
				v.y = -float(d.get("bounce", 0.0)) * pow(float(d.get("bounce_decay", 1.0)), int(pr["quiques"]))
				pr["quiques"] = int(pr["quiques"]) + 1
		pr["pos"] = para
		pr["vel"] = v
		if int(pr["vida"]) <= 0 or palco.fora_do_ko(para) != "":
			projeteis.erase(pr)
			continue
		if _projetil_acerta(pr):
			projeteis.erase(pr)


func _projetil_acerta(pr: Dictionary) -> bool:
	var d: Dictionary = pr["dados"]
	var w := float(d.get("width", 10.0))
	var h := float(d.get("height", 10.0))
	var corpo_p := Rect2(Vector2(pr["pos"]) - Vector2(w, h) * 0.5, Vector2(w, h))
	var caixas: Dictionary = ((d.get("attack_idle", {}) as Dictionary).get("attackBoxes", {}) as Dictionary)
	if caixas.is_empty():
		return false
	var g := SSF2Motor.ataque_completo(caixas.get("attackBox", caixas.values()[0]))
	g["staleMultiplier"] = float(pr["stale"])
	g["isForward"] = int(pr["face"]) > 0
	g["xloc"] = Vector2(pr["pos"]).x
	g["yloc"] = Vector2(pr["pos"]).y
	var dono = lutadores[int(pr["dono"])]
	for v in lutadores:
		if v == dono or not v.pode_ser_atingido():
			continue
		for c in v.caixas_dano():
			if not corpo_p.intersects(c):
				continue
			if v.no_escudo():
				v.receber_no_escudo(g, null)
				return true
			var area := corpo_p.intersection(c)
			var r: Dictionary = v.receber_golpe(g, null, area)
			if r.is_empty():
				return false
			dono.acertou_projetil(String(pr["golpe"]), int(pr["id"]))
			var conta: Dictionary = acertos[v.indice]
			conta[String(pr["golpe"])] = int(conta.get(String(pr["golpe"]), 0)) + 1
			eventos.append({"t": "acerto", "atacante": dono.indice, "vitima": v.indice, "golpe": String(pr["golpe"]),
				"caixa": "projetil", "dano": r["dano"], "kb": r["kb"], "angulo": r["angulo"], "velocidade": r["velocidade"],
				"hitstun": r["hitstun"], "hitlag": r["hitlag"], "pos": area.get_center()})
			return true
	return false


# Character.repositionGrabbedCharacter: o agarrado fica no touchBox de quem agarra
func _segurar_agarrados() -> void:
	for a in lutadores:
		if a.agarrando != null and a.agarrando.cs == SSF2Lutador.CAUGHT:
			a.agarrando.pos = a.ponto_de_agarre()


# Character.attackCollisionTest: GRAB × HIT → reactionGrab
func _agarroes() -> void:
	for a in lutadores:
		var garras: Array = a.caixas_agarre()
		if garras.is_empty():
			continue
		for v in lutadores:
			if v == a:
				continue
			var pegou := false
			for gr in garras:
				for c in v.caixas_dano():
					if (gr as Rect2).intersects(c):
						pegou = a.prender(v)
						break
				if pegou:
					break
			if pegou:
				_segurar_agarrados()
				break


# o golpe do arremesso acerta quem está agarrado (o SSF2 posiciona o agarrado dentro da caixa do arremesso)
func _arremessos() -> void:
	for a in lutadores:
		var golpes: Array = a.golpe_de_arremesso()
		if golpes.is_empty():
			continue
		var v = a.agarrando
		if v == null or v.ja_recebeu(a.id_do_golpe()):
			continue
		var g: Dictionary = golpes[0]
		var golpe := String(a.golpe_atual)
		a.agarrando = null
		var area := Rect2(v.pos - Vector2(4, 30), Vector2(8, 8))
		var r: Dictionary = v.receber_golpe(g["dados"], a, area)
		if not r.is_empty():
			a.acertou(v, g["dados"])
			var conta: Dictionary = acertos[v.indice]
			conta[golpe] = int(conta.get(golpe, 0)) + 1
			eventos.append({"t": "acerto", "atacante": a.indice, "vitima": v.indice, "golpe": golpe, "caixa": g["caixa"],
				"dano": r["dano"], "kb": r["kb"], "angulo": r["angulo"], "velocidade": r["velocidade"],
				"hitstun": r["hitstun"], "hitlag": r["hitlag"], "pos": area.get_center()})


# Character.attackCollisionTest / reactionHit: cada golpe acerta cada vítima uma vez por instância (AttackID);
# o refreshRate e o refreshAttackID dos scripts criam instâncias novas
func _acertos() -> void:
	for a in lutadores:
		var golpes: Array = a.caixas_ataque()
		if golpes.is_empty():
			continue
		for v in lutadores:
			if v == a or not v.pode_ser_atingido() or v.ja_recebeu(a.id_do_golpe()):
				continue
			var corpo: Array = v.caixas_dano()
			var feito := false
			for g in golpes:
				var r_golpe: Rect2 = g["rect"]
				for c in corpo:
					if not r_golpe.intersects(c):
						continue
					var area := r_golpe.intersection(c)
					var golpe := String(a.golpe_atual)
					if v.no_escudo():
						# ATTACK × SHIELD (Character.reactionShield → takeShieldDamage)
						v.receber_no_escudo(g["dados"], a)
						feito = true
						break
					var r: Dictionary = v.receber_golpe(g["dados"], a, area)
					if not r.is_empty():
						a.acertou(v, g["dados"])
						var conta: Dictionary = acertos[v.indice]
						conta[golpe] = int(conta.get(golpe, 0)) + 1
						eventos.append({"t": "acerto", "atacante": a.indice, "vitima": v.indice, "golpe": golpe,
							"caixa": g["caixa"], "dano": r["dano"], "kb": r["kb"], "angulo": r["angulo"],
							"velocidade": r["velocidade"], "hitstun": r["hitstun"], "hitlag": r["hitlag"],
							"pos": area.get_center()})
					feito = true
					break
				if feito:
					break
