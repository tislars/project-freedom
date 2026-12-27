# Mission: The depot

Mission 5A, at night, after Orrin is won. Level `game/data/levels/corvane.json` (40 × 28 hexes), mission `game/data/missions/corvane.json`. Hexes are (column, row).

![The level](corvane.jpg)

*Blue: where you can start. Red: the shells.*

**The job:** blow up the shells at (22..24,12) and get out. **You:** Corin, Harker, Vale, Brandt and Marek. The charge goes on from (21..24,13): one turn for an engineer, two for anyone else.

## The ways in

| Where | What it is good for |
| --- | --- |
| The wire | Marek opens one hex of it without a sound. From the south, behind the smithy, that is the short way |
| The store shed | A door outside and a door inside the wire. Longer, but it needs no tools |
| The gate, east | Lit and watched, but only from outside. With the shells gone it is a way out behind the guard's back |
| The guard house | The reserve sleeps there. Its only door on the yard can be covered from (12,7) |

Four lamps: at the gate, in the yard, and at two corners of the wire. In their light you are seen as far as by day.

## The enemy: 8 groups, two sets

| | First set | Second set |
| --- | --- | --- |
| Gate | Machine gun | An old hand: no noise lures him away |
| Shells | Rifleman, looks aside twice in 5 turns | Machine gun, looks aside every 4th |
| Inside | Patrol along the south wire | Patrol from the shells to the guard house |
| Store shed | Guard at the east door | Guard at the outside door |
| Outside | Guard in the west who walks a round after 7 turns, guard at the north-west corner | Patrol along the south wire, patrol in the west |
| Reserve | Two groups in the guard house | The same |

They report every 4 turns. Five turns after the alarm two pairs come: the machine gun by the road from the east, the hunters from the west (ADR-068).

## The ways that are tested

40 games each. In the ambush ways a simple commander plays on after the first turns, in the open ways after at most two. An agent also played it three times by hand: quiet and open through the wire in the first set (won in 8 and 5 turns, nobody lost), and the second set without an engineer from the north, which it lost.

| Way | Won | Turns | Lost |
| --- | --- | --- | --- |
| **Quiet,** through the wire | 40 of 40 | 8 | 0 |
| **Quiet without tools** (`corvane_shed`) | 40 of 40 | 11 | 0 |
| *In the coat, through the gate* (`corvane_coat`, a proposal: ADR-101) | 40 of 40 | 15 | 0 |
| **Ambush,** from the north | 35 of 40 | 11 | 1.4 |
| **Open,** from the south | 38 of 40 | 9.3 | 0.9 |
| *Lying in wait until found* | 35 of 40 | 20 | 1.7 |
| **Quiet,** second set, without tools | 40 of 40 | 12 | 0 |
| **Ambush,** second set, with a charge | 36 of 40 | 9.1 | 1.3 |
| **Open,** second set, from the south | 37 of 40 | 8.3 | 1.1 |
| *Lying in wait,* second set | 39 of 40 | 17.6 | 0.8 |

- **Through the shed:** two men are in by turn 4. Both guards fall before the report of turn 8, the charge is ready as the alarm begins, and they run out through the gate.
- **The small charge pays:** the second set's patrol stops beside the wire on turn 4. The bang takes him and the wire together. The same ambush with rifles only won 33 of 40, with 1.8 lost, in 13 turns.
- **The coat** is a proposal, for the scout and once. The only man outside who is easy to take stands in the west, so he has to walk all the way round to the gate. In the second set an old hand stands there, who always knows.
- **Lying in wait** still loses a little less than fighting in the second set, at twice the turns.
- The scripts of the tests are played with chosen seeds, because one game is luck.
