#!/usr/bin/env python3
"""Linha do tempo das animações dos lutadores do SSF2: sub-rótulos e scripts de quadro de cada stance.

Cada animação de um personagem do SSF2 é um MovieClip ("stance") com rótulos internos (ex.: o `run` do
Mario tem `run`, `dash` e `turn`) e scripts de quadro (métodos `frameN` da classe do clipe, compilados
pelo Flash) que chamam a API do personagem: `stancePlayFrame("run")` para voltar ao laço, `playSound`,
`attachEffect`, `endAttack`, `updateAttackStats`… O motor do SSF2 decide estados por eles (a arrancada
dura enquanto o clipe está em `dash`; o golpe acaba no `endAttack`). Variáveis que o script grava no
próprio clipe (`done = true`, lida pelo motor com getStanceVar) viram `["set", nome, valor]`.

Aqui cada script vira uma lista de comandos `[nome, arg…]` com os argumentos literais (chamadas em
`self`, no próprio clipe ou em `SSF2API`). `parent`, `SSF2API.isReady()` e `self` valem verdadeiro e
`getMetalStatus()` falso, como numa partida; um desvio cuja condição segue desconhecida vai pelo
caminho de quando ela é falsa (pula o bloco do `if`), e desvio para trás (laço) não é seguido. `ramos`
conta os desvios desconhecidos de cada quadro. Condições que o motor avalia na hora (isOnGround,
getGlobalVariable…) viram `["se", condição, [então], [senão]]` com os dois caminhos.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import avm2 as A  # noqa: E402

LIT = {"pushbyte", "pushshort", "pushint", "pushuint", "pushdouble", "pushstring", "pushtrue", "pushfalse",
	"pushnull", "pushundefined", "pushnan"}
SALTOS = {"iffalse", "iftrue", "ifeq", "ifne", "iflt", "ifle", "ifgt", "ifge", "ifstricteq", "ifstrictne",
	"ifnlt", "ifnle", "ifngt", "ifnge"}
ARIT = {"add": lambda a, b: a + b, "subtract": lambda a, b: a - b, "multiply": lambda a, b: a * b,
	"divide": lambda a, b: a / b if b else None}
DO_CLIPE = {"gotoAndPlay", "gotoAndStop", "stop", "play", "nextFrame", "prevFrame"}
THIS, SELF = ("this",), ("self",)
API = ("ref", "SSF2API")
# valores que o script testa e que, numa partida, são sempre os mesmos: o clipe está no palco e a API pronta
# (`parent && SSF2API.isReady() && self`); ninguém está de metal (`getMetalStatus()`)
CONHECIDOS = {("call", "isReady"): True, ("call", "getMetalStatus"): False, SELF: True, THIS: True,
	("ref", "parent"): True}


def _linhas(abc, code) -> list:
	out = []
	for l in A.disasm(abc, code):
		if "debug" in l:
			continue
		partes = l.split(None, 2)
		out.append((int(partes[0]), partes[1], partes[2] if len(partes) > 2 else ""))
	return out


def _literal(op: str, arg: str):
	if op in ("pushbyte", "pushshort", "pushint"):
		return int(arg)
	if op == "pushuint":
		return int(arg, 16) if arg.startswith("0x") else int(arg)
	if op == "pushdouble":
		v = float(arg)
		return int(v) if v.is_integer() and abs(v) < 2 ** 31 else v
	if op == "pushstring":
		return eval(arg, {"__builtins__": {}})  # noqa: S307 — literal de string da desmontagem
	return {"pushtrue": True, "pushfalse": False}.get(op)


def _num(v) -> bool:
	return isinstance(v, (int, float)) and not isinstance(v, bool)


def _objeto_simples(v) -> bool:
	return isinstance(v, dict) and bool(v) and all(isinstance(x, (bool, str)) or _num(x) for x in v.values())


def _conhecido(v):
	try:
		return CONHECIDOS.get(v, v)
	except TypeError:  # dict/list não são chaves
		return v


# condições que o motor sabe avaliar na hora: viram ["se", condição, [então], [senão]] com os dois caminhos
PREDICADOS = {"isOnGround", "getGlobalVariable", "isFacingRight", "inAir"}


def _predicado(v) -> bool:
	if isinstance(v, tuple) and len(v) >= 2 and v[0] == "call" and v[1] in PREDICADOS:
		return True
	return isinstance(v, tuple) and len(v) == 2 and v[0] == "nao" and _predicado(v[1])


def _json_cond(v):
	return [_json_cond(x) if isinstance(x, tuple) else x for x in v]


def comandos(abc, code) -> tuple:
	"""(comandos, ramos) do script de um quadro."""
	linhas = _linhas(abc, code)
	por_offset = {o: i for i, (o, _, _) in enumerate(linhas)}
	return _comandos_desde(linhas, por_offset, 0, [], 0)


def _comandos_desde(linhas, por_offset, i, pilha, prof) -> tuple:
	out, ramos = [], 0
	pilha = list(pilha)
	passos = 0
	while 0 <= i < len(linhas) and passos < 5000:
		passos += 1
		off, op, arg = linhas[i]
		i += 1
		if op in LIT:
			pilha.append(_literal(op, arg))
		elif op == "getlocal_0":
			pilha.append(THIS)
		elif op == "getproperty":
			o = pilha.pop() if pilha else None
			pilha.append(SELF if (o == THIS and arg == "self") else ("get", arg))
		elif op in ("getlex", "findpropstrict", "findproperty"):
			pilha.append(("ref", arg))
		elif op == "newobject":
			n = int(arg)
			vals = [pilha.pop() if pilha else None for _ in range(2 * n)][::-1]
			pilha.append({str(vals[2 * k]): vals[2 * k + 1] for k in range(n)})
		elif op == "newarray":
			n = int(arg)
			vals = [pilha.pop() if pilha else None for _ in range(n)][::-1]
			pilha.append(vals)
		elif op in ("callpropvoid", "callproperty", "callproplex"):
			nome, n = arg.rsplit(None, 1)
			args = [pilha.pop() if pilha else None for _ in range(int(n))][::-1]
			o = pilha.pop() if pilha else None
			descartado = op == "callpropvoid" or (i < len(linhas) and linhas[i][1] == "pop")
			if descartado and (o in (SELF, API) or (o == THIS and nome not in DO_CLIPE) or o == ("ref", nome)):
				out.append([nome] + args)
			elif descartado and o == THIS:
				out.append(["clip." + nome] + args)
			if op != "callpropvoid":
				# resultado usado (condição ou argumento): fica o nome e os argumentos, ex.: flipX(3)
				pilha.append(("call", nome) + tuple(a if isinstance(a, (bool, str, int, float)) else None for a in args))
		elif op in ARIT:
			b = pilha.pop() if pilha else None
			a = pilha.pop() if pilha else None
			pilha.append(ARIT[op](a, b) if _num(a) and _num(b) else None)
		elif op == "negate":
			a = pilha.pop() if pilha else None
			pilha.append(-a if _num(a) else None)
		elif op == "not":
			a = _conhecido(pilha.pop() if pilha else None)
			pilha.append((not a) if isinstance(a, bool) else (("nao", a) if _predicado(a) else None))
		elif op == "astypelate":
			pilha.pop() if pilha else None
		elif op in ("getlocal_1", "getlocal_2", "getlocal_3", "getlocal"):
			pilha.append(None)
		elif op in ("pop", "returnvalue"):
			if pilha:
				pilha.pop()
			if op == "returnvalue":
				break
		elif op == "returnvoid":
			break
		elif op == "dup":
			pilha.append(pilha[-1] if pilha else None)
		elif op == "jump" or op in SALTOS:
			alvo = int(arg.split("->")[1])
			if op != "jump":
				n = 1 if op in ("iffalse", "iftrue") else 2
				conds = [_conhecido(pilha.pop() if pilha else None) for _ in range(n)]
				if n == 1 and isinstance(conds[0], bool):
					tomar = conds[0] if op == "iftrue" else not conds[0]
				elif n == 1 and _predicado(conds[0]) and prof < 4 and alvo > off and alvo in por_offset:
					# os dois caminhos até o fim do script (o trecho comum fica repetido nos dois)
					segue, _ = _comandos_desde(linhas, por_offset, i, pilha, prof + 1)
					salta, _ = _comandos_desde(linhas, por_offset, por_offset[alvo], pilha, prof + 1)
					verdadeiro, falso = (salta, segue) if op == "iftrue" else (segue, salta)
					out.append(["se", _json_cond(conds[0]), verdadeiro, falso])
					break
				else:
					ramos += 1
					tomar = True  # condição desconhecida: falsa no código-fonte → pula o bloco
			else:
				tomar = True
			if tomar:
				if alvo <= off or alvo not in por_offset:
					break
				i = por_offset[alvo]
		elif op in ("pushscope", "popscope", "nop", "label", "kill", "convert_d", "convert_i", "convert_b",
				"convert_s", "coerce_a", "coerce_s", "coerce", "convert_u", "coerce_d", "coerce_i"):
			if op == "pushscope" and pilha:
				pilha.pop()
		elif op in ("setproperty", "initproperty"):
			v = pilha.pop() if pilha else None
			o = pilha.pop() if pilha else None
			# variável do próprio clipe (ex.: `done = true`, que o motor lê com getStanceVar); também um objeto
			# literal só de valores simples (ex.: `jabFinishStats = {…}` do jab do Meta Knight, Jab_26.frame15)
			if (o == THIS or o == ("ref", arg)) and (isinstance(v, (bool, str)) or _num(v) or _objeto_simples(v)):
				out.append(["set", arg, v])
		elif op in ("setlocal_1", "setlocal_2", "setlocal_3", "setlocal"):
			if pilha:
				pilha.pop()
		elif op == "lookupswitch":
			break
		else:
			pilha.append(None)
	return out, ramos


def classe_do_simbolo(w, cid: int):
	return next((n for n, c in w.symbols.items() if c == cid), None)


def roteiro(w, abcs: list, cid: int, n_quadros: int) -> dict:
	"""{"rotulos": {nome: quadro}, "scripts": {"quadro": [[cmd, arg…], …]}, "ramos": {"quadro": n}}"""
	sp = w.sprite(cid)
	classe = classe_do_simbolo(w, cid)
	scripts, ramos, rotinas = {}, {}, {}
	if classe:
		curto = classe.split(".")[-1]
		for abc in abcs:
			for m, nome in abc.method_names().items():
				if not nome.startswith(curto + ".") or m not in abc.bodies:
					continue
				metodo = nome[len(curto) + 1:]
				if metodo in ("<init>", "<cinit>"):
					continue
				cmds, r = comandos(abc, abc.bodies[m])
				if not metodo.startswith("frame"):
					# funções do clipe que os scripts registram (createTimer, addEventListener): ex. steer, toGround
					if cmds:
						rotinas[metodo] = cmds
					continue
				try:
					q = int(metodo[5:]) - 1
				except ValueError:
					continue
				if not 0 <= q < n_quadros:
					continue
				if cmds:
					scripts[str(q)] = cmds
				if r:
					ramos[str(q)] = r
	out = {"rotulos": dict(sorted(sp.labels.items(), key=lambda kv: kv[1])), "scripts": dict(sorted(scripts.items(),
		key=lambda kv: int(kv[0])))}
	if ramos:
		out["ramos"] = dict(sorted(ramos.items(), key=lambda kv: int(kv[0])))
	if rotinas:
		out["rotinas"] = dict(sorted(rotinas.items()))
	return out
