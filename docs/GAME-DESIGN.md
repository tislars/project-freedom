# Game design

Sections 1 to 3 are settled. The rules in sections 4 to 7 are a first version, and every number in them is a starting value to be tuned by playing. Section 11 lists what is still open.

## 1. The game in short

**You and the enemy plan in secret. Then both plans happen at once.**

You study the map, work out what the enemy wants, and draw orders for your whole force. You tap Execute, and about ten seconds later you know whether you read the situation correctly.

| | |
| --- | --- |
| Platform | Android tablet, landscape, offline. Reference device: Xiaomi Pad 7 |
| Players | One, against the computer |
| Battle | 8 to 16 turns, by battle, and 10 to 15 minutes for a short one. On one screen, except a large one, which is on a map larger than the screen |
| Campaign | Five weeks over six regions, about 5 battles, 1 to 2 hours, can be stopped at any moment |
| Setting | A fictional war with the technology of the 1920s to 1950s |
| Look | A painted relief map with 3D miniatures: muted, serious, readable |

What each inspiration contributes:

| Game | What we take | What we leave out |
| --- | --- | --- |
| Chess | Reading the opponent, sacrifice, no luck | Full information |
| Hearts of Iron 4, Call of War | Drawing a plan and watching it unfold | Production and income, hundreds of units, waiting |
| XCOM | Veterans you can lose, flanking, tense turns | Hit percentages |
| Hearthstone | Choices that combine into a playstyle, short sessions | Drawing cards |
| Age of Empires | Unit types that counter each other | Base building, speed of hand |

## 2. Design pillars

When an idea conflicts with a pillar, the idea goes.

1. **The plan is the game.** Working out where and when to strike is the fun part. Anything that takes time without adding a decision is cut.
2. **You lose to a decision, never to a dice roll.** The rules always do what the game says. The only uncertainty is what the enemy will do.
3. **Information is a weapon.** Knowing more than the enemy is worth as much as a tank.
4. **Few units, each one matters.** You never command more than 10 at once, and know them by name.
5. **Made for a tablet.** Everything works with one finger, and nothing needs speed. A normal battle fits on one screen. A large one may need panning, but *Whole map* always shows all of it.

## 3. How the game flows

```
Turn      read the map → draw orders → test the forecast → execute → watch   ~1.5 min
Battle    8-16 turns towards one objective, sometimes with several places  10-25 min
Week      send your columns → march → lead one battle → read the report    10-30 min
Campaign  five weeks over six regions, or until one side is beaten         1-2 hours
```

## 4. Battle

### Battlefield

The map is about 24 × 16 hexes, each roughly 100 metres. The map of a large battle can be 36 × 24. You see a natural landscape. The hexes only appear while you plan, and the arrows you draw are smoothed. One unit fits in a hex, and only rifles or engineers on a tank share one (see *Combined arms*).

| Terrain | Cover | Infantry | Vehicles | Blocks sight |
| --- | --- | --- | --- | --- |
| Open | 0 | normal | normal | no |
| Road | 0 | normal | double speed | no |
| Forest | 1 | normal | half speed | yes |
| Village | 2 | normal | half speed | yes |
| Hill | 1 | half speed | half speed | yes, and sees over lower ground |
| River | – | only at bridges and fords | only at bridges and fords | no |
| Wrecked bridge | 0 | half speed | not at all | no |

### Conditions

Each battle has one kind of weather, season and time of day. You can choose it or be surprised. Both sides know it before turn 1, and it never changes by chance.

| Condition | Rule |
| --- | --- |
| Summer day | None |
| Autumn rain | Everyone sees 2 hexes less in the open. Vehicles need a third more movement on open ground. Engines are heard within 5 hexes |
| Morning fog | Everyone sees at most 4 hexes, scouts 6. It lifts after turn 3 |
| Night | Everyone sees at most 4 hexes, scouts 6, but a unit that fires is seen from the normal distance that turn |
| Winter | The river is frozen: units on foot can cross at half speed. Nobody can dig in |

### A turn

1. **Situation.** The game shows what your troops see and hear.
2. **Planning.** You give orders, without a time limit. The computer has already fixed its own plan, based only on what its troops know.
3. **Execute.** Both plans run at once, in six **beats**. You can pause and replay, but not change anything, except with the stopwatch.

Orders can cover several turns, and units keep following them. You only adjust what needs to change.

### Orders

| Order | Effect |
| --- | --- |
| Move | Follow the drawn path. Doesn't fire while on its way. On arrival, turns to its chosen target if that is in range, otherwise to the nearest enemy that your side sees and that it can see from there |
| Rush | Move with +1 speed, without firing this turn |
| Fall back | Move with −1 speed (at least 1), keeping the front where it was. Only offered when the path leads away from the nearest enemy in sight |
| Hold | Stay, face a direction and fire. A foot unit or gun that holds for a full turn is dug in: +1 cover until it moves |
| Ambush | Hold, but wait until an enemy comes within a range you choose. The first volley gets +2 attack |
| Assault | Enter a hex held by the enemy |
| Ride | Rifles and engineers only: climb on a tank next to them, and get off on a beat you choose |
| Barrage | Mortars only: hit a hex and its six neighbours on a chosen beat. They turn to that hex. Scouts can guide it onto an enemy |
| Bridge | Engineers only: build a bridge on a river hex next to them. It is ready at the end of the turn, unless they are pinned then. In that case they carry on next turn. They don't fire meanwhile |
| Fire lane | Machine guns only: fire at three connected hexes in front, within range, instead of at enemies. It stays until another order |
| Man the gun | Rifles, engineers or a crew without a gun, on the hex of an empty gun: take it over. See *Empty guns* |
| Smoke | Mortars only, instead of a barrage: the same seven hexes fill with smoke until the end of the next turn |
| Swing round | Veteran machine guns only: hold, and turn to a new front at the start of a beat you choose. See *Veterans* in section 7 |
| Relieve | Veteran machine guns only: swap places with a friend on foot next to it. See *Veterans* in section 7 |
| Noise | Veteran scouts only: hold, and let the engine roar on a beat you choose. See *Veterans* in section 7 |
| Wait for steel | Veteran tanks only: an ambush that lets soldiers pass, until a vehicle comes. See *Veterans* in section 7 |
| Smoke pots | Veteran tanks only, once per battle: hold, and hide in smoke from a beat you choose. See *Veterans* in section 7 |

Any order can start on a later beat. Timing connects the plan: the mortars land on beat 2, the infantry moves in on beat 4.

**A move, a storm or shells can also wait for a signal** instead of a beat: "go when the machine gun has pinned them."

