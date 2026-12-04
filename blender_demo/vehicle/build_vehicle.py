"""Создание редактируемых моделей и экспорт цветных треугольников в формат движка."""
from pathlib import Path
import bpy, math, struct, plistlib
from mathutils import Vector

folder = Path(__file__).resolve().parent
assets = folder.parents[1] / "assets" / "vehicle"
assets.mkdir(exist_ok=True)
scale = 4.6
paint = (.66,.19,.115)
dark = (.15,.17,.18)
steel = (.43,.47,.46)
tire = (.105,.11,.115)
glass = (.20,.37,.43)
cream = (.88,.72,.48)
red = (1,.16,.08)

def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0

def material_for(color):
    mat = bpy.data.materials.get(str(color)) or bpy.data.materials.new(str(color))
    mat.diffuse_color = (*[c**2.2 for c in color],1)
    return mat

def finish(name, color, bevel=0):
    obj = bpy.context.object
    obj.name = name
    mat = material_for(color)
    obj.data.materials.append(mat)
    if bevel:
        m = obj.modifiers.new("Скошенные кромки", "BEVEL")
        m.width, m.segments = bevel, 4 if vehicle_stage else 2
    return obj

def box(name,pos,dimensions,color,bevel=.025):
    bpy.ops.mesh.primitive_cube_add(size=1,location=pos)
    obj = bpy.context.object
    obj.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return finish(name,color,bevel)

def tube(name,pos,radius,length,axis,color,sides=16):
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides,radius=radius,depth=length,location=pos,
        rotation={'X':(0,math.pi/2,0),'Y':(math.pi/2,0,0),'Z':(0,0,0)}[axis])
    return finish(name,color,.012)

def hull(name,sections,color):
    verts = [(x,y,z) for y,w,b,t in sections for x,z in [(-w,b),(w,b),(w*.92,t),(-w*.92,t)]]
    faces = [(0,1,2,3)]
    for i in range(len(sections)-1):
        for k in range(4):
            j=4*i
            faces.append((j+k,j+4+k,j+4+(k+1)%4,j+(k+1)%4))
    faces.append(tuple(reversed(range(len(verts)-4,len(verts)))))
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active=obj
    finish(name,color,.035)

def save(name, origin=(0,0,0), blue=False):
    bpy.context.view_layer.update()
    if not blue:
        bpy.ops.wm.save_as_mainfile(filepath=str(folder/(name+".blend")))
    verts,colors,faces=[],[],[]
    for obj in bpy.context.scene.objects:
        if obj.type != 'MESH': continue
        ev=obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
        mesh=ev.to_mesh()
        mesh.calc_loop_triangles()
        base=[c**(1/2.2) for c in mesh.materials[0].diffuse_color[:3]]
        if blue and mesh.materials[0].name==str(paint): base=(.12,.46,.62)
        for tri in mesh.loop_triangles:
            n=(ev.matrix_world.to_3x3().inverted().transposed() @ tri.normal).normalized()
            light=.68+.32*max(0,n.dot(Vector((-.38,.48,.79))))
            highlight=0.
            if name in ("twin","flame"):
                # Отражения студийного света запекаем для компактного игрового рендера.
                light=.58+.45*max(0,n.dot(Vector((-.48,.37,.79))))
                light+=.12*max(0,n.dot(Vector((.78,-.18,.59))))
                highlight=.29*max(0,n.dot(Vector((-.23,.51,.83))))**12
                highlight+=.15*max(0,n.dot(Vector((.70,.52,.49))))**18
            faces.append((len(verts),len(verts)+1,len(verts)+2))
            for index in tri.vertices:
                point=(ev.matrix_world @ mesh.vertices[index].co - Vector(origin))/scale
                verts.append(tuple(point))
                colors.extend(round(min(1,c*light+highlight)*255) for c in base)
        ev.to_mesh_clear()
    with (assets/(name+".mesh")).open("wb") as f:
        f.write(struct.pack("<4sIII",b"ZHM1",len(verts),len(faces),1))
        for face in faces: f.write(struct.pack("<3I",*face))
        f.write(bytes(colors))
        for v in verts: f.write(struct.pack("<3f",*v))

