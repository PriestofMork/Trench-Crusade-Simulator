#!/usr/bin/env python3
"""Tabletop Simulator map importer (brief 017).

Turns a TTS save into a map for this game:
- every distinct TTS asset (asset bundle URL, or model URL) becomes a private
  kit piece in assets/private/kit/tts_<id>/ (a .glb with its textures, the
  kit scene and kit.json) whose starting collision is one box around the mesh,
  marked "auto" for the owner to refine (flat pieces get an unmarked box);
- TTS primitives (BlockSquare, BlockRectangle) become BlockBox blockout blocks;
- hand zones, bags, tokens, cards, miniatures and light or range-marker
  spheres are skipped and counted;
- the map scene, its JSON and an import report go to data/private/maps/.

Everything it writes is private (gitignored): the TTS assets belong to their
makers. Nothing about this PC is written into this file: the save, the TTS
Mods folder and the map id are arguments.

Needs UnityPy (MIT licence) to read the cached asset bundles. UnityPy has no
wheels for Python 3.14+ yet, so use Python 3.13:
    py install 3.13
    py -V:3.13 -m pip install --user UnityPy
Run from the repository root:
    py -V:3.13 tools/tts_import.py SAVE.json "<...>/Tabletop Simulator/Mods" relic_hunt --name "Relic Hunt"
Re-running reuses existing kit pieces and never touches their kit.json or
scene (collision the owner set stays). Afterwards run Godot once with
--headless --import (or open the editor) so the new .glb files are imported.

Axes: TTS is Unity (left-handed, y up, z forward); Godot is right-handed
(y up, -z forward). A point (x, y, z) in Unity is (x, y, -z) in Godot, a
rotation matrix R becomes F R F with F = diag(1, 1, -1), and mesh vertices are
flipped the same way (with their triangles' winding reversed), so nothing is
mirrored. The TTS table centre becomes the middle of the Godot table
(x and z from 0 to the table size) and the chosen ground height becomes y = 0.
"""
from __future__ import annotations

import argparse
import json
import math
import os
import re
import struct
import sys
from collections import Counter, defaultdict
from dataclasses import dataclass, field
from typing import Any, Callable, Optional

Vec = tuple[float, float, float]
Mat = tuple[Vec, Vec, Vec]  # rows

KIT_ROOT = "assets/private/kit"
MAP_FOLDER = "data/private/maps"
SOURCE_FILE = "tts_source.json"
# Under this height (inches) a piece is flat: its box needs no refining.
FLAT_HEIGHT = 0.25
# Tilts up to this (degrees about x or z) are straightened; above it the
# visual keeps the tilt and the piece is listed.
TILT_LIMIT = 2.0
# A piece whose top is at most this far above the tabletop is part of the
# TTS table (the slab the map is built on, or blocks flush with it): skipped.
FLUSH = 0.05
# A piece whose underside is within this of the tabletop stands on it.
SETTLE = 0.05
# Size of the TTS primitives at scale 1, inches (x, y, z). BlockSquare is
# measured from Relic Hunt: child blocks at scale 1 tile their parent exactly
# one unit apart. BlockRectangle is twice as long along x (TTS's own shape).
PRIMITIVES: dict[str, Vec] = {"BlockSquare": (1.0, 1.0, 1.0), "BlockRectangle": (2.0, 1.0, 1.0)}
# TTS object kinds that are never terrain, by their save name.
SKIPPED_NAMES: dict[str, str] = {
    "HandTrigger": "hand zone", "ScriptingTrigger": "scripting zone", "FogOfWarTrigger": "fog of war zone",
    "LayoutZone": "layout zone", "RandomizeTrigger": "randomize zone",
    "Bag": "bag", "Custom_Model_Bag": "bag", "Infinite_Bag": "bag", "Custom_Model_Infinite_Bag": "bag",
    "Custom_Token": "token", "Custom_Token_Stack": "token", "Custom_Tile": "tile or token", "Custom_Tile_Stack": "tile or token",
    "Card": "card", "CardCustom": "card", "Deck": "card", "DeckCustom": "card",
    "Figurine_Custom": "miniature", "Notecard": "note", "Counter": "counter", "Tablet": "tablet",
    "Calculator": "calculator", "Digital_Clock": "clock", "3DText": "text", "Custom_PDF": "PDF",
}
# Nicknames that mark a token or marker, whatever object holds it.
TOKEN_NICKNAME = re.compile(r"\b(relic|token|marker|objective)\b", re.I)
SPHERE_NICKNAME = re.compile(r"(sphere|range|radius|aura)", re.I)
FIGURINE_TYPE = 1  # CustomMesh / CustomAssetbundle TypeIndex of a figurine


# ---------------------------------------------------------------- maths

def mat_mul(a: Mat, b: Mat) -> Mat:
    return tuple(tuple(sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)) for i in range(3))  # type: ignore[return-value]


def mat_vec(a: Mat, v: Vec) -> Vec:
    return (a[0][0] * v[0] + a[0][1] * v[1] + a[0][2] * v[2],
            a[1][0] * v[0] + a[1][1] * v[1] + a[1][2] * v[2],
            a[2][0] * v[0] + a[2][1] * v[1] + a[2][2] * v[2])


def diag(x: float, y: float, z: float) -> Mat:
    return ((x, 0.0, 0.0), (0.0, y, 0.0), (0.0, 0.0, z))


def rot_x(deg: float) -> Mat:
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return ((1.0, 0.0, 0.0), (0.0, c, -s), (0.0, s, c))


def rot_y(deg: float) -> Mat:
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return ((c, 0.0, s), (0.0, 1.0, 0.0), (-s, 0.0, c))


def rot_z(deg: float) -> Mat:
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return ((c, -s, 0.0), (s, c, 0.0), (0.0, 0.0, 1.0))


def unity_euler(rx: float, ry: float, rz: float) -> Mat:
    """Unity's Euler angles (degrees): z first, then x, then y."""
    return mat_mul(rot_y(ry), mat_mul(rot_x(rx), rot_z(rz)))


def quat_matrix(x: float, y: float, z: float, w: float) -> Mat:
    return ((1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)),
            (2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)),
            (2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)))


FLIP: Mat = diag(1.0, 1.0, -1.0)


@dataclass
class Affine:
    basis: Mat = ((1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0))
    origin: Vec = (0.0, 0.0, 0.0)

    def then(self, child: "Affine") -> "Affine":
        """This transform applied after `child` (parent * child)."""
        o = mat_vec(self.basis, child.origin)
        return Affine(mat_mul(self.basis, child.basis), (o[0] + self.origin[0], o[1] + self.origin[1], o[2] + self.origin[2]))

    def apply(self, v: Vec) -> Vec:
        o = mat_vec(self.basis, v)
        return (o[0] + self.origin[0], o[1] + self.origin[1], o[2] + self.origin[2])

    def godot(self) -> "Affine":
        """The same transform in Godot's axes (z flipped on both sides)."""
        return Affine(mat_mul(FLIP, mat_mul(self.basis, FLIP)), (self.origin[0], self.origin[1], -self.origin[2]))


def tts_local(t: dict[str, Any]) -> Affine:
    """A TTS "Transform" entry (relative to its parent, if it has one) as a Unity affine."""
    r = unity_euler(float(t.get("rotX", 0)), float(t.get("rotY", 0)), float(t.get("rotZ", 0)))
    return Affine(mat_mul(r, diag(float(t.get("scaleX", 1)), float(t.get("scaleY", 1)), float(t.get("scaleZ", 1)))),
                  (float(t.get("posX", 0)), float(t.get("posY", 0)), float(t.get("posZ", 0))))


def _norm(v: Vec) -> float:
    return math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])


def _cross(a: Vec, b: Vec) -> Vec:
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _dot(a: Vec, b: Vec) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def decompose(basis: Mat) -> tuple[Mat, Vec]:
    """A basis as rotation (rows) and per-axis scale. A shear (from a turned
    child under an unevenly scaled parent) is dropped, keeping the x axis."""
    cols = [(basis[0][j], basis[1][j], basis[2][j]) for j in range(3)]
    sx = _norm(cols[0])
    x = tuple(c / sx for c in cols[0])
    y_raw = cols[1]
    y_ortho = tuple(y_raw[i] - _dot(y_raw, x) * x[i] for i in range(3))  # type: ignore[arg-type]
    sy = _norm(y_raw)
    y = tuple(c / _norm(y_ortho) for c in y_ortho)
    z = _cross(x, y)  # type: ignore[arg-type]
    sz = _dot(cols[2], z)  # signed: negative for a mirroring scale
    rot: Mat = tuple(tuple((x, y, z)[j][i] for j in range(3)) for i in range(3))  # type: ignore[assignment]
    return rot, (sx, sy, sz)


