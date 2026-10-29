#!/usr/bin/env python3
"""Pseudocódigo legível de um método AVM2 do SSF2, para portar a lógica do motor (data/run) para o
GDScript das lutas (scripts/ssf2/). Simula a pilha de operandos de cada instrução e escreve as
atribuições, chamadas, retornos e desvios como linhas `@offset: …`. Não é um decompilador completo:
os desvios continuam como `goto`, e `&&`/`||` aparecem como os saltos que o compilador gerou.

    python3 tools/ssf2/avm2_pseudo.py Classe.metodo [Classe.outro …]
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import avm2 as A  # noqa: E402
import luta_motor as LM  # noqa: E402

BIN = {"add": "+", "subtract": "-", "multiply": "*", "divide": "/", "modulo": "%", "lshift": "<<", "rshift": ">>",
	"urshift": ">>>", "bitand": "&", "bitor": "|", "bitxor": "^", "equals": "==", "strictequals": "===",
	"lessthan": "<", "lessequals": "<=", "greaterthan": ">", "greaterequals": ">=", "add_i": "+", "subtract_i": "-",
	"multiply_i": "*", "instanceof": "instanceof", "in": "in"}
CMP = {"ifeq": "==", "ifne": "!=", "iflt": "<", "ifle": "<=", "ifgt": ">", "ifge": ">=", "ifstricteq": "===",
	"ifstrictne": "!==", "ifnlt": "!<", "ifnle": "!<=", "ifngt": "!>", "ifnge": "!>="}
NEUTROS = {"convert_d", "convert_i", "convert_u", "convert_b", "convert_s", "convert_o", "coerce_a", "coerce_s",
	"coerce_d", "coerce_i", "coerce_b", "coerce_u", "coerce_o", "coerce", "nop", "label", "debug", "debugline",
	"debugfile", "checkfilter", "astypelate", "kill", "pushscope", "popscope", "pushwith"}


def _args(linha: str):
	partes = linha.split(None, 2)
	return int(partes[0]), partes[1], (partes[2] if len(partes) > 2 else "")


def pseudo(abc, code) -> list:
	linhas = A.disasm(abc, code)
	pilha, out = [], []
	alvos = set()
	for l in linhas:
		_, op, arg = _args(l)
		if "-> " in arg:
			alvos.add(int(arg.split("-> ")[1].split()[0]))
	nomes_locais = {}

	def pop(n=1):
		vals = []
		for _ in range(n):
			vals.append(pilha.pop() if pilha else "?")
		return list(reversed(vals))

	def loc(i):
		return "this" if i == 0 else nomes_locais.get(i, "L%d" % i)

	curto = {}  # alvo -> [(tipo, esquerda)] dos && / || pendentes (dup; iffalse/iftrue; pop)
	pular = set()
	for i, l in enumerate(linhas):
		off, op, arg = _args(l)
		if off in curto:
			for tipo, esquerda in reversed(curto.pop(off)):
				direita = pop()[0]
				pilha.append("(%s %s %s)" % (esquerda, "&&" if tipo == "iffalse" else "||", direita))
		if i in pular:
			continue
		if off in alvos and off not in curto:
			out.append("@%d:" % off)
		if op in NEUTROS:
			continue
		if op == "dup":
			k = i + 1
			while k < len(linhas) and _args(linhas[k])[1] in NEUTROS:
				k += 1
			j = k + 1
			while j < len(linhas) and _args(linhas[j])[1] in NEUTROS:
				j += 1
			if k < len(linhas) and j < len(linhas):
				_, op1, arg1 = _args(linhas[k])
				if op1 in ("iffalse", "iftrue") and _args(linhas[j])[1] == "pop":
					alvo = int(arg1.split("-> ")[1])
					curto.setdefault(alvo, []).append((op1, pop()[0]))
					pular.update({k, j})
					continue
		if op.startswith("getlocal"):
			i = int(op.split("_")[1]) if "_" in op else int(arg)
			pilha.append(loc(i))
		elif op.startswith("setlocal"):
			i = int(op.split("_")[1]) if "_" in op else int(arg)
			out.append("  %s = %s" % (loc(i), pop()[0]))
		elif op in ("pushbyte", "pushshort", "pushint", "pushuint", "pushdouble"):
			pilha.append(arg)
		elif op == "pushstring":
			pilha.append(arg)
		elif op in ("pushtrue", "pushfalse", "pushnull", "pushundefined", "pushnan"):
			pilha.append({"pushtrue": "true", "pushfalse": "false", "pushnull": "null", "pushundefined": "undefined",
				"pushnan": "NaN"}[op])
		elif op in ("findpropstrict", "findproperty", "getlex", "finddef"):
			pilha.append(arg if op == "getlex" else "@" + arg)
		elif op == "getproperty":
			o = pop()[0]
			pilha.append(arg if o == "@" + arg else ("%s.%s" % (o, arg) if not o.startswith("@") else arg))
		elif op in ("setproperty", "initproperty"):
			v, o = pop(), pop()[0]
			alvo = arg if o.startswith("@") else "%s.%s" % (o, arg)
			out.append("  %s = %s" % (alvo, v[0]))
		elif op in ("getslot", "getglobalslot"):
			o = pop()[0] if op == "getslot" else "global"
			pilha.append("%s.slot%s" % (o, arg))
		elif op in ("setslot", "setglobalslot"):
			v = pop()[0]
			o = pop()[0] if op == "setslot" else "global"
			out.append("  %s.slot%s = %s" % (o, arg, v))
		elif op in ("getscopeobject", "getglobalscope"):
			pilha.append("scope")
		elif op in ("callproperty", "callproplex", "callpropvoid", "callsuper", "callsupervoid", "constructprop"):
			nome, n = arg.rsplit(" ", 1)
			args = pop(int(n))
			o = pop()[0]
			chamada = "%s(%s)" % (nome if o.startswith("@") or o == "scope" else "%s.%s" % (o, nome), ", ".join(args))
			if op == "constructprop":
				chamada = "new " + chamada
			if op in ("callpropvoid", "callsupervoid"):
				out.append("  " + chamada)
			else:
				pilha.append(chamada)
		elif op in ("call", "construct", "constructsuper"):
			n = int(arg)
			args = pop(n)
			f = pop()[0]
			if op == "constructsuper":
				out.append("  super(%s)" % ", ".join(args))
			else:
				pilha.append("%s(%s)" % (f, ", ".join(args)) if op == "call" else "new %s(%s)" % (f, ", ".join(args)))
		elif op in ("callmethod", "callstatic"):
			idx, n = arg.split()
			args = pop(int(n))
			o = pop()[0]
			pilha.append("%s.method%s(%s)" % (o, idx, ", ".join(args)))
		elif op in BIN:
			a, b = pop(2)
			pilha.append("(%s %s %s)" % (a, BIN[op], b))
		elif op in ("not",):
			pilha.append("!%s" % pop()[0])
		elif op in ("negate", "negate_i"):
			pilha.append("-%s" % pop()[0])
		elif op in ("increment", "increment_i"):
			pilha.append("(%s + 1)" % pop()[0])
		elif op in ("decrement", "decrement_i"):
			pilha.append("(%s - 1)" % pop()[0])
		elif op in ("inclocal", "inclocal_i"):
			out.append("  %s += 1" % loc(int(arg)))
		elif op in ("declocal", "declocal_i"):
			out.append("  %s -= 1" % loc(int(arg)))
		elif op == "typeof":
			pilha.append("typeof(%s)" % pop()[0])
		elif op in ("istype", "astype"):
			pilha.append("(%s is %s)" % (pop()[0], arg))
		elif op == "istypelate":
			a, b = pop(2)
			pilha.append("(%s is %s)" % (a, b))
		elif op == "dup":
			v = pop()[0]
			pilha += [v, v]
		elif op == "swap":
			a, b = pop(2)
			pilha += [b, a]
		elif op == "pop":
			v = pop()[0]
			if "(" in v:
				out.append("  " + v)
		elif op == "newarray":
			pilha.append("[%s]" % ", ".join(pop(int(arg))))
		elif op == "newobject":
			vals = pop(2 * int(arg))
			pilha.append("{%s}" % ", ".join("%s: %s" % (vals[i], vals[i + 1]) for i in range(0, len(vals), 2)))
		elif op in ("newfunction", "newclass", "newactivation", "newcatch"):
			pilha.append("<%s %s>" % (op, arg))
		elif op == "jump":
			out.append("  goto %s" % arg.split("-> ")[1])
		elif op in ("iftrue", "iffalse"):
			v = pop()[0]
			out.append("  if (%s%s) goto %s" % ("" if op == "iftrue" else "!", v, arg.split("-> ")[1]))
		elif op in CMP:
			a, b = pop(2)
			out.append("  if (%s %s %s) goto %s" % (a, CMP[op], b, arg.split("-> ")[1]))
		elif op == "lookupswitch":
			out.append("  switch (%s) %s" % (pop()[0], arg))
		elif op == "returnvalue":
			out.append("  return %s" % pop()[0])
		elif op == "returnvoid":
			out.append("  return")
		elif op == "throw":
			out.append("  throw %s" % pop()[0])
		elif op in ("hasnext2", "nextname", "nextvalue", "hasnext"):
			pilha.append("<%s>" % op)
		else:
			out.append("  ; %s %s" % (op, arg))
	return out


def main() -> None:
	for nome in sys.argv[1:]:
		abc, code = LM.metodo(nome)
		print("==== %s (%d bytes)" % (nome, len(code)))
		print("\n".join(pseudo(abc, code)))


if __name__ == "__main__":
	main()
