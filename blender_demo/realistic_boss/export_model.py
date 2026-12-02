"""Экспорт геометрии походки из открытого zombie_boss_game.blend."""
from pathlib import Path
import struct
import bpy
import numpy as np

scene = bpy.context.scene
actor = next(o for o in scene.objects if o.name.startswith("Boss_reconstructed_mesh"))
reference = next(i for i in bpy.data.images if "boss_front_reference" in i.name)
width, height = reference.size
pixels = np.empty(width * height * 4, np.float32)
reference.pixels.foreach_get(pixels)
pixels = pixels.reshape(height, width, 4)
poses = []
for frame in range(1, 13):
    scene.frame_set(frame)
    obj = actor.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = obj.data
    xyz = np.array([obj.matrix_world @ v.co for v in mesh.vertices], np.float32)
    mesh.calc_loop_triangles()
    indices = np.array([tuple(t.vertices) for t in mesh.loop_triangles], dtype="<u4")
    if not poses:
        triangles = indices
        center = (xyz.max(axis=0) + xyz.min(axis=0)) / 2
        span = np.ptp(xyz, axis=0).max()
        colors = np.full((len(xyz), 3), .16, dtype=np.float32)
        attribute = mesh.color_attributes.active_color
        if attribute and attribute.domain == "POINT":
            colors[:] = [c.color[:3] for c in attribute.data]
        elif attribute and attribute.domain == "CORNER":
            for loop in mesh.loops:
                colors[loop.vertex_index] = attribute.data[loop.index].color[:3]
        normals = np.array([obj.matrix_world.to_3x3().inverted().transposed() @ v.normal for v in mesh.vertices])
        normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-8)
        uv = mesh.uv_layers["FrontProjection"]
        for loop in mesh.loops:
            i = loop.vertex_index
            if normals[i, 1] > .05:
                u, v = uv.data[loop.index].uv
                texel = pixels[min(height-1,max(0,int(v*height))), min(width-1,max(0,int(u*width)))]
                colors[i] = colors[i] * (1-texel[3]) + texel[:3] * texel[3]
        light = .68 + .55 * np.maximum(0, normals @ np.array([-.45,.55,.70]))
        rgb = (255 * np.clip(colors * light[:,None], 0, 1)**(1/2.2)).astype("u1")
    elif not np.array_equal(indices, triangles):
        raise ValueError("Topology changed between poses")
    poses.append((xyz-center)/span)
out = Path(__file__).resolve().parents[2] / "assets" / "boss_3d" / "boss.mesh"
with out.open("wb") as f:
    f.write(struct.pack("<4sIII", b"ZHM1", len(xyz), len(triangles), len(poses)))
    f.write(triangles.tobytes())
    f.write(rgb.tobytes())
    f.write(np.asarray(poses, dtype="<f4").tobytes())
print(out, len(xyz), "vertices,", len(triangles), "triangles, pose delta", np.max(np.abs(poses[0]-poses[3])))
