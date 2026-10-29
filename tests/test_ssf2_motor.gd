extends SceneTree

# Fórmulas do motor do SSF2 (data/run, Utils.as e Character), portadas da desmontagem AVM2:
# valores calculados à mão a partir das próprias instruções.

const M := preload("res://scripts/ssf2/ssf2_motor.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for secao in ["_recuo", "_hitstun_hitlag", "_outros", "_stale", "_ataque_padrao"]:
		if call(secao) != true:
			expect(false, "seção %s não terminou (erro de script?)" % secao)
	if falhas > 0:
		push_error("SSF2_MOTOR falhou: %d" % falhas)
		quit(1)
		return
	print("SSF2_MOTOR ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)


func perto(a: float, b: float, tol: float, msg: String) -> void:
	expect(absf(a - b) <= tol, "%s (%f, esperado %f)" % [msg, a, b])


func _recuo() -> bool:
	perto(M.knockback(100, 10, 0, 10, 0, 100, false, 1, 1), 36.4, 1e-6, "recuo simples")
	perto(M.knockback(100, 10, 0, 10, 50, 100, false, 1, 1), 78.4, 1e-6, "recuo com a vítima a 50%")
	perto(M.knockback(100, 10, 0, 10, 50, 79, false, 1, 1), 84.3128, 1e-3, "recuo com peso 79")
	perto(M.knockback(100, 0, 60, 10, 50, 100, false, 1, 1), 61.4, 1e-6, "recuo de peso fixo")
	perto(M.knockback(100, -5, 60, 10, 50, 100, false, 1, 1), 66.4, 1e-6, "peso fixo com kb negativo vira positivo")
	perto(M.knockback(100, 10, 0, 10, 0, 100, true, 1, 1), 43.68, 1e-6, "carregado ×1,2")
	perto(M.knockback(100, 10, 0, 1500, 0, 100, false, 1, 1), M.knockback(100, 10, 0, 999, 0, 100, false, 1, 1), 1e-9,
		"dano do golpe limitado a 999")
	return true


func _hitstun_hitlag() -> bool:
	expect(M.hitstun(3, 60, false, false) == 3, "hitstun fixo")
	expect(M.hitstun(-1, 60, false, false) == 12, "hitstun calculado")
	expect(M.hitstun(-1, 60, true, false) == 18, "hitstun elétrico")
	expect(M.hitstun(-1, 60, false, true) == 9, "hitstun agachado")
	expect(M.hitstun(-0.5, 60, false, false) == 7, "hitstun com multiplicador 0,5")
	expect(M.hitlag(11, -1) == 2, "hitlag padrão")
	expect(M.hitlag(11, -1.1) == 3, "hitlag ×1,1")
	expect(M.hitlag(32, -1.1) == 7, "hitlag do Warlock Punch")
	expect(M.hitlag(11, 4) == 4, "hitlag fixo")
	return true


func _outros() -> bool:
	perto(M.velocidade(100), 10.464, 1e-9, "velocidade de lançamento")
	expect(M.tremor(20, 100, 50) == 3, "tremor da câmera")
	expect(M.tremor(10, 0, 50) == 0, "tremor sem crescimento")
	perto(M.dano_carregado(15, 40, 40, 1), 21, 1e-9, "carga máxima +40%")
	perto(M.dano_carregado(15, 20, 40, 1), 18, 1e-9, "meia carga +20%")
	perto(M.dano_carregado(15, 0, 0, 1), 15, 1e-9, "sem carga")
	expect(M.hitstun_proprio(-1, 30) == 6, "hitstun próprio calculado")
	expect(M.hitstun_proprio(2, 30) == 2, "hitstun próprio fixo")
	expect(M.FRAMERATE == 30 and M.LARGURA == 640 and M.ALTURA == 360, "constantes do Main")
	return true


func _stale() -> bool:
	var fila: Array = M.fila_nova()
	expect(fila.size() == 9, "fila de 9")
	perto(M.fator_stale(fila, "a"), 1.05, 1e-9, "golpe novo ganha 1,05")
	M.enfileirar(fila, "a")
	expect(fila[0] == "a" and fila.size() == 9, "o mais recente entra na frente")
	perto(M.fator_stale(fila, "a"), 0.9, 1e-9, "uma vez na fila: −0,10")
	perto(M.fator_stale(fila, "b"), 1.05, 1e-9, "outro golpe continua novo")
	var cheia: Array = M.fila_nova()
	for i in 9:
		M.enfileirar(cheia, "a")
	perto(M.fator_stale(cheia, "a"), 0.46, 1e-9, "fila inteira com o mesmo golpe")
	var mista: Array = M.fila_nova()
	M.enfileirar(mista, "a")
	M.enfileirar(mista, "b")
	perto(M.fator_stale(mista, "a"), 0.91, 1e-9, "segunda posição: −0,09")
	return true


func _ataque_padrao() -> bool:
	var a: Dictionary = M.ataque_completo({"damage": 11})
	expect(int(a.get("kbConstant", -9)) == 100, "kbConstant padrão 100")
	expect(float(a.get("hitLag", 0)) == -1.0, "hitLag padrão −1")
	expect(float(a.get("hitStun", 0)) == -1.0, "hitStun padrão −1")
	expect(float(a.get("damage", 0)) == 11.0, "a caixa sobrescreve o padrão")
	return true
