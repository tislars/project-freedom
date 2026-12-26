# Mission: Halden bridge

The first full mission. Level `game/data/levels/halden.json` (40 × 30 hexes), mission `game/data/missions/halden.json`. Hexes are (column, row). The rules are in [GAME-DESIGN.md](../GAME-DESIGN.md).

![The level](halden.jpg)

*Blue: where you can start. Red: the bridge.*

**The job:** blow up the bridge and get out. **You:** Corin (scout), Harker and Vale (riflemen), Brandt (gunner), Marek (engineer). Marek can place the big charge from this side of the river, on (28,13), (28,14) or (28,15). Then hold there for one enemy turn.

**Where you start:** the south wood (the default) or the north wood.

## The place

| Where | What it is good for |
| --- | --- |
| Hedge south of the field, row 28 | A covered way from the south wood to the boathouse |
| Alley, column 21 | Behind a low wall, between the field and the boathouse |
| Boathouse | In by the south door, out by the east door to the river bank |
| Orchard hedge, row 1 | A covered way from the north wood to the river |
| Inn | In by the east door, out over the square. Its window looks at the bridge |
| Reeds along the bank | Hiding places on both sides of the bridge |
| Road | The shortest way, and everybody looks at it. Reinforcements come over the bridge |

## The enemy: 8 groups, two sets

The seed decides which set you meet. *Play another way* takes the other one.

| | First set | Second set |
| --- | --- | --- |
| Bridge | Guard. Looks back at the village every 4th turn | The same, on the 3rd |
| Bank | Patrol, south of the bridge | Patrol, along the whole bank |
| Orchard | Patrol behind the church | Guard behind the hedge |
| South | Guard at the hedge | Patrol through the alley, as far as the south wood: on turn 3 he looks into it |
| Machine gun | Corner house, over the field | Inn, over the road |
| Street | Patrol, begins at the square | Patrol, begins in the west |
| Reserve | Two groups near the church | Two groups further west |

They report every 4 turns. A missing group draws the reserve to where it last reported. Three turns after an alarm, four more come by road in two lorries.

## The ways that are tested

`game/tests/routes/halden_*.txt` for the first set, `halden_b_*.txt` for the second. A test plays each of them with one seed. The numbers here are the averages over 40 seeds. In the ambush ways a simple commander plays on after the first turns, in the open ways it plays everything. Nobody has played them by hand yet.

| Way | Won | Turns | Lost | Strength lost |
| --- | --- | --- | --- | --- |
| **Quiet,** from the south | 40 of 40 | 7 | 0 | 0 |
| **Ambush,** from the north | 39 of 40 | 10.1 | 0.3 | 12 |
| **Open,** from the south | 35 of 40 | 7.3 | 1.2 | 24 |
| *Only waiting* | 0 of 40 | | 5 | 48 |
| **Quiet,** second set, from the north | 40 of 40 | 7 | 0 | 3 |
| **Ambush,** second set, from the south | 39 of 40 | 9.6 | 0.8 | 20 |
| **Open,** second set, from the north | 31 of 40 | 7.7 | 1.6 | 29 |
| *Only waiting,* second set | 0 of 40 | | 5 | 48 |

The ambush and open ways were measured again with the safe rescue of ADR-067. In the first ambush Corin now stays out of sight after his takedown.

Turns are those of the missions that were won. Strength is out of 48. *Only waiting* stays put for nine turns, takes loners who come by, and then goes in. It never shoots back in those nine turns, and that is why it always loses. *Camp* does shoot back once it is found: it won 60 of 60, with 0.5 men lost (`game/tools/balance.sh`, v0.9).

**Quiet, first set.** T2: Corin takes the guard at the hedge. T4: he is missed, and the reserve goes there, while you slip through the boathouse. T5: Corin takes the patrol on the bank. T6: he takes the guard on the bridge, and Marek places the charge. T7: all of them come up under the bank, 8 hexes clear of the patrols, and then blow it.

**Quiet, second set.** T2: Corin takes the guard in the orchard. The reserve goes there, while you follow the hedge to the river. T5: Corin takes the gun inside the inn. T6: Harker storms the bridge guard, Marek places the charge. T7: everyone gets behind the inn, and then blow it. The bank patrol comes, but nobody is there any more.
