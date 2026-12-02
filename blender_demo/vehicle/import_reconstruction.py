"""Импорт цветной реконструкции и выравнивание корпуса для игровой камеры."""
import bpy
import numpy as np
import struct
import plistlib
from pathlib import Path
from mathutils import Matrix
folder = Path(__file__).resolve().parent
assets = folder.parents[1] / "assets/vehicle"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.import_scene.gltf(filepath=str(folder/"reconstruction.glb"))
obj = next(o for o in bpy.context.scene.objects if o.type=="MESH")
mesh = obj.data
# Оси реконструкции переводим в систему предыдущих моделей Blender.
basis = Matrix(((0,0,-1,0),(1,0,0,0),(0,-1,0,0),(0,0,0,1)))
mesh.transform(basis @ obj.matrix_world)
obj.parent = None
obj.matrix_world = Matrix.Identity(4)
xyz = np.array([v.co[:] for v in mesh.vertices])
center = np.median(xyz,axis=0)
xyz -= center
# Длинная ось кузова задаёт направление движения независимо от ракурса рисунка.
_, axes = np.linalg.eigh(np.cov(xyz.T))
up=axes[:,0]
if up[2]<0: up *= -1
ground=xyz - np.outer(xyz@up,up)
attr=mesh.color_attributes.active_color or mesh.color_attributes[0]
color=np.zeros((len(xyz),3))
if attr.domain=="CORNER":
    color[[l.vertex_index for l in mesh.loops]]=[c.color_srgb[:3] for c in attr.data]
else:
    color[:]=[c.color_srgb[:3] for c in attr.data]
# Парные красные фонари позволяют найти поперечную ось даже на косом референсе.
r,g,b=color.T
strength=r-np.maximum(g,b)
tail=ground[strength>np.percentile(strength,99.5)]
_,lamp_axes=np.linalg.eigh(np.cov(tail.T))
width=lamp_axes[:,-1]
rear=np.cross(up,width)
if rear @ tail.mean(axis=0)<0: rear *= -1
width=np.cross(rear,up)
x,y,z=xyz@width,xyz@rear,xyz@up
print('Lamp geometry',len(tail),np.linalg.eigvalsh(np.cov(tail.T)),'axis',rear,'up',up)
def fit(v,span):
    lo,hi=np.percentile(v,[.1,99.9])
    return np.clip((v-lo)/(hi-lo),0,1)*span
y=fit(y,4.45)-2.225
z=fit(z,1.53)
# Выравниваем колею и придаём задним крыльям более широкую постановку.
sections=np.linspace(-2.2,2.2,20)
middles=[]; widths=[]
for station in sections:
    strip=x[np.abs(y-station)<.17]
    lo,hi=np.percentile(strip,[1,99])
    middles.append((hi+lo)*.5)
    widths.append((hi-lo)*.5)
x=(x-np.interp(y,sections,middles))/np.median(widths[4:-4])
x *= np.interp(y,[-2.225,-1.20,.40,1.45,2.225],[.86,.97,1.06,1.20,1.25])
coords=np.stack((x,y,z),axis=1).astype(np.float32)
mesh.vertices.foreach_set("co",coords.ravel())
mesh.update()
obj.name="Interceptor • кузов"
bpy.context.view_layer.objects.active=obj
obj.select_set(True)
# Берём одну половину реконструкции для симметричных крыльев, стекла и колёс.
mirror = obj.modifiers.new("Симметрия кузова","MIRROR")
mirror.use_bisect_axis[0] = True
mirror.use_clip = True
bpy.ops.object.modifier_apply(modifier=mirror.name)
mesh=obj.data
if len(mesh.vertices)>86000:
    mod=obj.modifiers.new("Игровая плотность","DECIMATE")
    mod.ratio=80000/len(mesh.vertices)
    bpy.ops.object.modifier_apply(modifier=mod.name)
