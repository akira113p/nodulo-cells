#!/usr/bin/env python3
"""Motor do Super Smash Flash 2 para as lutas dos andares 3 e 4
(docs/superpowers/specs/2026-10-29-lutas-ssf2-andares-3-4-design.md).

O motor é o SWF `data/run` do .tar (CWS → FWS). O REA prova a identidade e os nomes (Ghidra,
read_bytes no pool de strings da ABC; docs/rea/ssf2_luta_motor_evidence.json); a desmontagem AVM2
é feita por tools/ssf2/avm2.py. Daqui saem as constantes que o port em GDScript
(scripts/ssf2/ssf2_motor.gd) usa — nenhuma é digitada à mão — e o registro dos métodos portados
com o SHA-256 do bytecode de cada um.

    python3 tools/ssf2/luta_motor.py [--desmontagem DIR]

Grava assets/rea/ssf2/luta/motor.json, docs/ssf2/motor.md e (opcional) DIR/motor_all.txt.
"""
import ast
import hashlib
import json
import sys
import tarfile
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import avm2 as A  # noqa: E402
import extract_ssf2 as X  # noqa: E402
import swf as S  # noqa: E402

ROOT = X.ROOT
OUT = ROOT / "assets/rea/ssf2/luta/motor.json"
DOC = ROOT / "docs/ssf2/motor.md"
WORKSPACE = ROOT / ".superpowers/sdd/2026-10-29-lutas-ssf2-andares-3-4/motor"

# métodos do motor que o GDScript porta: nome -> fórmula em uma linha (para docs/ssf2/motor.md)
PORTADOS = {
	"Main.<cinit>": "FRAMERATE = 30; tela 640×360",
	"Utils.<cinit>": "VELOCITY_SCALE = 3.488; WEIGHT2_BASE = 0.051",
	"Utils.calculateKnockback": "((wdsk≠0 ? wdsk·10·0,05+1 : (v+a)·0,1 + a·(v+a)·0,05) · 1,4 · 200/(peso+100) + 18) · power·0,01 + kb; ×1,2 carregado; ×damageRatio; ×attackRatio; a ≤ 999; kb<0 vira |kb| no peso fixo",
	"Utils.calculateHitStun": "h ≥ 0 ? h : ceil(cc·floor(e·(kb/3+3))/2·(−h) + 0,5); e = 1,5 elétrico; cc = 2/3 agachado",
	"Utils.calculateHitlag": "b = floor(dano·0,4·FRAMERATE/60); hitLag < 0 ? ceil(b·|hitLag|) : round(hitLag)",
	"Utils.calculateVelocity": "kb · 0,03 · VELOCITY_SCALE",
	"Utils.calculateCamShake": "floor((floor(0,25·dano + 0,75·0,001·|power|·(power>0 ? kbConstant : 1) − 5) + 3)/2)",
	"Utils.calculateChargeDamage": "dano · (1 + carga/carga_max·0,4) · chargeDamageMultiplier (se carga_max > 0)",
	"Utils.calculateSelfHitStun": "s ≥ 0 ? s : floor(−s·(kb/3+3)/2)",
	"Character.queueMove": "fila de 9: desloca para trás e põe o golpe na posição 0",
	"Character.totalMoveDecay": "soma dos descontos das posições do golpe na fila; 0 → 1,05, senão 1 − soma",
	"Character.<init>": "m_staleMoveVals = [0,1 … 0,02]",
	"AttackDamage.<init>": "valores-padrão de cada caixa de golpe",
}

