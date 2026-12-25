# The rules, for who builds the screen

Everything is in `game/sim/mission/`, tested by `test_mission_level.gd` and `test_mission_rules.gd`. **The screen asks and plays, it never works out a rule.** Soldiers are numbers (`Squad.id`), hexes are numbers (`row * cols + column`), directions are 0 east, then clockwise to 5 north-east.

```gdscript
var m := Mission.start("test_yard", 42)          # data/missions/test_yard.json, seed
var shown := m.preview(1, "shoot", 5, hex)       # first tap: what if he goes to hex and shoots at soldier 5
for e in m.move(1, hex) + m.act(1, "shoot", 5):  # second tap: it has happened, now show it
```

| Class | What it is |
| --- | --- |
| `Mission` | The whole state: `soldiers`, `turn`, `side` (whose turn), `level`. The only class that changes anything |
| `Squad` | One soldier: `id`, `side` (`OURS` 0, `THEIRS` 1), `name`, `type`, `hex`, `facing`, `strength`, `pace` ("" until it has moved), `acted`, `is_out()` |
| `SquadType` | Fixed values from `data/squads.json`: `strength`, `speed`, `reach`, `actions` |
| `Level` | The place, never changes: `centre(hex)` in cm, `hex_at(point)`, `can_stand`, `distance`, `clear(a, b)` for sight, `cover(target, from)`, `house[hex]` (-1 outside) and `houses` (ids), `ground`, `places`, `edges` |
| `Reach` | `hexes`, `has(hex)`, `pace(hex)` "sneak" or "walk", `path(hex)` |
| `Odds` | The chance of a shot, and the numbers drawn |

## Ask: changes nothing, draws no number

| Call | Gives |
| --- | --- |
| `reach(id)` | `Reach`, empty when he can't move now |
| `targets(id, from = -1)` | A tag for each enemy your side knows: `id, problem, chance, why, min, max` |
| `preview(id, action, target, from = -1)` | `problem, from, pace, path, threats`, and for an attack also `chance, why, min, max`. For `"move"` the target is the hex. `threats` are the known enemies that can shoot at him there: `id, chance, why, min, max`, best first |
| `known(side)` | Who that side knows of and is still in the fight. **Draw only these enemies.** For now everyone |

- `problem` is "" when it can be done, otherwise a few words for the player: "14 away, range 12", "Not in view", "Has moved", "Has acted", "Can't get there".
- `why` is the one reason to show: "behind a low wall", "from the side", "in the open".
- `min` and `max` are what a hit costs, never more than the strength that is left.
- `threats` counts the enemies as they are now, also the one you are about to shoot.

## Do: returns a list of events

`move(id, hex)`, `turn_to(id, facing)`, `act(id, action, target)`, `end_turn()`. An empty list means that it wasn't allowed and nothing changed. `act` knows only `"shoot"` so far. The state is already the new one, so take positions and strength from the events while they play.

| `kind` | Fields |
| --- | --- |
| `move` | `id`, `path` (hexes, with the start), `pace`, `facing` at the end |
| `turn` | `id`, `facing` |
| `shot` | `id`, `target`, `from`, `at` (hexes), `facing` of the shooter, `chance`, `why`, `hit` 0 or 1, `damage`, `strength` that the target has left |
| `out` | `id`, `at`. He falls |
| `side` | `side`, `turn`. That side's turn begins. `end_turn` starts with the enemy's and ends with yours |

After a `shot` comes `out`, or `turn` if the target wasn't facing the shooter. New rules add new kinds, so skip a kind you don't know.

## Save

`to_dict()` is fit for JSON, `Mission.from_dict(JSON.parse_string(text))` goes on exactly the same. The seed is text in it, because JSON has no large whole numbers.

## A mission file

`game/data/missions/<id>.json`: `name`, `level` (a file in `data/levels/`), `soldiers` and `enemies`, each with `type`, `hex` [column, row] and `facing`, and yours with a `name`.
