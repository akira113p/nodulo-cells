extends Node3D
## Um personagem do elenco na cena 3D: modelo extraído (ULTRAKILL, GTA SA) tocando as animações do próprio jogo, ou a tira
## 2D (Dead Cells, Smash, Minecraft) como billboard. Faz o gesto do seu jogo ao aparecer na cena e volta para a parada.

var id := ""
var atraso := 0.0
var _anim: AnimationPlayer
var _idle := ""
var _gesto := ""
var _sprite: Sprite3D
var _tiras := {}  # "idle"/"gesto" -> {frames, fps}
var _tipo := "idle"
var _tempo := 0.0
var _espera := -1.0
var _gestando := false


func configurar_modelo(ap: AnimationPlayer, idle: String, gesto: String) -> void:
	_anim = ap
	_idle = idle
	_gesto = gesto
	if _anim == null:
		return
	for nome in [_idle, _gesto]:
		if nome != "" and _anim.has_animation(nome):
			_anim.get_animation(nome).loop_mode = Animation.LOOP_LINEAR
	if _idle != "" and _anim.has_animation(_idle):
		_anim.play(_idle)


func configurar_sprite(s: Sprite3D, tiras: Dictionary) -> void:
	_sprite = s
	_tiras = tiras
	_aplicar_tira("idle")


func _aplicar_tira(tipo: String) -> void:
	_tipo = tipo
	_tempo = 0.0
	var t: Dictionary = _tiras[tipo]
	_sprite.texture = t["tex"]
	_sprite.hframes = int(t["frames"])
	_sprite.frame = 0


func _ready() -> void:
	_espera = atraso


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree() and is_visible_in_tree():
		_espera = atraso


func gesto() -> void:
	_gestando = true
	_tempo = 0.0
	if _sprite != null:
		_aplicar_tira("gesto")
	elif _anim != null and _gesto != "" and _anim.has_animation(_gesto) and _gesto != _idle:
		_anim.get_animation(_gesto).loop_mode = Animation.LOOP_NONE
		_anim.play(_gesto)


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	if _espera >= 0.0:
		_espera -= dt
		if _espera < 0.0:
			gesto()
	_tempo += dt
	if _sprite != null:
		var t: Dictionary = _tiras[_tipo]
		var n := int(t["frames"])
		var q := int(_tempo * float(t["fps"]))
		if _tipo == "gesto":
			if q >= n:
				_gestando = false
				_aplicar_tira("idle")
			else:
				_sprite.frame = q
		else:
			_sprite.frame = q % n
	elif _gestando and _anim != null and not _anim.is_playing():
		_gestando = false
		if _idle != "" and _anim.has_animation(_idle):
			_anim.play(_idle)
