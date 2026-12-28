# Game design

The revamp after v0.8. Lars chose the core (marked **Lars** in section 11). Every number is a starting value to be tuned by playing. What is marked *later* isn't built, and [PLAN.md](PLAN.md) says what comes when. The old game and its design are at tag [`v0.8`](https://github.com/tislars/project-freedom/blob/v0.8/docs/GAME-DESIGN.md).

## 1. The game in short

**You lead a handful of soldiers behind enemy lines. They don't know you are there. How you change that is up to you.**

Tap a soldier, move him, choose what it does and to whom, and see it happen at once. Sneak past, set an ambush, or walk in shooting. Every mission can be done in at least three ways, and you can change your mind halfway.

| | |
| --- | --- |
| Platform | Android tablet, landscape, offline. Reference device: Xiaomi Pad 7 |
| Players | One, against the computer |
| You command | 4 to 6 named soldiers. Three in the first lesson |
| Scale | **Life size.** You play inside a village, a field or a wood. A hex holds one person, a house is a building you walk into |
| Mission | One level, larger than the screen, and one job. 15 to 25 minutes, no turn limit. Aim: 6 to 10 turns for each way |
| Campaign | One. 7 or 8 missions, with the same task force. Can be stopped at any moment |
| Setting | A fictional war with the technology of the 1920s to 1950s |
| Look | A field sketch: pen and watercolour [by day](mockups/style-day.webp), chalk on dark paper [at night](mockups/style-night.webp). Soldiers that walk, seen from a tilted camera. Red is only the enemy, blue is only yours (ADR-064) |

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
5. **Few soldiers, each one different.** You know them by name. Each has something only it can do.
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
- You end up facing the way you moved. Yours look all round, so you never have to turn them.
- If a unit comes upon a group you didn't know about, it stops there. It keeps the rest of its move and its action.

"Unit" is one soldier, yours or theirs.

**Moving.** A hex is 1.6 metres and holds one person, and nobody passes through another. A **walk** is up to the unit's speed and is heard. A **sneak** is up to half of it, rounded up, and is silent. The distance you tap decides which it is. *Later:* running, farther and louder, instead of an action.

**The level** is about 65 × 45 metres, or 40 × 30 hexes, and built from the things below. Sneaking from one side to the other takes about 8 turns, so a larger level needs a good reason.

| Thing | Cover behind it | Can you pass? | Blocks sight |
| --- | --- | --- | --- |
| Road, grass, yard | none | yes | no |
| Crops, bushes | light | yes | only if you sneak or stay still in them |
| Hedge, fence, cart | light | through a gap | no |
| Tree | light | round it | no |
| Low wall, crates, piles of bricks, well | heavy | round it | no |
| House wall | full: no shot at all | through a door | yes |
| Row of bricks | full | round it | yes |
| Window, doorway | heavy, for who stands right behind it | door yes, window no | no |
| Water | none | only at bridges and fords | no |

**Houses** are open to everyone. What is inside a room you only know once someone can see into it, so **look before you go in:**

- Who stands at a window, or in line with a door, sees a part of the room. The roof then opens, and the part that nobody sees lies in shadow. Two sides show nearly all of it, and no hex of a room is hidden from everywhere outside.
- The preview says it when a place looks into a house, and when he would step where nobody has looked.
- If someone is in there after all, he stops as soon as he sees him, and keeps the rest of his move and his action. He came silently, so more often than not he is the first.

## 5. Shooting and fighting

### Will it hit?

Start at **75%** and use what applies. Nothing else counts: not range, weather or experience.

| | |
| --- | --- |
| Light cover between you, right next to the target | −15 |
| Heavy cover between you, right next to the target | −30 |
| Target is pinned | +25 |
| The shooter is pinned | −50 |
| **The shooter is hidden,** and not pinned | **always 100%, and the target is pinned** |

Never below 5 or above 100. So: at someone behind a low wall 45%, from his side 75%, **from his side while he is pinned 100%**.

- **Who is pinned gets nothing for being hidden:** his shot is one like any other, at −50. **Lars** agreed.
- **Cover is a thing, not a place.** A wall helps only against shots that come over it. Walk round it, and it is gone.
- **Someone who is shot at turns to the shooter,** unless he is pinned. In his own turn he looks for cover from the shots he knows of. One draws his eye, the other gets the side.
- The enemy follows the same table, but gets no bonus for being hidden.

### Damage

- Your units have 10 strength, scouts 8. Ordinary enemies have 6.
- A hit does 3-5, from scouts always 3. **So two hits finish an ordinary enemy.**
- A hurt unit fights as well as a fresh one.

### Pinned

**The only state there is.** A pinned unit crawls at most 2 hexes, shoots at −50, and can't turn or watch. It lasts until the end of the first turn of its own side that it *began* pinned. A second pin adds nothing. Nobody is up again halfway a turn: a gun that is pinned loses its fire lane, but can still suppress.

### Down

- One of your units at 0 strength is **down** for two of your turns. Nobody shoots at it, and nobody can walk over it.
- A friend next to it can **rescue** it: it is back with 3 strength and can act next turn. **Nobody shoots at it until then.** **Lars** chose that: a rescue in sight of the enemy was worse than none.
- **Too late means gone for good. So does going down twice in one mission,** and being down when the mission ends. Only when the job is done and no enemy is left in the fight, a friend who is down is carried home, wounded. Who was down but alive when others got away can be *missing* instead (section 9).
- An enemy at 0 is out, and leaves a body.

## 6. Units and actions

Everyone on foot can:

| Action | Rule | Noise |
| --- | --- | --- |
| **Shoot** | One enemy you choose, in range and in view | 3 |
| **Distract** | Throw a stone up to 8 hexes, where the way is clear: not through a wall, but through a window or a door. Whoever hears it turns to it, and comes to look | 2, where it lands |
| | On a hex next to him he **knocks** instead, also on a wall. For a lone guard on the other side | 1 |
| **Rescue** | A friend who is down next to you. Nobody shoots at him until your next turn | 0 |
| **Knock out**, all but the scout | An enemy next to you, only if you are hidden. He is out cold through the enemy's next turn and your own after it, then he wakes. Do it again to someone who is out cold, and he is finished. Doesn't give you away | 0 |

