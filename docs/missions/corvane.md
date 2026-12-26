# Mission: The depot

Mission 5, at night, after Orrin. Level `game/data/levels/corvane.json` (40 × 28 hexes), mission `game/data/missions/corvane.json`. Hexes are (column, row).

![The level](corvane.jpg)

*Blue: where you can start. Red: the shells.*

**The job:** blow up the shells at (22..24,12) and get out. **You:** Corin, Harker, Vale, Brandt and Marek. The charge goes on from (21..24,13): one turn for an engineer, two for anyone else.

## The ways in

| Where | What it is good for |
| --- | --- |
| The wire | Marek opens one hex of it without a sound. From the south, behind the smithy, that is the short way |
| The store shed | A door outside and a door inside the wire. Longer, but it needs no tools. One guard stands in there |
| The gate, east | Open, lit and watched. Reinforcements come through it |
| The guard house | The reserve sleeps there. Its only door on the yard can be covered from (12,7) |

Four lamps: at the gate, in the yard, and at two corners of the wire. In their light you are seen as far as by day.

## The enemy: 8 groups, two sets

| | First set | Second set |
| --- | --- | --- |
| Gate | Machine gun | Rifleman |
| Shells | Rifleman, looks away every 5th turn | Machine gun, looks aside every 4th |
| Inside | Patrol along the south wire | Patrol from the shells to the guard house |
| Store shed | Guard at the east door | Guard at the outside door |
| Outside | Patrol in the west and south, guard at the north-west corner | Patrol along the south, patrol in the west |
| Reserve | Two groups in the guard house | The same |

They report every 4 turns. Three turns after the alarm, four more come over the bridge.

## The ways that are tested

40 games each, with the rules of v0.10. In the ambush ways a simple commander plays on after the first turns, in the open ways it plays everything. Nobody has played them by hand yet.

| Way | Won | Turns | Lost |
| --- | --- | --- | --- |
| **Quiet,** from the south, through the wire | 40 of 40 | 6 | 0 |
| **Ambush,** from the north | 40 of 40 | 10.1 | 1.2 |
| **Open,** from the south | 39 of 40 | 7.3 | 1.1 |
| *Only waiting* | 40 of 40 | 14.8 | 0.4 |
| **Quiet,** second set, through the shed, without tools | 40 of 40 | 10 | 0 |
| **Ambush,** second set, from the south | 33 of 40 | 7.3 | 0.6 |
| **Open,** second set, from the north | 40 of 40 | 7.5 | 0.7 |
| *Only waiting,* second set | 31 of 40 | 18.1 | 2.3 |

- **Without an engineer's tools:** the second quiet way and both open ways never use them. The second ambush without its hole in the wire won 38 of 40. The first ambush does need Marek to open the wire.
- **The small charge** makes no way better yet: the hole in the second ambush costs a turn and wins nothing.
- **Waiting** in the first set costs fewer men than going in, as in most missions.