- Another of your units gives it, when it reaches the end of its path, when it sees that an enemy you chose is pinned or broken, or when it sees an enemy enter an area you chose, from outside. An area is a hex and its six neighbours.
- The game checks after beats 1 to 5. The waiting units start on the next beat, and shells land on it.
- At most two units of a side wait at once, and they don't fire until the signal comes. If it doesn't come this turn, they stay, hold and are not dug in for it.
- A signal is a light in the sky. Both sides see it, and who fired it, also when that unit was hidden. Nobody sees who waited for it. A broken unit gives none.
- A signal costs a command point (see *Command points*). One light is one signal, also when two units wait for it. One that never goes up is free.

### The stopwatch

For 2 command points you can stop a turn halfway, when things go wrong, and give two units new orders.

- While planning you turn it on. It stays on until you use it or turn it off, and it costs nothing as long as you don't use it. It turns off when you can't pay for it any more.
- The turn then stops after beat 3, but only for something you couldn't have foreseen: a new enemy within 5 hexes of one of your units, or a unit of yours that is pinned, broken, stopped by an enemy, or lost, when the forecast didn't say so for any beat of this turn. Otherwise the turn plays on.
- You can go on, which is free. Or you change the orders of one or two units that aren't broken, from beat 4. That costs the points.
- The first of them becomes a contact for the enemy, wherever it is: it is heard on the radio.
- A new order replaces the old one completely, also when that one waited for a signal. It can wait for a signal itself. If the unit that should give a signal gets another path, the signal comes at the end of the new one.
- Mortars that have fired this turn can't fire again. A bridge and manning a gun take a whole turn, so they can't start halfway. A storm ordered then is never a surprise. Nobody climbs on a tank halfway. Riders can choose a later beat to get off, and whoever already got off gets no new orders.
- The enemy can do it too, by the same rules and for the same price, and decides before you do. When it uses it, you hear its first unit.

### Command points

Everything special comes out of one small budget. Both sides start a battle with 3 command points, or 4 in one of 12 turns or more. They never come back.

| What | Costs | Paid when |
| --- | --- | --- |
| Papers in a satchel | 1 | The turn starts |
| A signal | 1 | The light goes up |
| New orders in a stopped turn | 2 | You give them, after beat 3 |
| A plane | 2 | The turn ends, and it comes |

- **There is no other limit per battle.** You can fire three signals, or write papers three times. Limits within a turn stay, such as two units that wait or one plane.
- **What happens first is paid first,** in the order of the table and then of the beats. Of two signals on the same beat, a fixed order of the units decides, and the forecast shows who goes. This is the same for both sides.
- **You may plan more than you can pay,** for example two signals with one point left, so that whichever comes first goes up. The screen then warns you. A plane that can't be paid at the end of the turn doesn't come, and only its own side is told. A unit whose signal can't be paid stays, holds and doesn't fire, as when no signal comes. New orders that wait for a signal themselves need three points.
- **You never see what the enemy has left,** and he doesn't know it of you. You can count the lights you saw, the orders you heard on the radio, the planes and the papers you found. Papers that nobody has found show nowhere.
- Orders of ordinary units never cost anything. What a specialist does and the skills of veterans don't either.

### Planes

A plane costs 2 command points. A side can ask for one per turn, and none in rain, in fog or at night. You draw a straight line across the map, along one of the six directions, and mark one hex on it. **The plane comes next turn.**

- It enters where the line begins and does 4 hexes per beat, or 6 on a large map. So the way to the marked hex sets the beat.
- The marked hex and the next two along the line are hit like a barrage: attack 3 on soldiers and 4 on vehicles, minus cover or armour, and 4 suppression. It hits friends and empty guns too.
- **A strike alone doesn't pin.** Something else has to keep the enemy there, or finish the job.
- At the start of that turn both sides hear engines, and from which edge. The line stays secret. So does what the plane hit, unless your own units see it: a plane doesn't scout.
- During the turn you see your own plane's shadow all the way, and an enemy's only over ground in your sight.
- The enemy tries a few lines where it expects you, mostly along roads. When it hears yours, it guesses the worst line from that edge. A careful commander may send whoever is in the open there into cover, Col. Varrick goes on regardless.
- In a turn stopped by the stopwatch nobody can ask for a plane, and nobody learns that the other side has asked for one. A plane that has struck by then doesn't strike again.

*Example:* an enemy column is on the only road, and you draw a strike along it. He hears engines in the west and must choose: leave the road and lose a turn, or keep going. Your machine gun fires on beat 2, so that the column is still there when the plane comes on beat 4.

The practice battle has no planes.

### Fire

- Every unit has 10 **strength**. At 0 it is destroyed. Its survivors can still be picked up, see *Survivors*.
- Volleys are fired on beats 2, 4 and 6 by units that did not change hex on that beat.
- A unit fires only at what it can see, in range, within its front: the three hex sides it faces.
- **Damage = attack − protection**, never below 0. Protection is the cover of the terrain plus digging in. Vehicles use their armour instead.
- **Protection only works from the front.** Fire from the other three sides ignores it.
- All fire on a beat is resolved at the same moment, so there is no advantage in being processed first.
- A unit fires at a tank with riders first, then at the nearest enemy, then at the one it damages most. It leaves broken enemies alone while there is another target.
- **You can choose its target:** tap an enemy in range with your unit selected. It fires at that enemy whenever it can, until you choose otherwise.
- **Smoke** blocks the view like a forest, for both sides. A unit in smoke is seen only from nearby, unless it fired this turn. It does no harm.

### Suppression

Every hit adds **suppression** equal to the attack value, even when the damage is 0. Machine guns add 1 more on units without armour. Hits from the side or rear add double.

| Suppression | State | Effect |
| --- | --- | --- |
| 0-5 | Steady | None |
| 6-11 | Pinned | Cannot move, attack −1 |
| 12+ | Broken | Ignores orders, loses its cover and falls back towards its own edge until suppression is below 6 |

- Fire from the front can raise suppression to 11 at most. **It can pin a unit, but never break it,** unless that unit is cut off. Otherwise breaking takes a flank or a barrage.
- At the end of each turn, every unit loses 4 suppression. It never rises above 16, so a broken unit can recover in three quiet turns.
- A broken unit whose way back is taken steps sideways to a hex that is just as close to its edge.

### Fire lanes

A machine gun can make three hexes dangerous for everyone, also for those it can't see.

- On beats 2, 4 and 6 the lane hits every unit without armour in it that changed hex this turn, or that has no cover and isn't dug in. **Friends too.**
- It adds 2 suppression, or 3 on the beat the unit enters a hex of the lane. It does no damage. Like fire from the front it can pin, but not break, unless the unit is cut off.
- Smoke, fog and night don't stop it, but terrain that blocks the view does. A unit in two lanes is hit once.
- The gun fires at nothing else, is seen as firing, and doesn't dig in that turn. It turns by itself if the lane isn't in front of it. The gun being pinned doesn't weaken the lane. Being broken ends it.
- You know an enemy lane once you see the gun fire it, and it stays on your map with that contact. From a gun out of sight you only see where it hits your own units.

*Example.* Fog. A lane lies along a road. Rifles that nobody has seen walk into it on beat 2, for 3 suppression, and further along it on beat 4, for 6: pinned in the open. Had they crossed the road instead, they would have taken 3 and walked on.

