# Levels

One file per level, `game/data/levels/<name>.json`. **The rules and the drawing read the same file,** so what you see is what counts. The rules read it in `sim/mission/level.gd`, the drawing in `tools/draw/` (Blender, see ADR-064).

## Measures

- Whole **centimetres**. `x` runs east, `y` runs **south**, from the north-west corner.
- Hexes stand on a point, and odd rows are shifted half a hex to the east. A hex is 160 wide and rows are 139 apart.
- Centre of hex (column, row): `x = 80 + 160·c + 80·(r odd)`, `y = 80 + 139·r`.
- The six directions, in this order: 0 east, 1 south-east, 2 south-west, 3 west, 4 north-west, 5 north-east.
- A full level is 40 × 30 hexes: 6480 × 4191 cm.

## The file

```json
{
  "name": "The village", "cols": 40, "rows": 30, "time": "day",
  "ground": [{"kind": "road", "points": [[0, 2000], [6480, 2000], [6480, 2400], [0, 2400]]}],
  "houses": [{"id": "mill", "x": 2400, "y": 1200, "w": 960, "d": 700, "ridge": "x", "roof": "tile", "chimney": true,
              "doors": [{"side": "s", "at": 480}], "windows": [{"side": "e", "at": 350, "lit": true}],
              "inner": [{"from": [2900, 1200], "to": [2900, 1900], "doors": [350]}],
              "things": [{"kind": "table", "x": 2600, "y": 1500}]}],
  "lines": [{"kind": "low_wall", "points": [[1000, 800], [1000, 1600]], "gaps": [{"at": 400, "width": 200}]}],
  "things": [{"kind": "tree", "x": 500, "y": 700}],
  "edges": [{"id": "wood", "hexes": [[0, 10], [0, 11]]}],
  "places": [{"id": "bridge", "name": "The bridge", "hexes": [[30, 12]]}]
}
```

| Part | Kinds | In the rules |
| --- | --- | --- |
| `ground` (polygons, later ones on top) | `grass` (default), `road`, `path`, `yard`, `field` | open |
| | `crops`, `bushes` | light cover for who stands in it; blocks sight to who sneaks or is still in it, unless right next to it |
| | `water` | can't be entered |
| | `bridge`, `ford` | open, also over water |
| | `rails` (a track; the first two points are its north side, from west to east), `platform` (planks) | open |
| `houses` (rectangle, `x`,`y` is its north-west corner) | | walls stop sight, shots and walking |
| `doors`, 120 wide (`"locked": true` possible) | | walk, see and shoot through. Heavy cover for who stands right behind it |
| `windows`, 100 wide | | see and shoot through. Heavy cover for who stands right behind it. With `"lit": true`, at night (`"time": "night"`), all of the house is light inside, and light falls 290 out of the window |
| `lines` | `wall` (tall), `stack` (bricks laid to dry, higher than a man) | as a house wall |
| | `low_wall`, `sandbags` | heavy cover, can't be crossed |
| | `hedge`, `fence` | light cover, can't be crossed |
| | `wire` | no cover, can't be crossed |
| `things` | `crates`, `well`, `rock`, `bricks` (a pile), `tower` (for water, at a railway) | heavy cover, nobody stands on it |
| | `wagon`, an open truck. Wagons on hexes next to each other are drawn as one. `"load"` on the first says what lies in it: `shells`, `crates`, or nothing for a tarpaulin | heavy cover, nobody stands on it |
| | `gun`, with `"turn"`: where it points in degrees, 0 east, 90 south, only for the drawing | heavy cover, nobody stands on it |
| | `tree`, `cart`, `barrel`, `table`, `shells` | light cover, nobody stands on it |
| | `telephone`, at most one, and outside | light cover, nobody stands on it. While it works the alarm brings reinforcements. Without one on the level it always does |
| | `lamp` | light at night, 520 far, and anyone next to it can put it out. Otherwise only to look at |
| | `bell`, at most one: the rope of a church bell, drawn from the floor to the tower | anyone next to it can ring it once |
| | `logs` and `hoist`, with `"hits"`: the hexes it hits, in order. The first of `logs` is next to them and each next one beside the last, and those of a `hoist` can be anywhere | light cover, nobody stands on it. Anyone next to it can let it fall once. What falls is drawn by the game (`load_ink.gd`), and the stand and the mast are in the picture |
| | `sign`, `bench`, `wheel` (of a mill, on its east wall over the water), `ferry` (on the water) | only to look at |

