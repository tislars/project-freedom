# Mission: The farm

The sixth stop on the road, right before the last. Level `game/data/levels/wendrel.json` (40 × 27 hexes), mission `game/data/missions/wendrel.json`. Hexes are (column, row). The rules are in [GAME-DESIGN.md](../GAME-DESIGN.md).

![The level](wendrel.jpg)

*Blue: where you can start. Red: the maps, on the table in the hall.*

**The job:** take the maps and get out. **You:** five of the team, by default Corin (scout), Harker and Vale (riflemen), Brandt (gunner), Marek (engineer).

**The idea:** the reserve sleeps in the barn, and the only door of the barn opens on the road. So a reserve that goes to the yard comes through one gate only. This is the place for a fire lane, as long as the alarm starts in the yard. When it starts in the orchard, the reserve can go round by the road in the west.

**Where you start:** the wood in the west (the default) or the wood in the north-east.

## The place

| Where | What it is good for |
| --- | --- |
| Gate, columns 20 and 21 | The only way from the road into the yard. A machine gun at (17,10) can lay a lane right behind it |
| Hole behind the stable, (16,10) | Closed with wire. An engineer opens it, and everyone comes in through it |
| West wall of the farmhouse | For a small charge, from (15,7). It opens the room next to the hall |
| Hall, (20,5) to (21,7) | The maps. Its south door looks out over the whole yard |
| Kitchen | In by the back door, which is open, or shoot in from the garden |
| Kitchen garden | Beds and a hedge: a covered way to the back door |
| Geese in the yard, (20,13) | They cackle at who walks within 2 hexes or sneaks right beside them. Then four to six men come to look. The patrol of the yard sets them off itself, on turn 2 |
| Strip between barn and field | Where the reserve comes when the man in the garden is missed |

## The enemy: 9 and 8 groups, two sets

| | First set | Second set |
| --- | --- | --- |
| Clerk | In the hall. Walks to the room next door from turn 4 on, and stands there in the alarm | An old hand in the kitchen. Looks at the back door every now and then |
| Yard | Patrol, from the farmhouse to the gate | Machine gun by the well |
| Machine gun | In the stable, over the orchard | (in the yard) |
| Gate | **The officer.** Three turns in the gate, and one in the west of the road (turns 2, 6 and 10), where nobody sees him | Patrol, along the road to the west |
| Orchard | Patrol | Patrol, begins at the stable |
| Garden | Guard outside the hedge | Guard in the garden |
| Road | Guard, south-east of the gate | Patrol, along the road to the east |
| Reserve | Two men in the barn | The same |

They report every 4 turns. Six turns after an alarm two pairs come: the one with a machine gun from the west, to the yard, and one from the east that looks for you.

## The ways that are tested

`game/tests/routes/wendrel_*.txt` for the first set, `wendrel_b_*.txt` for the second. A test plays each of them with one seed. The numbers are averages over 40 seeds, where a simple commander plays on when the written way breaks.

| Way | Won | Turns | Lost |
| --- | --- | --- | --- |
| **Quiet,** from the west | 40 of 40 | 6 | 0 |
| **Ambush,** from the west | 40 of 40 | 8.0 | 0.1 |
| *The same without the fire lane* | 40 of 40 | 10.7 | 1.2 |
| **Open,** from the west | 40 of 40 | 7.5 | 0.3 |
| **The officer first,** then as open | 40 of 40 | 11.1 | 0.1 |
| *The same, if the reserve came anyway* | 40 of 40 | 10.8 | 0.7 |
| *Only fighting* | 39 of 40 | 8.3 | 1.7 |
| *Lying in wait* | 40 of 40 | 16.2 | 1.0 |
| **Quiet,** second set, from the north-east | 40 of 40 | 7 | 0 |
| **Ambush,** second set, from the north-east | 40 of 40 | 8.2 | 0.2 |
| *The same without the fire lane* | 40 of 40 | 11.8 | 1.7 |
| **Open,** second set, from the north-east | 40 of 40 | 8.2 | 0.3 |
| *Only fighting,* second set | 40 of 40 | 8.5 | 1.0 |
| *Lying in wait,* second set | 40 of 40 | 20.0 | 0.6 |

In the open ways the commander takes over after the fourth turn. Going in costs less than lying in wait in both sets. Who only fights loses more in the first set than at Brannock (1.7 against 1.0 men).

**The medical chest** (ADR-098) stands at (26,10), the far end of the barn, with the reserve between it and the only door. `wendrel_find.txt` and `wendrel_b_find.txt` fetch it: first most of the reserve comes out, then one man goes in, just before the lorries come. The first loses nobody but has two down, the second loses three, and two without the geese (ADR-104). Both depend on their seed: of 60 rough tries in the first set one succeeded. When nobody sends the reserve, because the officer fell, it stays in the barn beside the chest. No way that fetches it quietly has been found yet.

**By hand** (an agent, one game each, first set, from the west): quiet won in 9 turns with nobody lost, loud lost in 10 with all five, an ambush won in 12 with nobody lost. Only the ambush, played last and knowing where the reserve sleeps, used the fire lane behind the gate: it pinned the first man of the reserve before he fired. In the loud game the shooting began in the orchard, and the reserve went round.

**The officer first.** Corin goes round through the field in the south and takes him on turn 6, in the west of the road. The others wait behind the orchard, take its guard, and blow the west wall on turn 8. The alarm sounds, but the two in the barn stay there.

**Ambush, first set.** T3: Marek opens the wire. T5: Corin takes the yard patrol, Harker and Marek knock out the gunner and the clerk, and Brandt lays his lane behind the gate. The reserve walks into it and is pinned. T6: Vale storms the first of them. T7: Marek goes for the maps, and the others go back through the hole. T8: he leaves by the yard, out of their reach.

**Ambush, second set.** T2: Corin takes the guard in the garden. T4: he is missed, so the reserve comes to look. T5: it walks into Brandt's lane beside the barn, while Corin takes the old hand in the kitchen. T6: Vale storms who is pinned, Corin goes for the maps. T8: he is out by the back door.
