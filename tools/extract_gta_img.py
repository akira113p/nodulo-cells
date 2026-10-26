#!/usr/bin/env python3
"""Bounded GTA IMG v2 inventory and selective extractor.

The tool reads directory metadata and copies only explicitly requested regular
entries. It never executes archive content and refuses path-bearing names.
"""

from __future__ import annotations

import argparse
import json
import os
import struct
from dataclasses import asdict, dataclass
from pathlib import Path
from typing import Iterable


SECTOR_SIZE = 2048
HEADER = struct.Struct("<4sI")
ENTRY = struct.Struct("<II24s")
MAX_ENTRIES = 1_000_000


@dataclass(frozen=True)
class ImgEntry:
    name: str
    offset_sectors: int
    size_sectors: int

    @property
    def byte_offset(self) -> int:
        return self.offset_sectors * SECTOR_SIZE

    @property
    def byte_size(self) -> int:
        return self.size_sectors * SECTOR_SIZE


def _stable_stat(path: Path) -> tuple[int, int, int, int]:
    stat = path.stat()
    if not path.is_file():
        raise ValueError(f"IMG is not a regular file: {path}")
    return stat.st_dev, stat.st_ino, stat.st_size, stat.st_mtime_ns


def _ensure_stable(path: Path, before: tuple[int, int, int, int]) -> None:
    if _stable_stat(path) != before:
        raise RuntimeError(f"IMG changed while being read: {path}")


def _decode_name(raw_name: bytes) -> str:
    encoded = raw_name.split(b"\0", 1)[0]
    try:
        name = encoded.decode("ascii")
    except UnicodeDecodeError as exc:
        raise ValueError("IMG entry name is not ASCII") from exc
    if not name:
        raise ValueError("IMG entry name is empty")
    return name


def _safe_leaf(name: str) -> str:
    if name in {".", ".."} or "/" in name or "\\" in name or Path(name).name != name:
        raise ValueError(f"unsafe IMG entry name: {name}")
    return name


def read_directory(path: str | os.PathLike[str]) -> list[ImgEntry]:
    archive = Path(path)
    before = _stable_stat(archive)
    with archive.open("rb") as handle:
        header = handle.read(HEADER.size)
        if len(header) != HEADER.size:
            raise ValueError("IMG header is truncated")
        magic, count = HEADER.unpack(header)
        if magic != b"VER2":
            raise ValueError(f"unsupported IMG magic: {magic!r}")
        if count > MAX_ENTRIES:
            raise ValueError(f"IMG entry count exceeds limit: {count}")
        directory_size = count * ENTRY.size
        if HEADER.size + directory_size > before[2]:
            raise ValueError("IMG directory exceeds file bounds")
        directory = handle.read(directory_size)
        if len(directory) != directory_size:
            raise ValueError("IMG directory is truncated")

    entries: list[ImgEntry] = []
    for index in range(count):
        start = index * ENTRY.size
        offset_sectors, size_sectors, raw_name = ENTRY.unpack_from(directory, start)
        entry = ImgEntry(_decode_name(raw_name), offset_sectors, size_sectors)
        if entry.byte_offset + entry.byte_size > before[2]:
            raise ValueError(f"IMG entry exceeds file bounds: {entry.name}")
        entries.append(entry)
    _ensure_stable(archive, before)
    return entries


def extract_selected(
    path: str | os.PathLike[str],
    output_dir: str | os.PathLike[str],
    selected_names: Iterable[str],
    *,
    overwrite: bool = False,
) -> list[Path]:
    archive = Path(path)
    before = _stable_stat(archive)
    entries = read_directory(archive)
    wanted = {name.casefold() for name in selected_names}
    chosen = [entry for entry in entries if entry.name.casefold() in wanted]
    found = {entry.name.casefold() for entry in chosen}
    missing = sorted(wanted - found)
    if missing:
        raise KeyError(f"IMG entries not found: {', '.join(missing)}")

    output = Path(output_dir)
    targets: list[tuple[ImgEntry, Path]] = []
    for entry in chosen:
        target = output / _safe_leaf(entry.name)
        if target.exists() and not overwrite:
            raise FileExistsError(target)
        targets.append((entry, target))

    output.mkdir(parents=True, exist_ok=True)
    extracted: list[Path] = []
    with archive.open("rb") as source:
        for entry, target in targets:
            source.seek(entry.byte_offset)
            payload = source.read(entry.byte_size)
            if len(payload) != entry.byte_size:
                raise ValueError(f"IMG entry read is truncated: {entry.name}")
            mode = "wb" if overwrite else "xb"
            with target.open(mode) as destination:
                destination.write(payload)
            extracted.append(target)
    _ensure_stable(archive, before)
    return extracted


def _main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("names", nargs="*")
    parser.add_argument("--output", type=Path)
    parser.add_argument("--overwrite", action="store_true")
    args = parser.parse_args()

    if not args.names:
        print(json.dumps([asdict(entry) for entry in read_directory(args.archive)], indent=2))
        return 0
    if args.output is None:
        parser.error("--output is required when extracting entries")
    paths = extract_selected(args.archive, args.output, args.names, overwrite=args.overwrite)
    print(json.dumps([str(path) for path in paths], indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(_main())
