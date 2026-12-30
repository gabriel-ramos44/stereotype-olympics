import bpy, math
from mathutils import Vector
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=r'D:/PROJETOS/stereotype-olympics/assets/PSX_Crocodile/PSX_Crocodile.glb')
rig=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
bpy.context.scene.render.fps=30
bpy.context.scene.frame_end=90
# Rotate about the rig's vertical axis, transformed into each bone's rest frame.
settings=[('Bone',.025,0),('Bone.003',.14,.45),('Bone.004',.23,1.1),('Bone.005',.33,1.8),
 ('Bone.006',.06,.7),('Bone.010',.06,3.84),('Bone.014',.08,3.84),('Bone.017',.08,.7)]
for name, amplitude, lag in settings:
 bone=rig.pose.bones[name]
 axis=bone.bone.matrix_local.to_quaternion().inverted() @ Vector((0,1,0))
 bone.rotation_mode='AXIS_ANGLE'
 for frame in range(0,91,3):
  angle=amplitude*math.sin(frame/90*math.tau-lag)
  bone.rotation_axis_angle=(angle,*axis)
  bone.keyframe_insert(data_path='rotation_axis_angle',frame=frame,group=name)
rig.animation_data.action.name='SaltwaterSwim'
for o in bpy.context.scene.objects:
 if o.type=='MESH':
  for mat in o.data.materials:
   if mat and mat.use_nodes:
    for node in mat.node_tree.nodes:
     if node.type=='TEX_IMAGE':
      node.image=bpy.data.images.load(r'D:/PROJETOS/stereotype-olympics/assets/PSX_Crocodile/saltwater-albedo.png')
    bsdf=next((n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED'),None)
    if bsdf: bsdf.inputs['Roughness'].default_value=.73
bpy.context.scene.frame_set(0)
bpy.ops.export_scene.gltf(filepath=r'D:/PROJETOS/stereotype-olympics/assets/PSX_Crocodile/SaltwaterCrocodile.glb',export_animations=True)
