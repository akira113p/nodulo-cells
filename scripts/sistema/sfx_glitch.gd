extends Node
## Os seis sons de glitch (assets/audio/glitch_sfx, mapa em data/glitch_sfx.json) tocando junto com os efeitos do gerenciador de glitch
## do final. O sistema.gd cria este nó e ele se liga sozinho ao gerenciador quando ele existe (nenhum gancho no resto). `escolher` é pura:
## dado o efeito, a duração e um sorteio, diz quais sons tocar, com que atraso e volume. Toca no bus Efeitos, com tom sorteado, no máximo
## `simultaneos` de uma vez e com um intervalo mínimo entre dois sons, e 6 dB mais baixo no modo "Reduzir efeitos".

const Arquivos := preload("res://scripts/sistema/arquivos.gd")
const Barramentos := preload("res://scripts/sistema/barramentos.gd")
const CAMINHO := "res://data/glitch_sfx.json"

var game: Node = null
var cfg: Dictionary = {}
var _gerente: Node = null
var _jogadores: Array[AudioStreamPlayer] = []
var _streams := {}
var _ultimo := -9.0
var _relogio := 0.0
var _rng := RandomNumberGenerator.new()
var _ultimo_clip := ""  ## o último som tocado: o mesmo som seguido é trocado por outro, para não repetir
var tocados := 0  ## quantos sons já tocou (os testes olham)


func _ready() -> void:
	cfg = carregar()
	_rng.seed = 1337


static func carregar(caminho := CAMINHO) -> Dictionary:
	if not FileAccess.file_exists(caminho):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	return d if d is Dictionary else {}


## Os sons de um efeito: [{clip, atraso, db}] (vazio se o efeito não tem som). `sorteio` em [0,1) escolhe entre os sons do efeito.
## Efeitos com "subida" (um som que cresce até o golpe) e duração de ao menos `dur_subida` ganham também a subida, atrasada para
## terminar junto com o efeito.
static func escolher(tabela: Dictionary, efeito: String, dur: float, sorteio: float, intensidade: float, reduzido: bool) -> Array:
	var e: Dictionary = tabela.get("efeitos", {}).get(efeito, {})
	var clips: Array = e.get("clips", [])
	if clips.is_empty():
		return []
	var db := float(tabela.get("db_base", -11.0)) + lerpf(-3.0, 0.0, clampf(intensidade, 0.0, 1.0)) - (6.0 if reduzido else 0.0)
	var saida: Array = [{"clip": int(clips[mini(int(sorteio * float(clips.size())), clips.size() - 1)]), "atraso": 0.0, "db": db}]
	if e.has("subida") and dur >= float(e.get("dur_subida", 1.2)):
		var s := int(e["subida"])
		var comprimento := float(tabela.get("duracoes", {}).get(str(s), 1.5))
		saida.append({"clip": s, "atraso": maxf(0.0, dur - comprimento), "db": db - 2.0})
	return saida


func _process(delta: float) -> void:
	_relogio += delta
	if game == null:
		return
	var sac = game.get("sacrificio")
	var g = sac.glitch if sac != null else null
	if g != null and g != _gerente:
		_gerente = g
		g.effect_started.connect(_ao_efeito)


func _ao_efeito(fx: Dictionary) -> void:
	if _relogio - _ultimo < float(cfg.get("intervalo_minimo", 0.09)):
		return
	var reduzido := bool(_gerente.get("reduced"))
	var lista := escolher(cfg, String(fx.get("id", "")), float(fx.get("dur", 0.0)), _rng.randf(), float(_gerente.get("intensity")), reduzido)
	if lista.is_empty():
		return
	_ultimo = _relogio
	for item in lista:
		if float(item["atraso"]) <= 0.0:
			_tocar(item)
		else:
			get_tree().create_timer(float(item["atraso"]), true, false, true).timeout.connect(_tocar.bind(item))


## Toca um dos sons de uma vez, fora da tabela de efeitos (`db` em relação ao volume de base).
func estalo(clip: int, db := 0.0) -> void:
	_tocar({"clip": clip, "atraso": 0.0, "db": float(cfg.get("db_base", -3.0)) + db})


func _tocar(item: Dictionary) -> void:
	tocados += 1
	if DisplayServer.get_name() == "headless":
		return
	var id := str(item["clip"])
	var todos: Array = (cfg.get("arquivos", {}) as Dictionary).keys()
	if id == _ultimo_clip and todos.size() > 1 and _rng.randf() < 0.75:
		todos.erase(id)
		id = str(todos[_rng.randi() % todos.size()])
	_ultimo_clip = id
	if not _streams.has(id):
		_streams[id] = Arquivos.audio(String(cfg.get("arquivos", {}).get(id, "")))
	var stream: AudioStream = _streams[id]
	if stream == null:
		return
	var p: AudioStreamPlayer = null
	for q in _jogadores:
		if not q.playing:
			p = q
			break
	if p == null:
		if _jogadores.size() >= int(cfg.get("simultaneos", 3)):
			return
		p = AudioStreamPlayer.new()
		p.bus = Barramentos.EFEITOS
		add_child(p)
		_jogadores.append(p)
	var tom: Array = cfg.get("pitch", [0.94, 1.06])
	p.stream = stream
	p.volume_db = float(item["db"]) + _rng.randf_range(-2.5, 1.0)
	p.pitch_scale = _rng.randf_range(float(tom[0]), float(tom[1]))
	p.play(_rng.randf_range(0.0, 0.12) if _rng.randf() < 0.4 else 0.0)
