"""Открыть сетку TripoSR в Blender, сохранить сцену и отрендерить несколько ракурсов."""
import bpy
import math
from pathlib import Path
from mathutils import Vector, Matrix

folder = Path(__file__).resolve().parent
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(folder / 'zombie_boss_high.glb'))
meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
if not meshes:
    raise RuntimeError('В GLB нет сетки')
# Реконструкция получена в других осях: разворачиваем её вертикально для Blender.
axis_fix = Matrix(((0, 0, -1, 0), (1, 0, 0, 0), (0, -1, 0, 0), (0, 0, 0, 1)))
for obj in meshes:
    obj.matrix_world = axis_fix @ obj.matrix_world
    obj.name = 'Boss_reconstructed_mesh'
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.shade_smooth()
    obj.select_set(False)
bpy.context.view_layer.update()
points = [obj.matrix_world @ Vector(corner) for obj in meshes for corner in obj.bound_box]
lo = Vector(tuple(min(p[i] for p in points) for i in range(3)))
hi = Vector(tuple(max(p[i] for p in points) for i in range(3)))
center = (lo + hi) / 2
span = max(hi[i] - lo[i] for i in range(3))
print('BOUNDS', tuple(lo), tuple(hi), 'span', span, flush=True)

# Проецируем передний вид на лицевую часть сетки; оборот сохраняет цвета реконструкции.
reference = bpy.data.images.load(str(folder / 'boss_front_reference.png'), check_existing=True)
reference.pack()
for obj in meshes:
    uv = obj.data.uv_layers.new(name='FrontProjection')
    for poly in obj.data.polygons:
        for loop_index in poly.loop_indices:
            vertex = obj.data.vertices[obj.data.loops[loop_index].vertex_index]
            point = obj.matrix_world @ vertex.co
            uv.data[loop_index].uv = ((point.x-lo.x)/(hi.x-lo.x), (point.z-lo.z)/(hi.z-lo.z))
    for mat in obj.data.materials:
        if not mat or not mat.use_nodes:
            continue
        tree = mat.node_tree
        shader = next((node for node in tree.nodes if node.type == 'BSDF_PRINCIPLED'), None)
        if not shader:
            continue
        socket = shader.inputs['Base Color']
        previous = socket.links[0].from_socket if socket.is_linked else None
        image_node = tree.nodes.new('ShaderNodeTexImage')
        image_node.image = reference
        image_node.extension = 'CLIP'
        image_node.label = 'Проекция референса только спереди'
        uv_node = tree.nodes.new('ShaderNodeUVMap')
        uv_node.uv_map = 'FrontProjection'
        tree.links.new(uv_node.outputs['UV'], image_node.inputs['Vector'])
        geom = tree.nodes.new('ShaderNodeNewGeometry')
        sep = tree.nodes.new('ShaderNodeSeparateXYZ')
        tree.links.new(geom.outputs['Normal'], sep.inputs[0])
        facing = tree.nodes.new('ShaderNodeMath')
        facing.operation = 'GREATER_THAN'
        facing.inputs[1].default_value = .05
        tree.links.new(sep.outputs['Y'], facing.inputs[0])
        factor = tree.nodes.new('ShaderNodeMath')
        factor.operation = 'MULTIPLY'
        tree.links.new(facing.outputs[0], factor.inputs[0])
        tree.links.new(image_node.outputs['Alpha'], factor.inputs[1])
        mix = tree.nodes.new('ShaderNodeMixRGB')
        mix.blend_type = 'MIX'
        if previous: tree.links.new(previous, mix.inputs[1])
        else: mix.inputs[1].default_value = socket.default_value
        tree.links.new(image_node.outputs['Color'], mix.inputs[2])
        tree.links.new(factor.outputs[0], mix.inputs[0])
        tree.links.new(mix.outputs[0], socket)

