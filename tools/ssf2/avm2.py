"""Leitor de ActionScript 3 (ABC / AVM2) para as tags DoABC dos SWFs do SSF2.

O SSF2 desenha os sprites dos personagens com cores-chave e troca pela paleta do figurino
em tempo de execução. As paletas ("paletteSwap": {"colors": [...], "replacements": [...]})
estão no código AS3 do personagem, como literais de objeto. Este módulo lê o pool de
constantes e os corpos de método e roda um avaliador simbólico da pilha que reconstrói
esses literais (newobject / newarray / push*).
"""
import struct


class R:
	def __init__(self, d, p=0):
		self.d = d
		self.p = p

	def u8(self):
		v = self.d[self.p]
		self.p += 1
		return v

	def u16(self):
		v = struct.unpack_from("<H", self.d, self.p)[0]
		self.p += 2
		return v

	def s24(self):
		b = self.d[self.p:self.p + 3]
		self.p += 3
		v = b[0] | (b[1] << 8) | (b[2] << 16)
		return v - (1 << 24) if v & 0x800000 else v

	def u30(self):
		v = 0
		shift = 0
		for _ in range(5):
			b = self.d[self.p]
			self.p += 1
			v |= (b & 0x7F) << shift
			shift += 7
			if not b & 0x80:
				break
		return v

	def s32(self):
		v = self.u30() & 0xFFFFFFFF
		return v - (1 << 32) if v & 0x80000000 else v

	def d64(self):
		v = struct.unpack_from("<d", self.d, self.p)[0]
		self.p += 8
		return v