# literais que o movimento (scripts/ssf2/ssf2_lutador.gd) usa: nome -> (método onde o literal é empurrado, valor);
# construir() confere cada um na desmontagem do método
LITERAIS_PORTADOS = {
	"toque_duplo_janela": ("Character.checkDoubleTap", 6),  # m_speedTimer < 6; m_lastCrouchTimer > 6
	"freio_minimo": ("InteractiveSprite.decel", 0.5),  # |m_xSpeed| < 0,5 vira 0
	"passo_grande_a_partir": ("Character.m_attemptToMove", 10),  # |dx| ou |dy| ≥ 10 anda em sub-passos
	"passos_grandes": ("Character.m_attemptToMove", 5),  # quantos sub-passos
	"parede_x": ("Character.m_attemptToMove", 11),  # teste de parede a ±11 do centro…
	"parede_y": ("Character.m_attemptToMove", 35),  # …e 35 acima do pé
	"borda_espera": ("Character.m_charJump", 4),  # m_ledgeHangTimer.CurrentTime > 4 para sair da borda
	"borda_distancia_max": ("Character.attachToLedge", 500),  # longe disso solta a borda
	"pulo_ar_sem_direcao": ("Character.initMidairJump", 0.3),  # sem direção, m_xSpeed × 0,3
	"pulo_subida_max": ("Character.initGroundJump", 40),  # sobe no máximo 40 px para sair do chão
	"derrapada_virar_ate": ("Character.m_charRun", 2),  # m_skidTimer < 2 ainda vira
	"agachar_da_arrancada_apos": ("Character.m_charCrouch", 4),  # DASH só agacha depois de 4 quadros
}
# os stats que um personagem não define (getOwnStats) ficam com o padrão destas classes
PADROES = ("InteractiveSpriteStats.<init>", "CharacterData.<init>")

LITERAIS = {"pushbyte", "pushshort", "pushint", "pushuint", "pushdouble", "pushtrue", "pushfalse", "pushnull",
	"pushstring", "pushnan", "pushundefined"}
NEUTROS = {"convert_d", "convert_i", "convert_u", "convert_b", "coerce_a", "coerce_s", "coerce_d", "coerce_i"}


def motor_swf(tar_path: Path = X.TAR_DEFAULT) -> S.SWF:
	with tarfile.open(tar_path) as tar:
		raw = X.read_member(tar, "./data/run")
	if raw[:3] != b"CWS":
		raise SystemExit("data/run não é um SWF compactado")
	return S.SWF(b"FWS" + raw[3:8] + zlib.decompress(raw[8:]))


_ABCS = None


def abcs() -> list:
	"""ABC de cada DoABC do motor, na ordem do arquivo."""
	global _ABCS
	if _ABCS is None:
		_ABCS = [A.ABC(p) for p in A.doabc_payloads(motor_swf())]
	return _ABCS


def metodo(nome: str):
	"""(abc, bytecode) do método "Classe.metodo"; erro se não existir ou se houver mais de um."""
	achados = []
	for abc in abcs():
		for m, n in abc.method_names().items():
			if n == nome and m in abc.bodies:
				achados.append((abc, abc.bodies[m]))
	if len(achados) != 1:
		raise ValueError("%s: esperava 1 método, achei %d" % (nome, len(achados)))
	return achados[0]


def desmontar(nome: str) -> list:
	abc, code = metodo(nome)
	return [l for l in A.disasm(abc, code) if "debug" not in l]


def _op(linha: str):
	partes = linha.split(None, 2)
	return partes[1], (partes[2] if len(partes) > 2 else "")


def _valor(op: str, arg: str):
	if op in ("pushbyte", "pushshort", "pushint"):
		return int(arg)
	if op == "pushuint":
		return int(arg, 16) if arg.startswith("0x") else int(arg)
	if op == "pushdouble":
		v = float(arg)
		return int(v) if v.is_integer() and abs(v) < 2 ** 31 else v
	if op == "pushstring":
		return ast.literal_eval(arg)
	return {"pushtrue": True, "pushfalse": False, "pushnull": None, "pushnan": float("nan"), "pushundefined": None}[op]


def atribuicoes(nome: str) -> dict:
	"""Propriedades que o método do motor inicializa com um literal (ou um array de literais)."""
	return literais(desmontar(nome))


def literais(linhas: list) -> dict:
	"""Propriedades inicializadas com um literal (ou um array de literais) numa desmontagem."""
	out = {}
	pend = []
	for linha in linhas:
		op, arg = _op(linha)
		if op in LITERAIS:
			pend.append(_valor(op, arg))
			continue
		if op in NEUTROS:
			continue
		if op == "newarray":
			n = int(arg)
			if len(pend) >= n:
				arr = pend[len(pend) - n:]
				del pend[len(pend) - n:]
				pend.append(arr)
			else:
				pend = []
			continue
		if op in ("initproperty", "setproperty") and pend:
			out[arg] = pend[-1]
		pend = []
	return out


