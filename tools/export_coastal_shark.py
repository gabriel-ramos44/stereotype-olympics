import bpy
bpy.ops.wm.open_mainfile(filepath=r'D:/PROJETOS/stereotype-olympics/assets/sea-animals/blend/Shark.blend')
for o in bpy.context.scene.objects:
 print("MODEL",o.name,o.type,tuple(o.dimensions))
bpy.context.view_layer.objects.active = bpy.context.scene.objects.get('Shark')
for o in bpy.context.scene.objects:
 o.select_set(o.type in {'MESH','ARMATURE'})
bpy.ops.export_scene.gltf(filepath=r'D:/PROJETOS/stereotype-olympics/assets/sea-animals/Shark.glb',use_selection=True)