### Cut off

Every unit needs an open way home: a chain of open hexes to its own map edge. An entry area of its side, or an exit for an attacker, is a way home too.

- **A hex is closed** when an unbroken enemy stands on it or watches it. A unit watches the hexes it can see in its front within 2, engineers within 1. Pinned or rushing units, units that rode on a tank this turn, scouts and mortars don't watch, and neither does anyone into, out of or through smoke.
- Your own unbroken unit keeps its hex open.
- At the end of each turn, after the recovery, a unit without a way home is **cut off**. Until the next check, fire from the front can break it.
- **A unit that is cut off at two checks in a row, and is broken at the second, surrenders.** It is lost. This never happens on the last turn.
- A unit that was itself cut off at the check before closes nothing. So a lone raider can be answered by cutting it off too.
- You see which of your own units are cut off, and roughly where the way is closed, also if you don't see who does it. Of an enemy you see what follows from the units you know of.

### Assault

- If the defender is pinned or broken, it loses 4 strength and is pushed back to one of the three hexes away from the attacker. The attacker takes the hex.
- If the defender is steady, the attacker loses 4 strength and stops.
- **Surprise:** a foot unit that storms a steady enemy from outside its front wins as if that enemy were pinned, if nobody on the other side had noticed it. It fails if the attacker fired earlier this turn, or if at the start of the turn the other side had a contact of any age within 3 hexes of it. The attacker itself counts too, when it is seen. Tanks and scouts can't surprise.
- **A defender with no free hex to fall back to is destroyed.** Encirclement is the checkmate of this game.

If two enemies enter the same free hex on the same beat, or try to swap places, both stop where they were. If two friends want the same hex, one waits. An enemy who walks up behind a unit doesn't protect it from an assault.

### Combined arms

**Ride.** Rifles or engineers next to a tank of yours at the start of a turn can climb on it. On foot, rifles do 3 road hexes in a turn. On a tank they do 8, and stand beside the village the same turn.

- They climb on during beat 1, so the tank leaves from beat 2. A tank takes one unit. Pinned units can't climb on, and a pinned or broken tank takes nobody.
- **On a beat you choose, from beat 2, they get off** onto a free hex beside the tank, after it moved on that beat. You can choose a hex to be close to, otherwise it is behind the tank. They only get off in the way of their own tank if there is no other hex. They do nothing else that turn: no fire, no digging in.
- **With no free hex they stay on,** and get off as soon as there is one. That can be the next turn, from beat 1. If enemies want to get off on the same hex on the same beat, both stay on for that beat.
- While they ride, nobody can hit them separately, not with shells or a plane either. But **every hit on the tank gives them 6 suppression**, and that pins them. Two hits from the side on one beat break them. The blast of a charge under the bridge they are on is the exception: it hits them like everyone there.
- **Pinned or broken riders fall off there and then.**
- The other side sees them only when it sees the tank, and then always. A tank that is only heard doesn't tell that it carries anyone.
- Everyone fires at a tank with riders first, unless you chose another target.
- Riders can carry papers. An enemy within 1 hex of the tank finds them.

| What happens to the tank | What happens to its riders |
| --- | --- |
| It is hit, breaks, or its own storm fails | They get 6 suppression and fall off beside it. Without a free hex they stay on, also when it flees |
| It is destroyed | They lose no strength, get the 6 suppression, and stand on its hex |
| It storms an enemy | They ride along |
| It is stormed and pushed back | They are pushed back with it, get 6 suppression and fall off |
| It is stormed without a hex to fall back to | They are lost with it |
| It surrenders | They stay behind on its hex |
| It leaves over an exit | Riders who are still on leave too, and count. Broken riders stay behind |

**Called fire.** Scouts that hold still for the whole turn can guide a barrage onto an enemy they see, instead of onto a hex. The shells land where that enemy stands on that beat, if that is at most 1 hex from where it was, in range of the mortars, and still in sight of scouts that hold still. Otherwise they land where it was. Any scouts of yours will do, but not broken ones.

**Overrun.** A tank that storms a *broken* unit on foot doesn't stop there, but follows the rest of its path. Not in a forest or village. The broken unit loses 4 strength as always, and makes way to the side if it can. After any other storm the attacker stops.

### Units

| Unit | Speed | Range | Attack: infantry | Attack: vehicles | Armour | Role |
| --- | --- | --- | --- | --- | --- | --- |
| Rifles | 3 | 2 | 2 | 1 | – | Takes and holds ground |
| Machine gun | 2 | 3 | 2, and 3 suppression | 1 | – | Pins the enemy |
| Scouts | 6 | 2 | 1 | 0 | – | Sees far and reads intentions |
| Tanks | 5 | 3 | 3 | 3 | 2 | Breaks through and flanks |
| Mortars | 2 | 2-7 | 2, over an area | 1 | – | Breaks dug-in defenders |
| Anti-tank gun | 1 | 4 | 1 | 5 | – | Closes a road to tanks |
| Engineers | 3 | 1 | 2 | 3 | – | Builds bridges |
| Crew without its gun | 3 | 1 | 1 | 0 | – | Holds a place, but takes none. Not for sale, and never there at the start |

Speed is the number of open hexes per turn. A barrage counts cover, but adds 4 suppression and can break a unit. It hits friends too. Apart from smoke, mortars don't fire in any other way. Scouts move like vehicles but have no armour.

### Empty guns

Machine guns, mortars and anti-tank guns are things on the map, apart from their crew.

- **When a crew breaks, is stormed or is destroyed, its gun stays on that hex.** It blocks nothing. Three turns later it is junk.
- Whoever is left of the crew goes on without it, as in the table above. It keeps its name and strength.
- **Rifles, engineers or a crew without a gun can man a gun on their hex.** That takes a full turn without moving or firing. If they are pinned at the end of it, it takes a turn longer.
- **A unit that storms a crew can man its gun at the end of that same turn,** if you chose that beforehand. That also holds when the crew fled earlier in the turn.
- They then are that gun unit, for better and worse, and keep their own name and strength. A captured gun turns fast troops into a slow gun: right if tanks are coming, wrong if you still need feet in the village.
- A barrage destroys the empty guns on its seven hexes, also when someone is busy manning one.
- Both sides remember an empty gun as they last saw it, like a supply cache. Your own you always remember.
- The enemy sends the nearest unit that can man a gun it knows of, unless one of yours is closer, and it mans the guns it storms.

### Survivors

A unit that is shot to zero isn't simply gone. Its survivors lie on that hex for two more turns.

