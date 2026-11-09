extends RefCounted
## A meta de Jogador Nº 1 dentro do Nódulo-Verso: três Chaves abrem o portal do certificado de onboarding, e o Ovo dourado (a célula
## escondida no Laboratório) é a caça ao tesouro. O vilão é o Atalho de Onboarding, a empresa fictícia de planilha e PDF: ele perde
## quando as três Chaves estão abertas. Nomes, falas e símbolos são originais; só a estrutura (chaves, ovo, empresa rival) vem do filme.

const LISTA := [
	{"id": "conformidade", "nome": "Chave da Conformidade", "como": "os 5 treinamentos regulatórios"},
	{"id": "conversa", "nome": "Chave da Conversa", "como": "3 chamados na Central"},
	{"id": "nucleo", "nome": "Chave do Núcleo", "como": "salve o Núcleo (Subsolo)"},
]
const OVO := {"id": "ovo", "nome": "Ovo dourado", "como": "célula dourada do Laboratório"}


## id -> bool das três chaves e do ovo.
static func estado(kpis: RefCounted, cfg: Dictionary, feitas: Dictionary) -> Dictionary:
	return {
		"conformidade": kpis.treinos.size() >= maxi(kpis.total_regulatorias(cfg), 1),
		"conversa": kpis.chamados_resolvidos() >= kpis.CHAMADOS_PARA_MISSAO,
		"nucleo": bool(feitas.get("nucleo_salvo", false)),
		"ovo": bool(feitas.get("celula_dourada", false)),
	}


static func total(e: Dictionary) -> int:
	var n := 0
	for k in LISTA:
		if bool(e.get(String(k["id"]), false)):
			n += 1
	return n


static func portal_aberto(e: Dictionary) -> bool:
	return total(e) == LISTA.size()


static func nome(id: String) -> String:
	for k in LISTA:
		if String(k["id"]) == id:
			return String(k["nome"])
	return String(OVO["nome"]) if id == "ovo" else id


## A mensagem que o RH manda no celular quando uma chave (ou o ovo) é conquistada.
static func mensagem(id: String, e: Dictionary) -> String:
	if id == "ovo":
		return "Você achou o Ovo dourado do Nódulo-Verso! Pouca gente procura além da missão: isso é curiosidade, e a gente valoriza."
	if portal_aberto(e):
		return "As três Chaves estão abertas e o portal do Nódulo-Verso se abriu. O Atalho de Onboarding, a empresa da planilha e do PDF, perdeu: você concluiu o onboarding do jeito jogado."
	var faltam := LISTA.size() - total(e)
	return "Você abriu a %s! Faltam %d Chave%s para o portal do Nódulo-Verso. O Atalho de Onboarding ainda quer que todo mundo desista no meio." % [nome(id), faltam, "" if faltam == 1 else "s"]