def euler_yxz(r: Mat) -> Vec:
    """Godot's Basis.get_euler() (order YXZ: y, then x, then z), degrees (x, y, z)."""
    m12 = r[1][2]
    if m12 < 1 - 1e-6:
        if m12 > -(1 - 1e-6):
            x = math.asin(-m12)
            y = math.atan2(r[0][2], r[2][2])
            z = math.atan2(r[1][0], r[1][1])
        else:
            x, y, z = math.pi / 2, math.atan2(r[0][1], r[0][0]), 0.0
    else:
        x, y, z = -math.pi / 2, -math.atan2(r[0][1], r[0][0]), 0.0
    return (math.degrees(x), math.degrees(y), math.degrees(z))


def godot_basis(euler_deg: Vec, scale: Vec) -> Mat:
    """Basis.from_euler(YXZ) scaled along its own axes (Node3D's rotation and scale)."""
    r = mat_mul(rot_y(euler_deg[1]), mat_mul(rot_x(euler_deg[0]), rot_z(euler_deg[2])))
    return mat_mul(r, diag(*scale))


@dataclass
class Placement:
    """A piece's place in the Godot table: origin, turn (degrees about y),
    tilt (degrees about x and z, or None when upright) and per-axis scale."""
    at: Vec
    turn: float
    tilt: Optional[tuple[float, float]]
    scale: Vec
    tilt_seen: float = 0.0  # the largest tilt found, kept or not

    def basis(self) -> Mat:
        tx, tz = self.tilt if self.tilt is not None else (0.0, 0.0)
        return godot_basis((tx, self.turn, tz), self.scale)


def place(world_unity: Affine, table: tuple[float, float], ground_y: float, anchor: Vec = (0.0, 0.0, 0.0)) -> Placement:
    """Where a TTS object goes on the Godot table. `world_unity` is its world
    transform in TTS; `anchor` is the point of its own (Godot-axis) mesh
    space that becomes the placement origin (the bottom centre of the mesh)."""
    g = world_unity.godot()
    o = g.apply(anchor)
    rot, scale = decompose(g.basis)
    ex, ey, ez = euler_yxz(rot)
    tilt_seen = max(abs(ex), abs(ez))
    tilt = (_deg(ex), _deg(ez)) if tilt_seen > TILT_LIMIT else None
    return Placement((_r(o[0] + table[0] / 2.0), _r(o[1] - ground_y), _r(o[2] + table[1] / 2.0)), _deg(ey), tilt,
                     (_r(scale[0]), _r(scale[1]), _r(scale[2])), tilt_seen)


def vertical_range(world_unity: Affine, anchor: Vec, size: Vec) -> tuple[float, float]:
    """The lowest and highest y (TTS heights) of a piece's mesh box in the world."""
    g = world_unity.godot()
    ys = []
    for x in (-size[0] / 2.0, size[0] / 2.0):
        for y in (0.0, size[1]):
            for z in (-size[2] / 2.0, size[2] / 2.0):
                ys.append(g.apply((anchor[0] + x, anchor[1] + y, anchor[2] + z))[1])
    return min(ys), max(ys)


def _deg(v: float) -> float:
    """An angle, a whole degree when within 0.01° of one (TTS leaves crumbs)."""
    return _r(round(v)) if abs(v - round(v)) < 0.01 else _r(v)


def _r(v: float) -> float:
    """Short, stable numbers (0.0001), as the map editor writes them."""
    out = round(v, 4)
    return 0.0 if out == 0 else out


# ---------------------------------------------------------------- the save

@dataclass
class Asset:
    """One distinct TTS asset: an asset bundle or a model (OBJ + texture)."""
    kind: str  # "bundle" or "model"
    url: str
    diffuse: str = ""  # models: the texture URL (most common)
    nicknames: Counter = field(default_factory=Counter)
    colours: Counter = field(default_factory=Counter)
    diffuses: Counter = field(default_factory=Counter)
    figurine: bool = False
    kit_id: str = ""
    name: str = ""
    anchor: Vec = (0.0, 0.0, 0.0)
    size: Vec = (0.0, 0.0, 0.0)
    has_light: bool = False
    failed: str = ""
    new: bool = False
    tallest: float = 0.0  # the highest any placement of it stands (inches)
    secondary: Counter = field(default_factory=Counter)  # TTS "AssetbundleSecondaryURL": a bundle holding its materials
    notes: list = field(default_factory=list)

    def key(self) -> str:
        return url_hash(self.url)


@dataclass
class Item:
    """One object of the save, with its world transform (Unity axes)."""
    name: str
    nickname: str
    world: Affine
    data: dict[str, Any]
    path: str  # e.g. "BlockSquare 3 > Custom_Assetbundle 2"


def url_hash(url: str) -> str:
    parts = [p for p in re.split(r"[/\\]", url) if p]
    tail = parts[-1] if parts else url
    if not re.fullmatch(r"[0-9A-Fa-f]{8,}", tail):
        tail = format(abs(hash_text(url)), "x")
    return tail[:8].lower()


def hash_text(text: str) -> int:
    """A stable hash (Python's own changes between runs)."""
    value = 2166136261
    for ch in text.encode("utf-8"):
        value = ((value ^ ch) * 16777619) & 0xFFFFFFFF
    return value


def cache_name(url: str) -> str:
    """TTS's cache file name for a URL: letters and digits only."""
    return re.sub(r"[^A-Za-z0-9]", "", url)


def walk(objects: list[dict[str, Any]]) -> list[Item]:
    """Every object of the save, children (attached parts) after their parent,
    each at its world transform."""
    items: list[Item] = []

    def visit(o: dict[str, Any], parent: Affine, path: str) -> None:
        world = parent.then(tts_local(o.get("Transform", {})))
        items.append(Item(str(o.get("Name", "")), str(o.get("Nickname", "") or ""), world, o, path))
        for i, child in enumerate(o.get("ChildObjects") or []):
            visit(child, world, "%s > %s %d" % (path, child.get("Name", "?"), i + 1))

    for i, o in enumerate(objects):
        visit(o, Affine(), "%s %d" % (o.get("Name", "?"), i + 1))
    return items


def slug(text: str) -> str:
    out = re.sub(r"[^a-z0-9]+", "_", text.lower()).strip("_")
    return out[:40].strip("_")


# ---------------------------------------------------------------- meshes

@dataclass
class Material:
    name: str
    colour: tuple[float, float, float, float] = (1.0, 1.0, 1.0, 1.0)
    image: Any = None  # a PIL image, or None
    alpha_mask: bool = False
    blend: bool = False  # see-through (water)
    cutoff: float = 0.5
    roughness: float = 1.0
    normal_image: Any = None  # tangent-space normal map (OpenGL / glTF convention)
    normal_scale: float = 1.0
    emission: tuple[float, float, float] = (0.0, 0.0, 0.0)
    emission_image: Any = None
    uv_scale: tuple[float, float] = (1.0, 1.0)
    uv_offset: tuple[float, float] = (0.0, 0.0)
    water: Optional[dict[str, Any]] = None  # a water shader's textures and colours (drawn by tts_water.gdshader)


@dataclass
class Part:
    """Triangles in the piece's own space (Godot axes), one index list per material."""
    positions: list[Vec]
    normals: list[Vec]
    uvs: list[tuple[float, float]]
    triangles: list[list[int]]
    materials: list[int]


@dataclass
class Extracted:
    name: str
    parts: list[Part]
    materials: list[Material]
    has_light: bool = False
    notes: list[str] = field(default_factory=list)  # for the report's "check" list

    def bounds(self) -> tuple[Vec, Vec]:
        lo = [math.inf] * 3
        hi = [-math.inf] * 3
        for part in self.parts:
            for p in part.positions:
                for i in range(3):
                    lo[i] = min(lo[i], p[i])
                    hi[i] = max(hi[i], p[i])
        if lo[0] == math.inf:
            return (0.0, 0.0, 0.0), (0.0, 0.0, 0.0)
        return tuple(lo), tuple(hi)  # type: ignore[return-value]


class ExtractError(Exception):
    pass


