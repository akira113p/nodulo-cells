#!/usr/bin/env python3
"""Extrai 8 personagens do Super Smash Flash 2 Beta 1.4.0.1 (McLeodGaming) para o Nódulo Cells.

Uso acadêmico, sem fins comerciais (créditos em CREDITOS.md). Lê direto do .tar do jogo:

1. ./data/data/DAT*.ssf = zlib -> [tamanho do SWF, uint32 BE][n chaves, uint32 BE][n x uint32]
   [SWF descompactado "FWS" v15]. Os DATs dos 8 personagens foram conferidos pelo SymbolClass.
2. Cada personagem é um MovieClip ("link", "zelda"...) com um quadro por estado ("stand",
   "walk", "run", "jump", "taunt"...); cada estado põe um MovieClip de animação na instância
   "stance", e cada quadro dele coloca bitmaps direto na linha do tempo (PlaceObject3 com
   HasImage), junto com caixas de colisão que não são desenhadas (render.py).
3. Os bitmaps usam cores-chave: o SSF2 troca pela paleta do figurino em tempo de execução
   (Utils.replacePaletteHelper -> BitmapData.threshold "==" com máscara 0xFFFFFFFF). As
   paletas estão no recurso "misc" (DAT67, descoberto no manifesto do motor data/run,
   cifrado com Utils.d), no método Misc.getCostumeData (681 KB de bytecode AS3 que monta
   {personagem: [{team}, ..., {base: true, paletteSwap: {colors, replacements}}, ...]}).
   avm2.py roda esse método e aqui se usa o figurino padrão (base: true).
4. Sons: DefineSound em Nellymoser (formato 6). Embrulhados num FLV e convertidos para OGG
   pelo ffmpeg.

Saída:
  assets/sprites/skins/ssf2_<id>/<anim>_strip.png + anim.json  (skins do jogador, [T])
  assets/sprites/ssf2/<id>/npc_idle.png, npc_talk.png          (NPCs dos andares)
  assets/sprites/ssf2/manifest.json                             (entradas "anims" dos NPCs)
  assets/sprites/ssf2/ssf2_extracao.json                       (resumo da extração)
  assets/audio/dc_sfx/voice/ssf2_<id>_<n>.ogg                   (vozes nas conversas)
  assets/audio/dc_sfx/ssf2/<id>_<evento>.ogg                    (pulo, pulo duplo, provocação)

Uso: python3 tools/ssf2/extract_ssf2.py [caminho/SSF2BetaLinux.v1.4.0.1.tar]
"""
import base64
import json
import struct
import subprocess
import sys
import tarfile
import tempfile
import zlib
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import avm2 as A  # noqa: E402
import render as R  # noqa: E402
import swf as S  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
TAR_DEFAULT = Path.home() / "Downloads" / "SSF2BetaLinux.v1.4.0.1.tar"
## chave de Utils.d usada em ResourceManager.<cinit> do motor (data/run) para o manifesto
MANIFEST_KEY = "cedbe0e0-b9de-4e16-92cc-d32781a0bfe0"
## tamanho de um pixel do SSF2 (escala 1.1 do "stance", a do Link) na tela; o Dead Cells usa 2
PX = 2.0
## o jogo roda a 30 quadros por segundo, um quadro da linha do tempo por quadro
FPS = 30.0
MAX_FRAMES = 64

