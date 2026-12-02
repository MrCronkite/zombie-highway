"""Модель и ключи бегуна Blender. Экспорт поз для интерполяции движком."""
import bpy
import math
import struct
from pathlib import Path
from mathutils import Vector

folder = Path(__file__).resolve().parent
assets = folder.parents[1] / "assets/fast_zombie"
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = 24
scene.frame_end = 24

palette = {
    "Кожа": (.46,.56,.41), "Светлая кожа": (.65,.64,.48),
    "Грязь": (.36,.38,.28), "Рабочая куртка": (.66,.35,.15),
    "Край куртки": (.42,.20,.10), "Рубашка": (.57,.57,.45),
    "Рабочие брюки": (.25,.32,.32), "Заплаты": (.34,.40,.39),
    "Ботинки": (.15,.145,.12), "Подошва": (.205,.19,.16),
    "Волосы": (.20,.20,.14), "Глазницы": (.19,.23,.17),
    "Глаза": (.84,.85,.58), "Рот": (.21,.14,.12),
}
materials = {}
for name, color in palette.items():
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*(c**2.2 for c in color),1)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = material.diffuse_color
    shader.inputs["Roughness"].default_value = .73
    materials[name] = material

def pivot(name, parent=None, location=(0,0,0)):
    obj = bpy.data.objects.new(name, None)
    scene.collection.objects.link(obj)
    obj.parent = parent
    obj.location = location
    obj.empty_display_size = .08
    return obj

def piece(name, parent, pos, size, material, box=False, tilt=0):
    if box:
        bpy.ops.mesh.primitive_cube_add(size=2)
    else:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8)
    obj = bpy.context.object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.parent = parent
    obj.location = pos
    obj.rotation_euler.x = tilt
    obj.data.materials.append(materials[material])
    if box:
        bevel = obj.modifiers.new("Кромка","BEVEL")
        bevel.width = .018
        bevel.segments = 2
    else:
        for poly in obj.data.polygons: poly.use_smooth = True
    return obj

hips = pivot("Таз", location=(0,0,.91))
chest = pivot("Корпус", hips, (0,0,.13))
head = pivot("Голова", chest, (0,.025,.52))
piece("Пояс",hips,(0,0,.04),(.188,.105,.15),"Рабочие брюки")
piece("Грудная клетка",chest,(0,0,.235),(.228,.126,.31),"Рубашка")
for side in (-1,1):
    coat=piece("Половина куртки",chest,(side*.131,.037,.24),(.107,.115,.294),"Рабочая куртка")
    coat.rotation_euler.y=side*.09
    lapel=piece("Лацкан",chest,(side*.081,.147,.33),(.027,.018,.155),"Край куртки",True)
    lapel.rotation_euler.y=side*.24
    piece("Карман",chest,(side*.16,.134,.21),(.059,.020,.051),"Край куртки",True)
piece("Шея",chest,(0,.022,.49),(.086,.082,.14),"Кожа")
piece("Череп",head,(0,.016,.138),(.131,.115,.165),"Кожа")
piece("Челюсть",head,(0,.07,.040),(.108,.077,.077),"Светлая кожа")
piece("Провал рта",head,(0,.137,.064),(.060,.017,.029),"Рот")
piece("Нос",head,(0,.129,.117),(.029,.031,.040),"Светлая кожа")
piece("Клок волос",head,(-.022,-.007,.242),(.111,.105,.059),"Волосы",False,-.18)
for side in (-1,1):
    piece("Скула",head,(side*.077,.099,.100),(.047,.031,.047),"Грязь")
    piece("Глазница",head,(side*.056,.112,.166),(.040,.027,.030),"Глазницы")
    piece("Глаз",head,(side*.056,.134,.168),(.016,.011,.013),"Глаза")
    brow=piece("Надбровье",head,(side*.057,.124,.198),(.046,.020,.021),"Светлая кожа")
    brow.rotation_euler.y=-side*.25

limbs = []
for side in (-1,1):
    thigh=pivot("Бедро",hips,(side*.126,0,0))
    shin=pivot("Голень",thigh,(0,0,-.415))
    foot=pivot("Ступня",shin,(0,0,-.387))
    piece("Штанина",thigh,(0,0,-.19),(.107,.10,.245),"Рабочие брюки")
    piece("Колено",shin,(0,.017,-.036),(.092,.087,.116),"Заплаты")
    piece("Голень",shin,(0,0,-.19),(.077,.071,.213),"Рабочие брюки")
    piece("Ботинок",foot,(0,.065,-.015),(.085,.156,.070),"Ботинки")
    piece("Подошва",foot,(0,.066,-.071),(.084,.155,.029),"Подошва",True)
    arm=pivot("Плечо",chest,(side*.22,.004,.39))
    fore=pivot("Локоть",arm,(0,0,-.327))
    hand=pivot("Кисть",fore,(0,0,-.279))
    piece("Плечо куртки",arm,(0,0,-.095),(.092,.095,.154),"Рабочая куртка")
    piece("Мятая манжета",arm,(0,0,-.193),(.080,.077,.048),"Край куртки")
    piece("Плечо",arm,(0,0,-.235),(.065,.067,.126),"Кожа")
    piece("Предплечье",fore,(0,0,-.124),(.061,.060,.173),"Кожа")
    piece("Кисть",hand,(0,.014,-.042),(.062,.044,.070),"Светлая кожа")
    for digit in range(4):
        piece("Согнутый палец",hand,((digit-1.5)*.026,.028,-.108),(.014,.025,.041),"Кожа",False,-.32)
    limbs.append((side, thigh,shin,foot,arm,fore,hand))