class CacheExtractor:
    """Reads assets from TTS's local cache (Mods/Assetbundles, Mods/Models, Mods/Images)."""

    def __init__(self, mods: str) -> None:
        self.mods = mods

    def extract(self, asset: Asset) -> Extracted:
        if asset.kind == "bundle":
            return self._bundle(asset)
        return self._model(asset)

    def _find(self, folders: list[str], url: str, extensions: list[str]) -> str:
        base = cache_name(url)
        for folder in folders:
            for ext in extensions:
                path = os.path.join(self.mods, folder, base + ext)
                if os.path.exists(path):
                    return path
        raise ExtractError("not in the TTS cache: %s" % url)

    # Asset bundles (UnityPy) --------------------------------------------
    def _bundle(self, asset: Asset) -> Extracted:
        try:
            import UnityPy  # noqa: F401
            from UnityPy.helpers.MeshHelper import MeshHandler
        except ImportError as error:
            raise ExtractError("UnityPy is not installed (see the header of tools/tts_import.py)") from error
        import UnityPy
        path = self._find(["Assetbundles"], asset.url, [".unity3d"])
        paths = [path]
        # TTS's secondary bundle holds materials the main one points to (a
        # floor tile whose material lives in a shared "prefabhab_mat" bundle).
        for url in asset.secondary:
            try:
                paths.append(self._find(["Assetbundles"], url, [".unity3d"]))
            except ExtractError:
                pass
        env = UnityPy.load(*paths)
        objects = {obj.path_id: obj for obj in env.objects}
        by_type: dict[str, list[Any]] = defaultdict(list)
        for obj in env.objects:
            by_type[obj.type.name].append(obj)
        has_light = bool(by_type.get("Light"))
        transforms: dict[int, Any] = {}
        for obj in by_type.get("Transform", []) + by_type.get("RectTransform", []):
            transforms[obj.path_id] = obj.read()
        go_transform: dict[int, int] = {t.m_GameObject.path_id: pid for pid, t in transforms.items()}
        meshes_of: dict[int, int] = {}
        materials_of: dict[int, list[int]] = {}
        for obj in by_type.get("MeshFilter", []):
            f = obj.read()
            meshes_of[f.m_GameObject.path_id] = f.m_Mesh.path_id
        for obj in by_type.get("MeshRenderer", []) + by_type.get("SkinnedMeshRenderer", []):
            r = obj.read()
            materials_of[r.m_GameObject.path_id] = [m.path_id for m in r.m_Materials]
            if obj.type.name == "SkinnedMeshRenderer":
                meshes_of[r.m_GameObject.path_id] = r.m_Mesh.path_id
        roots = [pid for pid, t in transforms.items() if t.m_Father.path_id == 0]
        if not roots:
            raise ExtractError("no root object in the bundle")
        # The prefab: the root whose children hold the most meshes.
        def mesh_count(pid: int) -> int:
            t = transforms[pid]
            n = 1 if t.m_GameObject.path_id in meshes_of else 0
            return n + sum(mesh_count(c.path_id) for c in t.m_Children if c.path_id in transforms)
        root = max(roots, key=mesh_count)
        name = ""
        try:
            name = objects[transforms[root].m_GameObject.path_id].read().m_Name
        except Exception:
            pass

        material_list: list[Material] = []
        material_index: dict[int, int] = {}
        notes: list[str] = []
        texture_cache: dict[int, Any] = {}

        def material(pid: int) -> int:
            if pid in material_index:
                return material_index[pid]
            mat = Material("material_%d" % len(material_list))
            if pid in objects:
                try:
                    m = objects[pid].read()
                    mat.name = m.m_Name or mat.name
                    props = m.m_SavedProperties
                    for key, value in props.m_Colors:
                        if key == "_Color":
                            mat.colour = (value.r, value.g, value.b, value.a)
                    shader = ""
                    try:
                        shader = m.m_Shader.read().m_ParsedForm.m_Name
                    except Exception:
                        pass
                    floats = {k: float(v) for k, v in props.m_Floats}
                    colours = {k: v for k, v in props.m_Colors}
                    textures = {k: v for k, v in props.m_TexEnvs if v.m_Texture.path_id in objects}

                    def image(key: str) -> Any:
                        tid = textures[key].m_Texture.path_id
                        if tid not in texture_cache:
                            texture_cache[tid] = objects[tid].read().image
                        return texture_cache[tid]

                    if "water" in (shader + mat.name).lower():
                        mat.colour = (0.15, 0.25, 0.17, 0.6)
                        mat.blend = True
                        mat.water = _water_settings(colours, floats, textures, image)
                        notes.append("water shader (%s): drawn by game/shaders/tts_water.gdshader with its own textures" % (shader or mat.name))
                        material_index[pid] = len(material_list)
                        material_list.append(mat)
                        return material_index[pid]
                    for key in ("_MainTex", "_BaseMap", "_BaseColorMap", "_Albedo"):
                        if key in textures:
                            mat.image = image(key)
                            scale, offset = textures[key].m_Scale, textures[key].m_Offset
                            mat.uv_scale, mat.uv_offset = (scale.x, scale.y), (offset.x, offset.y)
                            break
                    for key in ("_BumpMap", "_NormalMap", "_Normal"):
                        if key in textures:
                            mat.normal_image = _unpack_normal(image(key))
                            mat.normal_scale = floats.get("_BumpScale", 1.0)
                            break
                    raw_keywords = getattr(m, "m_ShaderKeywords", None) or getattr(m, "m_ValidKeywords", None) or ""
                    keywords = raw_keywords if isinstance(raw_keywords, str) else " ".join(str(k) for k in raw_keywords)
                    emission = colours.get("_EmissionColor")
                    if emission is not None and "_EMISSION" in keywords and max(emission.r, emission.g, emission.b) > 0.0:
                        mat.emission = (emission.r, emission.g, emission.b)
                        if "_EmissionMap" in textures:
                            mat.emission_image = image("_EmissionMap")
                    mode = floats.get("_Mode", 0.0)
                    if "_ALPHATEST_ON" in keywords or mode == 1.0:
                        mat.alpha_mask = True
                        mat.cutoff = floats.get("_Cutoff", 0.5)
                    elif "_ALPHABLEND_ON" in keywords or "_ALPHAPREMULTIPLY_ON" in keywords or mode >= 2.0:
                        mat.blend = True
                    if "_Glossiness" in floats:
                        mat.roughness = 1.0 - floats["_Glossiness"]
                except Exception:
                    pass
            else:
                colour = asset.colours.most_common(1)[0][0] if asset.colours else (1.0, 1.0, 1.0)
                mat.colour = (colour[0], colour[1], colour[2], 1.0)
                notes.append("its material is in a bundle not in the cache: drawn plain in the TTS tint")
            if not mat.alpha_mask and not mat.blend:
                _mark_alpha(mat)
            material_index[pid] = len(material_list)
            material_list.append(mat)
            return material_index[pid]

        parts: list[Part] = []

        def visit(pid: int, to_root: Affine, is_root: bool) -> None:
            t = transforms[pid]
            # TTS keeps the prefab root's rotation and scale (a 4" floor tile
            # made at 1/100 scale and turned up from z-up) but not its position.
            here = Affine(_unity_trs(t).basis) if is_root else to_root.then(_unity_trs(t))
            go = t.m_GameObject.path_id
            if go in meshes_of and meshes_of[go] in objects:
                mesh = objects[meshes_of[go]].read()
                handler = MeshHandler(mesh)
                handler.process()
                triangles = handler.get_triangles()
                mats = materials_of.get(go, [])
                part_mats = [material(mats[min(i, len(mats) - 1)]) if mats else material(-1) for i in range(len(triangles))]
                parts.append(_part(here, list(handler.m_Vertices or []), list(handler.m_Normals or []),
                                   list(handler.m_UV0 or []), triangles, part_mats))
            for child in t.m_Children:
                if child.path_id in transforms:
                    visit(child.path_id, here, False)

        visit(root, Affine(), True)
        if not parts:
            raise ExtractError("no mesh in the bundle")
        return Extracted(name, parts, material_list, has_light, notes)

    # Models (OBJ + image) -------------------------------------------------
    def _model(self, asset: Asset) -> Extracted:
        path = self._find(["Models", "Models Raw"], asset.url, [".obj", ""])
        positions, uvs, normals, faces = _read_obj(path)
        mat = Material("diffuse")
        if asset.colours:
            c = asset.colours.most_common(1)[0][0]
            mat.colour = (c[0], c[1], c[2], 1.0)
        if asset.diffuse:
            try:
                from PIL import Image
                image_path = self._find(["Images", "Images Raw"], asset.diffuse, [".png", ".jpg", ".jpeg", ".bmp", ".PNG", ".JPG", ""])
                mat.image = Image.open(image_path)
                mat.image.load()
                mat.colour = (1.0, 1.0, 1.0, 1.0)
            except (ExtractError, ImportError, OSError):
                pass
        _mark_alpha(mat)
        # TTS loads an OBJ like Unity does: x mirrored into Unity's left-handed axes.
        index: dict[tuple[int, int, int], int] = {}
        out_p: list[Vec] = []
        out_n: list[Vec] = []
        out_uv: list[tuple[float, float]] = []
        tris: list[int] = []
        for face in faces:
            ids = []
            for corner in face:
                if corner not in index:
                    vi, ti, ni = corner
                    p = positions[vi]
                    out_p.append((-p[0], p[1], p[2]))
                    n = normals[ni] if 0 <= ni < len(normals) else (0.0, 1.0, 0.0)
                    out_n.append((-n[0], n[1], n[2]))
                    out_uv.append(uvs[ti] if 0 <= ti < len(uvs) else (0.0, 0.0))
                    index[corner] = len(out_p) - 1
                ids.append(index[corner])
            for k in range(1, len(ids) - 1):
                # The x mirror reverses winding; put it back for Unity's convention.
                tris.extend((ids[0], ids[k + 1], ids[k]))
        if not tris:
            raise ExtractError("the model has no faces")
        have_normals = bool(normals)
        part = _part(Affine(), out_p, out_n if have_normals else [], out_uv, [tris], [0])
        return Extracted("Model %s" % asset.key(), [part], [mat])