**Use.** Some things in a village work for whoever stands next to them. The action only shows there, and anyone on foot can do it.

| Thing | What it does | Noise |
| --- | --- | --- |
| **Church bell**, at Halden | A stone for half the village, once per mission. Everyone within 15 hexes turns to the church and comes to look, also through walls. An old hand only turns. In the alarm nobody cares, so it can't be used then | 2, but 15 hexes far |
| **Lamp**, at night | Puts it out: its light is gone, and there is dark. Who looks at it from within 8 hexes gets a **?** and comes to light it again, which takes his turn. An old hand only turns. Someone with a **!** leaves it dark | 0 |
| **Logs** on a slope, at Orrin | They roll 4 hexes down the lane, once per mission. Always 6 to everyone on those hexes, friends too. A tank doesn't feel it | 2, where they end |
| **Hoist** with bricks, at Keldrow | The same rule, but it all falls on 1 hex, 3 from the winch | 2, where it falls |

They come to the rope, so **who rang may still move afterwards**, if he hasn't moved yet. Who let a load fall may too. No other action has a move after it. Neither gives him away.

**A load that falls looks like an accident** (ADR-105). It is no attack. Who hears it or sees it come down, also on a friend, gets a **?** and comes to look at the place. Who saw you anyway still saw you. The dead man is missed at the report like any other. His body is found and gives a sign, but who came because of the noise is no wiser for it. Nothing is opened or blocked by it. It counts for no habit (section 9). In the open fight it works too, only nobody wonders any more.

**Geese** (ADR-104), at Ostrel and Wendrel. A flock fills its hex: nobody walks onto it, it never moves or dies, and it is no cover.

- It cackles at who walks, runs or storms within 2 hexes of it, at who sneaks right beside it, and at a stone, smoke or a grenade that lands within 1 hex. The wall of a house keeps that from it.
- The enemy hears it as a stone, but 9 hexes far and from where the flock is: he comes to look, and never knows who it was. After a grenade nobody hears it above the bang, near a tank nobody above the engine, and in the alarm nobody cares.
- Then it sleeps, whoever comes, until the end of the enemy's next turn but one.
- **It cackles at them too.** Their friends don't mind, but you hear it, even when you see nobody. So you know that somebody passed, and no more. Then it sleeps for you as well.
- Rain hushes your steps, but geese have eyes: they cackle in rain and fog as ever.
- A way goes round them by itself where that is possible at the same pace and not through red. The preview tells when it sets them off.

And what only they can do:

| Unit | Speed | Range | Action | Rule | Noise |
| --- | --- | --- | --- | --- | --- |
| **Rifleman** finishes it | 10 | 12 | **Storm** | Always 6 on an enemy on foot next to you, but only if it is pinned or you are hidden. If he falls, you stand on his hex | 2 |
| | | | **Grenades**, 2 per mission | Throw up to 6 hexes, where the way is clear. Always 3 to everyone on that hex and next to it, friends too. Cover doesn't help | 3 |
| **Machine gunner** holds them down | 8 | 16 | **Suppress** | Pins the target and enemies on foot within 2 hexes of it, without damage. Only if the gun didn't move | 3 |
| | | | **Fire lane** | A straight line of 6 hexes, within range and in view. Until your next turn, every enemy on foot that enters one is pinned and stops | 0, then 3 |
| **Scout** knows and strikes | 12 | 10 | **Observe** | Shows the whole route, reports and alarm post of an enemy in view, for the rest of the mission. Within 6 hexes also what he lets slip | 0 |
| | | | **Takedown** | Always 6 on an enemy on foot next to you, only if you are hidden. Doesn't give you away | 0 |
| **Engineer** makes a way | 10 | 8 | **Charge**, 2 per mission | Place it next to you. In a later turn, set it off from anywhere: 8 on that hex and next to it, 4 one hex further, friends too. Breaks walls | 0, blast 3 |
| | | | **Open the way** | Open wire, a hedge or a locked door next to you, or cut the telephone. Ready next turn | 0 or 2 |

**Together.** Two of yours can strike in the same moment, each another enemy, with *Takedown*, *Knock out*, *Knife* or *Pull in*. Both must be able to do it right now from where they stand: hidden, and with an action left. It takes the action of both. **Neither of the two sees the other fall,** also when they belong to one group. Anyone else who looks still sees it. Nobody moves first: get into place, then strike.

**As one.** Two who have a bond (section 9) can also go there first. Once in a mission each of them, or one of the two, makes his own move, and then both strike in the same moment. **The friend comes even if he has moved already:** then he gets a second move, as far and as quiet as the first, like after *Go!*. That is what a bond gives, and nobody else can do it.
- You see both ways and both blows before you choose. It is only offered when nobody you know would notice anything on either way, no geese cackle, and both are hidden at the end. Who throws a knife does it from where he stands, or where you sent him yourself.
- First the one you chose goes, then his friend, by the ordinary rules. **When something comes in between, they don't strike:** one is stopped, a guard you didn't know sees or hears him, or somebody comes into view who would see them fall. Whoever hasn't gone yet stays where he is, both keep their action, and they can still do it later. But once the friend has begun a second move, it is spent.
- The friend must still have his action. He doesn't come again when he is pinned, or has already gone twice. The one who begins needs his own move when he has to go there.
- No better chance and no strength.

*Later.* A **mortar** has no place in a level this small. **Smoke** is a skill of the rifleman, see section 9.

**Close combat is for everyone.** **Lars** asked for it. A scout is done at once, the others need two actions: two of yours in one turn, or one who stays beside him. Leave him, and he wakes, knows that you are there, and calls a turn later. Out cold he sees and hears nothing and doesn't report, so a missed report counts. A shot wakes him. A friend who sees it happen knows, and the preview says so. One who finds him lying there goes to look, as after a stone.