- **An unbroken, unpinned unit that ends its turn there picks them up,** whatever its type. It needs no order, and nobody carries them anywhere.
- **Your own** give that unit 2 strength, up to 10. In the campaign the lost unit lives on, see section 7.
- **The enemy's** talk. You learn where the two nearest enemies are that you have no trace of, as contacts, but not what they are.
- **A unit that is destroyed while it is cut off, or that surrenders, falls into enemy hands at once.** The enemy then hears the same, without going there, unless it didn't see it happen.
- You see the enemy's survivors only while you see their hex. Your own stay on your map. If the enemy takes them out of your sight, you notice only when you see the hex.
- Riders pick up nobody while they are on a tank, but the tank does. A tank that is lost leaves its survivors on the hex where its riders then stand, and riders who are lost leave survivors too. Prisoners don't tell of riders.
- They block nothing, and fire does nothing to them. When an empty gun lies on the same hex, whoever mans it also picks them up at the end of that turn.
- Units that flee over the edge or leave over an exit have no survivors.
- The computer sends the unit that can be there first, within a turn and a half, unless an enemy it knows of is closer. The enemy commanders differ: Oslin does the same, Varrick leaves them where they are, and Threll lays an ambush right next to them.

### Reinforcements

Some battles bring more units while they last. They are there at the start of a known turn, in a marked entry area, facing the objective and ready for orders.

- Each takes the first free hex of the area. When every hex is taken, by friend or enemy, it waits for the next turn.
- A side has at most 10 units on the map. Any more wait until there is room.
- **No side has lost while units of its own are still to come,** also with none left on the map.
- Both sides know the turn and the area of all reinforcements, but not which enemy units come. You do know your own.

*The relief of Brannock* is a defence of 14 turns built on this: a small garrison, a second enemy column, and then your relief, which often has to take the village back.

### Supply battles

In some battles both sides call in units themselves. These battles have 14 turns.

- **Both start with 40 supplies**, and both know that. Nothing adds to them except the caches.
- **You buy while planning, in secret,** and pay at once. The units arrive at the end of that turn in your marked entry area, at most three turns of marching from the objective. The rules for reinforcements hold: when the area is full or you have 10 units on the map, they wait for room.
- **Prices:** scouts 8, rifles 10, machine gun and engineers 12, tanks and mortars 22. The anti-tank gun is not for sale, because it would arrive too late.
- **A supply cache** holds 12. There are two or three, and both sides see them from the start. A cache goes at once to the first unit on its hex that isn't broken, also when that unit only passes through. If both sides want to enter on the same beat, both stop as always, and nobody gets it.
- **You don't learn what the enemy buys** until you see or hear it, and never how much it has left. The screen always warns that enemy reinforcements are possible.
- A cache taken out of your sight stays on your map as you last saw it, until you see its hex. The map says how long ago that was.
- A side with nothing on the map and nothing on its way has lost, even with supplies left.

### Choose your force

*Take Halden* and *The Ostrel road* can also be played with units that both sides choose themselves.

- **You choose after you have seen the map, the weather and who commands the enemy.** You know the three lists of units this commander chooses from, but not which one it is. The enemy chooses at the same time and doesn't know what you bring, only that it is at most 9 units.
- **Each side has 100 supplies, for 6 to 9 units.** Prices are those of a supply battle, and 14 for the anti-tank gun. What you don't spend is lost, and nothing comes in later except the prize of the telegram.
- **You place your units yourself,** anywhere in your marked starting area. Most of the enemy's units are still marching up: at the start they are up to three turns away from what the battle is about, and only a few may hold it already. An equal force that has dug in there first can hardly be beaten.
- You can keep a force under a name and bring it again, on any map. Only the units are kept, not where they stand.

### The telegram

*Take Halden* and *The Ostrel road* have three possible side objectives. Both sides see them on the map from the start, as question marks. **At the start of turn 4 a telegram tells both sides which one is real.**

- The seed of the battle decides it. Before turn 4 nothing in the game gives it away, not to the enemy either.
- The first side with an unbroken unit on that spot at the end of a turn, from turn 4, gets the prize. There is one prize per battle.
- Both sides know who got it, as they know who holds a place.
- You can win without it, and every prize costs troops that you need for the real objective.

| Side objective | Prize |
| --- | --- |
| Depot | A rifles unit in your marked entry area, at the end of that turn |
| Stranded tank | Tanks with strength 5 join you next to that spot, at the end of that turn |
| Radio post | For the next two turns, every enemy that moves becomes a contact. You learn where it is, not what it is |

New units follow the rules for reinforcements, so with 10 units on the map they wait for room.

### The charge

In *Delay at Tessel* the defender has one charge under one of the bridges.

- **The defender chooses the bridge in secret,** while planning turn 1. The attacker knows that there is a charge, not where.
- **Once, while planning, the defender sets the beat it goes off,** this turn or the next. That is final.
- Everyone on the bridge loses 6 strength and breaks. Units on the six hexes around it get 6 suppression. Friends too. It counts at the same moment as the fire on that beat.
- **What is left is a wreck.** Units on foot cross it at half speed, vehicles don't, and a vehicle on its way stops in front of it. An empty gun on the bridge is lost. Engineers repair it in one turn, like building a bridge.
- **A foot unit of the attacker next to the bridge at the end of a beat finds the charge.** After two beats in a row on the bridge, without being pinned, it pulls the charge out. Marching over it takes that long too. Next to the other bridge it learns that there is nothing there. The defender isn't told who found it, only that it was pulled out.
- Scouts and tanks don't look for it.

### Specialists

In *Cross the Orrin* one named person can come along with a foot unit. He or she isn't a piece on the map, and does one thing, once per battle.

- **You choose who, and with which unit,** while planning turn 1. After that it is fixed. The choice is part of the save.
- **Old Pell** knows the river. Until the end of the turn, one river hex next to his unit is a ford for your foot units, at half speed. Nobody digs in there. A unit that is still in the river when the turn ends can walk out, but nobody gets in any more. In winter he stays at home, because the river is frozen.
- **Ines Tarn** takes the officer. It works if her unit ends the turn next to an enemy foot unit, outside its front, steady, and no other enemy sees it. A unit that fires is seen from further away. That enemy can't get a new order next turn and goes on with the old one. If it fails, she can try again.
- **When their unit is lost, they are gone too.** They can't do anything while it is broken or rides on a tank.
- **The enemy has someone as well.** You know who, not with which unit, until you see the act.

### Example: taking a village

Enemy rifles are dug in in a village and face west. Their protection is 2 + 1 = 3.

1. Your machine gun fires from the west with attack 2. The damage is 0, but each volley adds 3 suppression: 3 after beat 2, 6 after beat 4. The defenders are now pinned.
2. Your rifles walk around the south side and stop there on beat 4.
3. On beat 6 the machine gun adds 3. The rifles fire into the flank: 2 damage, and 4 suppression. The total is 13, so the defenders break and give up the village.

Neither unit could have done this alone. If the enemy had hidden a second machine gun in the south, your rifles would have walked into it. That is the question every turn asks.

### Practice

*First steps* teaches pinning, flanking and storming with three units against one that stays put. It is the only battle where the enemy makes no plan. It has no stopwatch and doesn't show your command points, though a signal costs one there too.

