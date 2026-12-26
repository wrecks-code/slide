#!/usr/bin/env python3
"""Draws the arenas from above out of the installed game, and learns what blocks line of sight in them.

For each arena: app/maps/<map id>.webp, the picture, and app/maps/<map id>.sight, the ground and walls in half yards.
index.json holds where the picture lies: its north and west edge, its width and height in yards.
Takes a few seconds per arena. Needs numpy, Pillow and gcc. A new arena needs a line in CUT, and a few matches played there.
"""
import csv
import ctypes
import importlib.machinery
import importlib.util
import io
import json
import math
import mmap
import multiprocessing
import struct
import subprocess
import sys
import tempfile
import zlib
from collections import defaultdict
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
from urllib.request import Request, urlopen

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT, TEMP = ROOT / "app/maps", Path(tempfile.gettempdir(), "slide-replay-maps")
sys.dont_write_bytecode = True
loader = importlib.machinery.SourceFileLoader("app", str(ROOT / "slide-replay"))
app = importlib.util.module_from_spec(importlib.util.spec_from_loader("app", loader))
loader.exec_module(app)
GAME = app.LOGS.parent.parent
DATA = GAME / "Data/data"
TILE = 1600 / 3
CHUNK, MID = TILE / 16, 32 * TILE
MARGIN, SHARP, FINER = 40, 10, 2
# Height of the ground, where roofs and tree tops are cut off, and how far above the ground players still get.
CUT = {572: (35, 48, 5), 617: (7, 14, 5), 980: (24.5, 39, 5), 1134: (381, 393, 5), 1504: (33.5, 44, 5), 1505: (12.5, 20, 5), 1552: (324, 338, 5), 1825: (0.5, 13, 10.5),
       1911: (35, 49, 10.5), 2167: (71, 82, 5), 2373: (7249, 7262, 5), 2509: (3260, 3272, 5), 2547: (90, 102, 5), 2563: (381, 393, 5), 2759: (-42, -35, 3.5)}
# These stand in the void; the ground around them is a placeholder.
BARE = {617, 2167}
# The sight file: cells to a yard, layers to a yard, and how many yards it starts below the ground.
PER, LAYERS, LOW = 2, 64, 6


class Casc:
    """Reads files by number out of the installed game. Opens everything read only."""
    def __init__(self, product="wow"):
        lines = (GAME / ".build.info").read_text().splitlines()
        names = [c.split("!")[0] for c in lines[0].split("|")]
        row = next(r for r in (dict(zip(names, l.split("|"))) for l in lines[1:]) if r["Product"] == product)
        key = row["Build Key"]
        self.config = dict(l.split(" = ", 1) for l in (GAME / f"Data/config/{key[:2]}/{key[2:4]}/{key}").read_text().splitlines() if " = " in l)
        self.where, self.maps = {}, {}
        best = {}
        for f in DATA.glob("*.idx"):
            best[f.name[:2]] = max(best.get(f.name[:2], ""), f.name)
        for name in best.values():
            raw = (DATA / name).read_bytes()
            size = struct.unpack_from("<I", raw, 0x20)[0]
            for at in range(0x28, 0x28 + size // 18 * 18, 18):
                hi, lo, length = struct.unpack_from(">BI", raw, at + 9) + struct.unpack_from("<I", raw, at + 14)
                place = hi << 32 | lo
                self.where.setdefault(raw[at:at + 9], (place >> 30, place & 0x3fffffff, length))
        self.encoding(self.blob(bytes.fromhex(self.config["encoding"].split()[1])))
        self.root(self.content(bytes.fromhex(self.config["root"])))

    def blob(self, ekey):
        n, at, size = self.where[ekey[:9]]
        if n not in self.maps:
            f = open(DATA / f"data.{n:03d}", "rb")
            self.maps[n] = mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ)
        return blte(self.maps[n][at + 30:at + size])

    def encoding(self, raw):
        assert raw[:2] == b"EN"
        page, _, pages = struct.unpack_from(">HHI", raw, 5)
        spec = struct.unpack_from(">I", raw, 18)[0]
        at = 22 + spec + pages * 32
        self.ekeys = {}
        for p in range(pages):
            i, end = at + p * page * 1024, at + (p + 1) * page * 1024
            while i < end and raw[i]:
                n = raw[i]
                self.ekeys[raw[i + 6:i + 22]] = [raw[i + 22 + k * 16:i + 38 + k * 16] for k in range(n)]
                i += 22 + 16 * n

    def content(self, ckey):
        for e in self.ekeys[ckey]:
            if e[:9] in self.where: return self.blob(e)
        raise KeyError("not installed")

    def root(self, raw):
        magic, head, version, total, named = struct.unpack_from("<4sIIII", raw)
        at = head if head < 100 else 12
        self.files = {}
        while at < len(raw):
            if version >= 2:
                n, locale, a, b, c = struct.unpack_from("<IIIIB", raw, at); flags = a | b | c << 17; at += 17
            else:
                n, flags, locale = struct.unpack_from("<III", raw, at); at += 12
            ids = np.cumsum(np.frombuffer(raw, "<i4", n, at) + 1) - 1; at += 4 * n
            keys = at; at += 16 * n
            if not flags & 0x10000000: at += 8 * n
            if locale & 0x2 or locale == 0xffffffff:
                for i, fid in enumerate(ids.tolist()):
                    if fid not in self.files or not flags & 0x80: self.files.setdefault(fid, []).append(raw[keys + 16 * i:keys + 16 * i + 16])

    def __call__(self, fid):
        for key in self.files.get(fid, []):
            try: return self.content(key)
            except (KeyError, NotImplementedError): pass
        return None