def _unity_trs(t: Any) -> Affine:
    q = t.m_LocalRotation
    s = t.m_LocalScale
    p = t.m_LocalPosition
    return Affine(mat_mul(quat_matrix(q.x, q.y, q.z, q.w), diag(s.x, s.y, s.z)), (p.x, p.y, p.z))


def _part(to_root_unity: Affine, vertices: list[Any], normals: list[Any], uvs: list[Any], triangles: list[Any], mats: list[int]) -> Part:
    """Unity mesh data (left-handed, in its node's space) as a Part in Godot axes in the piece's space."""
    g = to_root_unity.godot()
    normal_basis = _inverse_transpose(g.basis)
    positions = [g.apply((float(v[0]), float(v[1]), -float(v[2]))) for v in vertices]
    out_n: list[Vec] = []
    for n in normals[:len(vertices)]:
        m = mat_vec(normal_basis, (float(n[0]), float(n[1]), -float(n[2])))
        length = _norm(m) or 1.0
        out_n.append((m[0] / length, m[1] / length, m[2] / length))
    if len(out_n) != len(positions):
        out_n = []
    out_uv = [(float(u[0]), float(u[1])) for u in uvs[:len(vertices)]]
    if len(out_uv) != len(positions):
        out_uv = []
    flip_winding = _det(g.basis) > 0  # the z flip of the vertices reverses winding once
    lists: list[list[int]] = []
    for tri_list in triangles:
        flat: list[int] = []
        if tri_list and isinstance(tri_list[0], (tuple, list)):
            for tri in tri_list:
                flat.extend((tri[0], tri[2], tri[1]) if flip_winding else (tri[0], tri[1], tri[2]))
        else:
            for k in range(0, len(tri_list) - 2, 3):
                a, b, c = tri_list[k], tri_list[k + 1], tri_list[k + 2]
                flat.extend((a, c, b) if flip_winding else (a, b, c))
        lists.append(flat)
    return Part(positions, out_n, out_uv, lists, mats)


def _det(m: Mat) -> float:
    return _dot(m[0], _cross(m[1], m[2]))


def _inverse_transpose(m: Mat) -> Mat:
    det = _det(m) or 1.0
    # Cofactor matrix / det = inverse transpose.
    c0 = _cross(m[1], m[2])
    c1 = _cross(m[2], m[0])
    c2 = _cross(m[0], m[1])
    return tuple(tuple(v / det for v in row) for row in (c0, c1, c2))  # type: ignore[return-value]


def _unpack_normal(img: Any) -> Any:
    """A Unity normal map as a glTF one. Unity stores compressed normal maps
    as "DXT5nm" (x in alpha, y in green, red all white); unpack those."""
    from PIL import Image
    rgba = img.convert("RGBA")
    r, g, b, a = rgba.split()
    if r.getextrema()[0] > 230 and a.getextrema()[0] < 250:
        from PIL import ImageChops
        def square(v: int) -> int:
            return int(round(((v / 127.5 - 1.0) ** 2) * 127.0))
        length = ImageChops.add(a.point(square), g.point(square))  # (x² + y²) * 127
        nz = length.point(lambda v: int(round((math.sqrt(max(0.0, 1.0 - v / 127.0)) * 0.5 + 0.5) * 255.0)))
        return Image.merge("RGB", (a, g, nz))
    return rgba.convert("RGB")


def _water_settings(colours: dict[str, Any], floats: dict[str, float], textures: dict[str, Any], image: Callable[[str], Any]) -> dict[str, Any]:
    """What tts_water.gdshader needs from a NatureManufacture-style water material."""
    def rgb(key: str, default: tuple[float, float, float]) -> list[float]:
        c = colours.get(key)
        return [c.r, c.g, c.b] if c is not None else list(default)

    def first(key: str, default: float) -> float:
        c = colours.get(key)
        return float(c.r) if c is not None else default

    out: dict[str, Any] = {
        "deep": rgb("_DeepColor", (0.05, 0.13, 0.03)), "shallow": rgb("_ShalowColor", (0.24, 0.41, 0.28)),
        "normal_tiling": first("_SlowWaterTiling", 2.0), "foam_tiling": first("_FoamTiling", 3.0),
        "noise_tiling": first("_NoiseTiling", 2.0), "speed": first("_SlowWaterSpeed", 0.2),
        "normal_scale": floats.get("_BigCascadeWaterNormalScale", 0.9),
        "images": {},
    }
    for slot, keys in (("normal", ("_SlowWaterNormal", "_MicroWaveNormal", "_BigCascadeNormal")), ("foam", ("_Foam",)), ("noise", ("_Noise",))):
        for key in keys:
            if key in textures:
                img = image(key)
                out["images"][slot] = _unpack_normal(img) if slot == "normal" else img
                break
    return out


def write_water(folder: str, kit_id: str, material_name: str, water: dict[str, Any]) -> list[str]:
    """The water's ShaderMaterial (<kit>_water.tres, using the public
    game/shaders/tts_water.gdshader and the water's own textures, saved as
    PNG), and the .glb's import settings pointing its material at it."""
    written = []
    res = "res://%s/%s" % (KIT_ROOT, kit_id)
    ext = ['[ext_resource type="Shader" path="res://game/shaders/tts_water.gdshader" id="1_shader"]']
    params = []
    for n, (slot, img) in enumerate(sorted(water["images"].items())):
        file = "%s_water_%s.png" % (kit_id, slot)
        small = img.convert("RGB")
        if small.size[0] > 1024:
            small = small.resize((1024, 1024))
        small.save(os.path.join(folder, file))
        written.append(os.path.join(folder, file))
        ext.append('[ext_resource type="Texture2D" path="%s/%s" id="%d_%s"]' % (res, file, n + 2, slot))
        params.append('shader_parameter/%s_texture = ExtResource("%d_%s")' % (slot, n + 2, slot))
    for key in ("deep", "shallow"):
        params.append("shader_parameter/%s = Color(%s, 1)" % (key, ", ".join(num(v) for v in water[key])))
    for key in ("normal_tiling", "foam_tiling", "noise_tiling", "speed", "normal_scale"):
        params.append("shader_parameter/%s = %s" % (key, num(water[key])))
    tres = os.path.join(folder, "%s_water.tres" % kit_id)
    with open(tres, "w", encoding="utf-8") as f:
        f.write('[gd_resource type="ShaderMaterial" format=3]\n\n%s\n\n[resource]\nshader = ExtResource("1_shader")\n%s\n'
                % ("\n".join(ext), "\n".join(params)))
    written.append(tres)
    # Point the imported glb's material at it (Godot keeps the rest of the file).
    remap = '_subresources={\n"materials": {\n%s: {\n"use_external/enabled": true,\n"use_external/path": "%s/%s_water.tres"\n}\n}\n}' % (
        json.dumps(material_name), res, kit_id)
    path = os.path.join(folder, "%s.glb.import" % kit_id)
    if os.path.exists(path):
        with open(path, "r", encoding="utf-8") as f:
            lines = f.read().split("\n")
        out, skipping = [], False
        for line in lines:
            if line.startswith("_subresources="):
                out.append(remap)
                skipping = not line.rstrip().endswith("{}")
                continue
            if skipping:
                skipping = not (line.startswith("gltf/") or line.startswith("[") or "=" in line and not line.startswith('"'))
                if skipping:
                    continue
            out.append(line)
        text = "\n".join(out)
    else:
        text = '[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n\n[deps]\n\nsource_file="%s/%s.glb"\n\n[params]\n\n%s\n' % (res, kit_id, remap)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)
    written.append(path)
    return written


def _mark_alpha(mat: Material) -> None:
    if mat.image is None:
        return
    try:
        if mat.image.mode in ("RGBA", "LA", "P"):
            low = mat.image.convert("RGBA").getchannel("A").getextrema()[0]
            mat.alpha_mask = low < 128
    except Exception:
        pass


