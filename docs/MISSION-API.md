# The rules, for who builds the screen

Everything is in `game/sim/mission/`, tested by `test_mission_*.gd`. **The screen asks and plays, it never works out a rule.** Soldiers are numbers (`Squad.id`), hexes are numbers (`row * cols + column`), directions are 0 east, then clockwise to 5 north-east.

```gdscript
var m := Mission.start("village_fight", 42)      # data/missions/village_fight.json, seed
var shown := m.preview(1, "shoot", 5, hex)       # first tap: what if he goes to hex and shoots at soldier 5
for e in m.move(1, hex) + m.act(1, "shoot", 5):  # second tap: it has happened, now show it
```

| Class | What it is |
| --- | --- |
| `Mission` | The whole state: `soldiers`, `turn`, `side` (whose turn), `over` ("", "won", "lost"), `level`. The only class that changes anything |
| `Squad` | One soldier: `id`, `side` (`OURS` 0, `THEIRS` 1), `name`, `type`, `hex`, `facing`, `strength`, `pinned` (not 0: pinned), `watching`, `lane` (hexes), `moved`, `acted`, `is_out()` |
| `SquadType` | Fixed values from `data/squads.json`: `strength`, `speed`, `reach`, `actions` |
| `Level` | The place, never changes: `centre(hex)` in cm, `hex_at(point)`, `can_stand`, `distance`, `clear(a, b)` for sight, `cover(target, from)`, `house[hex]` (-1 outside) and `houses` (ids), `ground`, `places`, `edges` |
| `Reach` | `hexes`, `has(hex)`, `pace(hex)` "sneak" or "walk", `path(hex)` |

## Ask: changes nothing, draws no number

| Call | Gives |
| --- | --- |
| `reach(id)` | `Reach`, empty when he can't move now. 2 hexes when pinned |
| `targets(id, from = -1, action = "shoot")` | A tag for each enemy your side knows: `id`, and a plan (below) |
| `actions(id, from = -1)` | The bar: `action, name, problem, tip, left` (-1: no limit). With `problem` "" it has at least one target |
| `places(id, action, from = -1)` | For actions on the ground: the targets that make sense. `"grenades"`: hexes where it hits an enemy you know. `"lane"`: each lane that can lie there |
| `lane_target(hex, direction)` | The target of a lane that starts on a hex. `Plans.lane_hexes(m, target)` gives its 6 hexes |
| `preview(id, action, target, from = -1)` | A plan, plus `from, pace, path, watchers, threats`. For `"move"` the target is the hex |
| `known(side)` | Who that side knows of and is still in the fight. **Draw only these enemies** |

**A plan:**
- `problem`: "" when it can be done, otherwise at most two words: "Too far", "No view", "Not pinned", "Not near", "Has moved", "Has acted", "None left", "No target". `tip` is a sentence that says what would help: "Storm needs a pinned enemy. Brandt can pin him."
- `chance`: 100 is *SURE*. `why`: the one reason to show, "behind a low wall", "pinned, from the side".
- `min`, `max`: what a hit costs, never more than the strength that is left.
- `hits`: everyone it touches, **friends too**: `id, min, max, pins`. Ask to hold when one of yours is in it.
- `watchers`: known enemies that shoot on the way: `id, at, chance, why, min, max`. `threats`: known enemies that can shoot at him there in their turn, best first, without `at`. They count the enemies as they are now, also the one you are about to shoot.

## Do: returns a list of events

`move(id, hex)`, `turn_to(id, facing)`, `act(id, action, target)`, `end_turn()`. An empty list means that nothing changed. The target of `shoot`, `suppress` and `storm` is a soldier, of `grenades` a hex, of `lane` a lane target. The state is already the new one, so take positions and strength from the events while they play.

| `kind` | Fields |
| --- | --- |
| `move` | `id`, `path` (hexes, with the start), `pace`, `facing` at the end. One move can be several, with shots in between |
| `turn` | `id`, `facing` |
| `shot` | `id`, `target`, `from`, `at`, `facing` of the shooter, `chance`, `why`, `hit` 0 or 1, `damage`, `strength` that is left, `watch` 1 if he was waiting for it |
| `suppress`, `storm` | `id`, `target`, `from`, `at`, `facing`. What it does follows as `pinned` or `hurt` |
| `grenade` | `id`, `from`, `at` (hex), `facing`, `left` |
| `lane` | `id`, `hexes`, `facing`. It lies there until your next turn, or until he is pinned |
| `lane_fires` | `id`, `target`, `from`, `at`. Then `pinned` |
| `hurt` | `id`, `at`, `damage`, `strength` |
| `pinned`, `free` | `id`. Down, and up again |
| `watch` | `id`, `facing`. An enemy that waits for who moves in its front |
| `out` | `id`, `at`. He falls |
| `side` | `side`, `turn`. That side's turn begins |
| `end` | `won` 1 or 0. After this nothing can be done |

New rules add new kinds, so skip a kind you don't know.

## Coming with #148 and #149

Now you know every enemy, and every enemy knows you. Then `known` gets smaller, and these come. Names can still change a little.

| Call | Gives |
| --- | --- |
| `is_hidden(id)` | Whether one of yours is hidden, as far as you can know |
| `red(id)` | The red of a known enemy: `dark` and `light`, lists of hexes |
| `remembered()` | Enemies you saw before and don't see now: `id, hex, facing, turn` of the last time |
| `ghosts()` | Where each known enemy will be after its next turn: `id, path, hex, facing` |
| `Squad.mark` | "", "?" or "!" |
| `preview` also | `hidden` 0 or 1 there, `if_unseen` 1 when *sure* depends on it, `noise` {`level, at, reach`}, `hears` (ids of known enemies), `eyes` on the path: `at, id, sees` (1 sees, 0 notices) |
| Actions | `"takedown"` on a soldier, `"distract"` on a hex |
| Events | `spotted` and `lost` (an enemy comes into view, goes out of it), `exposed` and `hidden` (yours), `noise` (`level, at, reach`), `mark` (`id, mark, at`), `stone`, `takedown` |

A move can then stop early, when he comes upon an enemy you didn't know. He keeps the rest of his move: `moved` stays false.

## Save

`to_dict()` is fit for JSON, `Mission.from_dict(JSON.parse_string(text))` goes on exactly the same. The seed is text in it, because JSON has no large whole numbers.

## A mission file

`game/data/missions/<id>.json`: `name`, `level` (a file in `data/levels/`), `win` (`{"kind": "all_out"}`: all enemies out. You lose when all of yours are), `soldiers` and `enemies`, each with `type`, `hex` [column, row] and `facing`, and yours with a `name`.