def blte(raw):
    assert raw[:4] == b"BLTE", raw[:8]
    head = struct.unpack_from(">I", raw, 4)[0]
    if not head: return chunk(raw[8:])
    n = int.from_bytes(raw[9:12], "big"); at, out = head, []
    for i in range(n):
        size, full = struct.unpack_from(">II", raw, 12 + i * 24)
        out.append(chunk(raw[at:at + size], full)); at += size
    return b"".join(out)

def chunk(c, full=0):
    if c[:1] == b"N": return c[1:]
    if c[:1] == b"Z": return zlib.decompress(c[1:])
    if c[:1] == b"E": raise NotImplementedError("encrypted")
    if c[:1] == b"F": return blte(c[1:])
    raise ValueError(c[:1])


def chunks(b):
    at = 0
    while at + 8 <= len(b):
        n, s = b[at:at + 4][::-1].decode("latin1"), struct.unpack_from("<I", b, at + 4)[0]
        yield n, b[at + 8:at + 8 + s]; at += 8 + s

def turn(axis, deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return np.array({"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]], "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axis])

def texture(raw, most=512):
    """A texture, at most so wide. Pillow is slow with BLP but quick with the same blocks in a DDS file."""
    kind, alpha = raw[8], raw[10]; w, h = struct.unpack_from("<II", raw, 12); at, size = struct.unpack_from("<16I", raw, 20), struct.unpack_from("<16I", raw, 84); m = 0
    if kind != 2 or raw[:4] != b"BLP2": return Image.open(io.BytesIO(raw)).convert("RGBA")
    while max(w, h) >> m > most and m < 15 and size[m + 1]: m += 1
    w, h = max(1, w >> m), max(1, h >> m)
    head = struct.pack("<4s7I44x", b"DDS ", 124, 0x1007, h, w, 0, 0, 0) + struct.pack("<II4s5I5I", 32, 4, {0: b"DXT1", 1: b"DXT3", 7: b"DXT5"}[alpha], 0, 0, 0, 0, 0, 0x1000, 0, 0, 0, 0)
    return Image.open(io.BytesIO(head + raw[at[m]:at[m] + size[m]])).convert("RGBA")

class Scene:
    def __init__(self, casc, zone, box):
        self.casc, self.box, self.tris, self.solid, self.tex, self.seen, self.models, self.missing = casc, box, [], [], {}, set(), {}, defaultdict(int)
        self.textures, self.baked = [], {}
        north, west, wide, high = box
        wdt = dict(chunks(casc(MAPS[zone]))); self.flags = struct.unpack_from("<I", wdt["MPHD"])[0]
        c0, c1, r0, r1 = int(32 - west / TILE), int(32 - (west - wide) / TILE), int(32 - north / TILE), int(32 - (north - high) / TILE)
        for r in range(r0 - 1, r1 + 2):
            for c in range(c0 - 1, c1 + 2):
                if not (0 <= r < 64 and 0 <= c < 64): continue
                ids = struct.unpack_from("<8I", wdt["MAID"], (r * 64 + c) * 32)
                if r0 <= r <= r1 and c0 <= c <= c1 and ids[0]: self.ground(ids[0], ids[3])
                if ids[1]: self.placed(ids[1])

    def texture(self, fid):
        if fid not in self.tex:
            self.tex[fid] = -1
            raw = fid and self.casc(fid)
            if raw:
                try:
                    im = texture(raw)
                    self.tex[fid] = len(self.textures); self.textures.append(np.array(im))
                except Exception as e: self.missing["texture " + str(e)[:40]] += 1
            else: self.missing["texture file"] += 1
        return self.tex[fid]

    def near(self, p):
        north, west, wide, high = self.box
        return p[:, 0].max() > north - high and p[:, 0].min() < north and p[:, 1].max() > west - wide and p[:, 1].min() < west

    def add(self, pos, uv, color, tri, mat, blend, kind, solid=None):
        """Corners in world yards, triangles with a texture and a blend each."""
        if len(tri) and self.near(pos):
            data = np.concatenate([pos, uv, color], 1)[tri].astype("f4")
            self.tris.append((data, np.stack([np.broadcast_to(mat, len(tri)), np.broadcast_to(blend + (kind << 8), len(tri))], 1).astype("i4")))
        if solid is not None and len(solid) and self.near(pos): self.solid.append(pos[solid].astype("f4"))

    def ground(self, root, tex0):
        cells = [c for n, c in chunks(self.casc(root)) if n == "MCNK"]
        tex = list(chunks(self.casc(tex0))); top = dict(tex); layers = [c for n, c in tex if n == "MCNK"]
        ids = np.frombuffer(top.get("MDID", b""), "<u4"); params = top.get("MTXP", b"")
        for cell, lay in zip(cells, layers):
            flags, ix, iy = struct.unpack_from("<III", cell); x, y, z = struct.unpack_from("<3f", cell, 0x68)
            if not self.near(np.array([[x, y], [x - CHUNK, y - CHUNK]])): continue
            sub = dict(chunks(cell[128:])); h = np.frombuffer(sub["MCVT"], "<f4") + z
            shade = np.frombuffer(sub["MCCV"], "u1").reshape(-1, 4)[:, 2::-1] / 127 if "MCCV" in sub else np.ones((145, 3))
            pos = np.zeros((145, 3)); n = 0
            for row in range(17):
                k = 9 - row % 2
                pos[n:n + k, 0] = x - row * CHUNK / 16; pos[n:n + k, 1] = y - (np.arange(k) + (row % 2) / 2) * CHUNK / 8; n += k
            pos[:, 2] = h
            holes = struct.unpack_from("<Q", cell, 0x14)[0] if flags & 0x10000 else None; low = struct.unpack_from("<H", cell, 0x3C)[0]
            tri = []
            for r in range(8):
                for c in range(8):
                    if (holes >> (r * 8 + c) & 1) if holes is not None else (low >> (r // 2 * 4 + c // 2) & 1): continue
                    a = r * 17 + c; m = a + 9
                    tri += [[a, a + 1, m], [a + 1, a + 18, m], [a + 18, a + 17, m], [a + 17, a, m]]
            if not tri: continue
            sub = dict(chunks(lay)); mcly = sub.get("MCLY", b""); mcal = sub.get("MCAL", b"")
            uv01 = np.stack([(y - pos[:, 1]) / CHUNK, (x - pos[:, 0]) / CHUNK], 1)
            self.add(pos, uv01, np.maximum(shade, 0.2), np.array(tri), self.bake(mcly, mcal, ids, params), 0, 1, np.array(tri))

    def bake(self, mcly, mcal, ids, params):
        """One picture for a piece of ground, its layers mixed."""
        size = 384; out = None; rest = np.ones((size, size, 1))
        spot = (np.arange(size) + .5) / size
        for i in range(len(mcly) // 16):
            t, flags, at, _ = struct.unpack_from("<4I", mcly, i * 16)
            if t >= len(ids): continue
            n = self.texture(int(ids[t]))
            if n < 0: continue
            scale = 1 << (struct.unpack_from("<I", params, t * 16)[0] >> 4 & 15) if len(params) >= t * 16 + 16 else 1
            rep = 8 / scale
            if (n, rep) not in self.baked:
                pic = self.textures[n]; step = max(1, round(pic.shape[0] * rep / size))
                while step > 1 and min(pic.shape[:2]) > 1: pic = (pic[::2, ::2].astype("u2") + pic[1::2, ::2] + pic[::2, 1::2] + pic[1::2, 1::2]) // 4; step //= 2
                u = (spot * rep * pic.shape[1]).astype(int) % pic.shape[1]; v = (spot * rep * pic.shape[0]).astype(int) % pic.shape[0]
                self.baked[n, rep] = pic[v][:, u, :3].astype("f4")
            layer = self.baked[n, rep]
            if out is None: out = layer; continue
            if not flags & 0x100: continue
            if flags & 0x200:
                a, k = bytearray(), at
                while len(a) < 4096:
                    q = mcal[k]; k += 1
                    if q & 128: a += bytes([mcal[k]]) * (q & 127); k += 1
                    else: a += mcal[k:k + (q & 127)]; k += q & 127
                a = np.frombuffer(bytes(a[:4096]), "u1").reshape(64, 64).astype("f4")
            elif self.flags & 0x84: a = np.frombuffer(mcal, "u1", 4096, at).reshape(64, 64).astype("f4")
            else:
                q = np.frombuffer(mcal, "u1", 2048, at); a = np.stack([q & 15, q >> 4], 1).reshape(64, 64) * 17.
            a = np.asarray(Image.fromarray(a).resize((size, size), Image.BILINEAR))[..., None] / 255
            out = out * (1 - a) + layer * a
        if out is None: return -1
        self.textures.append(np.concatenate([out, np.full((size, size, 1), 255.)], 2).astype("u1")); return len(self.textures) - 1

    def placed(self, obj):
        top = dict(chunks(self.casc(obj)))
        names = {k: np.frombuffer(top.get(k, b""), "<u4") for k in ("MMID", "MWID")}
        for at in range(0, len(top.get("MDDF", b"")), 36):
            fid, uid, *rest = struct.unpack_from("<II6fHH", top["MDDF"], at)
            if ("m", uid) in self.seen: continue
            self.seen.add(("m", uid)); self.model(fid, *self.where(rest[:3], rest[3:6]), rest[6] / 1024)
        for at in range(0, len(top.get("MODF", b"")), 64):
            fid, uid, *rest = struct.unpack_from("<II12fHHHH", top["MODF"], at)
            if ("w", uid) in self.seen: continue
            self.seen.add(("w", uid)); flags, dset, _, scale = rest[12:]
            self.building(fid, *self.where(rest[:3], rest[3:6]), scale / 1024 if flags & 4 and scale else 1, dset)

    @staticmethod
    def where(p, r):
        return np.array([MID - p[2], MID - p[0], p[1]]), turn("z", r[1] + 180) @ turn("y", r[0]) @ turn("x", r[2])

    def model(self, fid, at, rot, scale, kind=3, color=1.):
        if fid not in self.models: self.models[fid] = self.read_model(fid)
        for pos, uv, tri, tex, blend in self.models[fid]:
            self.add(pos * scale @ rot.T + at, uv, np.full((len(pos), 3), color), tri, tex, blend, kind)

    def read_model(self, fid):
        raw = self.casc(fid)
        if not raw: self.missing["model"] += 1; return []
        if raw[:4] != b"MD21": self.missing["model kind"] += 1; return []
        top, at = {}, 0
        while at + 8 <= len(raw):
            s = struct.unpack_from("<I", raw, at + 4)[0]; top[raw[at:at + 4]] = raw[at + 8:at + 8 + s]; at += 8 + s
        m = top[b"MD21"]; arr = lambda o: struct.unpack_from("<II", m, o)
        n, o = arr(0x3C)
        if not n or b"SFID" not in top: return []
        v = np.frombuffer(m, np.dtype([("p", "<3f4"), ("w", "4u1"), ("b", "4u1"), ("n", "<3f4"), ("t", "<2f4"), ("t2", "<2f4")]), n, o)
        skin = self.casc(struct.unpack_from("<I", top[b"SFID"])[0]); txid = np.frombuffer(top.get(b"TXID", b""), "<u4")
        if not skin: return []
        sk = lambda o: struct.unpack_from("<II", skin, o)
        nv, ov = sk(4); ni, oi = sk(12); ns, os_ = sk(0x1C); nb, ob = sk(0x24)
        verts = np.frombuffer(skin, "<u2", nv, ov); idx = verts[np.frombuffer(skin, "<u2", ni, oi)]
        _, om = arr(0x70); nc, oc = arr(0x80); out = []
        done = set()
        for b in range(nb):
            sub, = struct.unpack_from("<H", skin, ob + b * 24 + 4); mat, layer = struct.unpack_from("<HH", skin, ob + b * 24 + 10); combo, = struct.unpack_from("<H", skin, ob + b * 24 + 16)
            blend, = struct.unpack_from("<H", m, om + mat * 4 + 2)
            if blend > 2 or sub in done: continue
            done.add(sub); level, _, _, start, count = struct.unpack_from("<5H", skin, os_ + sub * 48 + 2); start += level << 16
            t = struct.unpack_from("<H", m, oc + combo * 2)[0] if combo < nc else 0
            tex = self.texture(int(txid[t])) if t < len(txid) else -1
            # Mist and dust: sheets that would turn into scraps.
            if tex < 0 or blend == 2 and self.textures[tex][..., 3].mean() < 100: continue
            out.append((v["p"], v["t"], idx[start:start + count].reshape(-1, 3), tex, blend))
        return out

    def building(self, fid, at, rot, scale, dset):
        raw = self.casc(fid)
        if not raw: self.missing["building"] += 1; return
        top = dict(chunks(raw)); groups = struct.unpack_from("<I", top["MOHD"], 4)[0]
        mats = []
        for i in range(len(top["MOMT"]) // 64):
            f, shader, blend, t1 = struct.unpack_from("<4I", top["MOMT"], i * 64); t2, = struct.unpack_from("<I", top["MOMT"], i * 64 + 0x18)
            if "MOTX" in top: self.missing["old names"] += 1; mats.append((-1, 0)); continue
            t = self.texture(t1); mats.append((t if t >= 0 else self.texture(t2), blend))
        for g in struct.unpack_from(f"<{groups}I", top["GFID"]):
            raw = g and self.casc(g)
            if not raw: self.missing["group"] += bool(g); continue
            body = dict(chunks(raw))["MOGP"]; gflags, = struct.unpack_from("<I", body, 8); sub = {}
            for n, c in chunks(body[68:]): sub.setdefault(n, c)
            if "MOVT" not in sub: continue
            pos = np.frombuffer(sub["MOVT"], "<f4").reshape(-1, 3) * scale @ rot.T + at
            idx = (np.frombuffer(sub["MOVX"], "<u4") if "MOVX" in sub else np.frombuffer(sub["MOVI"], "<u2")).reshape(-1, 3)
            poly = (np.frombuffer(sub["MPY2"], "<u2") if "MPY2" in sub else np.frombuffer(sub["MOPY"], "u1").astype("u2")).reshape(-1, 2)
            uv = np.frombuffer(sub["MOTV"], "<f4").reshape(-1, 2) if "MOTV" in sub else np.zeros((len(pos), 2))
            none = 0xFFFF if "MPY2" in sub else 0xFF; f = poly[:, 0]
            solid = idx[((f & 8) > 0) | ((f & 0x20) > 0) & ((f & 4) == 0)]
            mat = np.full(len(idx), none)
            for b in range(0, len(sub.get("MOBA", b"")), 24):
                start, count = struct.unpack_from("<IH", sub["MOBA"], b + 12); fl, small = sub["MOBA"][b + 22:b + 24]
                mat[start // 3:(start + count) // 3] = struct.unpack_from("<H", sub["MOBA"], b + 10)[0] if fl & 2 else small
            ok = mat < len(mats); m = np.array(mats + [(-1, 0)])[np.where(ok, mat, len(mats))]
            shown = ok & (m[:, 1] <= 2) & (m[:, 0] >= 0)
            self.add(pos, uv, np.ones((len(pos), 3)), idx[shown], m[shown, 0], m[shown, 1], 2, solid)
        sets = top.get("MODS", b""); ids = np.frombuffer(top.get("MODI", b""), "<u4")
        for s in {0, dset}:
            if s * 32 + 32 > len(sets): continue
            start, count = struct.unpack_from("<II", sets, s * 32 + 20)
            for i in range(start, start + count):
                if i * 40 + 40 > len(top["MODD"]): break
                n, x, y, z, qx, qy, qz, qw, sc = struct.unpack_from("<I8f", top["MODD"], i * 40); n &= 0xFFFFFF
                if n >= len(ids) or not ids[n]: continue
                q = np.array([[1 - 2 * (qy * qy + qz * qz), 2 * (qx * qy - qz * qw), 2 * (qx * qz + qy * qw)], [2 * (qx * qy + qz * qw), 1 - 2 * (qx * qx + qz * qz), 2 * (qy * qz - qx * qw)], [2 * (qx * qz - qy * qw), 2 * (qy * qz + qx * qw), 1 - 2 * (qx * qx + qy * qy)]])
                self.model(int(ids[n]), np.array([x, y, z]) * scale @ rot.T + at, rot @ q, sc * scale)


class Tex(ctypes.Structure):
    _fields_ = [("w", ctypes.c_int), ("h", ctypes.c_int), ("levels", ctypes.c_int), ("data", ctypes.c_void_p * 14)]


def ptr(a):
    return a.ctypes.data_as(ctypes.c_void_p)


def draw(scene, scale, cap):
    north, west, wide, high = scene.box; W, H = round(wide * scale), round(high * scale)
    texs = (Tex * max(1, len(scene.textures)))(); keep = []
    for t, im in zip(texs, scene.textures):
        t.h, t.w = im.shape[:2]; n = 0
        while True:
            im = np.ascontiguousarray(im.astype("u1")); keep.append(im); t.data[n] = im.ctypes.data; n += 1
            if min(im.shape[:2]) < 2 or n == 14: break
            q = im.astype("u2")[:im.shape[0] // 2 * 2, :im.shape[1] // 2 * 2]; im = (q[::2, ::2] + q[1::2, ::2] + q[::2, 1::2] + q[1::2, 1::2]) // 4
        t.levels = n
    v = np.concatenate([d for d, _ in scene.tris]); m = np.ascontiguousarray(np.concatenate([m for _, m in scene.tris])); v = v.copy()
    x = v[..., 0].copy(); v[..., 0] = (west - v[..., 1]) * scale; v[..., 1] = (north - x) * scale; v = np.ascontiguousarray(v)
    rgb, zb, nrm, kind = np.zeros((H, W, 3), "f4"), np.full((H, W), -1e9, "f4"), np.zeros((H, W, 2), "f4"), np.zeros((H, W), "u1"); over, inside = np.full((H, W), 1e9, "f4"), np.zeros((H, W), "u1")
    LIB.draw(len(v), ptr(v), ptr(m), texs, W, H, ctypes.c_float(cap), ptr(rgb), ptr(zb), ptr(nrm), ptr(kind), ptr(over), ptr(inside))
    return rgb, zb, nrm, kind, inside > 0


def gauss(a, r):
    k = np.exp(-.5 * (np.arange(-3 * r, 3 * r + 1) / r) ** 2)
    k /= k.sum()
    p = len(k) // 2
    for axis in (0, 1):
        wide = np.pad(a, [(p, p) if i == axis else (0, 0) for i in range(2)], mode="edge")
        a = sum(w * (wide[i:i + a.shape[0]] if axis == 0 else wide[:, i:i + a.shape[1]]) for i, w in enumerate(k))
    return a


def picture(scene, zone, spots):
    base, cap, _ = CUT[zone]
    north, west, wide, high = scene.box
    scale = SHARP * FINER
    rgb, top, slope, kind, inside = draw(scene, scale, cap)
    H, W = top.shape
    void = (top < base - 40) | (kind & 7 == 1) & (zone in BARE)
    solid = (inside | (kind & 8 > 0)) & (kind & 7 == 2) & ~void
    top[solid], slope[solid], rgb[solid] = cap, 0, (58, 62, 74)
    sun = np.array([-.45, -.55, .7]) / math.hypot(.45, .55, .7)
    nx, ny = -slope[..., 0] * scale, -slope[..., 1] * scale
    lit = np.clip((nx * sun[0] + ny * sun[1] + sun[2]) / np.sqrt(nx * nx + ny * ny + 1), 0, 1)
    # Shadows and dark corners, on a coarser map of heights.
    step = scale // 4
    low = np.clip(top, base - 12, cap)[:H // step * step, :W // step * step].reshape(H // step, step, W // step, step).max((1, 3))
    shade = np.zeros_like(low)
    for d in range(1, 56):
        dy, dx = round(d * .77), round(d * .63)
        moved = np.full_like(low, -1e9)
        moved[dy:, dx:] = low[:low.shape[0] - dy, :low.shape[1] - dx]
        shade = np.maximum(shade, np.clip((moved - low - d / 4 * .95) * 1.5, 0, 1))
    corner = np.clip((gauss(low, 5) - low) * .22, 0, .55)
    full = lambda a, size=(W, H): np.asarray(Image.fromarray(a.astype("f4")).resize(size, Image.BILINEAR))
    light = (.5 + .75 * lit * (1 - .8 * full(gauss(shade, 1)))) * (1 - full(corner))
    rgb *= light[..., None]
    rgb[void] = (14, 16, 22)
    H, W = H // FINER, W // FINER
    rgb = rgb.reshape(H, FINER, W, FINER, 3).mean((1, 3))
    # The arenas differ a lot in brightness; icons have to stand out on each. What lies outside fades away.
    floor = np.zeros((round(high), round(wide)))
    for x, y in spots:
        floor[int(north - x), int(west - y)] = 1
    near = full(np.clip(gauss(floor, 10) * 12, 0, 1), (W, H)) * ~void.reshape(H, FINER, W, FINER).all((1, 3))
    ground = full(floor, (W, H)) > .5
    gray = rgb @ (.3, .59, .11)
    rgb = (gray[..., None] + (rgb - gray[..., None]) * .85) * min(1.9, max(.6, 78 / gray[ground].mean()))
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), near * 255]).astype("u1"), "RGBA")


def sight(scene, zone):
    """The height of the ground, a byte to a cell in quarter yards, then 64 layers of half a yard, a bit each, set where a building or the ground is.
    Objects such as crates and trees do not block spells in WoW."""
    base, _, reach = CUT[zone]
    north, west, wide, high = scene.box
    W, H, K = round(wide * PER), round(high * PER), 24
    v = np.concatenate(scene.solid)
    v = np.ascontiguousarray(np.stack([(west - v[..., 1]) * PER, (north - v[..., 0]) * PER, v[..., 2] - base + LOW], 2).astype("f4"))
    found, count = np.zeros((H, W, K), "f4"), np.zeros((H, W), "i4")
    LIB.heights(len(v), ptr(v), W, H, K, ptr(found), ptr(count))
    found[found >= LOW + reach] = 0
    ground = found.max(2)
    ground[ground <= 0] = LOW
    v[..., 2] *= 2
    layers = np.zeros((H, W), "<u8")
    LIB.fill(len(v), ptr(v), W, H, LAYERS, ptr(layers))
    return zlib.compress((ground * 4).astype("u1").tobytes() + layers.tobytes(), 9)


def make(zone):
    spots = app.floor(zone)
    xs, ys = zip(*spots)
    north, west = max(xs) + MARGIN, max(ys) + MARGIN
    box = [north, west, west - min(ys) + MARGIN, north - min(xs) + MARGIN]
    scene = Scene(CASC, zone, box)
    picture(scene, zone, spots).save(OUT / f"{zone}.webp", quality=78, method=6)
    (OUT / f"{zone}.sight").write_bytes(sight(scene, zone))
    print(app.ARENAS[zone], *((OUT / f"{zone}{end}").stat().st_size // 1024 for end in (".webp", ".sight")), "KB", dict(scene.missing) or "")
    return str(zone), box


TEMP.mkdir(exist_ok=True)
subprocess.run(["gcc", "-O3", "-march=native", "-ffast-math", "-shared", "-fPIC", "-o", TEMP / "arenas.so", ROOT / "tools/arenas.c", "-lm"], check=True)
LIB = ctypes.CDLL(str(TEMP / "arenas.so"))
listed = TEMP / "db2-Map-csv"
if not listed.exists():
    # The list of all maps; wago.tools only allows a few requests at a time.
    listed.write_bytes(urlopen(Request("https://wago.tools/db2/Map/csv", headers={"User-Agent": "Mozilla/5.0"}), timeout=30).read())
MAPS = {int(row["ID"]): int(row["WdtFileDataID"]) for row in csv.DictReader(io.StringIO(listed.read_text()))}
CASC = Casc()
index = json.loads((OUT / "index.json").read_text())
with ProcessPoolExecutor(6, multiprocessing.get_context("fork")) as pool:
    index.update(pool.map(make, [zone for zone in map(int, sys.argv[1:] or CUT) if app.floor(zone)]))
(OUT / "index.json").write_text(json.dumps(index) + "\n")
