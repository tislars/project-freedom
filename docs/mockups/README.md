# Mock-ups

Drawings and samples from before the game was built, not game screens. Those for the painted map of the old game (ADR-010, ADR-013) are at tag [`v0.8`](https://github.com/tislars/project-freedom/tree/v0.8/docs/mockups).

## Life size

A sample for ADR-063: [picture](village.webp), `source/village.html`. You pan over a village, send four soldiers, and see guards walk and look. Lars approved the scale and the walking soldiers, **not the art style**. It opens in a browser by itself, but needs the internet for three.js.

## Field sketch

For the art style of [#157](https://github.com/tislars/project-freedom/issues/157). **Lars chose 2 for the day and 4 for the night** (ADR-064). He brought [an ink sketch](sketch-0-lars.webp) and asked for four versions of it. All four show the same village.

| Version | What is different |
| --- | --- |
| [1 Pen](sketch-1-sketch.webp) | Closest to his. Hatching only in the shade, heavy outlines |
| [2 Pen and watercolour](sketch-2-wash.webp) | Thin washes in the colours of the old painted map |
| [3 Printed staff map](sketch-3-map.webp) | Flat tints, printed dots for shade, height lines, hexes in the paper |
| [4 Chalk at night](sketch-4-night.webp) | Light lines on dark paper, lamplight in steps |

Worked out after the choice. All later work is held against the first two:

| | Day | Night |
| --- | --- | --- |
| The village | [style-day](style-day.webp) | [style-night](style-night.webp) |
| Soldiers | [poses](style-soldiers-day.webp) | [poses](style-soldiers-night.webp) |

**Rules they share,** most of them from his style guide:
- A fixed camera without perspective, 50° down and 35° round. The picture is 30 metres high, and people are drawn about 1.35 times too large.
- Red is only the enemy and danger, blue is only yours.
- Sight is red dots: large where a guard sees you, small where he only notices something. It stops at walls.
- Simple shapes, no faces. Lines, hatching and light are drawn beforehand, not on the tablet.

`source/sketch/` makes them, with Blender as a Python package (`pip install bpy numpy scipy pillow`): `python scene.py full.npz`, then `python draw.py full.npz sketch|wash|map|night out.png`. `WALK=1` makes the walking soldiers, `SHEET=1` the poses (set it for both scripts). `viewer.html` shows them moving and needs the pictures next to it.