## 5. Information

You always know the terrain, the objective and who holds each location. Enemy units have four levels:

| Level | What you see | How you get it |
| --- | --- | --- |
| Unknown | Nothing | – |
| Contact | "Something is here" | Vehicles heard within 8 hexes, a unit seen earlier, one that prisoners told about, or one that moves while you have the radio post |
| Identified | Type, strength, facing | A unit of yours can see it |
| Read | Also its order and direction, but not its destination | Scouts watching it |

- **Sight** reaches 8 hexes, or 12 for scouts. Into a forest or village it reaches 3, or 5 for scouts, unless the unit there fired this turn. From a hill you see over everything, and everyone sees you.
- **Units look where they face.** That reach holds for the three hex sides in front. Outside its front a unit sees a quiet enemy only within 2 hexes in the open and 1 in cover, scouts within 4 and 2. A unit on a hill sees all round, and whoever fires is seen from every side.
- **The map shows your sight.** Ground where you would not see a quiet enemy is greyer and darker, and covered in fog when there is fog. A forest far away is therefore grey, even in the open. It changes during the turn as your units move, and says nothing about the enemy. A tap on such ground says "Out of sight".
- **Engines** of tanks and scouts are heard only while they move, or when veteran scouts make noise.
- **A contact disappears** after 3 turns, or as soon as you can see that its hex is empty. If it was scouts that can lie low there, only a unit next to that hex can see that.
- **How far it can be:** tap an old contact, and a pale stain shows where it can be by now if it went as fast as it can. It grows each turn, and leaves out the ground you see.
- **What an enemy sees:** tap an enemy in sight, and its view lies on the map. An eye marks each step of the selected unit's arrow that an enemy in sight would see there, facing as it does now.
- **Both sides know the most units the other can have on the map.** The screen says "Enemies: you know of 6 of at most 10". The number follows from the largest force that the battle can start with, help that is due, and what you saw fall or know got out. In a supply battle it is always 10, so it never tells what was bought.
- **Clues are never false,** except papers (see *The satchel*) and one word of Capt. Threll per battle (see *Codewords*). Whatever your own troops see or hear is true. Papers always say on their label that they can lie. They can be incomplete or out of date, and a contact shows how old it is.
- **How many units got out is known to both sides,** because it decides the battle. Which unit it was, you only learn if you see it go. Otherwise an older contact of it stays on the map until it disappears by the rules above.
- **Enemy units have no number** while you play. "4th Rifles" would tell how many there are.
- **The enemy lives by the same rules.** It sees only what its troops see, so you can hide, bluff and feint.

### Codewords

The enemy commander has a word for each kind of plan: hold, trap, flank, storm, all out, smoke, advance and scatter. You overhear the word for its new plan before you give your orders, but only if your scouts, or any unit on a hill, stood still for the whole turn before and are not broken. So never on the first turn, and scouts that listen don't scout.

- **The word never says which unit or which place.** You learn what it means by watching what happens, and you pencil that in. The game doesn't confirm it during the battle. Studying the battle afterwards shows what each word you heard stood for.
- **Each commander keeps the same words for good,** so your codebook grows from battle to battle.
- **Capt. Threll lies once per battle,** with the word for another kind of plan. You know that, but not on which turn. It can be a turn on which you didn't listen, or one after the battle ended. Studying shows the lie if you heard it.
- **Only you have this.** The enemy can't listen to you, and the codebook says so.

The practice battle has no codewords, because the enemy makes no plan there.

### The satchel

On maps with two or more places you can write papers for the enemy to find, for a command point: "The attack comes at Harsk", or "We hold Harsk with everything we have" when you defend. They don't have to be true.

- **One of your units carries them.** They are found when an unbroken enemy comes within 1 hex, or when that unit breaks, is stormed or is lost.
- **What they say counts for 3 turns** after the turn on which they are found.
- **New papers replace the ones you wrote before.** If the enemy has found those already, he goes by them until they no longer count, or until he finds the new ones. You aren't told which of the two it is.
- **Each commander has a trust, from 0 to 4:** Col. Varrick 3, Maj. Oslin 2, Capt. Threll 1. With 2 or more he acts: one reserve goes to within 3 hexes of that place and stays there as long as the papers count. A reserve has no known enemy within 2 hexes, and doesn't guard a place alone. Without a reserve that can be there in time, nobody goes.
- **A lie can be caught.** If he has at least four of your units in sight within 5 hexes of another place, more than at the place in the papers, his trust drops by 2 and he drops the story. Scouts and broken units don't count. The trust is that of one battle.
- **You never hear that they were found,** or that he believes them. You can see your carrier meet an enemy, and a reserve that leaves. Studying the battle tells it.
- **Capt. Threll writes them too.** When your units find his papers you see what they say, but not whether it is true.

### Who beats whom

The screen never expects you to remember numbers. With a unit selected, each enemy in sight shows one word, worked out with the real rules for one turn of fire **from the front**:

| Word | Meaning |
| --- | --- |
| Hurts | Costs it strength |
| Pins | No damage, but it is pinned within the turn |
| Breaks | It is cut off, and breaks within the turn |
| Softens | Mortars: adds suppression whatever its cover, so others can finish it |
| Weak | Too little to matter alone |
| No use | No effect |

From the side it is always better. Tap an enemy to see the same words at your own units, and one line on how to fight it.

### The forecast

While planning, you can play your plan forward against what you know. By default, enemy units continue what they appear to be doing. You can also **draw an arrow for an enemy unit** to test an idea: "what if those tanks come through the forest?"

It also warns when a unit gets stuck behind a friend. When you would take the objective, it names the location, and says that this holds only if the enemy does nothing new, and which enemy in sight can still get there. It does the same for units that get out over an exit, yours or the enemy's. It says on which beat a signal comes, or how many units will wait in vain, also when that is because no command points are left. It also says which units will be cut off, and which will surrender.

The forecast is exact if the enemy does what you assumed. For a surprise it looks only at the enemies you know of, and says that it fails if anyone has noticed your unit. It uses only what you know, and it warns when unknown contacts could change the result. This is meant to be the signature feature: thinking ahead as in chess, but with the rules worked out for you.

## 6. Objectives

| Objective | You win when |
| --- | --- |
| Take | You hold the location at the end of two turns in a row, or of one in the practice battle |
| Hold | The location is still yours after the last turn |
| Break through | Enough of your units, usually three, leave over an exit at the far edge before time runs out |
| Raid | A target is destroyed |
| Rescue | A cut-off unit reaches your lines, and joins you |
| Delay | After the last turn, too few enemy units have left over the exit on your side |

You take a location when only your side has unbroken units in it at the end of a turn. It stays yours until the enemy takes it in the same way, also when you all leave. That is enough in a Hold battle. In a Take battle you must be there alone at the end of each turn that counts, so taking the location on the last turn is too late, and the screen says so. A battle also ends when one side has no units left and none on their way.