mesh=obj.data
xyz=np.array([v.co[:] for v in mesh.vertices])
mesh.calc_loop_triangles()
faces=np.array([t.vertices[:] for t in mesh.loop_triangles],dtype="<u4")
attr=mesh.color_attributes.active_color or mesh.color_attributes[0]
if attr.domain=="POINT":
    rgb=np.array([c.color[:3] for c in attr.data])
else:
    rgb=np.zeros((len(xyz),3))
    rgb[[l.vertex_index for l in mesh.loops]]=np.array([c.color[:3] for c in attr.data])
# Усиливаем лак и восстанавливаем две полосы на обращённых вверх окрашенных панелях.
normals=np.array([v.normal[:] for v in mesh.vertices])
warm=rgb[:,0]-rgb[:,2]
paint=np.clip((warm-.035)*12,0,1)*np.clip((rgb[:,0]-.14)*8,0,1)
rgb[:,1:] *= 1-.26*paint[:,None]
rgb[:,0] = np.clip(rgb[:,0]*(1+.12*paint),0,1)
stripe=np.clip((.065-abs(abs(xyz[:,0])-.15))/.018,0,1)
stripe*=np.clip((normals[:,2]-.32)*3,0,1)*paint*np.clip((xyz[:,2]-.65)*8,0,1)
ivory=np.array([.86,.77,.60])*np.clip(.7+.3*normals[:,2:],.58,1)
rgb=rgb*(1-stripe[:,None])+ivory*stripe[:,None]
# Материал в Blender и цвет в движке используют одну палитру.
finish=mesh.color_attributes.new(name="GamePaint",type="BYTE_COLOR",domain="POINT")
rgba=np.column_stack([rgb,np.ones(len(rgb))]).astype(np.float32)
finish.data.foreach_set("color_srgb",rgba.ravel())
mat=bpy.data.materials.new("Оксидно-красный лак и металл")
mat.use_nodes=True
shader=mat.node_tree.nodes.get("Principled BSDF")
vertex=mat.node_tree.nodes.new("ShaderNodeVertexColor")
vertex.layer_name=finish.name
mat.node_tree.links.new(vertex.outputs["Color"],shader.inputs["Base Color"])
shader.inputs["Roughness"].default_value=.36
mesh.materials.clear()
mesh.materials.append(mat)
for area in bpy.context.screen.areas:
    if area.type=="VIEW_3D":
        area.spaces.active.shading.color_type="VERTEX"
mesh.color_attributes.active_color=finish
# Цвета реконструкции содержат освещение исходного рисунка.
red=rgb[:,0]; green=rgb[:,1]; blue=rgb[:,2]
metal=np.clip((red-green-.025)*4,0,1)*np.clip((red-blue)*5,0,1)
blue_rgb=rgb*(1-metal[:,None])+np.stack([green*.86,red*.76,red*1.03],axis=1)*metal[:,None]
origin=np.array([0,0,.76])
for name,color in [('car',rgb),('car_blue',blue_rgb)]:
    with (assets/(name+'.mesh')).open('wb') as f:
        f.write(struct.pack('<4sIII',b'ZHM1',len(xyz),len(faces),1))
        f.write(faces.tobytes())
        f.write((np.clip(color,0,1)*255).astype('u1').tobytes())
        f.write(((xyz-origin)/4.6).astype('<f4').tobytes())
roof=xyz[(abs(xyz[:,0])<.30)&(abs(xyz[:,1])<.35)]
socket=np.array([0,0,np.percentile(roof[:,2],99)])
bpy.ops.object.empty_add(type='ARROWS',location=socket)
bpy.context.object.name='WeaponSocket'
with (assets/'mount.plist').open('wb') as f: plistlib.dump(dict(offset=((socket-origin)/4.6).tolist()),f)
bpy.ops.wm.save_as_mainfile(filepath=str(folder/'car.blend'))
print("Dimensions",xyz.max(axis=0)-xyz.min(axis=0),"socket",socket,"mesh",len(xyz),len(faces))

# Повторный экспорт кузова также применяет его игровую текстуру.
if (folder/"interceptor_finish.png").exists():
    import runpy
    runpy.run_path(str(folder/"apply_finish.py"),run_name="__main__")
