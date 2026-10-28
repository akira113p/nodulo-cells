#!/usr/bin/env python3
"""Geometria dos modelos do Minecraft lida do bytecode extraído pelo REA.

O REA não descompila Java neste Linux (só inventaria e extrai o jar), então as
classes que ele extraiu (assets/rea/minecraft/net/...) passam pelo `javap -c` do JDK e
este script executa simbolicamente o método que monta o modelo: acompanha a pilha e as
variáveis locais da JVM e registra cada CubeListBuilder.texOffs/mirror/addBox,
CubeDeformation, PartPose e PartDefinition.addOrReplaceChild — pai, nome, pivô,
rotação e caixas. Nada é transcrito à mão.

Limites (conferidos em main):
- código em linha reta: os dois lados de um `if` rodam e o último addOrReplaceChild
  vence. Em PlayerModel.createMesh o braço largo vem depois do fino, então sai o Steve
  "wide" (braço com 4 de largura);
- parâmetros float (o yOffset de HumanoidModel.createMesh) e CubeDeformation recebidos
  valem 0, como o jogo usa para o jogador e o creeper.

    python3 tools/minecraft/geometria_javap.py   # grava assets/rea/minecraft/geometria.json
"""
import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
REA = ROOT / "assets/rea/minecraft"
TARGETS = {
    "steve": ("net.minecraft.client.model.player.PlayerModel", "createMesh"),
    "aldeao": ("net.minecraft.client.model.npc.VillagerModel", "createBodyModel"),
    "creeper": ("net.minecraft.client.model.monster.creeper.CreeperModel", "createBodyLayer"),
}

_javap_cache = {}


def javap(cls: str) -> str:
    if cls not in _javap_cache:
        _javap_cache[cls] = subprocess.run(["javap", "-c", "-p", "-cp", str(REA), cls],
                                           check=True, capture_output=True, text=True).stdout
    return _javap_cache[cls]


def method_body(src: str, name: str) -> list:
    m = re.search(r"\n  [^\n]*static [^\n]* " + re.escape(name) + r"\((.*?)\);\n    Code:\n(.*?)(?:\n\n|\n})", src, re.S)
    if not m:
        raise SystemExit(f"método {name} não encontrado")
    out = []
    for line in m.group(2).splitlines():
        mm = re.match(r"\s*(\d+): (\w+)\s*(.*)", line)
        if mm:
            out.append((mm.group(2), mm.group(3)))
    return out


def descriptor_args(desc: str) -> list:
    params = desc[desc.index("(") + 1:desc.index(")")]
    return re.findall(r"\[*(?:L[^;]+;|[ZBCSIJFD])", params)


class Part:
    def __init__(self, name, parent):
        self.name, self.parent = name, parent
        self.pivot, self.rot, self.boxes = [0.0, 0.0, 0.0], [0.0, 0.0, 0.0], []


class Mesh:
    def __init__(self):
        self.parts = {"root": Part("root", None)}

    def add(self, parent: str, name: str, builder: dict, pose: dict) -> Part:
        # addOrReplaceChild: o mesmo nome substitui a peça (e o que estava pendurado nela)
        p = Part(name, parent)
        p.pivot, p.rot = list(pose["offset"]), list(pose["rot"])
        p.boxes = [dict(b) for b in builder["boxes"]]
        self.parts[name] = p
        return p


