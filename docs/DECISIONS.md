# Decisions

Architecture decision records, newest last. A record is not rewritten when we change our mind: a new one replaces it and says so.

**Status:** *Accepted* means Lars chose it, or it carries over from project-zero. *Proposed* means the agent chose it and Lars can still object. *Ended* means that nothing in the game follows it any more. *Still applies* is said of records from before the revamp (ADR-058) that do count.

## ADR-001: Start over, and prove the fun first

**Status:** Accepted

**Context:** project-zero works, but it is too big and not fun on a tablet. After its fifth milestone the verdict was that it was "the same move over and over", while working out where to attack was the fun part. That came after the map, units, economy and AI had been built.

**Decision:** a new game around planning the attack. No game code or art is taken over. The first thing we build is one playable battle with plain shapes, and nothing else is built until that is fun.

**Consequences:** the first builds look poor on purpose. If the battle isn't fun, we change or drop the idea after weeks of work at most, not after a whole game.

## ADR-002: Both sides plan in secret, then act at once

**Status:** Replaced by ADR-058. Was: accepted

**Context:** the alternatives were alternating turns with visible enemy intentions, an XCOM-like squad, and a deck of order cards.

**Decision:** simultaneous turns, resolved in six beats.

**Consequences:** prediction and feints become the core skill, and there is no waiting for the enemy's turn. The opponent must plan believably, which is the largest risk (ADR-007). The rules need clear answers for collisions and for things that happen on the same beat.

## ADR-003: No chance in the rules

**Status:** Replaced by ADR-059. Was: accepted

**Context:** XCOM's hit percentages create stories, but also losses that feel undeserved.

**Decision:** the outcome of orders is fixed. Chance is used only to create situations: maps, enemy forces, rewards, and the enemy's choice between plans that are about equally good.

**Consequences:** the forecast can be exact. Tension has to come from the enemy's plan and incomplete information. Balance errors are more visible, because no luck hides them.

## ADR-004: Small hidden hexes

**Status:** Replaced by ADR-063. Was: accepted

**Context:** Lars wants to feel free on a medium to large map. Free movement makes exact results hard to compute and to understand.

**Decision:** the rules use a grid of about 24 × 16 hexes. The map looks natural, hexes appear only while planning, and arrows are smoothed.

**Consequences:** the Pad 7's screen is about 24 cm wide, so a hex is about 1 cm and can be tapped without zooming. Terrain art must follow the hexes without showing them. The size is data, so other sizes remain possible.

## ADR-005: Runs with unlocks that never add power

**Status:** Replaced by ADR-058, after ADR-043. Was: accepted

**Context:** the choice was between long campaigns of 8+ hours and shorter, replayable sessions.

**Decision:** runs of seven battles in one to two hours, with a choice of route, veterans who can die, and rewards that shape a playstyle. Unlocks add options, never strength.

**Consequences:** less content is needed than for a long campaign, and a run is short enough to balance by playing. Winning reflects skill. The variety must come from combinations of units, doctrines and objectives.

## ADR-006: Partial information, the same for both sides

**Status:** Accepted for partial information, proposed for the details. Still applies: each side only gets what it knows. What it can know of an enemy is in ADR-060 now

**Decision:** enemy units are unknown, a contact, identified or read. Clues may be incomplete but are never false. The computer follows the same rules.

**Consequences:** the simulation keeps what each side knows separate from the truth. The AI, the forecast and the screen receive only one side's knowledge, and a test guards that nothing leaks.

## ADR-007: The AI searches with the real rules

**Status:** Replaced by ADR-060. Was: proposed

**Context:** scripted behaviour is quickly recognised and exploited. A trained neural network would be hard to explain, adjust and debug.

**Decision:** the AI generates plans from recognisable templates, plays each one against several plans the player might make, using the same simulation as the game, and picks one that holds up well. Its commander's character changes the weights. It fixes its plan before the player starts planning.

**Consequences:** new units and rules work for the AI without separate code. Its strength depends on how fast the simulation runs. Thinking happens in the background, with a target of 2 seconds on the tablet. That has not been measured yet, so phase 1 does. If GDScript is too slow, only the simulation moves to a faster language.

## ADR-008: A separate, deterministic simulation

**Status:** Proposed, continues what worked in project-zero. Still applies, without the shared orders, the forecast and the replays

**Decision:** all rules live in `game/sim/`, in classes without nodes or scenes. Player and AI submit the same order objects. The simulation returns a list of events, and the view plays them. It uses whole numbers only, processes things in a fixed order, and takes all chance from one saved seed.

**Consequences:** the same orders always give the same battle. That makes the forecast, the AI, replays, tests and thousands of automatic balance games possible with one set of rules.

## ADR-009: Godot 4, GDScript, 2D

**Status:** Proposed, carries over from project-zero. The choice for 2D is replaced by ADR-063

**Context:** Godot already runs on the tablet through the project-zero toolchain, with Android and web builds. The alternatives, Unity or a web app, would cost time without a clear benefit here.

**Decision:** Godot 4.8 with typed GDScript and the Compatibility renderer, in 2D. Relief and light come from shaders. The Docker toolchain and Makefile are the only things copied from project-zero.

**Consequences:** fast start, small app, modest load on the device. No real 3D camera, which the chosen look doesn't need. Target: 60 frames per second on the Pad 7.

## ADR-010: Living staff map

**Status:** Replaced by ADR-063. Was: accepted

**Context:** the look must be minimal with realistic elements, and not childish. In project-zero, bright flat colours were rejected in favour of an old paper map.

**Decision:** a muted relief map from above, ink arrows, clean unit counters and small realistic effects. Lars picks the exact style from mock-ups before any art is made.

**Consequences:** few animations are needed. Readability wins over atmosphere when they conflict.

## ADR-011: Content and numbers are data

**Status:** Proposed. Still applies. Levels are made whole, not from map pieces

**Decision:** units, terrain, abilities, doctrines, objectives and map pieces are data files, checked when the game is built. Maps are assembled from hand-made pieces and then checked for fairness, such as reachable objectives and more than one approach.

**Consequences:** tuning needs no code changes. Unusual abilities still need code, through a small set of hooks in the simulation.

## ADR-012: One automatic save per run

**Status:** Replaced by ADR-061. Was: proposed

**Decision:** the save is a versioned JSON file with the seed, the state and all orders so far. It is written after every order and every executed turn, first to a temporary file and then swapped in.

**Consequences:** you can stop at any moment, and decisions are final. The same file is a replay and a bug report. An update that changes the rules may end a run in progress; the game must say so clearly.

## ADR-013: Painted relief with 3D miniatures

**Status:** Replaced by ADR-063. Was: accepted

**Context:** Lars chose the painted relief from three mock-ups and asked for 3D units if they fit. The map is seen from straight above, and a unit is about 1 cm wide on the tablet.

**Decision:** units are real 3D models, rendered beforehand to images from six directions and a few animation frames. The game itself stays 2D (ADR-009). Each unit stands on a round base in its side's colour, with its strength below it. Infantry units show one or two large figures, not a whole platoon. Fields are calmer than in the first mock-up and arrows are light.

**Consequences:** the look of 3D without its load on the tablet, and no limit on model detail. The camera cannot rotate, which this map doesn't need. Every animation adds images to the app, so animations stay few and short. Three small figures were unreadable at full-map size, so readability at that size is the test for every new model. Flat symbols remain the fallback. Phase 1 still uses plain shapes (ADR-001).

## ADR-014: Our own small test runner

**Status:** Accepted. Still applies

**Context:** project-zero used the GUT add-on, which skips test files that don't parse and still reports success.

**Decision:** `game/tests/run.gd` runs every `test_*` method and fails on any mismatch. `make test` also fails on script errors. `make tour` plays the real screen with simulated touches, because rules tests don't see the interface.

**Consequences:** no add-on to maintain, and only the few checks we need. The tour checks that orders arrive; a person still has to look at the pictures.

## ADR-015: Show less, keep the rules

**Status:** Ended with the old game (ADR-058). Was: accepted, to be judged by Lars on the tablet

**Context:** after his first battles Lars liked the challenge, but found the game overwhelming: six order buttons at once, and no way to see which unit beats which.

**Decision:** no rule is removed. The screen shows only the two or three orders that fit the situation, and assault is a drag onto an enemy instead of a button. Match-ups and forecast reasons come from the simulation (`Battle.match_up`, `Forecast.reasons`), so the help can never disagree with the rules. A practice battle, planned for phase 5, comes early because the phase 1 gate can't be judged by someone who is still learning the buttons.

**Consequences:** every new unit or rule needs a line in the unit data and must fit these words. Hiding buttons means a player finds some orders later, so each order explains the next step in one line.

## ADR-016: Changes after the first playtest round

**Status:** Ended with the old game (ADR-058). Was: accepted by Lars, to be judged on the tablet

**Context:** 15 battles played through the rules, and several hundred automatic ones, showed that attacking was close to hopeless, that broken units protected the objective, and that only tanks could stop tanks. The details are in issues 1 to 12.

**Decision:** machine guns do less damage but pin as fast. Broken units lose their cover and are shot last. Players can choose a target, fall back facing the enemy and use smoke. The anti-tank gun and smoke move forward from phases 3 and 4. Signals is dropped, because scouts already read orders; a radio can still be equipment. Engineers wait for maps with a bridge or minefield that matters.

**Consequences:** this goes against the plan's rule to add nothing before the gate closes, so the gate has to be judged again with these rules. Smoke is no longer a reward in a run. The computer uses smoke, but doesn't choose targets or fall back facing the enemy yet. A battle saved by an earlier version can't be continued, and the start screen says so.

## ADR-017: Holding for two turns

**Status:** Ended with the old game (ADR-058). Was: accepted by Lars, to be judged on the tablet

**Context:** a second playtest showed that Halden was often won by turn 5 with nearly all defenders alive, because one unit in the village at the end of one turn was enough. The details are in issues 14 to 20.

**Decision:** in a Take battle you win by holding the location at the end of two turns in a row, also when time runs out. In a Hold battle, like Kestrel, only the last turn counts. The number of turns is map data (`hold_turns`), so the practice battle keeps one. Halden gets several setups for the player, one with an anti-tank gun. Tank armour stays at 2: at 1, the attacker lost far more tanks than the defender.

**Consequences:** the attacker must be in by the second to last turn and needs strength left to stay. The Halden start positions were tuned for this rule with automatic games, so they have to be checked again when it changes. A battle saved by an earlier version can't be continued.

## ADR-018: Weather, engineers and commanders

**Status:** Ended with the old game (ADR-058). Night came back with rules of its own, see the design, section 7. Was: proposed, to be judged by Lars on the tablet

**Context:** Lars liked v0.4 and asked for more mechanics. 60 automatic games showed that most enemies are in sight in most turns, the river hardly matters, units are stormed once in two battles, and every enemy plays the same. The details are in issues 22 to 28.

**Decision:** five conditions with fixed rules, known to both sides beforehand. Engineers build bridges, and a third map needs them. Three commanders weigh the same plans differently. The AI can storm in the turn it pins. Conditions, commanders and starting positions all follow from the seed. Mines and demolition stay out: a hidden mine feels like bad luck, and a blown bridge can make a battle impossible.

**Consequences:** the ground can now change during a battle, so a new bridge gives that battle its own copy of the map. Every rule about sight must work in all conditions, and balance has to be measured per condition (`make balance`). In automatic games night and fog are hardest for an attacker. A battle saved by an earlier version can't be continued.

## ADR-019: The ground is painted once and lit every frame

**Status:** Ended with the old game (ADR-058). Was: proposed, to be judged by Lars on the tablet

**Context:** Lars asked for ambient light, reflections, bloom and seasons. The renderer (ADR-009) has no built-in bloom in 2D, and the tablet has to reach 60 frames per second.

**Decision:** a shader paints the land once per battle into a picture, which also says where water is. A second shader lights that picture: clouds, waves, puddles and ice. Lamps, fire and shots go into a small light picture that it reads. A last shader adds bloom, rain and snow. Units and orders are drawn unlit on top. Colours and weather per condition are data.

**Consequences:** the detail of the land costs nothing while playing, but the screen is now drawn every frame. The speed on the tablet has not been measured: the battle menu shows the frames per second, and the setting *Effects: calm* turns off weather, bloom and movement. Traces of battle are for the eye only and never show what the player couldn't see. The 3D units of ADR-013 are still to come.

## ADR-020: The simulation stays in GDScript

**Status:** Proposed. Settles the speed question that ADR-007 left open. Still applies: one language. The thinking time it was about is gone (ADR-060)

**Context:** on Lars's tablet the enemy's longest thinking time was 54 ms in v0.5, against a target of 2 seconds. The screen ran at 90 frames per second. The AI now looks two turns ahead and tests each plan against at most three guesses.

**Decision:** no faster language. Phase 2 may let the enemy search about ten times as much and still leaves a margin.

**Consequences:** one language and one set of rules. More plans, more guesses and looking further ahead share that room. The battle menu keeps showing the thinking time, and we measure again after the plan search is extended. If it no longer fits, ADR-007's fallback still stands.

## ADR-021: 30 frames per second

**Status:** Accepted. Replaces the 60 frames per second of ADR-009. Still applies, and ADR-086 goes further: a still screen isn't drawn at all. The numbers are in the menu of a mission and in the speed test

**Context:** v0.5 ran at 90 frames per second on the tablet. Lars found that a waste of battery for a game that waits for you most of the time.

**Decision:** the game never draws more than 30 frames per second. The battle menu shows how steady the last turn played: the slowest frame, and how many frames took more than one and a half times their share.

**Consequences:** each frame has 33 ms, twice the old budget, but the tablet is meant to rest for most of it. A visual effect that causes late frames gets simpler. Movement on the screen must stay calm enough to look smooth at this speed.

## ADR-022: Materials and relief are calculated, not image files

**Status:** Ended with the old game (ADR-058). Was: proposed, to be judged by Lars on the tablet

**Context:** issues 40, 41 and 42: hills looked like stains, every field had the same material, and puddles looked like ponds. The proposal was a set of tiling textures.

**Decision:** the shader that paints the land once per battle (ADR-019) calculates grass, wheat, ploughed earth, mud, snow and rock itself, with a small relief that catches the light. Every hill hex also says how far inside a hill it is, so slopes, contour lines and shade follow the hexes of the rules. Mud and small puddles are part of that painting, and no longer mirror the sky every frame.

**Consequences:** no pattern repeats, the app doesn't grow, and the ground costs less per frame than before. Starting a battle takes a little longer, which has to be checked on the tablet. Another material is shader code instead of an image.

## ADR-024: The map shows what your side can see

**Status:** Ended with the old game (ADR-058). Was: proposed, to be judged by Lars on the tablet

**Context:** information is a weapon here, but the map didn't show which ground your units watch. In fog the mist was the same everywhere, even around your own units.

**Decision:** `Battle.in_sight` says per hex whether your side would see a quiet enemy there, with the same function that finds enemies. The view turns that into a small picture when it changes, and the ground shader greys the rest. In fog the mist itself lies only where you can't see. How strong it is, is data per condition (`veil`). While studying a battle and after its end, everything is lit.

**Consequences:** the picture can't disagree with the rules, and a test compares them in every condition. Enemies who fire can still show up on grey ground. Planning a hidden route is now a matter of looking, which changes how planning feels.

## ADR-025: The miniatures are built and photographed by Godot

**Status:** Replaced by ADR-063, as ADR-013 was. Was: proposed, to be judged by Lars on the tablet. Carries out ADR-013

**Context:** the units were still flat symbols. The mock-up built its 3D units with three.js in a browser, which would be a second set of tools to maintain.

**Decision:** `game/tools/sprites.gd` builds the seven units from simple 3D shapes and photographs them, and `make sprites` runs it in the same Docker image as everything else. There are six directions, four poses (standing, moving, firing, pinned) and two uniforms, together 336 pictures in one atlas, `game/view/miniatures.png`. The shadow is part of each picture. A unit stands on a sand-coloured base with a rim in the colour of its side; strength, front and suppression stay as they were. A contact keeps its flat symbol: a pose or direction would tell more than the player knows (ADR-006).

**Consequences:** the 3D models are not in the app, only their pictures. Changing a unit means changing code, not a drawing, and running `make sprites`. Light always falls from the north-west, also at night. A new unit type needs a function in that script, and a test fails while its pictures are missing. The atlas is almost full (4096 is the limit), so an eighth type means slightly smaller pictures.

## ADR-026: One mood of colour per condition

**Status:** Ended with the old game (ADR-058). Was: proposed, to be judged by Lars on the tablet

**Context:** issue 49: colours were set per part of the map, so they didn't always match. The proposal was a colour table (LUT) as the last step.

**Decision:** the shader that lights the ground ends with three numbers per condition: a tint for the shadows, a tint for the bright parts and how strong colours are. Light paper grain goes over it. Lamps and fire keep their own colour, and units, orders and labels are drawn later, so blue and red never change.

**Consequences:** a new mood is a line of data, with no image or extra pass. The tour checks in every condition that units stand out from the ground.

## ADR-027: Recorded sounds, and only what the player may hear

**Status:** Proposed, to be judged by Lars by ear on the tablet. Still applies: the recordings, their sources, and the script that cuts them. `Sound.heard` and the sounds that nothing plays are gone. Added for #229: a bolt, a thud, a ricochet and footsteps

**Context:** the game was silent. An enemy sound can give away what the map hides, and guns that sound all the time become annoying.

**Decision:** short recordings under CC0, with two or three variations of each, listed in `game/view/sounds/SOURCES.md` and cut by a script. One function, `Sound.heard`, decides what an event sounds like from what the player saw and the hearing rule for engines, and has tests. An unseen gun makes no sound, also when it hits you. Falling shells do, because the map shows them. Distant guns come at random moments and mean nothing. A deep drum marks a unit that breaks, is stormed or destroyed, and pushes the other sounds back.

**Consequences:** less than 1 MB in the app. Every new weapon or engine needs a sound, or a test fails. Loudness was measured, but nobody has listened yet. The web build may not push sounds back.

## ADR-028: Many small shapes are drawn as one

**Status:** Ended with the old game (ADR-058). The limit on draw calls is in ADR-064 now. Was: proposed. The crash has not been reproduced outside the tablet

**Context:** v0.6 crashed on the tablet while the start screen painted its four maps. Godot gives every polygon its own buffers on the graphics chip, and each map had about 18,000 draw calls, nearly all for trees. In v0.5 a battle painted one map with about 8,000.

**Decision:** `Triangles` collects the shapes of all trees of a map and draws them in one go.

**Consequences:** a map now takes 500 to 1,200 draw calls and looks the same. The tour fails when painting a map takes more than 3,000. New decoration in large numbers has to use `Triangles` too.

## ADR-029: One finger moves the map while zoomed in

**Status:** Replaced by ADR-063: one finger always moves the view. Was: proposed, to be judged by Lars on the tablet

**Context:** Lars found moving the map with two fingers awkward. One finger already draws orders from units, and an order given by accident replaces the old one.

**Decision:** while zoomed in, a one-finger drag moves the map, also during the playback. Only a drag from the selected unit gives an order. With the whole map in view there is nothing to move, so a drag from any unit still gives an order.

**Consequences:** giving a unit an order while zoomed in takes one extra tap. Larger maps, where you are nearly always zoomed in, will use the second rule most of the time.

## ADR-030: Pages in the menu, and map pictures made beforehand

**Status:** Ended with the old game (ADR-058). Was: proposed, to be judged by Lars on the tablet

**Context:** the start screen held four battles, their conditions, the help and Continue, and had no room for more. It painted every map live, so all but the first appeared late, and starting a battle silently replaced the saved one.

**Decision:** a first page, and a page with a list of battles and one chosen battle. The list is data (`data/battles.json`). `make maps` paints a picture per map and condition with the game's own code, and the menu only shows those. There is still one saved battle, and the game asks before giving it up. A choice of game mode comes above the list once there is a second mode.

**Consequences:** each battle adds about 0.5 MB for five conditions. After a change to a map a test fails until `make maps` has run. A change in how land is painted goes unnoticed by that test.

## ADR-031: A battle has a list of places

**Status:** Ended with the old game (ADR-058). Was: proposed, to be judged by Lars on the tablet

**Context:** the rules, the AI, the forecast and the screen knew one location, so every battle was the same village fight.

**Decision:** a map lists its `places`, each with a name, a landmark and hexes. `need` says how many the attacker needs, all by default. The battle keeps an owner per place, and works out from those who has the objective. The AI goes for the places it lacks, keeps a guard in each it holds, and expects an enemy at the nearest one. A trial with two villages close together suggested the AI could stay as it was. With villages nine hexes apart the attacker then won 0 of 36 games, and 11 of 36 with the guards and the aims, with the same forces.

**Consequences:** with one place everything goes exactly as before, so saved battles still work. In *The Ostrel road* the attacking AI wins about half of its games. When a village is contested for turns, an attacker that took it earlier may wait there too long, as it already did with one place. Places are only for holding: other marked ground, such as an exit, gets its own list in the map data.

## ADR-032: Maps larger than the screen

**Status:** Replaced by ADR-063. Was: proposed, to be judged by Lars on the tablet. Panning in large battles is accepted

**Context:** the whole of a 36 × 24 map fits on the screen with hexes of 6.4 mm, too small to give orders comfortably. A map counts as large when it doesn't fit above the bar with hexes of 9.5 mm, the size on a normal map.

**Decision:**
- `Lens` works out which zoom shows the whole map. A large battle opens at the normal size, at your troops.
- On a large map only the selected unit takes a drag, also with the whole map in view. This is the rule of ADR-029, and prevents orders given by accident on small hexes.
- An arrow within 12 mm of the edge pulls the map along, at six hexes per second at most. It has to come closer to the edge than where it started.
- During the playback the view moves once, to everything the player sees happen in that turn. Units all move at the same time and volleys follow each other quickly, so a camera that follows them would never be calm.
- The picture of the land is at most 4096 pixels wide, and the part in view is painted again at full sharpness once the map is still.

**Consequences:** normal maps behave as before. While a large map moves, the land is a little less sharp (1.7 instead of 2 pixels). With action on both sides of the map, the playback shows it small. That view follows only from what the player sees, so it doesn't point at a hidden enemy. The tour plays *The Veldon crossings*, the first large battle.

## ADR-033: Units that arrive during the battle

**Status:** Replaced by ADR-060: reinforcements come after an alarm. Was: proposed, to be judged by Lars on the tablet

**Context:** more turns alone made battles fade out: with 14 turns the firing dropped to a third of its peak. New units halfway keep it going. Both sides may know when and where help comes, but not what the enemy sends.

**Decision:** a map lists `reinforcements`: side, turn, entry area, and units per starting setup. The battle makes those units at the start and keeps them in `coming`. At the end of each turn one function, `Battle._arrive`, brings in whatever is due, wherever there is room. Anything put in `coming` arrives that way. `Battle.expected` is the only source for the AI, the forecast and the screen: all of a side's own units, and of the enemy's just the turn and the area until they are due. Whether enemy units have to wait stays unknown. The ids of new units start at 100 for you and 200 for the enemy, so your own don't depend on what the enemy has. The forecast used to give enemy units their number, such as "4th rifles", which told how many there are, and now names only the type.

**Consequences:** battles without reinforcements go exactly as before, so saved battles still work. The AI was not changed: in 90 automatic games of *The relief of Brannock* the attacker won 43, and the shots per turn in turns 9 to 13 stayed above 60% of the peak. It does not plan around the enemy's entry area, for example by waiting there. Units that are bought in secret can use `coming`, but `expected` then has to hide them completely.

## ADR-034: Units that leave over an exit

**Status:** Ended with the old game (ADR-058). Leaving over an edge has rules of its own, see the design, section 8. Was: proposed, to be judged by Lars on the tablet

**Context:** Break through and Delay are about units that get away, not about ground to hold. Until now a unit that was no longer on the map counted as lost everywhere: for the AI, in the reports and in the result.

**Decision:** a map can list `exits`, hexes at the far edge of the attacker, instead of `places`. `need` then says how many units must get out. `Battle._leave` takes them off the map at the end of a turn, before anyone checks whether a side has units left. Such a unit is no longer `alive` but is `out`, and the battle counts them in `Battle.out`. That number is in the view of both sides. Whoever sees the unit at that moment loses the contact, the others keep what they had. The event names the unit, so the screen has to check whether the player saw it: an unseen one gets no picture, no sound and no extra time, and the report only says that a unit got out unseen. For the AI a unit out is worth more than one on the map, and it expects an attacking enemy at the nearest exit.

**Consequences:** battles without exits go exactly as before, so saved battles still work. The AI has no plan of its own for these objectives: it advances to the exit or fights near it, and doesn't deliberately split up or fall back step by step. An attacker with too few units left to win has to play on until the last turn. A battle has places or exits, not both.

## ADR-035: The first large battle

**Status:** Ended with the old game (ADR-058). Was: proposed, to be judged by Lars on the tablet

**Context:** an attacking AI counted a place it had taken as its own while an enemy stood in it, and could keep waiting there (ADR-031).

**Decision:**
- For an attacker, a place it took doesn't count while it knows of an unbroken enemy in it.
- *The Veldon crossings* is 36 × 24, with 12 turns, ten units against eight, and three villages of which the attacker needs two. Roads along both sides of the river join them, so tanks and scouts can change sides of the battle in a turn or two.
- Roads are drawn with `Triangles` too (ADR-028). Painting this map took 3,700 draw calls, over the limit of 3,000, and now takes 1,500.

