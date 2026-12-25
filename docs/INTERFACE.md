# In the hand

How the new game is controlled and what it shows. The rules are in [GAME-DESIGN.md](GAME-DESIGN.md). Sizes are for our 1600 × 1068 screen: a button is at least 62 units (9 mm), a hex is 65 wide.

**Why this comes first.** Lars never found that he could choose a target. It was a tap on an enemy that looked the same with or without it. Now the chance itself is the invitation.

## 1. Tap by tap

| Tap | You see |
| --- | --- |
| **Your unit** or its portrait | Its reach. A tag with chance and damage on **every enemy it can shoot from here**. Its actions in the bar, with *Shoot* already chosen |
| **A hex in reach** | A pale ghost there, the path, and what it costs: who will see or hear it, and which known enemies can shoot at that hex, with their chance. The tags now show your chances **from there** |
| **The ghost again** | It moves, and stays selected |
| **An enemy with a tag** | The tag grows: chance, damage, one reason, noise |
| **The same enemy again** | It happens |
| **Another action** | Only its targets light up. With one target, that one is shown at once |
| Anywhere else | The preview goes. Nothing has happened |

- **Counting:** move 3 taps, shoot 3, move and shoot 5, special action 3 or 4.
- **Trying places is planning.** Tap five places and see where 45% becomes 75% or *Sure*. This replaces the forecast.
- **The distance sets the pace.** The near band sneaks, the far band walks. No buttons for it.
- The game picks a path: first one that no known group sees, then the shortest. Dragging draws your own, and never does anything by itself.
- **Turning:** tap the selected unit again and choose one of six large wedges.

**Against mis-taps**

- The second tap counts only 0.3 s after the first. A quick double tap only shows.
- A second tap on another enemy becomes a new preview, never a shot.
- A tap while something plays only makes it faster.
- Hitting your own men, or leaving someone who is down, asks to hold for half a second.
- *End turn* first says who can still act.

## 2. The tag

```
+--------------------------+
| 75%   3-5         FIRE   |
| from the side            |
| )))  heard by 2 groups   |
+--------------------------+
```

- Small on every target, large after the first tap. The large one is itself a button.
- **100% is the word SURE,** in a filled tag with a double edge. It is the prize for a good plan.
- **One reason, never the sum:** "heavy cover, from the front", "side + pinned", "hidden".
- The strength of the target shows what it will surely lose and what it may lose.
- If a place is only sure while nobody unknown sees you: "if unseen".
- An enemy you can't hit has no tag. A tap says why: "4 away, range 3".

## 3. The bar

- **One line of text** about what is selected. Never two.
- **Portraits:** face, name, strength, state. Names have at most 8 letters.
- **At most 6 actions,** always in the same place. One that can't be used says why in two words, "not pinned". A tap on it says what to do about it: *"Storm needs a pinned enemy. Brandt can pin him."*
- ***End turn*,** and later *Ahead*: turns run by themselves while it is quiet, until something changes.

## 4. The map answers one question at a time

| When | On the map |
| --- | --- |
| Nothing selected | The red of all seen groups as one soft layer, and ghosts of where they will be |
| A unit selected | Only the red in and near its reach |
| A move shown | The path, an eye on each step in red, the noise ring, an ear at each *known* group that hears it |
| An attack shown | The aim line, the tag, the ring and the ears |
| An enemy tapped | Its red and its route, if you know it |
| *Eye* on | Everything, to study |

| Thing | Look |
| --- | --- |
| Sees you | **Hatched** red |
| Notices you | **Dotted** red |
| Your hidden unit | A closed eye on its base |
| Route | A pencil line, one dot per turn |
| **?** and **!** | Hand-drawn above the head, never covered |
| Where they think you are | One pale flag |

The red is painted in the style of the map, under trees, houses and units. Colour never stands alone.