def literal_retornado(nome: str) -> list:
	"""Literais que o método devolve diretamente (`push… ; returnvalue`)."""
	linhas = desmontar(nome)
	out = []
	for a, b in zip(linhas, linhas[1:]):
		opa, arga = _op(a)
		if opa in LITERAIS and _op(b)[0] == "returnvalue":
			out.append(_valor(opa, arga))
	return out


def timers(nome: str = "Character.<init>") -> dict:
	"""m_<timer> -> quadros de cada `new FrameTimer(n)` do método (n literal ou produto de literais)."""
	out, pilha = {}, []
	for linha in desmontar(nome):
		op, arg = _op(linha)
		if op in LITERAIS:
			pilha.append(_valor(op, arg))
		elif op in NEUTROS or op in ("getlocal_0", "findpropstrict", "findproperty"):
			continue
		elif op == "multiply" and len(pilha) >= 2 and all(isinstance(v, (int, float)) for v in pilha[-2:]):
			b, a = pilha.pop(), pilha.pop()
			pilha.append(a * b)
		elif op == "constructprop" and arg.split()[0] == "FrameTimer" and pilha and isinstance(pilha[-1], (int, float)):
			pilha = [("FrameTimer", pilha[-1])]
		elif op in ("initproperty", "setproperty") and pilha and isinstance(pilha[-1], tuple):
			out[arg] = pilha[-1][1]
			pilha = []
		else:
			pilha = []
	return out


def expressoes(nome: str, utils: dict) -> dict:
	"""Propriedades que o método inicializa com uma conta de literais e constantes do Utils (ex.:
	HEAVY_KNOCKBACK_THRESHOLD = 2.4 * Utils.VELOCITY_SCALE)."""
	out, pilha = {}, []
	contas = {"multiply": lambda a, b: a * b, "divide": lambda a, b: a / b, "add": lambda a, b: a + b,
		"subtract": lambda a, b: a - b}
	for linha in desmontar(nome):
		op, arg = _op(linha)
		if op in LITERAIS:
			pilha.append(_valor(op, arg))
		elif op in ("getlex", "findpropstrict") and arg == "Utils":
			pilha.append("Utils")
		elif op in NEUTROS or op in ("getlocal_0", "findproperty", "findpropstrict"):
			continue
		elif op == "getproperty" and pilha and pilha[-1] == "Utils":
			if arg != "Utils":  # findpropstrict Utils; getproperty Utils; getproperty VELOCITY_SCALE
				pilha[-1] = utils.get(arg)
		elif op in contas and len(pilha) >= 2 and all(isinstance(v, (int, float)) for v in pilha[-2:]):
			b, a = pilha.pop(), pilha.pop()
			v = contas[op](a, b)
			pilha.append(int(v) if isinstance(v, float) and v.is_integer() else v)
		elif op in ("initproperty", "setproperty") and pilha and isinstance(pilha[-1], (int, float)):
			out[arg] = pilha[-1]
			pilha = []
		else:
			pilha = []
	return out


def literal_no_metodo(nome: str, valor) -> bool:
	return any(_op(l)[0] in LITERAIS and _valor(*_op(l)) == valor for l in desmontar(nome))


def personagem() -> dict:
	padrao = {}
	for nome in PADROES:
		for k, v in atribuicoes(nome).items():
			if k.startswith("m_") and isinstance(v, (int, float, str, bool)) and v == v:  # v == v tira o NaN
				padrao[k[2:]] = v
	lits = {}
	for chave, (metodo_nome, valor) in LITERAIS_PORTADOS.items():
		if not literal_no_metodo(metodo_nome, valor):
			raise ValueError("%s: literal %r não está em %s" % (chave, valor, metodo_nome))
		lits[chave] = {"metodo": metodo_nome, "valor": valor}
	utils = atribuicoes("Utils.<cinit>")
	classe = expressoes("Character.<cinit>", utils)
	for k in ("HEAVY_KNOCKBACK_THRESHOLD", "HEAVY_KNOCKBACK_HITLAG_THRESHOLD", "CROWD_AWE_KNOCKBACK_THRESHOLD"):
		if k not in classe:
			raise ValueError("%s não encontrado no Character.<cinit>" % k)
	weight2 = expressoes("InteractiveSprite.<init>", utils).get("m_weight2")
	if weight2 is None:
		raise ValueError("m_weight2 não encontrado no InteractiveSprite.<init>")
	return {"timers": timers(), "estatisticas_padrao": padrao, "literais": lits, "classe": classe, "weight2": weight2}


