"""Brief 020d: the stance library, made on a rig in Blender.

    blender -b <rig.blend> --python tools/rig/make_stances.py -- <out_dir> [renders_dir]

Reads the rig (never saves it), clears its pose, and makes one action per
stance: a one-frame pose of every deforming bone. Each arm is set by where
its hand's grip socket should be (a point, the fist's pole from the little
finger to the index finger, and the knuckles' front), with a two-bone IK
solved here and an elbow hint; the hand is turned so its socket lies that
way. Writes <out_dir>/stances.blend (the poses, to refine by hand) and
<out_dir>/stances.glb (what the game reads, see export_stances.py).

Coordinates are the figure's, in Blender: feet at the origin, about 1 tall,
front -Y, right -X. The sockets of the rig's hands at rest are measured once
per rig (SOCKETS below, the Lieutenant's).
"""

import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import export_stances  # noqa: E402

# The hands' grip sockets at rest (figure space): point, pole, front.
SOCKETS = {
    "R": ((-0.262, 0.051, 0.552), (-0.35, -0.55, 0.75), None),
    "L": ((0.212, -0.21, 0.514), (-1.0, -0.3, 0.0), None),
}

FWD = Vector((0, -1, 0))
UP = Vector((0, 0, 1))
RIGHT = Vector((-1, 0, 0))


def v(*a):
    return Vector(a)


def n(a):
    return Vector(a).normalized()


# Per stance and hand: socket point, pole (little finger to index), front
# (knuckles), elbow hint. A hand left out keeps its rest pose.
STANCES = {
    "unarmed": {},
    "pistol": {
        "R": (v(-0.16, -0.17, 0.70), n((0.05, -0.15, 1)), n((0.1, -1, 0.05)), v(-0.40, 0.25, 0.55)),
    },
    "melee_1h": {
        "R": (v(-0.19, -0.13, 0.56), n((0.15, -0.55, 0.8)), n((0.1, -0.8, -0.55)), v(-0.40, 0.20, 0.55)),
    },
    "melee_1h_shield": {
        "R": (v(-0.19, -0.13, 0.56), n((0.15, -0.55, 0.8)), n((0.1, -0.8, -0.55)), v(-0.40, 0.20, 0.55)),
        "L": (v(0.10, -0.24, 0.60), n((-0.2, -0.3, 0.95)), n((-0.3, -0.95, 0)), v(0.40, 0.10, 0.45)),
    },
    "pistol_melee": {
        "R": (v(-0.19, -0.13, 0.56), n((0.15, -0.55, 0.8)), n((0.1, -0.8, -0.55)), v(-0.40, 0.20, 0.55)),
        "L": (v(0.13, -0.22, 0.66), n((-0.05, -0.15, 1)), n((-0.1, -1, 0.05)), v(0.40, 0.15, 0.5)),
    },
    "rifle": {
        "R": (v(-0.11, -0.05, 0.60), n((0.05, 0.25, 1)), n((0.2, -0.95, 0.22)), v(-0.40, 0.25, 0.50)),
        "L": (v(-0.05, -0.30, 0.66), n((-0.2, -0.95, 0.2)), n((0.0, -0.2, -1)), v(0.40, 0.05, 0.45)),
    },
    "heavy_hip": {
        "R": (v(-0.13, -0.02, 0.46), n((0.0, 0.2, 1)), n((0.1, -1, 0.05)), v(-0.40, 0.20, 0.50)),
        "L": (v(-0.10, -0.17, 0.53), n((-0.1, -1, 0.05)), n((0, 0, -1)), v(0.40, 0.05, 0.50)),
    },
    "two_handed": {
        "R": (v(-0.10, -0.15, 0.50), n((0.55, -0.35, 0.76)), n((0.3, -0.9, -0.3)), v(-0.40, 0.20, 0.50)),
        "L": (v(-0.00, -0.21, 0.61), n((0.55, -0.35, 0.76)), n((-0.3, -0.9, 0.3)), v(0.40, 0.10, 0.50)),
    },
}


def args():
    return sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def frame(pole, front):
    """A rotation: Y along the pole, Z toward the front."""
    y = Vector(pole).normalized()
    z = Vector(front) - y * y.dot(Vector(front))
    z.normalize()
    x = y.cross(z)
    return Matrix((x, y, z)).transposed()


def clear_pose(armature):
    armature.animation_data_clear()
    for pb in armature.pose.bones:
        for c in list(pb.constraints):
            pb.constraints.remove(c)
        pb.location = (0, 0, 0)
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.scale = (1, 1, 1)
    bpy.context.view_layer.update()


def set_world(armature, name, world):
    """Poses bone `name` so its matrix in the figure's space is `world`."""
    pb = armature.pose.bones[name]
    pb.matrix = armature.matrix_world.inverted() @ world
    bpy.context.view_layer.update()


