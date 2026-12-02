bl_info = {
    "name": "Локальный TripoSR",
    "description": "Создание цветной 3D-сетки из картинки на этом компьютере",
    "author": "Zombie Highway",
    "version": (1, 0, 0),
    "blender": (5, 3, 0),
    "location": "3D Viewport > Sidebar > TripoSR",
    "category": "3D View",
}
import os
import subprocess
import tempfile
from pathlib import Path

import bpy
from bpy.app.handlers import persistent
from mathutils import Vector

_job = None
_status = ""


class TripoPreferences(bpy.types.AddonPreferences):
    bl_idname = __package__
    runtime: bpy.props.StringProperty(name="Папка окружения TripoSR", subtype="DIR_PATH")

    def draw(self, context):
        self.layout.prop(self, "runtime")


def redraw():
    for window in bpy.context.window_manager.windows:
        for area in window.screen.areas:
            if area.type == "VIEW_3D":
                area.tag_redraw()


@persistent
def stop_job(*_):
    global _job, _status
    if _job:
        process, temp, *_ = _job
        process.kill()
        process.wait()
        temp.cleanup()
        _job = None
    if bpy.app.timers.is_registered(poll):
        bpy.app.timers.unregister(poll)
    _status = ""


def poll():
    global _job, _status
    if not _job:
        return None
    process, temp, source, scene, layer, anchor = _job
    if process.poll() is None:
        return .4
    folder = Path(temp.name)
    try:
        if process.returncode:
            lines = (folder/"worker.log").read_text(errors="replace").strip().splitlines()
            raise RuntimeError(lines[-1] if lines else f"Код выхода {process.returncode}")
        with bpy.context.temp_override(scene=scene, view_layer=layer):
            before = set(scene.objects)
            result = bpy.ops.import_scene.gltf(filepath=str(folder/"model.glb"))
            if "FINISHED" not in result:
                raise RuntimeError("Blender не смог импортировать GLB")
            added = set(scene.objects) - before
            meshes = [o for o in added if o.type == "MESH"]
            for obj in meshes:
                obj.name = source.stem
            if not meshes:
                raise RuntimeError("Не найдена импортированная сетка")
            corners = [o.matrix_world @ Vector(p) for o in meshes for p in o.bound_box]
            low = Vector(tuple(min(p[k] for p in corners) for k in range(3)))
            high = Vector(tuple(max(p[k] for p in corners) for k in range(3)))
            offset = anchor - Vector((low.x, (low.y + high.y)/2, low.z))
            for obj in added:
                if obj.parent not in added:
                    obj.location += offset
        _status = "Добавлено в сцену: " + source.stem
    except Exception as error:
        _status = "Ошибка: " + str(error)
        print("TripoSR:", error)
    finally:
        temp.cleanup()
        _job = None
    redraw()
    return None


class TripoGenerate(bpy.types.Operator):
    bl_idname = "local_triposr.generate"
    bl_label = "Создать 3D-модель"

    @classmethod
    def poll(cls, context):
        return _job is None and context.mode == "OBJECT"

    def execute(self, context):
        global _job, _status
        scene = context.scene
        source = Path(bpy.path.abspath(scene.triposr_image))
        runtime = Path(bpy.path.abspath(context.preferences.addons[__package__].preferences.runtime))
        if not source.is_file():
            self.report({"ERROR"}, "Выберите файл изображения")
            return {"CANCELLED"}
        python = runtime/"venv/bin/python"
        if not python.is_file() or not (runtime/"model/model.ckpt").is_file():
            self.report({"ERROR"}, "Проверьте папку окружения в настройках дополнения")
            return {"CANCELLED"}
        temp = tempfile.TemporaryDirectory(prefix="blender-triposr-")
        folder = Path(temp.name)
        env = dict(os.environ, HF_HOME=str(runtime/"hf-cache"), HF_HUB_OFFLINE="1",
                   PYTHONPATH=str(runtime/"TripoSR"), PYTHONNOUSERSITE="1")
        env.pop("PYTHONHOME", None)
        try:
            with (folder/"worker.log").open("w") as log:
                process = subprocess.Popen([str(python), str(Path(__file__).with_name("worker.py")),
                                            str(source.resolve()), str(folder/"model.glb"), str(runtime)],
                                           env=env, stdout=log, stderr=subprocess.STDOUT)
        except OSError as error:
            temp.cleanup()
            self.report({"ERROR"}, str(error))
            return {"CANCELLED"}
        selected = [obj for obj in context.selected_objects if obj.type == "MESH"]
        anchor = scene.cursor.location.copy()
        if selected:
            corners = [obj.matrix_world @ Vector(p) for obj in selected for p in obj.bound_box]
            anchor = Vector((max(p.x for p in corners) + .25,
                             (max(p.y for p in corners) + min(p.y for p in corners))/2,
                             min(p.z for p in corners)))
        _job = process, temp, source, scene, context.view_layer, anchor
        _status = "Генерация модели…"
        bpy.app.timers.register(poll, first_interval=.4)
        redraw()
        return {"FINISHED"}


class TripoPanel(bpy.types.Panel):
    bl_label = "Модель из изображения"
    bl_idname = "TRIPOSR_PT_image"
    bl_space_type = "VIEW_3D"
    bl_region_type = "UI"
    bl_category = "TripoSR"

    def draw(self, context):
        self.layout.prop(context.scene, "triposr_image")
        self.layout.label(text="Лучше всего — один объект на прозрачном фоне.")
        self.layout.operator(TripoGenerate.bl_idname, icon="MESH_DATA")
        if _status:
            self.layout.label(text=_status)


classes = (TripoPreferences, TripoGenerate, TripoPanel)


def register():
    for cls in classes:
        bpy.utils.register_class(cls)
    bpy.types.Scene.triposr_image = bpy.props.StringProperty(name="Картинка", subtype="FILE_PATH")
    bpy.app.handlers.load_pre.append(stop_job)


def unregister():
    stop_job()
    bpy.app.handlers.load_pre.remove(stop_job)
    del bpy.types.Scene.triposr_image
    for cls in reversed(classes):
        bpy.utils.unregister_class(cls)