def fonte(nome: str) -> dict:
	_, code = metodo(nome)
	return {"bytes": len(code), "sha256": hashlib.sha256(code).hexdigest()}


def construir() -> dict:
	main = atribuicoes("Main.<cinit>")
	utils = atribuicoes("Utils.<cinit>")
	padrao = {k[2:] if k.startswith("m_") else k: v for k, v in atribuicoes("AttackDamage.<init>").items()
		if not isinstance(v, (list, dict))}
	vals = atribuicoes("Character.<init>").get("m_staleMoveVals")
	if not (isinstance(vals, list) and len(vals) == 9):
		raise ValueError("m_staleMoveVals não encontrado no Character.<init>")
	novo = [v for v in literal_retornado("Character.totalMoveDecay") if v != 1]
	if len(novo) != 1:
		raise ValueError("bônus do golpe novo não encontrado em totalMoveDecay: %r" % novo)
	return {
		"framerate": main["FRAMERATE"],
		"largura": main["m_width"],
		"altura": main["m_height"],
		"velocity_scale": utils["VELOCITY_SCALE"],
		"weight2_base": utils["WEIGHT2_BASE"],
		"fila_stale": vals,
		"stale_novo": novo[0],
		"ataque_padrao": padrao,
		"personagem": personagem(),
		"fontes": {n: fonte(n) for n in list(PORTADOS) + sorted({m for m, _ in LITERAIS_PORTADOS.values()} | set(PADROES)
			| {"Character.<cinit>", "InteractiveSprite.<init>"})},
	}


def escrever_doc(motor: dict) -> None:
	linhas = ["# Motor do SSF2 portado para o GDScript", "",
		"Fonte: `data/run` do `SSF2BetaLinux.v1.4.0.1.tar` (SWF v15, ABC desmontada por `tools/ssf2/avm2.py`).",
		"Evidência do REA: `docs/rea/ssf2_luta_motor_evidence.json` (IDs em `tools/ssf2/evidencias_luta.json`).",
		"Gerado por `tools/ssf2/luta_motor.py`; o código está em `scripts/ssf2/`.", ""]
	for nome, formula in PORTADOS.items():
		f = motor["fontes"][nome]
		linhas += ["## `%s`" % nome, "", "- bytecode: %d bytes, SHA-256 `%s`" % (f["bytes"], f["sha256"]),
			"- %s" % formula, ""]
	DOC.parent.mkdir(parents=True, exist_ok=True)
	DOC.write_text("\n".join(linhas), encoding="utf-8")


def escrever_desmontagem(pasta: Path) -> None:
	pasta.mkdir(parents=True, exist_ok=True)
	with open(pasta / "motor_all.txt", "w", encoding="utf-8") as f:
		for pi, abc in enumerate(abcs()):
			for m, nome in sorted(abc.method_names().items(), key=lambda kv: kv[1]):
				if m not in abc.bodies:
					continue
				try:
					linhas = A.disasm(abc, abc.bodies[m])
				except Exception:  # noqa: BLE001 — método com opcode desconhecido: pula, é só referência
					continue
				f.write("==== %s (payload %d method %d, %d bytes)\n" % (nome, pi, m, len(abc.bodies[m])))
				f.write("\n".join(l for l in linhas if "debug" not in l) + "\n")


def main() -> None:
	motor = construir()
	OUT.parent.mkdir(parents=True, exist_ok=True)
	OUT.write_text(json.dumps(motor, indent=1, ensure_ascii=False, sort_keys=True) + "\n", encoding="utf-8")
	escrever_doc(motor)
	if "--desmontagem" in sys.argv:
		escrever_desmontagem(Path(sys.argv[sys.argv.index("--desmontagem") + 1]))
	print("ok:", OUT)


if __name__ == "__main__":
	main()
