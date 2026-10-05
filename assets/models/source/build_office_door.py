import bpy
import math
import random
from mathutils import Vector
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
random.seed(51)

# Four original low-resolution material swatches in one texture atlas.
image = bpy.data.images.new('OfficeDoorAtlas', width=256, height=256, alpha=True)
pixels = []
colors = [(71, 48, 33), (36, 40, 36), (99, 99, 87), (45, 30, 22)]
for y in range(256):
    for x in range(256):
        patch = (x // 128) + 2 * (y // 128)
        base = colors[patch]
        noise = random.randint(-7, 7)
        if patch in (0, 3):
            noise += int(3 * math.sin(x * 0.47) + 2 * math.sin(x * 1.3))
            if random.random() < 0.003:
                noise += 20
        elif random.random() < 0.018:
            noise += random.choice([-14, 17])
        pixels.extend([max(0, min(255, c + noise)) / 255 for c in base] + [1])
image.pixels = pixels
image.filepath_raw = str(ROOT / 'OfficeDoor.png')
image.file_format = 'PNG'
image.save()
material = bpy.data.materials.new('OfficeDoorPaint')
material.use_nodes = True
bsdf = material.node_tree.nodes.get('Principled BSDF')
bsdf.inputs['Roughness'].default_value = 0.84
tex = material.node_tree.nodes.new('ShaderNodeTexImage')
tex.image = image
tex.interpolation = 'Closest'
material.node_tree.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])

def empty(name, location=(0, 0, 0), parent=None):
    ob = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(ob)
    ob.parent = parent
    ob.location = location
    return ob

root = empty('OfficeDoor')
frame = empty('Frame', parent=root)
leaf = empty('DoorLeaf', (-0.45, 0, 0), root)

def finish(ob, name, swatch, parent):
    ob.name = name
    ob.parent = parent
    ob.data.materials.append(material)
    for uv in ob.data.uv_layers.active.data:
        uv.uv.x = ((swatch % 2) * 128 + 2 + uv.uv.x * 124) / 256
        uv.uv.y = ((swatch // 2) * 128 + 2 + uv.uv.y * 124) / 256
    return ob

def box(name, location, dimensions, swatch, parent):
    bpy.ops.mesh.primitive_cube_add(size=1, location=location)
    ob = bpy.context.object
    ob.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(ob, name, swatch, parent)

def cylinder(name, location, radius, depth, swatch, parent, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=radius, depth=depth, location=location, rotation=rotation)
    return finish(bpy.context.object, name, swatch, parent)

# Clear opening 0.92 x 2.08 m. Root stands on the floor, front faces Blender -Y.
box('FrameLeft', (-0.50, 0, 1.10), (0.08, 0.18, 2.20), 1, frame)
box('FrameRight', (0.50, 0, 1.10), (0.08, 0.18, 2.20), 1, frame)
box('FrameTop', (0, 0, 2.16), (0.92, 0.18, 0.08), 1, frame)
box('Threshold', (0, 0, 0.014), (0.92, 0.19, 0.028), 2, frame)
box('StrikePlate', (0.458, -0.005, 1.02), (0.007, 0.075, 0.14), 2, frame)

# Mesh coordinates are relative to the hinge pivot, so DoorLeaf can rotate.
box('LeafSlab', (0.45, 0, 1.063), (0.90, 0.065, 2.05), 0, leaf)
box('FrontInset', (0.45, -0.035, 1.075), (0.79, 0.008, 1.89), 3, leaf)
box('BackInset', (0.45, 0.035, 1.075), (0.79, 0.008, 1.89), 3, leaf)
box('KickPlate', (0.45, -0.042, 0.18), (0.81, 0.007, 0.17), 1, leaf)
for z in (0.30, 1.83):
    cylinder('Hinge_%d' % int(z * 100), (0.003, -0.044, z), 0.016, 0.14, 2, leaf)
for side in (-1, 1):
    y = side * 0.044
    box('HandlePlate' + str(side), (0.79, y, 1.03), (0.05, 0.012, 0.18), 2, leaf)
    cylinder('HandleStem' + str(side), (0.79, side * 0.07, 1.075), 0.014, 0.06, 2, leaf, (math.pi / 2, 0, 0))
    box('HandleLever' + str(side), (0.738, side * 0.097, 1.075), (0.115, 0.023, 0.023), 2, leaf)
    box('Keyhole' + str(side), (0.79, side * 0.052, 0.989), (0.009, 0.003, 0.023), 1, leaf)

# Export only the model; preview lighting and camera stay in the source file.
bpy.ops.object.select_all(action='DESELECT')
for ob in bpy.context.scene.objects:
    if ob.type in {'MESH', 'EMPTY'}:
        ob.select_set(True)
bpy.context.view_layer.objects.active = root
bpy.ops.export_scene.gltf(filepath=str(ROOT / 'OfficeDoor.glb'), export_format='GLB', use_selection=True, export_yup=True)

scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.samples = 24
scene.render.resolution_x = 640
scene.render.resolution_y = 800
scene.render.resolution_percentage = 100
scene.world.color = (0.10, 0.10, 0.10)
bpy.ops.object.camera_add(location=(3.05, -5.2, 2.55))
camera = bpy.context.object
camera.name = 'PreviewCamera'
camera.rotation_euler = (Vector((0, 0, 1.10)) - camera.location).to_track_quat('-Z', 'Y').to_euler()
camera.data.type = 'ORTHO'
camera.data.ortho_scale = 2.80
scene.camera = camera
for name, loc, power, size in [('Key', (1, -3, 4), 500, 3), ('Fill', (-3, -1, 2), 150, 3)]:
    bpy.ops.object.light_add(type='AREA', location=loc)
    light = bpy.context.object
    light.name = name
    light.data.energy = power
    light.data.shape = 'DISK'
    light.data.size = size
    light.rotation_euler = (Vector((0, 0, 1)) - light.location).to_track_quat('-Z', 'Y').to_euler()
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / 'source' / 'OfficeDoor.blend'))
scene.render.filepath = str(ROOT.parents[1] / 'docs' / 'previews' / 'office_door_model.png')
bpy.ops.render.render(write_still=True)
print('OfficeDoor generated and exported')