# Animação: (rótulo no clipe do personagem, início, fim, passo). Início e fim podem ser um
# rótulo do clipe da animação ou um número; fim None = próximo rótulo depois do início (ou o
# fim do clipe); fim "end" = fim do clipe.
CHARS = [
	{
		"id": "link", "dat": "DAT370", "sym": "link", "costume": "link", "nome": "Link",
		"anims": {
			"idle": ("stand", "loop", None), "walk": ("walk", 0, "end"), "run": ("run", "run", "turn"),
			"jump": ("jump", "jump", "backflip"), "jump2": ("jump_midair", 0, "backflip"),
			"fall": ("fall", "again", "end"), "land": ("land", 0, "dodgeland"), "roll": ("dodgeroll", 0, "end"),
			"look_self": ("taunt", "taunt_updown", "end"), "sit": ("sleep", 0, 1), "sleep": ("sleep", "again", "end"),
		},
		"talk": ("taunt", "taunt_side", "taunt_updown"),
		"voz": ["link_grunt1", "link_grunt2", "link_grunt3", "link_navi"],
		"sons": {"jump": "link_jump01", "jump2": "link_jump02", "ola": "link_navi"},
	},
	{
		"id": "zelda", "dat": "DAT240", "sym": "zelda", "costume": "zelda", "nome": "Zelda",
		"anims": {
			"idle": ("stand", "loop", None), "walk": ("walk", 0, "end"), "run": ("run", "run", "turn"),
			"jump": ("jump", "jump", "end"), "jump2": ("jump_midair", 0, None),
			"fall": ("fall", "redo", "end"), "land": ("land", 0, "dodgeland"), "roll": ("dodgeroll", 0, "end"),
			"look_self": ("taunt", "taunt_side", "end"), "sit": ("sleep", 0, 1), "sleep": ("sleep", 0, "end"),
		},
		"talk": ("taunt", "taunt_side", "end"),
		"voz": ["zelda_grunt1", "zelda_grunt2", "zelda_grunt3", "zelda_grunt4", "zelda_nayru"],
		"sons": {"jump": "zelda_jump", "jump2": "zelda_jump2_sfx", "ola": "zelda_nayru"},
	},
	{
		"id": "ganondorf", "dat": "DAT230", "sym": "ganondorf", "costume": "ganondorf", "nome": "Ganondorf",
		"anims": {
			"idle": ("stand", "resume", "wait"), "walk": ("walk", 0, "end"), "run": ("run", "run", "turn"),
			"jump": ("jump", "jump", "end"), "jump2": ("jump_midair", 0, None),
			"fall": ("fall", "loop", "bair"), "land": ("land", 0, "dodgeland"), "roll": ("dodgeroll", 0, "end"),
			"look_self": ("taunt", "taunt_neutral", "taunt_side"),
		},
		"talk": ("taunt", "taunt_side", "taunt_updown"),
		"voz": ["ganondorf_heh", "ganondorf_taunt1", "ganondorf_taunt2", "ganondorf_win3", "ganondorf_attackvc2"],
		"sons": {"jump": "ganondorf_jump1", "jump2": "ganondorf_jump2", "ola": "ganondorf_heh"},
	},
	{
		"id": "meta_knight", "dat": "DAT162", "sym": "meta_knight", "costume": "metaknight", "nome": "Meta Knight",
		"anims": {
			"idle": ("stand", "loop", "blink"), "walk": ("walk", "loop", "end"), "run": ("run", "loop", "turn"),
			"jump": ("jump", "jump", "backflip"), "jump2": ("jump_midair", 0, None),
			"fall": ("fall", "capeLoop", "wingsLoop"), "land": ("land", 0, "wingLand"), "roll": ("dodgeroll", 0, "end"),
			"look_self": ("taunt", "taunt_neutral", "taunt_side"), "sit": ("sleep", 0, "again"),
			"sleep": ("sleep", "again", "wakeup"),
		},
		"talk": None,
		"voz": ["mk_grunt1", "mk_grunt2", "mk_taunt", "mk_taunt2", "mk_taunt3"],
		"sons": {"jump": "mk_jump1", "jump2": "mk_jump2", "ola": "mk_taunt"},
	},
	{
		"id": "pit", "dat": "DAT199", "sym": "pit", "costume": "pit", "nome": "Pit",
		"anims": {
			"idle": ("stand", "loop", "blink"), "walk": ("walk", 0, "end"), "run": ("run", "run", "turn"),
			"jump": ("jump", "jump", "backflip"), "jump2": ("jump_midair", 0, None),
			"fall": ("fall", "redo", "end"), "land": ("land", 0, "dodgeland"), "roll": ("dodgeroll", 0, "end"),
			"look_self": ("taunt", "taunt_updown", "taunt_neutral"), "sit": ("sleep", 0, 1), "sleep": ("sleep", "loop", "end"),
		},
		"talk": ("taunt", "taunt_neutral", "taunt_side"),
		"voz": ["pit_vc_taunt1", "pit_vc_taunt2", "bye_now", "pit_vc_attack02", "pit_vc_attack04"],
		"sons": {"jump": "pit_jump", "jump2": "pit_jump2", "ola": "pit_vc_taunt1"},
	},
	{
		"id": "gameandwatch", "dat": "DAT99", "sym": "gameandwatch", "costume": "gameandwatch", "nome": "Mr. Game & Watch",
		"anims": {
			"idle": ("stand", "loop", "uncrouch"), "walk": ("walk", "loop", "end"), "run": ("run", "run", "turn"),
			"jump": ("jump", "jump", "backflip"), "jump2": ("jump_midair", 0, None),
			"fall": ("fall", "redo", "end"), "land": ("land", 0, "dodgeland"), "roll": ("dodgeroll", 0, "end"),
			"look_self": ("taunt", "taunt_neutral", "taunt_side"), "sit": ("sleep", 0, "again"),
			"sleep": ("sleep", "again", "end"),
		},
		"talk": ("taunt", "taunt_side", "end"),
		"voz": ["beep_1", "beep_high", "beep_low", "beep_mid_high", "beep_low_mid", "beep5"],
		"sons": {"jump": "beep_jump", "jump2": "beep_jump_midair", "ola": "gw_taunt"},
	},
	{
		"id": "pacman", "dat": "DAT374", "sym": "pacman", "costume": "pacman", "nome": "Pac-Man",
		"anims": {
			"idle": ("stand", "loop", None), "walk": ("walk", 0, "end"), "run": ("run", "run", "turn"),
			"jump": ("jump", 0, "backflip"), "jump2": ("jump_midair", 0, None),
			"fall": ("fall", "redo", "end"), "land": ("land", 0, "dodgeland"), "roll": ("dodgeroll", 0, "end"),
			"look_self": ("taunt", "taunt_side", "end"), "sit": ("sleep", 0, 1), "sleep": ("sleep", "loop", "end"),
		},
		"talk": ("taunt", "taunt_updown", "taunt_side"),
		"voz": ["pacman_entry", "pacman_entry2", "pacman_combo1", "pacman_combo3", "pacman_jump2"],
		"sons": {"jump": "pacman_jump", "jump2": "pacman_jump2", "ola": "pacman_entry"},
	},
	{
		"id": "rayman", "dat": "DAT87", "sym": "rayman", "costume": "rayman", "nome": "Rayman",
		"anims": {
			"idle": ("stand", "loop", "idle"), "walk": ("walk", "loop", "end"), "run": ("run", "run", "turn"),
			"jump": ("jump", 0, "done"), "jump2": ("jump_midair", 0, None),
			"fall": ("fall", "redo", "end"), "land": ("land", 0, "dodgeland"), "roll": ("dodgeroll", 0, "end"),
			"look_self": ("taunt", "taunt_updown", "taunt_neutral"),
		},
		"talk": ("taunt", "taunt_neutral", "taunt_side"),
		"voz": ["ssf2_snd_vfx_rayman_attack01", "ssf2_snd_vfx_rayman_attack02", "ssf2_snd_vfx_rayman_attack03",
			"ssf2_snd_vfx_rayman_win", "ssf2_snd_vfx_rayman_taunt"],
		"sons": {"jump": "ssf2_snd_vfx_rayman_jump01", "jump2": "ssf2_snd_sfx_rayman_jump02", "ola": "ssf2_snd_vfx_rayman_taunt"},
	},
]
## animações que repetem o que outra já tem (anim.json aponta, a tira não é duplicada)
ALIASES = {"oh_yes": "look_self"}