rig=[hips,chest,head]+[obj for limb in limbs for obj in limb[1:]]
def run_pose(phase):
    hips.location.z=.88+.055*(1-math.cos(2*phase))
    hips.rotation_euler.y=.06*math.sin(phase)
    chest.rotation_euler=(-.47,.07*math.sin(phase),.13*math.cos(phase))
    head.rotation_euler=(.19+.07*math.cos(phase),-.10*math.sin(phase),-.08*math.cos(phase))
    for side,thigh,shin,foot,arm,fore,hand in limbs:
        swing=math.sin(phase)*side
        drive=math.cos(phase)*side
        thigh.rotation_euler=(.89*swing,side*.075,0)
        shin.rotation_euler=(-.12-.98*max(0,-drive),0,0)
        foot.rotation_euler=(.28*max(0,-drive)-.23*swing,0,0)
        arm.rotation_euler=(-.87*swing+.13,side*-.20,-side*.09)
        fore.rotation_euler=(.69+.41*max(0,-swing),-side*.16,0)
        hand.rotation_euler=(.24,0,side*.17)

def key(frame):
    for obj in rig:
        obj.keyframe_insert(data_path="location",frame=frame,group=obj.name)
        obj.keyframe_insert(data_path="rotation_euler",frame=frame,group=obj.name)

for frame in range(1,26):
    run_pose((frame-1)*math.tau/24)
    key(frame)
run_pose(0.9)
key(30)
chest.rotation_euler.x=.25
head.rotation_euler.x=.35
for side,_,_,_,arm,fore,_ in limbs:
    arm.rotation_euler.x=.9
    arm.rotation_euler.y=-side*.45
    fore.rotation_euler.x=.7
key(33)
run_pose(.9)
key(38)

meshes = [obj for obj in scene.objects if obj.type=="MESH"]
origin = Vector((0,0,.94))
light = Vector((-.46,.64,.62)).normalized()
def export(name, frames):
    indices, colors, poses = [], bytearray(), []
    for frame in frames:
        scene.frame_set(frame)
        graph=bpy.context.evaluated_depsgraph_get()
        points=[]
        for obj in meshes:
            evaluated=obj.evaluated_get(graph)
            mesh=evaluated.to_mesh()
            matrix=evaluated.matrix_world
            offset=len(points)
            points.extend(tuple((matrix@v.co-origin)/1.83) for v in mesh.vertices)
            if not poses:
                mesh.calc_loop_triangles()
                indices.extend(tuple(offset+i for i in tri.vertices) for tri in mesh.loop_triangles)
                normal_matrix=matrix.to_3x3().inverted().transposed()
                base=[c**(1/2.2) for c in mesh.materials[0].diffuse_color[:3]]
                for vertex in mesh.vertices:
                    normal=(normal_matrix@vertex.normal).normalized()
                    brightness=.63+.42*max(0,normal.dot(light))
                    colors.extend(round(min(1,c*brightness)*255) for c in base)
            evaluated.to_mesh_clear()
        poses.append(points)
    with (assets/(name+".mesh")).open("wb") as file:
        file.write(struct.pack("<4sIII",b"ZHM1",len(poses[0]),len(indices),len(poses)))
        for tri in indices: file.write(struct.pack("<3I",*tri))
        file.write(colors)
        for points in poses:
            for point in points: file.write(struct.pack("<3f",*point))

export("run",range(1,25))
export("hit",[33])
scene.frame_set(5)
scene.timeline_markers.new("Бег · кадры 1–24",frame=1)
scene.timeline_markers.new("Попадание · кадры 30–38",frame=30)
bpy.ops.object.select_all(action="DESELECT")
for area in bpy.context.screen.areas:
    if area.type=="VIEW_3D":
        view=area.spaces.active
        view.shading.color_type="MATERIAL"
        view.overlay.show_extras=False
        view.region_3d.view_rotation=Vector((.45,-1,-.28)).to_track_quat("-Z","Y")
        view.region_3d.view_location=(0,0,.93)
        view.region_3d.view_distance=3.0
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(folder/"fast_zombie.blend"))
