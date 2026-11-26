"""Drop the collision hulls of art sets that never collide (Lane C perf pass, 2026-11-26).

    python3 -I art/upload/strip_hulls.py art/models/<Set>.rbxm [...]   (rewrites each file in place)
    python3 -I art/upload/strip_hulls.py --check art/models/<Set>.rbxm [...]   (exit 1 if any still has hulls)

Every MeshPart Open Cloud imports keeps its convex hulls (PhysicalConfigData, a SharedString). In ReplicatedStorage.Art
that was 10.3 MB of the place's 16.4 MB, and ReplicatedStorage reaches every device before it plays: a phone downloaded
and kept every hat's, cape's and weapon's hull though none of them ever collides (LookKit, WeaponKit, NpcRig,
EnemyRenderer, PowerMeshes and MorphFx clone them with CanCollide, CanQuery and CanTouch off). This sets each MeshPart's
CollisionFidelity to Box (no hull data needed), points its PhysicalConfigData at the empty shared string and drops the
hulls nothing uses any more. The mesh, texture, size and every other property are kept byte for byte. Run it on the
sets in Config.Fidelity... (art/upload/hull_sets.txt lists them; pull_models.py runs it after a pull).
"""

import hashlib
import struct
import sys

import lz4.block

try:
    import zstandard
except ImportError:  # only needed for zstd chunks (Studio saves)
    zstandard = None

BOX = 2  # Enum.CollisionFidelity.Box


def read_chunks(data):
    assert data[:8] == b"<roblox!", "not a binary Roblox file"
    header = data[:32]
    i, out = 32, []
    while i < len(data):
        name = data[i : i + 4]
        cl, ul = struct.unpack("<II", data[i + 4 : i + 12])
        i += 16
        raw = data[i : i + (cl or ul)]
        i += cl or ul
        if cl == 0:
            body = raw
        elif raw[:4] == b"\x28\xb5\x2f\xfd":
            body = zstandard.ZstdDecompressor().decompress(raw, max_output_size=ul)
        else:
            body = lz4.block.decompress(raw, uncompressed_size=ul)
        out.append([name, body])
        if name == b"END\x00":
            break
    return header, out


def write_chunks(header, chunks):
    parts = [header]
    for name, body in chunks:
        if name == b"END\x00":
            parts.append(name + struct.pack("<III", 0, len(body), 0) + body)
        else:
            comp = lz4.block.compress(body, store_size=False)
            parts.append(name + struct.pack("<III", len(comp), len(body), 0) + comp)
    return b"".join(parts)


def u32s(b, n):
    """n interleaved big-endian u32s"""
    return [int.from_bytes(bytes(b[k * n + j] for k in range(4)), "big") for j in range(n)]


def pack_u32s(vals):
    n = len(vals)
    out = bytearray(4 * n)
    for j, v in enumerate(vals):
        bb = v.to_bytes(4, "big")
        for k in range(4):
            out[k * n + j] = bb[k]
    return bytes(out)


def strip(data):
    header, chunks = read_chunks(data)
    counts, names = {}, {}
    for name, body in chunks:
        if name == b"INST":
            cid, n = struct.unpack("<II", body[:8])
            names[cid] = body[8 : 8 + n].decode()
            counts[cid] = struct.unpack("<I", body[9 + n : 13 + n])[0]
    mesh = {cid for cid, n in names.items() if n == "MeshPart"}
    sst = next((c for c in chunks if c[0] == b"SSTR"), None)
    if not mesh or sst is None:
        return data, 0
    ver, cnt = struct.unpack("<II", sst[1][:8])
    entries, j = [], 8
    for _ in range(cnt):
        h = sst[1][j : j + 16]
        (ln,) = struct.unpack("<I", sst[1][j + 16 : j + 20])
        entries.append((h, sst[1][j + 20 : j + 20 + ln]))
        j += 20 + ln
    empty = next((k for k, e in enumerate(entries) if e[1] == b""), None)
    if empty is None:
        entries.append((hashlib.md5(b"").digest(), b""))
        empty = len(entries) - 1
    # every SharedString property: its indices (PhysicalConfigData on MeshParts goes to the empty string)
    refs = []
    has_fid = set()
    dropped = 0
    for c in chunks:
        if c[0] != b"PROP":
            continue
        cid, n = struct.unpack("<II", c[1][:8])
        pname = c[1][8 : 8 + n].decode()
        t = c[1][8 + n]
        if cid in mesh and pname == "CollisionFidelity":
            has_fid.add(cid)
            c[1] = c[1][: 9 + n] + pack_u32s([BOX] * counts[cid])
        if t == 0x1C:
            idx = u32s(c[1][9 + n :], counts[cid])
            if cid in mesh and pname == "PhysicalConfigData":
                dropped += sum(len(entries[k][1]) for k in set(idx))
                idx = [empty] * len(idx)
            refs.append((c, n, idx))
    # keep only the strings still used, in their old order
    used = sorted({k for _, _, idx in refs for k in idx})
    remap = {old: new for new, old in enumerate(used)}
    for c, n, idx in refs:
        c[1] = c[1][: 9 + n] + pack_u32s([remap[k] for k in idx])
    body = struct.pack("<II", ver, len(used))
    for k in used:
        h, s = entries[k]
        body += h + struct.pack("<I", len(s)) + s
    sst[1] = body
    # a CollisionFidelity row for each MeshPart class that had none (the default is not Box)
    out = []
    for c in chunks:
        out.append(c)
        if c[0] == b"PROP":
            cid, n = struct.unpack("<II", c[1][:8])
            if cid in mesh and cid not in has_fid and c[1][8 : 8 + n] == b"PhysicalConfigData":
                name = b"CollisionFidelity"
                row = struct.pack("<II", cid, len(name)) + name + bytes([0x12]) + pack_u32s([BOX] * counts[cid])
                out.append([b"PROP", row])
                has_fid.add(cid)
    return write_chunks(header, out), dropped


def hull_bytes(data):
    _, chunks = read_chunks(data)
    for name, body in chunks:
        if name == b"SSTR":
            ver, cnt = struct.unpack("<II", body[:8])
            j, total = 8, 0
            for _ in range(cnt):
                (ln,) = struct.unpack("<I", body[j + 16 : j + 20])
                total += ln
                j += 20 + ln
            return total
    return 0


def main():
    args = sys.argv[1:]
    check = args and args[0] == "--check"
    files = args[1:] if check else args
    bad = 0
    for f in files:
        data = open(f, "rb").read()
        if check:
            b = hull_bytes(data)
            print(f"{f}: {b} bytes of shared strings")
            bad += b > 0
            continue
        new, dropped = strip(data)
        if new is not data:
            open(f, "wb").write(new)
        print(f"{f}: {len(data)} -> {len(new)} bytes ({dropped} hull bytes dropped)")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
