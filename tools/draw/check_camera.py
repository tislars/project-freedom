"""Asks Blender itself where points of a level land in the picture, to check the formula in docs/LEVELS.md, camera.py and projection.gd.
Prints lines for game/tests/test_drawn_levels.gd: x, y, height in centimetres, right and down in metres."""
import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector as V
from camera import WORK, picture
from measure import Scene

s = Scene(); w = h = 1440; r = s.sc.render; r.resolution_x, r.resolution_y = w, h; s.aim(0, 0, w, h); bpy.context.view_layer.update()
for x, y, z in ((0, 0, 0), (6480, 0, 0), (0, 4191, 0), (6480, 4191, 0), (2600, 1123, 320), (4880, 2165, 1200)):
    p = world_to_camera_view(s.sc, s.cam, V((x / 100, -y / 100, z / 100))); right, down = p.x * w / WORK, (1 - p.y) * h / WORK; a = picture(x / 100, y / 100, z / 100)
    assert abs(a[0] - right) < 1e-3 and abs(a[1] - down) < 1e-3, (a, right, down); print(f'[{x}, {y}, {z}, {right:.3f}, {down:.3f}],')
