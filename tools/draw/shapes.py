"""Shapes made of flat faces. Everything in the art sample is built from these."""
import math, random
import numpy as np
import bpy
from mathutils import Vector as V, Matrix

rng = random.Random(7)


class Mesh:
    """Collects faces with a material name and one random number per part."""

    def __init__(self, name):
        self.name, self.v, self.f, self.m, self.r = name, [], [], [], []

    def add(self, verts, faces, mat, r=None):
        o = len(self.v)
        self.v += [tuple(p) for p in verts]
        r = rng.random() if r is None else r
        for f in faces:
            self.f.append([o + i for i in f]); self.m.append(mat); self.r.append(r)

    def box(self, c, size, mat, rot=None, jitter=0.0, taper=1.0, r=None):
        sx, sy, sz = [s / 2 for s in size]
        vs = []
        for z in (-1, 1):
            t = taper if z > 0 else 1
            for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                p = V((x * sx * t, y * sy * t, z * sz))
                if jitter: p += V([rng.uniform(-jitter, jitter) for _ in range(3)])
                vs.append((rot @ p if rot else p) + V(c))
        self.add(vs, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], mat, r)

    def loft(self, sections, mat, n=6, cap=True, r=None, phase=0.5):
        """sections: (centre, axis x, axis y, radius x, radius y)."""
        vs, fs = [], []
        for c, ax, ay, rx, ry in sections:
            for i in range(n):
                a = 2 * math.pi * (i + phase) / n
                vs.append(V(c) + ax * (math.cos(a) * rx) + ay * (math.sin(a) * ry))
        for k in range(len(sections) - 1):
            for i in range(n):
                j = (i + 1) % n
                fs.append((k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i))
        if cap:
            fs += [tuple(range(n - 1, -1, -1)), tuple(range(len(vs) - n, len(vs)))]
        self.add(vs, fs, mat, r)

    def tube(self, a, b, ra, rb, mat, n=6, r=None):
        a, b = V(a), V(b)
        x, y = side_axes(b - a)
        self.loft([(a, x, y, ra, ra), (b, x, y, rb, rb)], mat, n, r=r)

    def beam(self, a, b, w, h, mat, up=(0, 0, 1), r=None):
        a, b = V(a), V(b); d = b - a; z = d.normalized()
        x = V(up).cross(z)
        x = x.normalized() if x.length > 1e-4 else V((1, 0, 0))
        y = z.cross(x)
        self.box((a + b) / 2, (w, h, d.length), mat, Matrix((x, y, z)).transposed(), r=r)

    def lathe(self, c, profile, mat, n=10, r=None):
        self.loft([(V(c) + V((0, 0, z)), V((1, 0, 0)), V((0, 1, 0)), q, q) for q, z in profile], mat, n, r=r)

    def ball(self, c, rad, mat, sub=1, squash=1.0, rough=0.0, per_face=False):
        vs, fs = ico(sub)
        vs = [V((p.x, p.y, p.z * squash)) * rad * (1 + rng.uniform(-rough, rough)) + V(c) for p in vs]
        if per_face:
            for f in fs: self.add([vs[i] for i in f], [(0, 1, 2)], mat)
        else:
            self.add(vs, fs, mat)

    def place(self, pos, yaw=0.0):
        m = Matrix.Translation(V(pos)) @ Matrix.Rotation(yaw, 4, 'Z')
        self.v = [tuple(m @ V(p)) for p in self.v]
        return self

    def build(self, mats, smooth=False):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata(self.v, [], self.f)
        names = sorted(set(self.m))
        for n in names: me.materials.append(mats(n))
        idx = {n: i for i, n in enumerate(names)}
        me.polygons.foreach_set('material_index', [idx[n] for n in self.m])
        at = me.attributes.new('rnd', 'FLOAT', 'FACE'); at.data.foreach_set('value', self.r)
        # Metres along the face, so planks and stones run the right way.
        uv = me.uv_layers.new(name='m')
        for p in me.polygons:
            n = p.normal
            u = V((0, 0, 1)).cross(n)
            u = u.normalized() if u.length > 0.05 else V((1, 0, 0))
            w = n.cross(u)
            for li in p.loop_indices:
                c = me.vertices[me.loops[li].vertex_index].co
                uv.data[li].uv = (c.dot(u), c.dot(w))
        if smooth: me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def side_axes(d):
    z = d.normalized()
    x = z.cross(V((0, 0, 1)))
    x = x.normalized() if x.length > 0.05 else V((1, 0, 0))
    return x, z.cross(x)


_ico = {}
def ico(sub):
    if sub not in _ico:
        import bmesh
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1)
        bm.verts.ensure_lookup_table()
        _ico[sub] = ([v.co.copy() for v in bm.verts], [tuple(v.index for v in f.verts) for f in bm.faces]); bm.free()
    return _ico[sub]


def quads(name, centres, normals, size, mats, mat, seed=1, stretch=1.0):
    """Many loose leaves at once."""
    g = np.random.default_rng(seed); n = len(centres)
    normals = normals + g.normal(0, .45, (n, 3)); normals /= np.linalg.norm(normals, axis=1)[:, None]
    t = np.cross(normals, g.normal(size=(n, 3))); t /= np.linalg.norm(t, axis=1)[:, None]
    b = np.cross(normals, t); s = (size * g.uniform(.6, 1.3, n))[:, None]
    v = np.stack([centres - t * s * stretch, centres - b * s * .6, centres + t * s * stretch, centres + b * s * .6], 1).reshape(-1, 3)
    return raw(name, v, np.arange(4 * n).reshape(-1, 4), np.repeat(g.random(n), 1), mats(mat))


def raw(name, v, f, r, mat):
    me = bpy.data.meshes.new(name); k = f.shape[1]
    me.vertices.add(len(v)); me.vertices.foreach_set('co', v.astype('f').ravel())
    me.loops.add(f.size); me.loops.foreach_set('vertex_index', f.astype('i').ravel())
    me.polygons.add(len(f)); me.polygons.foreach_set('loop_start', np.arange(0, f.size, k, dtype='i'))
    me.update(calc_edges=True); me.validate()
    me.materials.append(mat)
    at = me.attributes.new('rnd', 'FLOAT', 'FACE'); at.data.foreach_set('value', r.astype('f'))
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    return ob
