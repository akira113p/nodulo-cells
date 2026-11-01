extends RefCounted
## Os buses de áudio do jogo (criados em tempo de execução; o projeto não tem default_bus_layout.tres): Musica e Efeitos sob o
## Master, um limitador no Master e um passa-baixa desligado na Musica (liga enquanto o elevador viaja).

const MUSICA := "Musica"
const EFEITOS := "Efeitos"
const PASSA_BAIXA := 0  # índice do efeito na Musica


## Cria o que faltar; pode ser chamado quantas vezes quiser.
static func garantir() -> void:
	for nome in [MUSICA, EFEITOS]:
		if AudioServer.get_bus_index(nome) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, nome)
			AudioServer.set_bus_send(i, "Master")
	var master := AudioServer.get_bus_index("Master")
	var tem_limitador := false
	for k in AudioServer.get_bus_effect_count(master):
		if AudioServer.get_bus_effect(master, k) is AudioEffectHardLimiter:
			tem_limitador = true
	if not tem_limitador:
		var lim := AudioEffectHardLimiter.new()
		lim.pre_gain_db = 0.0
		lim.ceiling_db = -0.5
		AudioServer.add_bus_effect(master, lim)
	var m := AudioServer.get_bus_index(MUSICA)
	if AudioServer.get_bus_effect_count(m) == 0:
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 900.0
		AudioServer.add_bus_effect(m, lp)
		AudioServer.set_bus_effect_enabled(m, PASSA_BAIXA, false)


static func definir_volume(nome: String, linear: float) -> void:
	var i := AudioServer.get_bus_index(nome)
	if i < 0:
		return
	linear = clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_mute(i, linear <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(linear, 0.0001)))


static func volume(nome: String) -> float:
	var i := AudioServer.get_bus_index(nome)
	return 1.0 if i < 0 else (0.0 if AudioServer.is_bus_mute(i) else db_to_linear(AudioServer.get_bus_volume_db(i)))


static func passa_baixa(ligado: bool) -> void:
	var m := AudioServer.get_bus_index(MUSICA)
	if m >= 0 and AudioServer.get_bus_effect_count(m) > PASSA_BAIXA:
		AudioServer.set_bus_effect_enabled(m, PASSA_BAIXA, ligado)


static func passa_baixa_ligado() -> bool:
	var m := AudioServer.get_bus_index(MUSICA)
	return m >= 0 and AudioServer.get_bus_effect_count(m) > PASSA_BAIXA and AudioServer.is_bus_effect_enabled(m, PASSA_BAIXA)