def run(cls: str, method: str, mesh: Mesh = None) -> Mesh:
    code = method_body(javap(cls), method)
    mesh = mesh or Mesh()
    stack, local = [], {}
    # parâmetros: CubeDeformation recebido = sem inflar, float/boolean = 0
    for i in range(4):
        local[i] = {"cls": "deform", "grow": 0.0}
    for op, arg in code:
        comment = arg.split("//", 1)[1].strip() if "//" in arg else ""
        if re.match(r"[fi]const_", op):
            stack.append(float(op.split("_")[1].replace("m1", "-1")))
        elif op in ("bipush", "sipush"):
            stack.append(float(arg.split()[0]))
        elif op in ("ldc", "ldc_w"):
            kind, _, val = comment.partition(" ")
            stack.append(float(val.rstrip("fF")) if kind in ("float", "int") else val)
        elif re.match(r"[fi]load", op):
            stack.append(0.0)
        elif re.match(r"aload", op):
            n = int(op.split("_")[1]) if "_" in op else int(arg.split()[0])
            stack.append(local.get(n, {"cls": "?"}))
        elif re.match(r"astore", op):
            n = int(op.split("_")[1]) if "_" in op else int(arg.split()[0])
            local[n] = stack.pop()
        elif op in ("fadd", "fsub", "fmul", "fdiv"):
            b, a = stack.pop(), stack.pop()
            stack.append({"fadd": a + b, "fsub": a - b, "fmul": a * b, "fdiv": a / b if b else 0.0}[op])
        elif op == "fneg":
            stack.append(-stack.pop())
        elif op in ("i2f", "f2i", "checkcast", "goto", "nop"):
            pass
        elif op.startswith("if"):
            stack.pop()
            if op.startswith("if_") or op.startswith("ifacmp") or op.startswith("if_icmp"):
                stack.pop()
        elif op == "new":
            stack.append({"cls": comment.split()[-1].split("/")[-1]})
        elif op == "dup":
            stack.append(stack[-1])
        elif op in ("pop",):
            stack.pop()
        elif op == "getstatic":
            field = comment.split()[-1]
            if "PartPose.ZERO" in field:
                stack.append({"cls": "pose", "offset": (0.0, 0.0, 0.0), "rot": (0.0, 0.0, 0.0)})
            elif "CubeDeformation.NONE" in field:
                stack.append({"cls": "deform", "grow": 0.0})
            else:
                stack.append({"cls": "?", "field": field})
        elif op.startswith("invoke"):
            m = re.search(r"Method (?:([\w/$]+)\.)?(\"?<?\w+>?\"?):(\(.*?\)\S+)", comment)
            owner, name, desc = (m.group(1) or cls.replace(".", "/")), m.group(2).strip('"'), m.group(3)
            nargs = len(descriptor_args(desc))
            args = stack[len(stack) - nargs:] if nargs else []
            del stack[len(stack) - nargs:]
            recv = stack.pop() if op != "invokestatic" else None
            ret = desc[desc.index(")") + 1:]
            short = owner.split("/")[-1]
            result = {"cls": "?"}
            if name == "<init>":
                if short == "CubeDeformation" and recv is not None:
                    recv.update({"cls": "deform", "grow": float(args[0])})
                elif short == "MeshDefinition" and recv is not None:
                    recv.update({"cls": "mesh"})
                continue
            if short == "CubeListBuilder" and name == "create":
                result = {"cls": "builder", "boxes": [], "tex": (0, 0), "mirror": False}
            elif short == "CubeListBuilder" and name == "texOffs":
                recv["tex"] = (int(args[0]), int(args[1]))
                result = recv
            elif short == "CubeListBuilder" and name == "mirror":
                recv["mirror"] = bool(args[0]) if args else True
                result = recv
            elif short == "CubeListBuilder" and name == "addBox":
                floats = [a for a in args if isinstance(a, float)]
                kinds = descriptor_args(desc)
                grow = next((a["grow"] for a in args if isinstance(a, dict) and a.get("cls") == "deform"), 0.0)
                mirror = recv["mirror"]
                if kinds and kinds[-1] == "Z":
                    mirror = bool(args[-1])
                    floats = floats[:-1]
                recv["boxes"].append({"tex": list(recv["tex"]), "origem": floats[0:3], "tamanho": floats[3:6],
                                      "inflar": grow, "espelhar": mirror})
                result = recv
            elif short == "CubeDeformation" and name == "extend":
                result = {"cls": "deform", "grow": recv["grow"] + float(args[0])}
            elif short == "PartPose" and name in ("offset", "offsetAndRotation", "rotation"):
                vals = [float(a) for a in args]
                if name == "offset":
                    result = {"cls": "pose", "offset": tuple(vals), "rot": (0.0, 0.0, 0.0)}
                elif name == "rotation":
                    result = {"cls": "pose", "offset": (0.0, 0.0, 0.0), "rot": tuple(vals)}
                else:
                    result = {"cls": "pose", "offset": tuple(vals[:3]), "rot": tuple(vals[3:])}
            elif short == "MeshDefinition" and name == "getRoot":
                result = {"cls": "part", "name": "root"}
            elif short == "PartDefinition" and name == "addOrReplaceChild":
                part = mesh.add(recv["name"], args[0], args[1], args[2])
                result = {"cls": "part", "name": part.name}
            elif short == "PartDefinition" and name == "getChild":
                result = {"cls": "part", "name": args[0]}
            elif short == "HumanoidModel" and name == "createMesh":
                # PlayerModel parte do humanoide: roda o método dele na mesma malha
                run("net.minecraft.client.model.HumanoidModel", "createMesh", mesh)
                result = {"cls": "mesh"}
            elif short == "LayerDefinition" and name == "create":
                mesh.texture_size = (int(args[1]), int(args[2]))
                result = {"cls": "layer"}
            if ret != "V":
                stack.append(result)
        elif op in ("areturn", "return"):
            break
    return mesh


def as_json(mesh: Mesh) -> dict:
    parts = []
    for p in mesh.parts.values():
        if p.name == "root":
            continue
        parts.append({"nome": p.name, "pai": p.parent, "pivo": p.pivot, "rot": p.rot, "caixas": p.boxes})
    return {"pecas": parts}


def main():
    out = {}
    for npc, (cls, method) in TARGETS.items():
        out[npc] = as_json(run(cls, method))
        out[npc]["classe"], out[npc]["metodo"] = cls, method
    # conferências do que o interpretador assume
    steve = {p["nome"]: p for p in out["steve"]["pecas"]}
    assert steve["left_arm"]["caixas"][0]["tamanho"][0] == 4.0, "esperava o braço largo (wide) do Steve"
    assert any(b["inflar"] > 0 for b in steve["jacket"]["caixas"]), "camada externa sem inflar"
    vil = {p["nome"]: p for p in out["aldeao"]["pecas"]}
    assert vil["nose"]["pai"] == "head" and vil["hat_rim"]["pai"] == "hat", "hierarquia do aldeão"
    assert vil["left_leg"]["caixas"][0]["espelhar"], "perna esquerda do aldeão é espelhada"
    dst = REA / "geometria.json"
    dst.write_text(json.dumps(out, indent=1, ensure_ascii=False) + "\n")
    for npc, d in out.items():
        print(f"{npc:8} {d['classe'].split('.')[-1]}.{d['metodo']}: " +
              ", ".join(f"{p['nome']}({len(p['caixas'])})" for p in d["pecas"]))


if __name__ == "__main__":
    main()