# --- leitura do jogo ------------------------------------------------------------------------

def read_member(tar: tarfile.TarFile, name: str) -> bytes:
	f = tar.extractfile(name)
	if f is None:
		raise SystemExit("faltou %s no .tar" % name)
	return f.read()


def engine_manifest(tar):
	"""Manifesto de recursos do motor (data/run): SWF zlib ("CWS") com o JSON cifrado."""
	raw = read_member(tar, "./data/run")
	if raw[:3] != b"CWS":
		raise SystemExit("data/run não é um SWF compactado")
	swf = b"FWS" + raw[3:8] + zlib.decompress(raw[8:])
	w = S.SWF(swf)
	blob = None
	for code, p, ln in S.iter_tags(swf, w.body, len(swf)):
		if code == 87 and w.names.get(struct.unpack_from("<H", swf, p)[0], "").endswith("manifestJSON"):
			blob = swf[p + 6:p + ln]
	if blob is None:
		raise SystemExit("manifesto do motor não encontrado")
	return json.loads(base64.b64decode(utils_d(blob.decode("utf-8-sig").strip(), MANIFEST_KEY)).decode("utf-8"))


def utils_d(text: str, key: str) -> str:
	"""Utils.d do SSF2: Base64 e depois cada caractere menos um caractere da chave (rotativa,
	começando pelo último, porque o código faz substr(i % len - 1, 1))."""
	s = base64.b64decode(text).decode("utf-8")
	n = len(key)
	return "".join(chr(ord(s[i]) - ord(key[(i % n) - 1])) for i in range(len(s)))


