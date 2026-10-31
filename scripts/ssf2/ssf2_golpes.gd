extends RefCounted
## Especiais: a parte dos scripts de quadro do SWF que não é literal — contas com variáveis do clipe e com as
## teclas — portada à mão por "<id>:<rótulo>". O resto (setXSpeed/setYSpeed literais, updateAttackStats,
## toHelpless, timers, ouvintes) roda direto da linha do tempo extraída (tools/ssf2/luta_scripts.py). Cada função
## cita a classe e o método do clipe (DAT162 Meta Knight, DAT230 Ganondorf, DAT357 Mario); os números são os do
## script. Fonte de cada comportamento: docs/ssf2/especiais.md.


## No lugar do script do quadro q, quando a condição dele não é literal; true = o script extraído não roda.
static func substitui_quadro(l: RefCounted, q: int) -> bool:
	match "%s:%s" % [l.id, l.anim]:
		"meta_knight:a", "estagiario:a_rajada":
			# Jab_26.frame3/5/7/9/11/13/14 (DAT162): if (pressed2 || controls.BUTTON2 || !looped) { pressed1 =
			# pressed2 = false; looped = true; stancePlayFrame("again") } else stancePlayFrame("finish")
			if q in [2, 4, 6, 8, 10, 12, 13]:
				if bool(l.var_clipe("pressed2", false)) or l.segura("BUTTON2") or not bool(l.var_clipe("looped", false)):
					l.var_clipe_set("pressed1", false)
					l.var_clipe_set("pressed2", false)
					l.var_clipe_set("looped", true)
					l._ir_para("again", 0)
				else:
					l._ir_para("finish", 0)
				return true
	return false


## Antes do script do quadro q do rótulo atual.
static func quadro(l: RefCounted, q: int) -> void:
	match "%s:%s" % [l.id, l.anim]:
		"meta_knight:b", "meta_knight:b_air":
			# NeutralSpecial_82: cada volta no rótulo "loop" conta para o tornadoCheck
			var rot: Dictionary = l.linha_atual().get("rotulos", {})
			if q == int(rot.get("loop", -1)) or q == int(rot.get("loop2", -1)):
				l.var_clipe_set("timesLooped", float(l.var_clipe("timesLooped", 0)) + 1.0)
		"estagiario:b_up":
			# USpecial_34.frame1/frame4 (Mario): ângulo atan(26/18) e ±angleAlt com a direção; mínimo 45° no frame4
			if q == 0:
				l.var_clipe_set("angle", rad_to_deg(atan(26.0 / 18.0)))
			if q == 0 or q == 3:
				var a := float(l.var_clipe("angle", 55.3))
				var alt := float(l.var_clipe("angleAlt", 5.5))
				if (l.face > 0 and l.segura("LEFT")) or (l.face < 0 and l.segura("RIGHT")):
					a += alt
				if (l.face > 0 and l.segura("RIGHT")) or (l.face < 0 and l.segura("LEFT")):
					a -= alt
				if q == 3 and a < 45.0:
					a = 45.0
				l.var_clipe_set("angle", a)


## Depois do script do quadro q (o que o script faz com um valor calculado).
static func depois_do_quadro(l: RefCounted, q: int) -> void:
	match "%s:%s" % [l.id, l.anim]:
		"estagiario:b_forward_carregado", "estagiario:b_forward_carregado_air":
			# SSpecial_38.frame7 (Pikachu, DAT362): na 1ª volta do "loop1", createTimer(1, -1, checkFire); a cada
			# volta, xSpeed + 1
			if q == 6:
				if not bool(l.var_clipe("prepIt", false)):
					l.var_clipe_set("prepIt", true)
					l._comando(["createTimer", 1, -1, ["get", "checkFire"]], 0)
				l.var_clipe_set("xSpeed", float(l.var_clipe("xSpeed", 18)) + 1.0)
			# SSpecial_38.frame14: dmg = getAttackBoxStat(1, "damage") + 5 * curCharge / maxCharge (carga até o máximo)
			if q == 13:
				var m := maxf(1.0, float(l._atk.get("carga_max", 45)))
				var c := minf(float(l.var_clipe("curCharge", 0)), m)
				var base := float(((l._atk.get("dados", {}) as Dictionary).get("attackBoxes", {}) as Dictionary) \
					.get("attackBox", {}).get("damage", 0.0))
				l._comando(["updateAttackBoxStats", 1, {"damage": base + 5.0 * c / m}], 0)
		"estagiario:b":
			# NSpecial_32.frame9 (Mario): fireProjectile("mario_fireball", 22, -20)
			if q == 8:
				l.disparar_projetil("mario_fireball", 22.0, -20.0)


