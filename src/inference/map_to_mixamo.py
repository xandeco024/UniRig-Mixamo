#!/usr/bin/env python3
"""
Map UniRig ArticulationXL skeleton to Mixamo naming convention
Full skeleton with fingers (52 bones + 3 end effectors = 55 total)
"""
import sys
import os
import argparse
import bpy
import numpy as np
from mathutils import Vector

# Full mapping: ArticulationXL → Mixamo (52 bones: 22 core + 30 fingers)
CORE_MAPPING = {
    # Spine (6 bones)
    'bone_0': 'mixamorig:Hips',
    'bone_1': 'mixamorig:Spine',
    'bone_2': 'mixamorig:Spine1',
    'bone_3': 'mixamorig:Spine2',
    'bone_4': 'mixamorig:Neck',
    'bone_5': 'mixamorig:Head',

    # Right Leg (4 bones)
    'bone_44': 'mixamorig:RightUpLeg',
    'bone_45': 'mixamorig:RightLeg',
    'bone_46': 'mixamorig:RightFoot',
    'bone_47': 'mixamorig:RightToeBase',

    # Left Leg (4 bones)
    'bone_48': 'mixamorig:LeftUpLeg',
    'bone_49': 'mixamorig:LeftLeg',
    'bone_50': 'mixamorig:LeftFoot',
    'bone_51': 'mixamorig:LeftToeBase',

    # Right Arm (4 bones)
    'bone_6': 'mixamorig:RightShoulder',
    'bone_7': 'mixamorig:RightArm',
    'bone_8': 'mixamorig:RightForeArm',
    'bone_9': 'mixamorig:RightHand',

    # Left Arm (4 bones)
    'bone_25': 'mixamorig:LeftShoulder',
    'bone_26': 'mixamorig:LeftArm',
    'bone_27': 'mixamorig:LeftForeArm',
    'bone_28': 'mixamorig:LeftHand',

    # Right Hand Fingers (15 bones)
    # Thumb (polegar)
    'bone_10': 'mixamorig:RightHandThumb1',
    'bone_11': 'mixamorig:RightHandThumb2',
    'bone_12': 'mixamorig:RightHandThumb3',
    # Index (indicador)
    'bone_13': 'mixamorig:RightHandIndex1',
    'bone_14': 'mixamorig:RightHandIndex2',
    'bone_15': 'mixamorig:RightHandIndex3',
    # Middle (médio)
    'bone_16': 'mixamorig:RightHandMiddle1',
    'bone_17': 'mixamorig:RightHandMiddle2',
    'bone_18': 'mixamorig:RightHandMiddle3',
    # Ring (anelar)
    'bone_19': 'mixamorig:RightHandRing1',
    'bone_20': 'mixamorig:RightHandRing2',
    'bone_21': 'mixamorig:RightHandRing3',
    # Pinky (mindinho)
    'bone_22': 'mixamorig:RightHandPinky1',
    'bone_23': 'mixamorig:RightHandPinky2',
    'bone_24': 'mixamorig:RightHandPinky3',

    # Left Hand Fingers (15 bones)
    # Thumb (polegar)
    'bone_29': 'mixamorig:LeftHandThumb1',
    'bone_30': 'mixamorig:LeftHandThumb2',
    'bone_31': 'mixamorig:LeftHandThumb3',
    # Index (indicador)
    'bone_32': 'mixamorig:LeftHandIndex1',
    'bone_33': 'mixamorig:LeftHandIndex2',
    'bone_34': 'mixamorig:LeftHandIndex3',
    # Middle (médio)
    'bone_35': 'mixamorig:LeftHandMiddle1',
    'bone_36': 'mixamorig:LeftHandMiddle2',
    'bone_37': 'mixamorig:LeftHandMiddle3',
    # Ring (anelar)
    'bone_38': 'mixamorig:LeftHandRing1',
    'bone_39': 'mixamorig:LeftHandRing2',
    'bone_40': 'mixamorig:LeftHandRing3',
    # Pinky (mindinho)
    'bone_41': 'mixamorig:LeftHandPinky1',
    'bone_42': 'mixamorig:LeftHandPinky2',
    'bone_43': 'mixamorig:LeftHandPinky3',
}

