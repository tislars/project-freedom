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

**All phases are being built now, one after the other.** Lars asked for the whole revamp without waiting at each gate. The gates stay his: they are open until he has played, and what he finds goes first.

**The art style** is chosen: a field sketch, in watercolour by day and in chalk at night (ADR-064, [#157](https://github.com/tislars/project-freedom/issues/157)). The first playable may still use plain shapes. Phase C needs the style.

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

## Order in phases A and B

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