def costume_data(tar, manifest):
	misc = manifest["misc"]["misc"]["file_pub"]
	w = S.SWF(S.ssf_to_swf(read_member(tar, "./data/data/" + misc)))
	abc = A.ABC(A.doabc_payloads(w)[0])
	names = abc.method_names()
	m = next(k for k, v in names.items() if v == "Misc.getCostumeData")
	return misc, A.to_plain(A.run_literal_builder(abc, abc.bodies[m]))


# --- quadros ----------------------------------------------------------------------------------

def stance_of(w: S.SWF, main: int, label: str):
	msp = w.sprite(main)
	if label not in msp.labels:
		raise SystemExit("rótulo %s não existe" % label)
	dl = R.display_lists(msp)[msp.labels[label]]
	for d in sorted(dl):
		if dl[d].name == "stance":
			return dl[d]
	raise SystemExit("sem instância stance em %s" % label)


def segment(sp: S.Sprite, start, end):
	n = len(sp.frames)
	labels = sorted(sp.labels.items(), key=lambda kv: kv[1])
	a = sp.labels[start] if isinstance(start, str) else int(start)
	if end == "end":
		b = n
	elif end is None:
		b = next((f for _, f in labels if f > a), n)
	elif isinstance(end, str):
		b = sp.labels.get(end, n)
	else:
		b = int(end)
	return a, max(a + 1, min(b, n))


def render_anim(w, main, spec, palette, base_scale):
	"""Quadros (imagens RGBA grandes, origem do personagem em ORIGIN) e fps."""
	label, start, end = spec
	st = stance_of(w, main, label)
	sp = w.sprite(st.char)
	a, b = segment(sp, start, end)
	idx = list(range(a, b))
	fps = FPS
	if len(idx) > MAX_FRAMES:
		idx = idx[::2]
		fps = FPS / 2.0
	r = R.Renderer(w, CANVAS, (1.0 / (20.0 * base_scale), 0.0, 0.0, 1.0 / (20.0 * base_scale), ORIGIN[0], ORIGIN[1]), palette=palette)
	return [r.render_sprite_frame(st.char, f, st.matrix) for f in idx], fps, (a, b)


CANVAS = (720, 640)
ORIGIN = (360, 470)


def union_bbox(frames):
	bb = None
	for im in frames:
		b = im.getbbox()
		if b:
			bb = b if bb is None else (min(bb[0], b[0]), min(bb[1], b[1]), max(bb[2], b[2]), max(bb[3], b[3]))
	return bb or (ORIGIN[0] - 1, ORIGIN[1] - 1, ORIGIN[0] + 1, ORIGIN[1] + 1)


def strip(frames, box):
	w = box[2] - box[0]
	h = box[3] - box[1]
	out = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
	for i, im in enumerate(frames):
		out.alpha_composite(im.crop(box), (i * w, 0))
	return out, w, h


# --- sons -------------------------------------------------------------------------------------

def nelly_flv(data: bytes, rate: int, is16: bool, stereo: bool) -> bytes:
	"""Nellymoser cru do DefineSound dentro de um FLV (codec 6), que o ffmpeg decodifica."""
	rc = {5512: 0, 11025: 1, 22050: 2, 44100: 3}[rate]
	flags = (6 << 4) | (rc << 2) | (2 if is16 else 0) | (1 if stereo else 0)
	out = bytearray(b"FLV\x01\x04\x00\x00\x00\x09\x00\x00\x00\x00")
	block = 64 * 8
	ts = 0.0
	for i in range(0, len(data), block):
		chunk = data[i:i + block]
		body = bytes([flags]) + chunk
		t = int(ts)
		out += bytes([8]) + len(body).to_bytes(3, "big") + (t & 0xFFFFFF).to_bytes(3, "big") + bytes([(t >> 24) & 255]) + b"\0\0\0"
		out += body + (11 + len(body)).to_bytes(4, "big")
		ts += len(chunk) / 64 * 256 * 1000.0 / rate
	return bytes(out)


