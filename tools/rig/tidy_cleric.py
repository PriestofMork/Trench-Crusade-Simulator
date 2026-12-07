"""Follow-up to brief 020d: tidy the Trench-Cleric's old-style rig onto the
standard (UE5 Mannequin) bone names, in a copy.

    blender -b --python tools/rig/tidy_cleric.py -- <in.glb> <out.blend>

Never writes the input. In the loaded copy it
- deletes the stray Icosphere;
- renames the bones it keeps to the standard names (RENAME), moves the
  weights of the helper bones into their neighbours and deletes them (MERGE:
  the extra shoulder segments, the hip offsets, the cross on the back, which
  then rides rigidly on the chest);
- re-parents into the standard hierarchy and points every bone at its child
  (hands along the fist, a fixed length);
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
from mathutils import Vector
from mathutils.kdtree import KDTree

RENAME = {
    "Bone.017": "pelvis", "Bone": "spine_01", "Bone.022": "spine_05",
    "Bone.001": "clavicle_r", "Bone.002": "upperarm_r", "Bone.003": "lowerarm_r", "Bone.004": "hand_r",
    "Bone.005": "clavicle_l", "Bone.006": "upperarm_l", "Bone.007": "lowerarm_l", "Bone.008": "hand_l",
    "Bone.019": "thigh_l", "Bone.021": "thigh_r",
}
MERGE = {
    "Bone.014": "clavicle_r", "Bone.015": "clavicle_r", "Bone.016": "upperarm_r",
    "Bone.018": "pelvis", "Bone.020": "pelvis",
    "Bone.009": "spine_05", "Bone.010": "spine_05", "Bone.011": "spine_05", "Bone.012": "spine_05", "Bone.013": "spine_05",
}
PARENTS = {
    "pelvis": None, "spine_01": "pelvis", "spine_05": "spine_01",
    "clavicle_r": "spine_05", "upperarm_r": "clavicle_r", "lowerarm_r": "upperarm_r", "hand_r": "lowerarm_r",
    "clavicle_l": "spine_05", "upperarm_l": "clavicle_l", "lowerarm_l": "upperarm_l", "hand_l": "lowerarm_l",
    "thigh_l": "pelvis", "thigh_r": "pelvis",
}
LOOSE = "neutral_bone"
## Loose kit near these rides the pelvis instead.
TO_PELVIS = {"thigh_l", "thigh_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r"}
HAND_LENGTH = 0.08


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

    # Weights first: merge, then rename the groups with their bones.
    for mesh in meshes:
        groups = mesh.vertex_groups
        for old, new in RENAME.items():
            if old in groups:
                groups[old].name = new
        for old, new in MERGE.items():
            if old not in groups:
                continue
            target = groups.get(new) or groups.new(name=new)
            index = groups[old].index
            for v in mesh.data.vertices:
                for g in v.groups:
                    if g.group == index and g.weight > 0.0:
                        target.add([v.index], g.weight, "ADD")
            groups.remove(groups[old])

    # Bones: rename, delete merged ones and the loose one, re-parent, aim.
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    bones = armature.data.edit_bones
    for old, new in RENAME.items():
        bones[old].name = new
    for name in list(MERGE) + [LOOSE]:
        if name in bones:
            bones.remove(bones[name])
    for name, parent in PARENTS.items():
        bones[name].use_connect = False
        bones[name].parent = bones[parent] if parent else None
    to_local = armature.matrix_world.inverted()
    world = armature.matrix_world
    head = {b.name: world @ b.head for b in bones}
    aims = {
        "pelvis": head["pelvis"] + Vector((0, 0, 0.07)), "spine_01": head["spine_05"],
        "spine_05": Vector((head["spine_05"].x, head["spine_05"].y, 0.95)),
        "clavicle_r": head["upperarm_r"], "upperarm_r": head["lowerarm_r"], "lowerarm_r": head["hand_r"],
        "clavicle_l": head["upperarm_l"], "upperarm_l": head["lowerarm_l"], "lowerarm_l": head["hand_l"],
    }
    for name, tail in aims.items():
        bones[name].tail = to_local @ tail
    for side in ("l", "r"):
        hand = "hand_" + side
        centre = fist_centre(meshes, hand)
        direction = (centre - head[hand]).normalized()
        bones[hand].tail = to_local @ (head[hand] + direction * HAND_LENGTH)
    bpy.ops.object.mode_set(mode="OBJECT")

    for mesh in meshes:
        attach_loose(mesh)

    bpy.ops.wm.save_as_mainfile(filepath=out, copy=True)
    print("tidy_cleric: wrote %s (%d bones)" % (out, len(armature.data.bones)))


def fist_centre(meshes: list, group: str) -> Vector:
    total, count = Vector(), 0
    for mesh in meshes:
        if group not in mesh.vertex_groups:
            continue
        index = mesh.vertex_groups[group].index
        for v in mesh.data.vertices:
            if any(g.group == index and g.weight > 0.5 for g in v.groups):
                total += mesh.matrix_world @ v.co
                count += 1
    return total / max(count, 1)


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