class ABC:
	def __init__(self, data: bytes):
		r = R(data)
		r.u16()
		r.u16()
		n = r.u30()
		self.ints = [0] + [r.s32() for _ in range(max(0, n - 1))]
		n = r.u30()
		self.uints = [0] + [r.u30() & 0xFFFFFFFF for _ in range(max(0, n - 1))]
		n = r.u30()
		self.doubles = [float("nan")] + [r.d64() for _ in range(max(0, n - 1))]
		n = r.u30()
		self.strings = [""]
		for _ in range(max(0, n - 1)):
			ln = r.u30()
			self.strings.append(data[r.p:r.p + ln].decode("utf-8", "replace"))
			r.p += ln
		n = r.u30()
		self.namespaces = [None]
		for _ in range(max(0, n - 1)):
			kind = r.u8()
			self.namespaces.append((kind, r.u30()))
		n = r.u30()
		for _ in range(max(0, n - 1)):
			c = r.u30()
			for _ in range(c):
				r.u30()
		n = r.u30()
		self.multinames = [None]
		for _ in range(max(0, n - 1)):
			kind = r.u8()
			name = None
			if kind in (0x07, 0x0D):
				r.u30()
				name = r.u30()
			elif kind in (0x0F, 0x10):
				name = r.u30()
			elif kind in (0x11, 0x12):
				pass
			elif kind in (0x09, 0x0E):
				name = r.u30()
				r.u30()
			elif kind in (0x1B, 0x1C):
				r.u30()
			elif kind == 0x1D:
				name = ("typename", r.u30())
				for _ in range(r.u30()):
					r.u30()
			else:
				raise ValueError("multiname kind 0x%x" % kind)
			self.multinames.append(name)
		n = r.u30()
		self.methods = []
		self.padroes = {}  # índice do método → valores-padrão dos parâmetros opcionais (os últimos)
		for mi in range(n):
			pc = r.u30()
			r.u30()
			for _ in range(pc):
				r.u30()
			name = r.u30()
			flags = r.u8()
			if flags & 0x08:
				opcoes = []
				for _ in range(r.u30()):
					val, kind = r.u30(), r.u8()
					opcoes.append(self._opcao(val, kind))
				self.padroes[mi] = opcoes
			if flags & 0x80:
				for _ in range(pc):
					r.u30()
			self.methods.append(name)
		n = r.u30()
		for _ in range(n):
			r.u30()
			for _ in range(r.u30()):
				r.u30()
				r.u30()
		nclass = r.u30()
		self.instances = []
		self.supers = {}  # nome da classe -> nome da superclasse (para saber o tipo de um clipe)
		for _ in range(nclass):
			name = r.u30()
			sup = r.u30()
			self.supers[self.mname(name)] = self.mname(sup)
			flags = r.u8()
			if flags & 0x08:
				r.u30()
			for _ in range(r.u30()):
				r.u30()
			iinit = r.u30()
			traits = self._traits(r)
			self.instances.append((self.mname(name), iinit, traits))
		self.classes = []
		for _ in range(nclass):
			cinit = r.u30()
			self.classes.append((cinit, self._traits(r)))
		n = r.u30()
		for _ in range(n):
			r.u30()
			self._traits(r)
		n = r.u30()
		self.bodies = {}
		for _ in range(n):
			m = r.u30()
			r.u30()
			r.u30()
			r.u30()
			r.u30()
			ln = r.u30()
			code = data[r.p:r.p + ln]
			r.p += ln
			for _ in range(r.u30()):
				for _ in range(5):
					r.u30()
			self._traits(r)
			self.bodies[m] = code

	def _traits(self, r):
		out = []
		for _ in range(r.u30()):
			name = r.u30()
			kind = r.u8()
			t = kind & 0x0F
			if t in (0, 6):
				r.u30()
				r.u30()
				vi = r.u30()
				if vi:
					r.u8()
				out.append(("slot", self.mname(name), None))
			elif t in (1, 2, 3):
				r.u30()
				out.append(("method", self.mname(name), r.u30()))
			elif t in (4, 5):
				r.u30()
				out.append(("class", self.mname(name), r.u30()))
			if kind & 0x40:
				for _ in range(r.u30()):
					r.u30()
		return out

	def mname(self, i):
		mn = self.multinames[i] if 0 < i < len(self.multinames) else None
		if isinstance(mn, int):
			return self.strings[mn]
		return mn

	def _opcao(self, val: int, kind: int):
		"""Valor-padrão de um parâmetro opcional (constant kind da ABC)."""
		if kind == 0x03:
			return self.ints[val]
		if kind == 0x04:
			return self.uints[val]
		if kind == 0x06:
			v = self.doubles[val]
			return int(v) if v == v and float(v).is_integer() else v
		if kind == 0x01:
			return self.strings[val]
		return {0x0B: True, 0x0A: False, 0x0C: None, 0x00: None}.get(kind)

	def method_names(self):
		"""índice do método -> 'Classe.metodo'"""
		out = {}
		for (cname, iinit, traits), (cinit, ctraits) in zip(self.instances, self.classes):
			out[iinit] = "%s.<init>" % cname
			out[cinit] = "%s.<cinit>" % cname
			for kind, name, m in traits + ctraits:
				if kind == "method":
					out[m] = "%s.%s" % (cname, name)
		return out


class Obj(dict):
	pass


