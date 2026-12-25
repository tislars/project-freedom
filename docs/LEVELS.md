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
| `houses` (rectangle, `x`,`y` is its north-west corner) | | walls stop sight, shots and walking |
| `doors`, 120 wide (`"locked": true` possible) | | walk, see and shoot through. Heavy cover for who stands right behind it |
| `windows`, 100 wide | | see and shoot through. Heavy cover for who stands right behind it |
| `lines` | `wall` (tall) | as a house wall |
| | `low_wall`, `sandbags` | heavy cover, can't be crossed |
| | `hedge`, `fence` | light cover, can't be crossed |
| | `wire` | no cover, can't be crossed |
| `things` | `crates`, `well`, `rock` | heavy cover, nobody stands on it |
| | `tree`, `cart`, `barrel`, `table` | light cover, nobody stands on it |
| | `lamp`, `sign`, `bench` | only to look at |

`at` and an inner door count along the wall from its west or north end, to the middle of the opening. A `gap` counts along the whole line, to its middle.

## From centimetres to rules

- **Stand:** a hex is taken away when its centre is in water, outside the level, or within 60 of the middle of a `thing` that blocks it.
- **Step:** from hex to hex if the line between the centres crosses no wall or line, except through a door or gap.
- **See and shoot:** if the line between the centres crosses no house wall or `wall`, except through a door or window.
- **Cover:** what the line of the shot crosses within 160 of the target, and for a `thing` what it passes within 60 of, no further than 170 from the target. The best one counts, not the sum. The rows in the design say how much.
- Everything is counted in whole numbers. Two lines that only touch count as crossing.
- Put walls so that no hex centre lies within 25 of them. A test on the data checks that, and that every place can be reached and every house has a door.

## The picture

The camera is fixed: no perspective, turned 35° and looking 50° down. A point `(x, y)` in metres with height `z` lands on the picture, in metres, at:

```
right = x·cos35 − y·sin35            (x east, y south)
down  = (x·sin35 + y·cos35)·sin50 − z·cos50
```

`view/mission/projection.gd` and `tools/draw/` use this same formula, and a test compares them on a few points.
