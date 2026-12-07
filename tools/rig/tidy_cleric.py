"""Follow-up to brief 020d: tidy the Trench-Cleric's old-style rig onto the
standard (UE5 Mannequin) bone names, in a copy.

    blender -b --python tools/rig/tidy_cleric.py -- <in.glb> <out.blend>

Never writes the input. In the loaded copy it
- deletes the stray Icosphere;
- renames the bones that map onto the standard skeleton (RENAME); every
  other delivered bone (the extra shoulder segments, the hip offsets that
  carry the legs and tabard, the cross on the back) is kept as it is, under
  its own name: the retargeting leaves unmapped bones at rest;
- changes only the parents the standard hierarchy needs (PARENTS: the spine
  under the pelvis, the clavicles under the chest, so the arms follow it);
  heads, tails and rolls stay as delivered (glTF carries no tails);
- attaches the parts weighted only to `neutral_bone` (belt, pouches, holster,
  pauldron, chains): each loose island goes wholly to the bone most of its
  vertices are nearest to, a leg, forearm or hand counting as the pelvis
  (loose kit rides the body, not a limb); then deletes `neutral_bone`;
- saves the copy as <out.blend>, ready for export_rig.py.
"""

import sys
from collections import Counter

import bmesh
import bpy
from mathutils.kdtree import KDTree

RENAME = {
    "Bone.017": "pelvis", "Bone": "spine_01", "Bone.022": "spine_05",
    "Bone.001": "clavicle_r", "Bone.002": "upperarm_r", "Bone.003": "lowerarm_r", "Bone.004": "hand_r",
    "Bone.005": "clavicle_l", "Bone.006": "upperarm_l", "Bone.007": "lowerarm_l", "Bone.008": "hand_l",
    "Bone.019": "thigh_l", "Bone.021": "thigh_r",
}
PARENTS = {"spine_01": "pelvis", "clavicle_r": "spine_05", "clavicle_l": "spine_05"}
LOOSE = "neutral_bone"
## Loose kit near these rides the pelvis instead.
TO_PELVIS = {"thigh_l", "thigh_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r"}


def args() -> list[str]:
    return sys.argv[sys.argv.index("--") + 1:]


def main() -> None:
    src, out = args()[:2]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    for obj in list(bpy.data.objects):
        if obj.type == "MESH" and obj.name.startswith("Icosphere"):
            bpy.data.objects.remove(obj, do_unlink=True)
    armature = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    meshes = [o for o in bpy.data.objects if o.type == "MESH" and any(m.type == "ARMATURE" for m in o.modifiers)]

    # Weights: the groups follow their bones' new names.
    for mesh in meshes:
        groups = mesh.vertex_groups
        for old, new in RENAME.items():
            if old in groups:
                groups[old].name = new

    # Bones: rename, delete the loose one, re-parent where needed.
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    bones = armature.data.edit_bones
    for old, new in RENAME.items():
        bones[old].name = new
    bones.remove(bones[LOOSE])
    for name, parent in PARENTS.items():
        bones[name].use_connect = False
        bones[name].parent = bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")

    for mesh in meshes:
        attach_loose(mesh)

    bpy.ops.wm.save_as_mainfile(filepath=out, copy=True)
    print("tidy_cleric: wrote %s (%d bones)" % (out, len(armature.data.bones)))


def attach_loose(mesh) -> None:
    groups = mesh.vertex_groups
    if LOOSE not in groups:
        return
    loose = groups[LOOSE].index
    names = {g.index: g.name for g in groups}

    def dominant(v):
        return max(v.groups, key=lambda g: g.weight).group if v.groups else -1

    verts = mesh.data.vertices
    held = [v for v in verts if dominant(v) not in (-1, loose)]
    tree = KDTree(len(held))
    for i, v in enumerate(held):
        tree.insert(mesh.matrix_world @ v.co, i)
    tree.balance()
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    bm.verts.ensure_lookup_table()
    seen, summary = set(), Counter()
    for v in verts:
        if v.index in seen or dominant(v) != loose:
            continue
        island, stack = [], [v.index]
        seen.add(v.index)
        while stack:
            a = stack.pop()
            island.append(a)
            for e in bm.verts[a].link_edges:
                b = e.other_vert(bm.verts[a]).index
                if b not in seen and dominant(verts[b]) == loose:
                    seen.add(b)
                    stack.append(b)
        votes = Counter()
        for i in island:
            _, j, _ = tree.find(mesh.matrix_world @ verts[i].co)
            name = names[dominant(held[j])]
            votes["pelvis" if name in TO_PELVIS else name] += 1
        bone = votes.most_common(1)[0][0]
        groups[bone].add(island, 1.0, "REPLACE")
        summary[bone] += len(island)
    groups.remove(groups[LOOSE])
    bm.free()
    print("tidy_cleric: loose vertices attached:", dict(summary))


main()