A charge can go off from the turn after it was placed, and setting it off is the action of that unit. It doesn't give you away: they only hear where it was. It breaks walls, hedges and wire that stand within a hex of it, also when someone is behind them. Engineers set off their own.

*Next to you* is one step away, so never across a wall, a hedge or wire. Suppress and grenades don't reach behind the wall of a house. A grenade needs a clear way to its hex, also through a window. A machine gun of the enemy suppresses when it can pin two, or has no shot better than 45%.

Your units have no overwatch: waiting for the enemy to walk into a shot is what we want to leave behind. The fire lane is the one exception, and you choose where it lies.

**Plans for two**

1. **Pin and storm.** The gun suppresses, the rifles take it. No dice.
2. **Pin and side.** The gun pins two neighbours, everyone at their side shoots at 100%.
3. **Stone and knife.** A stone turns the guard, the scouts are already behind him. It draws his street, not the whole village.
4. **Volley.** Everyone hidden: the first shot pins, the second finishes.
5. **Lane and charge.** The lane stops the reserve on the hex where the charge lies.

**Enemies.** They have the same rules, and *Shoot*. Once they know you are there they also **watch**: one shot at the first of yours that moves in their front.

| Enemy | The puzzle |
| --- | --- |
| **Rifleman** | *When* is he alone and looking away? |
| **Machine gunner**, can suppress | His front is closed. Go round, or pin it first |
| **Officer** (at the ferry, the farm and Brannock) | Is he *worth* the detour? Without him nobody sends the reserve |
| **Dog handler** (one, at Keldrow) | *From which side* can I come by? No bush hides you from the dog |
| **Tank** (one, at Brannock) | *Where* will it be? Go past behind it, or blow it up |

**The officer.** A peaked cap, a short coat and a pistol, so you know him from afar. He is as strong as a rifleman, shoots up to 6 hexes, and walks a round where a friend sees him most of the time.

- **While he stands, he sends the reserve:** to a sign, to where you are in the alarm, and through the houses.
- **Without him it stays at its post.** Who was on his way goes back, also in the alarm. The alarm still sounds, and the reinforcements still come. But the pair that would look for you only goes to its place.
- They still are soldiers. Who of the reserve hears or sees something himself goes to look at that, calls, and shoots at who he sees.
- **Out cold he sends nobody** either, until he wakes.
- He is missed like anyone: one sign. So taking him is a trade, never the job. A mission without an officer is as always.
- The lamp says *No officer, no reserve*, but only when you know it.

**The tank.** You hear it, so you always see where it is and where it drives. Its engine drowns noise 1 and 2 within 5 hexes, for everyone.

- **It fills its hex and the six around it,** also as a wreck. Nobody sees or shoots through it: cover for who is behind it. It drives only where all seven are free, so never into a house, and never over anyone. It stops before who is in its way, and knows him.
- **It sees and shoots only to its front,** as a machine gunner, but only as far as a rifle: 12 hexes. Turning takes its whole turn.
- **Bullets, knives and lanes do nothing to it** (*Armoured*). A charge up to 2 hexes from its middle destroys it, a tripwire it drives over, or a grenade by someone right beside or behind it. So a team without an engineer has a way too.
- At **?** it drives on. In the alarm it goes to its post. A tank that is gone is a missed report.

**The handler and his dog.** A rifleman with a dog on a lead. A proposal, not yet judged by **Lars** (ADR-100).

- **It smells everyone within 3 hexes,** all round, also who lies still in cover. Only walls stop it. Smelling isn't seeing: you stay hidden, but the handler gets a **?** and comes to look.
- **Only where you end your move counts.** So you can get away from it. In its own turn it smells at every step.
- **It follows who walked.** A walk leaves a trail until the enemy's next turn is over. When the dog comes within 3 hexes of it, he gets a **?** and goes to where the walk ended. A sneak leaves none.
- **A stone or a knock holds its attention** until your next turn. Then it smells nobody, and you can come up behind him. Without one you can't.
- **You always hear it,** so you always see where it is, how far it smells, and where it will be next.
- Together they are one soldier: he falls as a rifleman does, and the dog then does nothing more. It has no turn and no strength of its own.

## 7. Stealth and alarm

"Group" is one enemy soldier, or two who always walk together.

### What they see

A group looks to its front: 60° to either side. Walls of houses block the view, doors and windows let it through. Behind it, it sees nothing.

| You are… | Dark red, 1-4 hexes | Light red, 5-8 hexes |
| --- | --- | --- |
| in the open | **seen** | noticed |
| moving in cover | noticed | nothing |
| still in cover | nothing, or noticed if right in front of it | nothing |

*In cover* means that something of light or heavy cover stands between you, right next to you, or that you are in crops or bushes. *Still* means: not moved and not attacked since the start of the enemy's last turn. During the alarm all red is dark, and so is the red of a group with a **!**. Who sneaks or is still in crops or bushes is only noticed from the next hex.

*Red* is always about one soldier as he is now: he is in a group's red when it would see or notice him. So who lies still behind a hedge isn't.

**What you see.** Your soldiers look all round, as far as nothing is in between. You keep track of an enemy during your own turn. In its turn you lose who goes out of view, and only remember where that was.

**Light, on a night mission.** **Lars** agreed to the idea, the numbers are a proposal.

- Lamps shine 5.2 metres far (3 hexes). A house with a lit window is light inside, and light falls about 3 metres out of that window. Light stops at walls.
- Who stands in the light is seen as by day. **In the dark, dark red and light red reach half as far, rounded up:** 1-2 hexes and 3-4. A body in the dark is found from as near.
- What counts is where *you* stand, not the guard. The light changes nothing for a shot, for what they hear, or for what you see.
- **A lamp can be put out** by whoever stands next to it, see *Use* in section 6. A window can't. Who saw it burn sees that it doesn't, also later when he turns that way. Nobody is alarmed by it, but he will look around where it stood.

**Another kind of day.** A proposal, for **Lars** to judge. Some missions have rain or fog (section 9). It holds for the whole mission, and the lamp shows it.

