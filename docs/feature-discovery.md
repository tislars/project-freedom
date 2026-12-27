# Feature discovery

Updated after the first answers of Lars. Research on commit `4ce5fc3` (v0.12, 26 December 2026). No game code was changed, and neither the game nor its tests were run. Open issues on GitHub couldn't be read, so an idea here may already be in one.

## Summary

- The core is strong: act and see at once, honest previews, an alarm that changes the mission instead of ending it. **Keep it turn-based.**
- The weak spot is **the second campaign**. The road, the six soldiers and the maps are the same, with two sets of routes per mission.
- **Winning shows you less.** Who wins everything sees 7 of the 10 missions, and never meets Lena, Ivo or Edda.
- **Quiet has no price.** In the scripted campaigns it wins 100% and loses nobody. Open wins 55%.
- **Lars confirms it:** sneaking felt safe, because you can walk away before a guard gets close.
- **What you achieve hardly matters later.** A mission changes which one comes next, never what it is like.
- Signature idea: **the country remembers what you broke, and the enemy remembers how you did it.**
- Build first: *He keeps looking*, *Every result echoes*, *They learn*.
- Before any of it: play v0.12 on the tablet. No gate is closed yet, and `PLAN.md` says not to rescue a failed gate with features.

## 1. What is there

### Core loop

| Level | Today |
| --- | --- |
| Turn | Tap a soldier, see chances and risks, tap again, see it happen. Then the enemy's turn |
| Mission | Approach, do the job, slip away. 15 to 25 minutes |
| Campaign | Wounds, rest or march, one skill per veteran, six replacements, one soldier who can be missing |

### Systems

| System | Where | State |
| --- | --- | --- |
| Rules, previews, events | `game/sim/mission/` (`mission.gd`, `plans.gd`, `deeds.gd`) | Solid, deterministic and tested |
| Sight, noise, hiding | `senses.gd`, `notice.gd` | Solid. The best part of the game |
| Reports, alarm, house search | `alarm.gd`, `sweep.gd` | Solid |
| Enemy behaviour | `guards.gd` | Fixed priorities. Good, but the same in mission 7 as in mission 2 |
| Enemy types | `data/units.json` | Rifleman, machine gunner, one tank, and the old hand as a variant |
| Mission setup | `setup.gd`, `data/missions/` | Two sets of routes. One or two starts |
| Campaign | `campaign.gd`, `data/campaign.json` | Works. A finished mission has no effect on a later one, except through the road and your soldiers |
| Balance by script | `game/tools/balance.gd`, `commander.gd` | Rare for a project this size, and very useful here |

### Easy to extend

- **Mission data.** `Setup.fill()` takes any number of `sets`, and `Campaign.begin()` already changes a mission before it starts, for rest and for who is held.
- **Skills.** A new one is data, a preview and a deed (ADR-066).
- **Things that block sight for a while.** `Mission.sees()` already asks the tank, which moves.

### What will get in the way

- **The bar is full.** With a skill, the rifleman, gunner and engineer each have six actions, which is the maximum. A new verb must be a skill, replace one, or appear only where it can be used, like *Leave*.
- **New people cost pictures.** Each enemy needs drawn frames and memory. The old hand has only 7 poses, and still takes 3.6 MB in memory.
- **`mission_screen.gd` is 1,683 lines.** Split it before adding a second kind of interaction.
- **Levels only ever open** (ADR-065). Barricades and rubble would need another approach.
- **At most 9 groups at the start** (map rule 3). So new enemies must take someone's place.

### Why a player would stop

Assumptions from the design and the data, not from watching a player.

1. **The second campaign feels known.** Same soldiers, same order, same maps.
2. **Being good becomes routine.** The quiet way costs nothing, so there is no reason to try another.
3. **The missions don't add up.** The story says that every bridge makes the road shorter. The rules don't.

## 2. Direction

**Player fantasy:** *You are the six they can't find, and every place you leave makes the next one different.*

The seven pillars stay. I would add one test for new features: **does it change a decision in the tenth mission, not only the first?**

**Time.** The question was open in the prompt, but the repository has answered it.

| Option | Fits | Verdict |
| --- | --- | --- |
| **Turn-based, act and see** | Touch, battery, tests, previews | **Keep** |
| Real-time | Commandos and Hitman | Needs speed, against pillar 7. Rebuilds everything |
| Real-time with pause | Desperados III | Same, plus a planning layer |
| Plan together, then watch | The game up to v0.8 | Dropped in ADR-058, because no order had its own result |