def evaluate(abc: ABC, code: bytes):
	"""Avaliação simbólica: devolve os valores (dicts/listas) construídos pelo método.

	Só os literais interessam; o resto vira marcadores. Ramos são seguidos em linha reta.
	"""
	r = R(code)
	stack = []
	built = []

	def pop(n=1):
		vals = []
		for _ in range(n):
			vals.append(stack.pop() if stack else None)
		return vals[::-1]

	while r.p < len(code):
		op = r.u8()
		if op == 0x24:  # pushbyte
			v = r.u8()
			stack.append(v - 256 if v > 127 else v)
		elif op == 0x25:
			v = r.u30()
			stack.append(v - (1 << 16) if v & 0x8000 else v)
		elif op == 0x2C:
			stack.append(abc.strings[r.u30()])
		elif op == 0x2D:
			stack.append(abc.ints[r.u30()])
		elif op == 0x2E:
			stack.append(abc.uints[r.u30()])
		elif op == 0x2F:
			stack.append(abc.doubles[r.u30()])
		elif op == 0x26:
			stack.append(True)
		elif op == 0x27:
			stack.append(False)
		elif op in (0x20, 0x21, 0x28):
			stack.append(None)
		elif op == 0x55:  # newobject
			n = r.u30()
			vals = pop(2 * n)
			o = Obj()
			for i in range(n):
				o[str(vals[2 * i])] = vals[2 * i + 1]
			stack.append(o)
			built.append(o)
		elif op == 0x56:  # newarray
			n = r.u30()
			stack.append(pop(n))
		elif op in (0x60, 0x5D, 0x5E):  # getlex / findpropstrict / findproperty
			stack.append(("ref", abc.mname(r.u30())))
		elif op == 0x66:  # getproperty
			mn = abc.mname(r.u30())
			o = pop(1)[0]
			stack.append(("get", o, mn))
		elif op in (0x61, 0x68):  # setproperty / initproperty
			mn = abc.mname(r.u30())
			v, o = pop(2)[::-1]
			if isinstance(v, (Obj, list)):
				built.append(Obj({"__set__": mn, "value": v}))
		elif op in (0x46, 0x4F, 0x4C, 0x45, 0x4E):  # callproperty / callpropvoid / callproplex / callsuper / callsupervoid
			mn = abc.mname(r.u30())
			n = r.u30()
			args = pop(n)
			o = pop(1)[0]
			if op in (0x46, 0x4C, 0x45):
				stack.append(("call", o, mn, args))
		elif op == 0x4A:  # constructprop
			mn = abc.mname(r.u30())
			n = r.u30()
			pop(n)
			pop(1)
			stack.append(("new", mn))
		elif op in (0x42, 0x41):  # construct / call
			n = r.u30()
			pop(n + (1 if op == 0x42 else 2))
			stack.append(None)
		elif op == 0x49:  # constructsuper
			pop(r.u30() + 1)
		elif op in (0xD0, 0xD1, 0xD2, 0xD3):
			stack.append(("local", op - 0xD0))
		elif op == 0x62:
			stack.append(("local", r.u30()))
		elif op in (0xD4, 0xD5, 0xD6, 0xD7):
			pop(1)
		elif op == 0x63:
			r.u30()
			pop(1)
		elif op in (0x30, 0x29, 0x1D, 0x1C):  # pushscope / pop / popscope / pushwith
			if op in (0x30, 0x29, 0x1C):
				pop(1)
		elif op in (0x47, 0x48):
			if op == 0x48:
				v = pop(1)[0]
				if isinstance(v, (Obj, list)):
					built.append(Obj({"__return__": True, "value": v}))
		elif op == 0x2A:  # dup
			v = stack[-1] if stack else None
			stack.append(v)
		elif op == 0x2B:  # swap
			if len(stack) >= 2:
				stack[-1], stack[-2] = stack[-2], stack[-1]
		elif op in (0x73, 0x74, 0x75, 0x76, 0x70, 0x80, 0x85, 0x82, 0x87, 0x95, 0x96, 0x90, 0x91, 0x93, 0x94, 0xC0, 0xC1, 0xC4):
			if op in (0x80, 0x85, 0x87):
				r.u30()
			if op == 0x87:
				pop(1)
		elif op in (0x10, 0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x17, 0x18, 0x19, 0x1A, 0x0C, 0x0D, 0x0E, 0x0F):
			r.s24()
			if op in (0x11, 0x12):
				pop(1)
			elif op != 0x10:
				pop(2)
		elif op == 0x1B:  # lookupswitch
			r.s24()
			for _ in range(r.u30() + 1):
				r.s24()
			pop(1)
		elif op in (0xA0, 0xA1, 0xA2, 0xA3, 0xA4, 0xA5, 0xA6, 0xA7, 0xA8, 0xA9, 0xAA, 0xAB, 0xAC, 0xAD, 0xAE, 0xAF, 0xB0, 0xB1, 0xB3, 0xB4, 0xC5, 0xC6, 0xC7):
			pop(2)
			stack.append(None)
		elif op in (0x58, 0x59, 0x5A, 0x6A, 0x6C, 0x6D, 0x6E, 0x6F, 0x65, 0x64, 0x57, 0x40, 0x31, 0x32, 0x03, 0x08, 0x09, 0x02, 0x01, 0xEF, 0xF0, 0xF1, 0xF2, 0x06, 0x86, 0xC2, 0xC3, 0x92, 0x97, 0x78, 0x71, 0x72, 0x77, 0x5F):
			# instruções com operandos que não importam aqui
			if op in (0x58, 0x59, 0x5A, 0x6A, 0x6C, 0x6D, 0x6E, 0x6F, 0x65, 0x40, 0x31, 0x06, 0x86, 0xC2, 0xC3, 0x92, 0x5F):
				r.u30()
			if op == 0x32:
				r.u30()
				r.u30()
			if op == 0xEF:
				r.u8()
				r.u30()
				r.u8()
				r.u30()
			if op in (0xF0, 0xF1):
				r.u30()
			if op == 0x6C:
				pop(1)
				stack.append(None)
			elif op == 0x6D:
				pop(2)
			elif op == 0x5A:
				pass
			elif op == 0x58:
				stack.append(None)
			elif op == 0x40:
				stack.append(None)
			elif op == 0x64:
				stack.append(("ref", "global"))
			elif op == 0x65:
				stack.append(None)
			elif op == 0x03:
				pop(1)
		else:
			# instrução desconhecida: para (o literal que procuramos já foi lido)
			break
	return built