- **Rain.** Nobody hears who walks. All other noise is as ever. But who goes through crops leaves a **track** there until the enemy's next turn is over. An enemy who sees any of it, with the same eyes and as far as he would see a man in the open, gets a **?** and comes to look at its last hex. He finds it once, and it tells him neither who made it nor where he is now. Only yours leave them, and only in crops. A dog still follows who walks, also in the rain.
- **Fog.** Nobody sees further than **6 hexes**, theirs and yours, and so nobody shoots further. Noise goes as far as ever.
- A preview warns when somebody you know will see the track, and so does *End turn*. Not when it is somebody you don't know.

### What they hear

| Noise | Reach | For example |
| --- | --- | --- |
| 0 | – | Sneaking, observing, a takedown, a knock-out |
| 1 | 4 hexes | Walking, a knock |
| 2 | 7 hexes | A storm, a stone, building, an engine |
| 3 | The whole level | Shots and explosions |

Noise counts from the hex where the unit stands after its action, or where the stone or charge is.

### Hidden

> A unit is hidden if it isn't **exposed** and stands in nobody's red. It becomes exposed when a group sees it or when it attacks. It stops being exposed at the end of an enemy turn in which it was in nobody's red. **But who attacked stays exposed until he leaves that hex.**

- It is counted **per unit**. When Harker fires, Vale is still hidden.
- *Attacks* are Shoot, Storm, Grenades, Suppress and a fire lane that goes off. The other actions aren't.
- Behind a guard's back you are hidden, also on open ground.
- **They know where a shot came from.** So the first shot from a good place is certain, and a second from the same place never is. Shoot, move, hide, and shoot again. Takedowns, knock-outs and stones don't give your place away.

### ? and !

- **?** *Something is there.* From light red, from moving in cover in dark red, from noise 1 or 2, or from a dog. The group turns to it at once, walks there in its own turn, looks around, and goes back. The second time it notices something, in a later round, it becomes a **!**.
- **He keeps looking when he saw something.** If he finds nobody there, he searches 2 turns longer. In each he goes to the nearest place where someone could hide and that he hasn't looked at yet: crops, bushes or a house, within 6 hexes of where he saw it, and as far as he gets in one turn. There he looks all round, and who is right next to him is found, in cover or not. Then he goes back.
  - He only knows the place, never where you are. When there is nowhere to hide near by, he goes back at once.
  - Not after a noise or a body: then he looks once. Old hands and tanks don't search, and the reserve doesn't when it is sent to look.
  - **A stone or a knock ends the search**, and doesn't make him know. He goes there, looks once and goes back. Anything else he notices is the second time: a **!**.
  - His ghost shows where he looks next, and the preview warns when he would find him there. Who finds you that way shoots a turn later.
- **!** *He knows.* From seeing you, from noise 3, from being attacked, or from seeing a friend fall. **He calls at the start of the enemy's turn.** Until then you can still take him out.
- **A stone also turns who has a !**, unless he has one of yours in view. He has something better to look at then. It never calms him: he keeps the !.
- **An old hand never leaves his post.** He wears a long coat and a wide hat, so you know him before you tap him. He hears, sees and calls like anyone. But at a ? he only turns, and in his own turn he looks back to where he was. The second time he knows. Also in the alarm and under fire he takes no step, so what lures the others doesn't work on him. At most two in a mission, not counting the one who guards a missing friend.
- A group that finds you in its own turn doesn't shoot until its next one. During the alarm that grace is gone.
- Groups don't know what another one noticed until somebody calls.
- A group reacts when your action is over, not halfway a move. A **?** walks there at full speed, looks all round, and goes back the turn after, unless he saw something. A guard goes no further than 15 hexes from its post.
- Who hears an attack and has the attacker in view knows who it was. The others only know where it was. A group forgets you when you are hidden again.

### The borrowed coat

Only at Corvane and Kestrane, both by night, once in the mission, and only for the scout, whoever of them goes along (ADR-101).

- **Take his coat:** next to a fallen enemy that you saw fall, or on his hex. It costs his action and makes no noise. Not from who is out cold, and not in the alarm.
- **From 5 hexes and more he is one of them.** Within 4, where they would see him, they only look twice: a **?**. The second time is a **!**, as always. The red shows it: while he is chosen it is his red, so smaller, and never dark.
- **An old hand always knows, and so does an officer:** they know their men. So does who has a **!** already. When one of them sees through it on his way, everyone who looks sees him for who he is from there on.
- **A dog smells him** in any coat, and follows where he walked.
- **In the coat he walks and never sneaks**, so within 4 hexes of where he ends his move they hear him. Not in the rain, but there his track in the crops tells of him as of anyone.
- **It is over for good** when he attacks or takes someone, when they know of him, in the alarm, or when he takes it off, which costs his action. Taking it off is how he sneaks again.
- What makes no attack doesn't end it: a stone, a lamp, the bell, a load that falls, work on the big charge.
- His first shot from it isn't certain: they are looking at him.
- He stays blue, with a coat above his head. Red is still theirs, and blue is still yours.

### Missing men

This is what stops you from waiting in a wood and taking them one by one.

- **All groups report every 4 turns.** The screen shows how many turns are left once you have seen a report or observed a group.
- **Each group that is gone gives one sign:** when it misses its report, or when its body is found. Whichever comes first.
- **One sign: suspicious.** The reserve goes to look where the lost group last reported.
- **Two signs, or a call: alarm.**
- **After a rest** (section 9) they start with one sign. The reserve waits, because nobody knows yet where to look. The first who is missed is then the alarm. Once an alarm has passed, all is as always, except that the reinforcements were called sooner.
- Who finds a body goes to look as after a stone, and tells of it at the start of the next enemy turn, like a call. So you can still stop him. The reserve then goes to the body.

*Example.* You take a patrol on turn 2. On turn 4 it doesn't report, and two men come looking. If you take them too, two more reports are missing on turn 8, and that is the alarm. By turn 13 fresh troops stand at the objective. You have won four small fights, and the real one has become harder.