def bone_world(armature, name):
    return armature.matrix_world @ armature.pose.bones[name].matrix


def aim(armature, name, head, tip):
    """Turns bone `name` (its head already at `head`) the least way so its
    tail points at `tip`."""
    m = bone_world(armature, name)
    cur = (m.to_3x3() @ Vector((0, 1, 0))).normalized()
    want = (tip - head).normalized()
    rot = cur.rotation_difference(want).to_matrix()
    world = Matrix.Translation(head) @ (rot @ m.to_3x3()).to_4x4()
    set_world(armature, name, world)


def socket_local(armature, side):
    """The socket in its hand bone's space, from the rest pose."""
    at, pole, front = SOCKETS[side]
    hand = bone_world(armature, "hand." + side)
    if front is None:
        front = hand.to_3x3() @ Vector((0, 1, 0))
    rot = frame(pole, front)
    world = Matrix.Translation(Vector(at)) @ rot.to_4x4()
    ortho = Matrix.Translation(hand.translation) @ hand.to_3x3().normalized().to_4x4()
    return ortho.inverted() @ world


def place_arm(armature, side, target, local):
    """Puts the hand's socket at `target` (point, pole, front, elbow hint)."""
    at, pole, front, hint = target
    want = Matrix.Translation(at) @ frame(pole, front).to_4x4()
    hand_want = want @ local.inverted()
    wrist = hand_want.translation
    upper = "upper_arm." + side
    fore = "forearm." + side
    shoulder = bone_world(armature, upper).translation
    elbow_rest = bone_world(armature, fore).translation
    a = (elbow_rest - shoulder).length
    b = (bone_world(armature, "hand." + side).translation - elbow_rest).length
    d_vec = wrist - shoulder
    d = min(d_vec.length, (a + b) * 0.999)
    u = d_vec.normalized()
    cos_a = max(-1.0, min(1.0, (a * a + d * d - b * b) / (2 * a * d)))
    side_dir = hint - shoulder
    w = (side_dir - u * u.dot(side_dir)).normalized()
    elbow = shoulder + a * (cos_a * u + math.sqrt(max(0.0, 1 - cos_a * cos_a)) * w)
    aim(armature, upper, shoulder, elbow)
    aim(armature, fore, elbow, shoulder + u * d)
    hand_now = bone_world(armature, "hand." + side)
    scale = hand_now.to_3x3().to_scale()
    world = Matrix.Translation(hand_now.translation) @ (hand_want.to_3x3().normalized() @ Matrix.Diagonal(scale)).to_4x4()
    set_world(armature, "hand." + side, world)


def key_all(armature, action_name):
    action = bpy.data.actions.new(action_name)
    action.use_fake_user = True
    armature.animation_data_create()
    armature.animation_data.action = action
    for pb in armature.pose.bones:
        pb.keyframe_insert("rotation_quaternion", frame=0)
        pb.keyframe_insert("location", frame=0)
    return action


def main():
    a = args()
    out_dir = a[0]
    renders = a[1] if len(a) > 1 else ""
    armatures = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    armature = max(armatures, key=lambda o: sum(
        len(m.data.vertices) for m in bpy.data.objects
        if m.type == "MESH" and any(x.type == "ARMATURE" and x.object == o for x in m.modifiers)))
    export_stances.keep_only(armature)
    clear_pose(armature)
    locals_ = {s: socket_local(armature, s) for s in "RL"}
    for name, hands in STANCES.items():
        clear_pose(armature)
        for side, target in hands.items():
            place_arm(armature, side, target, locals_[side])
        key_all(armature, name)
        if renders:
            render(armature, name, renders)
    armature.animation_data.action = bpy.data.actions["unarmed"]
    os.makedirs(out_dir, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out_dir, "stances.blend"), copy=True)
    export_stances.export(armature, os.path.join(out_dir, "stances.glb"))


def render(armature, name, folder):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.color_type = "MATERIAL"
    sc.render.resolution_x = 420
    sc.render.resolution_y = 420
    cam = bpy.data.objects.get("StanceCam")
    if cam is None:
        cam = bpy.data.objects.new("StanceCam", bpy.data.cameras.new("StanceCam"))
        sc.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 1.15
    sc.camera = cam
    for view, d in (("front", Vector((0, -1, 0))), ("side", Vector((-1, 0, 0))), ("q", Vector((-0.6, -0.8, 0.25)))):
        d = d.normalized()
        cam.location = Vector((0, 0, 0.5)) + d * 10
        x = UP.cross(d).normalized()
        y = d.cross(x)
        cam.rotation_euler = Matrix((x, y, d)).transposed().to_euler()
        sc.render.filepath = os.path.join(folder, "%s_%s.png" % (name, view))
        bpy.ops.render.render(write_still=True)


main()
