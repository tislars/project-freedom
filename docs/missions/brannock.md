# Mission: The road home

The last one. Level `game/data/levels/brannock.json` (40 × 28 hexes), mission `game/data/missions/brannock.json`. Hexes are (column, row). The rules are in [GAME-DESIGN.md](../GAME-DESIGN.md).

![The level](brannock.jpg)

*Blue: where you can start. Red: the two guns. Orange: where the tank stops, on the second set.*

**The job:** blow up both guns and get out. One charge at either does it. **You:** six of the team, by default Corin (scout), Harker and Vale (riflemen), Brandt (gunner), Marek and Ansel (engineers).

**The idea:** a battery on a hill, with wire below it and a track that ends between the guns. From the west you come up through bushes past the bunkhouse, where one of them sleeps. From the south you go through the wine house to the wire.

## The enemy, two sets

| | First set: 9 groups | Second set: 8 groups |
| --- | --- | --- |
| Guns | Crew and loader | The same, looking elsewhere |
| Below the guns | Machine gun | Rifleman |
| Wire | Patrol, and one on the terrace who comes by | One on the terrace, all along the wire |
| Track | Guard | **The tank** |
| Hill | **The officer,** on patrol. Without him nobody sends the reserve | Patrol, from the north-west |
| Reserve | One in the hut, one in the bunkhouse | One in the farm, one in the bunkhouse |

They report every 4 turns. Five turns after an alarm two lorries bring four men, from the north and the south.

**The tank** (ADR-085) comes up the track and stands between the guns on turns 3 and 4, and again 8 turns later. Then it drives back to the road. In the alarm it goes to the guns and looks west.

## The ways that are tested

`game/tests/routes/brannock_*.txt` for the first set, `brannock_b_*.txt` for the second, all from the west. The numbers are averages over 40 seeds, where a simple commander plays on when the written way breaks.

| Way | Won | Turns | Lost |
| --- | --- | --- | --- |
| **Quiet** | 40 of 40 | 9 | 0 |
| **Ambush** | 40 of 40 | 7.0 | 0.8 |
| **Open** | 40 of 40 | 8.2 | 0.7 |
| *Only fighting* | 40 of 40 | 6.7 | 1.0 |
| *Only waiting* | 36 of 40 | 15.6 | 1.7 |
| **Quiet,** second set | 40 of 40 | 9 | 0 |
| **Ambush,** second set | 40 of 40 | 7.2 | 0.3 |
| **Open,** second set | 40 of 40 | 9.3 | 0.9 |
| *Only fighting,* second set | 80 of 80 | 6.3 | 0.2 |
| *Only waiting,* second set | 80 of 80 | 14.2 | 0.5 |

**Past it.** On the second set Corin takes the loader on turn 5, just as the tank has gone, and Marek lays the charge on turn 6.

**Blowing it up.** A stone brings four of them to the wire, where two grenades wait. The alarm holds the tank at the guns, looking west. Harker runs round it and throws his last grenade from its side.

**By hand** (an agent, one game from the south, second set): too early out of the bushes, the tank sees you from the track. Waiting until it had passed worked, but the crew came to look. A fight with the tank at the guns: won in 12 turns with two lost. The commander played the second half.