**Several locations.** A battle can have more than one, and says how many the attacker needs: all of them, unless it says otherwise. In a Take battle the attacker must hold that many together, at the end of the same two turns in a row. In a Hold battle the attacker wins if that many are its own after the last turn. In every other case the defender wins, also when each side holds one, so a battle never ends in a draw. *The Ostrel road* has two villages, and asks whether you split your force or take them one after the other. *The Veldon crossings*, a large battle, has three villages far apart, and any two are enough: threaten one and strike at another.

**Exits.** Break through and Delay are one rule from two sides. An unbroken unit of the attacker on a marked exit hex at the end of a turn leaves the map and counts. Scouts don't leave and don't count, or they would simply race through. The attacker wins as soon as enough units are out, otherwise the defender wins after the last turn, or when the attacker has nobody left and nobody on the way. If nobody is left of the defender, the attacker wins. A unit that got out is not lost. The defender can stand on an exit and doesn't leave. *The Sorrel gap* is a breakthrough past either side of a wooded ridge, *Delay at Tessel* a defence of two bridges with few troops.

**Breaking off.** From halfway, turn 5 of 8 or turn 7 of 12, a side can call off the battle for good. From then on it can't win, whatever it holds. If half of the units it has at that moment, rounded up, get out over its own edge, it has **withdrawn in good order**: the enemy wins, but it is less than a defeat. A unit gets out when it is on the edge at the end of a turn and not broken, and scouts count too. The battle ends as soon as enough are out, when that can't happen any more, or after the last turn. Both sides know that a side broke off. The enemy never does, but it stops waiting and comes after you.

Units can leave the map over your own edge to survive. Losing a battle with your veterans alive can be better than winning it without them.

## 7. The campaign: the long front

Two armies fight over six regions, for five weeks. Each week you draw arrows between regions as you do in a battle, and both sides march at once. Where they meet there is a battle, **with exactly the units that got there**.

### The front

| Region | At the start | Linked to | Worth |
| --- | --- | --- | --- |
| Kestrel | Yours | Corvane, Brannock | |
| Corvane | Nobody's | Kestrel, Sorrel, Ostrel | Railway: a new unit each week |
| Sorrel | The enemy's | Corvane, Halden | |
| Brannock | Yours | Kestrel, Ostrel | Your railhead |
| Ostrel | Nobody's | Corvane, Brannock, Halden | Radio post: where one enemy column goes |
| Halden | The enemy's | Sorrel, Ostrel | The enemy's railhead |

Each region is one of our battle maps. A region belongs to the side that was last alone in it.

### A week

1. **Plan.** Each side has ten named units in columns of 2 to 4. Three of the ten come to the railhead in week 3. A column goes over one link, or stays. A column of only tanks and scouts can go over two. You can split and join columns that are in the same region.
2. **Execute.** All columns march at once. Columns that meet on a road fight in the region that the smaller group was leaving. That group is stopped and defends. With equal numbers the seed decides.
3. **Battles.** You choose which battle you lead. The computer fights the others for both sides, by the same rules. They are all fought at the same time, so one doesn't change another.
4. **Report.** It says what happened, as far as you can know.

The enemy plans before you do, and sees only the regions next to its own. Whoever holds the radio post plans last, because it hears where one column of the other side goes. If that is the enemy, it plans after you, and the screen says so.

### Battles of a campaign

- The units have the strength they arrived with. Who stood in the region defends. In a region that nobody holds, the larger side has to take it.
- A column that comes over a second road comes in on turn 4, from that side of the map.
- A side with less than half the units of the other gets another task: **delay**, or **break out** when it attacks or has no way back. Whoever breaks out saves its units and leaves the region.
- A destroyed unit is lost for good, unless its own side picks up the survivors during that battle. Then it comes back to the railhead with its name and strength 3, but misses the next week. It counts for the limit of ten units. A unit that left the map, or came too late, is not lost.
- A battle can't be played again. You can leave it and continue later.

### Supply, prisoners and new units

- Units in a region linked to their railhead over regions of their own side recover 3 strength a week. Cut off, they recover nothing.
- A beaten column goes back to a region of its own side without an enemy in it. Without such a way back it is captured. It returns after two weeks, at half strength, and the second time it doesn't.
- The railway brings one unit a week to the railhead, up to ten in all, while it is linked to it.

### Veterans

A unit that survives learns something new to *do*, never a higher number. After two battles it chooses one of two paths and gets the first skill. After four it gets the second.

| Unit | Path | First | Second |
| --- | --- | --- | --- |
| Rifles | Raiders | **Follow through.** After a storm they walk on, one hex past the enemy. The stormed unit makes way to the side if it can | **Prisoners.** After a storm you see the whole order of that enemy next turn, as long as you know where it is and it isn't broken |
| Rifles | Diggers | **Leave the trench.** When they leave a place where they were dug in, the next unit on foot of your side that comes there is dug in at once, until the end of the next turn | **Last out.** When they fall back, they still fire on beat 6 |
| Machine gun | Watchmen | **Swing round.** It turns to a new front on a beat you choose, also when it is pinned | **Long lane.** A fire lane of four hexes |
| Machine gun | Carriers | **Relieve.** It swaps places with a friend on foot next to it, also a pinned one, and takes over the trench and the front | **Ride along.** It can ride on tanks |
| Scouts | Shadows | **Lie low.** While they hold still in cover and don't fire, they are seen only from the next hex | **Read on.** They see the whole way of a moving enemy they watch, not only its direction |
| Scouts | Decoys | **Noise.** Standing still, their engine roars on a beat you choose, and is heard like any other | **Slip away.** Once per turn, when they stand still and see an enemy come within 2 hexes, they back off 2 hexes from the next beat |
| Tanks | Breakers | **Roll on.** In the open they also drive on over pinned soldiers, not only broken ones | **Smoke pots.** Once per battle they hide in smoke on their own hex, until the end of the next turn, also when pinned |
| Tanks | Hunters | **On the move.** They fire once per turn while they move, storm or fall back. Not when they rush | **Wait for steel.** Their ambush can let soldiers pass, until a vehicle comes |

- **Every battle in its region counts for a unit,** also one that the computer fought, or that it came too late for.
- The 1st Rifles and the 1st Machine gun of both sides have three battles behind them when the campaign starts. They choose in week 1, and get their second skill after one more battle.
- You can change your choice until you execute the week. After that it is for good. A lost unit whose survivors were picked up keeps what it knows.
- A gun crew that loses its gun loses the use of its skills, until it mans the same kind of gun again.
- Swing round, Relieve, Long lane, Noise, Smoke pots and Wait for steel also work in a turn stopped by the stopwatch. Climbing on a tank doesn't.
- **The enemy has veterans by the same rules.** Varrick trains raiders, carriers, decoys and breakers, Oslin diggers, watchmen, shadows and hunters, Threll raiders, watchmen, decoys and hunters. You see the mark, and what they can do, only once that unit is identified. He knows as little about yours.
- An enemy that moves into an empty trench ruins it, and nobody sees the trenches of the other side.
- **Noise is one engine that comes to that hex on that beat.** Whoever hears it can't tell the difference on the map, in the forecast or in the playback. Noise twice from the same hex can make someone think.
- Scouts that lie low still guide shells and still watch. An ambush within 1 hex keeps them from firing first.
- The columns of the campaign have no scouts yet, so there only the tanks can learn these.