def doabc_payloads(swf):
	"""Dados ABC de cada tag DoABC (82) / DoABC1 (72) do SWF."""
	import swf as S
	out = []
	for code, p, ln in S.iter_tags(swf.data, swf.body, len(swf.data)):
		if code == 82:
			end = swf.data.index(0, p + 4)
			out.append(swf.data[end + 1:p + ln])
		elif code == 72:
			out.append(swf.data[p:p + ln])
	return out


# --- desmontador (para estudar o código; não é usado na extração) -------------------------

OPS = {
	0x01: ("bkpt", ""), 0x02: ("nop", ""), 0x03: ("throw", ""), 0x04: ("getsuper", "m"), 0x05: ("setsuper", "m"),
	0x06: ("dxns", "s"), 0x07: ("dxnslate", ""), 0x08: ("kill", "u"), 0x09: ("label", ""),
	0x0C: ("ifnlt", "j"), 0x0D: ("ifnle", "j"), 0x0E: ("ifngt", "j"), 0x0F: ("ifnge", "j"), 0x10: ("jump", "j"),
	0x11: ("iftrue", "j"), 0x12: ("iffalse", "j"), 0x13: ("ifeq", "j"), 0x14: ("ifne", "j"), 0x15: ("iflt", "j"),
	0x16: ("ifle", "j"), 0x17: ("ifgt", "j"), 0x18: ("ifge", "j"), 0x19: ("ifstricteq", "j"), 0x1A: ("ifstrictne", "j"),
	0x1B: ("lookupswitch", "L"), 0x1C: ("pushwith", ""), 0x1D: ("popscope", ""), 0x1E: ("nextname", ""),
	0x1F: ("hasnext", ""), 0x20: ("pushnull", ""), 0x21: ("pushundefined", ""), 0x23: ("nextvalue", ""),
	0x24: ("pushbyte", "b"), 0x25: ("pushshort", "u"), 0x26: ("pushtrue", ""), 0x27: ("pushfalse", ""),
	0x28: ("pushnan", ""), 0x29: ("pop", ""), 0x2A: ("dup", ""), 0x2B: ("swap", ""), 0x2C: ("pushstring", "s"),
	0x2D: ("pushint", "i"), 0x2E: ("pushuint", "I"), 0x2F: ("pushdouble", "d"), 0x30: ("pushscope", ""),
	0x31: ("pushnamespace", "u"), 0x32: ("hasnext2", "uu"), 0x35: ("li8", ""), 0x36: ("li16", ""), 0x37: ("li32", ""),
	0x38: ("lf32", ""), 0x39: ("lf64", ""), 0x3A: ("si8", ""), 0x3B: ("si16", ""), 0x3C: ("si32", ""), 0x3D: ("sf32", ""),
	0x3E: ("sf64", ""), 0x40: ("newfunction", "u"), 0x41: ("call", "u"), 0x42: ("construct", "u"),
	0x43: ("callmethod", "uu"), 0x44: ("callstatic", "uu"), 0x45: ("callsuper", "mu"), 0x46: ("callproperty", "mu"),
	0x47: ("returnvoid", ""), 0x48: ("returnvalue", ""), 0x49: ("constructsuper", "u"), 0x4A: ("constructprop", "mu"),
	0x4C: ("callproplex", "mu"), 0x4E: ("callsupervoid", "mu"), 0x4F: ("callpropvoid", "mu"), 0x50: ("sxi1", ""),
	0x51: ("sxi8", ""), 0x52: ("sxi16", ""), 0x53: ("applytype", "u"), 0x55: ("newobject", "u"), 0x56: ("newarray", "u"),
	0x57: ("newactivation", ""), 0x58: ("newclass", "u"), 0x59: ("getdescendants", "m"), 0x5A: ("newcatch", "u"),
	0x5D: ("findpropstrict", "m"), 0x5E: ("findproperty", "m"), 0x5F: ("finddef", "m"), 0x60: ("getlex", "m"),
	0x61: ("setproperty", "m"), 0x62: ("getlocal", "u"), 0x63: ("setlocal", "u"), 0x64: ("getglobalscope", ""),
	0x65: ("getscopeobject", "u"), 0x66: ("getproperty", "m"), 0x68: ("initproperty", "m"), 0x6A: ("deleteproperty", "m"),
	0x6C: ("getslot", "u"), 0x6D: ("setslot", "u"), 0x6E: ("getglobalslot", "u"), 0x6F: ("setglobalslot", "u"),
	0x70: ("convert_s", ""), 0x71: ("esc_xelem", ""), 0x72: ("esc_xattr", ""), 0x73: ("convert_i", ""),
	0x74: ("convert_u", ""), 0x75: ("convert_d", ""), 0x76: ("convert_b", ""), 0x77: ("convert_o", ""),
	0x78: ("checkfilter", ""), 0x80: ("coerce", "m"), 0x81: ("coerce_b", ""), 0x82: ("coerce_a", ""), 0x83: ("coerce_i", ""),
	0x84: ("coerce_d", ""), 0x85: ("coerce_s", ""), 0x86: ("astype", "m"), 0x87: ("astypelate", ""), 0x88: ("coerce_u", ""),
	0x89: ("coerce_o", ""), 0x90: ("negate", ""), 0x91: ("increment", ""), 0x92: ("inclocal", "u"), 0x93: ("decrement", ""),
	0x94: ("declocal", "u"), 0x95: ("typeof", ""), 0x96: ("not", ""), 0x97: ("bitnot", ""), 0xA0: ("add", ""),
	0xA1: ("subtract", ""), 0xA2: ("multiply", ""), 0xA3: ("divide", ""), 0xA4: ("modulo", ""), 0xA5: ("lshift", ""),
	0xA6: ("rshift", ""), 0xA7: ("urshift", ""), 0xA8: ("bitand", ""), 0xA9: ("bitor", ""), 0xAA: ("bitxor", ""),
	0xAB: ("equals", ""), 0xAC: ("strictequals", ""), 0xAD: ("lessthan", ""), 0xAE: ("lessequals", ""),
	0xAF: ("greaterthan", ""), 0xB0: ("greaterequals", ""), 0xB1: ("instanceof", ""), 0xB2: ("istype", "m"),
	0xB3: ("istypelate", ""), 0xB4: ("in", ""), 0xC0: ("increment_i", ""), 0xC1: ("decrement_i", ""),
	0xC2: ("inclocal_i", "u"), 0xC3: ("declocal_i", "u"), 0xC4: ("negate_i", ""), 0xC5: ("add_i", ""),
	0xC6: ("subtract_i", ""), 0xC7: ("multiply_i", ""), 0xD0: ("getlocal_0", ""), 0xD1: ("getlocal_1", ""),
	0xD2: ("getlocal_2", ""), 0xD3: ("getlocal_3", ""), 0xD4: ("setlocal_0", ""), 0xD5: ("setlocal_1", ""),
	0xD6: ("setlocal_2", ""), 0xD7: ("setlocal_3", ""), 0xEF: ("debug", "D"), 0xF0: ("debugline", "u"),
	0xF1: ("debugfile", "s"),
}


