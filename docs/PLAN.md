# Plan

Each phase answers one question, and ends with a gate: a test Lars does on the tablet. The next phase starts only when the gate is passed. Lars chose to do phase 3 before phase 2. Issues are written one phase ahead, not further.

| Phase | Question | Result |
| --- | --- | --- |
| 0 Design | What are we making? | Design, decisions, chosen map style |
| 1 One battle | Is planning against a hidden plan fun? | A playable battle with plain shapes |
| 2 The opponent | Does the enemy feel like someone with a plan? | A believable AI and all objectives |
| 3 The battlefield | Does it look and feel right? | The living staff map, effects, sound |
| 4 The campaign | Do you want to start another campaign? | The long front, veterans, saves |
| 5 Content and polish | Does it stay interesting and fair? | Full content, balance, tutorial |

## Phase 0: Design

- [x] Core idea, session length, setting, luck, information, map, look
- [x] First version of the design, ADRs and plan
- [x] Lars reads the design and corrects it
- [x] Three mock-ups of the same battle in different staff map styles ([mockups](mockups/README.md))
- [x] Lars chooses a style: painted relief with 3D units (ADR-013)

**Gate:** Lars can explain the game in two sentences, wants to play it, and has chosen a style. **Closed by Lars.**

## Phase 1: One battle

The most important phase. No art, menus, campaign or sound. **Built.** Lars judged v0.4 good and asked for more mechanics and polish. So v0.5 brings some of phases 2 and 3 forward (ADR-018, ADR-019).

1. Project and toolchain: Docker, tests, web build, APK
2. Simulation: hexes, movement, beats, collisions
3. Simulation: sight, fire, suppression, assault
4. Drawing orders and playing back a turn
5. What each side knows, and contacts on the map
6. The forecast, including arrows for enemy units
7. A simple AI with two plans: pin and flank, and hold
8. Two hand-made maps with the objectives Take and Hold
9. Speed measurement of the simulation on the tablet, for ADR-007: 54 ms per enemy plan in v0.5 (ADR-020)

Included: rifles, machine guns, scouts, tanks, mortars and the anti-tank gun, and smoke for the mortars (ADR-016).

**Gate:** Lars plays five battles over several days. All of these must be true:

- He wants to play a sixth.
- He can explain why he lost a battle, and what he would do differently.
- The battles did not all call for the same plan.
- A turn takes about a minute and a half and does not feel like work.

**Closed by Lars.**

**If the gate fails:** adjust the rules and test again, twice at most. If it is still not fun, we return to phase 0 and choose another core idea. We do not add features to rescue it.

## Brought forward in v0.5

- From phase 2: commander characters, and studying a battle with the enemy's plan visible
- From phase 3: engineers, the painted map, light, weather and lasting damage

## Phase 3: The battlefield

**This is the current phase.** The battle must look, sound and feel right. The work is in the GitHub issues labelled `phase 3`, based on ten computer-played battles on the real screen in v0.5 ([pictures](playtests/v0.5/)). Map generation is also part of this phase, but has no issue yet.

**Gate:** a screenshot looks like a finished game, and it runs at a steady 30 frames per second on the Pad 7 (ADR-021).

## Phase 2: The opponent

**Next, after phase 3.**

After v0.7 Lars asked for bigger ideas for the game itself, and then to build them. Twenty of the 23 in [IDEAS.md](IDEAS.md) are in v0.8, and he still has to judge them on the tablet. *Quiet hours*, *The Duchess* and *The long way round* are skipped for now.

The enemy must feel like someone with a plan (design, section 8). The three commanders and studying a battle afterwards are already in v0.5. What remains, in this order, because the study view is how we judge everything after it:

1. Study view: also show what the enemy knew, and say when and why it changed its plan
2. Plan search: more kinds of plans, such as breakthrough and delay, tested against more guesses and further ahead than two turns, within 2 seconds on the tablet
3. Feints, using only what the enemy knows about what you can see
4. Objectives: Raid and Rescue, each with a map that fits it. Break through and Delay are in v0.7
5. `make balance` compares plans, commanders and objectives, so no single one always wins

After playing v0.6, Lars also asked for longer battles, large maps and a mode with supplies. Together with battles for several places, Break through and Delay they are in v0.7 (issue 78), and Lars still has to judge them on the tablet. Raid and Rescue get an issue after that.

**Gate:** Lars plays battles on several objectives. All of these must be true:

- The enemy surprises him with something he could have seen coming, and the study view shows it.
- It beats him sometimes.
- He can tell the commanders apart by how they play.

## Later phases

| Phase | Scope | Gate |
| --- | --- | --- |
| 4 The campaign | The long front (ADR-043) and veterans (ADR-056), both in v0.8 as a first version, abilities, doctrines, unlocks | Lars finishes a campaign and starts another without being asked |
| 5 Content and polish | More doctrines, maps and commanders, difficulty levels, tutorial, balance through automatic games | Ten campaigns with clearly different playstyles, and none that always wins |

## Risks

| Risk | What we do |
| --- | --- |
| The AI feels random or stupid | Recognisable plans, tested in phase 1 with a simple version |
| Results feel like guessing | Better clues before more units; the forecast shows what is certain |
| One plan always wins | Automatic games compare plans; objectives and terrain vary |
| Planning takes too long | At most 10 units, orders that run over several turns |
| The project grows too big again | Section 10 of the design, the gates, and content only after the core works |