def _read_obj(path: str) -> tuple[list[Vec], list[tuple[float, float]], list[Vec], list[list[tuple[int, int, int]]]]:
    positions: list[Vec] = []
    uvs: list[tuple[float, float]] = []
    normals: list[Vec] = []
    faces: list[list[tuple[int, int, int]]] = []
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        for line in f:
            bits = line.split()
            if not bits:
                continue
            if bits[0] == "v" and len(bits) >= 4:
                positions.append((float(bits[1]), float(bits[2]), float(bits[3])))
            elif bits[0] == "vt" and len(bits) >= 3:
                uvs.append((float(bits[1]), float(bits[2])))
            elif bits[0] == "vn" and len(bits) >= 4:
                normals.append((float(bits[1]), float(bits[2]), float(bits[3])))
            elif bits[0] == "f" and len(bits) >= 4:
                face = []
                for corner in bits[1:]:
                    refs = (corner.split("/") + ["", ""])[:3]
                    def ref(text: str, count: int) -> int:
                        if text == "":
                            return -1
                        n = int(text)
                        return n - 1 if n > 0 else count + n
                    face.append((ref(refs[0], len(positions)), ref(refs[1], len(uvs)), ref(refs[2], len(normals))))
                faces.append(face)
    return positions, uvs, normals, faces


def write_glb(path: str, extracted: Extracted, anchor: Vec) -> list[str]:
    """Writes the mesh as a binary glTF with its textures as PNG files next to
    it (named <file>_<n>.png), every vertex moved by -anchor. Returns the files written."""
    base = os.path.splitext(os.path.basename(path))[0]
    folder = os.path.dirname(path)
    written = [path]
    blob = bytearray()
    buffer_views: list[dict[str, Any]] = []
    accessors: list[dict[str, Any]] = []

    def add(data: bytes, target: Optional[int]) -> int:
        while len(blob) % 4:
            blob.append(0)
        view: dict[str, Any] = {"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)}
        if target is not None:
            view["target"] = target
        blob.extend(data)
        buffer_views.append(view)
        return len(buffer_views) - 1

    images: list[dict[str, Any]] = []
    textures: list[dict[str, Any]] = []
    extensions: set[str] = set()
    materials: list[dict[str, Any]] = []
    for i, mat in enumerate(extracted.materials):
        entry: dict[str, Any] = {"name": mat.name, "doubleSided": True,
                                 "pbrMetallicRoughness": {"baseColorFactor": list(mat.colour), "metallicFactor": 0.0, "roughnessFactor": 1.0}}
        if mat.image is not None:
            file = "%s_%d.png" % (base, len(images))
            image = mat.image
            if image.mode not in ("RGB", "RGBA"):
                image = image.convert("RGBA" if mat.alpha_mask else "RGB")
            image.save(os.path.join(folder, file))
            written.append(os.path.join(folder, file))
            images.append({"uri": file})
            textures.append({"source": len(images) - 1})
            entry["pbrMetallicRoughness"]["baseColorTexture"] = {"index": len(textures) - 1}
            if mat.alpha_mask:
                entry["alphaMode"] = "MASK"
                entry["alphaCutoff"] = mat.cutoff
            if mat.uv_scale != (1.0, 1.0) or mat.uv_offset != (0.0, 0.0):
                # Unity's tiling and offset; v runs the other way in glTF.
                entry["pbrMetallicRoughness"]["baseColorTexture"]["extensions"] = {"KHR_texture_transform": {
                    "scale": list(mat.uv_scale), "offset": [mat.uv_offset[0], 1.0 - mat.uv_scale[1] - mat.uv_offset[1]]}}
                extensions.add("KHR_texture_transform")
        entry["pbrMetallicRoughness"]["roughnessFactor"] = max(0.0, min(1.0, mat.roughness))
        for slot, img in (("normal", mat.normal_image), ("emissive", mat.emission_image)):
            if img is None:
                continue
            file = "%s_%d.png" % (base, len(images))
            img.convert("RGB").save(os.path.join(folder, file))
            written.append(os.path.join(folder, file))
            images.append({"uri": file})
            textures.append({"source": len(images) - 1})
            if slot == "normal":
                entry["normalTexture"] = {"index": len(textures) - 1, "scale": mat.normal_scale}
            else:
                entry["emissiveTexture"] = {"index": len(textures) - 1}
        if max(mat.emission) > 0.0:
            entry["emissiveFactor"] = [min(c, 1.0) for c in mat.emission]
        if mat.blend:
            entry["alphaMode"] = "BLEND"
        materials.append(entry)

    primitives: list[dict[str, Any]] = []
    for part in extracted.parts:
        if not part.positions:
            continue
        pos = [(p[0] - anchor[0], p[1] - anchor[1], p[2] - anchor[2]) for p in part.positions]
        lo = [min(p[i] for p in pos) for i in range(3)]
        hi = [max(p[i] for p in pos) for i in range(3)]
        attributes: dict[str, int] = {}
        view = add(b"".join(struct.pack("<3f", *p) for p in pos), 34962)
        accessors.append({"bufferView": view, "componentType": 5126, "count": len(pos), "type": "VEC3", "min": lo, "max": hi})
        attributes["POSITION"] = len(accessors) - 1
        if part.normals:
            view = add(b"".join(struct.pack("<3f", *n) for n in part.normals), 34962)
            accessors.append({"bufferView": view, "componentType": 5126, "count": len(part.normals), "type": "VEC3"})
            attributes["NORMAL"] = len(accessors) - 1
        if part.uvs:
            # glTF's v runs down the image, Unity's and OBJ's up.
            view = add(b"".join(struct.pack("<2f", u[0], 1.0 - u[1]) for u in part.uvs), 34962)
            accessors.append({"bufferView": view, "componentType": 5126, "count": len(part.uvs), "type": "VEC2"})
            attributes["TEXCOORD_0"] = len(accessors) - 1
        for tris, mat in zip(part.triangles, part.materials):
            if not tris:
                continue
            view = add(struct.pack("<%dI" % len(tris), *tris), 34963)
            accessors.append({"bufferView": view, "componentType": 5125, "count": len(tris), "type": "SCALAR"})
            primitives.append({"attributes": attributes, "indices": len(accessors) - 1, "material": mat})
    gltf: dict[str, Any] = {
        "asset": {"version": "2.0", "generator": "tools/tts_import.py"},
        "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"name": base, "mesh": 0}],
        "meshes": [{"name": base, "primitives": primitives}], "materials": materials,
        "buffers": [{"byteLength": len(blob)}], "bufferViews": buffer_views, "accessors": accessors,
    }
    if extensions:
        gltf["extensionsUsed"] = sorted(extensions)
    if images:
        gltf["images"] = images
        gltf["textures"] = textures
    text = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    text += b" " * ((4 - len(text) % 4) % 4)
    while len(blob) % 4:
        blob.append(0)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(text) + 8 + len(blob)))
        f.write(struct.pack("<II", len(text), 0x4E4F534A))
        f.write(text)
        f.write(struct.pack("<II", len(blob), 0x004E4942))
        f.write(bytes(blob))
    return written


# ---------------------------------------------------------------- Godot text

def num(v: float) -> str:
    """A number as Godot's scene files write it."""
    v = round(float(v), 6)
    if v == 0:
        return "0"
    text = ("%.6f" % v).rstrip("0").rstrip(".")
    return text


def transform3d(basis: Mat, origin: Vec) -> str:
    values = [basis[i][j] for i in range(3) for j in range(3)] + list(origin)
    return "Transform3D(%s)" % ", ".join(num(v) for v in values)


def gd_string(text: str) -> str:
    return json.dumps(text, ensure_ascii=False)


def node_name(text: str) -> str:
    return re.sub(r"[.:@/\"%]", "_", text).strip() or "Node"


def kit_scene(kit_id: str, name: str, size: Vec, auto: bool) -> str:
    """The kit piece's scene: the .glb as Visual, and its starting collision box."""
    folder = "res://%s/%s" % (KIT_ROOT, kit_id)
    lines = [
        "[gd_scene format=3]",
        "",
        '[ext_resource type="PackedScene" path="%s/%s.glb" id="1_glb"]' % (folder, kit_id),
        '[ext_resource type="Script" path="res://addons/tc_map_editor/block_box.gd" id="2_box"]',
        "",
        '[node name="%s" type="Node3D"]' % node_name("".join(w.capitalize() for w in kit_id.split("_"))),
        "metadata/kit_name = %s" % gd_string(name),
        "",
        '[node name="Visual" parent="." instance=ExtResource("1_glb")]',
        "",
        '[node name="%s" type="Node3D" parent="."]' % ("AutoBox" if auto else "Box"),
        'script = ExtResource("2_box")',
        "size = Vector3(%s, %s, %s)" % (num(size[0]), num(size[1]), num(size[2])),
    ]
    if auto:
        lines.append("auto = true")
    return "\n".join(lines) + "\n"


