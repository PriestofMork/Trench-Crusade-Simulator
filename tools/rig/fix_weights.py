"""Fix two faults of auto-rigged figures in a rigged GLB, in place:

- body parts bound to an arm (skirt flaps, belt pouches): a point below the
  armpit that is nearer the body's bones than the arm's loses its arm weight
  (to its other bones, else to the nearest body bone);
- heads that bend when turned: a point on the head bone above the neck joint
  goes onto the head bone alone (a short blend at the joint), so head and
  helmet turn as one piece.

Separate pieces of the mesh (pouches, plates, helmets) are moved whole, so
none is torn: a small piece lying on the body turns rigidly with its body
bones, one mostly on the head with the head alone. On the large surfaces the
changed weights are smoothed over their neighbours.

Only the skin weights change (rewritten in the GLB's buffer, same layout):
bones, mesh, materials and the owner's poses stay as they are.

    blender -b --python tools/rig/fix_weights.py -- <rig.glb>... [--dry]

(Blender only for its numpy; any Python with numpy runs it too.)
"""

import json
import struct
import sys

import numpy as np

TYPES = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def args() -> list[str]:
    return sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]


class Glb:
    def __init__(self, path: str) -> None:
        self.path = path
        data = open(path, "rb").read()
        n = struct.unpack("<I", data[12:16])[0]
        self.gltf = json.loads(data[20:20 + n])
        start = 20 + n
        self.bin = bytearray(data[start + 8:start + 8 + struct.unpack("<I", data[start:start + 4])[0]])

    def view(self, index: int) -> np.ndarray:
        """The accessor as an (count, width) array over the buffer (writes go to it)."""
        acc = self.gltf["accessors"][index]
        bv = self.gltf["bufferViews"][acc["bufferView"]]
        dtype = np.dtype(TYPES[acc["componentType"]])
        width = WIDTH[acc["type"]]
        stride = bv.get("byteStride", dtype.itemsize * width)
        offset = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
        return np.ndarray((acc["count"], width), dtype, self.bin, offset, (stride, dtype.itemsize))

    def save(self) -> None:
        js = json.dumps(self.gltf, separators=(",", ":")).encode()
        js += b" " * (-len(js) % 4)
        binary = bytes(self.bin) + b"\0" * (-len(self.bin) % 4)
        total = 12 + 8 + len(js) + 8 + len(binary)
        out = struct.pack("<III", 0x46546C67, 2, total) + struct.pack("<II", len(js), 0x4E4F534A) + js
        out += struct.pack("<II", len(binary), 0x004E4942) + binary
        open(self.path, "wb").write(out)


def seg_dist(points: np.ndarray, a: np.ndarray, b: np.ndarray) -> np.ndarray:
    ab = b - a
    t = np.zeros(len(points)) if not ab.any() else np.clip((points - a) @ ab / (ab @ ab), 0.0, 1.0)
    return np.linalg.norm(points - (a + t[:, None] * ab), axis=1)


def topology(verts: np.ndarray, indices: np.ndarray):
    """Points welded by position (UV seams), the welded edges, and each point's piece."""
    key = np.round(verts / 1e-5).astype(np.int64)
    _, weld = np.unique(key, axis=0, return_inverse=True)
    weld = weld.reshape(-1)
    tri = weld[indices].reshape(-1, 3)
    edges = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
    parent = np.arange(weld.max() + 1)
    while True:
        a = parent[edges[:, 0]]
        b = parent[edges[:, 1]]
        low = np.minimum(a, b)
        np.minimum.at(parent, edges[:, 0], low)
        np.minimum.at(parent, edges[:, 1], low)
        new = parent[parent]
        if (new == parent).all() and (parent[edges[:, 0]] == parent[edges[:, 1]]).all():
            break
        parent = new
    return weld, edges, parent[weld]


