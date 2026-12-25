# Game design

The revamp after v0.8. Lars chose the core (marked **Lars** in section 11). Every number is a starting value to be tuned by playing. Nothing here is built yet: [PLAN.md](PLAN.md) says what comes when. The old game and its design are at tag [`v0.8`](https://github.com/tislars/project-freedom/blob/v0.8/docs/GAME-DESIGN.md).

## 1. The game in short

**You lead a handful of squads behind enemy lines. They don't know you are there. How you change that is up to you.**

Tap a unit, move it, choose what it does and to whom, and see it happen at once. Sneak past, set an ambush, or walk in shooting. Every mission can be done in at least three ways, and you can change your mind halfway.

| | |
| --- | --- |
| Platform | Android tablet, landscape, offline. Reference device: Xiaomi Pad 7 |
| Players | One, against the computer |
| You command | 4 to 6 named units. Three in the first lesson |
| Mission | One map on one screen, one job. 15 to 25 minutes, no turn limit. Aim: 6 to 10 turns for each way |
| Campaign | One. 7 or 8 missions, with the same task force. Can be stopped at any moment |
| Setting | A fictional war with the technology of the 1920s to 1950s |
| Look | A painted relief map with 3D miniatures: muted, serious, readable. Unchanged |

| Game | What we take | What we leave out |
| --- | --- | --- |
| Metal Gear Solid | Sneak or fight, and an alarm that changes the mission instead of ending it | Real time, one hero |
| XCOM | Move and act, chances, veterans you can lose | Bases, research, 95% shots that decide everything |
| Into the Breach | Every action has a visible result, small missions | Full information |
| Commandos | Units with their own tools, that need each other | One right solution |

## 2. Design pillars

When an idea conflicts with a pillar, the idea goes.

1. **Every tap does something you see.** You act, the result is there, and you choose again. Never plan and wait.
2. **You choose how.** At least three ways into every mission, and each can turn into another.
3. **Planning beats luck.** Chance is what you get when you improvise, certainty is what you get when you prepare.
4. **The enemy notices.** Sight, noise and missing men have consequences that you could have seen coming.
5. **Few units, each one different.** You know them by name. Each has something only it can do.
6. **One game.** One campaign, one way to play. No modes.
7. **Made for a tablet.** One finger, nothing needs speed, and what you can do is always on the screen.

## 3. How the game flows

```
Unit      move → act → see the result                       ~10 seconds
Turn      all your units, in any order → the enemy's turn    1-2 minutes
Mission   approach → do the job → get out                    15-25 minutes
Campaign  mission → who is hurt or lost → choose the next team
```

## 4. Your turn

- **Each unit moves once, and does one action.** Units go in any order. A unit that has moved may wait with its action while another goes.
- **No moving after an action.** So nobody shoots and steps back out of sight.
- **There is no undo.** The first tap shows what will happen, the second does it.
- You end up facing the way you moved. Turning is free before the action.
- If a unit comes upon a group you didn't know about, it stops there. It keeps the rest of its move and its action.

**Moving.** The map has hexes of about 100 metres. A **walk** is up to the unit's speed and is heard. A **sneak** is up to half of it, rounded up, and is silent. The distance you tap decides which it is. *Later:* running, farther and louder, instead of an action.

| Terrain | Cover | On foot | Vehicles | Blocks sight |
| --- | --- | --- | --- | --- |
| Open | none | normal | normal | no |
| Road | none | normal | double speed | no |
| Forest | light | normal | half speed | yes |
| Hill | light | half speed | half speed | yes, and sees over lower ground |
| Village | heavy | normal | half speed | yes |
| River | – | only at bridges and fords | only at bridges and fords | no |

## 5. Shooting and fighting

### Will it hit?

Start at **75%** and use what applies. Nothing else counts: not range, weather or experience.

| | |
| --- | --- |
| Target in light cover, from its front | −15 |
| Target in heavy cover, from its front | −30 |
| Target is pinned | +25 |
| The shooter is pinned | −50 |
| **The shooter is hidden** | **always 100%, and the target is pinned** |

Never below 5 or above 100. So: front on a village 45%, side 75%, **side on a pinned unit 100%**.

- **Front and side.** A unit's front is three hex sides. From the other three, cover doesn't count.
- **A unit that is shot at turns to the shooter,** unless it is pinned. One unit draws its eye, the other gets the side.
- The enemy follows the same table, but gets no bonus for being hidden.

### Damage

- Your units have 10 strength, scouts 8. Ordinary enemies have 6.
- A hit does 3-5, from scouts always 3. **So two hits finish an ordinary enemy.**
- A hurt unit fights as well as a fresh one.

### Pinned

**The only state there is.** A pinned unit moves at most 1 hex, shoots at −50, and can't turn or watch. It lasts until the end of the first turn of its own side that it *began* pinned. A second pin adds nothing.

### Down

- One of your units at 0 strength is **down** for two of your turns. Nobody shoots at it.
- A friend next to it can **rescue** it: it is back with 3 strength and can act next turn.
- **Too late means gone for good. So does going down twice in one mission,** and being down when the mission ends.
- An enemy at 0 is out, and leaves a body.

## 6. Units and actions

Everyone on foot can:

| Action | Rule | Noise |
| --- | --- | --- |
| **Shoot** | One enemy you choose, in range and in view | 3 |
| **Distract** | Throw a stone up to 3 hexes. Whoever hears it turns to it, and comes to look | 2, where it lands |
| **Rescue** | A friend who is down next to you | 0 |

And what only they can do:

| Unit | Speed | Range | Action | Rule | Noise |
| --- | --- | --- | --- | --- | --- |
| **Rifles** finish it | 3 | 3 | **Storm** | Always 6 on an enemy on foot next to you, but only if it is pinned or you are hidden. If it falls, you stand on its hex | 2 |
| | | | **Grenades**, 2 per mission | Always 3 within 2 hexes. Cover doesn't help | 3 |
| **Machine gun** holds them down | 2 | 4 | **Suppress** | Pins the target and enemies on foot next to it, without damage. Only if the gun didn't move | 3 |
| | | | **Fire lane** | Three hexes in a row within 4. Until your next turn, every enemy on foot that enters one is pinned and stops | 0, then 3 |
| **Scouts** know and strike | 4 | 3 | **Observe** | Shows the whole route, reports and alarm post of an enemy in view, for the rest of the mission | 0 |
| | | | **Takedown** | Always 6 on an enemy on foot next to you, only if you are hidden. Doesn't give you away | 0 |
| **Engineers** make a way | 3 | 2 | **Charge**, 2 per mission | Place it next to you. In a later turn, set it off from anywhere: 8 on that hex, 4 next to it, friends too | 0, blast 3 |
| | | | **Open the way** | Cut wire or bridge a river hex next to you. Ready next turn | 0 or 2 |

*From the second step on.* **Tank** (armour, speed 5, range 4, 4-6): **Overrun**, drive through pinned troops, and **Shield**, cover for friends beside it. **Mortar** (range 3-7): **Smoke** and **Barrage**. Their rules are written when they are built.

Your units have no overwatch: waiting for the enemy to walk into a shot is what we want to leave behind. The fire lane is the one exception, and you choose where it lies.

**Plans for two**

1. **Pin and storm.** The gun suppresses, the rifles take it. No dice.
2. **Pin and side.** The gun pins two neighbours, everyone at their side shoots at 100%.
3. **Stone and knife.** A stone turns the guard, the scouts are already behind him.
4. **Volley.** Everyone hidden: the first shot pins, the second finishes.
5. **Lane and charge.** The lane stops the reserve on the hex where the charge lies.

**Enemies.** They have the same rules, and *Shoot*. During the alarm they also **watch**: one shot at the first of yours that moves in their front.

| Enemy | The puzzle |
| --- | --- |
| **Riflemen** | *When* is he alone and looking away? |
| **Machine gun**, can suppress | Its front is closed. Go round, or pin it first |
| **Anti-tank gun**, later | The road is closed to your tank until someone on foot takes it |
| **Tank**, later | You need its side, or a charge. Or avoid it |

## 7. Stealth and alarm

"Group" is one enemy unit.

### What they see

A group looks to its front. Woods, villages and hills block the view. Behind it, it sees nothing.

| You are… | Dark red, 1-3 hexes | Light red, 4-6 hexes |
| --- | --- | --- |
| in the open | **seen** | noticed |
| moving in cover | noticed | nothing |
| still in cover | nothing, or noticed if right in front of it | nothing |

*Still* means: not moved and not attacked since the start of the enemy's last turn. During the alarm all red is dark.

### What they hear

| Noise | Reach | For example |
| --- | --- | --- |
| 0 | – | Sneaking, observing, a takedown |
| 1 | 2 hexes | Walking |
| 2 | 5 hexes | A storm, a stone, building, an engine |
| 3 | 10 hexes | Shots and explosions |

Noise counts from the hex where the unit stands after its action, or where the stone or charge is.

### Hidden

> A unit is hidden if it isn't **exposed** and stands in nobody's red. It becomes exposed when a group sees it or when it attacks. It stops being exposed at the end of an enemy turn in which it was in nobody's red.

- It is counted **per unit**. When Harker fires, Vale is still hidden.
- *Attacks* are Shoot, Storm, Grenades, Suppress and a fire lane that goes off. The other actions aren't.
- Behind a guard's back you are hidden, also on open ground.

### ? and !

- **?** *Something is there.* From light red, from moving in cover in dark red, or from noise 1 or 2. The group turns to it at once, walks there in its own turn, looks around, and goes back. The second time it notices something, in a later round, it becomes a **!**.
- **!** *He knows.* From seeing you, from noise 3, from being attacked, or from seeing a friend fall. **He calls at the start of the enemy's turn.** Until then you can still take him out.
- A group that finds you in its own turn doesn't shoot until its next one. During the alarm that grace is gone.
- Groups don't know what another one noticed until somebody calls.

### Missing men

This is what stops you from waiting in a wood and taking them one by one.

- **All groups report every 4 turns.** The screen shows how many turns are left once you have seen a report or observed a group.
- **Each group that is gone gives one sign:** when it misses its report, or when its body is found. Whichever comes first.
- **One sign: suspicious.** The reserve goes to look where the lost group last reported.
- **Two signs, or a call: alarm.**

*Example.* You take a patrol on turn 2. On turn 4 it doesn't report, and two men come looking. If you take them too, two more reports are missing on turn 8, and that is the alarm. By turn 11 fresh troops stand at the objective. You have won four small fights, and the real one has become harder.

### Quiet, suspicious, alarm

| | What the enemy does |
| --- | --- |
| **Quiet** | Guards stand, patrols walk, the reserve waits |
| **Suspicious** | The reserve searches. The rest carry on |
| **Alarm** | Guards stay, patrols go to their alarm posts, the reserve attacks the place where you were last seen or heard, and reinforcements come by road in 3 turns |

- Only the reserve ever attacks you. Reinforcements go to the objective. So waiting at the edge of the map brings you nothing.
- After 3 turns in which nobody sees or hears you, the alarm drops to suspicious. It never becomes quiet again, and all stay at their posts. Losses until then are known and count no more.
- *Later:* a second and last wave, if the alarm lasts or sounds again.

**The alarm is a change of play, not a failure.** It closes the quiet way. But patrols leave the outer map, the reserve leaves its place, noise no longer costs anything, and you have three turns before the lorries come. It never lowers a reward.

### What the enemy knows, and what you know

- Each group acts only on what it saw and heard itself, and on what was called in.
- You see a faint ghost of where each seen group will be after its next turn, if nothing disturbs it. *Observe* shows the whole route.
- A preview only knows the groups you know. It then says "if unseen". That is the one case in which *sure* can turn out not to be.

### The enemy's turn

In this order: is the alarm still on · calls · reports · reinforcements arrive · each group turns, moves and shoots, the reserve first. A group that fights does the first of these that fits:

1. Pinned in the open: crawl to cover.
2. Under fire it can't answer: get out of it.
3. A shot of 45% or more: take the best one.
4. The reserve: move, through cover, to where it has one.
5. Otherwise: stay in cover and watch.

## 8. Missions

**Reach a place, do a job, get out.**

| Job | In one sentence |
| --- | --- |
| **Blow up** | Work next to the target and hold there for one enemy turn. Then any unit can set it off |
| **Take** | End your turn on the place, and still stand there at the start of your next |
| **Free** | As *Take*. The unit held there is then yours, and has to get out too |
| **Break out** | Get a number of units over the marked edge |

- **Anyone on foot can do the job.** Engineers place the big charge in one action, others need two turns. It doesn't use up their own charges.
- **Slip away.** Once the job is done, every unit that is hidden at the end of the enemy's turn is home. The others break contact first, or walk off the map.
- **Leaving is always possible** over a marked edge, for the rest of the mission. If everyone leaves and the job isn't done, the mission has failed.
- **Who stays behind is lost.** So the last question is often: go back for Corin, or not?

### Rules for a mission map

Each is a test on the data.

1. Three ways in that each work, played out by a script: quiet, ambush, open.
2. On no way more than one turn in a row without a useful action. The first choice comes on turn 1 or 2.
3. At most 9 groups at the start, and at most 3 within 3 hexes of the objective.
4. A lone group is seen by another for most of its route, so a quiet kill needs timing.
5. The two of the reserve stand and walk 2 hexes apart, so one burst doesn't pin both. Neighbours are a puzzle we place on purpose.
6. A script that only waits and takes loners does worse than all three ways.
7. At most one scout unit of yours, until tested.

The first full mission is [Halden bridge](missions/halden.md).

## 9. The campaign: *The long way home*

> This spring they crossed the river. In one night the front moved sixty kilometres, and passed over your heads. You are six squads behind their lines, with a radio that works on dry days. Every bridge, depot and gun you take away on your way home makes the road shorter for the army that must come back.

```
1 Millbrook ── 2 Halden ──won──> 3A Ostrel ──┬──> 4 Orrin ──> 7 Brannock
                   └────failed──> 3B Sorrel ─┘
```

This is the first version: six missions made, five played. Later, four more come between Orrin and Brannock.

| Mission | Job |
| --- | --- |
| **1 The mill** (Millbrook) | A short lesson: three units, three groups. Take the mill |
| **2 Halden bridge** | Blow up the bridge |
| **3A Two villages** (Ostrel) | Take the orders, in one of two villages. Observe a runner to learn which |
| **3B The gap** (Sorrel) | Break out with three units. More patrols, because they are looking for you |
| **4 The ferry** (Orrin) | Free a tank crew. The tank is yours after this |
| **7 The road home** (Brannock) | Blow up the guns that close the road |

- **A failed mission changes the road.** The way on is harder, but there is a lost squad on it that can join you.
- **Your task force** starts with six and has at most eight. For each mission you choose who comes.
- **Strength is full again** before each mission. A unit that was down is wounded: it rests one mission, or comes along at half strength.
- **Veterans.** After two missions a unit chooses one of two skills, for good. A skill is something new to do, never a better chance. Kills count for nothing.
- **Replacements.** Command can send four green units in the whole campaign. They fight as well as anyone, but have no skill and no history.
- **It ends badly** only with fewer than three units and no replacements left.
- **Play another way.** A finished mission can be played again with the units you had then, against other routes. It changes nothing in the campaign.

Names of countries are chosen before phase E, and checked against real places.

## 10. On the screen

See [INTERFACE.md](INTERFACE.md). In short:

- **First tap shows, second tap does.** For everything that can't be undone.
- **Every enemy you can hit shows its chance as soon as you select a unit.** You never look for a target mode.
- **The answer is where your finger is:** chance, damage, noise and who can shoot back, on the map.
- **You are in control again within 3 seconds** after your own action, and within 10 after *End turn*. One tap makes it faster.

## 11. Decided, and still open

| Decided by **Lars** | |
| --- | --- |
| Turns | Act and see at once |
| Force | A small task force of named units |
| Approach | Your choice in every mission, may change midway |
| Modes | One campaign of missions, the rest goes |
| Turn limit | None. The enemy notices what is missing |
| Attacks | Hit chances, but good planning is certain |
| Mistakes | No undo, and lost is lost. At 0 strength there are two turns to save a unit |
| Failure | Changes the road |

Chosen for him, to judge in the first playable:

1. A unit that has moved may wait with its action. Or must it finish first?
2. Everything takes a second tap. Safe, or slow?
3. Sneaking is 2 hexes for most and 1 for the machine gun. Careful, or dull?
4. Scouts go on foot, with their old miniature for now.
5. No overwatch for your units.
6. *Slip away* instead of walking back. (First full mission.)

**What we don't know yet.** The numbers come from a simple combat simulation without sight, alarm or noise (ADR-059 in [DECISIONS.md](DECISIONS.md)). In it an attack from hiding takes 2-3 turns and loses almost nobody, and a frontal one takes 5-6, which is longer than we want. That waiting doesn't pay follows from a rough model. Tank, mortar and engineers haven't been simulated. None of it shows that the game is fun: the gates do.

## 12. What goes

**Modes:** the long front, choose your force, supply battles, large maps, separate battles.

**Rules:** secret plans, six beats, signals, the stopwatch, the forecast, command points, planes, codewords, the satchel, telegrams, enemy characters and the file on you, suppression points, broken, cut off, surrender, prisoners, empty guns, riding on tanks, specialists, digging in, fixed damage, automatic targets.

**Not coming back without a new decision:** building bases, production, research, card decks, online play, faked reports, disguises, rewards for playing unseen.

*Weather, night and smoke* return when missions need them. The pictures stay.
