"""Brief 020d: export a rigged figure from Blender to GLB in its rest pose.

    blender -b <rig.blend> --python tools/rig/export_rig.py -- <out.glb> [armature name]
    blender -b --python tools/rig/export_rig.py -- <out.glb> --from=<delivered.glb>

(--from: a GLB as delivered, imported into an empty scene first.)

Never saves the .blend: it is only read. In the loaded copy it
- keeps the armature (the named one, else the one with the most skinned
  vertices) and the meshes it deforms, and deletes every other object;
- clears every pose bone's transform and constraints (the rest pose);
- deletes the bones that do not deform (IK targets, poles);
- exports the result, with no animation.
"""

import sys

import bpy


def args() -> list[str]:
    return sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def skinned_vertices(armature: bpy.types.Object) -> int:
    count = 0
    for obj in bpy.data.objects:
        if obj.type == "MESH" and any(m.type == "ARMATURE" and m.object == armature for m in obj.modifiers):
            count += len(obj.data.vertices)
    return count


def main() -> None:
    a = args()
    sources = [x for x in a if x.startswith("--from=")]
    a = [x for x in a if not x.startswith("--from=")]
    if sources:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=sources[0][len("--from="):])
    out = a[0]
    armatures = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    if len(a) > 1:
        armature = bpy.data.objects[a[1]]
    else:
        armature = max(armatures, key=skinned_vertices)
    keep = {armature}
    for obj in bpy.data.objects:
        if obj.type == "MESH" and any(m.type == "ARMATURE" and m.object == armature for m in obj.modifiers):
            keep.add(obj)
    # Kept objects leave parents that are not kept (a delivered GLB's root
    # nodes) without moving: their turn and scale are kept in their own.
    for obj in keep:
        if obj.parent is not None and obj.parent not in keep:
            world = obj.matrix_world.copy()
            obj.parent = None
            obj.matrix_world = world
    for obj in list(bpy.data.objects):
        if obj not in keep:
            bpy.data.objects.remove(obj, do_unlink=True)
    for obj in keep:
        obj.hide_set(False)
        obj.hide_viewport = False
    armature.animation_data_clear()
    for pb in armature.pose.bones:
        for c in list(pb.constraints):
            pb.constraints.remove(c)
        pb.location = (0, 0, 0)
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.rotation_euler = (0, 0, 0)
        pb.scale = (1, 1, 1)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    for bone in list(armature.data.edit_bones):
        if not bone.use_deform:
            armature.data.edit_bones.remove(bone)
    bpy.ops.object.mode_set(mode="OBJECT")
    armature.data.pose_position = "POSE"
    bpy.ops.object.select_all(action="DESELECT")
    for obj in keep:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=out,
        export_format="GLB",
        use_selection=True,
        export_animations=False,
        export_def_bones=True,
        export_yup=True,
        export_apply=False,
    )
    print("export_rig: wrote %s (%s, %d bones)" % (out, armature.name, len(armature.data.bones)))


main()
