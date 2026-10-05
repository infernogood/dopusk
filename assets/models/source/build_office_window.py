import bpy
import math
import random
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
random.seed(73)
image = bpy.data.images.new('WindowPaint', width=128, height=128, alpha=True)
pixels = []
for y in range(128):
    for x in range(128):
        base = (36, 39, 36) if x < 64 else (38, 44, 48)
        noise = random.randint(-4, 4)
        if random.random() < 0.012:
            noise += 11
        pixels.extend([max(0, c + noise) / 255 for c in base] + [1])
image.pixels = pixels
image.filepath_raw = str(ROOT / 'OfficeWindow.png')
image.file_format = 'PNG'
image.save()
image.pack()
mat = bpy.data.materials.new('WindowPaint')
mat.use_nodes = True
shader = mat.node_tree.nodes.get('Principled BSDF')
shader.inputs['Roughness'].default_value = 0.88
tex = mat.node_tree.nodes.new('ShaderNodeTexImage')
tex.image = image
tex.interpolation = 'Closest'
mat.node_tree.links.new(tex.outputs['Color'], shader.inputs['Base Color'])

def group(name, parent=None):
    ob = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(ob)
    ob.parent = parent
    return ob
root = group('OfficeWindow')
frame = group('Frame', root)
blinds = group('Blinds', root)

def box(name, loc, dimensions, parent, swatch=0, angle=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    ob = bpy.context.object
    ob.name = name
    ob.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    ob.rotation_euler.x = angle
    ob.parent = parent
    ob.data.materials.append(mat)
    for uv in ob.data.uv_layers.active.data:
        uv.uv.x = (swatch * 64 + 2 + uv.uv.x * 60) / 128
        uv.uv.y = (2 + uv.uv.y * 124) / 128
    return ob

# Origin at the bottom middle. Front faces Blender -Y / Godot +Z.
box('FrameLeft', (-0.85, 0, 0.90), (0.10, 0.15, 1.80), frame)
box('FrameRight', (0.85, 0, 0.90), (0.10, 0.15, 1.80), frame)
box('FrameTop', (0, 0, 1.75), (1.60, 0.15, 0.10), frame)
box('FrameBottom', (0, 0, 0.05), (1.60, 0.15, 0.10), frame)
box('Sill', (0, -0.085, 0.015), (1.94, 0.32, 0.05), frame)
box('CenterMullion', (0, 0.01, 0.90), (0.055, 0.075, 1.60), frame)
box('TopRail', (0, -0.105, 1.68), (1.67, 0.085, 0.085), blinds)
for i in range(19):
    box('Slat_%02d' % (i + 1), (0, -0.11, 0.17 + i * 0.080), (1.60, 0.065, 0.049), blinds, 1, math.radians(-12))
for x in (-0.56, 0.56):
    box('TapeLeft' if x < 0 else 'TapeRight', (x, -0.15, 0.9), (0.019, 0.008, 1.52), blinds)
box('BottomRail', (0, -0.11, 0.12), (1.64, 0.070, 0.035), blinds)
box('PullCord', (0.75, -0.16, 0.54), (0.005, 0.005, 0.83), blinds)
box('CordWeight', (0.75, -0.16, 0.115), (0.018, 0.018, 0.045), blinds)

# Glass is slightly tinted; the exterior remains visible through it.
glass_mat = bpy.data.materials.new('NightGlass')
glass_mat.diffuse_color = (0.11, 0.19, 0.26, 0.12)
glass_mat.use_nodes = True
gs = glass_mat.node_tree.nodes.get('Principled BSDF')
gs.inputs['Base Color'].default_value = (0.11, 0.19, 0.26, 1)
gs.inputs['Alpha'].default_value = 0.12
gs.inputs['Roughness'].default_value = 0.38
glass_mat.surface_render_method = 'BLENDED'
glass = box('Glass', (0, 0.055, 0.90), (1.60, 0.006, 1.60), frame)
glass.data.materials.clear()
glass.data.materials.append(glass_mat)

bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active = root
bpy.ops.export_scene.gltf(filepath=str(ROOT / 'OfficeWindow.glb'), export_format='GLB', use_selection=True, export_yup=True)
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / 'source' / 'OfficeWindow.blend'))
print('OfficeWindow exported')