**The lamp**, top left, is the only panel over the map: *Quiet, Report in 3, Signs 0 of 2*. In the alarm: *Reinforcements in 2 turns, Unseen 1 of 3*.

## 5. After an attack

The result is already known and saved. The picture tells it: **aim, shot, hit, meaning, consequence.**

| Second | Picture | Sound |
| --- | --- | --- |
| 0.0-0.3 | The tag snaps shut, the view glides in a little | Wind drops |
| 0.3-0.6 | The shooter turns. **A short breath with nothing** | Bolt, then silence |
| 0.6 | Flash and tracers | The weapon |
| 0.8 | **Hit:** the base jolts, strength falls off one by one. **Miss:** the wall behind splinters, "Missed" | Thud, or ricochet |
| 1.2 | It turns to you, ducks, or falls | |
| 1.6-2.2 | The noise ring runs over the map, and each group it reaches gets its **?** or **!** | A tone for each |
| 2.2 | You are in control | Wind returns |

- **A sure shot has no breath.** It goes at once, and feels like mastery.
- **A silent takedown is the opposite:** close, one thud, and only wind. No ring. The silence is the reward.
- **A miss is honest.** The tag comes back for a second with the chance it had.
- No screen shake, no slow motion, no blood.

**The enemy's turn.** Undisturbed groups all walk at once, in 1.5 s. Then the news, one at a time. A shot at you shows its chance. Afterwards a line for each shot and footprints stay until your first action, so you can skip and miss nothing.

## 6. The screen

```
================================================================================================
|+--------------------------------------+                                   +-----++----------+|
|| (o) QUIET   Report in 3   Signs 0/2  |                                   | Eye ||   Menu   ||
|| Blow up the bridge, then get out     |                                   +-----++----------+|
|+--------------------------------------+                                                      |
|                      +------------------------+                                              |
|                      | TAKEDOWN   SURE   6    |                                              |
|                      | Heard by nobody        |                                              |
|            ^ ^ ^ ^ ^ +------------------------+                                              |
|           ^ ^   [SC]z {RI}>xxx....  - o - - o - - o   its route, a dot per turn              |
|            ^    Corin      xxx...                                                            |
|             ^ ^ ^ ^ ^                                                                        |
|                                                               ..xx<{RI}  [] []               |
|        [MG]z              ^  [RI]z  ^                                    [] []  {MG}>xx..    |
|        Brandt             ^  Harker ^                                                        |
|----------------------------------------------------------------------------------------------|
|  Corin is hidden and next to him: a sure takedown, and silent. Tap him again to do it.       |
| [CORIN][Harker][Brandt][Marek]    [Observe][TAKEDOWN][Distract][Shoot][      ]    [End turn]  |
|  ######  ######  ######  ######      can      SURE      can     SURE                3 left    |
================================================================================================
```

`z` hidden, `x` hatched red, `.` dotted red, `>` the side it faces. In the alarm the buttons and their places stay the same. What differs is the lamp, the flag, the road of the reinforcements, the light and the sound.

## 7. Around the mission

- **Home:** *Continue*, *Campaign*, *Settings*. On the first start only *Begin*, straight into the first mission.
- **Briefing:** one page. The map, the job in one sentence, three ways in as arrows with three words each, your units, *Start*.
- **End:** what changed on the road, who is hurt, lost or marked. No statistics.
- **In a mission:** *Settings*, *Break off* (counts as failed), *Leave* (it is saved). **No start again:** that would undo a loss.
- **Teaching:** at most one hint at a time, at most 10 words, at a place on the map, gone by doing it. No page to read.

## 8. Tests in the tour

- Every action takes the number of taps in section 1.
- One tap, or two within 0.3 s, never changes the mission.
- The number on the tag is the number the rules use. An unknown group changes nothing in a preview.
- In control again within 3 s after an action, and within 10 s after *End turn*.
- No tag covers a unit, a **?** or a **!**.
- The pictures can also be read in grey.
