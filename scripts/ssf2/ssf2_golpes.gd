extends RefCounted
## Especiais: a parte dos scripts de quadro do SWF que não é literal — contas com variáveis do clipe e com as
## teclas — portada à mão por "<id>:<rótulo>". O resto (setXSpeed/setYSpeed literais, updateAttackStats,
## toHelpless, timers, ouvintes) roda direto da linha do tempo extraída (tools/ssf2/luta_scripts.py). Cada função
## cita a classe e o método do clipe (DAT162 Meta Knight, DAT230 Ganondorf, DAT357 Mario); os números são os do
## script. Fonte de cada comportamento: docs/ssf2/especiais.md.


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
