# Mission: Halden bridge

> **The map and the routes below no longer hold.** They were made for hexes of 100 metres. The game is now life size (ADR-063), so Halden becomes a new level: the last houses, the road, the river bank and the bridge.
>
> **What stays:** the job, the five people, the two sides to come from, the guard on the bridge, the patrol along the bank, the machine gun in the house on the road, a reserve pair, the missing report that pulls them away, and the lorries that need the bridge.
>
> **What is made again,** at the start of phase C: the level, the routes, the timing and the route test. The trial in phase B uses a smaller piece of it (#151).

The first full mission (phase C). Its south half is also the trial *The bridge guard* (phase B). The rules are in [GAME-DESIGN.md](../GAME-DESIGN.md). Hexes are (column, row), both from 0, as in `game/data/halden.json`. T5 = your 5th turn.

**This is a paper version.** It was written before the rules were final, and nobody has played it. The route test decides what stays.

## To change before it is built

| Below | Must become | Why |
| --- | --- | --- |
| Reserve on (14,6) and (15,5) | 2 hexes apart, also while walking | One burst must not pin both |
| Patrol S | Out, unless a way needs it | On the quiet way it only makes you wait on T1 |
| Quiet starts on T5, the ambush takes 14 turns | A first choice on T1-2, and 6 to 10 turns for each way | Waiting is what Lars dislikes. Everyone can throw a stone now, so you can make the gap yourself |
| Vale and Brandt have nothing to do on the quiet way | A use for them, such as a stone or a lane over the road | Every unit matters |
| Placing the charge | Hold (17,7) for one enemy turn, with (18,7) empty | No running in, placing and dying |
| A hidden shot does full damage | It does 3-5 and pins | "1 left" below becomes 1 to 3 left |
| One set of routes | Two sets, before the test of playing it again | Otherwise you only repeat the answer |
| "S and G still look for you" in the alarm | Guards stay, patrols go to their alarm posts | One rule for all |

**Why this map.** Two separate woods lead to within 2 to 4 hexes of the village, with an open way in between. The bridge at (18,7) is both the target and the only road for the reinforcements. So the job is a choice too: blow it early to be safe, or late with the enemy on it.

## Briefing

> The bridge at Halden feeds their whole southern front. Blow it up and get out.
> *Through the south wood. Empty the village. Straight in.*

**You:** Corin (scouts), Harker (rifles), Vale (rifles), Brandt (machine gun), Marek (engineers).

**Job:** blow up the bridge at **(18,7)**. It can be reached from one hex on this side: **(17,7)**.

**Start:** place each unit in either wood. A split force is allowed. The game proposes a good default, so one tap starts.

| Start area | Hexes |
| --- | --- |
| North wood | (9,0) (10,0) (8,1) (9,1) (10,1) (8,2) (9,2) (8,3) (9,3) (9,4) |
| South wood | (12,13) (13,13) (14,13) (11,14) (12,14) (13,14) (14,14) (13,15) (14,15) |

**Way out:** the north edge (8,0)-(14,0) and the south edge (10,15)-(17,15), or *Slip away*.

## The map

Numbers show the stop of a patrol on turn 1, 2, 3, 4. After that they repeat.

```
     0  1  2  3  4  5  6  7  8  9  10 11 12 13 14 15 16 17 18 19 20 21 22 23
 0   f  f  f  f  .  .  .  .  .  f  f  f  .  N3 .  =  .  f  .  ~  .  f  f  f
 1    f  f  f  .  .  .  .  .  f  f  f  f  .  .  .  =  .  f  .  ~  .  .  f  f
 2   .  f  .  h  h  h  .  .  f  f  f  N4 f  N2 .  =  .  .  .  ~  .  h  h  f
 3    .  .  h  h  h  h  .  .  f  f  f  f  f  .  =  .  .  .  .  ~  .  h  h  .
 4   .  .  .  h  h  h  .  .  .  f  f  N1 f  .  =  .  .  .  .  ~  .  .  h  .
 5    .  .  .  .  .  .  .  .  .  .  f  f  f  .  =  Q2 .  .  ~  .  .  .  .  .
 6   .  .  .  .  .  .  .  .  .  .  .  .  .  .  Q1 v  .  .  ~  .  .  =  =  =
 7    =  =  =  =  =  =  =  =  =  =  =  =  =  G  v  v  =  X  B  =  =  .  .  .
 8   .  .  .  .  .  .  =  .  .  .  .  .  .  =  v  v  .  R34~  .  .  =  .  .
 9    .  .  .  .  .  .  =  .  .  .  .  =  =  .  .  .  .  .  ~  .  .  =  .  f
10   .  .  .  .  .  .  =  .  .  =  S1 =  S2 f  f  .  .  .  .  ~  .  =  f  f
11    .  f  .  .  .  .  =  =  =  .  .  .  f  S3 f  f  f  R12~  .  .  =  f  f
12   f  f  .  .  .  .  .  =  .  .  .  S4 f  f  f  f  f  .  ~  .  .  =  .  .
13    .  .  .  .  .  .  .  =  .  .  .  f  f  f  f  f  .  .  ~  .  .  =  h  .
14   .  h  h  f  f  .  .  =  .  .  .  f  f  f  f  .  .  .  .  ~  f  =  h  h
15    .  .  f  f  f  f  .  =  .  .  f  .  f  .  .  .  .  .  .  ~  .  =  .  .
```
f wood · v village · h hill · = road · ~ river · X = where you place the charge

## The enemy: 7 groups, strength 6

| | Who | Where | Looks | Alarm post |
| --- | --- | --- | --- | --- |
| **B** | Guard, riflemen | (18,7), on the bridge | East, over the river. **West on T3, T7, T11…** | stays |
| **G** | Guard, machine gun | (13,7), first house on the road | West, always | stays |
| **N** | Patrol, riflemen | (11,4) → (13,2) → (13,0) → (11,2) | where it walks | (16,6) |
| **S** | Patrol, riflemen | (10,10) → (12,10) → (13,11) → (11,12) | where it walks | (16,8) |
| **R** | Patrol, riflemen | (17,11), (17,11), (17,8), (17,8) | where it walks | (17,8) |
| **Q1, Q2** | Reserve pair, riflemen | (14,6) and (15,5) | South-west, north-west | attack the flag |

Paths between the stops, for the data:
- N: (11,4)-(12,4)-(12,3)-(13,2) · -(13,1)-(13,0) · -(12,0)-(11,1)-(11,2) · -(10,3)-(11,4)
- S: (10,10)-(11,10)-(12,10) · -(13,10)-(13,11) · -(12,11)-(11,11)-(11,12) · -(10,11)-(10,10)
- R: waits · (17,11)-(18,10)-(17,9)-(17,8) · waits · (17,8)-(16,9)-(17,10)-(17,11)

**Reports:** in the enemy's turn after T4, T8, T12… At that moment N stands on (11,2), S on (11,12) and R on (17,8). The reserve searches there if one is missing.

**Reinforcements:** one wave of two groups of riflemen by lorry. An alarm called in the enemy's turn after T*n* brings them in the enemy's turn after T*n+3*: from (23,6) along the road to (20,7) and (21,6). One turn later they cross to (18,7) and (17,7). **If the bridge is down, they stay on the far bank** and can only shoot across.

**Three facts the player can find out:**
1. T5-T6 is a gap: B looks east, and R stands far south with his back to the wood.
2. N is alone in the wood on T5, just after a report.
3. One *Suppress* on G also pins Q1, next to it. It doesn't reach Q2.

## Way 1. Quiet: through the south wood

Everyone starts in the south wood. Goal: two silent kills in the gap, then the charge. **8 turns, no alarm before the blast.**

| Turn | What you do |
| --- | --- |
| T1 | Wait and hide. S walks past north of you |
| T2 | Corin (12,13) → (15,13) |
| T3 | Corin sneaks to the edge at (16,11), and **Observes** R: his whole route is on the map. Harker → (15,13) |
| T4 | Corin sneaks to (17,9), right behind R, who looks north. Harker → (15,12), Marek → (15,13). *After this turn R walks past Corin to the south, and everyone reports. All present* |
| T5 | Corin sneaks to (17,7): **Takedown** on B, sure. Harker sneaks to (16,11): **Storm** from hiding on R, sure. Its noise reaches 5 hexes. B is already down, and the next enemy is 6 away, so do it in this order. Marek walks to (17,10) |
| T6 | Corin moves out, to (16,9). Marek walks to (17,7) and places the charge. Harker back into the wood |
| T7 | Marek → (17,10), Corin → (17,11) |
| T8 | Marek sneaks into the wood at (16,11) and **sets it off**, before the report that would miss two groups. Corin → (16,13). Nobody sees you: everyone is home |

Vale and Brandt stay in the wood as insurance. That is the price of this way: two units with little to do. Better players will use them, for example to be ready for S.

## Way 2. Ambush: empty the village

Everyone starts in the north wood. Goal: use their own rule against them. A missing report pulls the reserve into the wood. **About 14 turns.**

| Turn | What you do |
| --- | --- |
| T1 | Corin (9,4) sneaks to (10,4), right behind N, and **Observes** him. You now know where he will report |
| T2-4 | Corin back to (9,4). Others wait. *(9,3) is a bad place: N passes next to it on his way to (11,4), facing it* |
| T5 | N is back at (11,4). Corin sneaks to (10,4): **Takedown**. The next report is 4 turns away |
| T6-7 | Set the trap around N's last report place (11,2): Corin (12,4), Harker (11,4), Vale (10,4), Brandt (9,4). Marek stays back at (8,1) |
| T8 | Wait. *N is missing: Suspicious. The reserve leaves the village* |
| T9 | Wait. They come through the clearing at (13,3) and (14,2). *They end on (11,2) and (12,2), backs to you* |
| T10 | Corin → (12,3): **Takedown** on Q2. Harker → (11,3): **Storm** on Q1. Both sure. G hears the storm at exactly 5 hexes, and comes to look |
| T11 | G leaves his house for the wood. Vale waits for him beside his path |
| T12 | The village is empty. Move in. *Report: more groups missing. Alarm, the wave comes in the turn after T15* |
| T13 | From the houses (15,7) and (15,8), four hidden units have four certain shots at B and R |
| T14 | Marek to (17,7), places the charge. S may come to the bridge |
| T15 | **Blow it**, just before the lorries arrive. Or wait one turn and have them on it |

## Way 3. Open attack: straight in

Harker, Vale and Brandt in the north wood, Corin and Marek in the south. Goal: win the village before the others arrive. **About 9 turns, and you will bleed.**

| Turn | What you do |
| --- | --- |
| T1 | Wait until N has walked away from (11,4) |
| T2 | Brandt (9,4) → (10,5), at the edge, 4 hexes from G. Harker (8,3) → (11,4). Vale (9,3) → (10,3). In the south Corin → (15,13), Marek one hex closer |
| T3 | Brandt hasn't moved: **Suppress** on G, which pins Q1 too. Vale → (12,3): a hidden shot on Q1, sure, 5 damage. Harker → (13,6): **Storm** on the pinned G. He now stands in the gun's house. *Q2 calls: alarm. The wave is due after T6* |
| T4 | Finish Q1, who has 1 left. Two grenades or a flank shot for Q2. N turns round and comes from behind |
| T5-6 | Through the village to (15,7) and (15,8). S and R now stand near the bridge with B. Corin hits R from the south: two fronts, so someone always shows his side |
| T6 | *The lorries stop at (20,7)* |
| T7 | Marek to (17,7) under fire. Brandt pins whoever can see him |
| T8 | Blow it with the first lorry on the bridge, or lose the race: then you face the wave in the village |
| T9 | Break contact through the south wood |

## Way 1 goes wrong, and recovers

| Turn | What happens |
| --- | --- |
| T4 | Corin is in a hurry and **walks** to (17,9) instead of sneaking. Walking is heard within 2 hexes: R and B both get a **?**. *R turns round and sees him in the open:* **!** |
| T5 | R will call at the start of the enemy's turn. A shot would be heard by all, so there is no silent way left. **You choose loud.** Harker → (16,11), still hidden: 100%, 5 damage, R has 1 left. Corin shoots at 75%, to finish him. **He misses.** Brandt runs through the wood. *Alarm: the wave is due after T8. R and B hit Corin: he is down* |
| T6 | Harker → (16,10): **grenade** on R, always 3. R falls. Marek → (17,10): **Rescue**. Corin is back with 3. Brandt reaches (16,11). *The reserve attacks the flag and comes round the houses, to about (16,7) and (16,8)* |
| T7 | Brandt didn't move: **Suppress** pins both. Harker and Vale **Storm** them. The reserve is gone, and no dice were needed |
| T8 | B is alone. Two shots from the side. *The lorries stop at (20,7)* |
| T9 | Marek to (17,7), places the charge, and stays there under fire for one turn. *The first lorry drives onto the bridge* |
| T10 | Marek steps back to (17,9) and **blows it**: 8 on the bridge, 4 next to it. S and G still look for you. Everyone into the south wood, and home unseen |

Corin made one mistake and had one bad roll. It cost strength and a wound, no unit. What saved it: Harker still hidden, Brandt close behind, and the reserve coming to a known flag. A second mistake on T6 would have cost him his life.

## What I checked, and what I didn't

A script played the routes on the real map rows, with the walking costs, front, line of sight, red and noise:
- **Way 1:** all 8 turns. No **?** at any step.
- **Way 2:** T1-T10, including the reserve's walk, which I drew by hand. No unseen step went wrong; G hears the storm. T11-T15 is my expectation.
- **Way 3:** places, distances and lines of sight up to T3. The rest is a story, not a test.
- **The recovery:** distances, ranges and lines of sight. The dice and the enemy's choices are made up.

Nobody has played this. Fixed while checking: the first layouts had no quiet way at all, because one patrol always looked along the river bank. **So every mission needs this route test in the test suite:** at least one way without a **!** must exist.

Lone groups can be taken on T5 because B and R both look away then. On purpose: that is Way 1, and it takes two units that act in the same turn.