**Consequences:** a rule that never lets a far attacker wait was tried and left out. Units in *The Veldon crossings* start 8 to 10 hexes from a village, so it changed nothing there, while the careful enemy in *Hold Kestrel* became one that always rushes. A map with a longer march may need it. The AI doesn't feint on purpose: it goes for the places that score best.

## ADR-036: Supply battles

**Status:** Ended with the old game (ADR-058). Was: proposed, to be judged by Lars on the tablet. That both sides see the caches is accepted

**Context:** Lars wants a mode where both sides call in units from a limited pool, with caches for whoever comes first. In a rough trial, spending everything at once beat waiting in 55 of 75 games.

**Decision:**
- A map with `supplies` is a supply battle: the start amount, what a cache holds, where the caches are, and an entry area per side. Prices are `cost` in the unit data.
- Buying is an order like any other, under a key of its own (`Battle.buyer`). So it is in the save, the draft, the forecast and the study view without a new format.
- Bought units go into `coming` (ADR-033), marked secret. `expected` leaves them out for the enemy, also while they wait.
- A view has no supplies of the enemy (-1), and only the caches that side still believes in.
- In a supply battle the ids and numbers of all units are shuffled by the seed, so a "73rd Rifles" says nothing about how many there are.
- A cache goes to an unbroken unit on its hex at every step of a beat. Two enemies who enter at once both stop, so nobody gets it.
- Both sides start with eight units, so only two fit at first. Whoever spends everything on turn 1 has the rest waiting, and has chosen without knowing the enemy.
- Tanks cost 22 instead of 18, and mortars 22 instead of 12. ADR-037 has the numbers.

**Consequences:** battles without supplies go exactly as before, so saved battles still work. The screen can't buy yet (issue 77), and *The depots of Corvane* is not in the menu. Its three caches lie at about the same distance from both sides.

## ADR-037: An enemy that uses its supplies

**Status:** Ended with the old game (ADR-058). Was: proposed, to be judged by Lars on the tablet

**Context:** the AI looks two turns ahead, so it never went for a cache by itself, and it couldn't buy. Prices can only be judged against an AI that buys.

**Decision:**
- One rule decides what to buy, apart from the plan search: fill up to ten units, with tanks or else engineers while it has seen more enemy tanks than it has answers to, and otherwise what is short in a mix of four rifles, two machine guns, two tanks and a mortar. What doesn't fit on the map is saved.
- Fetching a cache is an errand that is part of every plan, like building a bridge: the quickest unit goes, if it can be there within two and a half turns and no enemy in sight is closer.
- One of its guesses about the opponent is that new tanks come in this turn. It always makes that guess, so it gives nothing away and needs no knowledge.
- `simulate.gd` can let a side buy in a fixed way (`--buy0`, `--buy1`), to test the AI against it.

**What was tried:** with six units each at the start, holding everything back until turn 5 won 7 of 60 games. With eight, tanks alone won 60 of 100 at a price of 20, and mortars alone 84 of 100 at 12. Hence both cost 22, and the AI keeps a mortar.

**Result:** each fixed way of buying played 100 games against the AI in summer, half of them on each side, with starting seeds that weren't used for tuning.

| Fixed way of buying | Won |
| --- | --- |
| Everything on turn 1: only tanks | 58 |
| Everything on turn 1: mortars and engineers, mortars and tanks, only mortars | 52, 50, 49 |
| Everything on turn 1: a mix, only rifles, tanks and engineers, only engineers | 42, 42, 40, 40 |
| Everything on turn 1: only machine guns, only scouts | 29, 28 |
| A mix: as many as fit, one each turn, only to replace losses | 55, 40, 27 |
| Save until turn 3 or 5 and then spend it all on a mix, or until turn 3 on mortars | 43, 20, 38 |
| Nothing | 9 |

AI against AI the attacker won 39 of 100 games, in 11.4 turns on average. Each side called in 3.7 units, two of them on turn 1, and fetched 1.5 of the 3 caches.

**Consequences:** nothing stays above 60%, but tanks alone come close, and 100 games leave about 10 either way. Waiting while there is room on the map still loses, and so does buying nothing. What pays is filling the map at once and choosing the rest later. In the other conditions only a mix and mortars alone were tried, with 30 games each per condition: mortars won 21 of 30 at night, and 67 of 120 in all. A person may find a better way than these. The AI fetches caches but doesn't guard them, and has no buying habits per commander.

## ADR-038: The screen of a supply battle

**Status:** Ended with the old game (ADR-058). Was: proposed, to be judged by Lars on the tablet

**Context:** the rules of supply battles hold what both sides do, also what the player may not know. A battle needed a way to call in units without a dashboard, and the menu a choice of mode (ADR-030).

**Decision:**
- One button shows what is left of your supplies and opens a panel. Each kind of unit has its price, its purpose, and a minus and a plus, so choosing and taking back are the same control. On the last turn the button is off, because the units would come too late.
- "Enemy reinforcements are possible" is in the panel at the top left until the last turn, also with the forecast off, and no longer among the forecast lines in the bar.
- The events of a turn are filtered once, before the board, the sounds, the traces and the report get them. An enemy that arrives or takes a cache stays in it only if the hex was in sight just before, and the unit is in sight after. Otherwise a cache just disappears once you see its hex.
- Studying a battle shows both sides' arrivals and caches.
- The enemy's entry area is not marked.
- A battle is a supply battle if its data has `supplies`. The mode row follows the chosen battle, so there is no mode to save.

**Consequences:** a new secret event only has to be added to that one filter. The tour plays the same turn twice, once with an enemy that calls in units, and fails if any text, unit, sound or length on the screen differs. It does so for one turn in fog. A third mode needs a name and a rule in `main.gd`.

**Measured** on a computer without a graphics card: painting Corvane takes 997 draw calls, planning 825 and playback 677 to 795. For *The Sorrel gap* painting takes 726 and planning 453, for *Delay at Tessel* 1,006 and 725. The slowest enemy plan in three automatic games in summer took 224 ms, against 145 in *Take Halden* and 347 in *The Veldon crossings*.

## ADR-039: Cut off

**Status:** Ended with the old game (ADR-058). Was: proposed, to be judged by Lars on the tablet

**Context:** a village that is attacked only from the front never broke, whatever happened behind it. Issue 90 gives every unit a way home that can be closed.

**Decision:**
- The check is in `Battle._finish`, after the recovery, so that what closes a way is what you see while planning. `WayHome` holds the search. How far a unit watches is `watch` in the unit data.
- The map keeps the next hex of the shortest way home for every hex. Most units only follow that, and only around a closed hex a search starts. A test compares the answers with a full search per unit.
- A unit counts its checks in a row in `cut`, and keeps in `shut` a hex in the middle of where its shortest way is closed. The screen draws two hexes around that as one area, and never says by whom.
- What a side sees of an enemy is worked out again from its own view and kept in the `Sighting`. So it can be wrong: an unseen enemy may keep the way open.
- The thin line of the way home goes around the enemies you know of, not around the unseen ones.
- Units may surrender, as the issue describes. A surrendered unit counts as lost.
- A unit that waits for a signal watches, one that is still rushing at the end of the turn doesn't.
- The AI has two more plans, only when they are possible: *Close the bag* and *Reopen the way*. Closing gets a small bonus, because it pays off later than the two turns it looks ahead.

**Measured:** 108 automatic games on Halden, Orrin and Ostrel in summer and rain, each with and without this. The player's side won 55 instead of 57. Units were cut off 3.7 times per battle, and **0.36 surrendered, against the one or two that the issue calls right**: 0.39 at Halden, 0.06 at Orrin and 0.64 at Ostrel. Planning the same 144 turns took 144 ms on average instead of 126, 14% more.

**What was tried:** the issue aims for one or two surrenders per battle, and automatic games stay well below that. Per battle, in 108 games each on Halden, Orrin and Ostrel in summer and rain, before the signal was added: 0.33 without a bonus for the plan, 0.37 with it, and 0.55 if units watch 3 hexes instead of 2. In 15 games, a broken unit that stays put while it is cut off gave 0.5 instead of 0.3. Neither reached the aim, so the numbers of the issue stayed.

**Consequences:** many units that are cut off are destroyed or pushed back before they can surrender, or fall back through a hex that is only watched. If you want more surrenders, let a broken unit that is cut off stay where it is.

## ADR-040: The blind side, and fear of what is out of sight

**Status:** Replaced by ADR-060. What a soldier sees is in the design, section 7. Was: proposed, to be judged by Lars on the tablet

**Context:** units saw as far behind them as in front, so walking around an enemy gave nothing but a better shot. And the enemy forgot a unit after three turns, so an opponent with a blind side would be easy to fool (issues 91 and 92).

**Decision:**
- How far a unit sees outside its front is `blind` and `blind_cover` in the unit data. One place decides whether a hex is on its blind side, for units, for contacts and for the grey ground on the map.
- A unit that arrives turns to an enemy that its side sees, not only to one that it sees itself. Otherwise it would end next to its target with its back to it.
- Who can be surprised follows from the contacts of the other side at the start of the turn. The battle looks them up only when a foot unit storms, and keeps them for that turn. A view knows only its own contacts, and of the other side what the enemies in it can see and hear now. So the forecast can promise a surprise that fails, and says so.
- A contact that disappears moves to `lost`, per side, and stays there until the unit is found again. A unit that falls, flees or surrenders is judged at that moment: if the other side sees it, its contact disappears and it is counted in `fallen`. If not, it stays an old contact like any other, and the playback says nothing about it. The event carries this as `seen`.
- `most_enemies` uses only the map's data, the turn, the number that got out, who got the prize of the telegram and `fallen`. In a supply battle it is always 10.
- The AI puts the most dangerous lost enemy where it would do most harm within its reach: at someone's back, or else close to the objective. Only the plans that can still win are tested against it, and it can only lower their score, so the others need no test. The best plan then also gets a version with a rear guard and one with a scout that looks. Those keep the name of the plan, so they have the same codeword.
- *Creep* is the best other plan, in which one foot unit goes its own way: a storm from behind within four turns, started so late that no known enemy sees the unit when the last turn begins.
- Mortars turn to what they shell from the start of the turn.

**Measured:** 360 automatic games on five maps, in summer and rain, with the same starts on main (with cut off) and with this change. The totals differ by less than chance does.

| Player's side won, of 72 | Main | With this |
| --- | --- | --- |
| Halden | 28 | 34 |
| Kestrel | 52 | 51 |
| Orrin | 38 | 33 |
| Ostrel | 41 | 42 |
| Sorrel | 32 | 40 |
| **All 360** | **191** | **200** |

A plan takes 17 to 20% longer: 133 ms against 111 on Halden, 149 against 128 on Kestrel and 176 against 151 on Orrin (4 games per run, two runs each, in turns). Per game, both sides together, the AI set 0.8 rear guards and sent a scout to look 0.6 times.

**What doesn't work yet:** the enemy hardly ever surprises anyone. In these 360 games the AI chose to creep up 285 times, and 3 storms were a surprise, all by the player's side. Before cut off it was 7 in 180, one of them by the enemy. The storm itself works, but a creep of more than one turn is mostly noticed on the way or dropped for a better plan. These didn't help enough, in 120 to 180 games each before cut off: a higher value for the plan (6 surprises against 8), a distance of 2 or 1 instead of 3 (13 and 9 games with a surprise against 7), and letting the unit carry on whatever the others do (9 against 7). So for now a surprise is mostly something for the player.

Once guns could be left behind, the same 360 games gave 200 wins with this and 202 on main, and 2 surprises, again none by the enemy.

**Left out:** an enemy that shows a unit on purpose, and a stain around contacts that already left the map.

## ADR-041: Fire lanes

**Status:** Ended with the old game (ADR-058). The machine gunner has a fire lane with other rules, see the design, section 6. Was: proposed, to be judged by Lars on the tablet

**Context:** a machine gun could only fire at an enemy that it sees, so in fog or at a road nobody has come down yet it did nothing. Issue #94 lets it fire at ground.

**Decision:**
- `Order.LANE` holds three connected hexes in `path` and the front in `facing`. The rules of where a lane can lie are in `fire_lane.gd`, the suppression per beat is `lane` in `units.json`.
- Your own men are hit too, as the issue suggests. A pinned gun keeps its lane at full strength, because the issue names no exception.
- A lane counts as fire from the front, so it can break a unit that is cut off (ADR-039).
- The gun turns to its lane by itself, so laying one is a single drag.
- A side knows an enemy lane from the moment it sees that gun fire along it. The lane is kept with the contact (`Sighting.lane`), so the forecast, the AI and the map use it. When the gun is out of sight, the player only sees dust where it hits their own units, and nothing is remembered.
- When the AI holds, a gun without a known enemy in range lays a lane where the enemies it knows of will probably walk. If there are none, it stays in ambush. Other guns get a lane in one extra draft of *Hold*. Lanes stay off hexes where its own soldiers and scouts are or will pass.
- For units without armour, a hex in a known enemy lane costs the AI 12 more movement points.

**Measured:** AI against AI, on the same fresh seeds with and without lanes, both with *Cut off* and before *Leave the gun* and the long fuse.

| Defender won | Without lanes | With lanes |
| --- | --- | --- |
| Hold Kestrel, summer | 67 of 100 | 67 of 100 |
| Hold Kestrel, fog | 56 of 100 | 60 of 100 |
| Take Halden, summer | 43 of 100 | 45 of 100 |
| Take Halden, fog | 123 of 300 | 123 of 300 |

The limit in the issue was 10 points more for the defender, so the lane stays three hexes long.

**Tried first:** the AI also laid lanes on the ways from your edge to each place, without knowing of anybody there. On Halden in fog the defender then won 176 of 300, against 133 without lanes. These did not solve it, or not fully:

| Halden in fog | Defender won |
| --- | --- |
| Lanes of two hexes | 175 of 300 |
| The attacker ignores the lanes it knows | 176 of 300 |
| No lanes on the first turn, or never instead of an ambush | 156 of 300, both |
| Only where a known enemy may come (chosen) | 133 of 300 |

So the attacker did not become timid. The enemy thinks 8% longer per turn on Halden and 1% shorter on Kestrel (80 games each). In the 200 games that were compared, all 28 that went from a win to a loss opened with *Hold*. In the seven looked at in detail, both guns laid a lane on the first turn instead of waiting in ambush. Why that helps the defender is not known. Those 200 games had only four pairs of opening plans, so one opening weighs heavily in the result.

**Consequences:** the enemy lays lanes in few battles: 25 of 324, over nine maps in summer and fog. More of them needs a better sense of where you may come, without giving up the ambush. The AI only uses lanes while holding, not to cover an attack. A person may place them better than the AI does.

## ADR-042: Codewords

**Status:** Ended with the old game (ADR-058). Was: proposed, to be judged by Lars on the tablet

**Context:** the enemy already makes a recognisable plan before you give orders, but you only learn its name when you study the battle. Its word for the plan, without the meaning, gives you something to work out over many battles (issue 97).

**Decision:**
- The words are data: each commander in `data/commanders.json` has one for every kind of plan. The kind is the start of the name that the AI gives its plan. A test looks for plan names in `ai.gd` and in real drafts, and fails when a commander has no word for one.
- `Codewords` works out from the battle and its seed who can listen, which word is said, and on which turn Capt. Threll lies. So nothing new is in the battle or its save, and a continued battle says the same. No rule, no AI and no forecast uses it.
- Standing still means that the unit neither moved, was pushed back nor came in during the last turn. A unit that is held up by a friend also stood still.
- The lie is the word for another kind of plan, on a turn that the seed picks from the second to the last. You may miss it.
- The codebook is a file of its own, `user://codebook.json`: per commander the words you heard and what you pencilled in. A file that can't be read completely is kept beside it under another name, and what can be read stays in use.
- You pencil in one of the kinds of plan, by tapping. The strip shows it with "perhaps". Only studying shows the truth, and only for the words that you heard.
- The radio crackles only when you hear a word, and no longer at every enemy plan.

**Measured:** 36 automatic games in summer on Halden, Kestrel and Orrin. The player's side, an AI that doesn't try to listen, could hear a word on 119 of 294 turns. It heard 1.8 kinds of plan per battle, and 55 of the 119 words were a repeat within that battle. In the nine battles against Capt. Threll the lie always came before the end, and was heard in four.

**Left out:** typing your own meaning, how often you heard a word, the codebooks of other commanders during a battle, and a codebook on the start screen.

**Consequences:** a new kind of plan needs a word per commander, or the test fails. A word must never change once it is released, or it breaks the codebooks of players. Whether this is fun or homework can't be measured: play three battles, and then say what each word meant.

## ADR-043: The long front replaces the run

**Status:** Replaced by ADR-058. Was: proposed

**Context:** issue 109 proposes a campaign of six regions and five weeks, and asks for 100 automatic campaigns before anything is drawn. It has to change if more than half of the battles are worse than 2 against 1, or if most campaigns are decided by week 3.

**Decision:**
- `Front` holds the campaign, without nodes and apart from `Battle`. `march` moves both sides at once and lists the battles in `fights`, `settle` takes the result of one, and after the last one the week ends by itself. It can be saved between two battles.
- `Front.view` gives a side its own columns, the enemy's in regions next to it, who holds each region, and how many units each side has. `FrontAI` only gets that view. Whoever holds the radio post plans last, because it hears where one enemy column goes.
- The map, armies and numbers are in `data/front.json`.
- In `Battle.create` a unit in a scenario can bring its own name and strength, and the scenario can name the commander. `Front.scenario` makes such a scenario from a region, so a battle can still be replayed from data, seed and orders.

**What the issue left open:**
- Columns that meet on a road fight in the region the smaller group was leaving. That group is stopped and defends. With equal numbers the seed decides.
- In a region that nobody holds, the larger side has to take it.
- "Far fewer" is less than half. A defender then delays, but one without a way back breaks out, and so does an attacker. Who breaks out saves itself and leaves the region.
- Units that left the map, or came too late for the battle, are not lost.
- The railway replaces losses: one unit a week at the railhead, never above ten, and only while it is linked to it.
- A side has also lost with less than a third of the units of the other, counting those on their way.
- With as many regions each, more units decide, then more strength, then the enemy wins.

**What was tried,** computer against computer, with real battles:

| Variant | Campaigns | Decided by week 3 | Battles worse than 2 to 1 | Won by side 0 |
| --- | --- | --- | --- | --- |
| As in the issue: ten units at once, taking the railhead wins | 40 | 32 | 10% | 21 |
| Railhead held for two weeks | 40 | 24 | 10% | 28 |
| Three units in reserve until week 3, and two weeks | 104 | 38 | 8% | 33 |
| The same, with equal ground at Ostrel | 100 | 40 | 13% | 50 |
| The same, but taking the railhead wins at once | 40 | 24 | 15% | 17 |

The fourth is what was kept, and its 100 campaigns are on seeds that weren't used for tuning. So the issue's own rules fail the trial, and these two changes pass it:
- **A side has to hold the enemy's railhead at the end of two weeks in a row,** as a place in a battle. In week 5 once is enough.
- **Three of the ten units come to the railhead in week 3.**

At Ostrel only one of the two villages counts, and both sides start at the same distance. Before that, attacking it from the west won 18% of the battles and from the east 46%.

**Consequences:** the trial passes, but not by much: 40 of 100 leaves about 10 either way. The side ahead after week 3 still won 90 of 100 campaigns, so a comeback is rare even when the campaign goes on. A campaign has 5.5 battles, and a battle costs the winner about 30% of its strength and the loser 60 to 90%, which is why a lead grows. 29 campaigns reached week 5, 53 ended at a railhead and 32 because one side had too few units left. Between equal sides an attack on Corvane by the enemy wins more often (45 of 58) than one by the player (35 of 76), which has not been looked into. All of this is computer against computer. The battle AI has no plan of its own for delaying or breaking out.

`FrontAI` estimates battles with the odds in `front.json`, taken from real battles of these trials. When the rules of a battle change, they need another look, with `make campaigns` and `REAL=1`.

**The playable part:**
- `Campaign` holds the front, your draft and the save. `FrontScreen` runs the week, and `FrontMap` draws it. The map only gets `Front.view(0)`, and the arrows of a march come from the view before and after it. The report uses `Front.news`, which leaves out what the enemy did out of sight.
- The land is painted by the same code as a battle, from `data/theatre.json`.
- Splitting and joining happen in a copy of the front. The enemy plans from the front as it was when the week began, also when it plans last.
- The task of each battle is fixed at the march. Before, the result of one battle could open a way back and change the task of another that had already begun.
- A battle gets its scenario and its own save file. The campaign takes the result as soon as the last turn is decided, before the battle save goes away. So leaving at any moment repeats a turn at most.
- `AutoBattle` fights the battles you don't lead on a worker thread, after yours. After leaving, it starts over with the same result.

**Measured:** the same 100 campaigns with real battles, on new seeds, before and after fixing the tasks: side 0 won 46 and 45, and 42 and 44 were decided by week 3. In both, 13% of the battles were worse than 2 to 1, and the side ahead after week 3 won 95. So the trial still passes. Of the 100, 34 ended at a railhead, 52 because one side had too few units and 14 by the count. This counts a railhead only when it was held long enough, which the numbers above don't. In four campaigns on a computer the slowest of 20 battles by the computer took 1.5 seconds, and a plan for a week 0.15. The tablet has not been measured. It made plans faster than that computer before (ADR-020).

**Left out:** the enemy doesn't split or join its columns, though the rules allow it. You can't watch the computer's battles.

## ADR-044: The signal

**Status:** Ended with the old game (ADR-058). Was: proposed, to be judged by Lars on the tablet

**Context:** a plan is a chain of beats, and one weak link breaks it: a storm on beat 6 costs 4 strength if the machine gun didn't pin the defenders by then. With a signal, an order waits for something to happen instead of a beat (issue 93). ADR-016 dropped another kind of signals, which read the enemy's orders. Scouts still do that.

**Decision:**
- An order that waits is an ordinary order with three more fields: who gives the signal, what for, and at which enemy or place. So the save, the draft, the forecast and studying a battle work as before. Its start is beat 7, which only a signal can move forward.
- Only orders with a start can wait: moves, storms, shells and smoke.
- The battle checks after beats 1 to 5 what the signaller itself sees at that moment, by the normal rules of sight. A friend who sees it doesn't count. An enemy must come into the area from outside during this turn.
- "At most two units wait" and "two signals per battle" count per side. One light can start both units, and costs one signal. Two different signals can't be planned with one left.
- When no signal comes, the unit stays, holds from then on, and gets no digging in for that turn.
- Whoever fires a signal is seen by the other side on that beat, also in cover or fog, and stays a contact after that. How many signals a side has left is no secret, because both see each one.
- Who waited, and who started, are events that the screen hides for the enemy's units.
- The enemy tries its storm a second time, waiting until the nearest friend that sees the target signals that it is pinned. It only uses this signal, and only when a storm plan exists.

**Measured:** 135 automatic games on Halden, Kestrel and Orrin in all conditions, against the same games before this change: the player's side won 20 of 45 on Halden (17 before), 24 on Kestrel (25) and 22 on Orrin (21). In 1,102 turns the two sides fired 25 signals. Of the 297 storm plans they chose, 68 waited for one. So for the AI it is no habit. Choosing a plan takes 6 to 7% more played turns.

**Left out:** two orders for one unit ("if he comes this way, go there, otherwise stay"), an ambush or a turn that waits for a signal, and an enemy that signals from the end of a path or an area.

**Consequences:** the check on the limit is in `Battle._signal_problem()` and the payment in `Battle._signal()`, one place each, which command points use (ADR-052). They replaced the two signals per battle, and what a side has left is now a secret. Automatic games can't say whether a person will use it every turn. That is what to look at in three battles: if you do, it is too cheap.

## ADR-045: Combined arms

**Status:** Ended with the old game (ADR-058). Was: proposed, to be judged by Lars on the tablet

**Context:** most ideas add an event or a secret, while rifles, tanks and scouts still only move, hold and storm. Riding on a tank, shells that scouts guide, and a tank that rolls on over broken soldiers give them things to do together (issue 96).

**Decision:**
- **Two units share a hex as long as one rides.** `Unit.on` is the tank, and the rider's hex is always that of its tank. A hex belongs to the tank: `Battle.unit_at()` and the collisions leave riders out, and `Battle.rider()` finds them. Whatever happens to the tank first happens to it alone, and `Battle._get_off()` then decides in one place who gets off and where.
- `RIDE` is an order of the rifles, not of the tank. Its beat is when they get off, and its hex is where they want to be. They choose the free hex closest to that, so no plan fails because one hex is taken.
- A hit gives riders 6 suppression, once for every hit, and never costs them strength. From the front it can only pin them, like all fire. So a loaded tank is worth firing at with anything, and an anti-tank gun on the road stops both units at once.
- Riders of a destroyed tank survive on its hex. The price of riding is time and suppression, not a second lost unit. Only a storm without a way back takes both, as it does for everyone.
- **Everyone fires at a tank with riders first,** not only the enemy. Riders are on their tank during the turn, and hardly ever while orders are given, so an order to aim at it would come too late. The same rule for both sides is also easier to understand.
- Riders do nothing else that turn, so they don't watch the way home of an enemy either.
- **Guided shells** are a barrage with one more field, the enemy. Any scouts that hold still will do, and nobody has to be chosen. A tap on an enemy that such scouts see is guided by itself. If it goes wrong, the shells land where that enemy was.
- **After a storm the attacker now always stops,** except in an overrun. Before, a path that went on behind the enemy was followed by anyone.
- The enemy tries its best plan a second time with riders, and takes that if its look ahead says it is clearly better. Riding whenever it is faster made it lose more.
- **The enemy rides only on a long approach:** riders get off at least 8 hexes from a place it is after (`AI.RIDE_SHORT`). Its look ahead counts every hex closer as a gain, but doesn't see the enemies that wait there unseen.

