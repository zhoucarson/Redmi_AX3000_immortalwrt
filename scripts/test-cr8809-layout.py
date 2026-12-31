#!/usr/bin/env python3
"""Check the CR8809 single-UBI layout in both final images."""
import struct
import sys
import tarfile
from pathlib import Path


def properties(blob):
    # Read inline FIT and flattened DT properties without a host libfdt dependency.
    magic, end, pos, strings = struct.unpack_from(">4I", blob)
    if magic != 0xd00dfeed or end > len(blob):
        raise ValueError("Invalid FDT header")
    path, props = [], {}
    while pos < end:
        token, = struct.unpack_from(">I", blob, pos)
        pos += 4
        if token == 1:
            stop = blob.index(b"\0", pos)
            path.append(blob[pos:stop].decode())
            pos = (stop + 4) & ~3
        elif token == 2:
            path.pop()
        elif token == 3:
            length, offset = struct.unpack_from(">II", blob, pos)
            pos += 8
            name = blob[strings + offset:blob.index(b"\0", strings + offset)].decode()
            props["/".join(path) + "/" + name] = blob[pos:pos + length]
            pos = (pos + length + 3) & ~3
        elif token == 9:
            return props
        elif token != 4:
            raise ValueError("Invalid FDT token")
    raise ValueError("Missing FDT end")


def check(factory, upgrade):
    with tarfile.open(upgrade) as tar:
        kernel = tar.extractfile("sysupgrade-xiaomi_cr8809-116m/kernel").read()
    blocks = {}
    with open(factory, "rb") as image:
        for block in iter(lambda: image.read(131072), b""):
            if block[:4] != b"UBI#" or block[2048:2052] != b"UBI!":
                raise ValueError("Unexpected NAND geometry")
            volume, seq = struct.unpack_from(">II", block, 2056)
            if volume == 0:
                blocks[seq] = block[4096:]
    if not b"".join(blocks[i] for i in range(len(blocks))).startswith(kernel):
        raise ValueError("Kernel mismatch between factory and sysupgrade")
    fit = properties(kernel)
    conf = fit["/configurations/default"].rstrip(b"\0").decode()
    fdt = fit[f"/configurations/{conf}/fdt"].rstrip(b"\0").decode()
    dt = properties(fit[f"/images/{fdt}/data"])
    parts = "/soc@0/spi@79b0000/nand@0/partitions/"
    if dt[parts + "compatible"] != b"fixed-partitions\0":
        raise ValueError("CR8809 116.5 MiB requires fixed partitions; stock SMEM has 36 MiB slots")
    entries = [(value.rstrip(b"\0").decode(), *struct.unpack(">II", dt[key[:-5] + "reg"]))
               for key, value in dt.items() if key.startswith(parts) and key.endswith("/label")]
    if len(entries) != 19 or entries[-1] != ("rootfs", 0xa80000, 0x7480000):
        raise ValueError(f"Unexpected mtd18 or partition count: {entries}")
    if entries[13] != ("0:art", 0x780000, 0x100000) or entries[15] != ("bdata", 0x900000, 0x80000):
        raise ValueError("ART or bdata moved")
    for (_, start, length), (label, following, _) in zip(entries, entries[1:]):
        if start + length != following or label == "rootfs_1":
            raise ValueError("Non-contiguous or dual-slot layout")
    print("CR8809: matched FIT, 19 fixed partitions, mtd18 rootfs 932 PEBs")


if __name__ == "__main__":
    check(*map(Path, sys.argv[1:]))
