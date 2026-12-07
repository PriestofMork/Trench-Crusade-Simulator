"""Follow-up to brief 020d: the hand-pose library, made on a rig with fingers
(standard UE5 Mannequin names) in Blender.

    blender -b --python tools/rig/make_hand_poses.py -- <rig.glb> <out_dir> [renders_dir]

Reads the rig (never writes it), clears its pose and makes one action per
hand pose, "hand_<pose>", keying the finger bones of both hands at frame 0.
Each finger is laid out from its metacarpal: every joint bends toward the
palm by the pose's angles (degrees, from the knuckle out). The palm's side is
read from the sculpt (where the fingertips curl to). Writes
<out_dir>/hand_poses.blend (to refine by hand) and <out_dir>/hand_poses.glb
(what the game reads; set it up with setup_rig_import.gd like a rig).

Poses: fist (a full grip round a haft), pistol_grip (the index along the
trigger guard), support_palm (fingers half closed under a barrel), strap
(a hooked grip on a shield's strap), open.
"""

import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import export_stances  # noqa: E402

FINGERS = ["index", "middle", "ring", "pinky"]
## Per pose: finger angles (knuckle, middle, tip), the index's own, and the
## thumb's (its 02 and 03 joints).
POSES = {
    "fist": {"fingers": (75, 85, 50), "index": (70, 80, 45), "thumb": (35, 35)},
    "pistol_grip": {"fingers": (75, 85, 50), "index": (15, 20, 10), "thumb": (30, 30)},
    "support_palm": {"fingers": (35, 35, 20), "index": (30, 30, 20), "thumb": (10, 10)},
    "strap": {"fingers": (60, 70, 40), "index": (55, 65, 35), "thumb": (20, 20)},
    "open": {"fingers": (5, 5, 5), "index": (5, 5, 5), "thumb": (0, 0)},
}


def args():
    return sys.argv[sys.argv.index("--") + 1:]


def world(armature, name):
    return armature.matrix_world @ armature.pose.bones[name].matrix


def point(armature, name, direction):
    """Turns bone `name` the least way so it points along `direction`."""
    m = world(armature, name)
    cur = (m.to_3x3() @ Vector((0, 1, 0))).normalized()
    rot = cur.rotation_difference(direction.normalized()).to_matrix()
    want = Matrix.Translation(m.translation) @ (rot @ m.to_3x3()).to_4x4()
    armature.pose.bones[name].matrix = armature.matrix_world.inverted() @ want
    bpy.context.view_layer.update()


def bone_dir(armature, name):
    return (world(armature, name).to_3x3() @ Vector((0, 1, 0))).normalized()


def palm_side(armature, side):
    """Out of the palm: where the sculpted middle finger's tip curls to,
    square to its metacarpal."""
    bones = armature.data.bones
    d = bone_dir(armature, "middle_metacarpal_" + side)
    base = armature.matrix_world @ bones["middle_01_" + side].head_local
    tip = armature.matrix_world @ bones["middle_03_" + side].tail_local
    v = tip - base
    n = v - d * v.dot(d)
    if n.length < 1e-4:
        # Straight fingers: square to the knuckles, away from the back of
        # the hand (the side the thumb's tip is on).
        across = (armature.matrix_world @ bones["index_01_" + side].head_local) - (armature.matrix_world @ bones["pinky_01_" + side].head_local)
        n = d.cross(across)
        thumb = armature.matrix_world @ bones["thumb_03_" + side].tail_local
        if n.dot(thumb - base) < 0:
            n = -n
    return n.normalized()


def bend(d, n, angle):
    a = math.radians(angle)
    return d * math.cos(a) + n * math.sin(a)


def pose_hand(armature, side, pose):
    n = palm_side(armature, side)
    for finger in FINGERS:
        angles = pose["index"] if finger == "index" else pose["fingers"]
        d = bone_dir(armature, "%s_metacarpal_%s" % (finger, side))
        total = 0.0
        for joint, angle in enumerate(angles):
            total += angle
            point(armature, "%s_%02d_%s" % (finger, joint + 1, side), bend(d, n, total))
    d = bone_dir(armature, "thumb_01_" + side)
    total = 0.0
    for joint, angle in enumerate(pose["thumb"]):
        total += angle
        point(armature, "thumb_%02d_%s" % (joint + 2, side), bend(d, n, total))


def clear_pose(armature):
    armature.animation_data_clear()
    for pb in armature.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)
        pb.scale = (1, 1, 1)
    bpy.context.view_layer.update()


def key_fingers(armature, name):
    action = bpy.data.actions.new(name)
    action.use_fake_user = True
    armature.animation_data_create()
    armature.animation_data.action = action
    for pb in armature.pose.bones:
        if any(pb.name.startswith(f) for f in FINGERS + ["thumb"]):
            pb.keyframe_insert("rotation_quaternion", frame=0)


def main():
    a = args()
    rig, out_dir = a[0], a[1]
    renders = a[2] if len(a) > 2 else ""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=rig)
    armatures = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    armature = max(armatures, key=lambda o: len(o.data.bones))
    export_stances.keep_only(armature)
    for name, pose in POSES.items():
        clear_pose(armature)
        for side in ("l", "r"):
            pose_hand(armature, side, pose)
        key_fingers(armature, "hand_" + name)
        if renders:
            render(armature, name, renders)
    os.makedirs(out_dir, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out_dir, "hand_poses.blend"), copy=True)
    export_stances.export(armature, os.path.join(out_dir, "hand_poses.glb"))


def render(armature, name, folder):
    """Close-ups of both hands (Workbench)."""
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x = 400
    scene.render.resolution_y = 400
    if scene.camera is None:
        data = bpy.data.cameras.new("hands")
        data.type = "ORTHO"
        data.ortho_scale = 0.16
        cam = bpy.data.objects.new("hands", data)
        scene.collection.objects.link(cam)
        scene.camera = cam
    cam = scene.camera
    for side in ("l", "r"):
        centre = world(armature, "hand_" + side).translation
        cam.location = centre + Vector((0, -0.6, 0.05))
        cam.rotation_euler = (centre - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(folder, "hand_%s_%s.png" % (name, side))
        bpy.ops.render.render(write_still=True)


main()
