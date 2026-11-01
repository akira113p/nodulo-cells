extends RefCounted
## Quadro de riscos do andar 4 (lógica pura): cada carta vai para Comunicar, Plano ou Escalar contra o relógio do prazo.

const Triagem := preload("res://scripts/andares/triagem_logica.gd")


static func avaliar(carta: Dictionary, destino: String) -> bool:
	return String(carta.get("destino", "")) == destino


## Segundos que sobram: o limite menos o tempo usado menos a penalidade de cada erro (nunca negativo).
static func tempo_restante(limite: float, usado: float, erros: int, penalidade := 5.0) -> float:
	return maxf(0.0, limite - usado - penalidade * float(erros))


## Mesma tabela da triagem.
static func bonus_cpu(acertos: int, total: int) -> int:
	return Triagem.bonus_cpu(acertos, total)
