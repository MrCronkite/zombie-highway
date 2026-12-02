"""Упростить сетку босса и подготовить сцену для игрового экспорта.

Скрипт запускается Blender с загруженным zombie_boss_rigged.blend. Исходная
сцена остаётся нетронутой; новая версия сохраняется отдельно.
"""
import bpy
from pathlib import Path
from mathutils import Vector

folder = Path(__file__).resolve().parent
scene = bpy.context.scene
mesh = next(o for o in scene.objects if o.type == 'MESH' and o.name.startswith('Boss_reconstructed_mesh'))
armature = next(o for o in scene.objects if o.type == 'ARMATURE')

# Уменьшаем количество полигонов до деформации скелетом. Исходная сетка в
# zombie_boss_rigged.blend сохраняется; модификаторы можно менять в Blender.
bpy.ops.object.select_all(action='DESELECT')
mesh.select_set(True)
bpy.context.view_layer.objects.active = mesh
decimate = mesh.modifiers.new('Упрощение сетки', 'DECIMATE')
decimate.ratio = .25
while mesh.modifiers.find(decimate.name) > 0:
    bpy.ops.object.modifier_move_up(modifier=decimate.name)
smooth = mesh.modifiers.new('Смягчение поверхности', 'SMOOTH')
smooth.factor = .3
smooth.iterations = 2
while mesh.modifiers.find(smooth.name) > 1:
    bpy.ops.object.modifier_move_up(modifier=smooth.name)

# Тот же угол на каждом кадре: размер и точка опоры не прыгают при анимации.
bpy.context.view_layer.update()
points = [mesh.matrix_world @ Vector(corner) for corner in mesh.bound_box]
lo = Vector(tuple(min(p[i] for p in points) for i in range(3)))
hi = Vector(tuple(max(p[i] for p in points) for i in range(3)))
center = (lo + hi) / 2
span = max(hi[i] - lo[i] for i in range(3))
camera = scene.camera
camera.location = center + Vector((0, 2.5, 3.0)) * span
camera.rotation_euler = (center - camera.location).to_track_quat('-Z', 'Y').to_euler()
camera.data.type = 'ORTHO'
camera.data.ortho_scale = span * 1.45
scene.frame_start, scene.frame_end = 1, 12
scene.frame_set(1)
scene.render.fps = 12
scene.render.engine = 'CYCLES'
scene.cycles.samples = 32
scene.cycles.use_denoising = True
scene.render.resolution_x = scene.render.resolution_y = 384
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGBA'
# Сохраняем редактируемую сцену перед экспортом сетки.
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(folder / 'zombie_boss_game.blend'))
depsgraph = bpy.context.evaluated_depsgraph_get()
evaluated = mesh.evaluated_get(depsgraph)
print('GAME BOSS: base vertices', len(mesh.data.vertices), 'evaluated vertices', len(evaluated.data.vertices), flush=True)