def disasm(abc: ABC, code: bytes):
	r = R(code)
	out = []
	while r.p < len(code):
		at = r.p
		op = r.u8()
		name, args = OPS.get(op, ("op_%02x" % op, ""))
		vals = []
		for a in args:
			if a == "u":
				vals.append(str(r.u30()))
			elif a == "b":
				v = r.u8()
				vals.append(str(v - 256 if v > 127 else v))
			elif a == "s":
				vals.append(repr(abc.strings[r.u30()]))
			elif a == "i":
				vals.append(str(abc.ints[r.u30()]))
			elif a == "I":
				vals.append(hex(abc.uints[r.u30()]))
			elif a == "d":
				vals.append(str(abc.doubles[r.u30()]))
			elif a == "m":
				vals.append(str(abc.mname(r.u30())))
			elif a == "j":
				off = r.s24()
				vals.append("-> %d" % (r.p + off))
			elif a == "L":
				base = at
				dflt = r.s24()
				n = r.u30()
				cases = [r.s24() for _ in range(n + 1)]
				vals.append("default %d cases %s" % (base + dflt, [base + c for c in cases]))
			elif a == "D":
				r.u8()
				r.u30()
				r.u8()
				r.u30()
		out.append("%5d  %s %s" % (at, name, " ".join(vals)))
		if op not in OPS:
			break
	return out


