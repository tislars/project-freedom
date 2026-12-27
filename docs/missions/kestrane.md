# Mission: The halt

For who came away empty-handed from the mission before. Level `game/data/levels/kestrane.json` (40 × 27 hexes), mission `game/data/missions/kestrane.json`. Hexes are (column, row). The rules are in [GAME-DESIGN.md](../GAME-DESIGN.md).

![The level](kestrane.jpg)

*Blue: where you can start. Red: the ammunition, on an open truck.*

**The job:** blow up the ammunition and get out, in the west, north or south. **You:** five of the team, by default Corin (scout), Harker and Vale (riflemen), Brandt (gunner), Marek (engineer). Edda, an engineer, hides in one of the covered wagons.

**The idea:** two long rows of wagons with a dark lane between them, row 17. The platform north of it and the yard south of it have lamps, with gaps in between that don't lie opposite each other. You go along the wagons, or through one: each covered wagon has a door on both sides.

**Where you start:** the cutting in the west (the default) or the hill in the north-east, behind the signal box.

## The enemy: 9 groups, two sets

| | First set | Second set |
| --- | --- | --- |
| Platform | Machine gun below the station | An old hand under the east lamp |
| Truck | Guard | Machine gun |
| Lane | Patrol, all along the dark lane | Patrol, between the platform and the yard |
| Line | Patrol on the main line, in the west | The same, in the east |
| Fifth man | Machine gun in the signal box | Guard on the lit side of the trucks |
| Hill | Guard behind the station | Patrol up the hill |
| Road | Patrol, in the south | The same, another round |
| Reserve | Two men in the station | A rifleman and a machine gun in the station |
| Edda | In the first wagon | In the fourth, right behind the ammunition |

They report every 4 turns. Five turns after an alarm a railcar brings a machine gun and a rifleman from the east, and two more come down the path from the north and look for you.

## The ways that are tested

`game/tests/routes/kestrane_*.txt` for the first set, `kestrane_b_*.txt` for the second. The numbers are averages over 40 seeds, where a simple commander plays on when the written way breaks. In the loud ways it also plays the fight itself.

| Way | Won | Turns | Lost |
| --- | --- | --- | --- |
| **Quiet,** from the west | 40 of 40 | 8 | 0 |
| **Ambush,** from the west | 40 of 40 | 9.8 | 0.5 |
| **Open,** from the west (only fighting) | 34 of 40 | 8.2 | 1.9 |
| *Only waiting* | 31 of 40 | 16.4 | 2.3 |
| **Quiet,** second set, from the north | 40 of 40 | 9 | 0 |
| *In the coat,* second set, from the west (`kestrane_b_coat`, ADR-101) | 40 of 40 | 9 | 0 |
| **Ambush,** second set, from the north | 40 of 40 | 9.5 | 0.9 |
| **Open,** second set, from the north | 40 of 40 | 9.2 | 1.2 |
| *Only fighting,* second set, from the west | 35 of 40 | 7.3 | 1.7 |
| *Only waiting,* second set | 36 of 40 | 15.6 | 1.4 |

Who only fights from the hill, with the first set, won just 4 of 10 and lost 4 men: the reserve sleeps between the hill and the rails. The text of that start warns for it.

**By hand** (an agent, one game each): quiet from the west, first set, won in 10 turns with nobody lost. Loud from the north, second set, won in 12 with two lost, to the two pairs that came as the charge was ready.

**Quiet, first set.** T3: Edda joins. T4: a stone holds the man in the lane at its west end. T5: Corin takes him. T6: Marek lays the charge from the lane. T7: Edda sets it off from far away.

**Quiet, second set.** T1 to T4: round the signal box while the patrol on the line is away. T6: Marek lays the charge from the lane and Corin fetches Edda. T8: when the road is empty, everybody runs south, and Vale sets it off last.

**In the coat, second set.** Your scout can take one coat here. T3: Corin takes the man at the west end from behind. T4: he puts on his coat. T5 and T6: round by the south. T7: from there straight to the ammunition, past the machine gun, and to work. Nobody looks up, and the others stay in the cutting.