### Quiet, suspicious, alarm

| | What the enemy does |
| --- | --- |
| **Quiet** | Guards stand, patrols walk, the reserve waits |
| **Suspicious** | The reserve searches. The rest carry on |
| **Alarm** | Guards stay, patrols go to their alarm posts, the reserve attacks the place where you were last seen or heard, and reinforcements come, in 5 turns unless the mission says otherwise |

- **Reinforcements come as two pairs from two sides.** The pair with the machine gun goes to the objective. The other joins the reserve: it comes to where you were last seen or heard. So who lies still after a shot gets visitors from behind. Once they are called, the lamp says how soon they come and from which sides of the map.
- **They search the houses.** Once one of the reserve has been at that place and found nobody, they search every house within 8 hexes of it, one by one, the nearest to them first, and each once. They look into every corner, and who is right next to one of them is found, in cover or not. They only know the place, never where you are: a new call is a new place, and draws them away.
  - Who finds you that way shoots a turn later, also in the alarm. So a friend behind the door has a turn.
  - When the alarm is over they finish it, for 5 turns at most, and then go back.
  - The preview says it when he would hide in such a house. The ghost of a man who searches goes into the next one.
- After 3 turns in which nobody sees or hears you, the alarm drops to suspicious. It never becomes quiet again, and all stay at their posts. Losses until then are known and count no more: two new signs make a new alarm. The reserve goes back to its place, after the houses.
- Reinforcements that were called still come.

**The telephone.** On some maps one telephone calls the reinforcements. Break it, and no alarm brings them.

- An engineer cuts it with *Open the way*, in silence. It is dead from your next turn. Any grenade or charge on it or next to it breaks it at once, and the whole level hears that.
- At the next report it counts as one sign, like a missing man, and the reserve goes to look there. In the alarm it is no sign.
- Reinforcements that were called before still come.
- So it is a trade: two turns of an engineer and a sign for them, or a grenade and the alarm, but an alarm without lorries.

**The alarm is a change of play, not a failure.** It closes the quiet way. But patrols leave the outer map, the reserve leaves its place, noise no longer costs anything, and you have a few turns before the lorries come, which the lamp counts. It never lowers a reward.

### What the enemy knows, and what you know

- Each group acts only on what it saw and heard itself, and on what was called in. A call tells who was seen, and where.
- You see a faint ghost of where each seen group will be after its next turn, if nothing disturbs it. *Observe* shows the whole route.
- Some men know something. You see a small sign beside them once they are in view, not what it is. A scout who observes such a man within 6 hexes hears where another is: who is in a house, where the reserve waits, or the round of a patrol. It stays on the map, with that man's orders. In five missions there is one such man, and another in each set of routes. It is never needed.
- A preview only knows the groups you know. It then says "if unseen". That is the one case in which *sure* can turn out not to be.
- **Any place can be asked about,** also one that nobody can reach this turn: which enemies you know of see, notice, hear or smell somebody who walks there, and who can shoot at him, with the chance. As they stand and look now, not where they go next. It is about who is chosen, otherwise about an ordinary rifleman. Where one of yours stands it is about him, as he is now. It costs nothing and says nothing of enemies you don't know (ADR-109).
- *Hidden* in a preview is about now. So it also warns when the ghost of an enemy comes to see him there, and when his way goes through what an enemy you lost sight of was looking at, also for who is seen already. And when he ends within 4 hexes of where you lost one: that one may have turned.
- A move goes round the red of enemies you know, when there is such a way at the same pace.

### The enemy's turn

During the alarm a group sees you in light red, but shoots as far as its weapon reaches.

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

- **Anyone on foot can do the job.** Engineers place the big charge in one action, others need two turns. It doesn't use up their own charges. Two turns means the same person, on the same hex. A bridge that goes takes everyone on it along.
- **Slip away.** Once the job is done, every unit that is hidden at the end of the next turn of the enemy is home. The others break contact first, or walk off the map. **In the alarm he also has to be clear: no enemy within 8 hexes of him, after their turn.** That is as far as they notice anything. Three turns unseen end the alarm, and then hiding is enough again. Nobody slips away while a friend is down and can still be rescued.
- **Hold them.** Once the job is done, it is the alarm and somebody else is still in it, one who stands can stay behind. It is his action, also when he is pinned. **All the others get home at once,** also who is down, who is wounded as always. The mission is won, and over. He is *missing*, or lost for good (section 9), and the preview says which. What he carries is lost with him. Of who was freed for the job, one must still get home.
- **Too near, never who.** You are told that someone is too near, also when it is an enemy you don't know. A preview speaks only of those you know.
- Leaving is an action, on a hex of the edge.
- **Leaving is always possible** over a marked edge, for the rest of the mission. If everyone leaves and the job isn't done, the mission has failed. So it has when nobody comes home, or when so many are lost that the job is no longer possible. The others can then still walk off.
- **Someone may wait on the way.** A lost soldier joins as soon as one of yours stands next to him, and can move and act at once. Bring him home and he stays with your task force.
- **Something may lie off your way** (loose ends). At most one thing in a mission, always near an enemy, and never needed for the job. The briefing and the map say where it lies. Whoever stands on it takes it along, without an action. It is only yours when he gets home, also from a mission that failed. If he is lost, so is what he carried. Who is hidden slips away once the job is done, so go for it before that.

| Where | What | Good for |
| --- | --- | --- |
| Orrin, in the ferry house beside the reserve | A crate of grenades | Each rifleman has one more in the next mission |
| Wendrel, at the far end of the barn where the reserve waits | A medical chest | Makes one wounded soldier well, see section 9 |

- **You may not know where.** If the job can be in more than one place, you learn which by observing the enemy who knows, or by going there.
- **Who stays behind is lost.** So the last question is often: go back for Corin, or not?

### Rules for a mission map

Each is a test on the data.

