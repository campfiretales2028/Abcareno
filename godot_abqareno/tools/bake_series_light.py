"""blender -b --factory-startup -P tools/bake_series_light.py (Blender 4.3)."""
from pathlib import Path
import bpy
from mathutils import Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 24
scene.cycles.max_bounces = 1
scene.cycles.use_denoising = True
scene.render.resolution_x, scene.render.resolution_y = 768, 432
scene.render.resolution_percentage = 100
scene.view_settings.view_transform = "Standard"
scene.render.image_settings.color_mode = "RGB"
scene.render.filepath = str(Path(__file__).resolve().parents[1] / "assets/conductors/workshop_light.png")
scene.world = bpy.data.worlds.new("Cool vault fill")
scene.world.color = (0.43, 0.51, 0.66)

# Orthographic receiver in the actors' plane. 100 Godot units = one metre.
bpy.ops.object.camera_add(location=(0, 0, 12))
scene.camera = bpy.context.object
scene.camera.data.type = "ORTHO"
scene.camera.data.ortho_scale = 19.2
bpy.ops.mesh.primitive_plane_add(size=32)
receiver = bpy.context.object
material = bpy.data.materials.new("Matte plaster")
material.use_nodes = True
material.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.94, 0.94, 0.94, 1)
receiver.data.materials.append(material)

def light(name, pos, color, power, radius, aim=None):
    data = bpy.data.lights.new(name, "AREA" if aim else "POINT")
    data.energy, data.color = power, color
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    obj.location = pos
    if aim:
        data.shape, data.size = "DISK", radius
        obj.rotation_euler = (Vector(aim) - obj.location).to_track_quat("-Z", "Y").to_euler()
    else:
        data.shadow_soft_size = radius

light("Sun through arch", (3.3, 1.0, 5.5), (1, .68, .39), 170, 4.0, (0, -2, 0))
light("Hanging bulb", (-2.76, 2.67, 1.5), (1, .52, .18), 38, .6)
light("Workshop lamp", (-.89, 1.95, 1.4), (1, .60, .26), 32, .55)
light("Reflected floor light", (-2.8, -2.7, 2.7), (1, .72, .42), 35, 3.2, (-2.8, -1, 0))

# Off-camera masonry shapes break the key into a soft pool on the walkway.
for x in (-3.7, 6.6):
    bpy.ops.mesh.primitive_cube_add(location=(x, 0, 2.7), scale=(2.2, 7, .15))
    bpy.context.object.visible_camera = False
bpy.ops.render.render(write_still=True)