# End effectors to add (3 bones) - fingers already mapped in CORE_MAPPING
END_EFFECTORS = {
    'mixamorig:Head': 'mixamorig:HeadTop_End',
    'mixamorig:RightToeBase': 'mixamorig:RightToe_End',
    'mixamorig:LeftToeBase': 'mixamorig:LeftToe_End',
}

def clean_bpy():
    """Clean all Blender data (from merge.py pattern)"""
    for c in bpy.data.actions:
        bpy.data.actions.remove(c)
    for c in bpy.data.armatures:
        bpy.data.armatures.remove(c)
    for c in bpy.data.cameras:
        bpy.data.cameras.remove(c)
    for c in bpy.data.meshes:
        bpy.data.meshes.remove(c)
    for c in bpy.data.objects:
        bpy.data.objects.remove(c)
    for c in bpy.data.materials:
        bpy.data.materials.remove(c)
    for c in bpy.data.images:
        bpy.data.images.remove(c)

def load_fbx(filepath):
    """Load 3D file (FBX/GLB/etc) and return armature (from merge.py pattern)"""
    if not os.path.exists(filepath):
        raise ValueError(f'File {filepath} does not exist!')

    old_objs = set(bpy.context.scene.objects)

    # Import based on file extension (from merge.py)
    if filepath.endswith(".fbx") or filepath.endswith(".FBX"):
        bpy.ops.import_scene.fbx(filepath=filepath, ignore_leaf_bones=False, use_image_search=False)
    elif filepath.endswith(".glb") or filepath.endswith(".gltf"):
        bpy.ops.import_scene.gltf(filepath=filepath, import_pack_images=False)
    elif filepath.endswith(".obj"):
        bpy.ops.wm.obj_import(filepath=filepath)
    elif filepath.endswith(".dae"):
        bpy.ops.wm.collada_import(filepath=filepath)
    else:
        raise ValueError(f"Unsupported file format: {filepath}")

    # Find armature
    armature = [x for x in set(bpy.context.scene.objects) - old_objs if x.type == "ARMATURE"]
    if len(armature) == 0:
        raise ValueError("No armature found in file")
    if len(armature) > 1:
        raise ValueError("Multiple armatures found")

    armature = armature[0]

    # Set as active and enter edit mode
    armature.select_set(True)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode='EDIT')

    # Set bone roll to 0 to prevent weird behavior (from merge.py line 107)
    for bone in bpy.data.armatures[0].edit_bones:
        bone.roll = 0.

    bpy.ops.object.mode_set(mode='OBJECT')

    return armature

def rename_bones(armature):
    """Rename bones from ArticulationXL to Mixamo convention"""
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode='EDIT')

    edit_bones = armature.data.edit_bones

    print(f"\n🔄 Renaming bones to Mixamo convention...")
    renamed_count = 0

    # Rename core bones
    for old_name, new_name in CORE_MAPPING.items():
        if old_name in edit_bones:
            bone = edit_bones[old_name]
            bone.name = new_name
            renamed_count += 1
            print(f"   ✓ {old_name} → {new_name}")
        else:
            print(f"   ⚠️  WARNING: {old_name} not found in skeleton!")

    print(f"\n✅ Renamed {renamed_count}/52 bones (22 core + 30 fingers)")

    # Return to object mode
    bpy.ops.object.mode_set(mode='OBJECT')

    return renamed_count