1. Three ways in that each work, played out by a script: quiet, ambush, open.
2. On no way more than one turn in a row without a useful action. The first choice comes on turn 1 or 2.
3. At most 9 groups at the start, and at most 3 within 10 hexes of the objective.
4. A lone group is seen by another for most of its route, so a quiet kill needs timing.
5. The two of the reserve stand and walk at least 4 hexes apart, so one burst doesn't pin both. Neighbours are a puzzle we place on purpose. The two pairs of the reinforcements come in at least 8 hexes apart.
6. A script that only waits and takes loners does worse than all three ways.
7. At most one scout of yours, until tested.
8. Everything you can walk to can be reached, and every house has a door. No place that matters is hidden from the camera, except inside a house, where the roof opens.

The first full mission is [Halden bridge](missions/halden.md).

## 9. The campaign: *The long way home*

> This spring Dravern crossed the river. In one night the front moved sixty kilometres, and passed over your heads. You are six soldiers of Tolmark, behind their lines, with a radio that works on dry days. Every bridge, depot and gun you take away on your way home makes the road shorter for the army that must come back.

```
                  won ┌─> 3A Ostrel ─┐            won ┌─> 5A Corvane ─┐ won ┌─> 6A Wendrel ──┐
1 Mill ── 2 Halden ───┤              ├── 4 Orrin ─────┤               ├─────┤                ├── 7 Brannock
                      └─> 3B Sorrel ─┘                └─> 5B Keldrow ─┘     └─> 6B Kestrane ─┘
               won or failed                    won or failed          won or failed
```

Won: you choose between the two ways. Failed: you take the lower one. Ten missions made, seven played on every road.

| Mission | Job |
| --- | --- |
| **1 The mill** (Millbrook) | A short lesson of 5 to 7 turns: three units against a loner, one on his round, a machine gunner in the yard and one inside the mill. Take the mill. No alarm yet |
| **2 Halden bridge** | Blow up the bridge |
| **3A Two villages** (Ostrel) | Take the orders, in one of two villages. Observe a runner to learn which |
| **3B The gap** (Sorrel) | Break out with three units. More patrols, because they are looking for you. Lena, a gunner, hides there |
| **4 The ferry** (Orrin) | Free a tank crew. They take the hill path home, without the tank |
| **5A The depot** ([Corvane](missions/corvane.md)) | At night, blow up the shells in a ring of wire, and get out. The engineer's short way is through the wire; without him there are the gate and the store shed |
| **5B The brickworks** (Keldrow) | Free the crew you left at the ferry, or two other prisoners when you won there, from the kiln or the south shed. Observe the man with the bread to learn which. Ivo, a rifleman, hides there. On one of the two sets of routes a dog walks by the clay pit |
| **6A The farm** (Wendrel) | Take the maps from a walled farm. The reserve comes back through one gate |
| **6B The halt** (Kestrane) | Blow up a train of ammunition. Dark lanes between long rows of wagons, and lit ones beside them. Edda, an engineer, hides in one of them |
| **7 The road home** ([Brannock](missions/brannock.md)) | Blow up the guns that close the road. On one of the two sets of routes a tank guards them |

- **A failed mission changes the road.** The way on is harder, but there is a lost soldier on it who can join you.
- **Choose your road.** After Halden, the ferry, and the depot or the brickworks, a victory lets you choose between the two ways. So a good player can also take the harder one, for the soldier who hides there. After a failure they choose for you: the harder one.
  - Each way shows its job and what it offers, and whether a missing friend is held there. You can change your mind until the mission begins.
  - The echo, the rest and the missing friend go by the way you choose.
  - A mission tells another story when you come to it after a victory. Then two other prisoners sit in the brickworks, because the tank crew is home already. The mission itself is the same.
- **Your task force** starts with six and has at most nine: Corin (scout), Harker and Vale (riflemen), Brandt (machine gunner), Marek and Ansel (engineers). For each mission you choose who comes: at least three, and at most one scout. To the mill go one scout, one rifleman and the gunner: Corin, Harker and Brandt.
- **Another six.** The first campaign always begins with those. Once one has ended, won or lost, each new one begins with a page: six from twelve, and the six above are proposed. One or two scouts, two riflemen or more, one or two gunners, and an engineer or more. The six others each have one gift and one price: something else to do, never a better chance or more strength. Who command sends, or who joins on the way, has neither.

| Who | Gift | Price |
| --- | --- | --- |
| **Tove**, scout | Hears enemies up to 4 hexes away, also through walls: you know them as if they were in view, but a shot or *Observe* still needs a clear view | Can't throw stones, or knock |
| **Joss**, rifleman | Sneaks 2 hexes further: 7 | Can't storm |
| **Ilse**, rifleman | Throws 3 hexes further: stones 11, grenades 9 | One grenade |
| **Rusk**, gunner | Can suppress right after a sneak | Can't lay a fire lane |
| **Petra**, engineer | Three charges | Can't knock out |
| **Quill**, engineer | Whatever is opened or cut is ready at once | One charge |

- **The last mission** is played until it is won, each time against the other routes. So losses are what ends a campaign.
- **Breaking off** a mission counts as failed. Who is down stays behind, whom they know of gets away wounded, and the others get home.
- **Missing, not lost.** Once in a campaign: who was down and still alive when somebody else got away is not lost yet. With more than one, it is who went down last. Whose two turns ran out is lost, as ever.
  - Who held them off for the others (section 8) is missing by the same rule: once in a campaign, and only when a mission lies ahead that has a place for him. Otherwise he is lost for good, so also at Brannock.
  - In the next mission that has a place for him he is held there, with a guard of his own, an old hand who never leaves him. The briefing says where. At the ferry and the brickworks there is none, so he waits.
  - To free him, bring somebody next to him. He can act at once, with half his strength. He has his gun, but nothing that runs out, and going down again is the end. He must get home like everyone, and is wounded after it. He keeps his name and skill.
  - Not freed there: lost for good. Also when the campaign ends before that. Command can send someone in his place, and then you may have one more.
