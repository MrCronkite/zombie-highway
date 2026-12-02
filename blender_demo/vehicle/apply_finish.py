"""Запуск из Blender с открытой car.blend. Сохраняет сетку, крепление и оба облика."""
from pathlib import Path
import struct

import bpy
import numpy as np
from mathutils.bvhtree import BVHTree
from mathutils import Vector

folder = Path(__file__).resolve().parent
assets = folder.parents[1] / "assets/vehicle"
body = next(o for o in bpy.context.scene.objects if o.type == "MESH")
mesh = body.data
xyz = np.array([v.co[:] for v in mesh.vertices])
mesh.calc_loop_triangles()
faces = np.array([t.vertices[:] for t in mesh.loop_triangles], dtype="<u4")
cam = Vector((0,.54,.84)).normalized()
screen = np.column_stack((-xyz[:,0], .84*xyz[:,2]-.54*xyz[:,1]))
lo,hi = screen.min(axis=0),screen.max(axis=0)
art = bpy.data.images.load(str(folder/"interceptor_finish.png"),check_existing=True)
art.pack()
width,height=art.size
rgba=np.empty((height,width,4),dtype='f4')
art.pixels.foreach_get(rgba.ravel())
silhouette=rgba[:,:,3]>.52
rows=np.where(silhouette.any(axis=1))[0]
left=silhouette.argmax(axis=1)
right=width-1-silhouette[:,::-1].argmax(axis=1)

# Совмещаем края силуэта построчно, чтобы лак и стекло не «съезжали» на обочину.
stations=np.linspace(lo[1],hi[1],256)
half=[]
for value in stations:
    band=np.abs(screen[:,1]-value)<.016
    half.append(np.max(np.abs(screen[band,0])) if np.any(band) else np.nan)
half=np.array(half)
valid=np.isfinite(half)
half=np.interp(stations,stations[valid],half[valid])
horizontal=np.clip(.5+.5*screen[:,0]/np.maximum(.001,np.interp(screen[:,1],stations,half)),0,1)
vertical=(screen[:,1]-lo[1])/(hi[1]-lo[1])
v=np.interp(vertical,[0,1],[rows[0]+1,rows[-1]-1])
l=np.interp(v,rows,left[rows])+1
r=np.interp(v,rows,right[rows])-1
u=l+(r-l)*horizontal
uv=np.clip(np.stack(((u+.5)/width,(v+.5)/height),axis=1),0,1)
# Тыльная сторона, днище и поверхности под крыльями сохраняют исходный материал.
tree=BVHTree.FromPolygons(xyz.tolist(),faces.tolist(),all_triangles=True)
weight=np.empty(len(xyz),dtype='f4')
for i,vert in enumerate(mesh.vertices):
    facing=vert.normal.dot(cam)
    covered=tree.ray_cast(vert.co+cam*.012,cam,8)[0] is not None
    weight[i]=0 if covered else np.clip(abs(facing)*8+.45,0,1)
layer=mesh.uv_layers.get("FinishUV") or mesh.uv_layers.new(name="FinishUV")
loops=np.array([loop.vertex_index for loop in mesh.loops])
layer.data.foreach_set("uv",uv[loops].astype('f4').ravel())
mask=mesh.attributes.get("FinishVisibility") or mesh.attributes.new("FinishVisibility","FLOAT","POINT")
mask.data.foreach_set("value",weight)
mat=mesh.materials[0]
nodes=mat.node_tree.nodes
links=mat.node_tree.links
shader=next(n for n in nodes if n.type=="BSDF_PRINCIPLED")
base=next(n for n in nodes if n.type=="VERTEX_COLOR")
def node(kind,name):
    n=nodes.get(name) or nodes.new(kind)
    n.name=n.label=name
    return n
coords=node("ShaderNodeUVMap","Развёртка кузова")
coords.uv_map=layer.name
image=node("ShaderNodeTexImage","Лак, металл и стекло")
image.image=art
links.new(coords.outputs["UV"],image.inputs["Vector"])
factor=node("ShaderNodeAttribute","Видимость покрытия")
factor.attribute_name=mask.name
mix=node("ShaderNodeMixRGB","Покрытие кузова")
links.new(factor.outputs["Fac"],mix.inputs[0])
links.new(base.outputs["Color"],mix.inputs[1])
links.new(image.outputs["Color"],mix.inputs[2])
links.new(mix.outputs[0],shader.inputs["Base Color"])
nodes.active=image
shader.inputs["Coat Weight"].default_value=.28
shader.inputs["Coat Roughness"].default_value=.27
if not art.packed_file: raise ValueError("Текстура не упакована")
# Те же UV и цвет в игровом рендерере. PNG в Blender хранится в линейном пространстве.
linear=np.clip(rgba[:,:,:3],0,1)
srgb=np.where(linear<=.0031308,12.92*linear,1.055*linear**(1/2.4)-.055)
red,green,blue=srgb.transpose(2,0,1)
paint=np.clip((red-green-.06)*5,0,1)*np.clip((red-blue)*6,0,1)
# Узкие насыщенные красные фонари оставляем красными у обоих вариантов.
paint*=np.clip((green+.025)/(red+.001)*5-.45,0,1)
alt=np.stack((green*.84,red*.77,red*1.04),axis=-1)
coords=np.column_stack((uv,weight)).astype('<f4')
for name,color in [('car',srgb),('car_blue',srgb+(alt-srgb)*paint[:,:,None])]:
    dest=assets/(name+'.mesh')
    raw=dest.read_bytes()
    magic,n,tri,frames=struct.unpack_from('<4sIII',raw)
    assert n==len(mesh.vertices) and tri==len(faces) and frames==1
    offset=24 if magic==b'ZHM2' else 16
    length=tri*12+n*15
    payload=raw[offset:offset+length]
    rgb=(np.clip(color,0,1)*255+.5).astype('u1')
    new=struct.pack('<4sIIIII',b'ZHM2',n,tri,frames,width,height)+payload+coords.tobytes()+rgb.tobytes()
    tmp=dest.with_suffix('.tmp')
    tmp.write_bytes(new)
    tmp.replace(dest)
for area in bpy.context.screen.areas:
    if area.type == "VIEW_3D":
        view = area.spaces.active
        view.shading.type = "MATERIAL"
        view.region_3d.view_rotation = (-cam).to_track_quat("-Z","Y")
        view.region_3d.view_location = (0,0,.76)
        view.region_3d.view_distance = 6.6
        view.region_3d.view_perspective = "ORTHO"
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(folder/'car.blend'))