**Measured:** at first the AI rode right up to the places, and that cost battles. In 400 games on Halden the player's side won 167 instead of 196, mostly lost in fog and at night. Switching off one rule at a time in the same 160 games in fog and at night showed why:

| Halden, fog and night | The player's side won, of 160 |
|---|---|
| All rules | 48 |
| The AI doesn't ride | 69 |
| Loaded tanks are not fired at first | 48 |
| Attackers go on after a storm | 53 |
| No overrun | 48 |
| None of the four | 70 |

A limit of 5 hexes solved Halden, but on Orrin the side that rode still won 20 instead of 36 of 43 battles. With 8 hexes, against main on new starting positions, the player's side won 231 of 400 on Halden (main 230; fog 27 and 29, night 40 and 40), and 398 of 720 on the other eight maps (main 390).

The price is that the AI seldom rides: in 81 of those 1120 battles, nearly all on Tessel and The Sorrel gap. Even there it doesn't help. The side that rode won 9 battles fewer in those 81, which can be chance. Planning takes 4 to 10% longer. Guided shells and overruns are hardly in these numbers, because the AI doesn't plan them.

**Left out:** machine guns and guns on tanks, a tank that waits for riders to come to it, an enemy that guides its shells or plans an overrun, and a choice of which scouts guide.

**Consequences:** new code that looks for units on a hex must choose between `unit_at()` and every unit. An order that starts next to a tank now means riding: to follow a tank into its hex, draw one hex further or let the tank go first.

## ADR-046: Leave the gun

**Status:** Ended with the old game (ADR-058). Was: proposed, to be judged by Lars on the tablet

**Context:** storming a machine gun only took it away. With issue 95, machine guns, mortars and anti-tank guns are things on the map, which both sides can turn on each other.

**Decision:**
- A unit can change its type during a battle. It keeps its id, name and strength. After the battle its name counts, so in the long front rifles that manned a gun are rifles again, and a crew has its gun back.
- A crew survives without its gun, as a type of its own in `units.json`: no price, never in a starting force, and it can hold a place but not take one.
- An empty gun is no unit. `Battle.guns` holds what lies where, and `Battle.gun_seen` what each side saw last. The view gives a side only its own memory. `Battle._remember()` does the remembering, for anything that lies on a hex.
- Manning is an order of a full turn. Only a storm on a crew can end in manning during the same turn, chosen beforehand.
- A barrage destroys the empty guns on all seven hexes it hits.
- The enemy adds manning to whichever plan it plays, except for units that storm. So there is no new plan, and no new codeword.

**Measured:** the wish was about one gun changing hands per battle. **Automatic games don't reach it: 50 times in 189 games, about once in four.** Per game that is 0.18 on Halden, 0.07 on Kestrel, 0.31 on Orrin (45 games each, all conditions), 0.33 on Corvane and 0.59 on Ostrel (27 each, three conditions). Crews leave 1.4 to 4.6 guns per game, but a barrage often destroys them, units nearby are pinned or storming, or the battle ends first.

Other rules hardly help. On the first three maps it is 0.19. When the enemy prefers rifles over tanks for storming a gun it was 0.20, and 0.21 when a barrage also only destroys the gun on its middle hex. Letting a unit man any gun at the end of the turn in which it arrives gave 0.25, against 0.20 in the same 81 games. In an earlier version, a longer way to a gun and guns that last four turns made no clear difference either. So the rules of the issue stayed.

The balance stayed level: the player's side won 22 of 45 on Halden (24 before), 30 on Kestrel (29), 18 on Orrin (20), 12 of 27 on Corvane (11) and 17 on Ostrel (17). Thinking time on Halden and Orrin did not change (16 games each).

**Left out:** leaving a gun on purpose, and spiking it.

**Consequences:** code can't assume that a unit has the type it started with. Playback keeps the type per frame. Everything that lists unit types for sale has to skip those without a cost.

## ADR-047: Choose your force

**Status:** Replaced by ADR-058. Was: proposed

**Context:** issue 108 asks for a mode in which both sides choose their units after seeing the map, the weather and the enemy's commander. The enemy takes one of three lists. The player knows the three, not which one.

**Decision:**
- Free choice, not three ready-made forces. That would take away the bet on the ground and the man, which is what this mode is about. Favourites under a name save the work of choosing again.
- A map has this mode when its data has `force`: the player's starting area, and good places per type for both sides. So the same map can be in more than one mode, and the menu now remembers the chosen mode. Limits, the price of the anti-tank gun and the lists are in `data/forces.json`. The anti-tank gun has no `cost` in the unit data, because that would put it on sale in supply battles.
- `Force.battle` turns a chosen force and a seed into a battle. The save has the force beside the seed and the orders, so it stays version 6 and replays exactly.
- The battle's data, which every view shares, holds the three lists without places, and of the player only the most units there can be. Ids and numbers of units are shuffled, as in a supply battle. So neither a view nor "1st Tanks" tells which list it is.
- Plus puts a unit on a good place, and dragging moves it, so placing is a choice and not a chore.
- The lists belong to a commander who defends, because the enemy defends on both maps.
- The enemy marches up. With both sides at 100 supplies and the enemy dug in where it stands in the ordinary battle, the attacker won only 73 of 990 automatic games. Fewer supplies for the enemy would break the rule that both have the same. So most of its units start behind the villages.

**Measured:** 1,980 automatic games on both maps in all conditions, with every list on both sides. The player's side won 511 of 990 on Halden and 486 of 990 on Ostrel.

| List | Won, of all | As the player | As the enemy |
| --- | --- | --- | --- |
| Varrick 1: 3 tanks, scouts, 2 rifles | 56% of 404 | 49% | 65% |
| Varrick 2: 3 tanks, machine gun, 2 rifles | 53% of 464 | 60% | 47% |
| Varrick 3: tank, 2 machine guns, 5 rifles | 56% of 452 | 54% | 59% |
| Oslin 1: mortar, anti-tank gun, 2 machine guns, 4 rifles | 46% of 496 | 45% | 47% |
| Oslin 2: 2 anti-tank guns, 3 machine guns, 3 rifles | 45% of 420 | 38% | 52% |
| Oslin 3: tank, mortar, 2 machine guns, 3 rifles | 55% of 404 | 65% | 43% |
| Threll 1: 2 mortars, 2 machine guns, 3 rifles | 46% of 424 | 67% | 25% |
| Threll 2: tank, 2 anti-tank guns, machine gun, scouts, 3 rifles | 39% of 428 | 16% | 64% |
| Threll 3: 2 tanks, mortar, machine gun, 2 rifles | 52% of 468 | 58% | 47% |

So no list wins more than 60% over both sides. On one side alone some do: mortars are good for the attacker, and anti-tank guns are good for the defender and nearly useless for the attacker. On one map the difference is larger still: Varrick 1 won 76% as the enemy on Ostrel, and Threll 1 won 78% as the player on Halden. Reading that is the bet this mode is about, so the prices stay as they are. Varrick 1 had three rifles and no scouts at first, and won 59.9% of 404 games before the telegram came to these maps.

**Left out:** other maps, lists for an enemy that attacks, keeping where units stand in a favourite, and an enemy that chooses its list by the weather.

**Consequences:** a map gets this mode by adding `force` to its data, and lists have to be balanced again when a price or a unit changes: `ARGS="--force=0" make balance` sums up per list. A list for an attacker needs places of its own.

## ADR-048: Flight lines

**Status:** Ended with the old game (ADR-058). Was: proposed, to be judged by Lars on the tablet

**Context:** with issue 100 a side can bet on where the other will be in a turn. The issue asks whether planes fit this war. This builds them, so that you can judge that.

**Decision:**
- A line follows one of the six hex directions. The marked hex and the direction are then the whole order, and the edge, the line and the beat follow from them. Lines at a free angle would need rounding, and would strike hexes that the drawn line doesn't clearly cover. So no line runs straight from north to south.
- All three hexes are hit on the beat on which the plane reaches the marked one.
- The order goes under `Battle.flyer(side)`, like buying. `Battle.booked` holds it until the end of the turn, and only then it is paid for, so a stopped turn (ADR-049) tells the other side nothing. The warning of engines ends when a side has seen the strike: `Battle.engines()`. `Battle.flights` holds the planes of this turn. A view gives the other side only the edge (ADR-006). Command points (ADR-052) replaced the two flights per battle that all of this was measured with.
- A plane sees nothing for its side. An enemy strike out of your sight isn't shown at all, unlike shells.
- In fog, planes can fly from turn 4, when it has lifted.
- The enemy asks for a plane after it chose its plan. It plays that plan once more against each guess, takes at most three lines that hit most, and keeps the best if it is worth enough. When it hears a plane, it puts the worst line from that edge into one of its three guesses, or two for a careful commander, and that one likes the new plan "Scatter": the best plan, but whoever stands in the open on the feared line goes into cover. So there is one extra draft plan, only on those turns.

**Measured:** 720 automatic games on all nine maps, half in summer and half in winter, against the same games without planes. The player's side won 415 of them, and 415 without.

| Map | With planes, of 80 | Without |
| --- | --- | --- |
| Halden | 57 | 53 |
| Brannock | 34 | 29 |
| Veldon | 55 | 53 |
| Kestrel | 50 | 53 |
| Orrin | 50 | 48 |
| Corvane | 37 | 46 |
| Ostrel | 46 | 44 |
| Sorrel | 48 | 43 |
| Tessel | 38 | 46 |

Chance can explain each of these differences; Corvane's is the largest. In fog, where planes come from turn 4, it was 175 of 360 against 170, and with chosen forces (ADR-047) 87 of 160 against 83 in summer and winter. In rain nothing changes. The two sides together flew 3.9 of their 4 flights per battle. A plane hit 0.87 enemies on average, and a friend once in 51 flights. Survivors (ADR-055) came in after these games.

**Who scatters:** Maj. Oslin after 13% of the planes he heard (56 of 442), Capt. Threll after 3% (15 of 459) and Col. Varrick never. That doesn't cost Oslin games: the player beat him 132 times in 234 with planes and 136 times without. At first everyone in the open ran for cover and the rest of the plan was dropped, which lost to every other plan and happened after 1% of the planes. Now only who would be caught does.

Choosing a plan takes 3 to 5% more played turns (3 battles on each map). The faster of two runs took 129 ms per plan against 123 on Halden, 146 against 143 on Brannock and 272 against 257 on Veldon.

**Left out:** planes that scout or shoot at each other, guns against planes, a sound of their own (it is the engine of the scouts, played deeper), and a place in How to play, because the bar explains it when you draw a line.

**Consequences:** `Battle.grounded()` is the one check and `Battle._pay_planes()` the one payment, of command points (ADR-052). Damage without a unit at risk bends the idea of the game: what to look at is whether you still need your units to make a strike count.

## ADR-049: The stopwatch

**Status:** Ended with the old game (ADR-058). Was: proposed, to be judged by Lars on the tablet. It bends the rule that a turn is final

**Context:** once per battle, a side can stop a turn after beat 3 when something unexpected happens, and give two units new orders (issue 99).

**Decision:**
- `Battle.resolve` is now `begin`, `play` up to beat 3, `redirect` with the new orders, and `play` to the end. Without new orders it is the same turn as before.
- `Stopwatch` decides what is unexpected, from what that side knew at the start of the turn and its own forecast. Trouble that the forecast tells of for any beat of the turn is not unexpected, also when it comes sooner. A unit that is lost counts too. An enemy whose engine you heard before the turn is not new.
- An order has one start: a beat or a signal (ADR-044). New orders go through the same `give`, so they replace the waiting as a whole. An order that starts on a beat that has passed starts on beat 4.
- Mortars that have fired can't fire again that turn, or the stopwatch would be a second barrage. A bridge and manning a gun can't start halfway, and neither can calling in units, setting the charge or breaking off.
- How many stopwatches a side has left is no secret, because its first unit is heard on the radio. That uses the same light as a signal, so it is seen for one beat and then stays a contact.
- The stopwatch stays on until you use it or turn it off. It is a button with a watch at the top, because the bar has no room. The practice battle has none.
- A stopped turn is in the save under `half`, with the enemy's decision already in it. So leaving the game never gives a second look at a turn. A finished turn keeps its new orders in a list under `stop`, because the first one matters.
- The enemy decides when you press Execute, right after its first three beats, from its own view. It tries turning, falling back and attacking for the three units nearest to what happened, and shells for its mortars, against two guesses. New orders must gain 20 points, about one tank.

**Measured:** 1,485 automatic games on seven maps in all conditions, each with and without stopwatches for both sides, on the same seeds. The player's side won 815 with them (55%) and 783 without (53%). The chance error of that difference is about 27 games, so it is about level. The rules of main changed along the way: the last 720 have *Fire lanes*, and the last 360 also the blind side (ADR-040). Each side used it about 0.7 times per battle, after two to three turns that could have been stopped. With a stopwatch for one side only, 135 games each, the player won 76 with it, 62 when only the enemy had it, and 70 without.

Thinking time, before the blind side came in, 16 games each on Halden and Orrin, on one machine and alone: planning took 378 ms per turn for both sides together, against 365 without the stopwatch. The stopwatch itself added 44 ms per turn, about 12%. The enemy's part of that falls when you press Execute, not while it plans. The slowest stop was 280 ms here, and 600 ms on the machines of GitHub. It is not measured on the tablet.

**Not measured:** the issue says to drop it if it makes your planning careless. Automatic games can't tell. Play three battles with it on one map, and three without.

**Left out:** earning a second one, choosing another beat than the third, and stopping for a friend that blocks the way or a signal that doesn't come.

**Consequences:** the example of the issue doesn't come out as written: an anti-tank gun that has hit the tanks once pins them on beat 4, before they have moved back a hex. The payment is in one place, `Battle.redirect()`. Command points (ADR-052) replaced the one stopwatch per battle, and what a side has left is now a secret. Code that looks at a battle halfway has to ask `Battle.stopped()`.

## ADR-050: The long fuse

**Status:** Ended with the old game (ADR-058). Charges have other rules, see the design, section 6. Was: proposed, to be judged by Lars on the tablet

**Context:** one charge under a bridge, and a clock that can't be stopped once it runs (issue 101). It is tried on *Delay at Tessel* only.

**Decision:**
- A map with `charge` in its data has one, and lists the bridges it can be under. `Charge` holds where it is, its clock and what the attacker has looked at.
- Choosing the bridge and setting the clock are one order of a side, under a key of its own (`Battle.fuser`), as with buying (ADR-036). So the save, the draft, the forecast and the study view need no new format. Its start is the beat, 1 to 12, or 0 for not yet. Until the defender chooses, the charge is under the first bridge.
- The attacker's view says that there is a charge, and where only after one of its units on foot stood next to it. It never says that a clock runs. The defender's view doesn't say that it was found.
- The blast counts at the same moment as the fire of its beat, so before anyone can pull the charge out on that beat.
- The wreck makes a new map, as a new bridge does. Vehicles and soldiers no longer reach the same places then, so a tank behind a wreck can be cut off while soldiers beside it aren't.
- As a defender the AI plays its plan against its guesses and counts who stands on and around the bridge on each of twelve beats. It sets the clock for the best beat of this turn, if that is good enough and next turn isn't better. It takes what it can get when the charge would be pulled out this turn.
- `careful` in `data/commanders.json` makes the vehicles of Maj. Oslin wait for his soldiers at a bridge that can have the charge.
- While you set the clock, the map shows where everyone would be on that beat. The bar has twelve beats, and you slide along them.

**Measured:** 495 automatic games on *Delay at Tessel* in all conditions, per way to use the charge. The defender won 219 (44%) when it never went off, 250 (51%) always early, on turn 1, beat 6, 250 (51%) always late, on turn 4, beat 4, and 242 (49%) when the AI chose. Without this change it won 206 (42%). The chance error of a difference is about 3 points. So early and late are worth the same, and neither always wins. The choice of the AI is no better than a fixed moment. An earlier run of 90 games seemed to say that it was, but more games didn't confirm it. With the caution of Maj. Oslin the defender won 91 of 165 against him, without it 100, which is within the chance error too. When the AI chose, the charge went off in 289 games and was pulled out in 117. Thinking takes the same time as before (9 games each on one machine). All games were played before *Leave the gun* (ADR-046) came in.

**Left out:** engineers who place charges, and engineers of the AI who repair the bridge: no map with a charge has engineers. The screen for a player who attacks a bridge with a charge, because no map has that.

**Consequences:** setting the clock for next turn is never better than waiting a turn and setting it then, with more knowledge. The rule allows both, as the issue asks. If you never use the second half of the bar, the clock should need at least six beats. On *Delay at Tessel* the exit is on the far side of the river, so a blast behind tanks doesn't cut them off there. That needs a map where the enemy has to stay.

## ADR-051: A battle that turns

**Status:** Ended with the old game (ADR-058). Was: proposed, to be judged by Lars on the tablet

**Context:** you know the objective from turn 1 and it never changes, so the last turns are often a formality. A telegram gives a battle a second act, and breaking off gives a battle you are losing an end that is worth playing (issue 106).

**Decision, the telegram:**
- It is data: a battle has `telegram` with the turn, three prizes with their hex, and an entry area per side. Only *Take Halden* and *The Ostrel road* have one.
- The seed picks the real one, with dice of its own. The battle keeps it sealed in `_sealed`, and `Battle.view()` leaves that out. At the start of turn 4 it becomes `prize`, which both sides know. A test plays three turns with each of the three as the real one, and fails when any plan, forecast, event or mark on the map differs.
- One hex, and the first unbroken unit on it at the end of a turn. Who got it is public, like who holds a place.
- New units come through `coming`, so they are there at the end of the same turn, and wait for room beyond ten.
- The radio post makes a contact of every enemy that moves, without its kind. The AI and the forecast take such a contact for rifles, and engine noise for tanks as before.
- The enemy sends the unit that can be there first, by the rule for caches. "Prize" in `commanders.json` changes that: Varrick always goes, Oslin only when no enemy in sight has the hex under fire. Nobody gambles on it before turn 4.

**Decision, breaking off:**
- It is an order of a side, under `Battle.quitter(side)` in the orders of a turn, from the first turn after half of them. So the save and studying work as before.
- Half of the units at that moment, rounded up, have to get out over their own edge. The battle ends once they are out, or can't be any more. The last turn stays the last turn, so waiting too long costs you the way out.
- `winner` stays the other side. `withdrawn` says next to it that the loser got out in good order. `Front.survivors()` already counts who left the map.
- Only a person does this. The enemy never breaks off, but it no longer waits when you do.
- The button is in the menu of the battle, with a question before it, because it can't be undone after Execute.

**Measured** in automatic games, in all conditions:
- **With the first prizes, going was never worth it on Halden:** a player that always went won 188 of 390, one that never went 228. New rifles with strength 5 were the worst prize (43 against 76 of 125). So that prize became a stranded tank, and the spots moved closer.
- **With the prizes as they are now, neither always nor never is clearly right.** Halden: always 202 of 390, never 217. Ostrel: always 113 of 195, never 102. Both differences are about as large as chance. The tank on Halden is still the weakest prize (always 53 of 125, never 65).
- The balance stayed level. The player's side won 92 of 195 on Halden (93 without this change) and 110 of 195 on Ostrel (115).
- Breaking off, 45 games each, with a player that hurries home at once: on Halden 22 withdrew in good order from turn 5, 7 from turn 6 and 2 from turn 7. On Ostrel 39 from turn 7 and 34 from turn 9. On *Delay at Tessel* none did from turn 6, because the attackers come through that same edge.
- Thinking takes no longer than before (4 games on each map, on one machine).

**Left out:** an enemy that breaks off, a page in How to play, question marks on the map pictures of the menu, and the telegram in battles of the campaign.

**Consequences:** the campaign treats a withdrawal as a lost battle whose survivors live. If it should cost less than that, it has to read `withdrawn`. A new prize needs a kind that `_claim()` knows. Lars has to judge whether a turn 4 that depends on the seed feels open or like a dice roll.

## ADR-052: Command points

**Status:** Ended with the old game (ADR-058). Was: proposed, to be judged by Lars on the tablet

**Context:** every special thing had a limit per battle of its own: two signals, one stopwatch, one satchel, two flights. Issue 98 replaces them with one budget, so there is one question: which plan do you pay for?

