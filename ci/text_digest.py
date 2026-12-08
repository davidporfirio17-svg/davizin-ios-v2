#!/usr/bin/env python3
"""Calcula el SHA-256 de la sección __TEXT,__text de un Mach-O (arm64).

Debe coincidir con el hash que calcula en runtime NyxelBinaryIntegrity (que
lee la misma sección en memoria). Se usa en CI para inyectar el valor esperado
en Info.plist (clave NyxelTD). Imprime el hex, o cadena vacía si no se pudo.
"""
import sys
import struct
import hashlib


def thin(buf):
    if len(buf) < 32:
        return None
    magic = struct.unpack_from("<I", buf, 0)[0]
    if magic != 0xfeedfacf:  # MH_MAGIC_64 little-endian (arm64 thin)
        return None
    ncmds = struct.unpack_from("<I", buf, 16)[0]
    off = 32  # sizeof(mach_header_64)
    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack_from("<II", buf, off)
        if cmd == 0x19:  # LC_SEGMENT_64
            segname = buf[off + 8:off + 24].split(b"\x00")[0]
            if segname == b"__TEXT":
                nsects = struct.unpack_from("<I", buf, off + 64)[0]
                so = off + 72  # sizeof(segment_command_64)
                for _ in range(nsects):
                    sect = buf[so:so + 16].split(b"\x00")[0]
                    if sect == b"__text":
                        secsize = struct.unpack_from("<Q", buf, so + 40)[0]
                        secoff = struct.unpack_from("<I", buf, so + 48)[0]
                        return hashlib.sha256(buf[secoff:secoff + secsize]).hexdigest()
                    so += 80  # sizeof(section_64)
        off += cmdsize
    return None


def main():
    if len(sys.argv) < 2:
        print("")
        return
    data = open(sys.argv[1], "rb").read()
    m = struct.unpack_from(">I", data, 0)[0] if len(data) >= 4 else 0
    digest = None
    if m in (0xcafebabe, 0xbebafeca):  # fat binary
        nfat = struct.unpack_from(">I", data, 4)[0]
        for i in range(nfat):
            cputype, _, offset, size, _ = struct.unpack_from(">iiIII", data, 8 + i * 20)
            if cputype == 0x0100000c:  # CPU_TYPE_ARM64
                digest = thin(data[offset:offset + size])
                break
    else:
        digest = thin(data)
    print(digest or "")


if __name__ == "__main__":
    main()
