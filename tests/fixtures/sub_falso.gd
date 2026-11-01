extends Node
## Subsolo de teste: só a vida e o "preso" (a armadilha chama dano e prender, como o DcSubsolo de verdade).
var vida := 100.0
var preso := 0.0


func dano(n: float, _origem := Vector2.ZERO) -> bool:
	vida -= n
	return true


func prender(segundos: float) -> void:
	preso = segundos