*Example.* 2nd Rifles are diggers. They leave a wood, a machine gun walks in, and it is dug in at once.

### His file on you

The enemy commander writes down how you fight, and you can always read all of it. So you can also write in it: teach him something false in a battle that you have already won, and use it in the last one.

| Line | Marks | What his troops must see |
| --- | --- | --- |
| Comes close | Early or late | The first of your units that moves within 3 hexes of one of his: by turn 2, or later |
| In front | Tanks or infantry | What that first unit is |
| Comes in | One group or two | The most of your units that they see at once: whether some are more than 3 hexes from the others |

- A battle that you lead gives at most one stamp per line, and none for what his troops didn't see at that moment. Scouts and broken units don't count. He keeps the last five of each line.
- Four of five the same is a **conviction**. If he is then wrong twice in a row, he tears out that page.
- **He counts on it** in the battles where you have to take a place. Who comes close early he doesn't expect later, and the other way around. Of tanks and infantry he expects the usual ones first. Against one group he doesn't fear for his back, and against two he sooner sets a rear guard.
- **He prepares** for what he is surest of, with one unit that he already has, in a region that he holds. It starts dug in, in front of the others, or on the other way in against two groups. Against someone who comes late it stays behind in reserve. It waits there on the first turn, and after that it takes part in his plans. The briefing says what he counts on, and which unit it is.
- Each commander has his own file. It goes on in your next campaign against him, because a campaign has too few battles to learn much.

### The end

- You win by holding Halden at the end of two weeks in a row, and lose if the enemy does that with Brannock. In week 5 once is enough.
- It also ends when a side has less than a third of the units of the other, counting those that still come back in time.
- After week 5 it counts who holds more regions, then who has more units, then more strength. If all is equal, the enemy wins.

### Saving

The game saves after every order, march and battle. A campaign has one save, and one for the battle you lead, next to that of a single battle. If you leave while the computer fights, it starts that battle again, with the same result.

### Ideas for later

None of this is built. Doctrines, one rule change for your whole force, could create a playstyle. Examples: units that are only identified within 2 hexes, or that fall back in good order. Whatever you unlock from campaign to campaign **adds variety, never strength**.

## 8. The opponent

This decides whether the game works. The computer must feel like someone with a plan.

- **It has intentions.** It chooses a recognisable plan, such as pin and flank, breakthrough, delay or feint, and sticks with it until the situation changes. It drops a plan when the target is destroyed or broken. It goes for the locations it still needs, and leaves a guard in each one it holds. An attacker without the objective cares more about getting there each turn in the second half. It goes back for a place it took when it sees an enemy fighting for it there.
- **Its scouts keep out of the way.** While attacking, they watch from off the road and off the routes of others. A unit that was stuck behind a friend for a turn goes around it.
- **It thinks ahead.** It plays its candidate plans against several plans you might make, and prefers one that holds up against most of them.
- **It does not cheat.** No hidden information, and no view of your orders.
- **It uses backs, and minds its own.** One of its foot units can creep up on an enemy, to storm it from behind within four turns if nobody has noticed it.
- **It fears what it can't see.** A contact that disappears stays with it as a suspicion: what it was, where, and how far it can have walked since. It tests its best plans against the most dangerous one, at the place within reach where it would hurt most. Then it can set a rear guard, or send a scout to look. So a unit you show and pull back can tie one of its units down. It uses only what its own troops have seen.
- **It can be fooled.** It acts on papers that its own troops found, by the trust of its commander (see *The satchel*).
- **It has a character.** You know who commands the enemy. Col. Varrick is aggressive, Maj. Oslin cautious, and Capt. Threll deceptive: smoke, ambushes and creeping up. They play by the same rules, but prefer other plans. Varrick spends his command points early, Oslin saves them, and Threll buys papers before anything else.
- **It combines.** It can pin a unit and storm it in the same turn, on a fixed beat or on a signal, whichever holds up best, and its engineers build a bridge where that saves a long way around.
- **It rides.** In an attack, its rifles and engineers climb on a tank beside them when that brings them at least 2 hexes closer this turn and its look ahead says that the plan gets better. They get off before the tank comes in front of an enemy it knows of, and at least 8 hexes from the places it is after, where enemies it hasn't seen may wait. So it only rides on a long approach.
- **It lays fire lanes.** When it holds, a machine gun without an enemy in range fires where units of yours that it knows of will probably walk, but never where its own troops are or will pass. If it knows of nobody who may come, it stays in ambush. Its soldiers walk around a lane it has seen.
- **It cuts off, and gets out.** When one unit can close the way home of two or more enemies within two turns, it considers *Close the bag*: that unit goes there and the others keep the enemy busy. When its own units are cut off, it considers *Reopen the way*.
- **It minds survivors, each commander in his own way.** Maj. Oslin fetches them, Col. Varrick leaves them, and Capt. Threll waits next to them for whoever comes.
- **It can stop a turn too.** When something unexpected happens to it, it compares going on with new orders for the units close by: turn to it, fall back, attack it or shell it. It only pays for that when it gains enough.
- **It uses its supplies.** It keeps ten units on the map, and saves the rest to replace losses. It calls in tanks or engineers against tanks it has seen, and otherwise what its force lacks. It sends whoever is quickest to a cache, unless an enemy it sees is closer. It reckons that new tanks can come out of your entry area at any time.
- **It weighs the prize of the telegram** like a cache, and sends one unit. Col. Varrick always goes for it. Maj. Oslin only goes when no enemy in sight has that spot under fire.
- **It learns your habits.** In the campaign the commander keeps a file on how you attack, and counts on it (section 7). It holds only what his troops saw, and you can read it.
- **It minds the charge.** Maj. Oslin keeps his tanks and scouts away from a bridge that can have it, until his soldiers have pulled it out or half of the battle is over. The others just drive.
- **It can be understood.** After a battle you can study it turn by turn, with every unit and the enemy's plan visible. You should be able to say "I could have seen that".

## 9. Look, sound and controls

