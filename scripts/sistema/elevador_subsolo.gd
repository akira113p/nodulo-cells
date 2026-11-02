extends Node2D
## O elevador que continua no Subsolo. As áreas 1 a 6 do Subsolo escondem o `dc_world` e desenham a própria cena, então a cabine por onde o
## estagiário acabou de descer sumia (sobrava só o aviso "E Elevador" no ar) e só voltava no fim do Data Center. Este nó desenha, na
## antecâmara (onde a descida termina), o batente, o visor e as portas do elevador no mesmo lugar do `dc_world`, reaproveitando o desenho
## dele; a parte de trás vai atrás do estagiário e a das folhas (quando ele está dentro ou viajando) na frente. O sistema.gd cria os dois.

const AREA := "antecamara"

var game: Node = null
var frente := false  ## true: a parte que vai na frente do estagiário


func _ready() -> void:
	z_index = 7 if frente else -10
	z_as_relative = false
	visible = false


## O elevador precisa ser desenhado por aqui? (Subsolo ativo, na antecâmara, com o mundo normal escondido)
static func deve_aparecer(subsolo_ativo: bool, area: String, mundo_visivel: bool) -> bool:
	return subsolo_ativo and area == AREA and not mundo_visivel


func _process(_delta: float) -> void:
	var sac = game.get("sacrificio") if game != null else null
	var sub = sac.subsolo if sac != null else null
	var mundo = game.get("dc_world") if game != null else null
	visible = sub != null and mundo != null and deve_aparecer(sub.ativo(), String(sub.area_id), mundo.visible)
	if visible:
		queue_redraw()


func _draw() -> void:
	var mundo = game.dc_world
	var amb: Color = mundo._ambient() * Color(0.8, 0.72, 0.74, 1.0)
	mundo._draw_elevator(self, amb, frente)