- `at` and an inner door count along the wall from its west or north end, to the middle of the opening. A `gap` counts along the whole line from its first point, to its middle. An opening must fit in its wall.
- Things and inner walls in a house use the same coordinates as everything else, not the corner of the house. A hex in a house has a floor, whatever ground is drawn under it.
- A **locked door** is a wall, also for sight and shots, until someone opens it.
- `bridge` and `ford` come after the water in the list, because later ones lie on top.
- What each kind does is in `game/data/things.json`. A new kind goes there and in this table.

## From centimetres to rules

- **Ground:** a hex has the ground that lies under its centre. The edge of a polygon belongs to it.
- **Stand:** a hex is taken away when its centre is in water, or within 60 of the middle of a `thing` that blocks it.
- **Step:** from hex to hex if the line between the centres crosses no wall or line, except through a door or gap.
- **See and shoot:** if the line between the centres crosses no house wall, `wall` or locked door. It may go through a door or window. Someone who sneaks or is still in `crops` or `bushes` is only seen from the next hex.
- **Cover:** what the line of the shot crosses within 160 of the target. A `thing` covers when its middle is no further than 170 from the target, and the line passes within 60 of it on its way to the shooter. The best one counts, not the sum. The rows in the design say how much.
- Everything is counted in whole numbers, and lengths are rounded down to whole centimetres. Two lines that only touch count as crossing.

## Where to put things

A load needs somebody to come by. In each set of routes an enemy stands on its hexes in 2 to 8 of the first ten turns, `test_mission_load.gd` checks it.

`problems()` in `level.gd` checks this for every level, in `test_mission_level.gd`.

- No hex centre you can stand on lies within 25 of a wall or line. Upright walls fit best at `x = 40 + 80·n`, level ones at `y = 150 + 139·r`.
- A door or gap must lie where people step: in an upright wall at the `y` of a row, in a level wall at `x = 40 + 80·n`. Otherwise nobody fits through.
- A blocking `thing` stands within 60 of a hex centre, best right on it. Between hexes people would walk through it.
- Water is at least 160 wide, or people step over it.
- A tank needs seven free hexes, its own and those around it, all along its way: no wall, line or blocking thing on or between them.
- Every place, edge and house can be reached, with locked doors open. Of a place where a thing stands, such as a gun, a hex next to it. Every house has a door.

## The picture

The camera is fixed: no perspective, turned 35° and looking 50° down. A point `(x, y)` in metres with height `z` lands on the picture, in metres, at:

```
right = x·cos35 − y·sin35            (x east, y south)
down  = (x·sin35 + y·cos35)·sin50 − z·cos50
```

`view/mission/projection.gd` and `tools/draw/camera.py` use this same formula. `tools/draw/check_camera.py` compares it with Blender itself, and `test_drawn_levels.gd` keeps the outcome.

**After a change to a level file: `make levels`.** A test fails when the pictures belong to an older file. The drawing is in `game/view/mission/levels/<name>/`: tiles of the level, one picture of each house cut open, and `height.png`, how high everything is in steps of 5 cm. Godot leaves the WebP pictures as they are (`importer="keep"`), and the game packs them when a mission opens (ADR-064), so use `Pictures.one()` for them and not `load()`. Only for the drawing are `ridge`, `roof` (`tile` or `slate`), `chimney`, `"wagon": true` for a covered railway wagon, `"church": true` for a high house with tall windows and a bell tower, and `"kiln": true` for brick walls and a tall chimney.
