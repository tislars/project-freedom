# Plan

The revamp after v0.8 ([design](GAME-DESIGN.md), ADR-058 to ADR-064). The old game has left the code ([#153](https://github.com/tislars/project-freedom/issues/153)). Each phase answers one question, and ends with a gate: a test Lars does on the tablet. Issues are written one phase ahead, not further, with labels `revamp A` to `revamp F`.

| Phase | Question | Result |
| --- | --- | --- |
| **A Clear the table** | Is this one game again? | New design, one list of battles, two modes less |
| **B First playable** | Is one small fight fun when you act and see at once? | *The village fight*, then *The bridge guard* |
| **C First mission** | Is a mission fun, and fun again another way? | All of [Halden bridge](missions/halden.md) |
| **D The switch** | Can the old game go? | One start screen, the old battle deleted |
| **E First campaign** | Do you care who comes home? | Six missions, wounds, veterans, replacements |
| **F The rest** | Does it last? | Four more missions, smoke, weather, polish |

**Where we are (27 December 2026).** Phases A to E are built, and part of F. Lars asked for the whole revamp without waiting at each gate. **No gate from A to F is closed yet:** they are his, and wait until he has played. What he finds goes first.

| Phase | Built | Still open |
| --- | --- | --- |
| A | Everything | Gate A |
| B | The village fight, the bridge guard, the speed test | Lars plays both ([#147](https://github.com/tislars/project-freedom/issues/147), [#151](https://github.com/tislars/project-freedom/issues/151)), and the speed on the tablet ([#158](https://github.com/tislars/project-freedom/issues/158)) |
| C | Halden, with two starts and four sets of routes, two of them from the patrol workshop (ADR-097). *Ahead*, and the slowest frame in the menu | Gate C ([#152](https://github.com/tislars/project-freedom/issues/152)), 30 frames per second ([#52](https://github.com/tislars/project-freedom/issues/52)) |
| D | The new home page, and the old game is gone | Gate D ([#153](https://github.com/tislars/project-freedom/issues/153)) |
| E | Six missions, the road, wounds, resting, skills, replacements, saving, names for the two countries | Gate E, and whether the tank at Orrin should do anything ([#154](https://github.com/tislars/project-freedom/issues/154)) |
| F | All ten missions of the road, seven played in one campaign. Night, larger text, a calm picture, left-handed, scars and the roll of the lost. New: the depot ([Corvane](missions/corvane.md)), the brickworks ([Keldrow](missions/keldrow.md)), the farm ([Wendrel](missions/wendrel.md)) and the halt ([Kestrane](missions/kestrane.md)) | Gate F. New in v0.12: the reserve searches houses, a missing soldier can be freed, *Pull in*, what an enemy lets slip, and one tank (ADR-081 to ADR-085). New in v0.13: a still screen is not drawn (ADR-086), and a bolt, a thud, a ricochet and footsteps. New in v0.14: a guard keeps looking, every result echoes, they learn, *Together*, choose your road, the diary, an officer, another six, the bell and the lamps, and a dog (ADR-087 to ADR-095 and ADR-100). Smoke is built too, but saves nobody by the numbers (ADR-099): keep or drop it? New in v0.15, because Lars asked for the last ideas too: rain and fog (ADR-096), before the gates asked for weather ([#155](https://github.com/tislars/project-freedom/issues/155)), two more sets of routes at Halden (ADR-097), something off your way (ADR-098), and the borrowed coat (ADR-101). New in v0.16, seven ideas that Lars picked ([#251](https://github.com/tislars/project-freedom/issues/251) to [#257](https://github.com/tislars/project-freedom/issues/257)): music that follows the lamp (ADR-103), geese (ADR-104), a load that falls (ADR-105), *Hold them* (ADR-106), bonds (ADR-107), the report of the enemy (ADR-108), and holding a place to see who watches it (ADR-109). All are proposed until he has played them |

**What Lars found in v0.9, and what came of it.** Thirteen games by hand and 2,400 by script went with it.

- Done: looking into a house before you go in, *Knock out* for all but the scout, and previews that warn for a guard who comes by and for one you lost sight of (ADR-067). Nobody shoots at a rescued man until his next turn, and a pinned soldier gets nothing for being hidden.
- The telephone at Halden, that calls the lorries until somebody breaks it (ADR-077). It takes the place of a second wave.
- After that, agents played more than a dozen games by hand on the new rules and maps. The quiet ones were won, and lost nobody. Loud was hard: at Halden and at Wendrel such a game lost all five, both partly by careless play. The simple commander does better than that, so the numbers may be kinder than the game.
- His to decide: the issues of [#191](https://github.com/tislars/project-freedom/issues/191).

**What v0.12 did to the balance.** Campaigns by the simple commander, 60 each for v0.11 and 90 now: quiet 100 and 100% won, mixed 80 and 82%, ambush 77 and 73%, open 63 and 55%. So loud got a little harder. Lying still didn't: the search finds who hides in a house, and that commander never does.

**To decide after playing.** It was all measured with scripts and played by agents, never by a person and never on a tablet.

- A thrown stone drew everyone within 10 hexes. Now 7, not through walls, and old hands don't come for it (ADR-070). Lars has to feel whether that is right.
- **Lying still and shooting back** won Halden with fewer men lost than going in. Now who shot stays exposed until he moves, and two of the reinforcements come for you (ADR-068). Going in is now better on most sets. Lying still is about as good on Ostrel's first set and on the second of Halden and Corvane. Lars has to feel whether moving after a shot is fun, and whether two men in your back are fair.
- The curve for who only fights, in men lost, the worse of the two sets: Millbrook 0.2, Halden 1.0, Ostrel 0.5, Sorrel 0.8, Orrin 1.1, Corvane 1.4, Keldrow 2.8, Wendrel 1.7, Kestrane 1.9, Brannock 1.0 (1.5 before the officer, ADR-093). So Halden is hard for a second mission, and the side roads Keldrow and Kestrane cost more than the end.
- In the alarm hidden soldiers now only slip home 8 hexes clear of the enemy (ADR-076). Lars has to feel whether the way out is exciting, or too hard after a loud way in.
- The mill takes 5 or 6 turns by its written ways, and who only waits for eight turns first loses a man or two. Who runs straight in still wins in 2 or 3. Is that right for a first lesson?

**The art style** is chosen: a field sketch, in watercolour by day and in chalk at night (ADR-064, [#157](https://github.com/tislars/project-freedom/issues/157)). All levels and soldiers are drawn in it.

## Gates

**A.** Lars has read the design and agrees with what goes.

**B.** On the tablet, all true:

- Without help he finds within a minute that he can choose his target.
- He plays it at least three times, in at least two different ways.
- He can say why a shot was 45%, 75% or sure.
- He never felt he was waiting to see what would happen.

**C.** He plays Halden twice, in two different ways, without being asked. He can say why he lost a unit. It takes 15 to 25 minutes, at a steady 30 frames per second. A script shows that only waiting and taking loners does worse than all three ways.

**D.** He plays from the new start screen for a few days and doesn't miss the old battles.

**E.** He finishes the campaign, and names a unit he wanted to save.

**F.** He starts a second campaign without being asked.

**If a gate fails:** adjust and test again, twice at most. If it is still not fun, we go back to the design. We do not add features to rescue it.

## Order in phases A and B, as it was planned

```
Clean-up     long front → choose your force → one list of battles ─┐
Speed        a drawn level on the tablet ─────────────────────────┤
Rules        move and fire ────────────────────────────────────────┴→ screen → actions → LARS TRIES IT ─┐
                    └→ sight, noise, hiding → guards ───────────────────────────────────────────────────┴→ stealth on screen → trial → gate B
```

The first touch is after the actions: *The village fight*, four of yours against four of theirs, without patrols or alarm. If one turn of that isn't fun, stealth won't save it.

The level is drawn beforehand (ADR-064), so the tablet only shows pictures. The speed test checks that this holds 30 frames per second.

## Risks

| Risk | What we do |
| --- | --- |
| Sneaking is another way of waiting | A first choice on turn 1 or 2, everyone can throw a stone, and at most one empty turn in a row. Tested by script |
| Everything ends in the same ambush | Maps with witnesses, a reserve that keeps its distance, and other jobs |
| Bad luck feels unfair | The chance is always shown first, planned attacks are certain, and there are two turns to save a unit |
| Life size is slow on the tablet | A speed test before the screen is built |
| Levels and models cost much more work than hex maps | One village first. Levels are put together from the same houses, walls and hedges |
| You lose the overview when the level is larger than the screen | Zoom out to all of it, the view goes to what happens, arrows at the edge |
| The project grows too big again | Seven pillars, few actions, one mode. A new one only comes in when another goes, or when a gate asks for it |

## Before the revamp

Phases 0 (design), 1 (one battle) and 3 (the battlefield) gave us the toolchain, the rules engine approach, and a look we partly leave behind (ADR-063). Phases 2, 4 and 5 of the old plan are dropped. That plan is at tag [`v0.8`](https://github.com/tislars/project-freedom/blob/v0.8/docs/PLAN.md).