One thing from real-time is worth having: two people acting in the same moment. That is feature 2.

## 3. What other games teach

| Game | Lesson | Here |
| --- | --- | --- |
| [Invisible, Inc.](https://gamedeveloper.com/design/game-design-deep-dive-alarm-systems-in-klei-s-i-invisible-inc-i-) | Its first alarm had 20 to 30 steps and felt random. Few, predictable steps worked | Every change is named before the mission starts |
| [Metal Gear Solid V](https://en.wikipedia.com/wiki/The_Phantom_Pain) | Enemies equip themselves against the tactics you use most | *They learn*, with one change at a time |
| [Hitman: Freelancer](https://store.epicgames.com/news/hitman-world-of-assassination-redefines-the-hit-game?lang=da) | Known levels stay fresh when the targets change | More routes and other days on the same maps |
| [The same, by a player](https://www.giantbomb.com/profile/atheistpreacher/blog/some-early-thoughts-on-hitmans-new-freelancer-mode/268948/) | Optional goals that pay more than the mission stop being optional | *Loose ends* give one small thing |
| [Desperados III](https://wikiwand.com/en/Desperados_III) | Chained actions by the whole squad are the showpiece | *Together* |
| [Invisible, Inc., reviewed](https://kotaku.com/1704046856) | Leaning on randomness can make a game feel thin | Hand-made maps stay. Only what happens on them varies |

Into the Breach, Darkest Dungeon, Mark of the Ninja, Heat Signature and Intravenous were used from general knowledge, not looked up.

## 4. Raw ideas

**Kept, as the 15 features below:** a longer search · lasting results · paired takedowns · an enemy that learns · choosing the road · another team · generated patrols · weather and special days · things you can use · an officer · a dog · side finds · smoke · a diary · disguises.

**Dropped:**

| Idea | Why |
| --- | --- |
| Building a base, research | Already ruled out in the design |
| Stress and panic | Takes control away, and bad luck would beat a plan |
| Weapon upgrades, experience levels | Better numbers instead of new choices |
| Daily mission, leaderboard | A second mode, and the game is offline |
| Stars or a score for playing unseen | Ruled out, and makes the alarm feel like failure |
| Endless mode | Against pillar 6 |
| Fully generated maps | Drawn beforehand, and hand-made places are the charm |
| A sniper on your side | Range solves too much on a 65-metre map |
| An enemy sniper | Death from out of view. Unfair without undo |
| Permanent injuries | Punishes twice. Scars already tell it |
| Carrying bodies | *Pull in* covers it (ADR-083) |
| Drivable vehicles | Too large for these maps |
| Fire that spreads | Hard to predict and to preview |
| Civilians who panic | A crowd to draw, and an ugly kind of failure |
| Hunger, ammunition | Bookkeeping |
| Rewinding a turn | No undo is a decision of Lars |
| Interrogation | *What he lets slip* does this better |
| Playing the rescue of a lost soldier as its own mission | A new level for a rare case |

## 5. The features

Scores run from 1 to 5. For effort and risk, high is bad. They are estimates. **Core** means that it changes a pillar or an earlier decision.

### 1. Every result echoes

**Win or lose, the next mission is different. Winning gives you an opening, never an easy ride.**

- **The rule:** a victory gives one opening, and the enemy adapts to how you did it (*They learn*). A failure gives no opening, and one complication. Both last for one mission.
- **How it plays:** you blew up Halden bridge by taking men in silence. At Ostrel the briefing says: *The bridge is gone, so their lorries need a turn longer. They walk in pairs now.*
- **Why it is fun:** both results change your plan. The challenge stays, because an opening only helps if you use it.
- **Inspiration:** Into the Breach, where what you protect carries over. Here it is what you destroy.

| Mission | Won: an opening | Failed: a complication |
| --- | --- | --- |
| Halden bridge | Ostrel: reinforcements one turn later | Sorrel: harder already, as it is now |
| Orders at Ostrel | Orrin: you know where the reserve waits | Orrin: they start with one sign |
| Shells at Corvane | Wendrel: the reinforcements bring no machine gun | Kestrane: one guard becomes an old hand |
| Maps at Wendrel | Brannock: you know where the reserve waits | Brannock: reinforcements one turn sooner |

- **Touches:** two fields in `campaign.json`, `Campaign.begin()`, the briefing. `Alarm` can already start with a sign and shift the reinforcements. Resting overwrites those two values today, so they must be added up.
- **Watch out:** a failure must not start a slide. So one complication at a time, and never a stronger enemy on top of lost soldiers without a way to rest.
- **Fun 4 · Replay 5 · Fit 5 · Effort 3 · Risk 2**
- **Prototype:** Ostrel and Orrin, both results. **Drop it if** Lars plays them the same way after a win and after a loss.

### 2. Together

**Two soldiers strike at the same moment, so neither guard sees the other fall.**

- **How it plays:** two guards face each other at the inn. Today the first takedown gives the second man a **!**. Now Corin is behind one and Harker behind the other. You choose *Takedown*, tap the second guard too, and both go down in one beat.
- **Why it is fun:** it opens the situation that the maps are built on, guards who watch each other (map rule 4). Each new pair is a small puzzle.
- **Inspiration:** Shadow Mode in Shadow Tactics. There you plan a chain for everyone. Here it is one action by two people, and you see it at once, so pillar 1 holds.
- **Rules:** both are hidden and in place, both spend their action, and it is only for *Takedown*, *Knock out*, *Knife* and *Pull in*. A third guard still sees it.
- **Touches:** a new call in `mission.gd` that does both deeds and only then lets others notice (`Notice.miss`), plus a preview in `plans.gd` and playback. No new button: the second guard gets a tag.
- **Fun 5 · Replay 3 · Fit 5 · Effort 2 · Risk 2**
- **Prototype:** two guards facing each other in `test_yard`. **Drop it if** it makes the quiet way easier without making it more interesting. Then limit it to once per mission.

### 3. They learn (signature, and a change to the core)

**The enemy prepares for the way you worked last time, and you are told how.**

- **How it plays:** at Halden you took three lone men in silence. The next briefing says: *They walk in pairs now.* So you go in loud, or you use *Together*. After that they have something else to prepare for.

| What you did most | What they do in the next mission |
| --- | --- |
| Took men in silence | One lone patrol walks as a pair |
| Threw stones | One guard is replaced by an old hand |
| Shot and blew things up | Reinforcements come one turn sooner |
| Touched nobody | One guard looks round instead of standing still |

- **Why it is fun:** your own habits write the next puzzle. It gives the quiet way a price without punishing it.
- **Inspiration:** Metal Gear Solid V. There it is many hidden points. Here it is one change, for one mission, in one sentence.
- **What we learned before:** *His file on you* (ADR-057) needed several battles to learn, and had hardly any effect. So this works from mission 3, and always shows on the map.
- **Touches:** count the player's deeds from the events, store one word in `Campaign`, and add a prepared change to each set of routes. That placing is the real work: up to four for each set.
- **Fun 4 · Replay 5 · Fit 5 · Effort 3 · Risk 3**
- **Prototype:** Ostrel and Orrin, pairs and old hand only. **Drop it if** players repeat their approach and don't notice the difference.

### 4. Another six

**A new campaign can start with other people.**

- **How it plays:** you choose six from twelve named soldiers. Each has a habit that changes a decision. *Tove, scout: can't throw, but hears through walls.* *Rusk, gunner: moves and still suppresses, but never sneaks.*
- **Why it is fun:** the same map asks for another plan. You also get to know new names.
- **Inspiration:** the squads of Into the Breach. Here they are people you can lose.
- **Touches:** `team` in `campaign.json`, `Soldier`, one page at the start. Each habit is a rule with a test. The first campaign keeps the present six, and the briefing for the mill names three of them.
- **Fun 4 · Replay 5 · Fit 4 · Effort 2 · Risk 2**
- **Prototype:** two new soldiers with one habit each. **Drop it if** Lars always picks the same six.

### 5. The patrol workshop

**A tool makes new patrol routes, plays them, and keeps only the good ones.**

- **How it plays:** you come back to Halden, and the street patrol now goes round the church.
- **Why it is fun:** two sets become six or more, on maps that already exist.
- **Inspiration:** Invisible, Inc. generates while you play. We do it beforehand, so every set has been tested and nothing is thin.
- **Touches:** a new tool beside `balance.gd`, and more `sets` in the data. The rules for a map are tests already.
- **Weak spot:** the simple commander can't sneak, so a written quiet way is needed for each set, or a commander that can find one. The second is the larger job, and the more valuable one.
- **Fun 3 · Replay 5 · Fit 5 · Effort 3 · Risk 2**
- **Prototype:** 50 candidates for Halden, and keep the best two. **Drop it if** fewer than 1 in 25 is worth playing.
- **Built** for Halden, two sets more (ADR-097): 5 of 50 passed, or 1 in 33 of all drafts.

### 6. Choose your road (quick win)

**After a victory you pick the next mission. After a failure they pick it for you.**

- **How it plays:** Halden is won. *Ostrel: their orders. Sorrel: a gunner is hiding there, but it is full of patrols.*
- **Why it is fun:** good players finally see all ten missions, and can choose a new soldier over a safer job.
- **Inspiration:** the maps of FTL and Slay the Spire, with two choices instead of a web.
- **Touches:** `won` in `campaign.json` becomes a list, plus `Campaign.close()` and `route_map.gd`. Some texts assume that you failed, such as Keldrow's, and need a second version.
- **Fun 3 · Replay 4 · Fit 4 · Effort 2 · Risk 1**
- **Prototype:** only the fork after Halden. **Drop it if** one road is chosen nearly every time.

### 7. The officer

**One man holds them together. Take him, and they stop working as one.**

- **How it plays:** while he stands, the reserve goes where he sends it. Without him the alarm still sounds, but the reserve stays at its post. He is never alone, and being missed is a sign like any other.
- **Why it is fun:** a target you choose yourself. It is a loud player's answer to the alarm, as the telephone is an engineer's.
- **Inspiration:** Hitman's targets, but he is never the job.
- **Touches:** a role in the mission data, and the reserve in `alarm.gd`. He needs his own outline, so one new sheet.
- **Fun 4 · Replay 3 · Fit 5 · Effort 2 · Risk 2**
- **Prototype:** at Orrin, with the pictures of the old hand. **Drop it if** taking him is always right, or never.

### 8. The village works for you

**Use what stands there.**

- **How it plays:** Harker rings the church bell. Everyone within earshot looks at the church, and the bridge is empty for a turn.

| Thing | What it does |
| --- | --- |
| Church bell | A stone for half the village, once |
| Lamp | Can be put out. Someone comes to light it again |
| Fuel drums | A shot sets them off, like a charge |

- **Why it is fun:** each map gets tools of its own, and three rules combine with everything else.
- **Inspiration:** Hitman's accidents, with the effect always shown first.
- **Touches:** a *Use* action that only shows beside such a thing, `works.gd`, and `level.gd` for the light. It overturns *lamps can't be put out*, and each lamp needs a dark version of its picture.
- **Fun 5 · Replay 4 · Fit 5 · Effort 4 · Risk 3**
- **Prototype:** only the bell at Halden, which needs no new pictures. **Drop it if** it simply replaces the stone.

### 9. A different day

**The same place, on another kind of day.**

- **How it plays:** the briefing says *It rains.* Walking is silent, but they see your tracks in the field for a turn.

| Day | What changes |
| --- | --- |
| Rain | Walking makes no noise. Crops keep your track for one turn |
| Fog | Everyone sees at most 6 hexes |
| Inspection | One more officer, but the reserve is asleep |

- **Why it is fun:** one rule changes the value of every hex. With six sets of routes and four kinds of day, a map lasts.
- **Inspiration:** the mutators of many roguelites. Here it is one, never stacked.
- **Touches:** `senses` in `units.json` becomes something a mission can change, `setup.gd`, and a light effect over the picture. Weather is already planned (#155).
- **Fun 4 · Replay 4 · Fit 4 · Effort 3 · Risk 2**
- **Prototype:** fog at Sorrel. **Drop it if** players don't change their plan.

### 10. Loose ends

**Something small lies off your way. Do you go?**

- **How it plays:** at Wendrel a scout hears of a medical chest in the barn. It heals one wounded soldier before the next mission. The barn is beside the reserve.
- **Why it is fun:** greed. It turns a won mission into a risk you chose.
- **Inspiration:** the safes of Invisible, Inc. One find per mission, and never needed.
- **Touches:** a place in the mission data, `job.gd`, and one field in `Campaign`. Finds: a chest, a map of the next mission, or an extra charge.
- **Fun 4 · Replay 4 · Fit 3 · Effort 3 · Risk 2**
- **Prototype:** the chest at Wendrel. **Drop it if** everybody always takes it.

### 11. The diary (quick win)

**The campaign writes itself down.**

- **How it plays:** after Brannock you read a page per mission. *Halden. Vale went down by the boathouse. Corin went back for him.* Each has a small drawing of the map with your route.
- **Why it is fun:** people talk about stories, not statistics. It is also a reason to start again.
- **Inspiration:** the company history of Battle Brothers, in the style of the field sketch.
- **Touches:** a few chosen events per mission in `history`, and a page beside *The lost*.
- **Fun 3 · Replay 3 · Fit 3 · Effort 2 · Risk 1**
- **Prototype:** text only, five kinds of sentence. **Drop it if** Lars skips it after the second mission.

### 12. The handler and his dog

**He can't see you in the bushes. The dog knows that you are there.**

- **How it plays:** the dog turns to anyone hidden within 3 hexes, and its handler gets a **?**. It follows a walker's trail, but not someone who sneaks. A stone holds its attention for a turn.
- **Why it is fun:** the only enemy that makes a safe place unsafe, so you have to move.
- **Inspiration:** the dogs of Shadow Tactics and Desperados III. Here its reach is always drawn on the ground.
- **Touches:** a new sense in `senses.gd`, a trail in `mission.gd`, and a full new sheet of pictures.
- **Fun 4 · Replay 3 · Fit 4 · Effort 4 · Risk 3**
- **Prototype:** a rifleman with that sense, without a dog. **Drop it if** it only feels like bad luck.
- **Built** on the first set of Keldrow, for Lars to judge (ADR-100).

### 13. Smoke

**A wall for two turns, wherever you need one.**

- **How it plays:** Brandt is down in the street. Vale throws smoke, and Marek reaches him unseen.
- **Why it is fun:** it saves a plan that went wrong, which loud players need most.
- **Inspiration:** XCOM. There it lowers a chance. Here it blocks sight, for both sides.
- **Touches:** a third skill for the rifleman that uses a grenade, because the bar is full. `Mission.sees()` can ask for smoke as it asks for the tank, but shots and previews must do the same.
- **Fun 3 · Replay 2 · Fit 4 · Effort 3 · Risk 2**
- **Prototype:** a flat grey circle. **Drop it if** open missions don't lose fewer men.
- **Built and measured** (ADR-099): with the simple commander they don't.

### 14. The borrowed coat (a change to the core)

**Take his coat, and walk in through the gate.**

- **How it plays:** Corin puts on a dead guard's coat. From 5 hexes and more he is one of them. Within 4 they look twice, and get a **?**. An old hand always knows. Attacking or sneaking ends it.
- **Why it is fun:** a real fourth way in, and the most Hitman-like idea on this list.
- **Inspiration:** Hitman. Here it is one coat per mission, for one soldier, and it only buys distance.
- **Why it is last:** disguises are on the list of things that need a new decision. It could make sneaking pointless, and it blurs the clearest rule on the screen: red is theirs, blue is yours. Each type that can wear one needs new pictures.
- **Fun 5 · Replay 5 · Fit 2 · Effort 5 · Risk 4**
- **Prototype:** one soldier at Corvane's gate, with a mark above his head. **Drop it if** the coat is always the best way in.
- **Built** at Corvane and Kestrane (ADR-101), after Lars decided that disguises may come back in this one form. It isn't the best way in at either.

### 15. He keeps looking

**A guard who saw something doesn't give up after one glance.**

- **The problem, found by Lars:** you walk away before they come close. The code explains it. You see a guard from much further than the 8 hexes at which he notices you, and his ghost shows his next step. At a **?** he walks to the hex where he saw something, looks round once, and gives up the turn after.
- **The rule:** if he *saw* something and finds nobody, he searches two turns longer. He goes to the nearest places where someone could hide: crops, bushes, a house. He only knows the place, not where you are.
- **How it plays:** Vale is noticed at the hedge and slips into the corn. The guard looks at the hedge, then his ghost turns to the corn. Leave in the open, lure him away with a stone, or take him when he comes in?
- **Why it is fun:** being noticed becomes a small chase instead of a pause. It stays fair, because the ghost still shows his next step.
- **Only for what he saw.** After a stone or a knock he gives up as he does now. Otherwise one stone would keep a guard away for three turns, and sneaking would become easier.
- **Inspiration:** the search phase of Metal Gear Solid, in turns.
- **Touches:** `Guards._live()` and `Group`. `Sweep` already searches houses like this for the reserve. Several written quiet ways may need to be played again.
- **Fun 5 · Replay 4 · Fit 5 · Effort 2 · Risk 3**
- **Prototype:** Halden, with two extra turns. **Drop it if** you only wait longer before going on. Then try the other way: he goes and fetches a friend.

## 6. Recommendation

### Ranking

Total is fun + replay + fit − effort − risk. It is a guide, not a verdict.

| # | Feature | Fun | Replay | Fit | Effort | Risk | Total |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 15 | He keeps looking | 5 | 4 | 5 | 2 | 3 | **9** |
| 1 | Every result echoes | 4 | 5 | 5 | 3 | 2 | **9** |
| 2 | Together | 5 | 3 | 5 | 2 | 2 | **9** |
| 4 | Another six | 4 | 5 | 4 | 2 | 2 | **9** |
| 3 | They learn | 4 | 5 | 5 | 3 | 3 | **8** |
| 5 | The patrol workshop | 3 | 5 | 5 | 3 | 2 | **8** |
| 6 | Choose your road | 3 | 4 | 4 | 2 | 1 | **8** |
| 7 | The officer | 4 | 3 | 5 | 2 | 2 | **8** |
| 8 | The village works for you | 5 | 4 | 5 | 4 | 3 | **7** |
| 9 | A different day | 4 | 4 | 4 | 3 | 2 | **7** |
| 10 | Loose ends | 4 | 4 | 3 | 3 | 2 | **6** |
| 11 | The diary | 3 | 3 | 3 | 2 | 1 | **6** |
| 12 | The handler and his dog | 4 | 3 | 4 | 4 | 3 | **4** |
| 13 | Smoke | 3 | 2 | 4 | 3 | 2 | **4** |
| 14 | The borrowed coat | 5 | 5 | 2 | 5 | 4 | **3** |

### Build these three first

1. **He keeps looking** makes a single turn of sneaking tense. It goes first, because Lars felt this himself.
2. **Every result echoes** makes winning and losing matter.
3. **They learn** makes *how* you won matter. It is the enemy's half of number 2.

**Together** comes right after them, not before. It makes sneaking stronger, and sneaking is too safe already. *Another six* also scores 9, but only matters once somebody wants a second campaign.

### Roadmap

| When | What | First needed |
| --- | --- | --- |
| **Now** | Lars plays v0.12 on the tablet, and closes or fails gates B to E | Nothing. This decides the rest |
| **Next** | He keeps looking · Every result echoes · They learn (two missions) | Add up `early` from more than one source. Count deeds from events |
| **Then** | Together · Choose your road · Another six · The patrol workshop | A commander that can sneak |
| **Later** | The officer · The bell, then the rest of the village · A different day · Loose ends · The diary | Split `mission_screen.gd`. Let a mission change `senses` |
| **Only if a gate asks** | Smoke · The dog · The borrowed coat | New pictures, and for the coat a new ADR |

Anything that changes what is saved raises `Mission.VERSION` or `CampaignSave.VERSION`.

### Tempting, but don't

- **A roguelite mode beside the campaign.** The old modes went for good reasons (ADR-058). Put the variety in the one campaign.
- **Real-time.** It throws away the previews, the tests and the calm.
- **More maps first.** Each costs the most work and is new only once. Make the ten you have last longer.
- **Unlocks that make you stronger.** They hide whether a mission is good.
- **All fifteen.** The largest risk in `PLAN.md` is that the project grows too big again.

## 7. Questions for Lars

**Answered:** sneaking felt safe. Winning and losing should both have an impact, and the game must stay challenging.

1. When a guard searches for you, should he be alone, or fetch a friend?
2. Should a second campaign start with other people, or do you want the same six back?
3. May a victory let you choose the road, although failure was meant to be the only fork?
4. Is the coat worth reopening the decision on disguises, or does it stay closed? *Answered: it goes in (ADR-101).*
