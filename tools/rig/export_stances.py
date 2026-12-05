"""Brief 020d: export the stance library to the GLB the game reads.

After refining stances by hand in stances.blend (one action per stance, a
pose keyed at frame 0 on every bone):

    blender -b stances.blend --python tools/rig/export_stances.py -- <stances.glb>

Then let Godot re-import it (the editor does on focus; or run --import) and
press "Reload stances" in the fitting room. make_stances.py uses this too.
"""

import sys

import bpy


def keep_only(armature):
    """Deletes every object but the armature and the meshes it deforms, and
    its bones that do not deform (IK targets, poles)."""
    keep = {armature}
    for obj in bpy.data.objects:
        if obj.type == "MESH" and any(m.type == "ARMATURE" and m.object == armature for m in obj.modifiers):
            keep.add(obj)
    for obj in list(bpy.data.objects):
        if obj not in keep and obj.type != "CAMERA":
            bpy.data.objects.remove(obj, do_unlink=True)
    for obj in keep:
        obj.hide_set(False)
        obj.hide_viewport = False
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    for bone in list(armature.data.edit_bones):
        if not bone.use_deform:
            armature.data.edit_bones.remove(bone)
    bpy.ops.object.mode_set(mode="OBJECT")


def export(armature, path):
    bpy.ops.object.select_all(action="DESELECT")
    armature.select_set(True)
    for obj in bpy.data.objects:
        if obj.type == "MESH" and any(m.type == "ARMATURE" and m.object == armature for m in obj.modifiers):
            obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_def_bones=True,
        export_yup=True,
        export_animations=True,
        export_animation_mode="ACTIONS",
        export_force_sampling=True,
        export_optimize_animation_size=False,
        export_optimize_animation_keep_anim_armature=True,
        export_reset_pose_bones=True,
        export_frame_range=False,
    )
    print("export_stances: wrote %s (%s)" % (path, ", ".join(a.name for a in bpy.data.actions)))


if __name__ == "__main__":
    out = sys.argv[sys.argv.index("--") + 1]
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    keep_only(arm)
    export(arm, out)