**Look.** A muted relief map from above, with fields, forests, roads and houses that look real but restrained. Units are 3D models of one or two figures or a vehicle, on a round base in the colour of their side, like miniatures on a map. The model faces its front, and shows whether the unit stands, moves, fires or ducks. A contact is a flat symbol. A light rim, a dark one and a soft shadow keep every unit apart from the ground, with a contrast of at least 3 in all conditions. Orders are light arrows. A sign on the unit shows that it is pinned or broken, and no unit covers it. The name of each village moves to where no unit stands, and a flag shows who holds it. During execution the map comes alive with smoke, tracers, tank tracks, craters and burning buildings, and the damage stays for the whole battle. All fire on a beat counts at the same moment, but is shown one volley after the other, target by target, so you can follow it. Every volley shows its effect: dust, a unit that ducks, suppression that grows. The screen says what broke a unit. A turn takes 12 seconds at most, and a quiet beat passes quickly. The land has four seasons, clouds and light of its own, and water reflects the sky and fire. At night windows and gunfire light the ground, but never at the cost of reading the units. Weather, glow and flashes can be turned off. No cartoon faces, bright toy colours or comic lettering.

**Sound.** Quiet: paper, pencil, a crackle of radio when you overhear a codeword, distant guns, and wind or rain. Little or no music while planning. During execution each weapon and engine has its own sound, and a deep drum marks a unit that breaks or is lost. You hear an enemy only when you see it, or its engine by the rules of section 5. The menu has a volume and a mute button.

**Controls.**

| Action | Gesture |
| --- | --- |
| Give a move order | Drag from the unit |
| Storm an enemy | Drag the unit onto it |
| Ride on a tank | Drag rifles or engineers onto a tank beside them, or tap *Ride*. Then tap the ground next to the way of the tank to choose where they get off, or a beat. If they are still on it, tap the tank twice to select them |
| Guide shells | Tap *Barrage*, then an enemy that your scouts see while they hold still |
| Overrun | Drag a tank through an enemy on foot, and on |
| Choose another order | Tap the unit, then an order. Only orders that fit the situation are shown |
| Choose a target | With your unit selected, tap an enemy in range. Tap it again to let go and look at it |
| See who beats whom | Tap a unit: a word at each unit on the other side says what one does to the other |
| See what an enemy sees, or how far an old contact can be | Tap it with no unit of yours selected, or twice if yours could fire at it |
| See the way home | Tap your unit: a thin pencil line shows it, around the enemies you know of. A unit that is cut off has a broken ring, and a hatched area shows roughly where its way is closed |
| See what will happen, and why | Tap a unit that has a forecast |
| Lay a fire lane | Tap a machine gun, then *Fire lane*, and drag over three of the lit hexes, or four for a veteran who can |
| Use what a veteran learned | Its stripes show how much it knows, and the bar says what. Drag raiders through an enemy, and one hex on. Drag a carrier onto the friend next to it, or tap *Relieve*. Tap *Swing round*, *Noise* or *Smoke pots*, then an arrow and a beat. Tap *Wait for steel*, then a distance |
| Set the timing | Slide along the six beats at the bottom |
| Wait for a signal | Tap the light after beat 6, then the unit that gives it. Then tap an enemy (when it is pinned), a place (when an enemy comes there), or that unit again (at the end of its path) |
| Stop a turn when things go wrong | Tap the watch at the top to turn it on. When the turn stops, a thin ring of light shows what you didn't foresee. Choose *Go on* or *New orders*. *Take back* undoes the new orders |
| See what your plan can cost | The pins beside *Execute* are your command points. Those that lean over can be spent this turn, and they turn red when the plan can cost more than you have |
| Test the enemy's move | Drag from an enemy unit |
| Look closer | Pinch, then move the map with one finger. While zoomed in, only a drag from the selected unit gives an order. A double tap on the ground, or *Whole map*, goes back. In a normal battle you never need it to play |
| Find your way on a large map | It opens at your troops, and one finger moves it. *Whole map* shows all of it; from there *Your troops*, or a double tap on a place, goes back in. Only a drag from the selected unit gives an order. Hold the arrow near the edge of the screen, and the map moves along |
| Read the codebook | Tap the strip of paper with the word on the radio, then a word to pencil in what you think it means. This pauses a turn that plays |
| Write a satchel | Tap the unit that carries it, then the sheet of paper beside its orders, then a place. You can take it back until you execute |
| Call in units, in a supply battle | Tap the button with your supplies, then plus or minus at a kind of unit. You can take it back until you execute |
| Choose your units before a battle | Plus or minus at a kind of unit. Drag a unit to where it starts, or tap it and then the place. On top of another unit, they change places |
| Ask about a side objective | Tap its question mark |
| Break off the battle | *Menu*, then *Break off the battle*. You can take it back until you execute |
| Set the charge | Tap the bridge, or *Charge* at the top. On turn 1, tap the bridge you want. Then slide along the twelve beats of this turn and the next: the map shows where everyone would be, as far as you know |
| Use a specialist | Tap the portrait on the unit, or its button at the top. Every place where the act works lights up: tap one, or tap it again to take it back. On turn 1 you choose there who comes along, and tap the unit to go with |
| Execute | Hold the button briefly, so it never happens by accident |

**Watching a turn on a large map.** The view goes once to where you see something happen, as close as fits, and stays there. Move the map and it stays where you put it. Otherwise it goes back to where you were planning.

**The campaign.** One painted map shows the six regions, the roads, who holds what and the columns. A coloured road carries supply.

| Action | Gesture |
| --- | --- |
| Send a column | Drag it to a region. If it can't go there, the bar says why |
| Take an order back | Drag the column back, or tap it and *Stay here* |
| Split or join columns | Tap a column and its units, then *New column* or *Join a column* |
| Choose what a unit learns | Tap its column and then the unit. The bar explains both paths, each with its own button |
| Ask | Tap a region or an enemy column |
| Execute the week | Hold the button |
| Read his file on you | Tap *His file on you* |
| Choose your battle | Tap its region, then *Lead this battle* |

**Start screen.** The first page has Continue, The long front, Battles, How to play and Settings. *Battles* has a row to choose between *Battle*, *Supply battle* and *Choose your force*, a list, and of the chosen battle its picture, objective and conditions. Starting a battle or a campaign asks first if that gives up a saved one. The back button of the tablet goes one page back, and in a battle opens its menu.

Touch targets are at least 9 mm. Colour is never the only way to tell two sides apart.

## 10. Not in this game

No base building, income or production. Supply battles have a fixed pool and a few caches. Nothing produces more. No multiplayer, real-time play, 3D world, purchases, ads or online account. There are no real countries, leaders or symbols.

## 11. Open questions

| Question | Working assumption | Decide in |
| --- | --- | --- |
| Name of the game | Project Freedom | Before phase 5 |
| The two sides and the reason for the war | Two neighbouring states, no clear villain | Phase 4 |
| Do the 3D units stay readable on the tablet at full-map size? | Yes; flat symbols are the fallback | Phase 3 |
| Do six beats per turn feel right? | Yes | Phase 1 |
| Is the forecast helpful, or does it take the thinking away? | Helpful; test with and without | Phase 1 |
| Is losing a veteran exciting or discouraging? | Exciting, because a campaign is short | Phase 4 |
| A longer campaign of 8+ hours | Not planned; possible on top of the same battles | After phase 5 |
