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
| Road | The shortest way, and everybody looks at it. Reinforcements come along it from both ends |
| Church, with a bell rope at (15,10) | In by the south or the east door. Ring it, and everyone within 15 hexes comes to look: also the guard on the bridge |
| Telephone, (20,12) | On the square, between the church and the inn. It calls the lorries |

## The enemy: 8 groups, four sets

The seed decides which set you meet. *Play another way* takes the next one. The first two were made by hand. The third and fourth came from the patrol workshop (ADR-097, numbers 149 and 130), and **Lars** still has to judge them.

| | First set | Second set |
| --- | --- | --- |
| Bridge | Guard. Looks back at the village every 4th turn | The same, on the 3rd |
| Bank | Patrol, south of the bridge. In the alarm he holds the south bank | Patrol, along the whole bank. First north to the end of the orchard hedge: on turn 4 he looks along it, on turns 3 and 5 at the river. The same in the alarm |
| Orchard | Patrol behind the church | Guard behind the hedge |
| South | Guard at the hedge | Patrol through the alley, as far as the south wood: on turn 3 he looks into it |
| Machine gun | Corner house, over the field | Inn, over the road |
| Street | Patrol, begins at the square | Patrol, begins in the west |
| Reserve | Two groups near the church | Two groups further west |

| | Third set | Fourth set |
| --- | --- | --- |
| Bridge | Guard on the bridge itself, looks at the village | Guard before the bridge, looks the other way every 4th turn |
| Bank | Patrol from the church to the orchard hedge | Patrol from the bank through the village to the church |
| Orchard | | Patrol between the alley and the field |
| East, west | Guard across the river | Guard at the west end, behind the field |
| Alley | Patrol in the west, to the church | |
| Street | Patrol around the field, as far as its south hedge | Patrol between the square and the inn |
| Machine gun | In the north, near the orchard hedge | At the north edge |
| Reserve | One group by the corner house, one in the west | One across the river, one near the square |

They report every 4 turns. A missing group draws the reserve to where it last reported. Six turns after an alarm two lorries come. The one from the east brings a machine gun and a rifle group to the bridge. The one from the west brings two rifle groups who come looking for you.

**The telephone** stands in the open, next to a group of the reserve in the first set, and the street patrol comes past it. From the north wood the engineer can reach it on turn 4, between the church and the inn. He cuts it in silence, and it is dead on turn 5. A grenade from the corner of the church does it at once, but then the alarm sounds. From the south you have to cross the road.

## The ways that are tested

`game/tests/routes/halden_*.txt` for the first set, `halden_b_*.txt` for the second, `_c` and `_d` for the third and fourth. A test plays each of them with one seed. The numbers here are the averages over 40 seeds, and 60 for the telephone. In the ambush ways a simple commander plays on after the first turns, in the second open way it plays everything. Agents played it by hand from the north: the second set quietly (8 turns, nobody lost, before the patrol at the hedge was changed), and the first with the telephone cut, which ended in the alarm (25 turns, nobody lost). A loud game, played carelessly, lost all five.

