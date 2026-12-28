"""Blender as a measuring tool: for each pixel what is there, where it is, which way it faces and if the sun reaches it. No colours yet, those come in ink.py."""
import math, os, tempfile
import bpy, numpy as np
from mathutils import Vector as V
from camera import BACK, RIGHT, UP, WORK

SUN = V((-.62, -.30, .80)).normalized()
CLASSES = ['none', 'paper', 'road', 'water', 'wall', 'roof', 'roof2', 'wood', 'stone', 'leaf', 'corn', 'floor', 'dark', 'canvas', 'blue', 'blue_dark', 'red', 'red_dark', 'white', 'ink', 'bank', 'door', 'window', 'flash', 'lamp', 'field', 'yard', 'path', 'brick', 'beak', 'grey']
ROUND = ('leaf', 'lamp', 'flash', 'blue', 'blue_dark', 'red', 'red_dark', 'white', 'ink', 'beak', 'grey')
SECOND = {'plank': 'floor', 'ripple': 'water', 'furrow': 'field', 'lit': 'window'}    # a second shade of the same thing


class Scene:
    def __init__(self, threads=3):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.sc = sc = bpy.context.scene
        cam = bpy.data.cameras.new('c'); cam.type = 'ORTHO'; cam.sensor_fit = 'HORIZONTAL'; cam.clip_end = 400
        self.cam = bpy.data.objects.new('c', cam); self.cam.rotation_euler = BACK.to_track_quat('Z', 'Y').to_euler(); sc.collection.objects.link(self.cam); sc.camera = self.cam
        sun = bpy.data.lights.new('s', 'SUN'); sun.angle = 0; sun.energy = math.pi
        so = bpy.data.objects.new('s', sun); so.rotation_euler = SUN.to_track_quat('Z', 'Y').to_euler(); sc.collection.objects.link(so)
        self.mat = mt = bpy.data.materials.new('all'); mt.use_nodes = True; self.t = t = mt.node_tree; t.nodes.clear()
        self.glow = t.nodes.new('ShaderNodeEmission'); self.out = t.nodes.new('ShaderNodeOutputMaterial')
        at = t.nodes.new('ShaderNodeAttribute'); at.attribute_name = 'info'; geo = t.nodes.new('ShaderNodeNewGeometry')
        self.white = t.nodes.new('ShaderNodeBsdfDiffuse'); self.white.inputs[0].default_value = (1, 1, 1, 1)
        self.src = dict(info=at.outputs[1], pos=geo.outputs[0], nor=geo.outputs[1])
        sc.render.engine = 'CYCLES'; cy = sc.cycles; cy.device = 'CPU'; cy.samples = 1; cy.use_denoising = False; cy.use_adaptive_sampling = False
        cy.pixel_filter_type = 'BOX'; cy.filter_width = .01; cy.max_bounces = 0
        r = sc.render; r.threads_mode = 'FIXED'; r.threads = threads; r.use_persistent_data = True
        r.image_settings.file_format = 'OPEN_EXR'; r.image_settings.color_mode = 'RGB'; r.image_settings.color_depth = '32'
        self.tmp = os.path.join(tempfile.mkdtemp(), 'pass.exr')

    def add(self, mesh):
        """Puts a Mesh (shapes.py) in the scene as one object."""
        info = [(CLASSES.index(SECOND.get(a, a)) + (.5 if a in SECOND else 0), r, float(a in ROUND)) for a, r in zip(mesh.m, mesh.r)]
        me = bpy.data.meshes.new(mesh.name); me.from_pydata(mesh.v, [], mesh.f); me.materials.append(self.mat)
        at = me.attributes.new('info', 'FLOAT_VECTOR', 'FACE'); at.data.foreach_set('vector', np.array(info, 'f').ravel())
        me.polygons.foreach_set('use_smooth', [a == 'leaf' for a in mesh.m])
        ob = bpy.data.objects.new(mesh.name, me); self.sc.collection.objects.link(ob); return ob

    def remove(self, objects):
        for ob in objects: me = ob.data; bpy.data.objects.remove(ob); bpy.data.meshes.remove(me)

    def _pass(self, src):
        t = self.t
        if src is None: t.links.new(self.white.outputs[0], self.out.inputs[0])
        else: t.links.new(src, self.glow.inputs[0]); t.links.new(self.glow.outputs[0], self.out.inputs[0])
        r = self.sc.render; r.filepath = self.tmp; bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(self.tmp); im.colorspace_settings.name = 'Non-Color'
        w, h = im.size; a = np.empty(w * h * 4, 'f'); im.pixels.foreach_get(a); bpy.data.images.remove(im)
        return a.reshape(h, w, 4)[::-1, :, :3].copy()

    def measure(self, x0, y0, w, h, sun=True):
        """A block of the picture: its corner and size in working pixels."""
        self.aim(x0, y0, w, h); out = {k: self._pass(s) for k, s in self.src.items()}
        if sun: out['sun'] = self.sun()
        return out

    def aim(self, x0, y0, w, h):
        r = self.sc.render; r.resolution_x, r.resolution_y = w, h
        self.cam.data.ortho_scale = w / WORK
        self.cam.location = RIGHT * ((x0 + w / 2) / WORK) - UP * ((y0 + h / 2) / WORK) + BACK * 120

    def sun(self): return self._pass(None)[..., 0]