def smooth(dense: np.ndarray, weld: np.ndarray, edges: np.ndarray, region: np.ndarray, rings: int) -> np.ndarray:
    """Average the weights over neighbours, in `region` grown by `rings`."""
    groups = weld.max() + 1
    zone = np.zeros(groups, bool)
    zone[weld[region]] = True
    for _ in range(rings):
        grow = zone.copy()
        grow[edges[:, 1][zone[edges[:, 0]]]] = True
        grow[edges[:, 0][zone[edges[:, 1]]]] = True
        zone = grow
    if not zone.any():
        return dense
    per = np.zeros((groups, dense.shape[1]))
    np.add.at(per, weld, dense)
    n = np.bincount(weld, minlength=groups)[:, None]
    per /= np.maximum(n, 1)
    for _ in range(rings):
        total = per.copy()
        np.add.at(total, edges[:, 0], per[edges[:, 1]])
        np.add.at(total, edges[:, 1], per[edges[:, 0]])
        deg = 1 + np.bincount(edges[:, 0], minlength=groups) + np.bincount(edges[:, 1], minlength=groups)
        per = np.where(zone[:, None], total / deg[:, None], per)
    out = dense.copy()
    hit = zone[weld]
    out[hit] = per[weld[hit]]
    return out


def descendants(nodes: list, root: int) -> set:
    found = {root}
    stack = [root]
    while stack:
        for c in nodes[stack.pop()].get("children", []):
            found.add(c)
            stack.append(c)
    return found