**Decision:**
- The points and the prices are data, in `data/command.json`: 3 points, or 4 in a battle of 12 turns or more. `Battle.command` has what each side has left. The limits per battle are gone. Those within a turn stay.
- **New orders halfway a turn cost 2, not 1 as issue 98 says.** That is the choice of the coordinator, for Lars to judge. At a price of 1 the player's side won 396 of 600 games on Halden, against 335 on main, and in fog and rain 169 of 240 against 96. The automatic player then stopped 1.9 turns per battle there instead of one. That breaks the rule that no map may move more than chance. At 2, Halden is level with main. It is one number, `stopwatch` in `data/command.json`.
- A side pays at the moment something happens. That gives a fixed order: papers when the turn starts, signals by beat, new orders after beat 3, and a plane at the end of the turn, when it comes. On the same beat the first unit in `Battle.units` goes first.
- A plan may cost more than there is. Refusing that would depend on the order in which you give your orders, and "whichever signal comes first" is a plan of its own. `Command.cost` says the most a plan can cost, and the screen warns. A unit whose signal can't be paid waits in vain, and the forecast says why. A plane that can't be paid stays away (event `no_plane`, hidden for the enemy's). Only new orders in a stopped turn that wait for a signal are refused with less than three points, because the stop itself takes two.
- **What the enemy has left is a secret.** Signals, stopwatches and flights were public counts, but papers are not. A view has -1 for the other side, so the AI, the forecast and the screen can't tell more than what they saw happen.
- **A second satchel is always allowed.** Refusing one while the old papers count would tell the writer that they were found. So what a side wrote (`satchels`) and what a side found (`finds`) are apart. New papers replace the ones that were carried, and whoever found the old ones keeps them until they run out or he finds the new ones.
- **The AI** gives a point a value, `point` in `commanders.json`, that falls to nothing at the last turn. What a plan spends in the turns it plays ahead is taken off its score, so a signal that doesn't go up is free there too. A plane has to gain its two points plus 4. Varrick has 2, Threll 4, Oslin 8, and the automatic player 4. Threll pays for papers before a plane, and writes new papers once his last ones are more than 3 turns old.
- **What a specialist does costs nothing** (ADR-054). It already happens at most once per battle, and only on maps that have one, so a price would limit it twice. It would also take points from the choice that this budget is about. Skills of veterans (ADR-056) are free too, except where they use something that has a price, such as a signal.
- The pins stand beside *Execute*. The order buttons are 10 pixels narrower for that. The practice battle has no pins, but a signal costs a point there too.
- The save has version 7. An older battle can have spent more than there is now, so it can't go on.

**Measured:** 1710 automatic games against main on the same seeds, most of them from new starting positions. The player's side won 960 of them, and 958 on main; 201 games flipped its way and 199 the other. Chance can explain the difference on every map and in every condition. Brannock, Corvane, Kestrel and Veldon were played before veterans came in.

| Map | Games | Main | Points | Condition | Games | Main | Points |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Halden | 210 | 116 | 113 | Summer | 342 | 206 | 194 |
| Kestrel | 105 | 65 | 66 | Rain | 342 | 197 | 185 |
| Orrin | 270 | 171 | 173 | Fog | 342 | 174 | 181 |
| Ostrel | 270 | 161 | 162 | Night | 342 | 153 | 163 |
| Brannock | 105 | 52 | 51 | Winter | 342 | 228 | 237 |
| Sorrel | 270 | 150 | 138 | | | | |
| Tessel | 270 | 146 | 156 | | | | |
| Veldon | 105 | 48 | 53 | | | | |
| Corvane | 105 | 49 | 48 | | | | |

Kestrel, Orrin and Ostrel, which had become too easy, stay as easy: 401 of 645 won, against 397 on main. The budget doesn't solve that, so those maps still need their own tuning.

What each commander used per battle, on main and then with points (about 570 games each):

| | Signals | New orders halfway | Papers | Planes that struck | First point paid |
| --- | --- | --- | --- | --- | --- |
| Varrick | 0.06, 0.03 | 0.70, 0.52 | none | 1.15, 0.64 | turn 2.7 |
| Oslin | 0.03, 0.01 | 0.66, 0.51 | none | 1.18, 0.56 | turn 4.3 |
| Threll | 0.03, 0.02 | 0.62, 0.42 | 0.22, 0.46 | 1.16, 0.52 | turn 3.0 |

Papers exist on two of the nine maps, where Threll now writes 2.1 instead of 1 per battle. About one point per side is left at the end. The enemy seldom fires signals, as before. Thinking took as long as on main, between 4% less and 4% more per turn, in two rounds of 6 battles each on Halden, Orrin and Veldon. That was with a stopwatch for 1 point, and before veterans.

**Left out:** points that come back, a price for ordinary orders, and a count on the screen of what you saw the enemy use.

**Consequences:** a new special thing needs a price in `data/command.json`, a check before it is planned, a payment when it happens, and a line in `Command.cost`. Automatic games can't tell whether you feel the choice. What to look at on the tablet is whether you ever regret a point.

## ADR-053: The lost satchel

**Status:** Ended with the old game (ADR-058). Was: proposed, to be judged by Lars on the tablet

**Context:** nothing let you mislead the enemy on purpose, except by moving troops. Issue 102 lets one of your units carry papers about one place, for the enemy to find.

**Decision:**
- `Satchel` holds the place, the carrier, the turn it was found and whether the lie was caught. Writing one is an order of a side under a key of its own (`Battle.satcheler`), as with buying (ADR-036). So the save, the draft and the study view need no new format.
- Trust is data: `trust` in `data/commanders.json`, and `writes` for who writes papers. During a battle it is in `Battle.trust`. The screen where you write shows the trust he starts with, because it is part of his known character.
- A view holds your own papers without whether they were found, and the enemy's only once your side found them, without who carried them. So the forecast, the radio and the playback can't tell more. The forecast only warns when an enemy you know of will come next to the carrier.
- Acting on papers is not a plan of its own: the same reserve order goes into every draft. So it needs no codeword, the radio says nothing new, and no extra draft has to be played out. The best plan is chosen with the reserve on its way.
- A reserve is any unit but scouts and mortars that isn't broken or pinned, has no known enemy within 2 hexes, doesn't guard a place alone, and can be there in time. The one that is there first goes. Units that were already near that place when the papers were found don't count.
- The papers fit the side: an attacker names where it comes, a defender what it holds.
- May the enemy lie to you as well: yes, as the issue proposes. Capt. Threll writes once per battle, as soon as an enemy he knows of is within 6 hexes. The seed decides whether he names the place with the most of his units nearby (one in three) or the fewest.
- You judge papers yourself, so his are shown for 3 turns whatever you see.

**Tried first,** as the issue asks: papers put in the enemy's hands on turn 1 or 3, about each place in turn, with a trust of 3. Each battle was also played without them, in summer, rain, fog and night. A move counts as noticed when the player's side sees the unit at least three hexes from where it is on that beat without the papers.

| Papers | Reserve went | Noticed | Noticed, if he didn't catch the lie |
| --- | --- | --- | --- |
| The Ostrel road | 84 of 160 | 67 of 160 (42%) | 51 of 96 |
| The Veldon crossings | 215 of 240 | 172 of 240 (72%) | 134 of 188 |

At first a reserve had to be more than 4 hexes from every known enemy. On the Ostrel road that failed: 13 of 80 were noticed, and only 1 of 40 about the village of Ostrel. With 2 hexes that became 32 of 80, and 11 of 40. On that road half of the papers still show nothing, mostly because he sees your main force elsewhere, or has no unit to spare. Papers about Ostrel are noticed least, in 27 of 80.

**Balance:** 320 automatic games over all maps but the practice battle, the same seeds as on main, were the same game for game, because the automatic player writes no papers. In 90 games per map it did, by the rule of Capt. Threll: it won 47 instead of 49 on the Ostrel road, and 41 instead of 44 on the Veldon crossings. That is within the chance error. So papers written without a plan behind them bring nothing. Whether a player gains by them isn't measured. Thinking takes as long as on main, with and without papers (12 games each, one machine). All of this was played before the stopwatch and choosing your force came in.

**Left out:** trust that carries over to the next battle. The issue says that a liar who is caught isn't believed next time, but with one satchel per battle that needs a memory between battles, which free battles don't have. The campaign could keep it.

**Consequences:** with command points (ADR-052) the limit of one per battle became a price of 1. A second satchel in a battle also makes the lost trust count within the battle.

## ADR-054: Specialists

**Status:** Ended with the old game (ADR-058). Was: proposed, to be judged by Lars on the tablet

**Context:** a named person with one trick should open a plan that wasn't there, not finish one that already was (issue 103).

**Decision:**
- Who they are is data, in `specialists.json`. Which of them can come along on which side is `specialists` in the data of a battle. Only *Cross the Orrin* has it.
- Choice and act are one order of a side, `Order.SPECIALIST`, under `Battle.helper(side)`. So the save, a continued battle and studying work as before.
- A ford lasts one turn. `Battle.fords` holds it and `_cost()` reads it, so the map itself doesn't change and the enemy can't use it.
- `Specialist.from_outside()` is what the other side knows: who it is, and the unit and the act only once it saw them. The ford itself is never in the enemy's view. A crossing that nobody saw isn't in the playback either.
- "Unseen" for Ines Tarn means unseen by any other enemy. The unit itself sees two hexes behind it, so otherwise she could never succeed.
- Nobody does it from a tank. Neither act can start in a stopped turn, but new orders halfway can still use the ford. A unit without its officer gets no new order then either.
- The enemy uses them with the plans it already makes: an advance over the ford, and a way to someone's back when that costs its plan little.

**Measured** in automatic games on Orrin:
- **Old Pell opens a plan.** The player's side won 245 of 396 with him, and 232 without anyone on the same seeds, 99 in each of four conditions: summer 45 and 45, rain 73 and 73, fog 67 and 64, night 60 and 50. The ford was used in 320, and in 37 of those nobody saw it. Before the flight lines it was 238 and 213, with 67 and 49 in fog. In a script two rifles units waded far in the south: 55 of 96, against 45 without a ford, and unseen in 38 (measured before the blind side).
- **Ines Tarn gives openings that a player can take.** From 96 games of the AI we tried 517 turns twice: her unit goes to the back of an enemy, with and without taking the officer. In 26 of the 96 battles she led to an enemy broken or destroyed that would have got away.
- With her on both sides the player won 92 of 240, against 98 without anyone (before the stopwatch). The AI itself rarely finds the moment: 4 times for the player and 7 for the enemy.
- Thinking takes 8 to 12% longer on Orrin (three runs of 12 to 24 games, on one machine, before the flight lines), and nothing on other maps.

**Left out:** Corporal Roke, whose noise turns an enemy one hex side. In 96 battles we tried 427 noises, each with the same turn played without it. None of them led to an enemy pinned, broken or stormed that wasn't otherwise. Nine in ten weren't even heard in a sample of 43, because the enemy moved or had a target. Turning all the way towards him, and also with a target, gave nothing either (740 more tries, in 48 battles). Also left out: specialists on other maps and in the campaign.

**Consequences:** the enemy on Orrin defends and hardly ever finds a use for Ines Tarn, so she is mostly a threat. In the campaign, `Front.scenario` would have to pass them on, the campaign's save would have to keep who is still alive, and the player would need a place to choose.

## ADR-055: Survivors

**Status:** Ended with the old game (ADR-058). A lost soldier can still join on the way, see the design, section 8. Was: proposed, to be judged by Lars on the tablet

**Context:** a unit at strength zero was simply gone. With issue 111 its survivors lie on that hex for two turns, for whoever ends a turn there. In the long front the lost unit can live on.

**Decision:**
- `Battle.wounded` holds what lies where, by the id of the lost unit, so several can lie on one hex. `Battle.wounded_seen` is what each side knows. `Battle._remember()` keeps it, as with empty guns, and the enemy's are dropped as soon as their hex is out of sight. In the code *survivors* already meant the units that are left after a battle, hence the other word.
- Picking up is no order. It happens at the end of the turn, before the recovery, so a unit pinned at that moment has to wait a turn. Whoever mans a gun on the same hex does both.
- *Surrounded* in the issue is *cut off* of ADR-039. Who is destroyed while cut off, or surrenders, falls into enemy hands at once. If the enemy didn't see that loss, it gets no prisoners either: they would give away a loss that ADR-040 keeps secret.
- You always know where your own were left. But if the enemy takes them out of your sight, you aren't told, because that would give away an enemy (ADR-006).
- Prisoners tell where the two nearest enemies are that you have no trace of. That is a contact without a type (`Sighting.told`). The view takes it for rifles, whatever it is, and the forecast says that unclear contacts could change the result.
- A unit that was picked up goes into `Front.away`, like reserves and prisoners. It comes to the railhead at the end of the next week, at strength 3, so it misses that week's battle. It counts for the limit of the railway and for the end of the campaign. The report tells you only about your own: the enemy's unit counts as lost for you until you meet it again.
- An older campaign can go on, so the version of its save stays.
- The commanders differ by one value in `commanders.json`: fetch, leave or wait. It is added to whichever plan they play, as with empty guns, so there is no new plan and no new codeword.

**Measured:** against main with the blind side, on the same seeds.
- 810 battles, 90 per map: the player won 430 instead of 406 (53% and 50%, with a margin of about 2.5 points on the difference). Per map, main and new: Brannock 37 and 34, Corvane 41 and 43, Halden 49 and 49, Kestrel 53 and 62, Orrin 46 and 48, Ostrel 49 and 51, Sorrel 47 and 47, Tessel 40 and 47, Veldon 44 and 49.
- 810 battles on other seeds, with the stopwatch and choosing your force: 432 instead of 422. Together that is 862 instead of 828 of 1620, 53% and 51%, with a margin of about 1.8 points. Halden, Corvane and Orrin fell there and Kestrel rose by only 3 of 90, so no single map stands out. Per weather, main and new of 324: summer 175 and 187, rain 163 and 170, fog 152 and 138, night 151 and 160, winter 187 and 207.
- Per battle the player's side picks up its own 0.58 times and takes prisoners 0.91 times, the enemy 0.26 and 0.67 times. Another 0.70 of the player's units and 0.62 of the enemy's are cut off when they are destroyed. Something is picked up in 88% of the battles.
- Oslin fetches his own 0.41 times per battle, Varrick 0.22 and Threll 0.17: they also pick up what happens to lie where they end.
- 100 campaigns with real battles: side 0 won 44 instead of 41, 48 instead of 45 were decided by week 3, and who was ahead after week 3 won 88 both times. Only 48 units lived on, about one in two campaigns. Letting the computer walk 12 beats instead of 9 for its survivors didn't change that (tried before the blind side).
- Thinking time per turn, 9 battles per map, taken in turns with main: -2% on Halden and Orrin, +7% on Veldon.

**Left out:** carrying, a hospital, survivors who are still lying there when the battle ends (they are lost), and any effect of fire on them.

**Consequences:** each new way to destroy a unit must call `_leave_survivors`. `Front.survivors` gives strength 0 for a unit that was picked up, so a name in that list doesn't always mean a unit that can fight.

## ADR-056: Veterans

**Status:** Replaced by ADR-066. Skills are in the design, section 9. Was: proposed, to be judged by Lars on the tablet. Issue 110. Step 1: the skills of rifles and machine guns, and the campaign. Step 2: scouts and tanks

**Context:** a unit that survives the campaign was only a unit with less strength. With issue 110 it learns something new to do, never a higher number.

**Decision:**
- Paths and skills are data in `skills.json`: name, unit type, first or second, one sentence for the screen. What a skill does is in `Battle`. `Unit.can()` is the only question the rules ask, and it checks the type too, so a crew without its gun can't use what it learned.
- A unit of the campaign is now [type, name, strength, battles, path]. An older campaign gets 0 battles and no path, so the version of its save stays.
- Every battle in its region counts, also one that the computer fought or that the unit came too late for. Otherwise the player would lead a battle only to train someone.
- **The 1st Rifles and 1st Machine gun of each side start with three battles.** Five weeks are short: with everyone at zero, 22 of 3734 unit-battles (100 campaigns settled by the odds) were fought by a unit with four battles behind it. The numbers two and four of the issue stay, the choice comes in week 1, and the second skill after one battle more.
- The enemy commander chooses by `paths` in `commanders.json`. His skills are in a `Sighting`, so they are known once a unit is identified. The view of the campaign leaves out the battles and paths of the other side.
- New orders: `SWING` (18) and `RELIEVE` (19). Follow through is a storm with one more hex, and Long lane a fire lane with one more. The other skills need no order.
- Prisoners tell the order as it was given, without a signal, and the forecast plays it.
- An empty trench is known only to its own side. The enemy ruins it by moving in, without being told.
- **Scouts and tanks** add `NOISE` (20), `POTS` (21), and the flag `steel` on an ambush. The other skills need no order.
- Noise sets `moved` and says a "move" to the hex where the scouts already stand. So hearing, the radio post, the traces, the sound and the playback have one rule for all engines, and there is no second one that can give it away.
- Lie low is one check in `can_see()`. A contact that can lie low on its hex is only cleared by a unit next to it, whether the scouts are still there or not. Otherwise a contact that stays would tell that they are.
- Smoke on a single hex is drawn wider than that hex, because the tank would cover it.

**Tried first,** as the issue asks: each skill has a test with a situation on a small map in which the plan with the skill is clearly better than without. All eight of step 1 passed, and all eight of step 2, so none was dropped. Whether they are fun is for a person to say.

**Measured,** all against main on the same seeds:
- 810 battles without veterans, 90 on each of the nine maps: the same game for game.
- 270 battles with two rifles units and a machine gun with both skills on each side, main and new: Halden 46 and 42 of 90, Ostrel 60 and 59, Tessel 45 and 49. Together 151 and 150.
- 100 campaigns with real battles: side 0 won 50 instead of 56, within the chance error. 37 instead of 38 were decided by week 3, and who was ahead after week 3 won 84 both times. A unit with a skill fought in 353 of 601 battles, one with two skills in 203, and in 98 of the 100 campaigns.
- Thinking time per turn, taken in turns with main on Halden, Orrin and Veldon: about 2% more without veterans, 4% with.
- Uses by the computer in those 270 battles, both sides together: Long lane 59, Swing round 34, Prisoners 30, Relieve 29, Ride along 16, Leave the trench 8, Follow through 5, Last out 0.

**Measured for step 2,** against main with step 1, on the same seeds:
- 810 battles without veterans: the same game for game.
- 270 battles in which scouts and tanks of both sides have both skills too: Halden 53 of 90 instead of 42, Ostrel 57 instead of 59, Tessel 53 instead of 49. Together 163 and 150, within the chance error.
- 100 campaigns with real battles: side 0 won 52 instead of 50, and who was ahead after week 3 won 87 instead of 84.
- Thinking time per turn on Halden, Orrin and Veldon: about 3% more without veterans, and at most 11% with.
- Uses by the computer in those 270 battles, both sides together: On the move 819, Slip away 158, Noise 28, Lie low 14, Smoke pots 14, Wait for steel 11, Roll on 2. It doesn't use Read on.

**Left out:** the computer doesn't use what prisoners tell, nor what Read on shows, because it plans at the same time as you. It hardly ever falls back, so Last out is for the player. The marks aren't on the columns of the campaign map. Those columns have no scouts, so the skills of scouts only show in the campaign once its forces get some.

**Consequences:** a new skill needs a line in `skills.json`, its rule in `Battle` and a test in which it matters. New state of the enemy's veterans has to go through `Sighting`.

## ADR-057: His file on you

**Status:** Replaced by ADR-058. Was: proposed

**Context:** the enemy commander follows you through the campaign and writes down your habits. You can read that, so you can also write in it (issue 112). The issue asks to only keep the file first, and to choose other lines if none reaches four of five in five battles.

**Decision:**
- `Habits` looks after every beat at what the enemy's side sees at that moment, and makes at most one mark per line. `HisFile` holds the last five marks per line, finds the convictions, and changes a scenario to use them. Both are rules in `sim/`, without a screen.
- **The line about storms is now about coming close.** His troops saw a storm in only 29% of the battles, so in 1% of the series did that line reach four of five in five battles. Coming within 3 hexes, by turn 2 or later, is seen in nearly every battle.
- **The file outlives the campaign.** You lead 3.6 battles per campaign on average, too few to learn much from. So each commander has a file in a save of its own, `user://files.json`, which goes on in your next campaign against him. The campaign's save and its version stay as they are.
- All battles that you lead give stamps, but he only counts on them where you have to take a place. `HisFile.prepare` writes what he expects into the scenario, so the battle can be replayed. The AI reads that only for the enemy's side.
- **In his planning** he changes the guesses he already makes, without a new kind of plan. So there is no new codeword.
- **He prepares** one unit for his surest conviction, and only in a region that he holds. It starts dug in, and stays on the first turn. The unit that holds the place never goes.
- When he is sure and the last two marks both say the opposite, the page becomes empty. A battle without a mark on that line doesn't count.
- The folder shows everything. There are no portraits in the game, so it has a card with his initial. What he says is data, in `commanders.json`.

**Measured, how fast he learns:** 96 series of three campaigns against one commander, 1,088 battles, with an AI in your chair that plays like each commander or like none:

| Line | Four of five within five battles | In the first campaign | By the end of the second |
| --- | --- | --- | --- |
| Comes close | 86% | 35% | 90% |
| Comes in | 74% | 38% | 89% |
| In front | 50% | 16% | 69% |

The AI nearly always comes early (88%) and in one group (88%), whatever its style. A person may differ more.

**Measured, the balance:** side 0 attacked in 388 battles from 200 campaigns, on seeds that weren't used for tuning, once per habit, and kept to it. He had no file, a conviction that was right, or the opposite one. Side 0 won:

| Habit | No file | He is right | He is wrong |
| --- | --- | --- | --- |
| Early | 67% | +0.5 | −2.8 |
| Late | 51% | 0 | +0.3 |
| One group | 67% | −0.3 | −2.3 |
| Two groups | 56% | −0.5 | −0.3 |
| Tanks in front | 59% | −3.4 | −3.6 |
| Infantry in front | 56% | −1.3 | +1.5 |
| All | 60.1% | −0.9 | −1.2 |

Where he had a unit ready (140 battles per habit) it was 50.8% without a file, −0.6 when he was right and −3.9 when he was wrong, and between −7 and +2 per habit. The chance error of one habit there is about 5 points. So a file hardly makes him stronger, and he stays beatable by the opposite. **But the trial doesn't show that fooling him pays.** Side 0 doesn't know what he expects, and just does the opposite. A person reads in the briefing which unit stands where, and can go around it. These battles were played before *Combined arms* (ADR-045) came in.

**Thinking** takes 43 ms per turn without a conviction and 48 ms with one (12% more, 48 battles each, on one machine). Without a conviction nothing changes.

**What was tried first:** a unit that waited for three or five turns, closer by or further away, made him weaker by 3 to 14 points, also when he was right. In a region that nobody holds, waiting even one turn cost him most, because both sides are still on their way there.

**Left out:** his file during a battle (leave the battle to read it, the briefing is in its menu), a word in the report about new stamps, and files that commanders share.

**Consequences:** `game/tools/his_file.gd` repeats these trials. Whether you would play differently because of this can't be measured. That is the question for Lars.

## ADR-058: The revamp: one game about approaching, acting and seeing

**Status:** Accepted. Replaces ADR-002 and ADR-005

**Context:** after v0.8 Lars likes the look and the base, but not the playing. You give a unit a place to go and then wait to see what happens, units feel the same, battles are many turns of trading shots, and the modes feel like several games. Most of the mechanics added in v0.8 came on top of that core and didn't change it. The cause is ADR-002 itself: when both sides plan in secret, no single order has a result of its own.

**Decision:** Lars chose:
- One unit moves and acts, and you see the result at once. Then the next, then the enemy's turn.
- A small task force of 4 to 6 named units, each with actions of its own.
- Every mission starts unseen. Sneaking, an ambush and an open attack are all possible, and can turn into each other.
- One campaign of hand-made missions. The long front, choosing a force, supply battles, large maps and separate battles go.

**Consequences:** reading the enemy's plan is no longer the heart of the game. Choosing your approach is. Many rules from ADR-031 to ADR-057 go with the old battle, and each gets its verdict when that code is deleted (phase D). The parts that stay: effects, sounds, hexes and lines of sight. (The painted map and the miniatures were on this list too, until ADR-063.)

## ADR-059: Hit chances, and certainty that you earn

**Status:** Accepted for chances, no undo and permanent loss. Proposed for the numbers. Replaces ADR-003

**Context:** ADR-003 allowed no chance in the rules. Lars now wants percentages, and a harsh game: no undo, and lost is lost. Together those two can feel unfair.

**Decision:** an attack starts at 75%, with four modifiers and no more. An attack from hiding, or from the side on a pinned enemy, is certain. At 0 strength a unit is down for two turns and can be rescued.

**Measured** with a throwaway trial ([combat_sim.py](https://github.com/tislars/project-freedom/blob/v0.9/docs/revamp/combat_sim.py), at tag `v0.9`): two rifles, a machine gun and scouts against riflemen and a machine gun in cover, 600 fights each.

| Approach | Turns | Units lost | Against five: turns | Units lost |
| --- | --- | --- | --- | --- |
| Front, all actions | 5.2 | 0.13 | 6.2 | 0.34 |
| Side and pin, enemy knows | 3.3 | 0.20 | 8.2 | 2.01 |
| Side and pin, rifles hidden | 2.8 | 0.00 | 3.3 | 0.21 |
| Ambush, all hidden | 2.0 | 0.00 | 2.3 | 0.00 |

All were won, except the second against five: 73%. Its commander walks in one by one, so a person may do better.

**Tried:** a unit that can be rescued any number of times. Then a frontal attack against five lost nobody any more (0.35 → 0.00). So a second time down is final. Back with 5 strength instead of 3: 0.10.

**Not proven:** the trial has no sight, noise, alarm or way to get into place, and no engineers or tank. The ambush starts with everyone where they should be, so it shows the reward and not the price. A frontal attack takes longer than we want. All of this is measured again with the real rules.

**Measured again** with the real rules ([approaches.sh](../game/tools/approaches.sh)): two riflemen, a machine gunner and a scout on a small open field, against three riflemen and a machine gunner behind low walls and a hedge, 100 fights each. "Out" is at 0 strength, because rescue isn't built yet.

| Approach | Turns | Soldiers out | Against five: turns | Soldiers out |
| --- | --- | --- | --- | --- |
| Front, only shooting | 4.3 | 0.95 | 6.2 | 1.60 |
| Front, all actions | 2.3 | 0.12 | 3.6 | 0.53 |
| Side and pin, enemy knows | 2.0 | 0.00 | 3.0 | 0.46 |
| Side and pin, hidden | 2.0 | 0.00 | 2.0 | 0.00 |

All were won, except front with only shooting: 99% and 82%. So the special actions matter, and coming from the side unseen is still the best. A frontal attack is now short instead of too long, and an attack from hiding costs nothing at all. That is on the easy side: in the village fight, with 4 enemies who don't know you are there, the same commander wins in about 4 turns without losing any strength (10 fights). When everyone knows everyone it also takes 4 turns, but costs 15 strength and 0.7 soldiers (12 fights). The two trials differ in their place, so their numbers can't be compared one by one.

**Consequences:** you can lose a shot, but not without having chosen the risk. The chance is always on the screen first, also that of the enemy's shots.

## ADR-060: The enemy follows roles, and notices who is missing

**Status:** Accepted for the missing reports. Proposed for the details. Replaces ADR-007

**Context:** Lars wants no turn limit, but saw that waiting and picking off loners would then win everything. The present AI searches over secret plans, which no longer exist.

**Decision:** each enemy group has a role in the mission's data: guard, patrol or reserve. It acts by a few fixed rules on what it saw and heard itself. All report every 4 turns. One missing group brings a search, two bring the alarm. Only the reserve ever comes for you, and reinforcements go to the objective. So waiting makes the objective stronger and brings nothing.

**Consequences:** a small program instead of 1,800 lines, and no thinking time. Good enemies now come from good maps, so each mission needs a script that plays its three ways, and one that only waits. That waiting doesn't pay is still a claim from a rough model.

## ADR-061: The mission is saved before you see the result

**Status:** Proposed. Replaces ADR-012

**Context:** with chance and no undo, closing the app during a miss must not help. The old save is a replay of seed and orders.

**Decision:** after every action, and after the whole enemy turn, the full state is written before anything is shown. Chance comes from the seed and a counter of the numbers drawn, not from a generator's state: JSON can't hold that precisely. Every shot draws two numbers, also when it is certain. A preview draws none.

**Consequences:** there is no manual save and no *Start again*. Copying the file still cheats, and we ignore that.

## ADR-062: Build the new game beside the old one

**Status:** Done in v0.9.0: the old game is deleted, and only tag `v0.8` has it. `squads.json` is now `units.json`, and the test that kept the two apart went too. Was: proposed

**Context:** the six beats run through the rules, the AI, the forecast, playback, saves and nearly every test. There is no working point halfway between the old and the new turn.

**Decision:** the long front, choosing a force, and the menu for supply and large battles are removed at once. The new game is built in `game/sim/mission/` and `game/view/mission/`, with new class names, numbers in `data/squads.json`, and levels of its own (ADR-063). It never uses `Battle`, `Unit`, `Order`, `AI`, `Forecast` or `BattleScreen`, and a test guards that. The old battle is deleted whole, after Lars has closed the gate of the first full mission.

**Consequences:** the game can be played after every change, and there is no work on the old battle any more. For a while there are two. If the first playable fails its gate twice, the old battles are still there. Old saves can't be carried over.

## ADR-063: Life size: play inside the village

**Status:** Accepted for the scale, panning and walking soldiers. Proposed for the numbers. The art style is in ADR-064, which also proposes to draw the level beforehand instead of in 3D. Replaces ADR-004, ADR-010 and ADR-013, and the choice for 2D in ADR-009

**Context:** on the old maps a village is one hex of 100 metres, and a unit is a piece on a round base. Lars wants to play inside the village or the field, with soldiers that walk, and doesn't mind panning. He tried [a sample in the browser](mockups/README.md) and it was what he expected, except for its art style.

**Decision:**
- A hex is 1.6 metres and holds one person. A unit is one named soldier, not a squad.
- A level is about 65 × 45 metres, larger than the screen. One finger pans, two fingers zoom.
- Cover is a thing between you and the shooter, such as a wall or a hedge, and no longer a kind of terrain. So the side of a unit is simply where its cover isn't.
- Soldiers, houses and ground are real 3D in Godot, still with the Compatibility renderer, seen from a tilted camera. (The view from straight above was dropped in ADR-064.) The rules stay flat and in whole numbers.
- The art style is in ADR-064. Until it is built: plain shapes.

**What stays:** act and see at once, hit chances, hiding, noise, missing reports, the alarm and the campaign.

**Not proven:** the sample ran in a browser, not in Godot, and nobody could shoot. The speed on the tablet is measured before the screen is built. The new speeds, ranges, sight and noise are a conversion at a desk. The trial of ADR-059 had no positions, so its results say nothing about getting into place.

**Consequences:** new levels instead of the ten hex maps, so Halden is designed again. The painted ground, the miniatures and `Board` aren't used by the new game. Making levels and models becomes the largest part of the work. A tank is as large as a street, so it becomes rare. If the tablet is too slow, soldiers can still be rendered beforehand to pictures, as before.

## ADR-064: The look is a field sketch, watercolour by day and chalk at night

**Status:** Accepted for the style, chosen by Lars. The way it is made is built and works, but stays proposed until #158 has measured its speed on the tablet

**Context:** Lars liked the scale and the walking soldiers of the sample, but not its art style. He brought an ink sketch with a style guide, saw it in [four versions](mockups/README.md), and chose pen and watercolour, with chalk for night missions.

**Decision:**
- [The village by day](mockups/style-day.webp) and [at night](mockups/style-night.webp) are the pictures that all later work is held against.
- **Red is only the enemy and danger, blue is only yours.** Nothing else gets these colours, so roofs are brown. They also differ in light: by day yours are the darker ones, at night the lighter ones.
- Sight is red dots: large where a guard sees you, small where he only notices something. They stop at walls.
- Simple shapes and no faces. Doors are brown, windows are dark, or yellow when lit.
- Day and night are the same level and the same soldiers, drawn by another setting of one script.

**How it is made:** the camera is fixed, without perspective, 50° down and 35° round. So a level is drawn beforehand in Blender (`tools/draw/`, `make levels`): colour, lines, hatching and shadows become one picture, and soldiers become sheets of frames. The tablet draws only pictures and dots.

- **From the level file to pictures.** Blender only measures what is where, `ink.py` draws. A full level takes about 6 minutes, all soldiers a quarter of an hour. A test fails when a level was changed and not drawn again.
- **96 pixels a metre** for the level, 80 for soldiers, as tiles of 1024. The largest level is about 7800 × 5700 pixels, but the empty corners aren't kept.
- **What stands in front is found per pixel.** One grey picture says how high everything is, in steps of 5 cm. Where the level is higher than the soldier is at that pixel, it stands in front of him, and only a faint shape of him is left. That needs no separate layers, and works for walls, trees and crops alike.
- **Each house has a second picture,** cut open, with its own heights. So one roof opens, or turns pale, while the others stay.
- The grain of the paper is added on the tablet. That keeps a level under 4 MB as WebP.
- **The app carries the WebP pictures, and the tablet packs them.** In memory they are ASTC 4 × 4, because the coarser kinds smear thin ink. That is ten times as large as the WebP: 56 MB for a full level. Godot puts ASTC in the APK as it is, so the APK was 525 MB. Now `view/mission/pictures.gd` reads the WebP when a mission opens, and a shader on the graphics chip makes ASTC of it. The APK is 60 MB, and 25 of that is Godot itself.
  - Basis Universal was tried first. In a trial with six pictures it made them 0.4 of the size of ASTC, so the APK would be about 220 MB. It loses about as much quality as our shader. ASTC zipped with zstd is just as large.
  - The shader loses a little more than Godot's own import, 2 to 6 dB. Zoomed in, we saw no difference.
  - The campaign screen reads the next mission beforehand, a picture at a time.
  - While more than four pictures are missing there is a page, "Unfolding the map". The work is done a little each frame, because Android wants to close an app that doesn't answer for 5 seconds.
  - The first time, the game packs a small test picture. If that comes back wrong, a tablet uses the pictures at half the size, without packing. They are softer, but fit in the same memory.
  - A driver could also crash on it. So `user://packing` says "trying" before the first time, and "works" after the test and one real picture. A game that starts and finds "trying" doesn't pack any more. A new version of the game or of the driver tries again.
  - **Not measured on a tablet:** how long opening a mission takes. The speed test shows it (#158). If it is too long, Basis Universal is the way back.
- Enemy scouts and engineers have no sheets, because no mission has them. `draw_soldiers.py` has the list.
- **Limits:** at most 100 draw calls and 150 MB of picture memory. Measured with *The village*, all 6 kinds of soldiers and 14 people: 22 calls at normal zoom, 64 with everything in view, and 128 MB. More than one level or both times of day in memory doesn't fit.
- **The six levels of the campaign, with the whole mission screen,** on a computer without a graphics card: 28 to 48 calls at normal zoom or closer, 47 to 70 with everything in view, 88 to 128 MB counted as ASTC.
- **Letters are distance fields** (in the import of the fonts): one texture for all sizes. Before, every size had its own, so zooming made new ones, and a mission went from 120 to over 200 MB. The cards of the bar are drawn as one, which saves about 35 calls.
- **There is no view from straight above.** It would need a second set of pictures for every level.
- Lamplight will make you easier to see at night. The rule is in the design, section 7. `Level.lit` has the hexes that count as lit.

**Consequences:** the camera can't turn. Walls that are blown up will need a second picture of that part, as roofs have now. Making a level means placing simple shapes, not painting. A soldier needs frames for each pose in each direction, so the number of poses costs memory. The old painted map, miniatures and map pictures aren't used by the new game.

## ADR-065: A level never changes, and the alarm belongs to a mission

**Status:** Proposed

**Context:** walls break, wire is cut and a bridge goes down, but levels are shared between missions and between a mission and its save. Sight and steps are worked out beforehand, and working them out again takes too long. And the alarm must not come into missions that are made without it, such as the first trials.

**Decision:**
- A change gives another `Level` that uses again what the first has worked out. The mission keeps the list of changes, and that list is what is saved. A change takes about 1 ms.
- Things only ever open. Nothing is built, so what was in sight stays in sight.
- Calls, reports, missing men, the reserve and reinforcements only exist in a mission with `alarm` in its data.
- Ways through a mission are text files that are played as tests, with a simple commander that can take over.

**Consequences:** nobody may keep a level apart from its mission: always ask `mission.level`. Smoke and barricades would need another way.

## ADR-066: The campaign is a small state around one mission, in one file

**Status:** Proposed

**Context:** the campaign needs soldiers that carry over, two roads, and a save that survives an app that is killed at any moment (ADR-061).

**Decision:**
- `Campaign` in `game/sim/campaign/` holds the task force, the road and at most one mission that is going on. The road is data, `game/data/campaign.json`. The mission itself knows nothing of a campaign: it gets soldiers with a strength and a skill, and tells what became of them.
- A skill is one more action of a soldier, with the same preview and the same events as all others. So the screen, the odds and the save need nothing special for it.
- `CampaignSave` writes the whole campaign beside the old file and then swaps them, with a number, a version and a sum over the text. Reading takes the newest of three files that is whole. So nothing in a file is trusted before its sum is right, and a broken one is never half read.
- A mission in progress is dropped when its level or the version of the mission rules has changed since. It then begins again from its briefing, and the campaign goes on.
- What a mission looked like before it was played is kept in the history, so it can be played another way without touching the campaign.

**Consequences:** an update that changes a level costs a player the mission he was in, not his campaign. Whoever changes what is saved must raise `Mission.VERSION` or `CampaignSave.VERSION`. A campaign of an older `CampaignSave.VERSION` can't be continued, and the start screen has to say so.

## ADR-067: Everyone has silent close combat, and a preview says what it can't promise

**Status:** Proposed

**Context:** Lars played v0.9. Most units could only shoot, also two hexes from an enemy, and a house was a blind spot. Thirteen games played by hand from the text interface showed more: men who were called *hidden* were found by a guard whose round came by, or by one they had lost sight of a turn before, and a rescued man was shot before he could move.

**Decision:**
- *Knock out* for all but the scout, in two steps. So the scout stays the only one who does it alone in one action (pillar 5). It takes the sixth place in the bar.
- Being out cold is a state of the enemy only. Your units still know just one: pinned.
- Houses aren't made safer. The screen shows what one of yours sees inside, and what nobody has looked at.
- A preview uses the ghosts and the last sight of an enemy for its warnings. Both are on the screen already, so nothing is given away (ADR-006).

**Consequences:** two soldiers can clear lone guards in silence without the scout. The missing reports have to keep that from being the best way, and the script that only waits tests it. Whether shooting from hiding is too strong stays open: it changes how the game feels. A first small step is taken: who is pinned gets no bonus for being hidden (#175).

**Rescue:** nobody shoots at a rescued man until his side's next turn (#176). This came in the place of a warning. He isn't pinned by a burst either, but a charge or a grenade of yours still hurts him. Measured with the simple commander, 20 games a way on five maps: on Halden 1.7 → 1.4 men lost, on the others hardly a difference. Going back for someone under fire still often costs the rescuer. It also helps who waits: on Brannock's second set waiting now does better than the open way. A test names that one exception until #183 is solved.

## ADR-068: Who shot stays exposed until he moves, and reinforcements come for you

**Status:** Proposed

**Context:** four fifths of your shots were certain (#175). After a shot you were hidden again one turn later, in the same place, and could fire the next certain shot from there. So lying still beat going in (#183): on Halden waiting to be found won 100% with 0.3 men lost, the open way 88% with 1.2. The reinforcements came as one clump after three turns, and stood at the objective (#180).

**Decision:**
- **Who attacked stays exposed until he leaves that hex.** One sentence, and the line at the bottom says it. The first shot from a good place is still certain, so a plan still beats luck (pillar 3). A takedown, a knock-out or a stone gives no place away. `Squad.gave_away` is saved, so `Mission.VERSION` is 5.
- **Reinforcements are two pairs from two sides.** The pair with the machine gun goes to the objective, the other joins the reserve and comes to where you were last seen or heard. They come after 5 turns, 6 on Halden, Orrin and Wendrel (`wave_in`), instead of 3. There is still only one wave. Added later: once they are called the lamp names the sides they come from, so the pair behind you is something you plan for.
- The simple commander goes with the gunner first, so that the others shoot at men who are pinned, and minds return fire twice as much.
- The written ways that shot twice from one place were played again. Halden's two open ways and those of Ostrel and Brannock are new. What each must reach is the same, but Halden's first ambush and three open ways are played with another seed, because one game is luck.

**Measured,** 40 games a way with the simple commander, won and men lost. *Lying in wait* is until they find you, and then fighting.

| | Before: lying in wait | Before: open | Now: lying in wait | Now: open |
| --- | --- | --- | --- | --- |
| Halden | 100%, 0.3 | 88%, 1.2 | 95%, 0.7 | 100%, 0.6 |
| second set | 100%, 0.5 | 78%, 1.6 | 90%, 1.5 | 98%, 0.9 |
| Ostrel | 82%, 1.2 | 72%, 1.9 | 100%, 0.4 | 100%, 0.7 |
| second set | 100%, 0.4 | 100%, 0.7 | 100%, 1.3 | 98%, 0.4 |
| Sorrel | 100%, 0.5 | 100%, 0.8 | 85%, 1.0 | 98%, 0.7 |
| second set | 100%, 0.3 | 100%, 1.1 | 90%, 1.1 | 100%, 0.3 |
| Orrin | 98%, 0.9 | 100%, 1.1 | 88%, 3.0 | 95%, 1.3 |
| second set | 98%, 1.1 | 88%, 1.2 | 90%, 1.8 | 80%, 1.3 |
| Brannock | 95%, 1.8 | 100%, 1.1 | 85%, 1.6 | 92%, 1.6 |
| second set | 100%, 0.5 | 100%, 1.0 | 92%, 1.4 | 100%, 1.2 |

Certain shots went from 82% to 43% of all. Really lying still on Halden, shooting only from within 3 hexes, wins 72% and loses 2.2 men. The quiet ways win every game without a loss.

Part of this is the rule and part is better written open ways. With the rules alone the commander's own fight lost more men on Halden than before (1.2 to 1.9). *Before* is also from before noise 2 became shorter (ADR-070) and before you had to get clear (ADR-076).

**Tried and left out:** no light red after an alarm: no difference on any map. Reinforcements after 3 or 4 turns everywhere: worse for who goes in. A commander who holds his fire to be hidden again: worse on Halden.

**Consequences:** whole campaigns got harder for who doesn't sneak: 40 each, the open ways won 50% (66% in ADR-073), ambush 60% (93%), mixed 80% (90%), quiet 100%. Nearly all of them end at Brannock, with a tired team that no longer fits the written way. Reinforcements a turn later there hardly helped (56, 62 and 76% of 80), so that is for the maps and the campaign.

**Afterwards, only places and routes** (#190), because Orrin was a peak for who only fights and Brannock ended half the campaigns. The table above is from before this. 40 games each, won and men lost:

| | Before | Now |
| --- | --- | --- |
| Orrin, only fighting | 68%, 3.4 | 100%, 1.1 |
| Orrin's second set, open | 80%, 1.3 | 100%, 0.1 |
| the same, lying in wait | 90%, 1.8 | 95%, 2.6 |
| Ostrel, open | 100%, 0.7 | 100%, 0.4 |
| Brannock, only fighting | 92%, 2.0 | 98%, 1.4 |
| Brannock, rested with two hurt, open | 82%, 2.4 | 100%, 1.4 |
| the same, ambush | 72%, 2.1 | 90%, 1.7 |
| the same on the second set, open | 85%, 2.4 | 92%, 1.8 |
| the same on the second set, ambush | 2%, 6.0 | 98%, 0.8 |

- Orrin's five stood in one row in sight of the machine gun. Now two of them start by the tree above the road.
- Brannock's reserve doesn't sleep in one house any more, and its lorries come after 5 turns instead of 4. Its second ambush starts with the stone: before, a missed report ruined it for who had rested.
- Two open routes followed the script for too long. They now hand over to the commander once everyone is in place.
- On Ostrel lying in wait is still as good as the open way (0.4 lost both).
- 40 whole campaigns each, before Keldrow, Kestrane and Wendrel were added: the open ways win 72% (was 50%), ambush 68% (60%), mixed 82% (80%). The last two are within luck. Nearly all that fail still end at Brannock.
- Then the same for two sets that stood out, 40 games of only fighting: Halden's first went from 82% and 2.1 lost to 95% and 1.0, Wendrel's first from 75% and 2.7 to 98% and 1.6. At Halden the bank patrol holds the south bank in the alarm instead of the bridge. At Wendrel the gate patrol begins in the west, the clerk goes to the room next door and the lorries come a turn later.

Saved missions of an older version can't be continued. Whether two men in your back are exciting or unfair is for Lars to feel.

## ADR-070: A stone draws a street, a knock one guard, and an old hand nobody

**Status:** Proposed

**Context:** a stone went through walls into rooms that nobody could see. It could only be aimed where a known enemy would hear it, so it was no use on a guess. And it drew everyone within 10 hexes: on average 2 to 4 people, and four or more on up to 46% of the hexes where anyone heard it (#179). Every guard could be lured, also the one at the door that matters (#186).

**Decision:**
- Stones and grenades need a clear way, by the same rule as a shot. They can be aimed at any hex they reach. The preview speaks only of enemies you know.
- On a hex next to him a soldier knocks: noise 1, also through a wall.
- **Noise 2 reaches 7 hexes instead of 10,** also for a storm, building and an opened door. One table stays easier to learn than an exception for the stone. Four or more now come on at most 32% of the hexes, 1.5 to 2.8 on average. At 8 the same written ways broke as at 7. At 6 it would be 25%, but that wasn't tried on the written ways.
- A stone turns who has a **!** too, unless he has one of yours in view. Before, nothing happened, and the preview couldn't say why. He keeps his **!**, so it buys a turned back and no calm.
- `stays` in a mission file makes a rifleman an old hand. He turns but never takes a step, in no state of the alarm. Both doors at Orrin have one.
- He has his own sheet, so he is known before he is tapped: a long coat, a cape and a wide hat. Without walking he needs 7 poses, 0.5 MB as WebP and 3.6 MB in memory for one time of day. A mark above his head was the other way, but there is enough above heads.

**Consequences:** eight written ways at Sorrel and Orrin were played again. Their ambushes now bring two men to the stone instead of four, and two rifles finish what the grenades don't. The simple commander never throws a stone, so the balance runs say nothing about it. An old hand in a doorway also keeps his friends inside: the jailer at Orrin takes the back door.

## ADR-073: Resting costs a sign and a turn

**Status:** Proposed

**Context:** the only cure for a wound was to stay behind for a mission. #187 proposed a choice before the mission: march, or rest and start it suspicious with one of two signs. It has to be a real choice, so it was measured with the simple commander: 60 games for each mission, set of routes and way, with and without the rest, and with one or two of the men at half strength.

**Decision:**
- **One sign alone costs who comes in shooting nothing.** His alarm comes on turn 1 to 6 anyway. Always resting won 80% of the open campaigns instead of 65% (60 games each). So the reinforcements also come one turn sooner.
- Now, in men lost on the open way (marching unhurt, rested, one hurt, two hurt): Halden 1.3, 2.2, 2.0, 2.6. Brannock 1.1, 1.8, 1.6, 2.0. Orrin 1.2, 1.2, 1.6, 2.2. Ostrel 1.6, 1.7, 1.7, 2.0. On the second sets resting costs nothing except at Halden (1.6 to 3.3), and one hurt man 0.4 to 0.8.
- Whole campaigns, 200 each, never against always resting: open 66% and 69% won, mixed 90% and 90%. An earlier run gave ambush 93% and 90%. So neither is always right.
- For who sneaks the sign is the price: he can't let one man be missed. Written quiet ways that take a guard before a report fail (Halden), those that take nobody don't notice it.
- **Tried and left out:** one more man in the reserve, the nearest thing to the extra patrol of the issue. He cost more than two wounded men (Halden 3.4 lost), and stood in the way of written routes. Two turns sooner was as hard (Halden 4.2).
- The mission doesn't know about resting. The campaign adds `signs` and `early` to its `alarm`. A mission without an alarm offers no rest, because it would be free.
- The choice is kept beside the wounds, not carried out on them. So it can be taken back until the mission begins, also when an update makes the mission begin again.

**Consequences:** new missions need nothing for it, only an alarm with a wave. Old saves can be read: they have not rested, so `CampaignSave.VERSION` stays. The commander can't change his plan because of a sign, so what it costs a player who sneaks isn't measured. The numbers are `rest` in `campaign.json`.

## ADR-076: In the alarm you have to get clear to slip away

**Status:** Proposed

**Context:** who was hidden after the job was home one enemy turn later. So most missions ended with the job, also with a patrol two hexes away (#178).

**Decision:**
- In the alarm a hidden soldier only slips away when no enemy is within 8 hexes after their turn. Who is out cold doesn't count. Without an alarm hiding is enough, as before.
- There are three ways home: get clear, walk off over the edge, or lie low until they calm down after three turns. The last means that nobody has to walk to the edge.
- The line on the ground and the preview use the enemies you know, where they will be after their turn, as the ghosts show them. When someone else is too near you only hear that he couldn't go, after their turn. That does tell you that somebody is within 8 hexes, never who or where. So a preview says "can", not "does".

**Why 8 and not 5.** 30 games each on both sets of Halden, Ostrel, Orrin and Brannock: written ways up to the job, some also on the way out, and the simple commander for the rest. A turn is empty when nobody was seen or shot at and no known enemy was within 8 hexes.

| Way | Rule | Won | Turns after the job | Empty | Lost on the way out | Lost in all |
| --- | --- | --- | --- | --- | --- | --- |
| Quiet | none | 100% | 0.5 | 0.1 | 0 | 0 |
| | 5 | 100% | 0.6 | 0.1 | 0 | 0 |
| | **8** | 100% | 0.8 | 0.1 | 0 | 0 |
| Ambush | none | 99% | 0.8 | 0 | 0.1 | 0.3 |
| | 5 | 98% | 1.1 | 0 | 0.1 | 0.3 |
| | **8** | 98% | 2.0 | 0.2 | 0.1 | 0.3 |
| Open | none | 91% | 1.4 | 0 | 0.6 | 1.2 |
| | 5 | 88% | 2.2 | 0.1 | 0.9 | 1.6 |
| | **8** | 90% | 2.7 | 0.2 | 0.9 | 1.5 |

5 costs as many men as 8 and gives less to play. 8 is also a number the player knows: it is as far as they notice anything. With 8 without an alarm too, the quiet ways only got longer: a turn of walking at Orrin, and at Ostrel the report that was missed raised the alarm.

**Consequences:** where everyone stands when the charge goes off matters now. Halden's written quiet ways bring all five clear first and still end on turn 7. Before that was changed, the simple commander lost up to two men there. A loud way in makes a dangerous way out: Orrin's open way now loses 2.1 men instead of 1.2, also because the commander goes back for who is down under fire. By hand it can be done without a loss. The simple commander knows the rule, but doesn't get clear before he sets off a charge.

## ADR-077: One telephone calls the lorries, and it can be broken

**Status:** Proposed

**Context:** an alarm always brought four more by road, and nothing you did before could change that. A second wave was planned to make it harder still (#188). The engineer had little to do on the way to the bridge (#182), and from the north there were turns with nothing to do at all (#181).

**Decision:**
- A level can have one `telephone`, outside, as a thing on its own hex. While it works the alarm brings reinforcements. Levels without one stay as they were.
- An engineer cuts it with *Open the way*: silent, dead from his next turn. No new action, so the bar stays the same. Every blast breaks it at once, but that is heard everywhere: an alarm without lorries.
- A dead telephone misses the next report. It is one sign, and the reserve goes there. So cutting it costs something too, and it can be used to draw the reserve.
- Who was called before still comes. It is the moment of the alarm that counts.
- It takes the place of the second wave. Something you can prevent asks for a plan, and a second wave only for more ammunition.
- You see a red telephone above its pole from the start, like the bridge: both sides know the village. Only what you broke yourself strikes it out.

**Consequences:** the engineer has a reason to come along on the loud ways too. A mission maker has to put it where reaching it costs something. With ADR-068 the lorries come later, so it is worth less than when it was built: cutting it at Halden wins 52 of 60 instead of 45, a grenade on it loses more men than it saves. The numbers are in [Halden](missions/halden.md).

## ADR-080: Six replacements for a road of seven missions

**Status:** Proposed

**Context:** with the four new missions a campaign plays seven instead of five, but command still sent four green soldiers. Who fights loses about one man a mission. So the open ways won only 37% of the campaigns, ambush 37% and mixed 55% (60 each).

**Decision:** command sends six. The task force can have nine, because three can join on the way.

**Measured,** campaigns won by the simple commander, who never rests, 60 each with four and 40 with six. Quiet loses nobody, so it wasn't run again:

| Replacements | Quiet | Mixed | Ambush | Open |
| --- | --- | --- | --- | --- |
| 4 | 100% | 55% | 37% | 37% |
| **6** | | 80% | 70% | 62% |

That is about where it was with five missions (82, 68 and 72%). After the last changes to Halden and Wendrel, 60 each: mixed 80%, ambush 77%, open 63%, with 6 to 7 men lost in a campaign. Most that fail, fail at Brannock. With eight it was 90, 87 and 72%, but those runs rest with two wounded, and losing somebody hardly mattered. Resting with two wounded gave 85, 72 and 65% with six.

**Consequences:** a campaign saved halfway keeps the number it had left. A person plans better than the script, and may fight worse than it at the start: Lars has to feel whether six is right.

## ADR-081: In the alarm they search the houses

**Status:** Proposed

**Context:** the reserve went to where you were last seen or heard, looked round and stopped (#189). In a house near it you were often safe until the alarm was over.

**Decision:**
- Once one of the reserve has been at the flag, they search the houses within 8 hexes of it, see `Sweep`. A hex is done when one of them stood where he would have found someone lying still there. So no corner is safe, and it always ends.
- What is left is shared by the reserve, like a call. It is worked out from the flag alone (ADR-006). Guards, the pair at the objective, old hands and tanks don't search.
- **It goes on after the alarm,** for at most 5 turns. The reserve needs one or two turns to get there and three quiet turns end the alarm, so within the alarm alone it hardly ever came to a house.
- **Who finds you by searching shoots a turn later.** On the way to the flag the alarm has no such grace, as before. Without it, who sat behind a blind wall was shot before he could do anything.
- The warnings: the ghost, the line of a preview, and the lamp after the alarm. The preview warns of all houses near the flag, also those already done, because you can't know that. That the lamp says they still search does tell a little about enemies out of view. Fair warning counts for more.

**Measured.** A shot 6 hexes away on both sets of nine missions, and one man who lies still in a house, 165 places in all:

| | Found within 12 turns | Within 3 | After the alarm |
| --- | --- | --- | --- |
| Before | 66% | 54% | 10% |
| **Searching** | 100% | 65% | 33% |

The written and scripted ways, 40 games on both sets of all ten missions, stay as they were: won and lost are the same to within 0.02 men on average. The simple commander never hides.

**Consequences:** hiding in the open isn't searched. `camp` and `lie` are no worse than before. On Ostrel nobody finds them in the 12 turns they wait, so there is no alarm at all, and at Halden and Corvane they go on shooting, so the reserve knows where they are. What makes waiting cheap there is not the houses.

## ADR-082: Missing, not lost

**Status:** Proposed

**Context:** the campaign should tell its own stories (#189). Lost is lost, and that must keep its weight.

**Decision:**
- Who was down and alive when somebody else got away is *missing*, **once in a campaign** (`missing` in `campaign.json`). Whose two turns ran out is lost, as before.
- He is held in the next mission that has a place for him, with a guard of his own, and joins like a `stray`. There is one chance. The place is the same against both sets of routes, or the briefing would tell which one it is.
- Half strength, his gun, nothing that runs out. Without a gun he would only be a load.
- The guard is an old hand (ADR-070): he stays with his prisoner and doesn't join the hunt.
- **Command doesn't keep his place.** It did at first, and then being missing was worse than being lost.

**Measured,** campaigns won by the simple commander, who doesn't go for him, 80 each. Chance alone makes about 5 points:

| | Mixed | Ambush | Open |
| --- | --- | --- | --- |
| Nobody is ever missing | 89% | 78% | 70% |
| His place is kept | 74% | 70% | 55% |
| Replaced, the guard hunts too | 79% | 75% | 61% |
| **Replaced, the guard stays** | 82% | 76% | 60% |
| Replaced, no guard at all | 86% | 75% | 68% |

In the row "His place is kept" the script sent nobody for him either, so part of that gap is the script. He is missing in 39 to 49% of these campaigns, and never in the quiet ones (40 played before the last changes). Twice in a campaign wasn't tried: it is no longer rare then.

Played by hand at Halden from the north: the scout frees him on turn 4 without a sound, by waiting until the guard looks away. The bridge fell on turn 18 instead of about 10. Most tries that didn't wait ended in the alarm.

A second player, who hadn't built it, played Ostrel, Sorrel, Corvane, Wendrel and Kestrane by hand, both sets, one start each, a few tries per case. He can be freed before the alarm in all ten, on turn 2 to 8:

- Outside Corvane the alarm mostly follows within two turns. After that the simple commander won 47 of 49 games, with 0 to 4 lost. So going for him mostly costs you the quiet way.
- At Corvane the scout walked up behind the guard and had him free on turn 2, for nothing. The guard now watches that door too. Freeing him without a sound takes until turn 4 or 6.
- The guard matters also to who leaves him there: some written quiet ways don't work with him in the mission.
- Kestrane's second set needs a stone at the right place, and is the riskiest.

**Consequences:** old saves have nobody missing, so no version is raised. The extra guard makes that one mission a little harder for who leaves him there. The table is from before the tank came to Brannock. With it, and 80 each, nobody missing against now: mixed 88 and 82%, ambush 75 and 75%, open 59 and 54%. At Brannock he is held far from its road, behind the hut in the north-west: in the wine house, tried first, he was one turn from the southern start. From the west a scout frees him on turn 6 against both sets, if he takes the guard when he looks away. The other places are only checked by tests, not played by hand.

## ADR-083: Pull in takes the place of Hide body

**Status:** Proposed

**Context:** *Hide body* cost a scout his action of the next turn, for something that only mattered when a patrol came by. Nobody would choose it over the knife, and no written way used it (#189).

**Decision:**
- *Pull in* is a takedown that drags the man to the hex of the scout. The body can be found there, like any other, and no longer where he stood.
- It also works through a window. Nothing else does that in silence, so a guard at a window is no longer safe from behind it, and a room can be a place to strike from.
- Who looks at him at that moment sees him go, as with a takedown. The preview warns of that, and shows the body where it will lie.
- It is silent. Noise 1 was tried first, so that *Takedown* stayed the better one near his friends. But near his friends is where you want a man to vanish: then it lost a man in one of 18 written ways and gained nothing in the others. A skill that takes two missions to earn may be the better takedown. The knife, once and from 4 hexes away, stays the other choice.
- It is an action of its own in the bar, not a change of *Takedown*. You choose each time where the body lies.

**Consequences:** a body is never hidden for good any more. An old save with *Hide body* has *Pull in* instead. The saved mission is version 6, so one that was halfway begins again from its briefing. The simple commander uses no skills, so its numbers stay. In 53 written ways with a takedown, *Pull in* instead of each one gave the same result in 51. In two it was worse: at Ostrel the body then lies where a patrol passes, and at Brannock one more man noticed something. So where he will lie still matters. The way `wendrel_b_pull` is made for it: the man in the garden sees the clerk's place through the kitchen door, but not the corner beside it. With a takedown on the same turn he finds the body in the next, and the alarm sounds.

## ADR-084: What he lets slip

**Status:** Proposed

**Context:** *Observe* told only about the man himself, while the scout could mostly see that already. In Ostrel and Keldrow a runner tells where the job is, and that was the best use of it (#189).

**Decision:**
- An enemy can know about another: `slips` in the data, for each set of routes. Observing him within 6 hexes tells where that other is now, and his orders. That one rule gives three kinds: who is in a house, where the reserve waits, and the round of a patrol. The next report isn't one of them: observing anyone already tells it.
- A small sign shows that he knows something, only while he is in view. It doesn't say what, or about whom.
- Within 6 hexes, because *Observe* has no range. Without it you would hear everything from the first hedge. So it costs a detour, or a turn near him.
- In five missions: Halden, Orrin, Corvane, Wendrel and Brannock. Not in Ostrel and Keldrow, which have their runner. Another man in each set, and nobody a scout can sneak up to in his first turn.
- What you heard is where he was at that moment. The reserve's place goes off the map once it goes looking.

**Consequences:** `Talk` holds the rule. A test plays the same turns with and without `slips`, and everything the player can ask is the same until he hears it, but for the sign. The simple commander doesn't observe, so its numbers stay. In the second set of Halden the written quiet way already observes the right man, on its way to the inn he tells about: there it is free. Everywhere else it takes a detour or another choice.

## ADR-085: One tank, with rules of its own

**Status:** Proposed

**Context:** the design kept a tank for later (#189): first as an enemy, rare and loud. Everything in the rules assumed that a unit is one hex on foot.

**Decision:**
- One tank, in the second set of routes at Brannock. It takes the place of a machine gun and a patrol. The first set stays without, so playing again differs.
- What is different about it is in one class, `Tank`. The other rules ask there who stands where, what it stops and what harms it. Its `hex` stays one hex, its middle, so saves and events don't change and `Mission.VERSION` stays.
- You always hear it, so it is always on the map. A sound without a picture would need a sign of its own, and would hide the one thing you plan around.
- Its engine drowns noise 1 and 2 close to it. That is the gift that comes with the danger: walk while it passes.
- It turns only in its own turn, and that is all it does then. Otherwise nobody could ever get beside it.
- Two ways to destroy it, a charge and a grenade from right beside or behind it, so an engineer isn't needed. A grenade from anywhere else is refused, unless it hits someone beside it.
- It never drives over anyone. A death you didn't see coming is no puzzle.

**Measured,** 40 games per way, the second set before and after:

| Second set | Won before | after | Turns | Lost | Down |
| --- | --- | --- | --- | --- | --- |
| Quiet | 100% | 100% | 9.0 → 9.0 | 0 → 0 | 0 → 0 |
| Ambush (a new way, over the tank) | 100% | 100% | 8.3 → 7.2 | 0.05 → 0.28 | 0.5 → 1.1 |
| Open | 100% | 100% | 7.1 → 7.3 | 0.95 → 1.10 | 1.1 → 1.2 |
| *Only fighting* | 95% | 98% | 7.9 → 6.7 | 1.20 → 0.60 | 2.6 → 1.5 |
| *Only waiting* | 98% | 98% | 14.8 → 14.8 | 0.85 → 0.82 | 2.0 → 2.2 |

Quiet and open are as before. The ambush costs a little more, because its written way now goes for the tank in the open. Only fighting became easier, because a machine gun went.

Whole campaigns, 40 each before and after, with the same seeds: mixed 88% → 85% won, ambush 83% → 78%, open 63% → 53%. That is within the chance error (about 8), but all three went down. In a campaign fewer and weaker soldiers reach Brannock, and the simple commander doesn't go round a tank by himself.

**It shoots 12 hexes far, not 16.** Measured again with all of v0.12 together, 90 campaigns each. A tired team was finished from across the map, now it can keep away. 12 is as far as a rifle, so there is nothing new to learn. Chance alone makes about 5 points:

| Campaigns won | v0.11 | Without a tank | 16 hexes | 13 | **12** | 10 |
| --- | --- | --- | --- | --- | --- | --- |
| Mixed | 80% | | 79% | 79% | **82%** | 81% |
| Ambush | 77% | 72% | 65% | 69% | **73%** | 73% |
| Open | 63% | 58% | 50% | 52% | **55%** | 56% |

Less damage at 16 hexes hardly helped (68% and 51%). A full, fresh team now has it easy on this set: only fighting costs 0.2 men, only waiting 0.5, and the open way 0.9. That way has a better turn 5 now, before it always cost a man.

**Left out:** a wreck that lights the place (Brannock is by day), pictures by night, a tank of yours, and a gun that breaks walls.

**Consequences:** the level had to be made wider in places, so its pictures were drawn again. A mission saved halfway at Brannock is gone, the campaign stays. A tank in a night mission first needs its pictures: a test says so.

## ADR-086: A still screen isn't drawn

**Status:** Proposed. The battery is not measured on the tablet yet

**Context:** the game waits for you most of the time, but drew the whole screen 30 times a second. Lars wants it stable at 30 frames per second at most, and light on the battery (#224, #225).

**Decision:**
- Godot's low-processor mode is on: the screen is only drawn when something on it changed. The limit of 30 stays, for everyone. A choice of 20, 30 or 60 was planned (#226), and Lars dropped it.
- What moves by itself asks for a new picture only when it has one. A burning tank does so 6 times a second.
- The tablet may turn its screen off, because everything is saved at once. It stays on during the enemy's turn, also with *Ahead*, and in the speed test.
- After the game comes back to the front it draws for a second, in case the tablet lost its picture.
- The clock for steadiness starts before the enemy thinks. A frame is late over 1.5 times its share, 50 ms. The slowest tap is measured from the finger to the end of its work.
- The speed test draws what a mission draws, and draws all the time, because that is what it measures. It starts at 30. *Free* is only a button there.

**Measured** on a computer: 0 pictures in 3 seconds on the home page, the briefing, a waiting mission and a chosen soldier. The tour checks it. The scripts still run 30 times a second.

**Consequences:** whatever changes on the screen must tell Godot so, or it stays frozen until the next change. Code that waits for a drawn picture on a still screen waits for ever, so the tour turns the mode off for its pictures.

## ADR-087: He keeps looking

**Status:** Proposed

**Context:** Lars played, and sneaking felt safe: you can mostly walk away before they get close. A guard with a **?** walked to the hex where he noticed something, looked round once and gave up the turn after. So being noticed cost nothing but a pause.

**Decision:**
- Who *saw* something and finds nobody searches 2 turns longer, in the nearest crops, bushes or house within 6 hexes that he can reach that turn. 6 is as far as a scout sneaks in a turn. The numbers are in `units.json`, `senses.search`.
- A place is done once he stood where he would have found someone lying still there. So he doesn't look at the same corn twice, and two men of one group divide it.
- What he does depends on the level, the place and his friends, never on yours (ADR-006). A test plays the same turns with someone hidden in four places.
- Not after a noise. Otherwise one stone would keep a guard away for three turns, and sneaking would become easier.
- A stone during the search draws him away and ends it. Before, a stone in a later round made him know. This is the one exception, so that luring stays a way out. It works once: his next notice is a **!**. While he is still on his way to the place, a stone makes him know as before.
- `Guards.next_step` is the one source of what he does and of his ghost. `Search` holds the rule. The preview warns when the ghost looks round next to where he would hide, or comes to that very hex.

**Measured:** the written ways and the simple commander say nothing about this. No written way ever makes a guard search, so none had to be played again. Halden, both sets, and Wendrel, 10 games for quiet, ambush and open, are the same before and after to the last number.

So a script put one soldier near a place where a guard had just seen something, on all ten missions and both sets, and let him lie there for 6 turns, doing nothing. He had not been where he was seen, but in the nearest crops or house, or as far as he could get in 9 steps, out of their sight:

| A guard knows (**!**) within 6 turns | Before | After |
| --- | --- | --- |
| In the nearest place to hide (308 cases) | 59% | 98% |
| Up to 9 steps away, hidden (336 cases) | 56% | 63% |

With 4 hexes instead of 6 that is 92 and 61%, with 8 it is 97 and 63%.

**Consequences:** the nearest corn is no longer safe if you stay in it. Getting further away is hardly more dangerous than it was. Whether that is a chase or only waiting longer, nobody has played yet. If it is only waiting, try the other idea: he fetches a friend. The script's soldier did nothing, so it doesn't tell how often a player gets away. A man you don't see can still find you without a warning.

## ADR-088: Every result echoes

**Status:** Proposed

**Context:** a mission won or failed only changed the road and your own soldiers. Lars wants winning and losing to matter in later missions.

**Decision:**
- A result changes the next mission, for that one only: one opening after a win, at most one complication after a failure. The table is in the design, section 9.
- It is data, on the mission that causes it, with the sentence for the page. `Setup.change()` does it to a filled mission, and resting goes through the same function. So they add up, where a rest used to overwrite the alarm.
- The two limits, never in the alarm at the start and at least 2 turns before reinforcements come, are in `Alarm`, so nothing can go round them.
- *You know where the reserve waits* is the rule of ADR-084, at the start. So nothing new is told that the player couldn't have heard. A man who knew only that has nothing to say any more, or a detour to him would be for nothing.
- After a rest the reserve still waits until the first man is missed, so what you know of it stays on the map until then. Before, it went off as soon as the lamp wasn't quiet.
- What the enemy learns is only said when it works in every set of routes. Otherwise the page would tell which set it is.
- The old hand at Kestrane is the guard at the ammunition in the first set, and the one on the lit side of the trucks in the second.

**Measured,** 15 whole campaigns each, the same seeds, without habits:

| Campaigns won | Before | After | Men lost |
| --- | --- | --- | --- |
| Quiet | 100% | 100% | 0 → 0 |
| Mixed | 93% | 93% | 4.4 → 4.3 |
| Open | 53% | 53% | 7.6 → 7.8 |

A test plays every written quiet way under each echo that can come before it: all are still won without a loss.

**Not tested:** whether anyone plays differently because of it. The simple commander doesn't use what you know of the reserve, and few of his missions fail, so these numbers only say that nothing broke. 15 campaigns are too few to see a small change. Not yet played on a tablet.

**Consequences:** the campaign saves one thing more, `echo`, and an older save goes on without it. If a soldier of yours is held at Kestrane after a failure, there are three old hands in the second set: the two of the set and his guard.

## ADR-089: They learn, one thing at a time

**Status:** Proposed

**Context:** the enemy should prepare for the way you work, so that you don't play every mission the same. *His file on you* (ADR-057) tried that in the old game and failed: it needed several battles to learn, and had hardly any effect that you could see. The idea comes from Metal Gear Solid V.

**Decision:**
- One mission is enough to learn from, and what they learn holds for one mission. ADR-057 needed marks from five battles.
- One change, that you are told before you go and can find on the map. ADR-057 changed the guesses of the AI, and nobody sees those.
- Only after a victory. Who failed has it hard enough, and is on another road.
- The changes are placed by hand in the mission data, for both sets of the five missions you reach by winning: Ostrel, Orrin, Corvane, Wendrel and Brannock. No rule of the enemy is new: a pair, an old hand, looking round and early reinforcements existed already.
- **Pairs are a trade.** No man is added. A guard leaves his post, so one place is watched better and another is open. In a pair one looks back at times, otherwise the knife just takes the one behind and then the other.
- `Mission` only counts what was done. `Habits` makes a habit of it. Two men, two stones and five attacks weigh the same, because a fight always has more shots than a quiet way has knives.

| | Pairs | Old hand | Looks round |
| --- | --- | --- | --- |
| Ostrel 1 | The clerk leaves the inn and joins the garden patrol | The clerk | The machine gunner |
| Ostrel 2 | The clerk leaves the school and joins the garden patrol | The clerk | The machine gunner |
| Orrin 1 | The jailer leaves the boathouse and joins the bank patrol | The jailer | The gunner at the landing |
| Orrin 2 | The man at the net shed joins the yard patrol | The man at the net shed | The same |
| Corvane 1 | The man in the store shed joins the patrol at the wire | The man at the shells | The man in the corner |
| Corvane 2 | The man in the store shed joins the yard patrol | The man in the store shed | The same |
| Wendrel 1 and 2 | The man in the garden joins the orchard patrol | The man in the garden | The gunner in the stable, or in the yard |
| Brannock 1 | The man on the track joins the patrol at the wire | A man of the crew | The gunner in the nest |
| Brannock 2 | The man at the post joins the terrace patrol | The man at the post | A man of the crew |

**Measured,** the simple commander alone, all ten sets, 10 games each (Orrin 1 with pairs: 20):

| | Won | Men lost | Most extra in one set |
| --- | --- | --- | --- |
| No habit | 100% | 0.98 | |
| Pairs | 98% | 0.81 | +0.7 (Ostrel 1) |
| Sooner | 97% | 1.33 | +0.8 (Wendrel 1) |
| Old hand | 100% | 0.98 | 0 |
| Looks round | 100% | 0.98 | 0 |

Again with 30 games where it cost most: pairs +0.3 at Ostrel 1 and +0.3 at Orrin 1, sooner +0.8 at Wendrel 1 and +0.5 at Wendrel 2. At Orrin 1 the man at the net shed first joined a patrol. That cost two men more and only 30% was won, so now it is the jailer.

What the written ways and that commander leave behind as a habit, 8 sets: quiet gives *pairs* or nothing, open and fighting nearly always *sooner*, ambush either.

**A way is left.** For each set and each habit a test plays a quiet way that nobody notices, or the written one.

**Not tested:**
- An old hand and a guard who looks round cost the commander nothing, because he starts the alarm in turn 1 and throws no stones. What they cost a quiet player isn't measured.
- With pairs the written ambushes at Ostrel 1, Orrin 2 and Wendrel 1 fall apart, because they count on a lone man: 60% won at Orrin 2, none at Wendrel 1, and two men more lost at Ostrel 1 (10 games each). A script can't change its plan. A person can, but no new ambush was written to prove it.
- With pairs some places are easier for who touches nobody, such as the inn at Ostrel.
- The guard of a missing soldier is an old hand of his own. With him there can be three at Corvane 2 and Wendrel 2.
- Whether people notice, and play differently because of it. That is the question for Lars. **Drop it if** they repeat their approach and don't see a difference.

**Consequences:** a new set for one of these missions needs its own `learned`, a test says so. The count is saved with the mission (`Mission.VERSION` 7), so one from before begins again from its briefing.

## ADR-090: Together

**Status:** Proposed

**Context:** two guards who see each other can't be taken in silence: the second sees the first fall and gets a **!**. The maps are full of such pairs.

**Decision:**
- Two of yours strike in the same moment, each another enemy. Each does exactly what he could do alone from where he stands, and spends his action. No move is part of it, so you see the result at once (pillar 1).
- Only what is silent and from hiding: *Takedown*, *Knock out*, *Pull in* and *Knife*.
- Nobody is exempt from seeing. While the two strike, `Notice` only writes down who sees it, and tells them once both have fallen. Who is out or cold by then can't know anything. So a third guard sees it as always, and two men of one group need no rule of their own.
- Whether it may be done and the preview go by what you know, what happens by what is true. A guard you don't know can still see it (ADR-006).
- No new button. The other enemy gets a tag. `PairOffer` holds that part of the screen. When a friend has more ways, the screen offers the one that costs least: a knife last.
- An enemy with the tag *Together* can't be chosen as the first target instead. Take the preview back first.

**Not measured:** the simple commander and the written ways don't use it, so no numbers say how much easier the quiet way becomes. The tour plays it once in the village. Nobody has played it in a real mission yet.

**Consequences:** in the open each of yours must stand behind his man and out of sight of the other, so the two guards are about 8 hexes apart, or something is in between. Closer pairs in the open stay a puzzle. If it makes the quiet way easier without making it more interesting, limit it to once per mission. Nothing new is saved.

## ADR-091: Choose your road

**Status:** Proposed

**Context:** three missions, and the soldiers who hide there, were only for who failed. A good player never saw them.

**Decision:**
- After a victory you choose between the two ways that were there already. After a failure you still take the harder one. No new missions, and every road stays seven missions long.
- The road of before is proposed, so who only taps on plays the campaign as it was.
- Nothing new is saved. The choice is `at`, and `history` says whether there is one. So an older save goes on, and who had just won may choose too.
- A mission has a second set of words for who comes there after a victory, not a second version. At Keldrow the prisoners also have other names.
- The line under each way says who hides there, because that is what you choose for. It never says where he is.
- An echo belongs to the way it leads to. Where the old sentence fits both ways, both have it.

**Measured,** 20 whole campaigns each with the same seeds, by the simple commander, always the first way or always the second:

| | Won, first | Won, second | Men lost, first | Men lost, second |
| --- | --- | --- | --- | --- |
| Quiet | 85% | 80% | 5.8 | 4.7 |
| Mixed | 70% | 65% | 7.2 | 7.2 |
| Open | 50% | 30% | 8.9 | 9.4 |

Chance alone makes about 10 points, so only for the open way the second road looks harder: Kestrane is won 53% of the times there. That is the price it should have.

**Not tested:** whether anyone takes the harder way. The simple commander doesn't look for who hides there, so these numbers show the price of it and not the gain. **Drop it if** one road is chosen nearly every time.

**Consequences:** *They learn* has nothing prepared at Sorrel, Keldrow and Kestrane, because you only came there after a failure. So who takes those ways after a victory meets no habit there. That makes them a little easier than they could be.

## ADR-092: The campaign writes itself down

**Status:** Proposed

**Context:** after a mission only a roll of names was left. Idea 11: a page for each mission, because people talk about stories, not statistics.

**Decision:**
- `Diary` notes a few chosen moments from the events in `Mission._say()`, where everything about an enemy you don't know is already left out. So it can't tell more than you saw. No rule reads it.
- It keeps what happened, not the sentences. `DiaryWords` makes those when you open the page, from `data/diary.json`. So better words also reach old pages. Which variant it is follows from the seed and the page.
- What brought the alarm is a guess from what you saw: a sign, or else the first time in this turn or the one before that they saw someone, someone attacked or something blew up. Without any of these it says that nobody knows.
- The ways are one hex for each turn, so a line can cross a wall that he walked round. All steps would be more true, but more to save and more of a tangle to look at.
- The drawing is made of the level's own pictures, an eighth of their size, while the page is open already: at most two parts are read at a time, and what stays is one small picture, about 3 MB for the screen and as much in memory. It goes with the page. Extra small pictures in the game were the other way, but they have to be drawn again with every level.
- One more button went over the limit of 100 draw calls on the fullest page (102). So the cards of the soldiers are now drawn together there, as in a mission: 61.
- The houses have their names in the same file, and what you did in each mission too. A test says so when one is missing.

**Not tested:** how long the drawing takes on the tablet, and whether anyone reads it after the second mission. If not, drop it, as the idea says.

**Consequences:** a saved mission has one field more, `diary`, and an entry of the history too. Older saves can still be read, so `Mission.VERSION` stays. Such a mission is written down from where it goes on, and never claims that nobody saw you.

## ADR-093: The officer sends the reserve

**Status:** Proposed

**Context:** idea 7. A loud player has the alarm and the reserve to deal with, and only an engineer has an answer to it, the telephone. A target you choose yourself is another.

**Decision:**
- While an officer stands, all is as always. Without one, nobody sends the reserve: not to a sign, not to where you are in the alarm, and not through the houses. Who was on his way goes back. A mission that never had one is as before, so the other missions didn't change.
- **The alarm still sounds and the reinforcements still come.** The pair that would look for you only goes to its place.
- What one of the reserve notices himself he still looks at, and he shoots at who he sees. A group remembers whether it was sent.
- Out cold counts, for as long as it lasts. So *Knock out* buys two turns.
- The lamp and the line only say it when your side saw it. When he falls where nobody looks, the ghosts of the reserve can still betray it, as every ghost shows what a man really does next.
- He is a type in `units.json`: as strong as a rifleman, with a pistol for 6 hexes. A cap and a short coat give him an outline of his own. Eight poses and only by day, 360 KB in the app.
- **He takes the place of a man who was there**, in the first set of three missions: on the road at Orrin, in the gate at Wendrel, on the hill at Brannock. The second sets have none, so he isn't always there.
- He is seldom alone: a friend sees him in 21 of 24 turns at Orrin, 18 at Wendrel and 17 at Brannock. For that his rounds at Orrin and Wendrel changed, and the guard on the road at Wendrel looks round a turn sooner.

**Measured,** 40 games each on the first sets, men lost:

| | Quiet | Ambush | Open | Only fighting | Lying in wait |
| --- | --- | --- | --- | --- | --- |
| Orrin, before | 0 | 0.7 | 1.3 | 1.1 | 2.2 |
| Orrin, now | 0 | 0.5 | 1.2 | 1.1 | 2.2 |
| Wendrel, before | 0 | 0.1 | 0.4 | 1.6 | 1.2 |
| Wendrel, now | 0 | 0.1 | 0.3 | 1.7 | 1.0 |
| Brannock, before | 0 | 1.2 | 0.7 | 1.5 | 1.8 |
| Brannock, now | 0 | 0.8 | 0.7 | 1.0 | 1.7 |

None of these goes after him on purpose. With the same man but the reserve always coming, the numbers at Orrin and Brannock are nearly the same, so what became easier there comes from his pistol and his round, not from the rule.

**One way goes for him,** at Wendrel (`wendrel_officer.txt`): Corin takes him on turn 6, then the others go in loud. It loses 0.05 men in 11.1 turns. When the reserve comes anyway, the same way loses 0.7. The open way without him loses 0.3 in 7.5 turns. So he is worth it for who wants everyone home, not for who wants to be quick, and a quiet player can leave him alone. That is neither always nor never, on this one map.

**Not tested:**
- Whether taking him pays at Orrin and Brannock. No way was written for it.
- With a habit, an echo or a rest on top. The tests on those pass, but nobody goes for him in them.
- Whether anyone notices him, and goes for him. **Drop it if** Lars always takes him, or never.

**Consequences:** Brannock's first set became half a man easier for who only fights, and it is the last mission. If that is too easy, give him a rifle's range or one man more. An officer by night needs a second sheet. Saves can still be read: a group has one field more, `sent`. But a mission that was going on keeps the men it began with.

## ADR-094: Another six

**Status:** Proposed

**Context:** a second campaign had the same people, so the same plans. The idea comes from the squads of Into the Breach.

**Decision:**
- Once a campaign has ended, a new one begins with a page: six from twelve. The first campaign never shows it. The mark is an empty file beside the save, because `erase()` takes the save. A campaign that ended before there was a mark counts too.
- Each new one has one gift and one price. Both change what you can do, never a chance, strength or damage (pillar 5, and the rule for skills).
- They are data: actions left out, and other numbers for an action. Only three gifts needed a rule of their own: hearing, sneaking further, and suppressing after a sneak.
- In the code it is a *quirk*, because a habit is what the enemy learns (ADR-089).
- Tove hears as everyone hears a tank: whom she hears is known, with the way he looks. A preview doesn't tell whom she would hear.
- Joss can't storm. *No grenades* was the first idea, but then a veteran could not learn the tripwire.
- `campaign.json` says of the mill which types go, not who. With the usual six they are the same three.

**Measured,** 10 whole campaigns each, the same seeds, the simple commander, no skills:

| | Won, usual six | Won, new six | Men lost, usual | Men lost, new |
| --- | --- | --- | --- | --- |
| Mixed | 70% | 70% | 7.4 | 5.4 |
| Open | 50% | 40% | 9.7 | 9.4 |

Ten are too few to tell them apart. Nothing broke, and that is all it says.

**Not tested:** the gifts themselves. The commander opens no doors, lays no charges of his own and doesn't use what Tove hears, and the written ways were made for the usual six. Teams that mix old and new were not measured. Not played on a tablet.

**Drop it if** Lars always picks the same six.

**Consequences:** a soldier saves his `quirk`. Older saves go on without. An action of one of yours has to be asked of the soldier, not of his type.

## ADR-095: The village works for you

**Status:** Proposed

**Context:** a map is walls, cover and enemies. Nothing in it works for you, so each village plays by the same few tools. The first of these things is a church bell, because Halden has a church and nothing has to be drawn again but a rope.

**Decision:**
- One action for everything, *Use*, for anyone on foot who stands next to such a thing. It is only in the bar there. `Use` in `game/sim/` knows what stands where, and `Level` holds what became of it, as with the telephone (ADR-077).
- **The bell** is a stone for half the village: noise 2, but 15 hexes far. 14 doesn't reach the guard on the bridge. What a stone does it does too: a **?** each, an old hand only turns, and it ends a search. Once per mission, and not once they all fight.
- **Who rang may still move,** if he hasn't yet. They all come to his hex, so otherwise ringing would be giving him up. It is the only action with a move after it.
- The preview tells who of those you know hears it, and no more (ADR-006).
- **A lamp** at night can be put out, which overturns *lamps can't be put out*. It is silent. Whoever looks at it from within 8 hexes, now or later, gets a **?**, comes, and lights it again in a turn of his own. An old hand only turns. The light of a window stays on.
- That a lamp burns again is told even when nobody sees who lit it: the light on the ground is always drawn, and it can be seen from afar.

**Measured** at Halden, both sets, on turns 4, 6, 7 and 9, with none of yours in the way:

| | The bell | The best stone, 7 hexes |
| --- | --- | --- |
| Who comes to look | 6 or 7 men of 8 | 3 or 4, once 6, and it must be thrown among them |
| Turns, of the next 5, in which someone could stand at the bridge unseen | 1 or 2 in the first set, 3 or 4 in the second | 2 or 3, mostly the last of the five |
| Without either | 0 | 0 |

- It isn't free. Of 250 places to go after ringing, 2 left him hidden after their turn.
- One written way, `halden_bell`: won 40 of 40, 1 of those with two men lost, in 12 turns and with the alarm. The quiet way there takes 7 turns and loses nobody. The same way without ringing was not won in any of 5 seeds, and with a stone from the same church in 1 of 5, with two men lost.
- So it is stronger than a stone, but it makes no way shorter that we know. It didn't simply replace the stone: that one works from 8 hexes away and any time, and brings one or two.

**Measured** for the lamps, the 13 of Sorrel, Corvane and Kestrane, in both sets:

- It is a small thing. One lamp less takes 0 to 11% off the red of all enemies together.
- Someone alone who stays unseen can already reach nearly the whole map in 8 turns. With a lamp out from the start that is 0 to 21 hexes more, of about 850, and never the objective sooner or for the first time.
- Mostly 0 to 3 men look at a lamp in a turn. Some are never missed.
- One written way, `sorrel_lamp`: won 40 of 40 in 8 turns, nobody lost or seen. But the same way with the lamp left on was won as well, 5 of 5. A stone thrown instead lost 5 of 5, because it turns the guard round.
- So no way that we know needs a lamp. What it gives is a way to do it: a silent lure, and a dark place where you want one.

**Not done: fuel drums** that a shot sets off, the third thing of the idea. As the barrels stand now, in the ten missions with both sets, 15 of 60 times a barrel has an enemy within the blast of a charge in at least half of the first ten turns, and 6 times close to it. So most would be a bang for nothing. To be worth a shot they need places of their own on each map, their own picture whole and blown up, and a shot at the ground, which no soldier has now. That is a feature by itself.

**Not measured:** the simple commander doesn't use either, so nothing says how a campaign changes. Nobody has played it.

**Consequences:** a level with a church can have a `bell`. If ringing turns out to be the answer every time, take the move after it away first. If the lamps turn out to be never worth a turn, take them out again: they are one commit.

## ADR-096: Another kind of day

**Status:** Proposed

**Context:** the second time at Ostrel you know where to walk. Idea 9: rain and fog, each with a rule that changes your plan. Lars had put weather off until the gates ask for it ([#155](https://github.com/tislars/project-freedom/issues/155)), so this is here to be judged, not because a gate asked.

**Decision:**
- A mission has one kind of day, and that is data: `days` in `units.json`. *Rain:* nobody hears who walks, but crops keep a track. *Fog:* nobody sees further than 6 hexes.
- Only yours leave tracks. A track of theirs would be one more thing to read, and you see where they walk already.
- A track tells the last hex of it and no more, to them too. So it can't give away where you are now, and who made it can't be known (ADR-006).
- Which mission has which day follows from the seed and how many missions were played. Nothing more is saved, and the page can say it before you choose who goes.
- Never two in a row, never at the mill and Halden while you still learn, and at a fork both ways have the same sky.
- **Fog never at night.** It was measured first: they see 1 to 4 hexes in the dark already, so fog only takes away what *you* see. In the open way Corvane fell from 100% to 0 and 20% won, Kestrane from 90 and 100% to 30 and 80%. That is harder, not different. Kestrane has no crops either, so it is always an ordinary day there.
- **Rain and fog stand still.** They are one picture each, drawn when something changes (ADR-086): 0 times in 3 seconds in the tour, and one draw call.
- **Inspection is left out.** The idea had a third day on which their officer walks round and the reserve sleeps. Their officer (ADR-093) stands in one of the two sets of three missions, so it would need a round for him in the other thirteen. He is a proposal himself, and a sleeping reserve only makes a mission easier. First let Lars judge the officer.
- **Beside the others:** smoke is asked for in `Mission.sees()` after the fog, so the nearest wall counts, and a track is looked at through both. A dog follows a walk in the rain as ever, and a man of the same group finds one of the two and not both. Who puts out a lamp does it in the rain as on any night.

**Measured.** 10 games for each way and set of routes, the simple commander:

| | |
| --- | --- |
| The written quiet way, in the rain | Still won without loss on 11 of the 16 sets. On Ostrel, Sorrel and the first set of Keldrow it is lost, because it goes through crops: a patrol sees the track |
| The same, in the fog | Still won without loss on all |
| Another quiet way, for those five in the rain | Won on all five, without a loss or a **!**, in 7 or 8 turns (`*_rain.txt`). He walks round the crops, or stays so deep in them that nobody sees the track. A script searched for most of them. Since the dog walks at Keldrow (ADR-100), that one starts at the clay pit. From the west none is known |
| Loud ways, rain | As on an ordinary day |
| Loud ways, fog by day | A little up or down on each set, no pattern |

30 whole campaigns each with the same seeds, as in the game against only ordinary days:

| | Won, ordinary | Won, with days | Men lost, ordinary | Men lost, with days |
| --- | --- | --- | --- | --- |
| Quiet | 87% | 77% | 5.9 | 6.6 |
| Mixed | 73% | 77% | 6.7 | 6.6 |
| Open | 57% | 63% | 8.2 | 7.9 |

All of this was measured before the officer, the dog, the bell, smoke and what you find. Only the quiet ways were played again with them. Chance alone makes about 8 points either way, so only the quiet way may be harder, for who walks it as if it were dry.

So **rain gives another plan where crops lie on your way, and hardly anything elsewhere. Fog changes what you know, not where you walk.** The weak one of the two is the fog.

**Not tested:** whether a player makes another plan for it. The written ways don't look at the sky, and the simple commander doesn't either: he walks into the crops with the warning on the screen. Not played on a tablet.

**Drop it if** Lars plays the same plan in the rain as without. Fog can go alone: it is one line in `campaign.json` for each mission.

**Consequences:** a mission saves `day` and `tracks`, and an entry of the history `day`. Older saves go on, on ordinary days. Who has good ears (ADR-094) hears nobody in the rain. The mission itself knows nothing of crops as cover that is worse in the rain, so *red* doesn't show it: only the preview and *End turn* do.

## ADR-097: The patrol workshop

**Status:** Proposed

**Context:** idea 5. Two sets of routes for each mission is thin for a second campaign, and making one by hand is slow. The idea said to drop it if fewer than 1 in 25 is worth playing.

**Decision:**
- `workshop.sh` proposes sets by number, the same men at other posts and on other rounds. It throws away what breaks the rules for a map, and plays the rest.
- A set passes when the quiet ways of the other sets don't work in it, who only fights wins 9 of 10 from one start for 2 to 20 men in 10 games, there is a quiet way with something to do in every other turn, its first four turns and then a fight win 9 of 10, and only waiting costs more than fighting.
- `Sneaker` looks for the quiet way, in 12 tries from each start. It decides with what your side sees, the ghosts, the orders of who was observed, and what it saw in its earlier tries, like someone who plays the mission again.
- **Where it knows a little more than you:** whether someone out of view was disturbed, whether someone in view left his round, and where a man it took last reported. It is a tool. Nothing of it is in the game.
- It throws no stones, opens nothing and storms nobody. So a set that it rejects can still be good.
- Halden got two of them, so it has four. *Play another way* goes through them in turn. The tests, `balance.sh` and the tour take any number.

**Measured** on Halden, three batches of about 50:

| Batch | Passed | Drafts thrown away before that |
| --- | --- | --- |
| 1 to 50, while the tool was still being tuned | 4 of 50 | 134 |
| 51 to 100, nothing changed | 3 of 50 | |
| 101 to 150, with one rule more | **5 of 50** | 117 |

- **So 1 in 10 of what it plays, but 1 in 33 of all drafts.** The idea didn't say which it meant. By the first it holds, by the second it doesn't.
- The rule that came in between: somebody has to guard the job. Two of the first four passed with nobody at the bridge. The checks can't see everything, so somebody has to read what comes out.
- Of the last 50, 13 had no quiet way that it found, 10 were too hard or too easy to fight, 10 had nothing to do for turns on end, 7 had a bad ambush, and in 5 waiting paid.
- **It rejects both sets that were made by hand.** In the first its quiet way has idle turns, in the second it finds none. Good sets are lost that way.
- I chose two of the five by reading them. A third, 107, was in first and came out again: who only fights lost 2.6 men in 40 games, against 0.7 and 1.0 in the two that stayed.

The two sets, 40 games each, are in [the mission](missions/halden.md). They are about as hard as those made by hand.

**What is weak:**
- **All five quiet ways touch nobody.** They go round everyone. The two by hand need two or three takedowns at the right moment. A set by hand still tells more of a story.
- The fourth is over in 5 turns when you know the way, and only waiting nearly always wins it, for 1.2 men.
- In the third, lying in wait costs no more than the ambush (0.8 and 0.9 men).

**Not tested:** any other mission, or another kind of day. Halden always has an ordinary one (ADR-096). Tried once: in rain and in fog the two quiet ways by hand still win without a loss, and the two new ones both fail. So Halden can only get such a day after a new search, and the test of the days would say so. The rules of the tool reject the sets of most of them, and those you reach after a victory also need places for what the enemy learns (ADR-089). Not played by a person, nor on a tablet.

**Drop it if** Lars doesn't notice the difference, or finds the new sets emptier than the old.

**Consequences:** the same seed can give another set at Halden than before. A mission that was going on keeps its men, and an older campaign goes on with the next set.
## ADR-098: Loose ends

**Status:** Proposed

**Context:** idea 10. Everything on a map serves the job, so nothing asks how greedy you are.

**Decision:**
- At most one thing lies off your way in a mission, and the job never needs it. The rules are in the design, sections 8 and 9.
- **Two finds:** the medical chest in the barn at Wendrel, and grenades in the ferry house at Orrin. Both lie beside the reserve.
- A map in the inn at Halden was built too, and taken out. A commander who went for it while he fought by the written ambush got it in 97% of 80 games and lost no more men. A find without a risk is only a detour.
- Standing on it is enough. An action would be one more button for something you do once. The enemy doesn't notice that it is gone.
- It counts when who carries it gets home, also after a failure. So he is somebody to look after.
- The briefing says where it lies, but not that the reserve is beside it.
- What it does goes through `Setup.change()`, as an echo does. The chest is the only one you hand out yourself.
- The page of the fork says it in the line of that way. For Wendrel that was *Nobody to find*.

**Measured.** The simple commander only fights and sends who is nearest. 80 games each, with the officer (ADR-093):

| | Got it home | Men lost with it | Without |
| --- | --- | --- | --- |
| Orrin, first set | 55% | 1.5 | 1.1 |
| Orrin, second set | 35% | 1.5 | 1.1 |
| Wendrel, first set | 1% | 1.6 | 1.6 |
| Wendrel, second set | 0% | 1.0 | 0.9 |

- **Orrin** asks a price: about 0.4 men. A written way that plans for it, 20 games each, brought it home in 10 with 1.9 men lost in the first set, but in 19 with 0.15 lost in the second. There it is close to free for who knows how.
- **Wendrel** he can't do. The barn has one door, on the far side, and the others finish the job first. A written way got it in both sets, each with one chosen seed: nobody lost in the first, two in the second. In the first set that was one of 60 rough tries. It may be too hard. No quiet way was found.
- Whole campaigns, 20 each, before the officer came: mixed 80% won with finds and 70% without, open 60 and 50%, only fighting 25 and 25%. Twenty are too few to tell these apart. That commander hardly ever has the chest, so they say nothing about it.

**Not tested:** whether people go for it, which is the whole question. Not played on a tablet.

**Drop it if** everybody always takes it, or nobody ever does. The second is the bigger danger at Wendrel.

**Consequences:** once the job is done, who is hidden slips away by himself, also when the chest is still there. So you go before the maps, not after. When the officer falls, nobody sends the reserve out, and it stays beside the chest. The chest can only be used at Brannock, because Wendrel comes right before it. A mission saves its `find`, the campaign `finds` and `treats`, and older saves go on without.
## ADR-099: Smoke

**Status:** Proposed

**Context:** when a plan goes wrong in the open, nothing breaks their view of you but running. Idea 13 of `feature-discovery.md` was a third skill for the rifleman, with its own test: *drop it if open missions don't lose fewer men.*

**Decision:**
- A skill for veterans that takes one of his grenades. It covers a hex and the six around it, for this turn and the next of both sides.
- It is a wall for sight and nothing else. `Mission.sees()` asks `Smoke`, so shots, chances, watching, the red, hiding, spotting, fire lanes, rooms and the tank agree without a rule of their own. No chance is lowered: he sees you or he doesn't. Two callers that asked the level instead of `sees()` now ask it (*Go!* and *Cut down*).
- Nobody is exempt, so it blinds you too. Only who is right next to someone sees him. A tank is a hex wider.
- What is thrown, heard or blown up goes through. Guards hear it land and come to look.
- It lifts before the enemy looks for the last time in his turn, so who still stands there is found, but has a turn before anybody shoots.
- The preview asks the same rules with one cloud more. It counts only enemies you know (ADR-006).
- It hangs still, so a still screen stays still (ADR-086). It is drawn as rows among the soldiers, so yours in it can be seen.
- With three skills, the page of a rifleman only has the words of the one you tapped. Those of three ran under the *Home* button in larger text.

**Measured,** the simple commander, both riflemen with smoke, all 20 sets of routes, the same seeds with and without. Men lost per mission:

| | Seeds | Open, without | Open, smoke | Fight, without | Fight, smoke |
| --- | --- | --- | --- | --- | --- |
| Whenever it stops more than it costs in shots | 1-40 | 0.73 | 0.77 | 1.11 | 1.34 |
| Only for who is down or going home | 1-40 | 0.73 | 0.75 | 1.11 | 1.15 |
| Also counting what the grenade is worth | 1-40 | 0.73 | 0.73 | 1.11 | 1.28 |
| The last one again, on new seeds | 41-100 | 0.73 | 0.76 | 1.08 | 1.28 |

On the new seeds open missions were won 97.5% without and 96.5% with smoke, fights 94.9% and 92.2%. The differences in open missions are within chance (standard error 0.03 between the sets). In the fights most of it comes from Orrin 1 (0.97 to 3.42 men), where he throws fewer grenades. No fault was found there, but it wasn't looked into further.

**So by its own test it should be dropped: with this commander open missions don't lose fewer men.** What speaks for playing it once first: the commander looks one action ahead and for one man at a time. He never throws smoke so that another can reach a man who is down, which was the idea. That a person does better with it is a guess.

**Not tested:** smoke in a quiet way, where it may be too strong: a takedown in it is seen by nobody but who stands right next to it. Not played on a tablet. The numbers are from before the officer (ADR-093).

**Drop it if** Lars doesn't miss it after a campaign in which a rifleman had it.

**Consequences:** a mission saves `smokes`, and older saves have none. Turns don't run by themselves while smoke hangs. Whatever looks must ask `Mission.sees()`, never `level.clear()`.

## ADR-100: The handler and his dog

**Status:** Proposed

**Context:** a bush was a safe place for ever. Idea 12: a dog that knows who lies there. The idea says to drop it if it only feels like bad luck.

**Decision:**
- **One soldier, not two.** The type `enemy_handler` is a rifleman with a `nose` of 3 hexes. The dog has no turn, no body and no strength of its own, so nothing about moving, falling or being missed needed a second rule. Nobody has to shoot a dog.
- **Smelling isn't seeing.** Who is smelled stays hidden, and the handler gets a **?**. So it costs you the place, not the mission. The second time he knows, as always.
- Your own move counts only where it ends. Otherwise nobody could get out of its reach again. Its own walk counts at every step.
- A walk leaves a trail until the enemy's next turn is over, a sneak none. Each dog finds a trail once.
- A stone or a knock holds its attention for a turn. That is the only way to come up behind him.
- **Against bad luck:** you always hear it, like the tank. So its reach is always on the ground, also what it will smell on its way next turn, and the preview says it before you go (`smelled_by`, `smells`, `trail`). All of it comes from what you know and from its ghost (ADR-006).
- On the first set of Keldrow only. Its round has the rhythm of the man with the bread, so there is a moment when both are away.
- By day only, one sheet (0.5 MB). The bark is made up by `sounds.py`.

**Measured:**
- Is it foreseeable? 400 aimless games of up to 20 turns, in which three soldiers go to places near the dog. It smelled somebody 40 times and found a trail once. Of these 41 the screen had said 40 before. The other time the handler was alarmed already. In 168 more turns the screen warned of it and its handler noticed somebody in another way first, by eye or by a call. A warning for nothing never happened.
- The quiet way from the west wins 40 of 40, in 7 turns, as it did without a dog. The one from the clay pit takes 13. In neither does the dog notice anything before the job is done.
- 40 games each for the other ways, with and without its nose: ambush 36 and 35, open 37 and 33, only fighting 36 and 36, lying in wait 10 and 10. All within luck. Lying in wait won 21 with the patrol that walked there before, so the new round costs that, not the nose.
- The tour: 83 draw calls, 136 MB of pictures.

**So:** it isn't bad luck by the numbers, but they don't say that it is fun. The simple commander doesn't see its line, and the written ways are made by who knew the round.

**Not tested:** a person who sees it for the first time, the bark by ear, and the thin dots for the next turn on a tablet. Ivo hides beside its track, so he is harder to reach: no written way goes to him.

**Drop it if** Lars waits for it to pass and nothing else, or is caught without knowing why.

**Consequences:** a mission saves `trails`, a soldier `lured`. Older saves go on without. Two more signs on the page of symbols, which is now full in larger text.

## ADR-101: The borrowed coat

**Status:** Accepted. Lars decided on 27 December 2026 that disguises come back, only in this form

**Context:** the design said that disguises don't come back without a new decision. The idea was last on the list, because it could make sneaking pointless and blurs the clearest rule on the screen. A prototype at Corvane was made to decide with, and Lars wants it in.

**Decision:**
- The scout can take one coat, at Corvane and Kestrane only. The data of a mission says so, and names the type, so it is also for Tove. The rules are in the design, section 7.
- It buys distance and nothing else. It works on what they *see*. They still hear him, and he can't sneak in it, so the last 4 hexes to a guard are harder in the coat than without.
- It is gone for good at the first attack, when they know of him, or in the alarm. *Coat off* was needed: without it he could get in, but do nothing there unheard.
- He stays blue. Red for one of yours would break the one rule that nobody has to learn. So the enemy is mistaken and you never are: a mark above his head, and the red around the enemy shrinks to what counts for him.
- You can only take it from who fell in your view. Else the button would tell where a body lies.
- No new pictures: a mark was enough.
- **With the rest of the rules:** an officer knows his men, as an old hand does. A dog smells him in any coat. Smoke and fog work on him as on anyone, so in the fog it only helps at 5 and 6 hexes. In the rain nobody hears him walk, but his track in the crops stays. Lamps, stones and the bell don't end it. *Together* ends it before the two blows, and then both are shown at once.
- Once someone sees through it halfway a move, the others see him for who he is. The preview says who.
- Neither mission has an officer, a dog or fog today. Those rules are only tested on small fields, and are there for when a mission has both.

**Is it always the best way in? No, in neither.** `tools/coat.gd` looks for the first turn in which the scout alone can be near, and at the job, with nobody noticing him. It tries every way to go, and each man he could take first. In the coat he may take it off again where he likes:

| By night | Touching nobody: near, at the job | With the coat, at best |
| --- | --- | --- |
| Corvane, first set, south | turn 2, 3 | turn 4, 6 |
| Corvane, first set, north | turn 4, 6 | turn 6, 8 |
| Corvane, second set, south | turn 4, 5 | turn 7, 9 |
| Corvane, second set, north | turn 4, 5 | turn 6, 7 |
| Kestrane, first set, west | turn 2, 4 | turn 5, 6 |
| Kestrane, first set, north | turn 3, 4 | turn 4, 5 |
| Kestrane, second set, west | turn 2, 2 | turn 5, 5 |
| Kestrane, second set, north | turn 2, 2 | turn 4, 4 |

- *Near* is inside the wire at Corvane, and within 4 hexes of the ammunition at Kestrane.
- The coat costs a man first, his turn to put it on, and a man who is missed at the next report.
- Against going on in his own clothes after taking the same man: at Corvane he is sooner at the shells after 5 of 21 men, later after 3, and just as soon after 13. At Kestrane sooner after 3 of 18, and never later.
- **What it does do** is the gate itself. From the road, over 8 turns, he can walk in unnoticed on 8 in the coat, and on 4 without. With the old hand there it is 5 and 5: no help at all.
- **Rain at Corvane** makes it better, as nobody hears him walk: sooner after 7 of 21, never later. Still never sooner than who touches nobody.
- **By day it is much too strong.** The gate of Corvane by day: 8 of 8 turns in the coat, none without. And after taking the man in the west he is inside on turn 7, against turn 10. So no mission by day gets one. A test guards that.
- Whole ways with it, 40 of 40 won and nobody lost: `corvane_coat` in 15 turns, where the quiet way takes 8, and `kestrane_b_coat` in 9, as many as the quiet way there.

**Correction:** the first numbers of this ADR kept him in the coat to the end, and so made it look worse than it is.

**What it costs:** at Corvane it is a detour, so it is fun or it is nothing. It needs many rules for one button.

**Not tested:** the simple commander doesn't use the coat, so the numbers of the other ways say nothing about it. The search is for one man alone, without help, stones or cut wire. Not played on a tablet.

**Consequences:** a soldier saves `coat` and a mission too. Older saves can still be read, so `Mission.VERSION` stays, but a mission that was under way gets no coat.

## ADR-102: What was worked out stays until something changes

**Status:** Proposed. Not measured on the tablet

**Context:** each tap worked out reach, red, tags and all actions anew, and a slow one was a short freeze (#227). The sheet of the ground areas was drawn over the whole level, also when it was empty (#228).

**Decision:**
- The screen asks everything after a tap inside `Mission.kept()`. There each question is worked out once, and the answer stays for the next tap until the mission changes. No rule and no answer is different.
- **How it knows that something changed:** it takes a hash of the whole saved mission at each tap, about 0.1 ms at the start of one, and looks whether the level is the same. So nothing has to report a change. The red is kept for each soldier apart, because it depends on the coat (ADR-101).
- Before it looks for the way to a hex next to an enemy, it looks whether he would be caught on that hex whichever way he comes.
- The heights of the level are put together once a frame, however many roofs change.
- The letters are drawn when the game is built. The first tap waited for them. All of them don't fit on one page of 512 by 512, and a text that takes letters from two pages costs more draw calls. So those that are most on the screen come first in the `.import` files, and signs that the game never writes are left out.
- The sheet of the areas is hidden while it is empty.
- No threads.

**Measured** on a computer without a screen, *not the tablet*. `tools/taps.gd` played four whole missions and tapped 7,693 times. The least of two runs, in ms:

| Way | Middle, before and after | Slowest, before and after | Over 33 ms, before and after |
| --- | --- | --- | --- |
| Halden, quiet | 22.7, 11.6 | 82.9, 33.4 | 281, 1 of 1,575 |
| Halden, ambush | 22.6, 11.5 | 60.2, 22.0 | 140, 0 of 1,104 |
| Brannock, quiet | 32.7, 13.0 | 100.1, 31.0 | 1,249, 0 of 2,549 |
| Brannock, ambush | 25.2, 11.7 | 122.8, 34.3 | 686, 1 of 2,465 |

- **There is no margin.** Two taps are still just over 33 ms. In single runs it is mostly none to four, once ten, with a slowest of 78 ms: those are other taps each time, so mostly what else the computer did. A tablet that is slower than this computer can still take more than 33 ms for the slowest taps. What is left is mostly drawing the bar and the marks, not the rules.
- **The same answers:** on all 119 ways in `tests/routes/`, before and after, every reach, red, preview, reason, target and chance that was asked after each step was the same, and what the screen showed too. Together 972,516 answers. Not every hex was asked after every step, but one in 27, each time others.
- **The sheet:** drawn by a processor instead of a graphics chip, a picture took 74 to 86 ms with the sheet and 35 to 37 without. A graphics chip divides its time differently, so this only shows that it isn't free.

**Dropped:** soften the areas once, when they change, and draw them at two or four times the size. It isn't the same picture: the corners of the edge get rounder. At night you can see that, by day hardly. It would bring 29 samples for each pixel to about 5, so it is worth another look if moving the view isn't steady on the tablet.

**Consequences:**
- Whatever the rules look at must be in `Mission.to_dict()`, or an old answer can stay. Tests check it for every field.
- At night the light of the lamps is always shown, so there the sheet is always drawn.
- The two fonts take 0.8 MB in the game instead of 45 kB, before packing.

## ADR-108: The enemy writes a report too

**Status:** Proposed

**Context:** after a mission you know what you did, but not how it looked from the other side, and sometimes not even what brought the alarm (#257). The diary (ADR-092) can't say that, because it only knows what you saw.

**Decision:**
- `Hearsay` notes in the mission why a group notices something, whom they saw, and from how many places it was loud. It hangs in the rules at the places where a group notices, calls, reports or is missed. No rule reads it, and it gives nothing away before the mission is over. A test plays two missions with and without it, and looks in the code for anyone who reads it.
- **The officer knows what was called in, reported, or told by who still lives.** What a man noticed and took to his grave isn't in it.
- The campaign keeps the facts, not the sentences, as the diary does. `ReportWords` makes those from `data/report.json`, so better words also reach old pages. Which variant it is follows from the seed and the page.
- **How many you were** is a sum in that file: places that were loud, faces, and men lost. In the design, section 9.
- The first cause is what made him sure who called, or else the first sign. A cause without words becomes "something", so a new noise breaks nothing. There are words for geese and for an accident already.
- When nobody can be blamed, the job has another reason, and men who are gone went home. As soon as one of yours stayed there, they know that somebody was.
- One of yours who fell or was left always gets a line. When both happened, it takes the place of how many you were.
- **It names only places of yours, or where one of theirs lay.** So not "our man by the crops saw one of them", as the idea had it, but "one of our men saw somebody by the inn": missions are replayed, and where he stood would be worth knowing.
- It does say how many men they lost, also those who fell where you didn't look.
- A page of its own, because the result page is full in larger text. The typed letter is Courier Prime (OFL), 18 kB.
- Not in the trials, which have another result page.

**Five of them,** as the written ways give them:
- *Halden, quiet:* "The bridge at Halden is gone. Our engineers blame the spring water. There was no warning at all. Three of our men are missing, who had all asked for leave."
- *Sorrel, quiet, in the rain:* "The ring is closed, and nobody has come through it. One of our men heard a stone fall. Stones do that. Two of our men are missing, who had all asked for leave." 
- *Wendrel, second set, quiet:* "The maps at Wendrel are missing. Each of the colonels thinks that another one has them. We don't suspect anybody. Two of our men are away, but it is spring, and they are farmers."
- *Corvane, in the open:* "The shells at Corvane are gone, and so are most windows in the village. All was quiet until somebody fired in the bushes. There were a hundred of them, as fewer men can't make so much noise. One of them fell, and there was a short service."
- *Orrin, pairs:* "Two prisoners are missing at the ferry. They have not signed out. We have seen no enemy here, so there was none. No further action is needed."

**Measured** on the 113 written ways through the ten missions: they thought of nobody in 20, one or two in 7, about five in 2, ten in 6, twenty in 22, forty in 31 and a hundred in 12. In the rest there was no room for it. Most of these ways are fights played by the simple commander. In six of them the record took 0.5 to 1.3 kB of a saved mission of 12 to 19 kB, and what the campaign keeps is 150 bytes for each mission.

**Not tested:** whether anyone reads it after the second mission. Not played on a tablet. Loud missions differ less from each other than quiet ones: a shot, a number, their dead.

**Drop it if** Lars skips it after the second mission.

**Consequences:** a saved mission has one field more, `hearsay`, and an entry of the history too, `theirs`. Older saves can still be read, so `Mission.VERSION` stays. A mission that was under way gets no report. A new way to notice you should say why, with one line in the rules.
## ADR-103: Music that follows the lamp

**Status:** Proposed. Nobody has heard it yet, Lars judges it on the tablet

**Context:** the mission has wind and single sounds, and no music. The change from quiet to alarm was one drum (#252).

**Decision:**
- Three layers of 60 seconds, in the same key and tempo, that go round together. *Quiet* has the first, *suspicious* the first two, the *alarm* all three with the first two softer.
- **It only knows the state of the lamp on the screen**, as `lamp_now` in the playback. So it changes with the lamp, and not when the rules already know. A mission without an alarm keeps the quiet layer, also when someone has a **?** or **!**.
- Silent with the wind before a shot. After a silent takedown, knock-out, knife or pull it stays silent for 6 seconds once you are in control, and takes 5 to return. An alarm ends that silence, because then it is no reward any more.
- **Made by a script**, `tools/music.py`: bowed and plucked strings and a soft drum from sums of tones, no recording. It writes every note round the end into the beginning, so there is no seam, and it makes the same files each time.
- *Music* in the *Settings*, beside how loud. On at first. When it is off, or all sound is, it doesn't play at all.
- One player with an `AudioStreamSynchronized`, so the layers can't drift apart. Its own step sleeps when nothing fades.

**Measured**, not heard:
- 1.0 MB for the three. No clipping: all layers together peak at -2 dB before the music is turned down by 19. No direct current.
- 99% of the energy is under 400 Hz in the quiet layer, and about 95% in the other two. Above 1,000 Hz there is almost nothing, and that is where a footstep and the crack of a gun are clear.
- The loudest 100 ms, weighed as an ear does: quiet -47 dB, suspicious -44, alarm -44. The wind is -46, a footstep -39, the drum -29, rifles -24.
- What Godot itself mixed in 2.5 minutes, written to a file: no click at the seam, at a change of layer or at a silence.
- With music, a mission that waits is still not drawn again: the tour checks it.

**Not tested:** how it sounds, and whether 60 seconds bore in a mission of 20 minutes. The lowest tones are under what a tablet plays, so there it will be thinner than on headphones. What decoding costs in battery.

**Drop it if** Lars turns it off within a mission.

**Consequences:** a new state of the lamp needs a line in `MissionMusic.MIX`. How loud it is, is one number there, `LOUD`.
## ADR-106: Hold them

**Status:** Proposed

**Context:** after a loud job, getting away in the alarm can cost more men than the job did, and the only choice is to run or to fight (#255). Lars picked the idea.

**Decision:**
- Once the job is done, in the alarm, one who still stands can stay behind. It is his action, also when he is pinned. Everyone else who is still in it is home at once, also who is down, wounded as always. The mission is won.
- He is missing by the rule of ADR-082. Lost for good when somebody was missing before in this campaign, when no road from here goes to a mission with a place for him, or when the campaign ends. Also when he isn't one of the task force: who joined or was freed in this mission.
- **The rules of the mission don't know which.** The screen asks `Campaign.if_he_holds()`, which plays a copy to the end and looks at the page after it. So the preview can't say something else than what happens. It takes about 1 ms.
- It isn't offered to the last of who was freed for the job, because then the job was for nothing.
- He doesn't fall: he gets no `out`, and the diary, the result and his page have words of their own for him. The diary begins with it.
- Hold for half a second, as everything that can't be made good. The tag names who gets home and what becomes of him.
- It takes the sixth place in the bar from *Knock out* and *Use*, and gives it to *Leave* and *Set off*. Then it is a button on the map at his feet: leaving yourself is mostly better than staying.

**Measured** with `tools/hold.gd`: the written loud ways of the nine missions from Halden on, all 20 sets of routes, 12 seeds each, finished by the simple commander. He never holds. What he still lost after the first turn in which somebody could have, against the one man it costs:

| At that turn | Games | Lost after it, on average | Nobody | One | More |
| --- | --- | --- | --- | --- | --- |
| Nobody is down | 258 | 0.34 | 190 | 51 | 17 |
| Somebody is down | 73 | 1.21 | 18 | 30 | 25 |
| All | 331 of 480 | 0.53 | 208 (63%) | 81 (24%) | 42 (13%) |

- So it is neither always right nor never. By the count of men alone it is wrong in 63% of the games and saves somebody in 13%, and with a friend down in 34%.
- It depends on the mission: at Keldrow against the first set of routes more than one was lost in 16 of 24 games. At Halden mostly nobody.
- The table counts every man as one. The first who is missing can come back, so he costs less than one.
- The commander is simple, and a person gets away with fewer losses, so for a person it may be worth less.

**Not tested:** whether anybody does it. Not played by hand through a whole mission or on a tablet. No campaigns were played with it, so not what it does to how many are won. The turn itself was the first possible, not the best.

**Drop it if** it is always the best way out, or nobody ever does it.

**Consequences:** a mission saves `holder`, and older saves have none. `missing` has `stayed` when he held. The way out of ADR-076 can now be bought off, once cheaply and then for good. In loud campaigns somebody is missing in 39 to 49% already (ADR-082), so there the cheap time is often gone. The simple commander doesn't know it.
## ADR-109: Hold a place to see who watches it

**Status:** Proposed

**Context:** what is dangerous about a place could only be asked with a soldier who can go there this turn. The place where you want to be in two turns couldn't be asked about at all (#251).

**Decision:**
- `Mission.danger(hex, id)` (class `Danger`) says who of the enemies you know sees, notices, hears or smells somebody there, and who can shoot at him. It has no rule of its own: `Senses`, `Nose` and `Plans.threats` answer, as for a preview. It draws no number, and nothing in it depends on an enemy you don't know (ADR-006).
- It is about somebody who has just **walked** there. So it is the worst case: who sneaks isn't heard, and is hidden in crops. Who already is on that hex is asked as he is now, or a man who lies still behind a hedge would be called seen.
- One finger, still for 0.4 s, on any hex. It stays until the next tap or button.
- **Holding puts the preview away.** Then the next tap can't carry out something that isn't on the screen any more, and there is no second state to keep. What it costs is one tap, to show the preview again.
- The next tap does its normal thing, but beside everything it only puts this away. Otherwise who reads and then taps the grass loses the soldier he had chosen.
- A tap is still at most 0.45 s, but a finger that was held for 0.4 s is no tap any more. While something plays holding does nothing, so there the 0.45 s stay as they were.
- The time counts at most 0.05 s for each frame, so a slow frame doesn't make a hold of a quick tap.
- One hint, once ever: from the second turn, for who has had the first three. It goes by doing it, or by a tap, as the other news.
- No new sign in *Menu > Symbols*. The eyes, the ear, the paw and the cross-hair were there already.

**Measured** on a computer without a screen, *not the tablet*: the answer for each hex of four missions as they begin takes 0.13 to 0.15 ms in the middle, and 12 ms at most, once. On all hexes of a test level that a man can walk to, it says the same as the preview of that walk.

**Not tested:** not on a tablet. Whether 0.4 s is right, whether a finger that rests before it drags shows it by mistake, and whether anybody finds it. It says nothing about the enemy's next turn: a round that comes by isn't in it, only the ghosts on the map show that.

**Drop it if** Lars never uses it after the first mission.

**Consequences:** `LevelView` asks its owner through `on_hold` whether it does something with a held finger. The tour has a part `watch`. In a crowded place the lines cross, the notes don't.
## ADR-104: Geese that cackle

**Status:** Proposed

**Context:** the bell and the lamps are things a village does for you. Nothing in it is in anybody's way. Geese guard a yard better than a dog, and they don't care whose side you are on.

**Decision:**
- A flock is mission data, `geese`, the same in every set. The level gets it as a hex where nobody can stand, so the drawn levels stay as they are. `Geese` in `game/sim/` has the rules, the numbers are `geese` in `units.json`.
- Who walks sets it off from 2 hexes, who sneaks from 1. What lands does from 1. A wall of a house keeps it out, as with the nose of a dog.
- **The enemy hears a stone of 9 hexes** from where the flock is: the same **?**, the same look, the same old hand who only turns. So it never gives away who came by, and what the game knows of stones needed no second rule. In the alarm nobody cares, as with the bell.
- Then it is quiet for 2 turns of both sides. Without that a flock would be a bell that never stops.
- **Theirs set it off too.** Their friends don't mind, and you are told that the geese cackled, but not who did it, also when you see nobody. After that the flock is quiet for you as well, so waiting for a patrol is a way past it.
- A stone or smoke among them makes one noise, that of the flock, and not two: a second one would make a man who already searches *know*. That is why the reach has to stay over that of a stone by at least 1. A grenade sets them off as well, but nobody hears geese above a bang.
- Rain and fog change nothing, because geese have eyes. An engine near by drowns them, as it does any noise of 2.
- Who saw or heard the man himself goes to him, not to the geese.
- A way goes round a flock that is awake, but only at the same pace, and never through red it would not have gone through.
- One picture of the whole flock for each of its poses, by day only, 26 KB. It moves only while it cackles.

**Where:** the yard of Wendrel, before the south door of the hall, and the grass beside the lane at Ostrel. Every hex of both places was tried against all written ways, also those for a habit. The first choice at Wendrel, one hex further north, closed the way of an unseen man in the second set.

**Measured,** the noise alone, on turns 2, 4, 6 and 8 in both sets, with none of yours near:

| | The geese | A stone on the same hex | The best stone within 12 hexes of the job |
| --- | --- | --- | --- |
| Wendrel, who comes to look | 4 to 6 men | 1 to 4 | 4 to 6 |
| Wendrel, for how many turns somebody looks | 3 or 4 | At most 1 | 3 to 5 |
| Ostrel, who comes to look | 4, 3 or 4 in the second set | 2, 3 or 4 in the second set | 4 |
| Ostrel, for how many turns | 2, 1 in the second set | 1 | 1 to 4 |

- **It opens no way in.** Someone alone who only sneaks and stays unseen gets to the maps in 8 turns from the west in the first set, and never within 9 turns from the east or in the second. With geese on any of turns 1 to 8 that was never sooner, and with geese on turns 5 to 7 not within 9 turns. At Ostrel it was 5 and 6 turns, and geese made it up to 4 turns later. At Wendrel they come to look right before the door you want.
- **It brings them out.** One written way uses it, `ostrel_geese`: a stone among the geese on turn 3, and four men in the crops shoot who comes. Won 40 of 40 in 7.7 turns, with 0.2 men lost. The same way without geese, with that stone or without it, was won 40 of 40 in 9.0 turns with 0.7 lost.
- **The balance doesn't move,** but this could hardly show it. Both missions and sets, 20 games each, the written quiet way and only fighting, with and without anyone who minds: every number the same. The quiet ways go past them, and who only fights has the alarm on turn 1, when nobody listens to geese. The other written ways of Wendrel lose what they lost, but `wendrel_b_find` three men instead of two, with one seed.

**Not tested:** whether anyone plans with them, or only walks into them. The written ways walk round them or were there first, and the simple commander doesn't know them. Not played on a tablet.

**Drop it if** Lars only ever loads a save because of them, or never notices them.

**Consequences:** a save has one field more, `geese`. A mission that was going on has none. `noise` in a preview can have three entries. A mission by night needs a second picture. `measure.py` has two kinds of paint more, for beaks and for grey wings.
## ADR-105: A load that falls

**Status:** Proposed

**Context:** the environment never kills anybody in this game. ADR-095 left out fuel drums because in most missions nobody comes near a barrel. So this is the other way round: a place of its own on two maps, chosen because somebody does come by ([#254](https://github.com/tislars/project-freedom/issues/254)).

**Decision:**
- A third kind of thing for *Use*: a load with a hex where someone lets it go, and the hexes it hits. The level file says which, so logs that roll over 4 hexes and bricks that drop on 1 are one rule, in `Loads`.
- 6 damage to everyone on foot there, yours too. As much as a storm, so a healthy man falls. It is certain, so what it asks of you is the moment.
- **It looks like an accident.** A **?** for who hears or sees it, never a **!**, and it is no attack. Without that it would be a grenade that you can't take along.
- **The body still gives its sign** when it is found, and he is missed at the report. But who came to look at the noise and finds him there is no wiser. Else every accident would be a **!** one turn later, by the rule that the second thing they notice is one.
- **Who let it go may still move,** as at the bell. They come to the place, and it is near.
- It counts for no habit: neither men taken in silence nor shots. So a mission in which nothing else happened still counts as one where you touched nobody.
- Nothing is opened, and nothing new blocks (ADR-065). What lies there is only to look at, and drawn by the game, so the level has one picture.
- **The logs** are behind the ferry house at Orrin and roll down the lane where the officer walks in the first set, and a patrol in the second. A tree had to move for them. **The hoist** is behind the kiln at Keldrow. In the first set the man with the bread now stops under it, three hexes from where he stopped before.

**Measured:** who is on its hexes when nothing disturbs them, in the first ten turns, and what a scout can do who stands beside it. He was put there, he didn't have to come:

| | Somebody under it | Uses it and stays: unseen 4 turns later | Uses it and goes: turns on which that works |
| --- | --- | --- | --- |
| Orrin, first set | 8 turns, the officer | never | 8 of 8 |
| Orrin, second set | 3 turns | never | 3 of 3 |
| Keldrow, first set | 3 turns | never | 3 of 3 |
| Keldrow, second set | 4 turns | never | **0 of 4** |

One written way for each, 40 seeds, and the same way without it:

| | With | Without |
| --- | --- | --- |
| `orrin_logs`: the officer falls, two turns of waiting, then the fight | 39 won, 1.4 lost | 18 won, 5 lost |
| `keldrow_hoist`: the man with the bread falls, two turns of waiting, then the fight | 33 won, 2.5 lost | 22 won, 4 lost |
| The same at Keldrow, but fighting at once | 36 won, 1.9 lost | 38 won, 1.6 lost |

- **It isn't the only plan, nor the best.** The quiet way of each mission wins 40 of 40 with nobody lost, and doesn't use it.
- **Waiting beside it doesn't pay.** Who stays is found every time. A second man is never under it, as it falls once.
- **At Orrin it is strong,** because it is the officer: without him nobody sends the reserve (ADR-093). With him there on 8 of 10 turns, what it asks is to get there unseen, on a turn when he looks the other way, more than to wait for him.
- **At Keldrow it is worth little by itself.** It takes one man, and one of the reserve leaves the north shed to look. In the second set an automatic search found no way at all to use it and stay unknown.

**What it costs:** Bread's new stop changes the written ways of Keldrow's first set a little. 40 seeds before and after: quiet 40 and 40, ambush 36 and 34, open 37 and 37, lying in wait 10 and 10. The ambush now loses on the seed that its test played, so the test plays another one.

**Not tested:** the simple commander never uses it, so the numbers of the other ways say nothing about it. The search was for one scout alone, on one seed. Nobody has played it.

**Drop it if** players at Orrin always do this and nothing else. Then first give the officer another round, or drop the move after it. If nobody uses the hoist, take it out: it is one line in the level, and the stop of Bread.

**Consequences:** a level can have `logs` and `hoist`, and `problems()` checks that someone can get at them and that people can stand where they fall. A new one asks for a drawing of the level and somebody who comes by in every set, and a test checks that. A soldier saves `crushed`, and older saves can still be read.
## ADR-107: Two who saved each other strike as one

**Status:** Proposed. Not played on a tablet (#256)

**Context:** the campaign remembers wounds, losses and skills, but nothing between two soldiers. *Together* (ADR-090) asks that both stand in place already.

**Decision:**
- Who gets a friend up again, or frees him where he was held, has a bond with him once both are home from that mission. One for each, the first counts, until one of them is lost. `Bonds` keeps it in the campaign.
- Once in a mission the two may go there first and then strike together: `Bond`, with calls of its own beside those of *Together*. The blows are those of *Together*, the ways are ordinary moves.
- **The friend comes even if he has moved already.** Then he gets a second move, the one of *Go!*: as far and as quiet as the first, and never a third. That is what a bond gives, because two who still have their move can also go there by hand and then use *Together*.
- This rule was chosen by the coordinator of the work, after the first form turned out to give nothing new. **It is for Lars to judge.**
- **It is only offered when nobody you know would notice anything** on either way. So what can come in between is only what you couldn't know.
- **When something does,** they don't strike: stopped, found, or a new witness in view. Who hasn't gone yet stays. The actions are left and the once isn't spent, unless the friend had begun a second move: otherwise that would be a free one. Nobody is made to strike alone, because that was not what you chose.
- The friend doesn't go anywhere to throw a knife. He could do it from many places, and there is no telling which one you want.
- No button. It is the tag *Together*, with a footstep.

**Measured** with `tools/bonds.gd`, in the first 8 turns of the 119 written ways, as if any two had a bond.
- **With their own moves,** at the start of a turn: some two could in 52 of 530 turns, in 27 of 119 ways. That can be done by hand too.
- **With a friend who comes once more,** after somebody had his orders: in 26 of 530 turns, in 16 of 119 ways. Only a bond can do this.
- Of all twos in all ways, 116 of 1,146 could at least once in the first way, 67 in the second. So with one bond the second move comes by in about one mission in seventeen.
- Never at the mill and at Halden, most at Orrin (6 of 11 ways) and Brannock (4 of 8). That is about the first way.
- Those ways were written without it. Who looks for it finds it more often.

**Not tested:** how often a bond comes about in a real campaign. The simple commander doesn't strike as one.

**Drop it if** Lars doesn't notice who has a bond, or picks a team only for it.

**Consequences:** a soldier in the campaign saves `bond` and `once`, one in a mission `bond` and `struck`, and a mission `saved`. Older saves go on without a bond, so no version goes up.
