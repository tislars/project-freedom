# Mission: The brickworks

Mission 5B: the road when the ferry failed, or when you choose it after winning there. Level `game/data/levels/keldrow.json` (40 × 28 hexes), mission `game/data/missions/keldrow.json`. Hexes are (column, row). The rules are in [GAME-DESIGN.md](../GAME-DESIGN.md).

![The level](keldrow.jpg)

*Blue: where you can start. Red: the two places where the crew can be.*

**The job:** free the tank crew, Merrick and Tess, and get out. **You:** five of the team, by default Corin (scout), Harker and Vale (riflemen), Brandt (gunner), Marek (engineer).

**The idea:** sheds and rows of bricks cut the yard into short lines of sight, unlike any other map. You are always close when you are seen, and so are they. The man with the bread knows where the crew is: observe him, or go and look.

**Who can join you:** Ivo, the driver of the tank, who got away. He hides near the clay pit. The crew itself goes home.

**After a won ferry** the tank crew is home already. Then two prisoners from another company, Sabin and Ilse, sit in the same places, and Ivo is a rifleman who got away from there.

**Where you start:** the wood in the west (the default) or the wood by the clay pit.

## The place

| Where | What it is good for |
| --- | --- |
| West door of the south shed, (7,18) | Two grenades from (6,18) and (5,18) reach both jailers inside |
| South door of the south shed, (14,19) | Straight into the room of the crew. An old hand stands before it |
| Between the sheds, rows 14 to 16 | Out of sight of the yard |
| North shed | A covered way from the west to the track. One of the reserve may be in it |
| **Hoist** behind the kiln, winch at (16,6) | Its bricks hang over (19,7), where the man with the bread stops. Drop them on him and go: who stays beside the winch is found |
| South door of the kiln, (18,5) | Straight into the room of the crew |
| Rows of bricks, columns 23 to 33 | You can't see or shoot past them. Every gap is an ambush, for both sides |
| Crops in the south-west | A slow, hidden way round to the south shed. In the first set the dog comes into them, and you have to let it pass |
| Edge of the clay pit | The way from the south-east. A patrol walks it. In the first set it is the dog: three turns out of six it is on the track north of the water |

## The enemy: 9 groups, two sets

| | First set: the crew in the south shed | Second set: the crew in the kiln |
| --- | --- | --- |
| Bread | From the hoist, (19,7), to the sheds and back. He knows | From the kiln to the track and back. He knows |
| Door | An old hand at the south door | An old hand at the west wall |
| Jailers | Two in the west room, one with a machine gun | A machine gun in the east room |
| Yard | Machine gun, between the sheds and the kiln | Machine gun, looks into the rows |
| Rows and track | Patrol through the rows | Two men, one with a machine gun, along the track |
| Pit | **The dog and its handler,** a round of six turns: into the crops, back to the water, three turns on the track | Patrol, north of the water |
| West | Patrol, from the track to the wood | The same, another round |
| Reserve | One at the office, one in the north shed | Two in the south shed |

Five turns after an alarm, two men come by lorry from the east and go to the crew. Two more come up the track from the south, and look for you.

**The dog** (ADR-100) smells everyone within 3 hexes. It never comes near where you start, so you have time to look at its line. It is in step with the man with the bread: while both are away, the old hand at the south door is alone. Ivo hides beside the track, so go to him while the dog is in the crops, or throw a stone.

## The ways that are tested

The first set was measured again with the dog. The simple commander doesn't look at its line. *Without its nose* is the same round for an ordinary rifleman.

`game/tests/routes/keldrow_*.txt` for the first set, `keldrow_b_*.txt` for the second. A test plays each of them with one seed. The numbers are averages over 40 seeds, where a simple commander plays on when the written way ends. An agent played it by hand from the clay pit: won quietly in 14 turns, nobody lost.

| Way | Won | Turns | Lost | Strength lost |
| --- | --- | --- | --- | --- |
| **Quiet,** from the west | 40 of 40 | 7 | 0 | 12% |
| **Ambush,** from the west | 34 of 40 | 11.2 | 1.9 | 55% |
| **Open,** from the west | 37 of 40 | 7 | 1.3 | 47% |
| *Only fighting* | 36 of 40 | 5.9 | 2.8 | 63% |
| *Lying in wait* | 10 of 40 | 14.8 | 4.9 | 87% |
| **Quiet,** second set, from the west | 40 of 40 | 7 | 0 | 12% |
| **Ambush,** second set, from the west | 40 of 40 | 10.4 | 1.2 | 48% |
| **Open,** second set, from the clay pit | 40 of 40 | 8.7 | 1.3 | 47% |
| *Only fighting,* second set | 34 of 40 | 7.7 | 2.6 | 68% |
| *Lying in wait,* second set | 35 of 40 | 14.9 | 2.0 | 59% |

The first set was played once more after the man with the bread got his stop under the hoist (ADR-105). Only the ambush changed, and its turns and strength are from before. *Only fighting* wasn't played again.

**With the hoist,** first set, `keldrow_hoist.txt`: Corin goes round behind the kiln and lets the bricks fall on the man with the bread on turn 7. Two turns later the others come: 33 of 40 won, 2.5 lost. Without the bricks the same way wins 22.

Without its nose: 40, 35, 33, 36 and 10 of 40. So the nose itself changes little for who can't read it, and the round does: lying in wait won 21 of 40 with the patrol of before.

**From the clay pit, first set.** The dog goes north, Corin creeps along the south bank, goes round it through the crops and comes back on its heels: won in 13 turns. The old hand is missed on turn 12, so the crew waits in a corner of the room.

Before the dog, with two of yours at half strength, the ambush and open ways win 72% to 100% and lose 1 to 2.9. Only fighting wins 80% and 48%. Next to Orrin, lying in wait pays less here, and only fighting is worse on the second set but not on the first.

**Ambush, first set.** T1: Corin takes the patrol at the track. T4: he is missed, and the man in the north shed walks into Brandt's lane. T5: Vale storms him.

**Open, first set.** T1: the same patrol. T2: Harker and Vale throw a grenade each through the west door, and both jailers are out before the alarm goes.

**Ambush, second set.** T4: the reserve comes out of the south shed one by one, through Brandt's lane.