def export_sound(w: S.SWF, name: str, dst: Path):
	cid = w.symbols.get(name)
	if cid is None or w.kind(cid) != "sound":
		print("   (som %s não encontrado)" % name)
		return None
	fmt, rate, is16, stereo, samples, data = w.sound(cid)
	with tempfile.TemporaryDirectory() as tmp:
		src = Path(tmp) / "in"
		if fmt == 6:
			src = src.with_suffix(".flv")
			src.write_bytes(nelly_flv(data, rate, is16, stereo))
		elif fmt == 2:
			src = src.with_suffix(".mp3")
			src.write_bytes(data[2:])  # SeekSamples (SI16) antes dos quadros MP3
		elif fmt in (0, 3):
			import wave
			src = src.with_suffix(".wav")
			with wave.open(str(src), "wb") as wf:
				wf.setnchannels(2 if stereo else 1)
				wf.setsampwidth(2 if is16 else 1)
				wf.setframerate(rate)
				wf.writeframes(data)
		else:
			print("   (som %s em formato %d não suportado)" % (name, fmt))
			return None
		dst.parent.mkdir(parents=True, exist_ok=True)
		# bitexact: o muxer Ogg usa número de série fixo em vez de sorteado, então a mesma entrada
		# dá sempre os mesmos bytes (a proveniência compara SHA-256)
		cmd = ["ffmpeg", "-y", "-v", "error", "-i", str(src), "-t", "%.4f" % (samples / rate), "-ac", "1",
			"-c:a", "libvorbis", "-q:a", "5", "-fflags", "+bitexact", "-flags:a", "+bitexact", str(dst)]
		subprocess.run(cmd, check=True)
	return round(samples / rate, 3)


# --- principal --------------------------------------------------------------------------------