# Приблизительный скелет: веса назначаются по близости к сегментам костей.
# Это стартовая автоматическая привязка, которую художнику потребуется поправить.
for obj in meshes:
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
bpy.ops.object.select_all(action='DESELECT')
bpy.ops.object.armature_add(enter_editmode=True, location=(0, 0, 0))
arm = bpy.context.object
arm.name = 'Boss_approximate_rig'
edit = arm.data.edit_bones
edit.remove(edit[0])
# Кости ориентированы в нормализованных координатах восстановленной сетки.
segments = {
    'pelvis': ((0,0,-.17), (0,0,-.02), None),
    'spine': ((0,0,-.02), (0,0,.24), 'pelvis'),
    'head': ((0,0,.24), (0,.02,.43), 'spine'),
}
for sign, side in [(-1, 'L'), (1, 'R')]:
    segments['upper_arm.'+side] = ((sign*.13,0,.23), (sign*.30,0,.10), 'spine')
    segments['forearm.'+side] = ((sign*.30,0,.10), (sign*.41,0,-.12), 'upper_arm.'+side)
    segments['hand.'+side] = ((sign*.41,0,-.12), (sign*.44,0,-.20), 'forearm.'+side)
    segments['thigh.'+side] = ((sign*.11,0,-.13), (sign*.14,0,-.29), 'pelvis')
    segments['shin.'+side] = ((sign*.14,0,-.29), (sign*.15,0,-.44), 'thigh.'+side)
for name, (head, tail, parent) in segments.items():
    bone = edit.new(name)
    bone.head, bone.tail = head, tail
for name, (_, _, parent) in segments.items():
    if parent: edit[name].parent = edit[parent]
bpy.ops.object.mode_set(mode='OBJECT')

def distance_to_segment(point, start, end):
    axis = end-start
    factor = max(0.0, min(1.0, (point-start).dot(axis)/axis.length_squared))
    return (point-(start+factor*axis)).length
compiled = [(name, Vector(spec[0]), Vector(spec[1])) for name, spec in segments.items()]
for obj in meshes:
    groups = {name: obj.vertex_groups.new(name=name) for name in segments}
    for vert in obj.data.vertices:
        point = obj.matrix_world @ vert.co
        closest = sorted((distance_to_segment(point,a,b), name) for name,a,b in compiled)[:3]
        factors = [(1.0/(dist+.035)**4, name) for dist,name in closest]
        total = sum(v for v,_ in factors)
        for value,name in factors:
            if value/total > .01: groups[name].add([vert.index], value/total, 'REPLACE')
    modifier = obj.modifiers.new('Approximate armature', 'ARMATURE')
    modifier.object = arm
    obj.parent = arm
# Два противоположных шага и промежуточные положения, 13-й повторяет 1-й.
for frame, motion in [(1, 1), (4, 0), (7, -1), (10, 0), (13, 1)]:
    for sign, side in [(-1, 'L'), (1, 'R')]:
        for name, angle in [('thigh.'+side, sign*motion*.20), ('shin.'+side, -sign*motion*.08), ('upper_arm.'+side, -sign*motion*.14)]:
            bone = arm.pose.bones[name]
            bone.rotation_mode = 'XYZ'
            bone.rotation_euler.x = angle
            bone.keyframe_insert(data_path='rotation_euler', frame=frame)


scene = bpy.context.scene
scene.frame_start, scene.frame_end = 1, 12
scene.render.fps = 12
scene.frame_set(1)
scene.render.engine = 'CYCLES'
scene.cycles.samples = 32
scene.cycles.use_denoising = True
scene.render.resolution_x = scene.render.resolution_y = 600
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGBA'
scene.world.color = (.18, .18, .18)

bpy.ops.object.camera_add()
camera = bpy.context.object
camera.name = 'Preview camera'
camera.data.type = 'ORTHO'
camera.data.ortho_scale = span * 1.45
scene.camera = camera

def area(name, offset, energy, size):
    bpy.ops.object.light_add(type='AREA', location=center + Vector(offset) * span)
    light = bpy.context.object
    light.name = name
    light.data.energy = energy
    light.data.size = size * span
    light.rotation_euler = (center-light.location).to_track_quat('-Z','Y').to_euler()
area('Key light', (-2, -3, 4), 150, 4)
area('Fill light', (3, 2, 2), 80, 4)

camera.location = center + Vector((0,3,.35))*span
camera.rotation_euler = (center-camera.location).to_track_quat('-Z','Y').to_euler()
# Упаковываем изображения glTF внутрь .blend, чтобы проект был переносимым.
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(folder / 'zombie_boss_rigged.blend'))
