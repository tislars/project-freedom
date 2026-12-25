"""The one camera of the game: no perspective, turned 35 degrees and looking 50 degrees down (docs/LEVELS.md).
Blender counts y to the north, a level file to the south. Lengths are metres."""
import math
import bpy  # brings mathutils along
from mathutils import Vector as V

TURN, TILT = math.radians(35), math.radians(50)
RIGHT = V((math.cos(TURN), math.sin(TURN), 0))
UP = V((-math.sin(TURN) * math.sin(TILT), math.cos(TURN) * math.sin(TILT), math.cos(TILT)))
BACK = V((math.sin(TURN) * math.cos(TILT), -math.cos(TURN) * math.cos(TILT), math.sin(TILT)))    # towards the camera

PPM = 96        # pixels per metre in the pictures of the game
WORK = 144      # and while drawing: 1.5 times as many, shrunk at the end
FIGURES = 80    # pixels per metre of the soldiers, and half as many for their shadows
HEIGHTS = 48    # pixels per metre in the picture of heights
STEP = .05      # metres per shade of grey in there


def picture(x, y, z=0.0):
    """Where a point lands, in metres right and down. x east, y SOUTH, z up."""
    return (x * math.cos(TURN) - y * math.sin(TURN),
            (x * math.sin(TURN) + y * math.cos(TURN)) * math.sin(TILT) - z * math.cos(TILT))