def kit_box_size(size: Vec) -> Vec:
    return (max(_r(size[0]), 0.05), max(_r(size[1]), 0.05), max(_r(size[2]), 0.05))


def kit_json(kit_id: str, name: str, size: Vec, auto: bool) -> dict[str, Any]:
    s = kit_box_size(size)
    block: dict[str, Any] = {"name": "AutoBox" if auto else "Box", "center": [0.0, 0.0], "size": list(s)}
    if auto:
        block["auto"] = True
    return {"format": 1, "id": kit_id, "name": name, "blocks": [block]}


def readable(data: dict[str, Any]) -> str:
    """JSON with one piece or block per line (as the map editor writes it)."""
    lines = []
    keys = list(data.keys())
    for k, key in enumerate(keys):
        value = data[key]
        comma = "," if k < len(keys) - 1 else ""
        if isinstance(value, list) and value and isinstance(value[0], dict):
            items = ",\n".join("\t\t" + json.dumps(item, separators=(",", ":"), ensure_ascii=False) for item in value)
            lines.append("\t%s: [\n%s\n\t]%s" % (json.dumps(key), items, comma))
        else:
            lines.append("\t%s: %s%s" % (json.dumps(key), json.dumps(value, separators=(",", ":"), ensure_ascii=False), comma))
    return "{\n%s\n}\n" % "\n".join(lines)


# ---------------------------------------------------------------- the import

@dataclass
class Report:
    map_id: str
    save: str
    ground_y: float = 0.0
    kits: list[Asset] = field(default_factory=list)
    counts: Counter = field(default_factory=Counter)
    primitives: Counter = field(default_factory=Counter)
    skipped: Counter = field(default_factory=Counter)
    checks: list[str] = field(default_factory=list)
    tilted: list[str] = field(default_factory=list)
    failed: list[str] = field(default_factory=list)
    lowered: list[str] = field(default_factory=list)

    def text(self) -> str:
        out = ["TTS import report: %s (from %s)" % (self.map_id, os.path.basename(self.save)),
               "Table level: TTS y = %s" % num(self.ground_y), ""]
        total = sum(self.counts.values())
        out.append("Kit pieces placed: %d, from %d kit pieces (%d new)" % (total, len(self.kits), sum(1 for a in self.kits if a.new)))
        for asset in sorted(self.kits, key=lambda a: (-self.counts[a.kit_id], a.kit_id)):
            nick = asset.nicknames.most_common(1)[0][0] if asset.nicknames else ""
            out.append("  %4d  %-40s %s%s" % (self.counts[asset.kit_id], asset.kit_id, asset.name,
                                              "  (nickname \"%s\")" % nick if nick else ""))
        out.append("")
        out.append("Primitives as blockout blocks: %d" % sum(self.primitives.values()))
        for kind, n in sorted(self.primitives.items()):
            out.append("  %4d  %s" % (n, kind))
        out.append("")
        out.append("Skipped: %d" % sum(self.skipped.values()))
        for kind, n in sorted(self.skipped.items(), key=lambda x: (-x[1], x[0])):
            out.append("  %4d  %s" % (n, kind))
        for title, lines in (("Tilted more than %s° (the visual keeps the tilt, collision stays upright)" % num(TILT_LIMIT), self.tilted),
                             ("Below the table (collision cut at the tabletop)", self.lowered),
                             ("Check (imported, but have a look)", self.checks),
                             ("Failed to extract (left out)", self.failed)):
            out.append("")
            out.append("%s: %d" % (title, len(lines)))
            out.extend("  " + line for line in lines)
        return "\n".join(out) + "\n"


