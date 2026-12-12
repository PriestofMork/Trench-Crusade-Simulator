"""Follow-up to brief 020d: free the Yeoman's coat tail from his left hand,
in a copy.

    blender -b --python tools/rig/tidy_yeoman.py -- <in.glb> <out.blend>

The sculpt holds the coat tail in the left fist, so the tail is weighted to
the left hand and fingers and swings up with the hand into every weapon grip
(owner feedback). Never writes the input. In the loaded copy it
- finds the coat tail: each loose island most of whose hand-weighted
  vertices lie below the hand and beyond the fingertips;
- gives each of its vertices the weights of the nearest vertex outside those
  islands that the left hand does not move (the coat around it: the pelvis
  and thighs);
- saves the copy as <out.blend>, ready for export_rig.py.
"""

import sys

import bmesh
import bpy
from mathutils.kdtree import KDTree

FINGERS = ("thumb", "index", "middle", "ring", "pinky")
## How far past the fingertips (a share of their reach) a vertex counts as
## beyond the hand.
BEYOND = 1.2


def args() -> list[str]:
    return sys.argv[sys.argv.index("--") + 1:]


def left_hand_bones(armature: bpy.types.Object) -> list[str]:
    return [b.name for b in armature.data.bones
            if b.name == "hand_l" or (b.name.endswith("_l") and any(f in b.name for f in FINGERS))]


def islands(mesh: bpy.types.Object) -> list[int]:
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    bm.verts.ensure_lookup_table()
    island = [-1] * len(bm.verts)
    count = 0
    for v in bm.verts:
        if island[v.index] != -1:
            continue
        island[v.index] = count
        stack = [v]
        while stack:
            x = stack.pop()
            for e in x.link_edges:
                o = e.other_vert(x)
                if island[o.index] == -1:
                    island[o.index] = count
                    stack.append(o)
        count += 1
    bm.free()
    return island


def main() -> None:
    src, out = args()[:2]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    armature = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    hand_bones = left_hand_bones(armature)
    bones = armature.data.bones
    hand = armature.matrix_world @ bones["hand_l"].head_local
    reach = max(((armature.matrix_world @ bones[n].tail_local) - hand).length for n in hand_bones)
    for mesh in [o for o in bpy.data.objects if o.type == "MESH" and any(m.type == "ARMATURE" for m in o.modifiers)]:
        names = {g.index: g.name for g in mesh.vertex_groups}
        island = islands(mesh)
        held: dict[int, int] = {}
        tail: dict[int, int] = {}
        for v in mesh.data.vertices:
            if sum(g.weight for g in v.groups if names.get(g.group) in hand_bones) <= 0.01:
                continue
            held[island[v.index]] = held.get(island[v.index], 0) + 1
            p = mesh.matrix_world @ v.co
            if (p - hand).length > reach * BEYOND and p.z < hand.z:
                tail[island[v.index]] = tail.get(island[v.index], 0) + 1
        coat = {i for i, n in tail.items() if n * 2 > held[i]}
        if not coat:
            continue
        # The donors: every vertex outside the tail the left hand does not move.
        tree = KDTree(len(mesh.data.vertices))
        donors = 0
        for v in mesh.data.vertices:
            if island[v.index] in coat:
                continue
            if any(names.get(g.group) in hand_bones and g.weight > 0.0 for g in v.groups):
                continue
            tree.insert(v.co, v.index)
            donors += 1
        tree.balance()
        moved = 0
        for v in mesh.data.vertices:
            if island[v.index] not in coat:
                continue
            _co, donor, _d = tree.find(v.co)
            weights = [(g.group, g.weight) for g in mesh.data.vertices[donor].groups]
            for g in list(v.groups):
                mesh.vertex_groups[g.group].remove([v.index])
            for group, weight in weights:
                mesh.vertex_groups[group].add([v.index], weight, "REPLACE")
            moved += 1
        print("tidy_yeoman: %s: %d coat vertices in %d islands now follow the coat (%d donors)"
              % (mesh.name, moved, len(coat), donors))
    bpy.ops.wm.save_as_mainfile(filepath=out, copy=True)
    print("tidy_yeoman: wrote %s" % out)


main()
