extends RefCounted
## Triagem de phishing do andar 3 (lógica pura): marcar um e-mail como golpe ou legítimo e o bônus que isso dá na luta.


## `decisao`: "phishing" ou "legitimo". Devolve {certo, pistas}; as pistas aparecem sempre, acertando ou errando.
static func avaliar(email: Dictionary, decisao: String) -> Dictionary:
	var golpe := bool(email.get("phishing", false))
	return {"certo": golpe == (decisao == "phishing"), "pistas": email.get("pistas", [])}


## Níveis a menos no computador da luta: tudo certo tira 2, dois terços certos tiram 1, menos que isso não tira nenhum.
static func bonus_cpu(acertos: int, total: int) -> int:
	if total <= 0:
		return 0
	if acertos >= total:
		return 2
	if acertos * 3 >= total * 2:
		return 1
	return 0
