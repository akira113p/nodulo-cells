extends RefCounted
## As opções do jogo, salvas em user://opcoes.cfg: volumes (geral, música, efeitos), tela cheia, "reduzir efeitos", "pular abertura",
## "controle" (gamepad) e dois lembretes que o jogo grava sozinho: a abertura já vista e o tutorial já feito.

const Barramentos := preload("res://scripts/sistema/barramentos.gd")
const CAMINHO := "user://opcoes.cfg"
const PADRAO := {"geral": 1.0, "musica": 0.8, "efeitos": 1.0, "tela_cheia": false, "reduzir_efeitos": false,
	"pular_abertura": false, "controle": true, "abertura_vista": false, "tutorial_visto": false}
const CHAVES := ["tela_cheia", "reduzir_efeitos", "pular_abertura", "controle", "abertura_vista", "tutorial_visto"]


## As opções salvas, com o padrão no que faltar e os volumes sempre entre 0 e 1.
static func ler(caminho := CAMINHO) -> Dictionary:
	var d := PADRAO.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(caminho) != OK:
		return d
	for k in ["geral", "musica", "efeitos"]:
		d[k] = clampf(float(cfg.get_value("opcoes", k, d[k])), 0.0, 1.0)
	for k in CHAVES:
		d[k] = bool(cfg.get_value("opcoes", k, d[k]))
	return d


static func gravar(d: Dictionary, caminho := CAMINHO) -> bool:
	var cfg := ConfigFile.new()
	for k in PADRAO:
		cfg.set_value("opcoes", k, d.get(k, PADRAO[k]))
	return cfg.save(caminho) == OK


## Põe as opções para valer: volumes dos buses, tela cheia e o modo reduzido dos glitches.
static func aplicar(d: Dictionary, game: Node = null) -> void:
	Barramentos.garantir()
	Barramentos.definir_volume("Master", float(d.get("geral", 1.0)))
	Barramentos.definir_volume(Barramentos.MUSICA, float(d.get("musica", 0.8)))
	Barramentos.definir_volume(Barramentos.EFEITOS, float(d.get("efeitos", 1.0)))
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if bool(d.get("tela_cheia", false)) else DisplayServer.WINDOW_MODE_WINDOWED)
	if game != null and game.get("sacrificio") != null:
		var g = game.sacrificio.get("glitch")
		if g != null and g.has_method("set_reduced"):
			g.set_reduced(bool(d.get("reduzir_efeitos", false)))
	var s = game.get("sistema") if game != null else null
	if s != null and s.has_method("opcoes_mudaram"):
		s.opcoes_mudaram(d)