def main():
	tar_path = Path(sys.argv[1]) if len(sys.argv) > 1 else TAR_DEFAULT
	cfg = json.loads((ROOT / "data" / "onboarding_config.json").read_text())
	player_scale = float(cfg["player"].get("escala_sprite", 2.15))
	out_npc = ROOT / "assets" / "sprites" / "ssf2"
	out_npc.mkdir(parents=True, exist_ok=True)
	manifest = {"anims": {}}
	resumo = {"fonte": tar_path.name, "personagens": {}}
	with tarfile.open(tar_path) as tar:
		eng = engine_manifest(tar)
		misc_dat, costumes = costume_data(tar, eng)
		resumo["paletas"] = {"recurso": "misc", "arquivo": misc_dat, "metodo": "Misc.getCostumeData"}
		print("paletas de %d personagens em %s" % (len(costumes), misc_dat))
		for ch in CHARS:
			cid = ch["id"]
			print("==", ch["nome"], ch["dat"])
			w = S.SWF(S.ssf_to_swf(read_member(tar, "./data/data/%s.ssf" % ch["dat"])))
			if ch["sym"] not in w.symbols:
				raise SystemExit("%s.ssf não tem o símbolo %s" % (ch["dat"], ch["sym"]))
			main_id = w.symbols[ch["sym"]]
			looks = costumes[ch["costume"]]
			costume_idx = next(i for i, c in enumerate(looks) if c.get("base"))
			palette = looks[costume_idx]["paletteSwap"]
			st = stance_of(w, main_id, "stand")
			base_scale = (st.matrix[0] ** 2 + st.matrix[1] ** 2) ** 0.5
			target = PX * base_scale / 1.1
			info = {"dat": ch["dat"], "simbolo": ch["sym"], "swf_bytes": len(w.data), "figurino": costume_idx,
				"cores_trocadas": sum(1 for a, b in zip(palette["colors"], palette["replacements"]) if a != b),
				"escala_ssf2": round(base_scale, 3), "px_por_pixel": round(target, 3), "animacoes": {}}

			# skin do jogador
			skin_dir = ROOT / "assets" / "sprites" / "skins" / ("ssf2_" + cid)
			skin_dir.mkdir(parents=True, exist_ok=True)
			meta = {"_skin": {"escala": round(target / player_scale, 4), "gravata": False, "fonte": "Super Smash Flash 2"}}
			for anim, spec in ch["anims"].items():
				frames, fps, (a, b) = render_anim(w, main_id, spec, palette, base_scale)
				box = union_bbox(frames)
				img, fw, fh = strip(frames, box)
				img.save(skin_dir / ("%s_strip.png" % anim), optimize=True)
				meta[anim] = {"frames": len(frames), "fps": fps, "origem": [ORIGIN[0] - box[0], ORIGIN[1] - box[1]]}
				info["animacoes"][anim] = {"clipe": spec[0], "quadros": [a, b], "tamanho": [fw, fh]}
				print("   %-10s %-12s quadros %3d-%-3d -> %2d x %dx%d" % (anim, spec[0], a, b - 1, len(frames), fw, fh))
			for alias, src in ALIASES.items():
				if src in meta:
					meta[alias] = {"igual": src}
			(skin_dir / "anim.json").write_text(json.dumps(meta, indent=1, ensure_ascii=False) + "\n")

			# NPC: parado e falando no mesmo quadro (simétrico em volta dos pés, para espelhar)
			idle, fps_i, _ = render_anim(w, main_id, ch["anims"]["idle"], palette, base_scale)
			talk, fps_t = [], fps_i
			if ch["talk"]:
				talk, fps_t, _ = render_anim(w, main_id, ch["talk"], palette, base_scale)
			body = union_bbox(idle)
			allb = union_bbox(idle + talk)
			half = max(ORIGIN[0] - allb[0], allb[2] - ORIGIN[0])
			box = (ORIGIN[0] - half, allb[1], ORIGIN[0] + half, max(allb[3], ORIGIN[1]))
			npc_dir = out_npc / cid
			npc_dir.mkdir(parents=True, exist_ok=True)
			entry_base = {"w": box[2] - box[0], "h": box[3] - box[1], "escala": round(target, 4),
				"pe": [ORIGIN[0] - box[0], ORIGIN[1] - box[1]],
				"corpo": [body[0] - box[0], body[1] - box[1], body[2] - box[0], body[3] - box[1]]}
			for kind, frames, fps in (("idle", idle, fps_i), ("talk", talk, fps_t)):
				if not frames:
					continue
				img, fw, fh = strip(frames, box)
				img.save(npc_dir / ("npc_%s.png" % kind), optimize=True)
				name = "npc_ssf2_%s%s" % (cid, "" if kind == "idle" else "_talk")
				manifest["anims"][name] = dict(entry_base, file="res://assets/sprites/ssf2/%s/npc_%s.png" % (cid, kind),
					frames=len(frames), fps=fps)

			# sons
			voices = []
			for i, snd in enumerate(ch["voz"]):
				d = export_sound(w, snd, ROOT / "assets" / "audio" / "dc_sfx" / "voice" / ("ssf2_%s_%d.ogg" % (cid, i + 1)))
				if d is not None:
					voices.append([snd, d])
			sons = {}
			for ev, snd in ch["sons"].items():
				d = export_sound(w, snd, ROOT / "assets" / "audio" / "dc_sfx" / "ssf2" / ("%s_%s.ogg" % (cid, ev)))
				if d is not None:
					sons[ev] = [snd, d]
			info["vozes"] = voices
			info["sons"] = sons
			info["bitmaps"] = sum(1 for k in w.tags if w.kind(k) == "bitmap")
			info["sons_no_swf"] = sum(1 for k in w.tags if w.kind(k) == "sound")
			resumo["personagens"][cid] = info
	(out_npc / "manifest.json").write_text(json.dumps(manifest, indent=1, ensure_ascii=False) + "\n")
	(out_npc / "ssf2_extracao.json").write_text(json.dumps(resumo, indent=1, ensure_ascii=False) + "\n")
	# os NPCs são funcionários da Nódulo: roupa de escritório (figurino alternativo + gravata e crachá)
	import office_outfits
	office_outfits.build(tar_path)
	print("ok:", out_npc / "manifest.json")


if __name__ == "__main__":
	main()