## Rotina chamada por createTimer/addEventListener que precisa de conta; devolve true se tratou.
static func rotina(l: RefCounted, nome: String) -> bool:
	var chave := "%s:%s:%s" % [l.id, l.anim, nome]
	match chave:
		"meta_knight:b:tornadoCheck", "meta_knight:b_air:tornadoCheck":
			_tornado_check(l)
			return true
		"meta_knight:b_forward:steer", "meta_knight:b_forward_air:steer":
			_steer(l)
			return true
		"meta_knight:a:checkControls", "estagiario:a_rajada:checkControls":
			# Jab_26.checkControls (DAT162): solto -> pressed1; apertado de novo depois disso -> pressed2
			if not l.segura("BUTTON2"):
				l.var_clipe_set("pressed1", true)
			if bool(l.var_clipe("pressed1", false)) and l.segura("BUTTON2"):
				l.var_clipe_set("pressed2", true)
			return true
		"estagiario:b_forward_carregado:checkFire", "estagiario:b_forward_carregado_air:checkFire":
			# SSpecial_38.checkFire (DAT362): curCharge + 1; solto o especial ou carga no máximo -> "attack"
			l.var_clipe_set("curCharge", float(l.var_clipe("curCharge", 0)) + 1.0)
			if not l.segura("BUTTON1") or float(l.var_clipe("curCharge", 0)) >= float(l._atk.get("carga_max", 45)):
				l._comando(["destroyTimer", ["get", "checkFire"]], 0)
				l._ir_para("attack", 0)
			return true
		"estagiario:b_up:moveIt":
			_move_it(l)
			return true
	return false


# NeutralSpecial_82.tornadoCheck (DAT162): cada toque novo no especial sobe 5,9; parado por mais de 5 quadros
# depois de duas voltas, termina
static func _tornado_check(l: RefCounted) -> void:
	var b1: bool = l.segura("BUTTON1")
	if not b1:
		l.var_clipe_set("released", true)
	if b1 and bool(l.var_clipe("released", false)):
		l.var_clipe_set("endTime", 0)
		l.var_clipe_set("released", false)
		l.vel.y = -5.9
	else:
		l.var_clipe_set("endTime", float(l.var_clipe("endTime", 0)) + 1.0)
		if float(l.var_clipe("endTime", 0)) > 5.0 and float(l.var_clipe("timesLooped", 0)) > 1.0:
			l.parar_timer("tornadoCheck")
			l.parar_timer("effects")
			l.ir_para("end3" if bool(l.global("useWings")) else "end")


# SideSpecial_88.steer (DAT162): a broca perde decel por quadro (mínimo 3) e gira accel com cima/baixo, até
# 90 ± maxVar; no chão não desce
static func _steer(l: RefCounted) -> void:
	var speed := float(l.var_clipe("speed", 15)) - float(l.var_clipe("decel", 0.45))
	if speed < 3.0:
		speed = 3.0
	l.var_clipe_set("speed", speed)
	var ang := float(l.var_clipe("angle", 90))
	var accel := float(l.var_clipe("accel", 2))
	var mx := float(l.var_clipe("maxVar", 40))
	if l.segura("UP"):
		ang += accel
	if l.segura("DOWN"):
		ang -= accel
	if ang > 90.0 + mx:
		ang = 90.0 + mx
	elif ang < 90.0 - mx:
		ang = 90.0 - mx
	if l.no_chao and ang < 90.0:
		ang = 90.0
	l.var_clipe_set("angle", ang)
	l.vel.x = speed * sin(deg_to_rad(ang)) * l.face
	l.vel.y = speed * cos(deg_to_rad(ang))
	if ang <= 90.0:
		l.soltar_do_chao()
		l.mudar_golpe({"air_ease": 0})
	else:
		l.mudar_golpe({"air_ease": -1})


# USpecial_34.moveIt (DAT357, Mario): anda speed na direção do ângulo
static func _move_it(l: RefCounted) -> void:
	var speed := float(l.var_clipe("speed", 25))
	var ang := float(l.var_clipe("angle", 55.3))
	l.vel.x = speed * cos(deg_to_rad(ang)) * l.face
	l.vel.y = -speed * sin(deg_to_rad(ang))
	if l.vel.y < 0.0 and l.no_chao:
		l.soltar_do_chao()