- **Strength is full again** before each mission. A unit that was down is wounded: it rests one mission, or comes along at half strength (rounded up). After that one mission it is well again, unless it went down once more.
- **A bond.** One of yours gets another up who was down, or frees him where he was held, and both get home from that mission, won or failed. From then on they can strike *as one* (section 6), in every mission where both are along.
  - One bond for each soldier. The first counts, also within a mission.
  - It ends when one of the two is lost. The other remembers it on his page, and can get a new one. While one is missing it sleeps.
  - A stranger who joins and prisoners who are the job make none, and *Play another way* doesn't either.
- **Rest or march.** Only when someone is wounded, and only before a mission with an alarm. *March:* as above, and they know nothing. *Rest:* all are well, but the mission starts *suspicious* with one of the two signs, and reinforcements come one turn sooner. You see both sides before you choose, and can change your mind until the mission begins. It holds for one mission: at Brannock you choose again each time. It comes on top of an echo (below), but never with more than that one sign: is it there already, resting only costs the turn.
- **Every result echoes.** What became of a mission changes the next one, and only that one. *Won:* one opening. *Failed:* no opening, and at most one complication. The page before the mission says it in one sentence. After a win the enemy also adapts to how you did it, see *They learn*.

| Mission | Won | Failed |
| --- | --- | --- |
| Halden bridge | Ostrel or Sorrel: reinforcements a turn later | Sorrel: nothing extra, it is harder already |
| Two villages | Orrin: you know where the reserve waits | Orrin: one sign at the start |
| The gap | Orrin: reinforcements a turn later | Orrin: one sign at the start |
| The ferry | Corvane: you know where the reserve waits. Keldrow: reinforcements a turn later | Keldrow: nothing extra |
| The depot | Wendrel or Kestrane: a rifleman comes in the place of their machine gun | Kestrane: one guard is an old hand |
| The brickworks | Wendrel or Kestrane: you know where the reserve waits | Kestrane: one guard is an old hand |
| The farm | Brannock: you know where the reserve waits | Brannock: reinforcements a turn sooner |
| The halt | Brannock: a rifleman comes in the place of their machine gun | Brannock: reinforcements a turn sooner |

  - The mill and Brannock have none, so Brannock played again is as it always was.
  - *You know where the reserve waits:* as if somebody had let it slip (section 7), until it goes looking. Who could only have told that has nothing left to say.
  - It all adds up, but no mission starts in the alarm, and reinforcements never come sooner than 2 turns after the call.
  - *Play another way* has the echo of then.
- **Another kind of day.** After an ordinary day the next mission has one chance in two of rain or fog, never after another such day, so about three in ten. The page before it says so before you choose who goes, and where the road forks each way says it. It is known from the start of the campaign, so nothing you do changes it.
  - Rain only where crops grow. Fog only by day: at night it would only take away what *you* see. Neither at the mill, at Halden and at Kestrane.
  - *Play another way* has the day it had. Missions played on their own are always on an ordinary day.
- **What you found.** What a soldier brought home (section 8) counts for the next mission, whichever way you go. *Grenades* go to each rifleman by themselves. *The medical chest* you give to one wounded soldier, and until the mission begins you can change your mind. Then he is well for good. It is only used when he goes along, and otherwise stays. When everyone rests, nobody needs it. It adds up with an echo, a habit and a rest. *Play another way* has nothing to find, and gives what you had then.
- **They learn.** After a mission you won, the enemy prepares for what you did most in it. It is one change, for the next mission only, and the briefing says it in one sentence. After a failure they change nothing.

  | What you did most | Counts from | What they do in the next mission |
  | --- | --- | --- |
  | Took men in silence: takedown, knife, pull in, knock out | 2 men | *They walk in pairs now.* A guard leaves his post and walks with a lone patrol, and at times one of them looks back. The place he left is open |
  | Threw stones, or knocked | 2 stones | An old hand stands where an ordinary guard stood |
  | Attacked out loud: shots, storms, grenades, suppressing, and charges, tripwires and lanes that go off | 5 attacks | The reinforcements come one turn sooner, on top of what a rest does |
  | Touched nobody | no attack at all | A guard who always looked away also looks behind him, part of the time |

  The habit that reached its number the most times over counts. When two are equal, it is the first in this table. Below all of them, but with an attack, there is no habit. The big charge of the job doesn't count, and who was out cold already is no second man. There are never more men than before, and there is always a quiet way left. Halden comes too early for it. When your result makes the reinforcements come later, they never also come sooner: the opening counts.
- **Veterans.** After it came home from two missions, won or failed, a unit chooses one skill of its type, for good. The rifleman has three to choose from, the others two. A skill is something new to do, never a better chance. Kills count for nothing.

| Type | Skill | Rule | Noise |
| --- | --- | --- | --- |
| **Scout** | **Knife**, 1 per mission | Always 6 on an enemy in view up to 4 hexes away, only if hidden. Doesn't give you away | 0 |
| | **Pull in** | A takedown that drags him to your hex, also through a window. So the body lies with you, and not where he stood | 0 |
| **Rifleman** | **Climb** | One hex over a low wall, sandbags, a hedge or a fence, or through a window. Not when pinned | 1 |
| | **Tripwire** | Lay one of your grenades next to you. It goes off under the first enemy who comes there: 3 to everyone on that hex and next to it, friends too, and he stops | 0, then 3 |
| | **Smoke** | Throw one of your grenades as smoke, up to 6 hexes. It hurts nobody and doesn't give you away. See below | 2, where it lands |
| **Machine gunner** | **Cut down** | Shoot a hole in the hedge or wire right in front of a hex in range and in view. Gives you away, as an attack does | 3 |
| | **Go!** | A friend in view, up to 6 hexes away, who has moved but not acted may move once more, as far and as quiet as the first time | 0 |
| **Engineer** | **Time fuse** | Lay one of your charges next to you. It goes off by itself at the end of the enemy's next turn but one, and nobody can hurry or stop it | 0, then 3 |
| | **Patch up**, 2 per mission | A friend next to you who still stands gets 3 strength back, never above full | 0 |