def fix(path: str, dry: bool) -> None:
    glb = Glb(path)
    g = glb.gltf
    nodes = g["nodes"]
    skin = g["skins"][0]
    joints = skin["joints"]
    names = [nodes[j].get("name", "").lower() for j in joints]
    ibm = glb.view(skin["inverseBindMatrices"]).reshape(-1, 4, 4).astype(np.float64)
    # glTF matrices are column-major: inv(IBM) as stored, transposed, is the bone's bind matrix.
    pos = np.array([np.linalg.inv(m.T)[:3, 3] for m in ibm])
    index = {node: i for i, node in enumerate(joints)}

    def find(test) -> int:
        return next((i for i, n in enumerate(names) if test(n)), -1)

    head = find(lambda n: n.split(":")[-1].split(".")[0] == "head")
    arm_roots = [i for i, n in enumerate(names) if "shoulder" in n or "clavicle" in n]
    arm = set()
    for i in arm_roots:
        arm |= {index[n] for n in descendants(nodes, joints[i]) if n in index}
    head_set = {index[n] for n in descendants(nodes, joints[head]) if n in index} if head >= 0 else set()
    body = [i for i in range(len(joints)) if i not in arm and i not in head_set]
    hips = body[0]
    top = head if head >= 0 else max(body, key=lambda i: np.linalg.norm(pos[i] - pos[hips]))
    up = (pos[top] - pos[hips]) / np.linalg.norm(pos[top] - pos[hips])

    def segments(bones) -> list:
        out = []
        for i in bones:
            kids = [index[c] for c in nodes[joints[i]].get("children", []) if c in index]
            out += [(i, pos[i], pos[k]) for k in kids] or [(i, pos[i], pos[i])]
        return out

    upper = [index[c] for r in arm_roots for c in nodes[joints[r]].get("children", []) if c in index]
    pit = min(pos[u] @ up for u in upper)
    arm_len = np.mean([np.linalg.norm(pos[index[nodes[joints[u]]["children"][0]]] - pos[u]) for u in upper])

    arm_mask = np.zeros(len(joints), bool)
    arm_mask[list(arm)] = True
    head_mask = np.zeros(len(joints), bool)
    head_mask[list(head_set)] = True
    neck = next((index[p] for p, n in enumerate(nodes) if head >= 0 and joints[head] in n.get("children", []) and p in index), head)
    moved_arm = moved_head = 0
    for mesh in g["meshes"]:
        for prim in mesh["primitives"]:
            at = prim["attributes"]
            if "JOINTS_0" not in at:
                continue
            verts = glb.view(at["POSITION"]).astype(np.float64)
            jv = glb.view(at["JOINTS_0"])
            wv = glb.view(at["WEIGHTS_0"])
            w4 = wv.astype(np.float64)
            if wv.dtype != np.float32:
                w4 /= np.iinfo(wv.dtype).max
            count = len(verts)
            dense = np.zeros((count, len(joints)))
            np.add.at(dense, (np.repeat(np.arange(count), 4), jv.astype(int).reshape(-1)), w4.reshape(-1))
            weld, edges, piece = topology(verts, glb.view(prim["indices"]).reshape(-1).astype(np.int64))
            height = verts @ up
            on_arm = dense[:, arm_mask].sum(1)
            on_head = dense[:, head_mask].sum(1)
            d_arm = np.min([seg_dist(verts, a, b) for _, a, b in segments(arm)], axis=0)
            bsegs = segments(body)
            bd = np.array([seg_dist(verts, a, b) for _, a, b in bsegs])
            d_body = bd.min(0)
            nearest = np.array([bsegs[k][0] for k in bd.argmin(0)])
            changed = np.zeros(count, bool)
            small = np.zeros(count, bool)

            def off_arm(v: np.ndarray) -> None:
                # The arm's share goes to the point's other bones, else its nearest body bone.
                rest = dense[v] * ~arm_mask
                none = rest.sum(1) < 0.05
                rest[none] = 0.0
                rest[none, nearest[v][none]] = 1.0
                dense[v] = rest

            # Separate pieces (pouches, plates, helmets) move as one: a small
            # piece lying on the body loses its arm weights and turns rigidly
            # with its bones' average; a small piece mostly on the head goes
            # onto the head alone.
            for c in np.unique(piece):
                v = np.nonzero(piece == c)[0]
                if len(v) > 0.12 * count:
                    continue
                small[v] = True
                if head >= 0 and on_head[v].mean() > 0.5:
                    if (dense[v][:, ~head_mask].sum() > 1e-3) or (dense[v][:, head] < 0.999).any():
                        dense[v] = 0.0
                        dense[v, head] = 1.0
                        changed[v] = True
                        moved_head += len(v)
                    continue
                if on_arm[v].max() > 0.01 and (d_body[v] < d_arm[v]).mean() > 0.6 and height[v].mean() < pit - 0.25 * arm_len:
                    off_arm(v)
                    mean = dense[v].mean(0)
                    top4 = np.argsort(-mean)[:4]
                    dense[v] = 0.0
                    dense[np.ix_(v, top4)] = mean[top4] / mean[top4].sum()
                    changed[v] = True
                    moved_arm += len(v)
            # The large surfaces (body, coat): point by point, then smoothed
            # where it changed so nothing tears.
            big = ~small
            stray = big & (on_arm > 0.01) & (height < pit - 1.0 * arm_len) & (d_body < d_arm)
            off_arm(np.nonzero(stray)[0])
            moved_arm += int(stray.sum())
            region = stray.copy()
            if head >= 0:
                neck_len = max(np.linalg.norm(pos[head] - pos[neck]), 1e-6)
                t = np.clip((height - (pos[head] @ up - 0.15 * neck_len)) / (0.3 * neck_len), 0.0, 1.0)
                touch = big & (on_head > 0.01) & (t > 0) & (dense[:, ~head_mask].sum(1) > 0.001)
                v = np.nonzero(touch)[0]
                full = np.zeros((len(v), len(joints)))
                full[:, head] = 1.0
                dense[v] = dense[v] * (1 - t[v])[:, None] + full * t[v][:, None]
                moved_head += len(v)
            dense = smooth(dense, weld, edges, region & big, 3)
            # Back to four bones a point.
            top = np.argsort(-dense, axis=1)[:, :4]
            w = np.take_along_axis(dense, top, 1)
            w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
            top[w <= 0] = 0
            if not dry:
                jv[:] = top.astype(jv.dtype)
                wv[:] = w if wv.dtype == np.float32 else np.round(w * np.iinfo(wv.dtype).max)
    print("FIX %-32s off the arms %5d  head made rigid %5d%s" % (path.replace("\\", "/").split("/")[-1], moved_arm, moved_head, "  (dry run)" if dry else ""))
    if not dry:
        glb.save()


def main() -> None:
    a = args()
    dry = "--dry" in a
    for path in [x for x in a if x != "--dry"]:
        fix(path, dry)


main()