def add_end_effectors(armature):
    """Add end effector bones required by Mixamo"""
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode='EDIT')

    edit_bones = armature.data.edit_bones

    print(f"\n🔗 Adding end effectors...")
    added_count = 0

    for parent_name, end_name in END_EFFECTORS.items():
        if parent_name in edit_bones:
            parent_bone = edit_bones[parent_name]

            # Create new end bone
            end_bone = edit_bones.new(end_name)
            end_bone.parent = parent_bone
            end_bone.use_connect = False

            # Position: start at parent tail, extend slightly
            end_bone.head = parent_bone.tail
            direction = (parent_bone.tail - parent_bone.head).normalized()
            end_bone.tail = parent_bone.tail + direction * 0.05

            added_count += 1
            print(f"   ✓ Added {end_name}")
        else:
            print(f"   ⚠️  WARNING: Parent {parent_name} not found!")

    print(f"\n✅ Added {added_count}/5 end effectors")

    # Return to object mode
    bpy.ops.object.mode_set(mode='OBJECT')

    return added_count

def validate_skeleton(armature):
    """Validate that all expected Mixamo bones exist"""
    expected_bones = set(CORE_MAPPING.values()) | set(END_EFFECTORS.values())
    actual_bones = set([bone.name for bone in armature.data.bones])

    print(f"\n🔍 Validating skeleton...")
    print(f"   Expected: {len(expected_bones)} bones")
    print(f"   Found: {len(actual_bones)} bones")

    missing = expected_bones - actual_bones
    if missing:
        print(f"\n   ❌ MISSING BONES:")
        for bone in sorted(missing):
            print(f"      - {bone}")
        return False

    print(f"\n   ✅ All expected Mixamo bones present!")
    return True

def export_glb(armature, output_path):
    """Export armature and meshes as GLB with textures"""
    # Select armature and all mesh children
    bpy.ops.object.select_all(action='DESELECT')
    armature.select_set(True)

    # Select all meshes parented to armature
    for obj in bpy.data.objects:
        if obj.type == 'MESH' and obj.parent == armature:
            obj.select_set(True)

    # Export GLB with textures preserved
    bpy.ops.export_scene.gltf(
        filepath=output_path,
        export_format='GLB',
        use_selection=True,
        export_materials='EXPORT',
        export_draco_mesh_compression_enable=False
    )

    print(f"\n💾 Exported to: {output_path}")

def map_to_mixamo(input_path, output_path):
    """Main function: load, rename, validate, export"""
    print(f"\n{'='*70}")
    print(f"MIXAMO MAPPER - UniRig ArticulationXL")
    print(f"{'='*70}")
    print(f"\n📂 Input: {input_path}")
    print(f"📂 Output: {output_path}")

    # Clean and load
    print(f"\n🧹 Cleaning Blender scene...")
    clean_bpy()

    print(f"\n📥 Loading 3D model...")
    armature = load_fbx(input_path)

    # Rename bones
    renamed_count = rename_bones(armature)

    # Add end effectors
    added_count = add_end_effectors(armature)

    # Validate
    is_valid = validate_skeleton(armature)

    if not is_valid:
        print(f"\n❌ Validation failed! Output may be incomplete.")
        return False

    # Export as GLB with textures
    export_glb(armature, output_path)

    print(f"\n{'='*70}")
    print(f"✅ MAPPING COMPLETE!")
    print(f"   - Bones renamed: {renamed_count}/52 (22 core + 30 fingers)")
    print(f"   - End effectors added: {added_count}/3")
    print(f"   - Total Mixamo bones: 55")
    print(f"{'='*70}\n")

    return True

def main():
    parser = argparse.ArgumentParser(description='Map ArticulationXL skeleton to Mixamo')
    parser.add_argument('--input', type=str, required=True, help='Input FBX/GLB file')
    parser.add_argument('--output', type=str, required=True, help='Output FBX file')

    args = parser.parse_args()

    try:
        success = map_to_mixamo(args.input, args.output)
        sys.exit(0 if success else 1)
    except Exception as e:
        print(f"\n❌ ERROR: {e}")
        import traceback
        traceback.print_exc()
        sys.exit(1)

if __name__ == '__main__':
    main()