**Smoke** is a wall for sight, for both sides, on a hex and the six around it. It doesn't go through the wall of a house.
- Nobody sees or shoots into it, out of it or through it, except at who is right next to him. That goes for a watcher, a fire lane and a tank too.
- Sounds, stones, grenades and blasts go through it. They hear where it lands, so guards come to look.
- It hangs there for the rest of your turn, the enemy's turn, and both turns after that. Then it lifts, and they look before your turn begins: who still stands there in view is found, but nobody shoots at him before you can act. The preview warns for that in the last turn.
- The preview says who of yours nobody you know can shoot at any more, and shows the red as it would be.

- **Replacements.** Command can send six green units in the whole campaign. They fight as well as anyone, but have no skill and no history. You choose their type. They only come in the place of someone who is lost, so until there are six again.
- **It ends badly** only with fewer than three units, also counting the replacements that are left.
- **Play another way.** A finished mission can be played again with the units you had then, as they were then, against other routes. If they had rested, it starts suspicious again. You choose again who goes. It changes nothing in the campaign.
- **The diary.** The campaign writes itself down, a page for each mission: two to four short sentences, and a small map with the ways your soldiers walked in blue pencil and a mark where somebody went down or stayed. The most telling comes first: who held them off for the others, who was lost, left behind or went down and who went back, how a failed mission ended, who was found or joined, what brought the alarm, who did the job, that nobody saw you, who left last.
  - It only tells what you saw. When you can't know what gave you away, it says so. Two things at once may have: then it names the first.
  - No numbers, and it changes nothing. *Play another way* isn't written down.
  - A mission of an older save has what is known of it: who was lost, hurt or joined, and no ways on the map.
- **Their report.** After a mission the enemy writes one too, in two to four short sentences: what became of the job, what they first noticed, how many they think you were, and who is gone. It changes nothing, and it can only be read when the mission is over.
  - The officer knows only what his men called in, reported, or lived to tell, and which posts were silent. Who noticed you and fell before he could say so is not in it.
  - He is right about what they noticed, and says what brought the alarm, also when you couldn't know. He is wrong where he can't know better. When nobody noticed anything the bridge was in poor repair, and his men have gone home.
  - **How many you were** is a fixed rule. Nothing noticed: nobody. Something, but nothing loud: one or two, or about five if they saw more than one of you. After shots and blasts it is 4 for each place they came from, 2 for each of you they saw, and 2 for each man they lost: at least ten, from 17 twenty, from 37 forty, from 65 a hundred.
  - It never tells where their men stand or walk, how many there are, or which routes were played. A place in it is one where you were, or where one of them lay.
  - One of yours who fell or stayed behind gets one sober line.
  - *Play another way* has one as well, but it isn't kept. Trials and missions of older saves have none.

**Names.** The enemy's country is **Dravern**, yours is **Tolmark**. The texts use them sparingly: "they" and "we" stay the rule. A web search found no country, region, people, brand, known game or book with either name, and no bad meaning. Nearest: the river Drava, and Draven, a surname used in films and games. Dropped: Vastmark (a novel), Averland (Warhammer). The names of villages aren't checked: some, such as Halden, are real towns too.

## 10. On the screen

See [INTERFACE.md](INTERFACE.md). In short:

- **First tap shows, second tap does.** For everything that can't be undone.
- **Every enemy you can hit shows its chance as soon as you select a unit.** You never look for a target mode.
- **The answer is where your finger is:** chance, damage, noise and who can shoot back, on the map.
- **You are in control again within 3 seconds** after your own action, and within 10 after *End turn*. One tap makes it faster.
- **The music follows the lamp:** quiet, suspicious and alarm. It never tells anything that the lamp doesn't say, and is silent before a shot and after a silent takedown. A proposal, for **Lars** to judge by ear.

## 11. Decided, and still open

| Decided by **Lars** | |
| --- | --- |
| Turns | Act and see at once |
| Force | A small task force of named soldiers |
| Scale | Life size: you play inside the village, and pan the view |
| Soldiers | Real models that walk, no pieces on a base |
| Approach | Your choice in every mission, may change midway |
| Modes | One campaign of missions, the rest goes |
| Turn limit | None. The enemy notices what is missing |
| Attacks | Hit chances, but good planning is certain |
| Mistakes | No undo, and lost is lost. At 0 strength there are two turns to save a unit |
| Failure | Changes the road |

Chosen for him, to judge in the first playable:

1. A unit that has moved may wait with its action. Or must it finish first?
2. Everything takes a second tap. Safe, or slow?
3. Sneaking is half as far as walking. Careful, or dull?
4. One unit is one person. Lars liked the sample that has it, but wasn't asked separately.
5. No overwatch for your units.
6. *Slip away* instead of walking back. (First full mission.)

**What we don't know yet.** Speeds, ranges, sight and noise were converted to life size at a desk. Only the walking and the sight were tried, in [the sample](mockups/README.md), and nobody could shoot in it. It isn't known either whether the tablet draws such a level fast enough: that is tested first. The other numbers come from a simple combat simulation without sight, alarm or noise (ADR-059 in [DECISIONS.md](DECISIONS.md)). In it an attack from hiding takes 2-3 turns and loses almost nobody, and a frontal one takes 5-6, which is longer than we want. That waiting doesn't pay follows from a rough model. Engineers haven't been simulated. None of it shows that the game is fun: the gates do.

## 12. What went

All of this left with the old game in v0.9.0.

**Modes:** the long front, choose your force, supply battles, separate battles, and the ten maps with hexes of 100 metres.

**Rules:** secret plans, six beats, signals, the stopwatch, the forecast, command points, planes, codewords, the satchel, telegrams, enemy characters and the file on you, suppression points, broken, cut off, surrender, prisoners, empty guns, riding on tanks, specialists, digging in, fixed damage, automatic targets.

**Not coming back without a new decision:** building bases, production, research, card decks, online play, faked reports, rewards for playing unseen, and any disguise but the one coat of section 7 (Lars decided that on 27 December 2026, ADR-101).

Night is back, and rain and fog are proposed, with their own rules (section 7).
