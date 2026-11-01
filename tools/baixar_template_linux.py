#!/usr/bin/env python3
"""Baixa só o template de exportação Linux do Godot 4.7.2 (o pacote oficial inteiro tem 1,28 GB), lendo o .tpz (um zip) por
requisições HTTP com Range: primeiro o diretório central, depois só os arquivos pedidos. Instala em
~/.local/share/godot/export_templates/4.7.2.stable/. Fonte: https://github.com/godotengine/godot/releases/tag/4.7.2-stable
Uso: python3 tools/baixar_template_linux.py [release|debug ...]
"""
import io
import sys
import urllib.request
import zipfile
from pathlib import Path

URL = "https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz"
DESTINO = Path.home() / ".local/share/godot/export_templates/4.7.2.stable"
BLOCO = 8 * 1024 * 1024


class ArquivoHttp(io.RawIOBase):
    def __init__(self, url):
        req = urllib.request.Request(url, method="HEAD")
        with urllib.request.urlopen(req) as r:
            self.url = r.geturl()
            self.tamanho = int(r.headers["Content-Length"])
        self.pos = 0
        self._ini = 0
        self._buf = b""

    def readable(self):
        return True

    def seekable(self):
        return True

    def tell(self):
        return self.pos

    def seek(self, off, whence=0):
        self.pos = off if whence == 0 else (self.pos + off if whence == 1 else self.tamanho + off)
        return self.pos

    def read(self, n=-1):
        if n < 0:
            n = self.tamanho - self.pos
        n = min(n, self.tamanho - self.pos)
        if n <= 0:
            return b""
        if not (self._ini <= self.pos and self.pos + n <= self._ini + len(self._buf)):
            fim = min(self.tamanho - 1, self.pos + max(n, BLOCO) - 1)
            req = urllib.request.Request(self.url, headers={"Range": "bytes=%d-%d" % (self.pos, fim)})
            with urllib.request.urlopen(req) as r:
                self._buf = r.read()
            self._ini = self.pos
        dados = self._buf[self.pos - self._ini:self.pos - self._ini + n]
        self.pos += len(dados)
        return dados

    def readinto(self, b):
        d = self.read(len(b))
        b[:len(d)] = d
        return len(d)


def main():
    quais = sys.argv[1:] or ["release"]
    zf = zipfile.ZipFile(io.BufferedReader(ArquivoHttp(URL), 1 << 20))
    DESTINO.mkdir(parents=True, exist_ok=True)
    pedidos = ["templates/linux_%s.x86_64" % q for q in quais] + ["templates/version.txt"]
    for nome in pedidos:
        info = zf.getinfo(nome)
        print("baixando %s (%.0f MB)" % (nome, info.file_size / 1e6))
        (DESTINO / Path(nome).name).write_bytes(zf.read(nome))
    for q in quais:
        (DESTINO / ("linux_%s.x86_64" % q)).chmod(0o755)
    print("instalado em", DESTINO)


if __name__ == "__main__":
    main()