| Way | Won | Turns | Lost |
| --- | --- | --- | --- |
| **Quiet,** from the south | 40 of 40 | 7 | 0 |
| **Ambush,** from the north | 40 of 40 | 11.0 | 0.2 |
| **Open,** from the south | 39 of 40 | 9.6 | 0.5 |
| **Telephone,** from the north, with a grenade | 59 of 60 | 12.3 | 1.1 |
| The same, but a shot instead of the grenade | 60 of 60 | 11.2 | 0.6 |
| **Bell,** second set, from the north, without the commander | 40 of 40 | 12 | 0.05 |
| *Only fighting* | 38 of 40 | 7.7 | 1.0 |
| *Lying in wait* | 40 of 40 | 17.8 | 0.9 |
| *Lying still* | 31 of 40 | 19.5 | 2.0 |
| *Only waiting* | 0 of 40 | | 5 |
| **Quiet,** second set, from the north | 40 of 40 | 8 | 0 |
| **Ambush,** second set, from the south | 39 of 40 | 8.4 | 0.6 |
| **Open,** second set, from the south: the same as only fighting | 39 of 40 | 7.1 | 0.7 |
| **Telephone,** second set, from the north, cut | 54 of 60 | 11.9 | 1.5 |
| The same without cutting it | 45 of 60 | 12.6 | 2.4 |
| *Lying in wait,* second set | 40 of 40 | 16.6 | 1.1 |
| *Lying still,* second set | 38 of 40 | 18.6 | 0.6 |
| *Only waiting,* second set | 0 of 40 | | 5 |
| **Quiet,** third set, from the north | 40 of 40 | 10 | 0 |
| **Ambush,** third set, from the north | 38 of 40 | 11.2 | 0.9 |
| **Open,** third set, from the south: the same as only fighting | 40 of 40 | 8.0 | 0.7 |
| *Lying in wait,* third set | 40 of 40 | 16.6 | 0.8 |
| *Lying still,* third set | 35 of 40 | 20.7 | 1.9 |
| *Only waiting,* third set | 0 of 40 | | 5 |
| **Quiet,** fourth set, from the south | 40 of 40 | 5 | 0 |
| **Ambush,** fourth set, from the south | 40 of 40 | 9.1 | 0.6 |
| **Open,** fourth set | 39 of 40 | 7.7 | 0.9 |
| *Only fighting,* fourth set | 39 of 40 | 7.9 | 1.0 |
| *Lying in wait,* fourth set, the same as lying still | 37 of 40 | 20.4 | 1.6 |
| *Only waiting,* fourth set | 39 of 40 | 17.2 | 1.2 |

In the first ambush Corin now stays out of sight after his takedown. The first set's telephone, the second set without cutting it and *only waiting* were measured before the bank patrol got his new round and post.

Turns are those of the missions that were won. *Only waiting* stays put for nine turns, takes loners who come by, and then goes in. It never shoots back in those nine turns, and that is why it always loses. *Lying in wait* (`camp`) does fight back once it is found, and after twelve turns it goes in. *Lying still* (`lie`) shoots only from within 3 hexes of where it began. All with the rule and the reinforcements of ADR-068.

**Open, first set.** T2: Corin takes the guard at the hedge, and the others go through the crops to the corner house. T3: Vale's shot from hiding pins the machine gun. Then a simple commander fights through the village.

**Quiet, first set.** T2: Corin takes the guard at the hedge. T4: he is missed, and the reserve goes there, while you slip through the boathouse. T5: Corin takes the patrol on the bank. T6: he takes the guard on the bridge, and Marek places the charge. T7: all of them come up under the bank, 8 hexes clear of the patrols, and then blow it.

**Quiet, second set.** T2: Corin takes the guard in the orchard. T3: the bank patrol stands at the end of the hedge and looks at the river, so three of you cross to the far side of the gap, and the others stop before it. T4: he looks along the hedge, and nobody moves through his view. Taking him now would make two missing men at one report, and that is the alarm. T5: he turns to the river, and Corin takes him. T6: Vale knocks out the gunner in the inn, Harker storms the bridge guard, and Marek places the charge. T7: Marek blows it from behind the inn, and Vale makes sure of the gunner. T8: he leaves last.

So cutting it in silence pays. The grenade doesn't in the first set: the lorries come six turns after the alarm, when most of the fight is over, and Harker stands exposed for it.

**Telephone, first set.** T3: Corin takes the patrol in the orchard. T5: Marek and Vale shoot the reserve that comes to look, and Harker throws a grenade at the telephone from beside the church. The alarm sounds, and no lorry comes.

**Telephone, second set.** T2: Corin takes the guard in the orchard. T4: Marek sneaks past the church and cuts the telephone, while the reserve looks for the guard. T5: shoot them.

**Bell, second set.** T5: Corin takes the guard in the orchard. T7: Harker rings the bell in the church and gets out to the bushes beside it. Five come to look, also the guard on the bridge. T8: Marek places the charge while nobody is there. T9: Corin takes the guard who comes back, and Vale sets it off. The alarm sounds. It is slower than the quiet way, and Marek is often shot at on the way out (ADR-095).

**Quiet, third set.** Round the west of the village and along the south hedge, while the patrols are in the north. T7: Corin observes the guard on the bridge. T8: Marek crosses and places the charge on the far side. T10: Corin sets it off. Nobody is touched.

**Quiet, fourth set.** Fast along the south, and over the river on T3. T4: the charge. T5: Corin sets it off. Nobody is touched.