def body_shell():
    # Поперечные сечения образуют пояс кузова, плечо крыла и скат багажника.
    rings = [(-2.05,.78,.78),(-1.80,.92,.91),(-1.36,1.01,1.02),
             (-.79,.98,1.065),(.42,.97,1.085),(1.12,1.04,1.075),
             (1.64,1.02,1.01),(1.93,.89,.94)]
    vertices=[]
    for y,w,top in rings:
        profile=[(-.83,.42),(.83,.42),(.98,.55),(1,.77),(.95,top-.07),
                 (.78,top),(.52,top+.022),(-.52,top+.022),(-.78,top),
                 (-.95,top-.07),(-1,.77),(-.98,.55)]
        vertices.extend((x*w,y,z) for x,z in profile)
    n=len(profile)
    faces=[tuple(range(n))]
    for row in range(len(rings)-1):
        for col in range(n):
            a=row*n+col
            b=row*n+(col+1)%n
            faces.append((a,a+n,b+n,b))
    faces.append(tuple(reversed(range(len(vertices)-n,len(vertices)))))
    mesh=bpy.data.meshes.new("Формованный кузов")
    mesh.from_pydata(vertices,[],faces)
    obj=bpy.data.objects.new("Кузов",mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active=obj
    finish("Кузов",paint,.045)

def twin_cannon():
    """Игровой модуль. Начало координат совпадает с креплением на крыше."""
    graphite=(.18,.205,.225)
    machined=(.55,.59,.60)
    bronze=(.65,.46,.24)
    armor=(.47,.115,.105)
    amber=(1,.63,.18)
    tube("Погон", (0,0,.07), .40,.14,"Z",graphite,48)
    tube("Венец", (0,0,.145), .35,.05,"Z",bronze,48)
    hull("Центральная бронекапсула", [(-.51,.22,.17,.40),(-.32,.27,.16,.53),
         (.20,.30,.16,.54),(.40,.23,.19,.41)], armor)
    box("Светлая полоса", (0,-.04,.545),(.072,.48,.011),cream,.005)
    for side in (-1,1):
        x=side*.32
        hull("Боковая гондола", [(-.72,.145,.29,.47),(-.55,.18,.22,.57),
                     (.16,.18,.20,.56),(.32,.12,.27,.47)],graphite)
        # Смещение отдельной гондолы оставляет просвет между двумя излучателями.
        bpy.context.view_layer.objects.active.location.x=x
        tube("Тепловой кожух",(x,-.89,.43),.121,.82,"Y",graphite,24)
        for y in (-.63,-.75,-.87,-.99):
            tube("Ребро радиатора",(x,y,.43),.136,.043,"Y",machined,16)
        tube("Охристый обод",(x,-1.12,.43),.131,.075,"Y",bronze,24)
        tube("Восьмигранный наконечник",(x,-1.39,.43),.107,.49,"Y",machined,8)
        tube("Тёмная кромка",(x,-1.60,.43),.117,.10,"Y",graphite,8)
        tube("Световой торец",(x,-1.655,.43),.071,.015,"Y",amber,12)
        for y in (-.36,-.22,-.08):
            box("Прорезь верхней панели",(x,y,.565),(.17,.052,.013),tire,.004)
        box("Броневая накладка",(x,.095,.566),(.245,.17,.026),armor)
        box("Габарит",(x,.301,.39),(.14,.018,.033),amber,.005)
        tube("Крышка шарнира",(side*.50,.04,.36),.13,.065,"X",bronze,16)
    for side in (-1,1):
        # Крепёж и световые метки на видимой сзади панели.
        for y in (-.43,.10):
            tube("Заклёпка",(side*.422,y,.572),.027,.018,"Z",machined,8)
        box("Панель индикации",(side*.32,.327,.40),(.20,.034,.06),graphite,.01)
        for k in (-1,0,1):
            box("Секция индикатора",(side*.32+k*.045,.347,.40),(.028,.012,.023),amber,.004)
    setup_module_materials(armor,amber)
    module_collection("TwinCannon",(0,-.56,.32))

def setup_module_materials(armor,amber):
    for mat in bpy.data.materials:
        mat.use_nodes=True
        shader=mat.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value=mat.diffuse_color
        shader.inputs["Metallic"].default_value=.55
        shader.inputs["Roughness"].default_value=.33
        if mat.name==str(armor):
            shader.inputs["Coat Weight"].default_value=.38
        if mat.name==str(amber):
            shader.inputs["Emission Color"].default_value=mat.diffuse_color
            shader.inputs["Emission Strength"].default_value=.8
def module_collection(name, focus):
    for area in bpy.context.screen.areas:
        if area.type=="VIEW_3D":
            view=area.spaces.active
            view.shading.color_type="MATERIAL"
            view.region_3d.view_rotation=Vector((-.6,-1,-.9)).to_track_quat("-Z","Y")
            view.region_3d.view_location=focus
            view.region_3d.view_distance=3.5
    parts=bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(parts)
    for obj in list(bpy.context.scene.objects):
        for old in list(obj.users_collection):
            old.objects.unlink(obj)
        parts.objects.link(obj)

def flame_module():
    graphite=(.15,.18,.20)
    enamel=(.88,.46,.115)
    hot=(1,.60,.21)
    bronze=(.57,.37,.22)
    silver=(.64,.66,.63)
    dark_glass=(.10,.14,.15)
    tube("Поворотная платформа",(0,0,.062),.39,.124,"Z",graphite,40)
    tube("Кольцо платформы",(0,0,.128),.34,.04,"Z",bronze,40)
    hull("Литой корпус",[(-.68,.125,.18,.43),(-.39,.23,.15,.57),
                        (.27,.235,.14,.55),(.41,.19,.19,.43)],graphite)
    box("Верхняя крышка",(0,-.055,.565),(.29,.50,.055),enamel,.023)
    for index in range(3):
        mark=box("Чёрная диагональ",(-.095+index*.094,.005,.595),(.033,.23,.004),graphite,.001)
        mark.rotation_euler.z=.33
    tube("Носовой кожух",(0,-.78,.40),.158,.53,"Y",silver,24)
    tube("Термозащитный обод",(0,-1.15,.40),.192,.43,"Y",bronze,16)
    tube("Тёмное углубление",(0,-1.369,.40),.143,.012,"Y",dark_glass,32)
    tube("Янтарное кольцо",(0,-1.382,.40),.098,.013,"Y",hot,32)
    tube("Торец сопла",(0,-1.392,.40),.062,.018,"Y",graphite,24)
    for y in (-.70,-.82,-.94):
        tube("Пластина радиатора",(0,y,.40),.178,.039,"Y",graphite,20)

    for side in (-1,1):
        x=side*.314
        tank=tube("Боковая колба",(x,.10,.295),.142,.68,"Y",enamel,32)
        tank.modifiers[0].width=.062
        tank.modifiers[0].segments=4
        for y in (-.09,.27):
            tube("Хомут",(x,y,.295),.150,.044,"Y",graphite,28)
        tube("Задняя крышка",(x,.434,.295),.093,.037,"Y",silver,24)
        tube("Контрольное стекло",(x,.455,.295),.060,.018,"Y",dark_glass,24)
        tube("Цветная метка",(x,.466,.295),.026,.007,"Y",hot,16)
        # Декоративные перемычки следуют форме корпуса, силуэт читается сверху.
        curve=bpy.data.curves.new("Защитный жгут","CURVE")
        curve.dimensions="3D"
        curve.bevel_depth=.025
        curve.bevel_resolution=3
        spline=curve.splines.new("BEZIER")
        spline.bezier_points.add(3)
        points=[(x,-.248,.327),(side*.37,-.43,.335),(side*.29,-.58,.42),(side*.13,-.65,.42)]
        for point, position in zip(spline.bezier_points, points):
            point.co=position
            point.handle_left_type=point.handle_right_type="AUTO"
        cable=bpy.data.objects.new("Защитный жгут",curve)
        bpy.context.collection.objects.link(cable)
        curve.materials.append(material_for(graphite))
        bpy.ops.object.select_all(action="DESELECT")
        cable.select_set(True)
        bpy.context.view_layer.objects.active=cable
        bpy.ops.object.convert(target="MESH")
    box("Задняя панель",(0,.437,.324),(.325,.052,.13),graphite)
    for x in (-.083,0,.083):
        box("Индикатор",(x,.468,.337),(.049,.018,.036),hot,.008)
    setup_module_materials(enamel,hot)
    module_collection("FlameModule",(0,-.41,.30))


import sys
single_module = next((name for name in ("twin","flame") if "--"+name in sys.argv), None)
vehicle_stage=True
if not single_module and not (folder/'reconstruction.glb').exists():
    clear()
    body_shell()
    hull("Остекление рубки",[(-.96,.76,1.0,1.04),(-.46,.73,1.0,1.54),(.46,.74,1.0,1.54),(1.04,.80,1.0,1.05)],glass)
    box("Крыша",(0,0,1.55),(1.48,1.09,.10),paint)
    for side in [-1,1]:
        for y in [-1.29,1.24]:
            tube("Внедорожная шина",(side*.96,y,.46),.455,.34,'X',tire,24)
            tube("Диск",(side*1.14,y,.46),.267,.045,'X',steel)
            tube("Ступица",(side*1.17,y,.46),.143,.055,'X',dark,8)
            box("Броня крыла",(side*.95,y,.88),(.38,1.04,.14),dark)
        box("Порог",(side,0,.46),(.17,1.46,.14),steel)
        box("Стойка двери",(side*.72,0,1.26),(.08,.12,.50),paint)
        box("Задний фонарь",(side*.68,1.915,.82),(.40,.065,.115),red)
        box("Передняя фара",(side*.61,-2.035,.71),(.29,.055,.12),cream)
        box("Полоса капота",(side*.51,-1.34,1.005),(.105,.70,.025),cream).rotation_euler.x=.11
        tube("Выхлоп",(side*.75,1.86,.37),.095,.28,'Y',dark)
    for y in [.62,.75,.88]:
        box("Ламели заднего окна",(0,y,1.54-(y-.46)*.81),(1.39,.045,.04),dark)
    for side in [-1,1]:
        # Накладки арок повторяют внешнюю дугу колеса.
        for axle in [-1.29,1.24]:
            vertices=[]
            for step in range(19):
                angle=(step/18)*math.pi
                for radius,outer in [(.46,1.125),(.54,1.135),(.55,.985),(.46,.985)]:
                    vertices.append((side*outer,axle+radius*math.cos(angle),.46+radius*math.sin(angle)))
            faces=[(i+k,i+(k+1)%4,i+4+(k+1)%4,i+4+k) for i in range(0,72,4) for k in range(4)]
            mesh=bpy.data.meshes.new("Арка")
            mesh.from_pydata(vertices,[],faces)
            obj=bpy.data.objects.new("Арка",mesh)
            bpy.context.collection.objects.link(obj)
            bpy.context.view_layer.objects.active=obj
            finish("Расширитель арки",(.26,.28,.29),.01)
        box("Рейлинг крыши",(side*.67,.02,1.61),(.055,.92,.06),steel)
        box("Зеркало",(side*.91,-.52,1.27),(.23,.19,.12),dark,.045)
        box("Стойка зеркала",(side*.78,-.52,1.24),(.18,.07,.05),steel)
        box("Полоса багажника",(side*.43,1.5,1.045),(.15,.77,.012),cream,.004).rotation_euler.x=-.146
        box("Корпус оптики",(side*.66,1.941,.80),(.43,.045,.17),dark)
        for j in range(3):
            box("Секция стоп-сигнала",(side*(.53+.108*j),1.972,.805),(.088,.035,.09),(1,.22,.10),.012)
        box("Отражатель",(side*.87,1.996,.51),(.15,.021,.045),red,.008)
        box("Буфер",(side*.61,2.048,.50),(.18,.10,.22),dark)
        tube("Насадка выхлопа",(side*.75,2.01,.37),.103,.10,'Y',steel,32)
        tube("Срез выхлопа",(side*.75,2.064,.37),.077,.012,'Y',tire,32)
        box("Защита фонаря",(side*.91,1.92,.78),(.065,.075,.21),dark)
        box("Ручка двери",(side*.95,.31,1.015),(.055,.22,.045),steel)
    box("Силовой бампер",(0,1.965,.51),(1.98,.19,.20),steel)
    box("Углубление номера",(0,1.95,.76),(.55,.045,.185),dark)
    box("Номер",(0,1.98,.76),(.42,.022,.12),cream)
    box("Кромка крышки",(0,1.84,.99),(1.53,.11,.065),paint)
    for side in [-1,1]:
        box("Замок багажника",(side*.70,1.60,1.04),(.07,.13,.035),steel)
        box("Продольное ребро",(side*.88,.07,1.08),(.045,.98,.035),paint)

    tube("Основание крепления",(0,-.05,1.63),.32,.10,'Z',dark)
    socket=(0,-.05,1.68)
    bpy.ops.object.empty_add(type='ARROWS',location=socket)
    bpy.context.object.name="WeaponSocket"
    origin=(0,0,.78)
    save("car",origin)
    save("car_blue",origin,True)
    with (assets/"mount.plist").open("wb") as f:
        plistlib.dump(dict(offset=[(socket[i]-origin[i])/scale for i in range(3)]),f)

vehicle_stage=False
for name in ([single_module] if single_module else ["machine_gun","twin","scatter","flame","rocket","laser"]):
    clear()
    if name in ("twin","flame"):
        (twin_cannon if name=="twin" else flame_module)()
        save(name)
        continue
    tube("Поворотный узел",(0,0,.09),.24,.18,'Z',steel)
    box("Корпус модуля",(0,-.06,.32),(.46,.70,.34),dark,.06)
    box("Крышка",(0,.0,.51),(.39,.51,.065),steel)
    if name in ("machine_gun","scatter"):
        offsets=[0] if name=="machine_gun" else [-.16,.16]
        for x in offsets:
            tube("Кожух",(x,-.52,.36),.105,.56,'Y',steel)
            tube("Ствол",(x,-.94,.36),.10 if name=="scatter" else .062,.34 if name=="scatter" else .55,'Y',dark)
            tube("Наконечник",(x,-1.08 if name=="scatter" else -1.19,.36),.13 if name=="scatter" else .089,.13,'Y',steel)
        box("Боковой короб",(.31,.04,.32),(.22,.42,.32),(.43,.45,.28))
    elif name=="rocket":
        for x in [-.18,.18]:
            for z in [.30,.56]: tube("Кассета",(x,-.38,z),.16,1.12,'Y',(.37,.42,.29))
    else:
        tube("Эмиттер",(0,-.66,.36),.16,.90,'Y',steel)
        accent=(.14,.84,.97)
        for y in [-.45,-.65,-.85,-1.05]: tube("Цветная секция",(0,y,.36),.17,.07,'Y',accent)
    save(name)

if not single_module and (folder/'reconstruction.glb').exists():
    import runpy
    runpy.run_path(str(folder/'import_reconstruction.py'),run_name='__main__')

# Сборочные сцены используют те же съёмные модули, что и игра.
for name, collection, label in (("twin","TwinCannon","Двойная пушка"),
                                ("flame","FlameModule","Огнемёт")):
    if single_module and name != single_module:
        continue
    bpy.ops.wm.open_mainfile(filepath=str(folder/"car.blend"))
    with bpy.data.libraries.load(str(folder/(name+".blend")), link=True, relative=True) as (_, target):
        target.collections=[collection]
    mount=bpy.data.objects.new(label,None)
    bpy.context.scene.collection.objects.link(mount)
    mount.instance_type="COLLECTION"
    mount.instance_collection=target.collections[0]
    mount.parent=bpy.data.objects["WeaponSocket"]
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(folder/("interceptor_"+name+".blend")))