class Importer:
    def __init__(self, save_path: str, project: str, map_id: str, map_name: str = "",
                 table: tuple[float, float] = (48.0, 48.0), ground_y: Optional[float] = None,
                 ground: str = "brown_mud_02", extractor: Any = None,
                 glb_writer: Callable[[str, Extracted, Vec], list[str]] = write_glb, refresh_visuals: bool = False) -> None:
        self.refresh_visuals = refresh_visuals
        self.save_path = save_path
        self.project = project
        self.map_id = map_id
        self.map_name = map_name or map_id.replace("_", " ").title()
        self.table = table
        self.ground_y = ground_y
        self.ground = ground
        self.extractor = extractor
        self.glb_writer = glb_writer
        self.report = Report(map_id, save_path)

    def run(self) -> dict[str, Any]:
        with open(self.save_path, "r", encoding="utf-8") as f:
            save = json.load(f)
        items = walk(save.get("ObjectStates", []))
        assets: dict[str, Asset] = {}
        kit_items: list[tuple[Item, Asset]] = []
        prim_items: list[Item] = []
        for item in items:
            kind = self.classify(item)
            if kind is not None:
                self.report.skipped[kind] += 1
                continue
            if item.name in PRIMITIVES:
                prim_items.append(item)
                continue
            if item.name == "Custom_Assetbundle":
                bundle = item.data.get("CustomAssetbundle", {})
                url = str(bundle.get("AssetbundleURL", ""))
                asset = assets.setdefault("bundle " + url, Asset("bundle", url))
                if bundle.get("AssetbundleSecondaryURL"):
                    asset.secondary[str(bundle["AssetbundleSecondaryURL"])] += 1
                figurine = int(bundle.get("TypeIndex", 0)) == FIGURINE_TYPE
            elif item.name.startswith("Custom_Model"):
                mesh = item.data.get("CustomMesh", {})
                url = str(mesh.get("MeshURL", ""))
                asset = assets.setdefault("model " + url, Asset("model", url))
                asset.diffuses[str(mesh.get("DiffuseURL", ""))] += 1
                figurine = int(mesh.get("TypeIndex", 0)) == FIGURINE_TYPE
            else:
                self.report.skipped["other object (%s)" % item.name] += 1
                continue
            if url == "":
                self.report.skipped["%s with no URL" % item.name] += 1
                continue
            if item.nickname:
                asset.nicknames[item.nickname] += 1
            colour = item.data.get("ColorDiffuse", {})
            asset.colours[(round(float(colour.get("r", 1)), 3), round(float(colour.get("g", 1)), 3), round(float(colour.get("b", 1)), 3))] += 1
            asset.figurine = asset.figurine or figurine
            kit_items.append((item, asset))

        self.prepare_kits(list(assets.values()))
        placed: list[tuple[Item, Asset]] = []
        for item, asset in kit_items:
            if asset.failed:
                continue
            if asset.has_light:
                self.report.skipped["light or range-marker sphere"] += 1
                continue
            placed.append((item, asset))
        if self.ground_y is None:
            self.ground_y = self.find_ground(placed, prim_items)
        self.report.ground_y = self.ground_y

        pieces: list[dict[str, Any]] = []
        scene_pieces: list[tuple[str, str, Placement]] = []
        names: Counter = Counter()
        for item, asset in placed:
            p = place(item.world, self.table, self.ground_y, asset.anchor)
            if abs(p.at[1]) < SETTLE:
                p.at = (p.at[0], 0.0, p.at[2])  # resting on the table, give or take TTS's crumbs
            low, high = vertical_range(item.world, asset.anchor, asset.size)
            if high <= self.ground_y + FLUSH:
                self.report.skipped["below the tabletop (part of the TTS table)"] += 1
                continue
            if not self.on_table(p.at, max(asset.size[0] * abs(p.scale[0]), asset.size[2] * abs(p.scale[2]))):
                self.report.skipped["outside the table"] += 1
                continue
            names[asset.kit_id] += 1
            asset.tallest = max(asset.tallest, high - max(low, self.ground_y))
            label = "%s_%03d" % (asset.kit_id, names[asset.kit_id])
            if p.tilt is not None:
                self.report.tilted.append("%s (%s): tilt %s° about x, %s° about z" % (label, item.path, num(p.tilt[0]), num(p.tilt[1])))
            if p.at[1] < -0.1:
                self.report.lowered.append("%s (%s): its underside is %s\" below the table" % (label, item.path, num(-p.at[1])))
            if names[asset.kit_id] == 1:
                for note in asset.notes:
                    self.report.checks.append("%s: %s" % (asset.kit_id, note))
            if asset.figurine and names[asset.kit_id] == 1:
                self.report.checks.append("%s: TTS marks it as a figurine; it is imported as terrain" % asset.kit_id)
            self.report.counts[asset.kit_id] += 1
            entry: dict[str, Any] = {"name": label, "kit": asset.kit_id, "at": list(p.at)}
            if p.turn != 0:
                entry["turn"] = p.turn
            if any(abs(s - 1.0) > 1e-4 for s in p.scale):
                uniform = abs(p.scale[0] - p.scale[1]) < 1e-4 and abs(p.scale[0] - p.scale[2]) < 1e-4
                entry["scale"] = p.scale[0] if uniform else list(p.scale)
            if p.tilt is not None:
                entry["tilt"] = list(p.tilt)
            pieces.append(entry)
            scene_pieces.append((label, asset.kit_id, p))

        blocks: list[dict[str, Any]] = []
        scene_blocks: list[tuple[dict[str, Any], tuple[float, float, float, float]]] = []
        for item in prim_items:
            result = self.block_of(item, len(blocks) + 1)
            if result is None:
                continue
            blocks.append(result[0])
            scene_blocks.append(result)
            self.report.primitives[item.name] += 1

        data: dict[str, Any] = {"format": 1, "name": self.map_name, "table": {"width": self.table[0], "depth": self.table[1]},
                                "ground": self.ground, "pieces": pieces, "blocks": blocks,
                                "notes": "Imported from Tabletop Simulator (%s) by tools/tts_import.py." % os.path.basename(self.save_path)}
        for asset in assets.values():
            if not asset.failed and not asset.has_light and self.report.counts[asset.kit_id] > 0:
                self.write_kit_files(asset)
        self.write_map(data, scene_pieces, scene_blocks)
        self.report.kits = [a for a in assets.values() if self.report.counts[a.kit_id] > 0]
        for asset in assets.values():
            if asset.failed:
                self.report.failed.append("%s %s: %s" % (asset.kind, asset.url, asset.failed))
        return data

    # Sorting objects ------------------------------------------------------
    def classify(self, item: Item) -> Optional[str]:
        """The kind it is skipped as, or None to import it."""
        if item.name in SKIPPED_NAMES:
            return SKIPPED_NAMES[item.name]
        if item.name.startswith(("Die_", "Chip_", "Chess_", "Checker_", "Go_", "Piecepack_", "Figurine_", "PlayerPawn", "Quarter", "Domino", "Mahjong")):
            return "die, chip or game piece (%s)" % item.name.split("_")[0]
        if TOKEN_NICKNAME.search(item.nickname):
            return "token or marker (nickname \"%s\")" % item.nickname
        if SPHERE_NICKNAME.search(item.nickname):
            return "light or range-marker sphere"
        return None

    def on_table(self, at: Vec, reach: float) -> bool:
        margin = max(reach / 2.0, 1.0)
        return -margin <= at[0] <= self.table[0] + margin and -margin <= at[2] <= self.table[1] + margin

    # Kit pieces -----------------------------------------------------------
    def kit_folder(self, kit_id: str) -> str:
        return os.path.join(self.project, KIT_ROOT, kit_id)

    def existing_kits(self) -> dict[str, tuple[str, dict[str, Any]]]:
        """Source key -> (kit id, tts_source.json data) of every TTS kit piece already made."""
        result: dict[str, tuple[str, dict[str, Any]]] = {}
        root = os.path.join(self.project, KIT_ROOT)
        if not os.path.isdir(root):
            return result
        for name in sorted(os.listdir(root)):
            path = os.path.join(root, name, SOURCE_FILE)
            if os.path.isfile(path):
                with open(path, "r", encoding="utf-8") as f:
                    source = json.load(f)
                result["%s %s" % (source.get("kind"), source.get("url"))] = (name, source)
        return result

    def prepare_kits(self, assets: list[Asset]) -> None:
        existing = self.existing_kits()
        taken = {kit_id for kit_id, _ in existing.values()}
        root = os.path.join(self.project, KIT_ROOT)
        if os.path.isdir(root):
            taken |= set(os.listdir(root))
        for asset in sorted(assets, key=lambda a: (a.kind, a.url)):
            if asset.diffuses:
                asset.diffuse = asset.diffuses.most_common(1)[0][0]
            key = "%s %s" % (asset.kind, asset.url)
            if key in existing:
                kit_id, source = existing[key]
                asset.kit_id = kit_id
                asset.name = str(source.get("name", kit_id))
                asset.anchor = tuple(source.get("anchor", (0, 0, 0)))  # type: ignore[assignment]
                asset.size = tuple(source.get("size", (0, 0, 0)))  # type: ignore[assignment]
                asset.has_light = bool(source.get("has_light", False))
                asset.notes = list(source.get("notes", []))
                if self.refresh_visuals and not asset.has_light:
                    self.make_kit(asset, refresh=True)
                continue
            asset.kit_id = self.new_id(asset, taken)
            taken.add(asset.kit_id)
            self.make_kit(asset)

    def new_id(self, asset: Asset, taken: set[str]) -> str:
        nick = slug(asset.nicknames.most_common(1)[0][0]) if asset.nicknames else ""
        base = "tts_" + (nick if nick else asset.key())
        if base in taken:
            base = "%s_%s" % (base, asset.key()[:6])
        kit_id = base
        n = 2
        while kit_id in taken:
            kit_id = "%s_%d" % (base, n)
            n += 1
        return kit_id

    def make_kit(self, asset: Asset, refresh: bool = False) -> None:
        """Extracts the asset and writes its .glb, textures and tts_source.json.
        `refresh`: an existing kit piece; only its visual files are rewritten
        (its origin and size stay, its scene and kit.json are never touched)."""
        if self.extractor is None:
            asset.failed = "no TTS cache given"
            return
        try:
            extracted = self.extractor.extract(asset)
        except ExtractError as error:
            asset.failed = str(error)
            return
        except Exception as error:  # a bundle UnityPy cannot read
            asset.failed = "%s: %s" % (type(error).__name__, error)
            return
        if not refresh:
            lo, hi = extracted.bounds()
            asset.anchor = (_r((lo[0] + hi[0]) / 2.0), _r(lo[1]), _r((lo[2] + hi[2]) / 2.0))
            asset.size = (_r(hi[0] - lo[0]), _r(hi[1] - lo[1]), _r(hi[2] - lo[2]))
            nick = asset.nicknames.most_common(1)[0][0] if asset.nicknames else ""
            asset.name = nick or extracted.name or asset.kit_id
            asset.new = True
        asset.has_light = extracted.has_light
        asset.notes = list(extracted.notes)
        folder = self.kit_folder(asset.kit_id)
        os.makedirs(folder, exist_ok=True)
        source = {"kind": asset.kind, "url": asset.url, "diffuse": asset.diffuse, "name": asset.name,
                  "mesh_name": extracted.name, "notes": asset.notes, "anchor": list(asset.anchor), "size": list(asset.size), "has_light": asset.has_light,
                  "note": "Made by tools/tts_import.py. anchor: the mesh point (Godot axes, TTS units) that is the kit origin."}
        with open(os.path.join(folder, SOURCE_FILE), "w", encoding="utf-8") as f:
            json.dump(source, f, indent="\t")
        if asset.has_light:
            return  # a light or marker sphere: never placed, no kit scene
        self.glb_writer(os.path.join(folder, asset.kit_id + ".glb"), extracted, asset.anchor)
        for mat in extracted.materials:
            if mat.water is not None:
                write_water(folder, asset.kit_id, mat.name, mat.water)

    def write_kit_files(self, asset: Asset) -> None:
        """The kit scene and kit.json of a kit piece that has none yet. Its box
        is "auto" unless every placement of it here is flat (a floor tile;
        a plank stood on its edge is not flat)."""
        folder = self.kit_folder(asset.kit_id)
        if not os.path.isdir(folder):
            return
        auto = asset.tallest >= FLAT_HEIGHT
        scene = os.path.join(folder, asset.kit_id + ".tscn")
        if not os.path.exists(scene):
            with open(scene, "w", encoding="utf-8") as f:
                f.write(kit_scene(asset.kit_id, asset.name, kit_box_size(asset.size), auto))
        kit = os.path.join(folder, "kit.json")
        if not os.path.exists(kit):
            with open(kit, "w", encoding="utf-8") as f:
                f.write(readable(kit_json(asset.kit_id, asset.name, asset.size, auto)))

    # The table ------------------------------------------------------------
    def find_ground(self, placed: list[tuple[Item, Asset]], prims: list[Item]) -> float:
        """The TTS height of the tabletop: the highest level at which the
        tops of pieces that are not flat cover nine tenths of the table
        (sampled on a 1" grid; a TTS map is often built on a slab of tiles
        with trenches cut into raised ground above it, and flat floor tiles
        lie on the slab); failing that, the underside level with the most
        footprint area (an unfinished map on a ground mat)."""
        boxes: list[tuple[float, float, float, float, float]] = []  # x0, z0, x1, z1 (Godot, table-centred), top
        bottoms: Counter = Counter()
        for item, asset in placed:
            lo, hi = vertical_range(item.world, asset.anchor, asset.size)
            box = self._footprint(item.world, asset.anchor, asset.size)
            bottoms[round(lo, 2)] += (box[2] - box[0]) * (box[3] - box[1])
            if hi - lo >= FLAT_HEIGHT:
                boxes.append(box + (hi,))
        for item in prims:
            size = PRIMITIVES[item.name]
            lo, hi = vertical_range(item.world, (0.0, -size[1] / 2.0, 0.0), size)
            box = self._footprint(item.world, (0.0, -size[1] / 2.0, 0.0), size)
            bottoms[round(lo, 2)] += (box[2] - box[0]) * (box[3] - box[1])
            if hi - lo >= FLAT_HEIGHT:
                boxes.append(box + (hi,))
        cells = [(x + 0.5 - self.table[0] / 2.0, z + 0.5 - self.table[1] / 2.0)
                 for x in range(int(self.table[0])) for z in range(int(self.table[1]))]
        levels = sorted({round(b[4], 2) for b in boxes}, reverse=True)
        for level in levels:
            near = [b for b in boxes if abs(b[4] - level) <= 0.03]
            covered = sum(1 for (cx, cz) in cells if any(b[0] <= cx <= b[2] and b[1] <= cz <= b[3] for b in near))
            if covered >= 0.9 * len(cells):
                tops = sorted(b[4] for b in near)
                return _r(round(tops[len(tops) // 2], 2))
        return _r(bottoms.most_common(1)[0][0]) if bottoms else 0.0

    @staticmethod
    def _footprint(world: Affine, anchor: Vec, size: Vec) -> tuple[float, float, float, float]:
        g = world.godot()
        xs, zs = [], []
        for x in (-size[0] / 2.0, size[0] / 2.0):
            for z in (-size[2] / 2.0, size[2] / 2.0):
                p = g.apply((anchor[0] + x, anchor[1], anchor[2] + z))
                xs.append(p[0])
                zs.append(p[2])
        return min(xs), min(zs), max(xs), max(zs)

    def block_of(self, item: Item, n: int) -> Optional[tuple[dict[str, Any], tuple[float, float, float, float]]]:
        size0 = PRIMITIVES[item.name]
        p = place(item.world, self.table, self.ground_y or 0.0)
        size = (abs(p.scale[0]) * size0[0], abs(p.scale[1]) * size0[1], abs(p.scale[2]) * size0[2])
        colour = item.data.get("ColorDiffuse", {})
        rgba = (float(colour.get("r", 1)), float(colour.get("g", 1)), float(colour.get("b", 1)), float(colour.get("a", 1)))
        label = "Block_%03d" % n + ("_invisible" if rgba[3] < 0.05 else "")
        if p.tilt_seen > TILT_LIMIT:
            self.report.tilted.append("%s (%s): a block, straightened (it was tilted %s°)" % (label, item.path, num(p.tilt_seen)))
        base = p.at[1] - size[1] / 2.0
        top = base + size[1]
        if top <= FLUSH:
            self.report.skipped["below the tabletop (part of the TTS table)"] += 1
            return None
        if base < -0.01:
            self.report.lowered.append("%s (%s): cut at the tabletop (its underside was %s\" below)" % (label, item.path, num(-base)))
        base = max(base, 0.0)
        if not self.on_table(p.at, max(size[0], size[2])):
            self.report.skipped["outside the table"] += 1
            return None
        if rgba[3] < 0.05:
            self.report.checks.append("%s: invisible in TTS (colour alpha 0); the game draws it as a block" % label)
        entry: dict[str, Any] = {"name": label, "center": [p.at[0], p.at[2]],
                                 "size": [_r(size[0]), _r(top - base), _r(size[2])]}
        if base != 0:
            entry["base"] = _r(base)
        if p.turn != 0:
            entry["turn"] = p.turn
        return entry, rgba

    # Output ---------------------------------------------------------------
    def write_map(self, data: dict[str, Any], pieces: list[tuple[str, str, Placement]],
                  blocks: list[tuple[dict[str, Any], tuple[float, float, float, float]]]) -> None:
        folder = os.path.join(self.project, MAP_FOLDER)
        os.makedirs(folder, exist_ok=True)
        with open(os.path.join(folder, self.map_id + ".json"), "w", encoding="utf-8") as f:
            f.write(readable(data))
        with open(os.path.join(folder, self.map_id + ".tscn"), "w", encoding="utf-8") as f:
            f.write(self.map_scene(data, pieces, blocks))

    def write_report(self) -> str:
        path = os.path.join(self.project, MAP_FOLDER, self.map_id + "_import_report.txt")
        text = self.report.text()
        with open(path, "w", encoding="utf-8") as f:
            f.write(text)
        return text

    def map_scene(self, data: dict[str, Any], pieces: list[tuple[str, str, Placement]],
                  blocks: list[tuple[dict[str, Any], tuple[float, float, float, float]]]) -> str:
        lines = [
            "[gd_scene format=3]",
            "",
            '[ext_resource type="Script" path="res://addons/tc_map_editor/map_root.gd" id="1_root"]',
            '[ext_resource type="Script" path="res://addons/tc_map_editor/kit_instance.gd" id="2_kit"]',
            '[ext_resource type="Script" path="res://addons/tc_map_editor/block_box.gd" id="3_box"]',
            "",
            '[node name="%s" type="Node3D"]' % node_name("".join(w.capitalize() for w in self.map_id.split("_"))),
            'script = ExtResource("1_root")',
            "map_id = %s" % gd_string(self.map_id),
            "map_name = %s" % gd_string(self.map_name),
            "table_width = %s" % num(self.table[0]),
            "table_depth = %s" % num(self.table[1]),
            "ground = %s" % gd_string(self.ground),
            "notes = %s" % gd_string(data.get("notes", "")),
            "",
            '[node name="Pieces" type="Node3D" parent="."]',
            "",
        ]
        for label, kit_id, p in pieces:
            lines += [
                '[node name="%s" type="Node3D" parent="Pieces"]' % node_name(label),
                "transform = %s" % transform3d(p.basis(), p.at),
                'script = ExtResource("2_kit")',
                "kit_id = %s" % gd_string(kit_id),
            ]
            if p.tilt is not None:
                lines.append("keep_tilt = true")
            lines.append("")
        lines += ['[node name="Blocks" type="Node3D" parent="."]', ""]
        for entry, rgba in blocks:
            turn = float(entry.get("turn", 0.0))
            origin = (entry["center"][0], float(entry.get("base", 0.0)), entry["center"][1])
            lines += [
                '[node name="%s" type="Node3D" parent="Blocks"]' % node_name(entry["name"]),
                "transform = %s" % transform3d(rot_y(turn), origin),
                'script = ExtResource("3_box")',
                "size = Vector3(%s, %s, %s)" % tuple(num(v) for v in entry["size"]),
                "colour = Color(%s, %s, %s, %s)" % tuple(num(v) for v in rgba),
                "",
            ]
        return "\n".join(lines)


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Import a Tabletop Simulator save as a map (brief 017).")
    parser.add_argument("save", help="the TTS save (.json)")
    parser.add_argument("mods", help="TTS's Mods folder (holds Assetbundles, Models, Images)")
    parser.add_argument("map_id", help="the map's id and file name, e.g. relic_hunt")
    parser.add_argument("--name", default="", help="the map's display name")
    parser.add_argument("--table", default="48x48", help="table size in inches, WIDTHxDEPTH (centred on the TTS origin)")
    parser.add_argument("--ground-y", type=float, default=None, help="TTS height of the tabletop (default: found from the pieces)")
    parser.add_argument("--ground", default="brown_mud_02", help="ground texture (a folder of assets/textures/ground/, or plain)")
    parser.add_argument("--refresh-visuals", action="store_true",
                        help="re-extract the models and textures of kit pieces made before (their scene and kit.json stay)")
    parser.add_argument("--project", default=os.path.dirname(os.path.dirname(os.path.abspath(__file__))), help="the repository root")
    args = parser.parse_args(argv)
    if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", args.map_id):
        parser.error("map_id must be letters, digits and underscores")
    width, depth = (float(v) for v in args.table.lower().split("x"))
    importer = Importer(args.save, args.project, args.map_id, args.name, (width, depth), args.ground_y, args.ground,
                        CacheExtractor(args.mods), refresh_visuals=args.refresh_visuals)
    importer.run()
    print(importer.write_report())
    print("Wrote %s/%s.json and .tscn" % (MAP_FOLDER, args.map_id))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