class ASArray(list):
	"""Array do AS3: lista que também aceita chaves de texto (arr["link"] = ...)."""

	def __init__(self, *a):
		super().__init__(*a)
		self.props = {}


def to_plain(v):
	"""ASArray/dicts aninhados -> tipos do Python (para JSON)."""
	if isinstance(v, ASArray) and v.props and not len(v):
		return {k: to_plain(x) for k, x in v.props.items()}
	if isinstance(v, list):
		return [to_plain(x) for x in v]
	if isinstance(v, dict):
		return {k: to_plain(x) for k, x in v.items()}
	return v


def run_literal_builder(abc: ABC, code: bytes):
	"""Roda um método que só monta dados (como Misc.getCostumeData do SSF2) e devolve o valor
	de retorno. Entende registradores locais, Array/Object novos, push em arrays e nomes de
	propriedade em tempo de execução (obj[nome] = valor)."""
	r = R(code)
	stack = []
	local = {}

	def pop():
		return stack.pop() if stack else None

	def runtime(mn_index):
		kind = None
		mn = abc.multinames[mn_index] if 0 < mn_index < len(abc.multinames) else None
		return mn is None  # MultinameL / RTQNameL: o nome vem da pilha

	while r.p < len(code):
		op = r.u8()
		if op == 0x24:
			v = r.u8()
			stack.append(v - 256 if v > 127 else v)
		elif op == 0x25:
			v = r.u30()
			stack.append(v - (1 << 16) if v & 0x8000 else v)
		elif op == 0x2C:
			stack.append(abc.strings[r.u30()])
		elif op == 0x2D:
			stack.append(abc.ints[r.u30()])
		elif op == 0x2E:
			stack.append(abc.uints[r.u30()])
		elif op == 0x2F:
			v = abc.doubles[r.u30()]
			stack.append(int(v) if v == v and float(v).is_integer() else v)
		elif op == 0x26:
			stack.append(True)
		elif op == 0x27:
			stack.append(False)
		elif op in (0x20, 0x21, 0x28):
			stack.append(None)
		elif op == 0x55:
			n = r.u30()
			vals = [pop() for _ in range(2 * n)][::-1]
			stack.append({str(vals[2 * i]): vals[2 * i + 1] for i in range(n)})
		elif op == 0x56:
			n = r.u30()
			vals = [pop() for _ in range(n)][::-1]
			stack.append(vals)
		elif op in (0x5D, 0x5E, 0x60):
			stack.append(("ref", abc.mname(r.u30())))
		elif op == 0x4A:  # constructprop
			mi = r.u30()
			n = r.u30()
			args = [pop() for _ in range(n)][::-1]
			pop()
			name = abc.mname(mi)
			stack.append(ASArray() if name == "Array" else ({} if name == "Object" else ("new", name, args)))
		elif op == 0x66:  # getproperty
			mi = r.u30()
			name = pop() if runtime(mi) else abc.mname(mi)
			o = pop()
			if isinstance(o, dict):
				stack.append(o.get(name))
			elif isinstance(o, list) and isinstance(name, int):
				stack.append(o[name] if 0 <= name < len(o) else None)
			elif isinstance(o, list) and name == "length":
				stack.append(len(o))
			elif isinstance(o, ASArray):
				stack.append(o.props.get(name))
			else:
				stack.append(("get", name))
		elif op in (0x61, 0x68):  # setproperty / initproperty
			mi = r.u30()
			v = pop()
			name = pop() if runtime(mi) else abc.mname(mi)
			o = pop()
			if isinstance(o, dict):
				o[name] = v
			elif isinstance(o, list) and isinstance(name, int):
				while len(o) <= name:
					o.append(None)
				o[name] = v
			elif isinstance(o, ASArray):
				o.props[name] = v
		elif op in (0x46, 0x4F, 0x4C):  # callproperty / callpropvoid / callproplex
			mi = r.u30()
			n = r.u30()
			args = [pop() for _ in range(n)][::-1]
			name = pop() if runtime(mi) else abc.mname(mi)
			o = pop()
			res = None
			if isinstance(o, list) and name == "push":
				o.extend(args)
				res = len(o)
			if op != 0x4F:
				stack.append(res)
		elif op in (0xD0, 0xD1, 0xD2, 0xD3):
			stack.append(local.get(op - 0xD0))
		elif op == 0x62:
			stack.append(local.get(r.u30()))
		elif op in (0xD4, 0xD5, 0xD6, 0xD7):
			local[op - 0xD4] = pop()
		elif op == 0x63:
			local[r.u30()] = pop()
		elif op in (0x30, 0x29, 0x1D):
			if op != 0x1D:
				pop()
		elif op == 0x2A:
			stack.append(stack[-1] if stack else None)
		elif op == 0x2B:
			if len(stack) >= 2:
				stack[-1], stack[-2] = stack[-2], stack[-1]
		elif op in (0x80, 0x86):
			r.u30()
		elif op in (0x70, 0x73, 0x74, 0x75, 0x76, 0x82, 0x85, 0x88, 0x89, 0x81, 0x83, 0x84, 0x02, 0x09):
			pass
		elif op == 0xEF:
			r.u8()
			r.u30()
			r.u8()
			r.u30()
		elif op in (0xF0, 0xF1):
			r.u30()
		elif op == 0x48:
			return pop()
		elif op == 0x47:
			return None
		else:
			raise ValueError("instrução 0x%02x em %d não suportada" % (op, r.p - 1))
	return None
