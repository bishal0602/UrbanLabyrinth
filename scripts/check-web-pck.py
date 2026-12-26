#!/usr/bin/env python3
"""Check Godot 4's unencrypted PCK index without extracting packaged assets."""
import struct
import sys
from pathlib import Path

def check(path: Path) -> None:
    with path.open("rb") as pck:
        if pck.read(4) != b"GDPC" or struct.unpack("<I", pck.read(4))[0] != 2:
            raise ValueError("Expected a Godot 4 PCK v2 archive")
        pck.seek(0x60)
        count = struct.unpack("<I", pck.read(4))[0]
        entries = []
        for _ in range(count):
            length = struct.unpack("<I", pck.read(4))[0]
            if not 0 < length <= 4096:
                raise ValueError("Invalid PCK index entry")
            entries.append(pck.read(length).rstrip(b"\0").decode("utf-8"))
            if len(pck.read(36)) != 36:
                raise ValueError("Truncated PCK index")
    audio = [name for name in entries
             if "/resources/music/" in name.lower()
             or any(ext in name.lower() for ext in (".mp3", ".ogg", ".wav"))]
    if audio:
        raise ValueError(f"Unexpected audio assets in silent preview: {audio}")
    if not any(name.endswith("-main.scn") or name == "res://scenes/main.tscn" for name in entries):
        raise ValueError("Campus entry scene missing from PCK")
    print(f"Verified Web PCK: {count} files, campus scene present, zero audio assets.")

if __name__ == "__main__":
    check(Path(sys.argv[1]))
